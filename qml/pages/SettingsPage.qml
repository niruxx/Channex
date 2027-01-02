import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import io.github.niruxx.Channex

/// Every setting, saved as it changes.
Rectangle {
    id: page

    readonly property bool wide: width > 720
    readonly property var sections: [
        { id: "appearance", name: qsTr("Appearance"), icon: "palette" },
        { id: "content", name: qsTr("Reading & Content"), icon: "eye" },
        { id: "downloads", name: qsTr("Downloads"), icon: "download" },
        { id: "sites", name: qsTr("Sites"), icon: "globe" },
        { id: "boards", name: qsTr("Hidden Boards"), icon: "hidden" },
        { id: "storage", name: qsTr("Storage"), icon: "database" },
        { id: "general", name: qsTr("General"), icon: "settings" }
    ]
    readonly property var settings: Backend.settings
    readonly property var customSites: (Backend.sites ?? []).filter(s => s.custom)
    readonly property var hidden: Object.entries(settings.hiddenBoards ?? {})
        .reduce((all, [site, codes]) => all.concat(codes.map(code => ({ site, code, siteName: App.siteInfo(site)?.name ?? site }))), [])

    color: Theme.background
    onVisibleChanged: if (visible) Backend.refreshCacheUsage()

    component Heading: IrisText {
        color: Theme.accent
        font { pixelSize: Theme.fontHeading; weight: Font.DemiBold }
        Accessible.role: Accessible.Heading
        Accessible.name: text
    }
    component Note: IrisText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: Theme.textSecondary
    }
    component Line: Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Qt.alpha(Theme.border, 0.6)
    }
    component Section: ColumnLayout {
        id: section
        property string name
        visible: App.settingsSection === name
        opacity: sectionIn.level
        transform: Translate { y: (1 - sectionIn.level) * 14 }
        Entrance { id: sectionIn; target: section }
        Layout.fillWidth: true
        spacing: Theme.spaceM
    }
    component Choice: IrisComboBox {
        required property string setting
        objectName: "setting-" + setting
        current: Backend.settings[setting]
        onChosen: id => Backend.setSetting(setting, id)
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        ColumnLayout {
            visible: page.wide
            Layout.preferredWidth: 210
            Layout.maximumWidth: 210
            Layout.fillHeight: true
            Layout.margins: Theme.spaceM
            spacing: 2
            Repeater {
                model: page.sections
                IrisNavigationItem {
                    required property var modelData
                    objectName: "section-" + modelData.id
                    Layout.fillWidth: true
                    iconName: modelData.icon
                    text: modelData.name
                    current: App.settingsSection === modelData.id
                    onClicked: App.settingsSection = modelData.id
                }
            }
            Item { Layout.fillHeight: true }
        }
        Rectangle { visible: page.wide; Layout.fillHeight: true; implicitWidth: 1; color: Theme.border }

        PageFrame {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            title: page.wide ? page.sections.find(s => s.id === App.settingsSection)?.name ?? "" : qsTr("Settings")
            contentWidth: 660
            buttons: IrisComboBox {
                visible: !page.wide
                label: qsTr("Section")
                Layout.preferredWidth: 180
                model: page.sections
                current: App.settingsSection
                onChosen: id => App.settingsSection = id
            }

            Section {
                name: "appearance"
                Heading { text: qsTr("Theme") }
                ThemePicker { Layout.fillWidth: true }
                Note { visible: Theme.system; text: qsTr("System follows your desktop's colors, light or dark setting, and accent.") }
                Heading { text: qsTr("Classic Imageboard Themes"); Layout.topMargin: 6 }
                ThemePicker { Layout.fillWidth: true; themes: Theme.classics }
                Heading { text: qsTr("Accent Color"); Layout.topMargin: 6 }
                Note { text: Theme.classic ? qsTr("Classic themes use their own traditional colors.") : qsTr("Used for buttons, switches, selection, and links.") }
                AccentPicker { Layout.fillWidth: true }
                Line {}
                FormRow {
                    label: qsTr("Catalog View")
                    Choice {
                        setting: "catalogViewMode"
                        label: qsTr("Catalog View")
                        model: [{ id: "list", name: qsTr("List") }, { id: "grid", name: qsTr("Grid") }, { id: "compact", name: qsTr("Compact Grid") }]
                    }
                }
                FormRow {
                    label: qsTr("Post Style")
                    note: qsTr("How posts look in threads")
                    Choice {
                        setting: "replyDisplayStyle"
                        label: qsTr("Post Style")
                        model: [{ id: "compact", name: qsTr("Compact") }, { id: "standard", name: qsTr("Standard") }, { id: "modern", name: qsTr("Modern") }]
                    }
                }
                SwitchRow { setting: "systemTitleBar"; label: qsTr("Use the System Title Bar"); note: qsTr("Let the desktop draw the window's frame and buttons") }
            }

            Section {
                name: "content"
                Heading { text: qsTr("Sensitive Content") }
                SwitchRow { setting: "blurNsfw"; label: qsTr("Blur NSFW Images and Spoilers"); note: qsTr("Click a thumbnail to reveal it") }
                SwitchRow { setting: "hideNsfwSites"; label: qsTr("Hide NSFW Sites"); note: qsTr("Keep them out of the site switcher") }
                Line {}
                Heading { text: qsTr("Reading") }
                FormRow {
                    label: qsTr("Refresh the Open Thread")
                    note: qsTr("While the window is active. Closed and archived threads are left alone.")
                    Choice {
                        setting: "threadRefreshSeconds"
                        label: qsTr("Refresh the Open Thread")
                        model: [
                            { id: 0, name: qsTr("Only when asked") }, { id: 30, name: qsTr("Every 30 seconds") },
                            { id: 60, name: qsTr("Every minute") }, { id: 300, name: qsTr("Every 5 minutes") }
                        ]
                    }
                }
                SwitchRow { setting: "muteWebmsByDefault"; label: qsTr("Mute Videos by Default"); note: qsTr("Videos start without sound") }
                SwitchRow { setting: "birthdayHats"; label: qsTr("Birthday Hats"); note: qsTr("Party hats on post images every October 1st, 4chan's birthday") }
            }

            Section {
                name: "downloads"
                FormRow {
                    label: qsTr("Download Folder")
                    note: page.settings.downloadDir ? Backend.downloadDir : qsTr("%1 (default)").arg(Backend.downloadDir)
                    IrisIconButton {
                        objectName: "resetFolder"
                        visible: (page.settings.downloadDir ?? "") !== ""
                        iconName: "undo"
                        tip: qsTr("Use Default Folder")
                        onClicked: Backend.setSetting("downloadDir", "")
                    }
                    IrisButton { objectName: "chooseFolder"; text: qsTr("Choose…"); onClicked: folderDialog.open() }
                }
                FormRow {
                    label: qsTr("Thread Folder Names")
                    note: page.settings.downloadFolderNaming === "name" ? qsTr("Named after the thread, or the start of its first post") : qsTr("For example, 4chan-g-105076684")
                    Choice {
                        setting: "downloadFolderNaming"
                        label: qsTr("Thread Folder Names")
                        model: [{ id: "id", name: qsTr("Site, Board and Number") }, { id: "name", name: qsTr("Thread Subject") }]
                    }
                }
                SwitchRow { setting: "notifyDownloads"; label: qsTr("Notify When Downloads Finish"); note: qsTr("Only while Channex is in the background") }
            }

            Section {
                name: "sites"
                Heading { text: qsTr("Custom Sites") }
                Note { text: qsTr("Add a compatible imageboard or booru, or choose a site from AllChans.") }
                Repeater {
                    model: page.customSites
                    RowLayout {
                        id: siteRow
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Theme.spaceM
                        SiteIcon { site: siteRow.modelData }
                        ColumnLayout {
                            spacing: 1
                            IrisText { Layout.fillWidth: true; text: siteRow.modelData.name }
                            IrisText { Layout.fillWidth: true; text: siteRow.modelData.address + " · " + siteRow.modelData.engine; color: Theme.textMuted; font.pixelSize: Theme.fontSmall }
                        }
                        IrisIconButton {
                            objectName: "removeSite-" + siteRow.modelData.name
                            iconName: "trash"
                            tip: qsTr("Remove Site")
                            onClicked: {
                                const id = siteRow.modelData.id, name = siteRow.modelData.name
                                Backend.removeSite(id)
                                if (App.siteId === id)
                                    App.boards.site = "4chan"
                                App.toast(qsTr("Removed %1").arg(name))
                            }
                        }
                    }
                }
                Note { visible: page.customSites.length === 0; text: qsTr("No custom sites yet."); color: Theme.textMuted }
                IrisButton { iconName: "globe"; text: qsTr("Browse AllChans…"); onClicked: App.directoryRequested() }
                IrisButton { iconName: "plus"; text: qsTr("Add Site…"); onClicked: App.addSiteRequested() }
                Line {}
                Heading { text: qsTr("Gelbooru API Access") }
                Note { text: qsTr("Gelbooru requires a user ID and API key. They are saved in Channex's local settings file.") }
                IrisTextField { id: gelUser; objectName: "gelbooruUser"; Layout.fillWidth: true; placeholderText: qsTr("User ID"); text: page.settings.gelbooruUserId ?? "" }
                IrisTextField { id: gelKey; objectName: "gelbooruKey"; Layout.fillWidth: true; placeholderText: qsTr("API Key"); echoMode: TextInput.Password; text: page.settings.gelbooruApiKey ?? "" }
                IrisButton {
                    objectName: "gelbooruSave"
                    enabled: gelUser.text !== (page.settings.gelbooruUserId ?? "") || gelKey.text !== (page.settings.gelbooruApiKey ?? "")
                    text: qsTr("Save API Credentials")
                    onClicked: {
                        const user = gelUser.text.trim(), key = gelKey.text.trim()
                        Backend.setSetting("gelbooruUserId", user)
                        Backend.setSetting("gelbooruApiKey", key)
                        App.toast(qsTr("Gelbooru credentials saved"))
                    }
                }
            }

            Section {
                name: "boards"
                Note { text: qsTr("Right-click a board in the sidebar to hide it.") }
                Note { visible: page.hidden.length === 0; text: qsTr("No hidden boards"); color: Theme.textMuted }
                Repeater {
                    model: page.hidden
                    FormRow {
                        id: hiddenRow
                        required property var modelData
                        label: "/" + modelData.code + "/"
                        note: modelData.siteName
                        IrisButton {
                            objectName: "showBoard-" + hiddenRow.modelData.code
                            text: qsTr("Show")
                            onClicked: Backend.setBoardHidden(hiddenRow.modelData.site, hiddenRow.modelData.code, false)
                        }
                    }
                }
            }

            Section {
                name: "storage"
                Note { text: qsTr("Thumbnails and site icons are kept on disk so they load faster. Videos are streamed and never stored.") }
                FormRow {
                    label: qsTr("Image Cache")
                    note: Backend.cacheUsage || qsTr("Calculating…")
                    IrisButton { objectName: "clearCache"; text: qsTr("Clear"); onClicked: Backend.clearCache() }
                }
                FormRow {
                    label: qsTr("Clear Automatically")
                    Choice {
                        setting: "cacheClearInterval"
                        label: qsTr("Clear Automatically")
                        model: [
                            { id: "never", name: qsTr("Never") }, { id: "daily", name: qsTr("Every Day") },
                            { id: "weekly", name: qsTr("Every Week") }, { id: "monthly", name: qsTr("Every Month") }
                        ]
                    }
                }
                FormRow {
                    label: qsTr("Size Limit")
                    note: qsTr("The least recently used images are removed first")
                    Choice {
                        setting: "cacheSizeLimitMb"
                        label: qsTr("Size Limit")
                        model: [100, 250, 500, 1024, 2048, 0].map(mb => ({ id: mb, name: mb === 0 ? qsTr("No Limit") : mb >= 1024 ? mb / 1024 + " GB" : mb + " MB" }))
                    }
                }
            }

            Section {
                name: "general"
                FormRow {
                    label: qsTr("Welcome Tour")
                    note: qsTr("Theme, sensitive content and a few shortcuts")
                    IrisButton { objectName: "showTour"; text: qsTr("Show Welcome Tour"); onClicked: App.welcomeRequested() }
                }
                FormRow { label: qsTr("Keyboard Shortcuts"); IrisButton { text: qsTr("Show"); onClicked: App.shortcutsRequested() } }
                FormRow { label: qsTr("About Channex"); note: qsTr("Version %1").arg(Qt.application.version); IrisButton { text: qsTr("Show"); onClicked: App.aboutRequested() } }
            }
        }
    }

    Connections { target: Backend; function onCacheCleared() { App.toast(qsTr("Cache cleared")) } }
    Connections { target: App; function onSettingsSectionChanged() { body.scroller.contentY = 0 } }
    FolderDialog {
        id: folderDialog
        title: qsTr("Download Folder")
        onAccepted: Backend.setSetting("downloadDir", Desktop.pathFromUrl(selectedFolder))
    }
}
