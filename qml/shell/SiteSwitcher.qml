import QtQuick
import QtQuick.Templates as T
import QtQuick.Window
import io.github.niruxx.Channex

/// The current site, and a list to pick another from.
T.AbstractButton {
    id: button

    property bool showHidden: false
    readonly property bool hiding: Backend.settings.hideNsfwSites ?? false
    readonly property var sites: Backend.sites ?? []
    readonly property var hiddenSites: hiding ? sites.filter(s => s.nsfw && s.id !== App.siteId) : []
    readonly property var shownSites: showHidden ? sites : sites.filter(s => !hiddenSites.includes(s))
    signal picked()

    objectName: "siteSwitcher"
    implicitHeight: Theme.controlHeight
    implicitWidth: 190
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.ComboBox
    Accessible.name: qsTr("Site: %1").arg(App.site?.name ?? "")
    onClicked: popup.visible ? popup.close() : popup.open()
    Keys.onDownPressed: popup.open()

    contentItem: Item {
        SiteIcon {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            site: App.site
        }
        IrisText {
            x: 38
            width: parent.width - 64
            anchors.verticalCenter: parent.verticalCenter
            text: App.site?.name ?? qsTr("Choose a site")
            font.weight: Font.Medium
        }
        IrisIcon {
            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            name: "chevron-down"
            rotation: popup.visible ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
            size: 15
        }
    }
    background: Rectangle {
        radius: Theme.radiusM
        color: Theme.mix(Theme.surface, Theme.text, button.hovered || popup.visible ? 0.06 : 0)
        border.color: popup.visible ? Theme.accent : Theme.border
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
        PressGlow { control: button }
        FocusRing { control: button }
    }

    function pick(id) {
        popup.close()
        App.openSite(id)
        button.picked()
    }

    T.Popup {
        id: popup
        y: button.height + 5
        width: 270
        height: Math.min(column.implicitHeight + 10, (button.Window.height || 600) - 90)
        padding: 5
        margins: 8
        transformOrigin: T.Popup.Top
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
            NumberAnimation { property: "scale"; from: Theme.animated ? 0.94 : 1; to: 1; duration: Theme.normal; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast } }
        focus: true
        onOpened: {
            list.currentIndex = Math.max(0, button.shownSites.findIndex(s => s.id === App.siteId))
            list.forceActiveFocus()
        }
        onClosed: button.showHidden = false
        background: Rectangle { color: Theme.elevated; radius: Theme.radiusM; border.color: Theme.border }
        contentItem: Flickable {
            clip: true
            contentHeight: column.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: IrisScrollBar {}
            Column {
                id: column
                width: parent.width
                ListView {
                    id: list
                    width: parent.width
                    height: contentHeight
                    interactive: false
                    keyNavigationEnabled: true
                    model: button.shownSites
                    Accessible.role: Accessible.List
                    Accessible.name: qsTr("Sites")
                    Keys.onReturnPressed: button.pick(button.shownSites[currentIndex].id)
                    Keys.onEnterPressed: button.pick(button.shownSites[currentIndex].id)
                    delegate: T.ItemDelegate {
                        id: row
                        required property var modelData
                        required property int index
                        objectName: "site-" + modelData.id
                        width: ListView.view.width
                        implicitHeight: Theme.rowHeight + 2
                        hoverEnabled: true
                        Accessible.name: modelData.name
                        onClicked: button.pick(modelData.id)
                        contentItem: Item {
                            transform: Translate {
                                x: Theme.animated && row.hovered ? 3 : 0
                                Behavior on x { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                            }
                            SiteIcon { x: 8; anchors.verticalCenter: parent.verticalCenter; site: row.modelData }
                            IrisText {
                                id: siteName
                                x: 38
                                width: Math.min(implicitWidth, parent.width - x - 76)
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.name
                            }
                            IrisText {
                                visible: row.modelData.nsfw
                                anchors { left: siteName.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                text: qsTr("NSFW")
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontTiny
                            }
                            IrisIcon {
                                visible: row.modelData.id === App.siteId
                                anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                                name: "check"
                                size: 16
                                color: Theme.accent
                            }
                        }
                        background: Rectangle {
                            radius: Theme.radiusS
                            color: row.hovered || (list.activeFocus && list.currentIndex === row.index) ? Theme.selected : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                            PressGlow { control: row }
                        }
                    }
                }
                IrisMenuSeparator { width: parent.width }
                IrisMenuItem {
                    objectName: "toggleHiddenSites"
                    width: parent.width
                    visible: button.hiddenSites.length > 0
                    iconName: button.showHidden ? "hidden" : "eye"
                    text: button.showHidden ? qsTr("Hide NSFW Sites")
                          : button.hiddenSites.length === 1 ? qsTr("Show 1 Hidden NSFW Site")
                          : qsTr("Show %1 Hidden NSFW Sites").arg(button.hiddenSites.length)
                    onClicked: button.showHidden = !button.showHidden
                }
                IrisMenuItem {
                    objectName: "allChans"
                    width: parent.width
                    iconName: "globe"
                    text: qsTr("Browse AllChans…")
                    onClicked: { popup.close(); App.directoryRequested() }
                }
                IrisMenuItem {
                    objectName: "addSite"
                    width: parent.width
                    iconName: "plus"
                    text: qsTr("Add Site…")
                    onClicked: {
                        popup.close()
                        App.addSiteRequested()
                    }
                }
            }
        }
    }
}
