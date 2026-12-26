import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

IrisDialog {
    id: dialog

    title: qsTr("Add a Tag Search")
    subtitle: qsTr("Enter a tag or a space-separated tag search.")
    preferredWidth: 420

    function start() {
        entry.clear()
        open()
        entry.forceActiveFocus()
    }

    function add() {
        if (!entry.text.trim())
            return
        Backend.addTag(App.siteId, entry.text)
        close()
    }

    IrisTextField { id: entry; objectName: "tagEntry"; Layout.fillWidth: true; placeholderText: qsTr("For example, blue_hair"); onAccepted: dialog.add() }
    actions: [
        Item { Layout.fillWidth: true },
        IrisButton { text: qsTr("Cancel"); onClicked: dialog.close() },
        IrisButton { objectName: "tagAdd"; primary: true; enabled: entry.text.trim() !== ""; text: qsTr("Add"); onClicked: dialog.add() }
    ]
}
