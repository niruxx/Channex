import QtQuick
import QtQuick.Shapes
import io.github.niruxx.Channex

/// A softly curved divider.
Item {
    id: line

    implicitHeight: 10
    Accessible.ignored: true

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: 0.5
        ShapePath {
            strokeWidth: 1.2
            strokeColor: Theme.accent
            fillColor: "transparent"
            startX: 8
            startY: line.height / 2
            PathCubic {
                x: line.width - 8
                y: line.height / 2
                control1X: line.width * 0.35
                control1Y: -line.height
                control2X: line.width * 0.65
                control2Y: line.height * 2
            }
        }
    }
}
