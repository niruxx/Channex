import QtQuick
import io.github.niruxx.Channex

/// One post: who and when, its files, its text, and who replied to it.
Item {
    id: post

    required property var data_
    property bool preview: false
    property bool sensitive: false
    property bool spoilersShown: false
    /// Which files (by position) have been unblurred.
    property var revealed: ({})
    property real flash: 0
    property bool found: false

    readonly property string look: Backend.settings.replyDisplayStyle ?? "standard"
    readonly property bool modern: look === "modern"
    readonly property bool compact: look === "compact"
    readonly property var files: data_.files ?? []
    readonly property int thumbWidth: Math.min(compact ? 110 : modern ? 190 : 195, Math.round(width * 0.42))
    readonly property int leftEdge: modern ? 62 : 18
    readonly property bool beside: files.length === 1 && width > 430

    // With text beside it, a narrow picture takes only the room it needs.
    readonly property int soleWidth: beside ? Math.min(thumbWidth, Math.max(120, thumbHeight(files[0]) / ratioOf(files[0]))) : 0

    function ratioOf(file) {
        return file.width > 0 && file.height > 0 ? file.height / file.width : 0.75
    }
    function thumbHeight(file) {
        return Math.max(48, Math.min(thumbWidth * ratioOf(file), compact ? 130 : 270))
    }

    signal linkActivated(string link)
    signal linkHovered(string link)
    signal fileActivated(int index)
    signal revealFile(int index)
    signal revealSpoilers()
    /// The menu was asked for, at a point in this post.
    signal menuRequested(real x, real y)

    function menuAtNumber() {
        const at = number.mapToItem(post, 0, number.height + 4)
        menuRequested(at.x, at.y)
    }

    implicitHeight: column.y + column.implicitHeight + (compact ? 10 : 16)
    Accessible.role: Accessible.ListItem
    Accessible.name: qsTr("Post %1 by %2").arg(data_.key).arg(data_.name)

    function dateText(ms) {
        return ms > 0 ? Qt.locale().toString(new Date(ms), "MMM d, yyyy") + " · " + Qt.locale().toString(new Date(ms), Qt.locale().timeFormat(Locale.ShortFormat)) : ""
    }

    function follow(link) {
        if (link === "spoiler:")
            revealSpoilers()
        else
            linkActivated(link)
    }

    Rectangle {
        anchors { fill: parent; leftMargin: 6; rightMargin: 6; topMargin: 2; bottomMargin: 2 }
        radius: Theme.radiusM
        color: Theme.accent
        opacity: post.flash * 0.2
    }
    Rectangle {
        anchors { fill: parent; leftMargin: 6; rightMargin: 6; topMargin: 2; bottomMargin: 2 }
        radius: Theme.radiusM
        color: Theme.text
        opacity: postHover.hovered ? 0.03 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.normal } }
        HoverHandler { id: postHover; enabled: !post.preview }
    }
    Rectangle {
        visible: post.found
        width: 3
        height: parent.height - 12
        y: 6
        x: 4
        radius: 1.5
        color: Theme.accent
    }
    Rectangle {
        id: avatar
        visible: post.modern
        x: 18
        y: 14
        width: 32
        height: 32
        radius: 16
        color: Theme.selected
        IrisText {
            anchors.centerIn: parent
            text: (post.data_.name || "?").charAt(0).toUpperCase()
            font { pixelSize: Theme.fontHeading; weight: Font.Bold }
        }
    }

    Column {
        id: column
        x: post.leftEdge
        y: post.compact ? 8 : 13
        width: parent.width - x - 18
        spacing: post.compact ? 5 : 8

        Item {
            width: parent.width
            height: Math.max(names.height, number.implicitHeight)
            Flow {
                id: names
                width: parent.width - number.width - 10
                spacing: 7
                IrisText {
                    width: Math.min(implicitWidth, parent.width)
                    text: post.data_.name
                    font.weight: Font.Bold
                }
                IrisText { visible: text !== ""; text: post.data_.tripcode; color: Theme.success; width: Math.min(implicitWidth, parent.width) }
                IrisText { visible: text !== ""; text: post.data_.capcode ? "## " + post.data_.capcode : ""; color: Theme.danger; font.weight: Font.DemiBold; width: Math.min(implicitWidth, parent.width) }
                Rectangle {
                    visible: post.data_.op
                    width: opText.implicitWidth + 12
                    height: 17
                    radius: Theme.radiusS
                    color: Theme.selected
                    IrisText { id: opText; anchors.centerIn: parent; text: "OP"; font { pixelSize: Theme.fontTiny; weight: Font.Bold } }
                }
                IrisText { visible: text !== ""; text: post.data_.country; color: Theme.textMuted; font.pixelSize: Theme.fontSmall; height: 17; verticalAlignment: Text.AlignVCenter; width: Math.min(implicitWidth, parent.width) }
                IrisText { text: post.dateText(post.data_.time); color: Theme.textMuted; font.pixelSize: Theme.fontSmall; height: 17; verticalAlignment: Text.AlignVCenter }
            }
            IrisText {
                id: number
                objectName: "postNumber-" + post.data_.key
                anchors.right: parent.right
                text: "No." + post.data_.key
                color: Theme.accentAlt
                font { pixelSize: Theme.fontSmall; underline: numberHover.hovered }
                Accessible.role: Accessible.Link
                Accessible.name: qsTr("Post %1: actions").arg(post.data_.key)
                Accessible.onPressAction: post.menuAtNumber()
                HoverHandler { id: numberHover; enabled: !post.preview; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: !post.preview; onTapped: post.menuAtNumber() }
            }
        }
        IrisText {
            visible: text !== ""
            width: parent.width
            text: post.data_.subject
            wrapMode: Text.Wrap
            font { pixelSize: Theme.fontHeading; weight: Font.DemiBold }
        }

        Item {
            id: main
            width: parent.width
            height: post.beside ? Math.max(gallery.height, body.visible ? body.height : 0)
                                : gallery.height + (body.visible ? body.height + (gallery.height > 0 ? 9 : 0) : 0)
            Flow {
                id: gallery
                width: post.beside ? post.soleWidth : parent.width
                height: post.files.length ? implicitHeight : 0
                spacing: 10
                Repeater {
                    model: post.files
                    Column {
                        id: file
                        required property int index
                        required property var modelData
                        readonly property bool concealed: (post.sensitive || modelData.spoiler) && (Backend.settings.blurNsfw ?? true) && !post.revealed[index]
                        readonly property real ratio: post.ratioOf(modelData)
                        width: post.beside ? post.soleWidth : post.thumbWidth
                        spacing: 4
                        IrisMediaThumbnail {
                            id: thumb
                            objectName: "file-" + post.data_.key + "-" + file.index
                            width: Math.min(post.thumbWidth, height / file.ratio)
                            height: post.thumbHeight(file.modelData)
                            url: file.modelData.thumb
                            hidden: file.concealed
                            video: file.modelData.kind === "video"
                            scale: !Theme.animated || post.preview ? 1 : press.pressed ? 0.97 : over.hovered ? 1.02 : 1
                            Behavior on scale { NumberAnimation { duration: Theme.normal; easing.type: Easing.OutCubic } }
                            activeFocusOnTab: !post.preview
                            Accessible.role: Accessible.Button
                            Accessible.name: file.concealed ? qsTr("Hidden image, press to show") : qsTr("Open %1").arg(file.modelData.name)
                            Accessible.onPressAction: open()
                            Keys.onReturnPressed: open()
                            Keys.onSpacePressed: open()
                            FocusRing {}
                            function open() {
                                if (file.concealed)
                                    post.revealFile(file.index)
                                else
                                    post.fileActivated(file.index)
                            }
                            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: press; onTapped: thumb.open() }
                            Rectangle { anchors.fill: parent; radius: Theme.radiusS; color: "transparent"; border { width: 1; color: Theme.accent } opacity: over.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.fast } } }
                            IrisTooltip { text: file.modelData.name + (post.compact ? "\n" + file.modelData.details : ""); visible: over.hovered && !post.preview; delay: 700 }
                        }
                        IrisText {
                            visible: !post.compact
                            width: parent.width
                            text: file.modelData.details
                            wrapMode: Text.Wrap
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontTiny
                        }
                    }
                }
            }
            PostText {
                id: body
                objectName: "body-" + post.data_.key
                visible: post.data_.html !== ""
                x: post.beside ? gallery.width + 16 : 0
                y: post.beside ? 0 : gallery.height > 0 ? gallery.height + 9 : 0
                width: parent.width - x
                html: post.spoilersShown && post.data_.revealedHtml ? post.data_.revealedHtml : post.data_.html
                onLinkActivated: link => post.follow(link)
                onHovered: link => post.linkHovered(link)
            }
        }

        Text {
            objectName: "replies-" + post.data_.key
            readonly property var ids: post.data_.replies ?? []
            visible: ids.length > 0
            width: parent.width
            wrapMode: Text.Wrap
            textFormat: Text.RichText
            text: "<style>a { color: " + Theme.link + "; }</style>" + qsTr("Replies:") + " "
                  + ids.map(id => "<a href=\"quote:" + App.escaped(id) + "\">&gt;&gt;" + App.escaped(id) + "</a>").join(" ")
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            onLinkActivated: link => post.follow(link)
            onLinkHovered: link => post.linkHovered(link)
            HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
        }
    }

    TapHandler { enabled: !post.preview; acceptedButtons: Qt.RightButton; onTapped: at => post.menuRequested(at.position.x, at.position.y) }
    TapHandler { enabled: !post.preview; acceptedDevices: PointerDevice.TouchScreen; onLongPressed: post.menuRequested(point.position.x, point.position.y) }

    Rectangle {
        visible: !post.preview
        anchors.bottom: parent.bottom
        x: 14
        width: parent.width - 28
        height: 1
        color: Qt.alpha(Theme.border, 0.6)
    }
}
