import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.services
import qs.style

PanelPage {
    id: root

    property string activeTab: "cpu"

    implicitHeight: 524

    Timer {
        interval: 1500
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: SystemMetrics.refreshDetails()
    }

    PanelSurface {
        id: outerBorder
        window: root
        accent: Theme.accent

        Column {
            id: contentColumn
            anchors.fill: parent
            spacing: 10

            PanelHeader {
                showBack: true
                onBackClicked: root.backRequested()
                glyph: root.activeTab === "cpu" ? Icons.cpu : (root.activeTab === "disk" ? Icons.disk : Icons.memory)
                accent: Theme.accent
                title: "System monitor"
                subtitle: "Up " + SystemMetrics.formatUptime(SystemMetrics.uptimeSeconds) + "  ·  " + SystemMetrics.processCount + " processes"

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Live"
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }
            }

            SegmentTabs {
                id: tabBar
                accent: Theme.accent
                current: root.activeTab
                tabs: [
                    { key: "cpu", label: "CPU" },
                    { key: "memory", label: "Memory" },
                    { key: "disk", label: "Disk" }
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
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    UiText {
                        id: cpuValue
                        x: 12
                        y: 12
                        width: 84
                        text: SystemMetrics.cpuUsage + "%"
                        color: Theme.levelColor(SystemMetrics.cpuUsage, Theme.text)
                        font.pixelSize: Tokens.fontDisplay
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
                            font.pixelSize: Tokens.fontMedium
                        }

                        UiText {
                            width: parent.width
                            text: SystemMetrics.cpuModel
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }

                        UiText {
                            width: parent.width
                            text: SystemMetrics.cpuFrequencyMhz > 0
                                ? "Average " + SystemMetrics.cpuFrequencyMhz + " MHz"
                                : "CPU frequency unavailable"
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    MeterBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        value: SystemMetrics.cpuUsage / 100
                        accent: Theme.levelColor(SystemMetrics.cpuUsage, Theme.accent)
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
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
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
                            memory: SystemMetrics.formatMemory(modelData.rss)
                            accent: Theme.accent
                        }
                    }

                    UiText {
                        visible: SystemMetrics.topCpuProcesses.length === 0
                        width: parent.width
                        height: 22
                        text: "Waiting for process data…"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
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
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    UiText {
                        id: memoryValue
                        x: 12
                        y: 12
                        width: 84
                        text: SystemMetrics.memoryUsage + "%"
                        color: Theme.levelColor(SystemMetrics.memoryUsage, Theme.text)
                        font.pixelSize: Tokens.fontDisplay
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
                            text: SystemMetrics.formatMemory(SystemMetrics.memUsedKb) + " in use"
                            font.pixelSize: Tokens.fontMedium
                        }

                        UiText {
                            width: parent.width
                            text: "of " + SystemMetrics.formatMemory(SystemMetrics.memTotalKb) + " RAM"
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                        }

                        UiText {
                            width: parent.width
                            text: "Root disk " + SystemMetrics.formatMemory(SystemMetrics.diskUsedKb) + " / "
                                + SystemMetrics.formatMemory(SystemMetrics.diskTotalKb) + "  ·  " + SystemMetrics.diskPercent
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    MeterBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        value: SystemMetrics.memoryUsage / 100
                        accent: Theme.levelColor(SystemMetrics.memoryUsage, Theme.accent)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { label: "Available", value: SystemMetrics.formatMemory(SystemMetrics.memAvailableKb) },
                            { label: "Free", value: SystemMetrics.formatMemory(SystemMetrics.memFreeKb) },
                            { label: "Cache", value: SystemMetrics.formatMemory(SystemMetrics.memCachedKb) }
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
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }

                    MeterBar {
                        anchors.right: swapLabel.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40
                        height: 5
                        accent: Theme.accent
                        value: SystemMetrics.swapTotalKb > 0
                            ? (SystemMetrics.swapTotalKb - SystemMetrics.swapFreeKb) / SystemMetrics.swapTotalKb
                            : 0
                    }

                    UiText {
                        id: swapLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Swap " + SystemMetrics.formatMemory(Math.max(0, SystemMetrics.swapTotalKb - SystemMetrics.swapFreeKb))
                            + " / " + SystemMetrics.formatMemory(SystemMetrics.swapTotalKb)
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontCaption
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
                            memory: SystemMetrics.formatMemory(modelData.rss)
                            accent: Theme.accent
                        }
                    }

                    UiText {
                        visible: SystemMetrics.topMemoryProcesses.length === 0
                        width: parent.width
                        height: 22
                        text: "Waiting for process data…"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }
                }
            }

            Column {
                id: diskPage
                visible: root.activeTab === "disk"
                width: parent.width
                spacing: 10

                readonly property int usage: parseInt(SystemMetrics.diskPercent, 10) || 0

                Rectangle {
                    width: parent.width
                    height: 100
                    color: Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    UiText {
                        id: diskValue
                        x: 12
                        y: 12
                        width: 84
                        text: SystemMetrics.diskPercent
                        color: Theme.levelColor(diskPage.usage, Theme.text)
                        font.pixelSize: Tokens.fontDisplay
                    }

                    Column {
                        anchors.left: diskValue.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: diskValue.verticalCenter
                        spacing: 3

                        UiText {
                            width: parent.width
                            text: SystemMetrics.formatMemory(SystemMetrics.diskUsedKb) + " in use"
                            font.pixelSize: Tokens.fontMedium
                        }

                        UiText {
                            width: parent.width
                            text: "of " + SystemMetrics.formatMemory(SystemMetrics.diskTotalKb) + " on /"
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                        }

                        UiText {
                            width: parent.width
                            text: SystemMetrics.diskDevice.length > 0
                                ? SystemMetrics.diskDevice + "  ·  " + SystemMetrics.diskType
                                : "Device unavailable"
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    MeterBar {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 12
                        value: diskPage.usage / 100
                        accent: Theme.levelColor(diskPage.usage, Theme.accent)
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { label: "Free", value: SystemMetrics.formatMemory(SystemMetrics.diskAvailableKb) },
                            { label: "Read", value: SystemMetrics.formatRate(SystemMetrics.diskReadRate) },
                            { label: "Write", value: SystemMetrics.formatRate(SystemMetrics.diskWriteRate) }
                        ]

                        delegate: StatTile {
                            required property var modelData
                            width: (parent.width - 16) / 3
                            label: modelData.label
                            value: modelData.value
                        }
                    }
                }

                UiText {
                    height: 16
                    text: "Mounted filesystems"
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }

                Column {
                    width: parent.width
                    spacing: 1

                    // same row as the process lists: mountpoint, device and type, use and size
                    Repeater {
                        model: SystemMetrics.mounts

                        delegate: ProcessRow {
                            required property var modelData
                            name: modelData.mountpoint
                            pid: modelData.device.replace(/^\/dev\//, "") + " · " + modelData.type
                            percent: modelData.percent
                            memory: SystemMetrics.formatMemory(modelData.totalKb)
                            accent: Theme.levelColor(modelData.percent, Theme.accent)
                        }
                    }

                    UiText {
                        visible: SystemMetrics.mounts.length === 0
                        width: parent.width
                        height: 22
                        text: "Waiting for disk data…"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }
                }
            }
        }
    }
}
