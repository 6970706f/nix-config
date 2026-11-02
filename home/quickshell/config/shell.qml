import Quickshell
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Controls

Scope {
    id: root

    property string networkIcon: "󰖪"
    property bool batteryAvailable: false
    property int batteryPercent: 0
    property string batteryStatus: "Unknown"
    property string batteryModel: "Battery"
    property string batteryIcon: "󰂑"
    property bool recording: false
    readonly property bool microphoneMuted: Pipewire.defaultAudioSource !== null
        && Pipewire.defaultAudioSource.audio !== null
        && Pipewire.defaultAudioSource.audio.muted
    property var appLauncherInstances: []

    function registerAppLauncher(instance) {
        const instances = root.appLauncherInstances.slice();

        if (instances.indexOf(instance) === -1) {
            instances.push(instance);
            root.appLauncherInstances = instances;
        }
    }

    function unregisterAppLauncher(instance) {
        root.appLauncherInstances = root.appLauncherInstances.filter(
            function(candidate) {
                return candidate !== instance;
            }
        );
    }

    function toggleAppLauncher() {
        const monitor = Hyprland.focusedMonitor;
        const launcher = root.appLauncherInstances.find(function(candidate) {
            return monitor && candidate.anchorWindow.screen
                && candidate.anchorWindow.screen.name === monitor.name;
        }) || root.appLauncherInstances[0] || null;

        if (launcher) {
            BarPopups.toggle(launcher);
        } else {
            console.warn("AppLauncher IPC: no launcher instance is registered.");
        }
    }

    IpcHandler {
        target: "appLauncher"

        function toggle(): void {
            root.toggleAppLauncher();
        }
    }

    // Audio and microphone use the current default PipeWire nodes.
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    // Uses nmcli to keep the network state and icon compatible with the previous bar.
    Process {
        id: networkQuery
        command: ["nmcli", "-t", "-f", "TYPE,STATE", "device", "status"]
        environment: ({ LC_ALL: "C" })
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const devices = this.text.split("\n");
                const connected = function(type) {
                    return devices.some(function(device) {
                        return device.startsWith(type + ":connected");
                    });
                };

                if (connected("ethernet"))
                    root.networkIcon = "󰈀";
                else if (connected("wifi"))
                    root.networkIcon = "󰖩";
                else
                    root.networkIcon = "󰖪";
            }
        }
    }

    // A single change prints several lines, so they collapse into one query.
    Process {
        id: networkMonitor
        command: ["nmcli", "monitor"]
        environment: ({ LC_ALL: "C" })
        running: true

        stdout: SplitParser {
            onRead: networkRefresh.restart()
        }

        onExited: networkMonitorRetry.start()
    }

    Timer {
        id: networkRefresh
        interval: 250
        onTriggered: {
            if (networkQuery.running)
                restart();
            else
                networkQuery.running = true;
        }
    }

    Timer {
        id: networkMonitorRetry
        interval: 5000
        onTriggered: {
            networkMonitor.running = true;
            networkRefresh.restart();
        }
    }

    // record.sh reports each change; the file only covers a shell restarted mid-recording.
    IpcHandler {
        target: "recording"

        function setActive(active: bool): void {
            root.recording = active;
        }
    }

    FileView {
        path: String(Quickshell.env("XDG_RUNTIME_DIR") || "") + "/recording.state"
        printErrors: false
        onLoaded: root.recording = true
        onLoadFailed: root.recording = false
    }

    // A battery module is present only when Linux exposes a battery power supply.
    Process {
        id: batteryProcess
        command: [Quickshell.shellPath("scripts/battery-status")]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const fields = this.text.trim().split("|");
                root.batteryAvailable = fields.length >= 3 && fields[0].length > 0;
                if (root.batteryAvailable) {
                    root.batteryPercent = Math.max(0, Math.min(100, parseInt(fields[0]) || 0));
                    root.batteryStatus = fields[1] || "Unknown";
                    root.batteryModel = fields[2] || "Battery";
                    root.batteryIcon = root.batteryStatus === "Charging" ? "󰂄"
                        : (root.batteryPercent >= 90 ? "󰁹"
                        : (root.batteryPercent >= 70 ? "󰂀"
                        : (root.batteryPercent >= 50 ? "󰁾"
                        : (root.batteryPercent >= 30 ? "󰁼"
                        : (root.batteryPercent >= 10 ? "󰁺" : "󰂎")))));
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            if (!batteryProcess.running)
                batteryProcess.running = true;
        }
    }

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    NotificationPopups {}

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow

            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: Theme.barHeight
            exclusiveZone: Theme.barHeight
            color: Theme.base

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.stroke
            }

            // Left tab: NixOS launcher and workspaces.
            BarTab {
                id: leftTab
                anchors.left: parent.left
                anchors.top: parent.top
                rightEdge: true

                Item {
                    id: launcherModule
                    width: 33
                    height: Theme.tabHeight

                    Rectangle {
                        anchors.fill: parent
                        color: launcherMouse.containsMouse ? Theme.raised : "transparent"
                    }

                    Icon {
                        anchors.centerIn: parent
                        text: Theme.icons.nix
                        font.pixelSize: 15
                    }

                    MouseArea {
                        id: launcherMouse
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            BarPopups.toggle(appLauncher);
                        }
                    }
                }

                // Occupied workspaces; the active one is a solid block.
                Row {
                    id: workspaceModules
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: Hyprland.workspaces

                        delegate: Item {
                            id: workspaceItem

                            required property var modelData
                            readonly property var targetMonitor: {
                                settled;
                                return Hyprland.monitorFor(barWindow.screen);
                            }
                            readonly property bool isActive: modelData.active
                            readonly property bool isUrgent: modelData.urgent && !modelData.active

                            // monitorFor() is not reactive and returns null for the first delegate on a
                            // fresh start, which hid that workspace; look it up again once things settle.
                            property bool settled: false

                            Timer {
                                running: true
                                interval: 500
                                onTriggered: workspaceItem.settled = true
                            }

                            visible: modelData.monitor !== null
                                && modelData.monitor !== undefined
                                && targetMonitor !== null
                                && modelData.monitor.name === targetMonitor.name
                                && (modelData.active || modelData.urgent || modelData.toplevels.values.length > 0)
                            width: visible ? 26 : 0
                            height: Theme.tabHeight

                            Rectangle {
                                anchors.fill: parent
                                color: {
                                    if (workspaceItem.isActive)
                                        return Theme.iris;
                                    if (workspaceItem.isUrgent)
                                        return Theme.love;
                                    return workspaceMouse.containsMouse ? Theme.raised : "transparent";
                                }
                            }

                            UiText {
                                anchors.centerIn: parent
                                text: workspaceItem.modelData.name
                                color: workspaceItem.isActive || workspaceItem.isUrgent
                                    ? Theme.onAccent
                                    : Theme.subtle
                                font.pixelSize: 12
                            }

                            MouseArea {
                                id: workspaceMouse
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton
                                onClicked: workspaceItem.modelData.activate()
                            }
                        }
                    }
                }
            }

            // Center tab: the clock stays on the screen's axis; music docks beside it.
            BarTab {
                id: clockTab
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                leftEdge: true
                rightEdge: true

                Item {
                    id: clockModule
                    width: Math.ceil(clockContent.implicitWidth) + 20
                    height: Theme.tabHeight

                    Rectangle {
                        anchors.fill: parent
                        color: clockMouse.containsMouse ? Theme.raised : "transparent"
                    }

                    Row {
                        id: clockContent
                        anchors.centerIn: parent
                        spacing: 9

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatDateTime(systemClock.date, "HH:mm")
                            font.pixelSize: 12
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: systemClock.date.toLocaleDateString(Qt.locale("en_US"), "ddd, d MMM")
                            color: Theme.subtle
                            font.pixelSize: 12
                        }
                    }

                    MouseArea {
                        id: clockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            BarPopups.toggle(calendarPanel);
                        }
                    }
                }
            }

            // Spotifast player component between the clock and right-side modules.
            MusicPlayer {
                id: musicPlayerModule
                anchors.left: clockTab.right
                anchors.right: statusTab.left
                anchors.top: parent.top
                anchorWindow: barWindow
            }

            // Right tab: alerts, resources, connectivity and audio.
            BarTab {
                id: statusTab
                anchors.right: powerTab.left
                anchors.top: parent.top
                leftEdge: true

                // Only takes up room while there is something to warn about.
                Row {
                    id: statusModules
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.recording || root.microphoneMuted

                    Item {
                        id: recordingIndicatorModule
                        visible: root.recording
                        width: 25
                        height: Theme.tabHeight

                        Rectangle {
                            anchors.centerIn: parent
                            width: 9
                            height: 9
                            color: Theme.love
                        }
                    }

                    Item {
                        id: microphoneLabel
                        visible: root.microphoneMuted
                        width: 26
                        height: Theme.tabHeight

                        Icon {
                            anchors.centerIn: parent
                            text: Theme.icons.micOff
                            color: Theme.love
                            font.pixelSize: 13
                        }
                    }
                }

                BarGauge {
                    id: cpuModule
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: Theme.icons.cpu
                    percent: SystemMetrics.cpuUsage
                    onClicked: {
                        systemMonitorPanel.anchorItem = cpuModule;
                        BarPopups.toggle(systemMonitorPanel, "cpu");
                    }
                }

                BarGauge {
                    id: memoryModule
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: Theme.icons.memory
                    percent: SystemMetrics.memoryUsage
                    onClicked: {
                        systemMonitorPanel.anchorItem = memoryModule;
                        BarPopups.toggle(systemMonitorPanel, "memory");
                    }
                }

                BarGauge {
                    id: batteryModule
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.batteryAvailable
                    glyph: root.batteryIcon
                    percent: root.batteryPercent
                    accent: root.batteryPercent <= 15 ? Theme.love : Theme.subtle
                    onClicked: {
                        BarPopups.toggle(batteryPanel);
                    }
                }

                BarDivider {}

                BarIconButton {
                    id: bluetoothModule
                    anchors.verticalCenter: parent.verticalCenter
                    active: !!Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled
                    glyph: active ? Theme.icons.bluetooth : Theme.icons.bluetoothOff
                    accent: Theme.iris
                    onClicked: {
                        BarPopups.toggle(bluetoothPanel);
                    }
                }

                BarIconButton {
                    id: networkModule
                    anchors.verticalCenter: parent.verticalCenter
                    active: root.networkIcon !== "󰖪"
                    glyph: root.networkIcon
                    accent: Theme.iris
                    onClicked: {
                        BarPopups.toggle(networkPanel);
                    }
                }

                BarDivider {}

                Item {
                    id: audioModule
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.ceil(audioValue.x + audioValue.implicitWidth) + 4
                    height: Theme.tabHeight

                    readonly property bool hasSink: !!Pipewire.defaultAudioSink && !!Pipewire.defaultAudioSink.audio
                    readonly property bool isMuted: hasSink && Pipewire.defaultAudioSink.audio.muted
                    readonly property real level: hasSink ? Pipewire.defaultAudioSink.audio.volume : 0

                    Rectangle {
                        anchors.fill: parent
                        color: audioMouse.containsMouse ? Theme.raised : "transparent"
                    }

                    Icon {
                        id: audioIcon
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 12
                        text: audioModule.isMuted || !audioModule.hasSink
                            ? Theme.icons.volumeOff
                            : (audioModule.level < 0.5 ? Theme.icons.volumeMid : Theme.icons.volumeHigh)
                        color: audioModule.isMuted ? Theme.muted : Theme.subtle
                        font.pixelSize: 13
                    }

                    UiText {
                        id: audioValue
                        anchors.left: audioIcon.right
                        anchors.leftMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const sink = Pipewire.defaultAudioSink;
                            if (!sink || !sink.audio)
                                return "--";
                            if (sink.audio.muted)
                                return "off";
                            return Math.round(sink.audio.volume * 100) + "%";
                        }
                        color: audioModule.isMuted ? Theme.muted : Theme.text
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: audioMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                        onClicked: function(mouse) {
                            const sink = Pipewire.defaultAudioSink;
                            if (mouse.button === Qt.LeftButton) {
                                BarPopups.toggle(soundPanel);
                            } else if ((mouse.button === Qt.RightButton
                                        || mouse.button === Qt.MiddleButton) && sink && sink.audio) {
                                sink.audio.muted = !sink.audio.muted;
                            }
                        }

                        onWheel: function(wheel) {
                            const sink = Pipewire.defaultAudioSink;
                            if (!sink || !sink.audio)
                                return;

                            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                            sink.audio.volume = Math.max(0, Math.min(1, sink.audio.volume + step));
                            wheel.accepted = true;
                        }
                    }
                }

                NotificationIndicator {
                    id: notificationModule
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: BarPopups.toggle(notificationCenter)
                }
            }

            BarTab {
                id: powerTab
                anchors.right: parent.right
                anchors.top: parent.top
                leftEdge: true

                BarIconButton {
                    id: powerModule
                    glyph: Theme.icons.power
                    accent: Theme.love
                    onClicked: {
                        BarPopups.toggle(powerPanel);
                    }
                }
            }

            NetworkPanel {
                id: networkPanel
                anchorWindow: barWindow
                anchorItem: networkModule
            }

            SoundPanel {
                id: soundPanel
                anchorWindow: barWindow
                anchorItem: audioModule
            }

            CalendarPanel {
                id: calendarPanel
                anchorWindow: barWindow
                anchorItem: clockModule
            }

            PowerPanel {
                id: powerPanel
                anchorWindow: barWindow
                anchorItem: powerModule
            }

            BatteryPanel {
                id: batteryPanel
                anchorWindow: barWindow
                anchorItem: batteryModule
                batteryPercent: root.batteryPercent
                batteryStatus: root.batteryStatus
                batteryModel: root.batteryModel

            }

            BluetoothPanel {
                id: bluetoothPanel
                anchorWindow: barWindow
                anchorItem: bluetoothModule
            }

            SystemMonitorPanel {
                id: systemMonitorPanel
                anchorWindow: barWindow
                anchorItem: cpuModule
            }

            NotificationCenter {
                id: notificationCenter
                anchorWindow: barWindow
                anchorItem: notificationModule
            }

            AppLauncher {
                id: appLauncher
                anchorWindow: barWindow

                Component.onCompleted: {
                    root.registerAppLauncher(appLauncher);
                }

                Component.onDestruction: {
                    root.unregisterAppLauncher(appLauncher);
                }
            }
        }
    }
}
