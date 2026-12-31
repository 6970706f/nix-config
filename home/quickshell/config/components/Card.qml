import QtQuick
import qs.style

// A filled group on a panel or page. Its height follows its content.
Rectangle {
    id: root

    property int padding: 10
    default property alias content: body.data

    width: parent ? parent.width : 0
    implicitHeight: body.childrenRect.height + root.padding * 2
    height: implicitHeight
    radius: Tokens.radiusCard
    color: Theme.card

    Item {
        id: body
        x: root.padding
        y: root.padding
        width: parent.width - root.padding * 2
        height: childrenRect.height
    }
}
