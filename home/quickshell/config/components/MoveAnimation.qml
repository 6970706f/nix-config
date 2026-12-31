import QtQuick
import qs.style

// opening, closing and moving
NumberAnimation {
    duration: Tokens.durationMove
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Tokens.ease
}
