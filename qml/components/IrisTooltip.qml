import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.ToolTip {
    id: tip

    x: parent ? Math.round((parent.width - width) / 2) : 0
    y: parent ? parent.height + 6 : 0
    margins: 6
    padding: 7
    leftPadding: 10
    rightPadding: 10
    delay: 500
    implicitWidth: Math.min(360, contentItem.implicitWidth + leftPadding + rightPadding)
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent

    contentItem: IrisText {
        text: tip.text
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.Wrap
    }
    background: Rectangle {
        color: Theme.elevated
        radius: Theme.radiusS
        border.color: Theme.border
    }
    transformOrigin: T.Popup.Top
    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
        NumberAnimation { property: "scale"; from: Theme.animated ? 0.94 : 1; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
}
