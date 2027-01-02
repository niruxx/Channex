import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import QtQuick.Window
import io.github.niruxx.Channex

IrisDialog {
    id: dialog
    title: qsTr("AllChans")
    preferredWidth: 650
    subtitle: qsTr("Add a native site to your sidebar or open its web page. Web pages can show unblurred content.")
    readonly property var entries: Backend.directory()
    readonly property bool webAvailable: parent?.Window.window?.webAvailable ?? false
    function start() {
        search.clear()
        filter.current = "available"
        open()
        search.forceActiveFocus()
    }
    RowLayout {
        Layout.fillWidth: true
        IrisTextField {
            id: search
            objectName: "directorySearch"
            Layout.fillWidth: true
            placeholderText: qsTr("Search by name or domain")
            onTextChanged: list.positionViewAtBeginning()
        }
        IrisComboBox {
            id: filter
            label: qsTr("Site availability")
            model: [
                { id: "available", name: qsTr("Responding") },
                { id: "native", name: qsTr("Native") },
                { id: "all", name: qsTr("All entries") }
            ]
            onChosen: id => { current = id; list.positionViewAtBeginning() }
        }
    }
    ListView {
        id: list
        objectName: "directorySites"
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(165, Math.min(440, (dialog.parent?.height ?? 700) - 280))
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        T.ScrollBar.vertical: IrisScrollBar {}
        model: {
            const needle = search.text.trim().toLowerCase()
            return dialog.entries.filter(e => {
                if (filter.current === "native" && !e.engine && !e.preset) return false
                if (filter.current === "available" && !e.preset && e.status !== 200 && e.status !== 403) return false
                return (e.name + " " + e.url).toLowerCase().includes(needle)
            })
        }
        IrisText { anchors.centerIn: parent; visible: list.count === 0; text: qsTr("No matching sites") }
        delegate: RowLayout {
            id: row
            required property var modelData
            readonly property var entry: modelData
            readonly property var known: (Backend.sites ?? []).find(s => s.id === entry.preset || s.address === entry.origin)
            width: list.width - 12
            height: 62
            spacing: Theme.spaceS
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 2
                IrisText { Layout.fillWidth: true; text: row.entry.name; font.weight: Font.DemiBold }
                IrisText {
                    Layout.fillWidth: true
                    font.pixelSize: Theme.fontSmall
                    color: Theme.textMuted
                    text: {
                        const e = row.entry
                        const status = e.preset ? qsTr("Built in") : e.engine === "yotsuba" ? "vichan" :
                            e.engine === "lynxchan" ? "LynxChan" : e.engine === "jschan" ? "jsChan" : e.engine === "makaba" ? "Makaba" :
                            e.challenge || e.status === 403 ? qsTr("Access check") : e.status !== 200 ? qsTr("Unavailable") : qsTr("Web")
                        return status + " · " + e.url.replace(/^https:\/\//, "").replace(/\/$/, "")
                    }
                }
            }
            IrisButton {
                visible: !!row.entry.preset || !!row.entry.engine
                objectName: "directoryNative-" + row.entry.name
                text: row.known ? qsTr("Open") : qsTr("Add")
                onClicked: {
                    const id = Backend.addDirectorySite(row.entry.url)
                    if (id) { dialog.close(); App.openSite(id) }
                }
            }
            IrisButton {
                objectName: "directoryWeb-" + row.entry.name
                text: dialog.webAvailable ? qsTr("Web") : qsTr("Browser")
                flat_: true
                onClicked: { dialog.close(); App.webRequested(row.entry.url) }
            }
        }
    }
    actions: [
        IrisText { text: qsTr("%1 sites").arg(list.count); color: Theme.textMuted },
        Item { Layout.fillWidth: true },
        IrisButton { text: qsTr("AllChans.org"); flat_: true; iconName: "external"; onClicked: App.openInBrowser("https://allchans.org/") }
    ]
}
