import QtQuick
import io.github.niruxx.Channex

/// A setting that's on or off, saved as it changes.
FormRow {
    id: row

    required property string setting

    IrisSwitch {
        objectName: "setting-" + row.setting
        checked: Backend.settings[row.setting] ?? false
        Accessible.name: row.label
        onToggled: Backend.setSetting(row.setting, checked)
    }
}
