import QtQuick
import QtQuick.Window
import io.github.niruxx.Channex

/// One of the app's line icons (data/icons/ui), in any color.
Image {
    id: icon

    property string name
    property color color: Theme.textSecondary
    property int size: 18

    width: size
    height: size
    source: name ? "image://icon/" + name + "/" + Theme.hex(color) + "/" + Math.round(size * Screen.devicePixelRatio) : ""
    sourceSize: Qt.size(size * Screen.devicePixelRatio, size * Screen.devicePixelRatio)
    fillMode: Image.PreserveAspectFit
    Accessible.ignored: true
    // One icon turning into another, like a bookmark being filled.
    Pop { target: icon; value: icon.name }
}
