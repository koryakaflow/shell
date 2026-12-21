import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls

// An icon and value over a bar; side by side they share the width, alone it's the bar's own
ColumnLayout {
    id: root

    property string icon
    property color accent
    property color iconColour: accent
    property string text
    property real value
    property bool indeterminate

    Layout.fillWidth: true
    Layout.preferredWidth: 0
    Layout.maximumWidth: statBar.implicitWidth
    spacing: Tokens.spacing.extraSmall

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: -Tokens.padding.extraSmall
        spacing: Tokens.spacing.extraSmall

        MaterialIcon {
            Layout.topMargin: Math.round(fontInfo.pointSize * 0.08)
            text: root.icon
            color: root.iconColour
            fontStyle: Tokens.font.icon.medium
            fill: 1
        }

        StyledText {
            Layout.fillWidth: true
            text: root.text
            font: Tokens.font.body.builders.medium.build()
            elide: Text.ElideRight
        }
    }

    StyledProgressBar {
        id: statBar

        Layout.fillWidth: true
        value: root.value
        implicitHeight: Tokens.padding.small
        fgColour: root.accent
        indeterminate: root.indeterminate
    }
}
