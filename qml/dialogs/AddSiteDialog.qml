import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

IrisDialog {
    id: dialog

    property string problem
    property bool detecting: false
    property int serial: 0
    onClosed: { ++serial; detecting = false }

    Connections {
        target: Backend
        function onSiteDetected(request, result) {
            if (request !== dialog.serial || !dialog.visible) return
            dialog.detecting = false
            if (result.error) {
                dialog.problem = result.error
                return
            }
            if (result.preset) {
                dialog.close()
                App.openSite(result.preset)
                App.toast(qsTr("%1 is already built in").arg(result.name))
                return
            }
            engine.current = result.engine
            if (!name.text.trim()) name.text = result.name
            dialog.add()
        }
    }

    title: qsTr("Add Site")
    subtitle: qsTr("Enter a site’s base URL to detect its API, or choose an engine manually.")

    function start() {
        name.clear()
        address.text = "https://"
        engine.current = "auto"
        layout.current = "board-dirs"
        thumbs.current = "jpg"
        nsfw.checked = true
        problem = ""
        open()
        address.forceActiveFocus()
    }

    function add() {
        if (detecting) return
        if (engine.current === "auto") {
            const base = address.text.trim().replace(/\/+$/, "")
            const match = Backend.directory().find(e => (e.engine || e.preset) &&
                ((e.origin && e.origin === base) || e.url.replace(/\/+$/, "") === base))
            if (match && (!name.text.trim() || match.preset)) {
                const id = Backend.addDirectorySite(match.url)
                if (id) { close(); App.openSite(id); return }
            }
            problem = ""
            detecting = true
            Backend.detectSite(address.text, ++serial)
            return
        }
        const result = Backend.addSite({
            name: name.text, address: address.text, engine: engine.current,
            layout: layout.current, thumbs: thumbs.current, nsfw: nsfw.checked
        })
        problem = result.error ?? ""
        if (result.id) {
            close()
            App.toast(qsTr("Added %1").arg(name.text.trim()))
            // Backend.sites updates on the next event loop turn.
            if (result.booru) App.openBoard(result.id, "posts")
            else App.openSite(result.id)
        }
    }

    IrisTextField { id: name; enabled: !dialog.detecting; objectName: "siteName"; Layout.fillWidth: true; placeholderText: engine.current === "auto" ? qsTr("Name (optional)") : qsTr("Name"); onAccepted: dialog.add() }
    IrisTextField {
        id: address
        enabled: !dialog.detecting
        objectName: "siteAddress"
        Layout.fillWidth: true
        label: qsTr("Address")
        placeholderText: "https://example.org"
        inputMethodHints: Qt.ImhUrlCharactersOnly
        onAccepted: dialog.add()
    }
    FormRow {
        label: qsTr("Engine")
        note: qsTr("Automatic detection checks public API endpoints")
        IrisComboBox {
            id: engine
            objectName: "siteEngine"
            label: qsTr("Engine")
            enabled: !dialog.detecting
            model: [
                { id: "auto", name: qsTr("Automatic") },
                { id: "yotsuba", name: qsTr("4chan-Style") },
                { id: "lynxchan", name: "LynxChan" },
                { id: "danbooru", name: "Danbooru" },
                { id: "dapi", name: "Gelbooru / DAPI" },
                { id: "moebooru", name: "Moebooru" },
                { id: "philomena", name: "Philomena" },
                { id: "e621", name: "e621" }
            ]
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
        IrisButton { objectName: "siteAdd"; primary: true; enabled: !dialog.detecting; text: dialog.detecting ? qsTr("Detecting…") : qsTr("Add"); onClicked: dialog.add() }
    ]
}
