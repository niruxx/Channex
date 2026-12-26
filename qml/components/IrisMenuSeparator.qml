import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.MenuSeparator {
    implicitHeight: 9
    implicitWidth: 100
    contentItem: Item {
        Rectangle {
            anchors { left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 6; verticalCenter: parent.verticalCenter }
            height: 1
            color: Theme.border
        }
    }
}
