import QtQuick
import qs.style

Item {
    width: parent ? parent.width : 0
    height: 9

    Rectangle {
        x: 8
        y: 4
        width: parent.width - 16
        height: Tokens.borderWidth
        color: Theme.line
    }
}
