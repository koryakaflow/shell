pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.components.widgets
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Wallpaper & style")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ClipRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: {
                const screen = root.nState.screen;
                return implicitHeight / screen.height * screen.width;
            }
            implicitHeight: {
                const screen = root.nState.screen;
                const cWidth = root.cappedWidth;
                return Math.min(Math.round(cWidth * 0.4), cWidth / screen.width * screen.height);
            }

            color: Colours.tPalette.surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Wallpaper disabled")
                        color: Colours.palette.onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            WallpaperImpl {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            IconTextButton {
                icon: "wallpaper"
                text: Tr.tr("Wallpapers")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                disabled: !Config.background.wallpaperEnabled
                onClicked: root.nState.openSubPage(1) // Wallpaper page
            }

            IconTextButton {
                icon: "palette"
                text: Tr.tr("Colours")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                onClicked: root.nState.openSubPage(3) // Colours page
            }
        }

        ToggleRow {
            first: true
            text: Tr.tr("Display wallpaper")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Transparency")
            // TRANSLATORS: %1/%2 = opacity values from 0 to 1 for the base surface and layered surfaces
            subtext: Tr.tr("Base %1, layers %2").arg(Tokens.transparency.base).arg(Tokens.transparency.layers)
            checked: Tokens.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Blur")
            subtext: Tr.tr("Blur shell surfaces")
            disabled: !Tokens.transparency.enabled
            checked: Tokens.transparency.blurEnabled
            onToggled: GlobalConfig.appearance.transparency.blurEnabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Overscroll")
            subtext: Tr.tr("Lists go past their ends and spring back")
            checked: Config.appearance.overscroll
            onToggled: GlobalConfig.appearance.overscroll = checked
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "rounded_corner"
            label: Tr.tr("Frame corners")
            // TRANSLATORS: %1 = a size in pixels
            valueLabel: GlobalConfig.border.rounding > 0 ? Tr.tr("%1 px").arg(GlobalConfig.border.rounding) : Tr.trCtx("Off", "frame corners")
            value: GlobalConfig.border.rounding / 50
            onMoved: v => GlobalConfig.border.rounding = Math.round(v * 50)
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "line_weight"
            label: Tr.tr("Frame thickness")
            valueLabel: GlobalConfig.border.thickness > 0 ? Tr.tr("%1 px").arg(GlobalConfig.border.thickness) : Tr.trCtx("None", "frame thickness")
            value: GlobalConfig.border.thickness / 30
            onMoved: v => GlobalConfig.border.thickness = Math.round(v * 30)
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "fit_screen"
            label: Tr.tr("Screen corners")
            // TRANSLATORS: %1 = the radius of the screen's rounded corners in pixels
            valueLabel: GlobalConfig.border.screenRounding > 0 ? Tr.tr("%1 px").arg(GlobalConfig.border.screenRounding) : Tr.trCtx("Off", "screen corners")
            value: GlobalConfig.border.screenRounding / 50
            onMoved: v => GlobalConfig.border.screenRounding = Math.round(v * 50)
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Corners in fullscreen")
            subtext: Tr.tr("Keep the screen's corners rounded over fullscreen windows")
            disabled: GlobalConfig.border.screenRounding === 0
            checked: GlobalConfig.border.screenRoundingFullscreen
            onToggled: GlobalConfig.border.screenRoundingFullscreen = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            text: Tr.tr("Dark theme")
            checked: Colours.mode === ColoursImpl.Dark
            onToggled: Colours.setMode(checked ? ColoursImpl.Dark : ColoursImpl.Light)
        }
    }
}
