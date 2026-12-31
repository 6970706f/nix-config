import QtQuick
import QtQuick.Shapes
import qs.style

// The piece that joins a surface to a screen edge with an inward curve: a square with a quarter
// circle cut out of it. Unflipped, the fill hugs the top-right corner, as it does on the left
// side of something hanging from the top edge; flipX and flipY mirror it.
Item {
    id: root

    property int radius: Tokens.panelPadding
    property color color: Theme.background
    property bool flipX: false
    property bool flipY: false

    width: root.radius
    height: root.radius

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.flipX ? -1 : 1
            yScale: root.flipY ? -1 : 1
        }

        ShapePath {
            strokeWidth: -1
            fillColor: root.color
            startX: 0
            startY: 0

            PathLine { x: root.radius; y: 0 }
            PathLine { x: root.radius; y: root.radius }
            PathArc {
                x: 0
                y: 0
                radiusX: root.radius
                radiusY: root.radius
                direction: PathArc.Counterclockwise
            }
        }
    }
}
