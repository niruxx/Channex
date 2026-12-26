import QtQuick
import QtQuick.Templates as T
import io.github.niruxx.Channex

T.Menu {
    id: menu

    margins: 8
    padding: 5
    overlap: 2
    implicitWidth: Math.max(190, contentItem.implicitWidth + leftPadding + rightPadding)
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding
    delegate: IrisMenuItem {}

    contentItem: ListView {
        implicitWidth: {
            let widest = 0
            for (let i = 0; i < menu.count; i++)
                widest = Math.max(widest, menu.itemAt(i)?.implicitWidth ?? 0)
            return widest
        }
        implicitHeight: contentHeight
        model: menu.contentModel
        currentIndex: menu.currentIndex
        interactive: contentHeight > height
        clip: interactive
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: IrisScrollBar {}
    }
    background: Rectangle {
        color: Theme.elevated
        radius: Theme.radiusM
        border.color: Theme.border
    }
    enter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast } }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
}
