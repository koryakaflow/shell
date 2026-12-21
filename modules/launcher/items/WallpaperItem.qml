import QtQuick
import Caelestia.Config
import Caelestia.Models
import Caelestia.Multimedia
import Caelestia.Scheme
import Caelestia.State
import qs.components
import qs.components.effects

Item {
    id: root

    required property FileSystemEntry modelData
    required property ScreenState screenState
    // Set by the list (WallpaperList.qml), which also takes the pointer: where it is in the row,
    // in wallpapers from the middle, and how much of it is in the row (0 out at the sides)
    property bool isCurrent
    property bool hovered
    property real away
    property real edge: 1

    function press(x: real, y: real): void {
        stateLayer.manualPressOverride = true;
        stateLayer.press(x, y);
    }

    function release(): void {
        stateLayer.manualPressOverride = false;
    }

    scale: (1 - 0.2 * Math.min(1, away)) * (0.5 + 0.5 * edge)
    opacity: edge

    implicitWidth: image.width + Tokens.padding.medium * 2
    implicitHeight: image.height + label.height + Tokens.spacing.extraSmall + Tokens.padding.large + Tokens.padding.medium

    StateLayer {
        id: stateLayer

        enabled: false
        manualHoverOverride: root.hovered
        radius: Tokens.rounding.large
    }

    Elevation {
        anchors.fill: image
        radius: image.radius
        opacity: root.isCurrent ? 1 : 0
        level: 4

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    ClipRect {
        id: image

        anchors.horizontalCenter: parent.horizontalCenter
        y: Tokens.padding.large
        color: Colours.tPalette.surfaceContainer
        radius: Tokens.rounding.large

        implicitWidth: Tokens.sizes.launcher.wallpaperWidth
        implicitHeight: implicitWidth / 16 * 9

        MaterialIcon {
            anchors.centerIn: parent
            text: "image"
            color: Colours.tPalette.outline
            fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).weight(Font.DemiBold).build()
        }

        Visual {
            anchors.fill: parent
            source: root.modelData.path
            playing: (root.isCurrent && PersistentState.wallpaperPlaying) || root.hovered
        }
    }

    StyledText {
        id: label

        anchors.top: image.bottom
        anchors.topMargin: Tokens.spacing.extraSmall
        anchors.horizontalCenter: parent.horizontalCenter

        width: image.width - Tokens.padding.medium * 2
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        renderType: Text.QtRendering
        text: root.modelData.relativePath
        font: Tokens.font.label.medium
    }

}
