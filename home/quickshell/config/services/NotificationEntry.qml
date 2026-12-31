import Quickshell
import Quickshell.Services.Notifications
import QtQuick
import qs.config

// One notification: what it says and whether it's waiting to be shown on screen. The shell only
// shows notifications, so whatever actions the application offers are left out.
QtObject {
    id: entry

    property int key: 0

    property var notification: null
    property int notificationId: 0

    property string appName: ""
    property string appIcon: ""
    property string image: ""
    property string summary: ""
    property string body: ""
    property int urgency: NotificationUrgency.Normal
    property real time: Date.now()
    property bool read: false
    property bool isTransient: false

    property bool popup: false // on screen, or waiting for its turn in the notch
    property bool onScreen: false // the time on screen only counts while it's visible
    property bool hovered: false

    property real expireTimeout: -1

    readonly property bool critical: entry.urgency === NotificationUrgency.Critical
    readonly property string title: entry.summary || entry.appName || "Notification"
    readonly property string appLabel: entry.appName || "Notification"

    readonly property string displayBody: entry.body.replace(/<img\b[^>]*>/gi, "").trim()

    readonly property bool imageIsIcon: entry.image.startsWith("image://icon/")
    readonly property string iconName: entry.imageIsIcon ? entry.image.slice(13) : entry.appIcon
    // a photo or avatar, which keeps its colors; an application's icon doesn't
    readonly property bool hasPicture: entry.imageIsIcon
        ? entry.iconName.startsWith("/")
        : entry.image.length > 0
    readonly property string pictureSource: {
        if (!entry.hasPicture)
            return "";
        return entry.imageIsIcon ? "file://" + entry.iconName : entry.image;
    }

    // 0: stays until dismissed
    readonly property int popupTimeout: {
        if (entry.critical || entry.expireTimeout === 0)
            return 0;
        return entry.expireTimeout > 0 ? entry.expireTimeout : Settings.values["notifications.duration"] * 1000;
    }

    signal modified()
    signal updated()
    signal popupEnded()

    onReadChanged: entry.modified()
    onPopupChanged: {
        if (!entry.popup) {
            entry.onScreen = false;
            entry.hovered = false;
            entry.popupEnded();
        }
    }

    function attach(source) {
        entry.notification = source;
        entry.notificationId = source.id;
        entry.sync();
    }

    function sync() {
        const source = entry.notification;
        if (!source)
            return;

        entry.appName = source.appName;
        const desktopEntry = DesktopEntries.byId(source.desktopEntry)
            || DesktopEntries.heuristicLookup(source.appName);
        entry.appIcon = source.appIcon || (desktopEntry ? desktopEntry.icon : "");
        entry.image = source.image;
        entry.summary = source.summary;
        entry.body = source.body;
        entry.urgency = source.urgency;
        entry.isTransient = source.transient;
        entry.expireTimeout = source.expireTimeout;
    }

    function revise() {
        if (!entry.notification)
            return;

        entry.sync();
        entry.time = Date.now();
        entry.read = false;
        entry.updated();
        if (popupTimer.running)
            popupTimer.restart();
    }

    readonly property Connections sourceConnections: Connections {
        target: entry.notification
        ignoreUnknownSignals: true

        function onSummaryChanged() { Qt.callLater(entry.revise); }
        function onBodyChanged() { Qt.callLater(entry.revise); }
        function onImageChanged() { Qt.callLater(entry.sync); }
        function onUrgencyChanged() { Qt.callLater(entry.sync); }

        function onClosed(reason) {
            entry.notification = null;
            if (entry.image.startsWith("image://") && !entry.image.startsWith("image://icon/"))
                entry.image = "";
            entry.popup = false;
            entry.modified();
        }
    }

    readonly property Timer popupTimer: Timer {
        interval: entry.popupTimeout
        running: entry.popup && entry.onScreen && !entry.hovered && entry.popupTimeout > 0
        onTriggered: {
            entry.popup = false;
            if (entry.expireTimeout > 0 && entry.notification)
                entry.notification.expire();
        }
    }
}
