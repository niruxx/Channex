import QtQuick
import io.github.niruxx.Channex

/// A site's own icon, or its initials.
Item {
    id: icon

    property var site

    implicitWidth: 20
    implicitHeight: 20

    Rectangle {
        anchors.fill: parent
        visible: !picture.ready
        radius: Theme.radiusS
        color: Theme.selected
        IrisText {
            anchors.centerIn: parent
            text: icon.site?.initials ?? ""
            font { pixelSize: 10; weight: Font.Bold }
        }
    }
    IrisMediaThumbnail {
        id: picture
        anchors.fill: parent
        visible: ready
        fit: true
        url: icon.site?.favicon ?? ""
        radius: 0
    }
}
