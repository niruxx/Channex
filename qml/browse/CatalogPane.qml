import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import io.github.niruxx.Channex

/// A board's threads.
Rectangle {
    id: pane

    readonly property Catalog catalog: App.catalog
    readonly property var site: App.siteInfo(catalog.site)
    readonly property bool booru: site?.booru ?? false
    readonly property string view: Backend.settings.catalogViewMode ?? "list"
    property bool searching: false
    /// Threads whose blurred thumbnail was clicked, on this board.
    property var revealed: ({})

    color: Theme.background

    function activate(index) {
        const thread = catalog.model.get(index)
        if (concealed(thread)) {
            revealed = Object.assign({}, revealed, { [thread.key]: true })
            return
        }
        App.openThread(catalog.site, catalog.board, thread.key)
    }

    function concealed(thread) {
        return thread.sensitive && thread.thumb !== "" && (Backend.settings.blurNsfw ?? true) && !revealed[thread.key]
    }

    function isCurrent(key) {
        return App.feed.thread === key && App.feed.board === catalog.board && App.feed.site === catalog.site
    }

    function startSearch() {
        searching = true
        search.forceActiveFocus()
        search.selectAll()
    }

    function typeToSearch(text) {
        searching = true
        search.forceActiveFocus()
        search.deselect()
        search.typeText(text)
    }

    Connections {
        target: App
        function onSearchRequested() {
            if (pane.visible && !(App.reading && App.threadOpen))
                pane.startSearch()
        }
    }
    Connections {
        target: pane.catalog
        function onBoardChanged() { pane.revealed = {} }
        function onSiteChanged() { pane.revealed = {} }
        function onQueryChanged() {
            if (search.text !== pane.catalog.query)
                search.text = pane.catalog.query
            if (pane.catalog.query)
                pane.searching = true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        PaneHeader {
            code: pane.catalog.board && !pane.booru ? "/" + pane.catalog.board + "/" : ""
            title: pane.booru ? pane.site.name : pane.catalog.board ? App.boards.total >= 0 ? App.boards.titleOf(pane.catalog.site, pane.catalog.board) : "" : qsTr("Channex")

            IrisIconButton {
                objectName: "catalogSearch"
                iconName: "search"
                tip: qsTr("Search Threads")
                shortcutText: "Ctrl+F"
                active: pane.searching
                onClicked: {
                    if (pane.searching) {
                        pane.searching = false
                        search.clear()
                        search.settle()
                    } else {
                        pane.startSearch()
                    }
                }
            }
            Rectangle {
                implicitWidth: modes.implicitWidth + 4
                implicitHeight: Theme.controlHeight
                radius: Theme.radiusM
                color: "transparent"
                border.color: Theme.border
                // Slides to the view that's chosen.
                Rectangle {
                    x: modes.x + Math.max(0, ["list", "grid", "compact"].indexOf(pane.view)) * 30
                    y: modes.y
                    width: 30
                    height: modes.height
                    radius: Theme.radiusM - 2
                    color: Theme.selected
                    Behavior on x { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
                }
                Row {
                    id: modes
                    anchors.centerIn: parent
                    Repeater {
                        model: [
                            { id: "list", icon: "list", name: qsTr("List") },
                            { id: "grid", icon: "grid", name: qsTr("Grid") },
                            { id: "compact", icon: "grid-small", name: qsTr("Compact Grid") }
                        ]
                        IrisIconButton {
                            id: mode
                            required property var modelData
                            objectName: "view-" + modelData.id
                            implicitWidth: 30
                            implicitHeight: Theme.controlHeight - 4
                            iconName: modelData.icon
                            iconSize: 16
                            tip: modelData.name
                            active: pane.view === modelData.id
                            ink: active ? Theme.text : Theme.textSecondary
                            onClicked: Backend.setSetting("catalogViewMode", modelData.id)
                        }
                    }
                }
            }
        }

        IrisSearchField {
            id: search
            objectName: "catalogSearchField"
            visible: pane.searching
            opacity: searchIn.level
            Entrance { id: searchIn; target: search }
            Layout.fillWidth: true
            Layout.margins: Theme.spaceM
            Layout.topMargin: Theme.spaceXs
            Layout.bottomMargin: 0
            placeholderText: pane.booru ? qsTr("Search tags, or paste a post link") : qsTr("Search threads, or paste a thread link")
            onEdited: text => pane.catalog.query = text
            onActiveFocusChanged: if (activeFocus) App.reading = false
            onAccepted: {
                if (App.openAddress(text)) {
                    clear()
                    settle()
                    pane.searching = false
                } else if (pane.booru) {
                    pane.catalog.refresh()
                } else {
                    view.item?.forceActiveFocus()
                }
            }
            Keys.onDownPressed: view.item?.forceActiveFocus()
            Keys.onEscapePressed: {
                clear()
                settle()
                pane.searching = false
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 6
            Layout.rightMargin: Theme.spaceM
            Layout.bottomMargin: 4
            spacing: 2
            visible: pane.catalog.board !== ""
            IrisComboBox {
                objectName: "sort"
                plain: true
                label: qsTr("Sort")
                model: pane.booru ? [
                    { id: "bump", name: qsTr("Site default") },
                    { id: "newest", name: qsTr("Newest first") },
                    { id: "oldest", name: qsTr("Oldest first") },
                    { id: "replies", name: qsTr("Highest score") }
                ] : [
                    { id: "bump", name: qsTr("Threads (latest bump)") },
                    { id: "newest", name: qsTr("Threads (newest first)") },
                    { id: "oldest", name: qsTr("Threads (oldest first)") },
                    { id: "replies", name: qsTr("Most replies") },
                    { id: "images", name: qsTr("Most images") }
                ]
                current: pane.catalog.sort
                onChosen: id => pane.catalog.sort = id
            }
            Item { Layout.fillWidth: true }
            IrisText {
                readonly property int shown: pane.catalog.model.count
                visible: pane.catalog.total > 0
                text: shown === pane.catalog.total ? shown : qsTr("%1 of %2").arg(shown).arg(pane.catalog.total)
                color: Theme.textMuted
                font.pixelSize: Theme.fontSmall
            }
            Item {
                implicitWidth: 30
                implicitHeight: 30
                IrisIconButton {
                    anchors.fill: parent
                    objectName: "catalogRefresh"
                    visible: !pane.catalog.loading
                    iconName: "refresh"
                    iconSize: 16
                    tip: qsTr("Refresh")
                    shortcutText: "F5"
                    onClicked: pane.catalog.refresh()
                }
                IrisLoadingIndicator { anchors.centerIn: parent; size: 16; running: pane.catalog.loading }
            }
        }
        RowLayout {
            visible: pane.booru
            Layout.fillWidth: true
            Layout.leftMargin: Theme.spaceM
            Layout.rightMargin: Theme.spaceM
            Layout.bottomMargin: Theme.spaceS
            spacing: Theme.spaceS
            IrisComboBox {
                objectName: "rating"
                visible: pane.catalog.site !== "e926" && pane.catalog.site !== "safebooru-donmai"
                Layout.fillWidth: true
                label: qsTr("Content rating")
                readonly property var anyRating: [{ id: "", name: qsTr("Any rating") }]
                model: pane.site?.booruApi === "philomena" ? anyRating.concat([
                    { id: "safe", name: qsTr("Safe") }, { id: "suggestive", name: qsTr("Suggestive") },
                    { id: "questionable", name: qsTr("Questionable") }, { id: "explicit", name: qsTr("Explicit") },
                    { id: "semi-grimdark", name: qsTr("Semi-grimdark") }, { id: "grimdark", name: qsTr("Grimdark") },
                    { id: "grotesque", name: qsTr("Grotesque") }
                ]) : anyRating.concat(pane.site?.booruApi === "danbooru"
                    ? [{ id: "g", name: qsTr("General") }, { id: "s", name: qsTr("Sensitive") }]
                    : [{ id: "s", name: qsTr("Safe") }],
                    [{ id: "q", name: qsTr("Questionable") }, { id: "e", name: qsTr("Explicit") }])
                current: pane.catalog.rating
                onChosen: id => pane.catalog.rating = id
            }
            IrisComboBox {
                objectName: "tagType"
                visible: pane.site?.booruApi === "danbooru"
                Layout.fillWidth: true
                label: qsTr("Tag type")
                model: [
                    { id: "", name: qsTr("Any tag type") }, { id: "artist", name: qsTr("Artist") },
                    { id: "character", name: qsTr("Character") }, { id: "copyright", name: qsTr("Copyright") },
                    { id: "general", name: qsTr("General") }, { id: "meta", name: qsTr("Meta") }
                ]
                current: pane.catalog.tagType
                onChosen: id => pane.catalog.tagType = id
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                id: view
                anchors.fill: parent
                visible: pane.catalog.model.count > 0
                sourceComponent: pane.view === "list" ? listView : gridView
            }

            IrisLoadingIndicator {
                anchors.centerIn: parent
                running: pane.catalog.loading && pane.catalog.total === 0
            }
            IrisErrorState {
                objectName: "catalogError"
                anchors.fill: parent
                visible: pane.catalog.error !== ""
                title: pane.booru ? qsTr("Couldn't Load Posts") : qsTr("Couldn't Load This Board")
                message: pane.catalog.error
                onAction: pane.catalog.refresh()
            }
            IrisEmptyState {
                objectName: "catalogEmpty"
                anchors.fill: parent
                visible: pane.catalog.board !== "" && !pane.catalog.loading && !pane.catalog.error && pane.catalog.model.count === 0
                title: pane.catalog.total > 0 ? (pane.booru ? qsTr("No Matching Posts") : qsTr("No Matching Threads")) : pane.booru ? qsTr("No Results") : qsTr("No Threads")
                message: pane.catalog.total > 0 || pane.booru ? qsTr("Try a different search.") : qsTr("This board is empty right now.")
            }
            IrisEmptyState {
                anchors.fill: parent
                visible: pane.catalog.board === ""
                iconName: "grid"
                title: qsTr("Choose a Board")
                message: qsTr("Pick a board from the sidebar to see its threads.")
            }
        }
        RowLayout {
            visible: pane.booru && (pane.catalog.page > 1 || pane.catalog.hasNext)
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: Theme.spaceXs
            spacing: Theme.spaceM
            IrisIconButton {
                objectName: "previousBooruPage"
                iconName: "chevron-left"
                tip: qsTr("Previous page")
                enabled: !pane.catalog.loading && pane.catalog.page > 1
                onClicked: pane.catalog.changePage(-1)
            }
            IrisText { text: qsTr("Page %1").arg(pane.catalog.page); color: Theme.textSecondary }
            IrisIconButton {
                objectName: "nextBooruPage"
                iconName: "chevron-right"
                tip: qsTr("Next page")
                enabled: !pane.catalog.loading && pane.catalog.hasNext
                onClicked: pane.catalog.changePage(1)
            }
        }
    }

    // A new board or search starts at the top; a refresh stays put.
    Connections {
        target: pane.catalog.model
        function onModelReset() { view.item?.positionViewAtBeginning() }
    }

    Component {
        id: listView
        ListView {
            id: rows
            Arrival { id: arrival; view: rows; Component.onCompleted: play() }
            Connections {
                target: pane.catalog.model
                // Not while searching, which would flicker with every pause.
                function onModelReset() { if (!pane.catalog.query) arrival.play() }
            }
            objectName: "catalogView"
            clip: true
            model: pane.catalog.model
            cacheBuffer: 600
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: true
            topMargin: 2
            bottomMargin: 8
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Threads")
            T.ScrollBar.vertical: IrisScrollBar {}
            onActiveFocusChanged: if (activeFocus) App.reading = false
            Keys.onReturnPressed: if (currentIndex >= 0) pane.activate(currentIndex)
            Keys.onEnterPressed: if (currentIndex >= 0) pane.activate(currentIndex)
            delegate: Item {
                id: cell
                required property int index
                required property var model
                width: ListView.view.width
                height: Math.round(116 * Math.max(1, Theme.textScale))
                opacity: arrival.levelOf(cell)
                transform: Translate { y: (1 - cell.opacity) * 18 }
                Rectangle {
                    visible: cell.index > 0
                    x: Theme.spaceM
                    width: parent.width - 2 * x
                    height: 1
                    color: Qt.alpha(Theme.border, 0.6)
                }
                IrisThreadItem {
                    objectName: "thread-" + cell.model.key
                    anchors { fill: parent; leftMargin: 6; rightMargin: 10; topMargin: 3; bottomMargin: 2 }
                    thread: cell.model
                    current: pane.isCurrent(cell.model.key)
                    concealed: pane.concealed(cell.model)
                    onClicked: { rows.currentIndex = cell.index; pane.activate(cell.index) }
                    onBookmarkToggled: App.noteBookmark(pane.catalog.toggleBookmark(cell.model.key))
                    FocusRing { visible: rows.activeFocus && cell.ListView.isCurrentItem; anchors.margins: 0 }
                }
            }
        }
    }
    Component {
        id: gridView
        GridView {
            id: cards
            Arrival { id: arrival; view: cards; Component.onCompleted: play() }
            Connections {
                target: pane.catalog.model
                // Not while searching, which would flicker with every pause.
                function onModelReset() { if (!pane.catalog.query) arrival.play() }
            }
            objectName: "catalogView"
            readonly property bool compact: pane.view === "compact"
            readonly property int columns: Math.max(2, Math.floor((width - 14) / (compact ? 132 : 186)))
            clip: true
            leftMargin: 6
            topMargin: 4
            bottomMargin: 8
            cellWidth: Math.floor((width - 16) / columns)
            cellHeight: (cellWidth - 24) * (compact ? 0.86 : 0.8) + Math.round((compact ? 62 : 106) * Theme.textScale)
            model: pane.catalog.model
            cacheBuffer: 600
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: true
            Accessible.role: Accessible.List
            Accessible.name: qsTr("Threads")
            T.ScrollBar.vertical: IrisScrollBar {}
            onActiveFocusChanged: if (activeFocus) App.reading = false
            Keys.onReturnPressed: if (currentIndex >= 0) pane.activate(currentIndex)
            Keys.onEnterPressed: if (currentIndex >= 0) pane.activate(currentIndex)
            delegate: Item {
                id: tile
                required property int index
                required property var model
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
                opacity: arrival.levelOf(tile)
                transform: Translate { y: (1 - tile.opacity) * 18 }
                IrisThreadItem {
                    objectName: "thread-" + tile.model.key
                    anchors { fill: parent; margins: 4 }
                    thread: tile.model
                    view: pane.view
                    current: pane.isCurrent(tile.model.key)
                    concealed: pane.concealed(tile.model)
                    onClicked: { cards.currentIndex = tile.index; pane.activate(tile.index) }
                    onBookmarkToggled: App.noteBookmark(pane.catalog.toggleBookmark(tile.model.key))
                    FocusRing { visible: cards.activeFocus && tile.GridView.isCurrentItem; anchors.margins: 0 }
                }
            }
        }
    }
}
