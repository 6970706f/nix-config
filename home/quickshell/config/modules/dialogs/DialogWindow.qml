import Quickshell
import Quickshell.Wayland
import QtQuick

// A question (DialogCard) in the middle of a screen, over everything else.
PanelWindow {
    id: root

    property alias glyph: card.glyph
    property alias title: card.title
    property alias message: card.message
    property alias cancelLabel: card.cancelLabel
    property alias acceptLabel: card.acceptLabel
    property alias busy: card.busy
    default property alias content: card.content
    readonly property alias focusedAnswer: card.focusedAnswer

    signal cancelled()
    signal accepted()

    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dialog"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    DialogCard {
        id: card
        onCancelled: root.cancelled()
        onAccepted: root.accepted()
    }
}
