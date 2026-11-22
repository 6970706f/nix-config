import Quickshell
import Quickshell.Io
import QtQuick
import qs.components
import qs.style

PanelPage {
    id: root

    property bool confirmationVisible: false
    property string pendingAction: ""
    property bool actionBusy: false
    property string errorMessage: ""

    readonly property var actions: [
        { action: "lock", label: "Lock", icon: Icons.lock },
        { action: "suspend", label: "Suspend", icon: Icons.sleep },
        { action: "hibernate", label: "Hibernate", icon: Icons.hibernate },
        { action: "logout", label: "Log out", icon: Icons.logout },
        { action: "reboot", label: "Reboot", icon: Icons.restart },
        { action: "shutdown", label: "Shut down", icon: Icons.power }
    ]

    implicitHeight: (confirmationVisible
        ? (errorMessage.length > 0 ? 232 : 206)
        : 266)

    function actionName(action) {
        switch (action) {
        case "lock": return "Lock screen";
        case "suspend": return "Suspend";
        case "hibernate": return "Hibernate";
        case "logout": return "Log out";
        case "reboot": return "Reboot";
        case "shutdown": return "Shut down";
        default: return "This action";
        }
    }

    function actionDescription(action) {
        switch (action) {
        case "lock": return "Lock the current session.";
        case "suspend": return "Sleep until you wake the device.";
        case "hibernate": return "Requires hibernation support configured in the system.";
        case "logout": return "Close the current Hyprland session.";
        case "reboot": return "Restart the computer.";
        case "shutdown": return "Power off the computer.";
        default: return "The current session may be interrupted.";
        }
    }

    function commandForAction(action) {
        switch (action) {
        case "lock": return [Quickshell.shellPath("scripts/loginctl"), "lock-session"];
        case "suspend": return [Quickshell.shellPath("scripts/systemctl"), "suspend"];
        case "hibernate": return [Quickshell.shellPath("scripts/systemctl"), "hibernate"];
        case "logout": return [Quickshell.shellPath("scripts/hyprctl"), "dispatch", "hl.dsp.exit()"];
        case "reboot": return [Quickshell.shellPath("scripts/systemctl"), "reboot"];
        case "shutdown": return [Quickshell.shellPath("scripts/systemctl"), "poweroff"];
        default: return [];
        }
    }

    onVisibleChanged: {
        root.confirmationVisible = false;
        root.errorMessage = "";
        if (!root.actionBusy)
            root.pendingAction = "";
    }

    function requestConfirmation(action) {
        if (actionBusy)
            return;
        pendingAction = action;
        errorMessage = "";
        confirmationVisible = true;
    }

    function cancelConfirmation() {
        confirmationVisible = false;
        pendingAction = "";
        errorMessage = "";
    }

    function executePendingAction() {
        if (actionBusy || commandForAction(pendingAction).length === 0)
            return;

        errorMessage = "";
        actionBusy = true;
        actionProcess.running = true;
    }

    Process {
        id: actionProcess
        command: root.commandForAction(root.pendingAction)

        stdout: StdioCollector {
            id: actionOutput
        }

        stderr: StdioCollector {
            id: actionErrors
        }

        onExited: function(exitCode, exitStatus) {
            root.actionBusy = false;
            const dispatchFailed = root.pendingAction === "logout"
                && !String(actionOutput.text || "").startsWith("ok");
            if (exitCode === 0 && !dispatchFailed) {
                root.errorMessage = "";
                if (root.visible)
                    root.closeRequested();
            } else {
                const details = String(actionErrors.text || actionOutput.text || "").trim();
                root.errorMessage = details.length > 0
                    ? details.split(/\r?\n/)[0]
                    : "The command failed. Check system permissions and configuration.";
                if (root.visible)
                    root.confirmationVisible = true;
                else
                    root.pendingAction = "";
            }
        }
    }

    function accentFor(action) {
        switch (action) {
        case "logout":
        case "reboot":
        case "shutdown":
            return Theme.error;
        default:
            return Theme.accent;
        }
    }

    function glyphFor(action) {
        for (let i = 0; i < root.actions.length; i++) {
            if (root.actions[i].action === action)
                return root.actions[i].icon;
        }
        return Icons.power;
    }

    PanelSurface {
        id: outerBorder
        window: root
        accent: root.confirmationVisible ? root.accentFor(root.pendingAction) : Theme.error

        Column {
            id: contentColumn
            anchors.fill: parent
            spacing: 14

            PanelHeader {
                showBack: true
                onBackClicked: {
                    if (root.confirmationVisible)
                        root.cancelConfirmation();
                    else
                        root.backRequested();
                }
                glyph: root.confirmationVisible ? root.glyphFor(root.pendingAction) : Icons.power
                accent: root.confirmationVisible ? root.accentFor(root.pendingAction) : Theme.error
                title: root.confirmationVisible ? "Confirm action" : "Power"
                subtitle: root.actionBusy ? "Working…" : (root.confirmationVisible ? "" : "Select an action to continue")
            }

            Grid {
                id: optionsColumn
                visible: !root.confirmationVisible
                width: parent.width
                columns: 3
                spacing: 8

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: optionRow
                        required property var modelData
                        readonly property color tileAccent: root.accentFor(modelData.action)

                        width: (optionsColumn.width - optionsColumn.spacing * 2) / 3
                        height: 86
                        color: optionMouse.containsMouse ? Theme.tint(tileAccent, Tokens.hoverTint) : Theme.surface
                        border.width: Tokens.borderWidth
                        border.color: Theme.border

                        Column {
                            anchors.centerIn: parent
                            spacing: 7

                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: optionRow.modelData.icon
                                color: optionRow.tileAccent
                                font.pixelSize: Tokens.fontDisplaySmall
                            }

                            UiText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: optionRow.modelData.label
                                font.pixelSize: Tokens.fontSmall
                            }
                        }

                        MouseArea {
                            id: optionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton
                            enabled: !root.actionBusy
                            onClicked: root.requestConfirmation(optionRow.modelData.action)
                        }
                    }
                }
            }

            Column {
                visible: root.confirmationVisible
                width: parent.width
                spacing: 12

                Column {
                    width: parent.width
                    spacing: 4

                    UiText {
                        width: parent.width
                        text: root.actionName(root.pendingAction) + "?"
                        font.pixelSize: Tokens.fontGlyph
                        wrapMode: Text.WordWrap
                    }

                    UiText {
                        width: parent.width
                        text: root.actionDescription(root.pendingAction)
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                        wrapMode: Text.WordWrap
                    }
                }

                UiText {
                    width: parent.width
                    visible: root.errorMessage.length > 0
                    text: root.errorMessage
                    color: Theme.error
                    font.pixelSize: Tokens.fontSmall
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Row {
                    width: parent.width
                    spacing: 8

                    SoftButton {
                        width: (parent.width - parent.spacing) / 2
                        implicitHeight: 38
                        label: "Cancel"
                        enabled: !root.actionBusy
                        onClicked: root.cancelConfirmation()
                    }

                    SoftButton {
                        width: (parent.width - parent.spacing) / 2
                        implicitHeight: 38
                        label: root.actionBusy ? "Running…" : "Confirm"
                        variant: "accent"
                        accent: root.accentFor(root.pendingAction)
                        enabled: !root.actionBusy
                        onClicked: root.executePendingAction()
                    }
                }
            }
        }
    }
}
