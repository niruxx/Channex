import QtQuick
import QtQuick.Window

/// Lets the compositor resize a window that has no frame of its own.
Item {
    id: edges

    required property Window window
    readonly property int grip: 5

    Repeater {
        model: [
            { edge: Qt.TopEdge, shape: Qt.SizeVerCursor },
            { edge: Qt.BottomEdge, shape: Qt.SizeVerCursor },
            { edge: Qt.LeftEdge, shape: Qt.SizeHorCursor },
            { edge: Qt.RightEdge, shape: Qt.SizeHorCursor },
            { edge: Qt.TopEdge | Qt.LeftEdge, shape: Qt.SizeFDiagCursor },
            { edge: Qt.BottomEdge | Qt.RightEdge, shape: Qt.SizeFDiagCursor },
            { edge: Qt.TopEdge | Qt.RightEdge, shape: Qt.SizeBDiagCursor },
            { edge: Qt.BottomEdge | Qt.LeftEdge, shape: Qt.SizeBDiagCursor }
        ]
        MouseArea {
            required property var modelData
            readonly property int edge: modelData.edge
            readonly property bool across: edge & (Qt.LeftEdge | Qt.RightEdge)
            readonly property bool along: edge & (Qt.TopEdge | Qt.BottomEdge)
            readonly property int size: across && along ? edges.grip * 2 : edges.grip

            visible: edges.enabled
            x: edge & Qt.RightEdge ? edges.width - size : 0
            y: edge & Qt.BottomEdge ? edges.height - size : 0
            width: across ? size : edges.width
            height: along ? size : edges.height
            cursorShape: modelData.shape
            onPressed: edges.window.startSystemResize(edge)
        }
    }
}
