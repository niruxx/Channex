import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

IrisDialog {
    id: dialog

    property string problem

    title: qsTr("Add Site")
    subtitle: qsTr("Any imageboard with a 4chan-compatible JSON API (vichan, Lainchan, …) or running LynxChan.")

    function start() {
        name.clear()
        address.text = "https://"
        engine.current = "yotsuba"
        layout.current = "board-dirs"
        thumbs.current = "jpg"
        nsfw.checked = true
        problem = ""
        open()
        name.forceActiveFocus()
    }

    function add() {
        const result = Backend.addSite({
            name: name.text, address: address.text, engine: engine.current,
            layout: layout.current, thumbs: thumbs.current, nsfw: nsfw.checked
        })
        problem = result.error ?? ""
        if (result.id) {
            close()
            App.toast(qsTr("Added %1").arg(name.text.trim()))
            App.openSite(result.id)
        }
    }

    IrisTextField { id: name; objectName: "siteName"; Layout.fillWidth: true; placeholderText: qsTr("Name"); onAccepted: dialog.add() }
    IrisTextField {
        id: address
        objectName: "siteAddress"
        Layout.fillWidth: true
        label: qsTr("Address")
        placeholderText: "https://example.org"
        inputMethodHints: Qt.ImhUrlCharactersOnly
        onAccepted: dialog.add()
    }
    FormRow {
        label: qsTr("Engine")
        note: qsTr("vichan, Lainchan and 8kun are 4chan-style")
        IrisComboBox {
            id: engine
            objectName: "siteEngine"
            label: qsTr("Engine")
            model: [{ id: "yotsuba", name: qsTr("4chan-Style") }, { id: "lynxchan", name: "LynxChan" }]
            onChosen: id => current = id
        }
    }
    FormRow {
        visible: engine.current === "yotsuba"
        label: qsTr("Media Layout")
        note: qsTr("Where the site keeps its images")
        IrisComboBox {
            id: layout
            label: qsTr("Media Layout")
            model: [
                { id: "board-dirs", name: qsTr("Board Folders (vichan)") },
                { id: "flat-cdn", name: qsTr("Flat (4chan CDN)") },
                { id: "file-store", name: qsTr("File Store (8kun)") }
            ]
            onChosen: id => current = id
        }
    }
    FormRow {
        visible: engine.current === "yotsuba"
        label: qsTr("Thumbnail Format")
        IrisComboBox {
            id: thumbs
            label: qsTr("Thumbnail Format")
            model: [{ id: "jpg", name: "JPEG" }, { id: "png", name: "PNG" }]
            onChosen: id => current = id
        }
    }
    FormRow {
        label: qsTr("NSFW Site")
        note: qsTr("Blurs its images when that setting is on")
        IrisSwitch { id: nsfw; Accessible.name: qsTr("NSFW Site") }
    }
    IrisText {
        objectName: "siteProblem"
        visible: text !== ""
        Layout.fillWidth: true
        text: dialog.problem
        color: Theme.danger
        wrapMode: Text.Wrap
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }

    actions: [
        Item { Layout.fillWidth: true },
        IrisButton { text: qsTr("Cancel"); onClicked: dialog.close() },
        IrisButton { objectName: "siteAdd"; primary: true; text: qsTr("Add"); onClicked: dialog.add() }
    ]
}
