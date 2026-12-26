import QtQuick
import io.github.niruxx.Channex

/// Cut, copy and paste for a text field.
IrisMenu {
    id: menu

    required property var target

    IrisMenuItem { text: qsTr("Cut"); enabled: menu.target.selectedText !== ""; onTriggered: menu.target.cut() }
    IrisMenuItem { text: qsTr("Copy"); enabled: menu.target.selectedText !== ""; onTriggered: menu.target.copy() }
    IrisMenuItem { text: qsTr("Paste"); enabled: menu.target.canPaste; onTriggered: menu.target.paste() }
    IrisMenuSeparator {}
    IrisMenuItem { text: qsTr("Select All"); enabled: menu.target.length > 0; onTriggered: menu.target.selectAll() }
}
