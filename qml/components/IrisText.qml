import QtQuick
import io.github.niruxx.Channex

/// Plain text. Names, subjects and file names come from other people, so
/// nothing here is ever read as markup.
Text {
    textFormat: Text.PlainText
    color: Theme.text
    font.pixelSize: Theme.fontBody
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    elide: wrapMode === Text.NoWrap ? Text.ElideRight : Text.ElideNone
}
