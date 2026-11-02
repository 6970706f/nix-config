import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.modules.bar
import qs.services

BarPopup {
    id: root

    property string activeTab: "cpu"

    implicitWidth: 390
    implicitHeight: 524

    function openFor(tab) {
        activeTab = tab === "memory" ? "memory" : "cpu";
        visible = true;
    }

    function togglePanel(tab) {
        const requestedTab = tab === "memory" ? "memory" : "cpu";
        if (visible && activeTab === requestedTab) {
            closePanel();
            return;
        }
        openFor(requestedTab);
    }

    function formatMemory(kilobytes) {
        const value = Math.max(0, Number(kilobytes) || 0);
        if (value >= 1048576)
            return (value / 1048576).toFixed(1) + " GiB";
        if (value >= 1024)
            return Math.round(value / 1024) + " MiB";
        return Math.round(value) + " KiB";
    }

    function formatUptime(seconds) {
        const value = Math.max(0, Number(seconds) || 0);
        const days = Math.floor(value / 86400);
        const hours = Math.floor((value % 86400) / 3600);
        const minutes = Math.floor((value % 3600) / 60);
        if (days > 0)
            return days + "d " + hours + "h";
        if (hours > 0)
            return hours + "h " + minutes + "m";
        return minutes + "m";
    }

    Timer {
        interval: 1500
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: SystemMetrics.refreshDetails()
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.closePanel()
    }

    PanelSurface {
        id: outerBorder
        window: root
        accent: Theme.iris

        Column {
            id: contentColumn
            anchors.fill: parent
            spacing: 10

            PanelHeader {
                glyph: root.activeTab === "cpu" ? Theme.icons.cpu : Theme.icons.memory
                accent: Theme.iris
                title: "System monitor"
                subtitle: "Up " + root.formatUptime(SystemMetrics.uptimeSeconds) + "  ·  " + SystemMetrics.processCount + " processes"

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Live"
                    color: Theme.subtle
                    font.pixelSize: 11
                }
            }

            SegmentTabs {
                id: tabBar
                accent: Theme.iris
                current: root.activeTab
                tabs: [
                    { key: "cpu", label: "CPU" },
                    { key: "memory", label: "Memory" }
                ]
                onPicked: function(key) { root.activeTab = key; }
            }

            Column {
                id: cpuPage
                visible: root.activeTab === "cpu"
                width: parent.width
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: 100
                    color: Theme.surface

                    UiText {
                        id: cpuValue
                        x: 12
                        y: 12
                        width: 84
                        text: SystemMetrics.cpuUsage + "%"
                        color: Theme.levelColor(SystemMetrics.cpuUsage, Theme.text)
                        font.pixelSize: 30
                    }

                    Column {
                        anchors.left: cpuValue.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: cpuValue.verticalCenter
                        spacing: 3

                        UiText {
                            width: parent.width
                            text: "Total CPU usage"
                            font.pixelSize: 14
                        }

                        UiText {
                            width: parent.width
                            text: SystemMetrics.cpuModel
                            color: Theme.subtle
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        UiText {
                            width: parent.width
                            text: SystemMetrics.cpuFrequencyMhz > 0
                                ? "Average " + SystemMetrics.cpuFrequencyMhz + " MHz"
                                : "CPU frequency unavailable"
                            color: Theme.subtle
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    MeterBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        value: SystemMetrics.cpuUsage / 100
                        accent: Theme.levelColor(SystemMetrics.cpuUsage, Theme.iris)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { label: "Cores", value: String(SystemMetrics.cpuCores) },
                            { label: "Load 1m", value: SystemMetrics.load1.toFixed(2) },
                            { label: "Load 5m", value: SystemMetrics.load5.toFixed(2) },
                            { label: "Load 15m", value: SystemMetrics.load15.toFixed(2) }
                        ]

                        delegate: StatTile {
                            required property var modelData
                            width: (parent.width - 24) / 4
                            label: modelData.label
                            value: modelData.value
                        }
                    }
                }

                UiText {
                    height: 16
                    text: "Top processes by CPU"
                    color: Theme.subtle
                    font.pixelSize: 11
                }

                Column {
                    width: parent.width
                    spacing: 1

                    Repeater {
                        model: SystemMetrics.topCpuProcesses

                        delegate: ProcessRow {
                            required property var modelData
                            pid: modelData.pid
                            name: String(modelData.name || "unknown")
                            percent: Number(modelData.cpu)
                            memory: root.formatMemory(modelData.rss)
                            accent: Theme.iris
                        }
                    }

                    UiText {
                        visible: SystemMetrics.topCpuProcesses.length === 0
                        width: parent.width
                        height: 22
                        text: "Waiting for process data…"
                        color: Theme.subtle
                        font.pixelSize: 11
                    }
                }
            }

            Column {
                id: memoryPage
                visible: root.activeTab === "memory"
                width: parent.width
                spacing: 10

                Rectangle {
                    width: parent.width
                    height: 100
                    color: Theme.surface

                    UiText {
                        id: memoryValue
                        x: 12
                        y: 12
                        width: 84
                        text: SystemMetrics.memoryUsage + "%"
                        color: Theme.levelColor(SystemMetrics.memoryUsage, Theme.text)
                        font.pixelSize: 30
                    }

                    Column {
                        anchors.left: memoryValue.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: memoryValue.verticalCenter
                        spacing: 3

                        UiText {
                            width: parent.width
                            text: root.formatMemory(SystemMetrics.memUsedKb) + " in use"
                            font.pixelSize: 14
                        }

                        UiText {
                            width: parent.width
                            text: "of " + root.formatMemory(SystemMetrics.memTotalKb) + " RAM"
                            color: Theme.subtle
                            font.pixelSize: 10
                        }

                        UiText {
                            width: parent.width
                            text: "Root disk " + root.formatMemory(SystemMetrics.diskUsedKb) + " / "
                                + root.formatMemory(SystemMetrics.diskTotalKb) + "  ·  " + SystemMetrics.diskPercent
                            color: Theme.subtle
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    MeterBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        value: SystemMetrics.memoryUsage / 100
                        accent: Theme.levelColor(SystemMetrics.memoryUsage, Theme.iris)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { label: "Available", value: root.formatMemory(SystemMetrics.memAvailableKb) },
                            { label: "Free", value: root.formatMemory(SystemMetrics.memFreeKb) },
                            { label: "Cache", value: root.formatMemory(SystemMetrics.memCachedKb) }
                        ]

                        delegate: StatTile {
                            required property var modelData
                            width: (parent.width - 16) / 3
                            label: modelData.label
                            value: modelData.value
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 16

                    UiText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Top processes by memory"
                        color: Theme.subtle
                        font.pixelSize: 11
                    }

                    MeterBar {
                        anchors.right: swapLabel.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 5
                        accent: Theme.iris
                        value: SystemMetrics.swapTotalKb > 0
                            ? (SystemMetrics.swapTotalKb - SystemMetrics.swapFreeKb) / SystemMetrics.swapTotalKb
                            : 0
                    }

                    UiText {
                        id: swapLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Swap " + root.formatMemory(Math.max(0, SystemMetrics.swapTotalKb - SystemMetrics.swapFreeKb))
                            + " / " + root.formatMemory(SystemMetrics.swapTotalKb)
                        color: Theme.subtle
                        font.pixelSize: 10
                    }
                }

                Column {
                    width: parent.width
                    spacing: 1

                    Repeater {
                        model: SystemMetrics.topMemoryProcesses

                        delegate: ProcessRow {
                            required property var modelData
                            pid: modelData.pid
                            name: String(modelData.name || "unknown")
                            percent: Number(modelData.mem)
                            memory: root.formatMemory(modelData.rss)
                            accent: Theme.iris
                        }
                    }

                    UiText {
                        visible: SystemMetrics.topMemoryProcesses.length === 0
                        width: parent.width
                        height: 22
                        text: "Waiting for process data…"
                        color: Theme.subtle
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
