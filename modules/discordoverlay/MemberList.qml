pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.services

// The rows of the overlay, and "+N" for those there's no room for
ColumnLayout {
    id: root

    required property var members
    required property int hidden
    required property var config
    required property color speakingColour
    required property bool atRight
    // Names on every row, whatever the setting (while it's being moved)
    property bool allNames

    readonly property real avatarSize: Math.round(36 * config.scale)
    // By id, so a row stays the same row (its avatar loaded) as their state changes
    readonly property var byId: members.reduce((map, m) => {
        map[m.id] = m;
        return map;
    }, {})

    spacing: Math.round(Tokens.spacing.extraSmall * config.scale)

    Repeater {
        model: ScriptModel {
            values: root.members.map(m => m.id)
        }

        MemberRow {
            required property string modelData

            Layout.alignment: root.atRight ? Qt.AlignRight : Qt.AlignLeft
            member: root.byId[modelData] ?? {}
            sizeScale: root.config.scale
            speakingColour: root.speakingColour
            bold: root.config.boldNames
            plated: root.config.background
            mirrored: root.atRight
            showName: root.allNames || root.config.names === "always" || (root.config.names === "speaking" && !!member.speaking)
        }
    }

    // Where an avatar would be
    StyledRect {
        Layout.alignment: root.atRight ? Qt.AlignRight : Qt.AlignLeft
        visible: root.hidden > 0
        implicitWidth: root.avatarSize
        implicitHeight: root.avatarSize
        radius: Tokens.rounding.full
        color: root.config.background ? Colours.palette.surfaceContainer : Qt.alpha("black", 0.55)

        StyledText {
            anchors.centerIn: parent
            text: `+${root.hidden}`
            color: root.config.background ? Colours.palette.onSurface : "white"
            font: Tokens.font.body.builders.small.size(Math.max(6, Math.round(Tokens.font.body.small.pointSize * root.config.scale))).weight(Font.Bold).build()
        }
    }
}
