import QtQuick
import io.github.niruxx.Channex

/// A comment's text. The markup comes from `Comment::to_html`, which only
/// ever writes its own tags around escaped text.
TextEdit {
    id: body

    property string html
    signal hovered(string link)

    readonly property color cover: Theme.mix(Theme.background, Theme.text, 0.32)
    readonly property string sheet: "<style>"
        + "a { color: " + Theme.link + "; }"
        + ".g { color: " + Theme.quote + "; }"
        + ".d { color: " + Theme.textMuted + "; text-decoration: line-through; }"
        + ".s { color: " + cover + "; background-color: " + cover + "; text-decoration: none; }"
        + ".r { background-color: " + Theme.surface + "; }"
        + "p, div { line-height: 122%; }"
        + "</style>"

    text: sheet + "<div>" + html + "</div>"
    textFormat: TextEdit.RichText
    readOnly: true
    selectByMouse: true
    activeFocusOnPress: false
    wrapMode: TextEdit.Wrap
    color: Theme.text
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentText
    font.pixelSize: Theme.fontBody
    onLinkHovered: link => hovered(link)
    Accessible.role: Accessible.Paragraph

    HoverHandler {
        cursorShape: body.hoveredLink ? Qt.PointingHandCursor : Qt.IBeamCursor
    }
}
