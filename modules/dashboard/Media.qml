import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.services
import qs.modules.dashboard.media

Item {
    id: root

    required property ScreenState screenState

    // The app volumes panel under the player, kept open or closed across openings
    readonly property PersistentProperties props: PersistentProperties {
        property bool showMixer

        reloadableId: "dashboardMediaMixer"
    }

    implicitWidth: Tokens.sizes.dashboard.mediaTabWidth
    // The tab grows by the panel, rather than the panel eating into the player. Not animated
    // here: the dashboard animates to its tab's size; the panel itself stretches open on the same
    // animation (as cykler-caelestia's drawers do)
    implicitHeight: playerHeight + Tokens.padding.large * 2 + (props.showMixer ? mixer.implicitHeight + Tokens.spacing.large : 0)
    // The header over a square for the cover: the visualiser round it is as wide as its column,
    // so with less height than that it ran into the header
    readonly property real playerHeight: Math.max(Tokens.sizes.dashboard.mediaTabHeight - Tokens.padding.large * 2, header.implicitHeight + Tokens.spacing.medium + Tokens.sizes.dashboard.mediaSectionWidth)

    BackgroundShapes {
        anchors.fill: parent
    }

    // As in cykler-caelestia: the player's column has the header (the panel toggle and which
    // player it controls) over the cover and the details, and the lyrics beside it run the
    // full height of the tab
    RowLayout {
        id: player

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        height: root.playerHeight
        spacing: Tokens.spacing.extraLarge

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.spacing.medium

            RowLayout {
                id: header

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall

                IconButton {
                    icon: "tune"
                    type: root.props.showMixer ? IconButton.Filled : IconButton.Tonal
                    checked: root.props.showMixer
                    onClicked: root.props.showMixer = !root.props.showMixer
                }

                // Its menu drops over the cover and details, leaving the lyrics clear
                SplitButton {
                    type: SplitButton.Tonal
                    expandOnLeft: true
                    disabled: !Players.list.length
                    active: menuItems.find(m => m.modelData === Players.active) ?? menuItems[0] ?? null
                    menu.onItemSelected: item => Players.manualActive = (item as PlayerItem).modelData

                    menuItems: playerList.instances
                    fallbackIcon: "music_off"
                    fallbackText: Tr.trCtx("No players", "no media players active")

                    label.Layout.maximumWidth: Tokens.sizes.dashboard.mediaSectionWidth
                    label.elide: Text.ElideRight

                    stateLayer.disabled: true

                    Variants {
                        id: playerList

                        model: Players.list

                        PlayerItem {}
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Tokens.spacing.extraLarge

                CoverVisualiser {
                    Layout.fillHeight: true
                    implicitWidth: Tokens.sizes.dashboard.mediaSectionWidth
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    state: Players.active ? "" : "noMedia"

                    states: State {
                        name: "noMedia"

                        PropertyChanges {
                            noMedia.opacity: 1
                            content.opacity: 0
                        }
                    }

                    transitions: [
                        Transition {
                            from: ""

                            SequentialAnimation {
                                Anim {
                                    target: content
                                    property: "opacity"
                                    type: Anim.DefaultEffects
                                }
                                Anim {
                                    target: noMedia
                                    property: "opacity"
                                    type: Anim.SlowEffects
                                }
                            }
                        },
                        Transition {
                            to: ""

                            SequentialAnimation {
                                Anim {
                                    target: noMedia
                                    property: "opacity"
                                    type: Anim.DefaultEffects
                                }
                                Anim {
                                    target: content
                                    property: "opacity"
                                    type: Anim.SlowEffects
                                }
                            }
                        }
                    ]

                    Loader {
                        id: noMedia

                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -Tokens.padding.extraLarge * 2
                        asynchronous: true
                        active: opacity > 0
                        opacity: 0

                        sourceComponent: ColumnLayout {
                            spacing: Tokens.spacing.small

                            MaterialShape {
                                Layout.topMargin: (pathBounds().height - implicitSize) / 2
                                Layout.bottomMargin: (pathBounds().height - implicitSize) / 2 + Tokens.spacing.small
                                Layout.alignment: Qt.AlignHCenter
                                color: Colours.palette.primaryContainer
                                implicitSize: icon.implicitHeight + Tokens.padding.extraLarge * 2
                                shape: MaterialShape.ClamShell

                                Behavior on color {
                                    CAnim {}
                                }

                                MaterialIcon {
                                    id: icon

                                    anchors.centerIn: parent
                                    text: "queue_music"
                                    fontStyle: Tokens.font.icon.builders.large.scale(2).build()
                                    color: Colours.palette.onPrimaryContainer
                                }
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: Tr.tr("Nothing playing")
                                font: Tokens.font.headline.medium
                            }

                            StyledText {
                                text: Tr.tr("Play something for it to show up here!")
                                color: Colours.palette.onSurfaceVariant
                                font: Tokens.font.body.large
                            }
                        }
                    }

                    Loader {
                        id: content

                        anchors.fill: parent
                        asynchronous: true
                        active: opacity > 0

                        // In a layout of its own, so the details keep their height and stay centred
                        sourceComponent: RowLayout {
                            Details {
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }

        LyricsAndSelector {
            Layout.fillHeight: true
            implicitWidth: Tokens.sizes.dashboard.mediaSectionWidth
        }
    }

    Item {
        anchors.top: player.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: root.props.showMixer ? Tokens.spacing.large : 0
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        height: root.props.showMixer ? mixer.implicitHeight : 0
        clip: true
        visible: height > 0

        Behavior on anchors.topMargin {
            Anim {}
        }

        Behavior on height {
            Anim {}
        }

        AppVolumes {
            id: mixer

            anchors.fill: parent
            opacity: root.props.showMixer ? 1 : 0

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }
    }
}
