pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick
import qs.config

// The notification server and what it received. Notifications are read only here: applications
// are told that actions aren't supported, and a click never reaches them.
//
// On screen they show in the notch, one at a time (`toast`), or in the corner, up to
// popupLimit at once (`popups`), as notifications.position says.
Singleton {
    id: root

    readonly property int historyLimit: 100
    readonly property int popupLimit: 4

    readonly property bool inNotch: Settings.values["notifications.position"] !== "corner"
    readonly property int defaultDuration: Settings.values["notifications.duration"] * 1000

    // my.notifications: without persistence only doNotDisturb is written to disk
    readonly property bool persistHistory: Settings.values["notifications.persistHistory"] === true
    readonly property int retentionDays: Settings.values["notifications.retentionDays"]

    // changed at runtime: turning persistence on saves the current history, turning it off
    // (or shortening the retention) rewrites the file without what no longer belongs there
    onPersistHistoryChanged: if (root.stateReady) root.saveState()
    onRetentionDaysChanged: if (root.stateReady) root.saveState()

    property var entries: []
    property bool centerOpen: false

    property bool doNotDisturb: false
    // when it ends by itself, in ms since the epoch; 0 is until turned off. Kept as a time and not
    // as a countdown, so it holds through a restart of the shell and through suspend
    property real doNotDisturbUntil: 0

    // the notch's queue: `toast` is the one showing, `toastQueue` the ones after it
    property var toast: null
    property var toastQueue: []

    readonly property var history: root.entries.filter(function(entry) {
        return !entry.isTransient;
    })
    readonly property var popups: root.inNotch ? [] : root.entries.filter(function(entry) {
        return entry.popup;
    }).slice(0, root.popupLimit)
    readonly property int unreadCount: root.history.filter(function(entry) {
        return !entry.read;
    }).length

    property int nextKey: 1
    property bool stateReady: false

    onDoNotDisturbChanged: {
        if (root.doNotDisturb) {
            root.entries.forEach(function(entry) {
                if (!entry.critical)
                    entry.popup = false;
            });
        } else {
            root.doNotDisturbUntil = 0;
        }
        root.scheduleSave();
    }

    onDoNotDisturbUntilChanged: root.scheduleSave()

    // hours: 0 is until turned off
    function silenceFor(hours) {
        root.doNotDisturbUntil = hours > 0 ? Date.now() + hours * 3600000 : 0;
        root.doNotDisturb = true;
    }

    function checkSilence() {
        if (root.doNotDisturb && root.doNotDisturbUntil > 0 && Date.now() >= root.doNotDisturbUntil)
            root.doNotDisturb = false;
    }

    // --- the notch's queue -------------------------------------------------------------------

    function queueToast(entry) {
        if (entry === root.toast || root.toastQueue.indexOf(entry) >= 0)
            return;
        // critical ones go before the rest, in the order they came
        const next = root.toastQueue.slice();
        const firstNormal = next.findIndex(function(waiting) { return !waiting.critical; });
        if (entry.critical && firstNormal >= 0)
            next.splice(firstNormal, 0, entry);
        else
            next.push(entry);
        root.toastQueue = next;
        if (root.toast === null)
            root.nextToast();
    }

    function nextToast() {
        const next = root.toastQueue.slice();
        root.toast = next.shift() || null;
        root.toastQueue = next;
        if (root.toast)
            root.toast.onScreen = true;
    }

    function dropToast(entry) {
        if (root.toastQueue.indexOf(entry) >= 0)
            root.toastQueue = root.toastQueue.filter(function(waiting) { return waiting !== entry; });
        if (entry === root.toast)
            root.nextToast();
    }

    // one that never expires (critical, or as the application asked) would hold back the
    // others: it gives them its place after the usual time and returns after them
    function yieldToast() {
        const entry = root.toast;
        if (!entry || root.toastQueue.length === 0)
            return;
        entry.onScreen = false;
        root.toastQueue = root.toastQueue.concat([entry]);
        root.nextToast();
    }

    // moving from the corner to the notch or back: nothing on screen is lost
    onInNotchChanged: {
        root.toast = null;
        root.toastQueue = [];
        root.entries.forEach(function(entry) {
            if (!entry.popup)
                return;
            entry.onScreen = !root.inNotch;
            if (root.inNotch)
                root.queueToast(entry);
        });
    }

    // --- receiving ---------------------------------------------------------------------------

    function createEntry(properties) {
        const entry = entryComponent.createObject(root, Object.assign({ key: root.nextKey }, properties));
        root.nextKey += 1;
        entry.modified.connect(root.scheduleSave);
        entry.updated.connect(function() {
            root.promote(entry);
        });
        entry.popupEnded.connect(function() {
            root.dropToast(entry);
            if (entry.isTransient)
                root.dismiss(entry);
        });
        return entry;
    }

    function receive(notification) {
        root.replaceSameTag(notification);

        const entry = root.createEntry({});
        entry.attach(notification);
        notification.tracked = true;

        root.entries = [entry].concat(root.entries);
        root.present(entry);
        root.trimHistory();
        root.scheduleSave();
    }

    function present(entry) {
        entry.popup = !root.centerOpen && (!root.doNotDisturb || entry.critical);
        if (entry.popup && root.inNotch)
            root.queueToast(entry);
        else if (entry.popup)
            entry.onScreen = true;
        if (entry.isTransient && !entry.popup)
            root.dismiss(entry);
    }

    function stackTag(notification) {
        const hints = notification.hints;
        return hints["x-canonical-private-synchronous"] || hints["x-dunst-stack-tag"] || "";
    }

    function replaceSameTag(notification) {
        const tag = root.stackTag(notification);
        if (tag.length === 0)
            return;

        root.entries.filter(function(entry) {
            return entry.notification
                && entry.appName === notification.appName
                && root.stackTag(entry.notification) === tag;
        }).forEach(root.dismiss);
    }

    function trimHistory() {
        root.history.slice(root.historyLimit).forEach(root.dismiss);
    }

    function promote(entry) {
        root.entries = [entry].concat(root.entries.filter(function(candidate) {
            return candidate !== entry;
        }));
        root.present(entry);
        root.scheduleSave();
    }

    function dismiss(entry) {
        if (root.entries.indexOf(entry) === -1)
            return;

        root.entries = root.entries.filter(function(candidate) {
            return candidate !== entry;
        });

        const notification = entry.notification;
        entry.popup = false;
        if (notification) {
            entry.notification = null;
            notification.dismiss();
        }

        entry.destroy(1000);
        root.scheduleSave();
    }

    function clearAll() {
        root.entries.slice().forEach(root.dismiss);
    }

    function hidePopup(entry) {
        entry.read = true;
        entry.popup = false;
    }

    function markAllRead() {
        root.entries.forEach(function(entry) {
            entry.read = true;
        });
    }

    function setCenterOpen(open) {
        root.centerOpen = open;
        if (open) {
            root.entries.forEach(function(entry) {
                entry.popup = false;
            });
        } else {
            root.markAllRead();
        }
    }

    function timeLabel(time) {
        const elapsed = Math.max(0, (clock.date.getTime() - time) / 60000);
        if (elapsed < 1)
            return "now";
        if (elapsed < 60)
            return Math.floor(elapsed) + " min";
        if (elapsed < 1440)
            return Math.floor(elapsed / 60) + " h";
        if (elapsed < 10080)
            return Math.floor(elapsed / 1440) + " d";
        return new Date(time).toLocaleDateString(Qt.locale("en_US"), "d MMM");
    }

    function scheduleSave() {
        if (root.stateReady)
            saveTimer.restart();
    }

    function withinRetention(time) {
        return root.retentionDays === 0 || Date.now() - Number(time) < root.retentionDays * 86400000;
    }

    function saveState() {
        const kept = root.persistHistory ? root.history.filter(function(entry) {
            return root.withinRetention(entry.time);
        }) : [];
        const saved = kept.map(function(entry) {
            return {
                notificationId: entry.notificationId,
                appName: entry.appName,
                appIcon: entry.appIcon,
                image: entry.image.startsWith("image://icon/") ? entry.image : "",
                summary: entry.summary,
                body: entry.body,
                urgency: entry.urgency,
                time: entry.time,
                read: entry.read
            };
        });

        try {
            stateFile.setText(JSON.stringify({
                version: 1,
                doNotDisturb: root.doNotDisturb,
                doNotDisturbUntil: root.doNotDisturbUntil,
                entries: saved
            }));
        } catch (error) {
            console.warn("Notifications: could not save history:", error);
        }
    }

    function restoreState() {
        let restored = [];
        try {
            const raw = stateFile.text();
            const state = raw && raw.trim().length > 0 ? JSON.parse(raw) : null;
            if (state && state.doNotDisturb === true) {
                root.doNotDisturbUntil = Number(state.doNotDisturbUntil) || 0;
                root.doNotDisturb = true;
                root.checkSilence();
            }
            if (root.persistHistory && state && Array.isArray(state.entries))
                restored = state.entries.filter(function(saved) {
                    return root.withinRetention(saved.time);
                }).slice(0, root.historyLimit).map(root.createEntry);
        } catch (error) {
            console.warn("Notifications: could not read history:", error);
        }

        root.entries = root.entries.concat(restored);
        root.stateReady = true;
        root.adoptTracked();
        // rewrite right away so expired entries, or the whole history when
        // persistence is off, don't linger in the old file
        root.saveState();
        restrictState.running = true;
    }

    function adoptTracked() {
        if (!root.stateReady)
            return;

        server.trackedNotifications.values.forEach(function(notification) {
            const adopted = root.entries.some(function(entry) {
                return entry.notification === notification;
            });
            if (adopted)
                return;

            const saved = root.entries.find(function(entry) {
                return !entry.notification
                    && entry.notificationId === notification.id
                    && entry.summary === notification.summary;
            });

            if (saved) {
                saved.attach(notification);
            } else {
                const entry = root.createEntry({});
                entry.attach(notification);
                root.entries = [entry].concat(root.entries);
            }
        });
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: false
        imageSupported: true

        onNotification: function(notification) {
            root.receive(notification);
        }
    }

    Connections {
        target: server.trackedNotifications

        function onValuesChanged() {
            root.adoptTracked();
        }
    }

    Component {
        id: entryComponent
        NotificationEntry {}
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // short and repeated on purpose: timers stop during suspend, the clock doesn't
    Timer {
        interval: Math.max(200, Math.min(10000, root.doNotDisturbUntil - Date.now()))
        repeat: true
        running: root.doNotDisturb && root.doNotDisturbUntil > 0
        onTriggered: root.checkSilence()
    }

    Timer {
        interval: root.defaultDuration
        repeat: true
        running: root.toast !== null && root.toast.popupTimeout === 0 && !root.toast.hovered
            && root.toastQueue.length > 0
        onTriggered: root.yieldToast()
    }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: root.saveState()
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("notifications.json")
        printErrors: false
        watchChanges: false
        onLoaded: root.restoreState()
        onLoadFailed: root.restoreState()
        onSaveFailed: function(error) {
            console.warn("Notifications: history write failed:", error);
        }
    }

    // the state directory is created world-readable; notification text is private
    Process {
        id: restrictState
        command: [Quickshell.shellPath("scripts/chmod"), "go-rwx", stateFile.path.replace(/\/[^/]*$/, ""), stateFile.path]
    }
}
