import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Caelestia.Config
import Caelestia.I18n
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
    implicitHeight: Tokens.sizes.dashboard.mediaTabHeight + (props.showMixer ? mixer.implicitHeight + Tokens.spacing.large : 0)

    BackgroundShapes {
        anchors.fill: parent
    }

    RowLayout {
        id: player

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        height: Tokens.sizes.dashboard.mediaTabHeight - Tokens.padding.large * 2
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
                        color: Colours.palette.m3primaryContainer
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
                            color: Colours.palette.m3onPrimaryContainer
                        }
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Nothing playing")
                        font: Tokens.font.headline.medium
                    }

                    StyledText {
                        text: Tr.tr("Play something for it to show up here!")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }
            }

            Loader {
                id: content

                anchors.fill: parent
                asynchronous: true
                active: opacity > 0

                sourceComponent: RowLayout {
                    spacing: Tokens.spacing.extraLarge

                    Details {
                        Layout.fillWidth: true
                    }

                    LyricsAndSelector {
                        Layout.fillHeight: true
                        implicitWidth: Tokens.sizes.dashboard.mediaSectionWidth
                    }
                }
            }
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

    // In the corner by the cover, which is round
    IconButton {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Tokens.padding.large

        icon: "tune"
        type: IconButton.Tonal
        isRound: true
        checked: root.props.showMixer
        onClicked: root.props.showMixer = !root.props.showMixer
    }
}
