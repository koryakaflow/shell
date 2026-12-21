import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Scheme
import qs.components
import qs.components.effects
import qs.services

// One person in the voice channel: their avatar, ringed while they speak, and their name beside it
// with a mute or deafen mark. The name is on a plate, or with no plate white with a shadow, so it
// reads over whatever the game shows.
RowLayout {
    id: root

    required property var member
    required property bool showName
    // The whole row, from 1
    required property real sizeScale
    required property color speakingColour
    required property bool bold
    required property bool plated
    // The name on the left of the avatar (when the overlay is in a right-hand corner)
    property bool mirrored

    readonly property real avatarSize: Math.round(36 * sizeScale)
    readonly property font nameFont: Tokens.font.body.builders.medium.size(Math.max(6, Math.round(Tokens.font.body.medium.pointSize * sizeScale))).weight(bold ? Font.Bold : Font.Normal).build()
    readonly property color nameColour: !plated ? "white" : member.speaking ? speakingColour : Colours.palette.onSurface

    layoutDirection: mirrored ? Qt.RightToLeft : Qt.LeftToRight
    spacing: Math.round(Tokens.spacing.small * sizeScale)

    Item {
        implicitWidth: root.avatarSize
        implicitHeight: root.avatarSize

        ClipRect {
            anchors.fill: parent
            anchors.margins: ring.border.width + 1
            radius: Tokens.rounding.full
            color: Colours.palette.surfaceContainerHigh

            Image {
                anchors.fill: parent
                source: root.member.avatar ?? ""
                sourceSize: Qt.size(width * 2, height * 2)
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                opacity: root.member.deaf ? 0.5 : 1
            }
        }

        // Speaking
        Rectangle {
            id: ring

            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: Math.max(2, Math.round(2.5 * root.sizeScale))
            border.color: root.speakingColour
            opacity: root.member.speaking ? 1 : 0

            Behavior on opacity {
                Anim {
                    type: Anim.FastEffects
                }
            }
        }
    }

    StyledRect {
        visible: root.showName || !!(root.member.mute || root.member.deaf || root.member.stream)
        implicitWidth: plate.implicitWidth + (root.plated ? Math.round(Tokens.padding.medium * root.sizeScale) * 2 : 0)
        implicitHeight: plate.implicitHeight + (root.plated ? Math.round(Tokens.padding.small * root.sizeScale * 1.5) : 0)
        radius: Tokens.rounding.full
        color: root.plated ? Colours.palette.surfaceContainer : "transparent"

        RowLayout {
            id: plate

            anchors.centerIn: parent
            spacing: Math.round(Tokens.spacing.extraSmall * root.sizeScale)

            // No plate: a soft shadow round the white instead
            layer.enabled: !root.plated
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "black"
                shadowOpacity: 0.9
                shadowBlur: 0.5
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 1
            }

            StyledText {
                visible: root.showName
                text: root.member.name ?? ""
                color: root.nameColour
                font: root.nameFont

                Behavior on color {
                    CAnim {}
                }
            }

            // Sharing their screen, as Discord marks it
            StyledRect {
                visible: !!root.member.stream
                implicitWidth: live.implicitWidth + Math.round(Tokens.padding.small * root.sizeScale) * 2
                implicitHeight: live.implicitHeight + Math.round(Tokens.padding.extraSmall * root.sizeScale)
                radius: Tokens.rounding.full
                color: "#ed4245" // Discord's

                StyledText {
                    id: live

                    anchors.centerIn: parent
                    text: "LIVE"
                    color: "white"
                    font: Tokens.font.label.builders.small.size(Math.max(5, Math.round(Tokens.font.label.small.pointSize * root.sizeScale))).weight(Font.Bold).build()
                }
            }

            MaterialIcon {
                visible: !!(root.member.deaf || root.member.mute)
                text: root.member.deaf ? "headset_off" : "mic_off"
                color: root.plated ? Colours.palette.error : "white"
                fontStyle: Tokens.font.icon.size(Math.max(6, Math.round(Tokens.font.icon.small.pointSize * root.sizeScale))).build()
            }
        }
    }
}
