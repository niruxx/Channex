import QtQuick
import QtQuick.Layouts
import io.github.niruxx.Channex

/// A label (and explanation) with its control at the end, or below it when
/// there's no room.
GridLayout {
    id: row

    property string label
    property string note
    default property alias control: slot.data
    readonly property bool stacked: width < 430 && slot.implicitWidth > 90

    Layout.fillWidth: true
    columns: stacked ? 1 : 2
    columnSpacing: Theme.spaceL
    rowSpacing: 6

    ColumnLayout {
        spacing: 2
        IrisText { Layout.fillWidth: true; text: row.label; wrapMode: Text.Wrap }
        IrisText {
            Layout.fillWidth: true
            visible: text !== ""
            text: row.note
            color: Theme.textMuted
            font.pixelSize: Theme.fontSmall
            wrapMode: Text.Wrap
        }
    }
    RowLayout {
        id: slot
        Layout.fillWidth: row.stacked
        spacing: Theme.spaceS
    }
}
