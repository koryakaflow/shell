pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.effects
import qs.services

Item {
    id: root

    // Funny binding hack to make lyrics update
    readonly property var _: {
        const p = Players.active;
        if (p)
            Lyrics.setTrack(p.trackArtist, p.trackTitle, p.trackAlbum, p.length);
        else
            Lyrics.clearTrack();
    }

    readonly property real fadeAmount: 0.1
    property list<string> lyricList: Lyrics.lyrics

    layer.enabled: true
    layer.effect: Mask {
        maskSource: mask

        Rectangle {
            id: mask

            layer.enabled: true
            visible: false
            implicitWidth: root.width
            implicitHeight: root.height

            gradient: Gradient {
                orientation: Gradient.Vertical

                GradientStop {
                    color: Qt.alpha("black", 0)
                    position: 0
                }
                GradientStop {
                    color: Qt.alpha("black", 1)
                    position: root.fadeAmount
                }
                GradientStop {
                    color: Qt.alpha("black", 1)
                    position: 1 - root.fadeAmount
                }
                GradientStop {
                    color: Qt.alpha("black", 0)
                    position: 1
                }
            }
        }
    }

    state: {
        if (Lyrics.hasLyrics)
            return "hasLyrics";
        if (Lyrics.loading)
            return "loading";
        return "noLyrics";
    }

    states: [
        State {
            name: "loading"

            PropertyChanges {
                loadingIndicator.opacity: 1
                lyrics.opacity: 0
                noLyrics.opacity: 0
            }
        },
        State {
            name: "hasLyrics"

            PropertyChanges {
                loadingIndicator.opacity: 0
                lyrics.opacity: 1
                noLyrics.opacity: 0
            }
        },
        State {
            name: "noLyrics"

            PropertyChanges {
                loadingIndicator.opacity: 0
                lyrics.opacity: 0
                noLyrics.opacity: 1
            }
        }
    ]

    transitions: [
        Transition {
            from: "loading"

            SequentialAnimation {
                Anim {
                    target: loadingIndicator
                    property: "opacity"
                    type: Anim.DefaultEffects
                }
                Anim {
                    targets: [lyrics, noLyrics]
                    property: "opacity"
                    type: Anim.SlowEffects
                }
            }
        },
        Transition {
            from: "hasLyrics"

            SequentialAnimation {
                Anim {
                    target: lyrics
                    property: "opacity"
                    type: Anim.DefaultEffects
                }
                Anim {
                    targets: [loadingIndicator, noLyrics]
                    property: "opacity"
                    type: Anim.SlowEffects
                }
            }
        },
        Transition {
            from: "noLyrics"

            SequentialAnimation {
                Anim {
                    target: noLyrics
                    property: "opacity"
                    type: Anim.DefaultEffects
                }
                Anim {
                    targets: [loadingIndicator, lyrics]
                    property: "opacity"
                    type: Anim.SlowEffects
                }
            }
        }
    ]

    Loader {
        id: loadingIndicator

        anchors.centerIn: parent
        asynchronous: true
        active: opacity > 0
        opacity: 0

        sourceComponent: ColumnLayout {
            spacing: Tokens.spacing.large

            StyledRect {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: shape.implicitSize + Tokens.padding.medium * 2
                implicitHeight: shape.implicitSize + Tokens.padding.medium * 2
                color: Colours.palette.primaryContainer
                radius: Tokens.rounding.full

                LoadingIndicator {
                    id: shape

                    anchors.centerIn: parent
                    implicitSize: Math.round(Tokens.sizes.dashboard.mediaSectionWidth / 5)
                    containsIcon: true // This removes the pentagon, which is not centered
                }
            }

            StyledText {
                text: Tr.tr("Loading lyrics...")
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.title.medium
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    Loader {
        id: noLyrics

        anchors.centerIn: parent
        asynchronous: true
        active: opacity > 0
        opacity: 0

        sourceComponent: ColumnLayout {
            spacing: Tokens.spacing.small

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "sentiment_sad"
                fontStyle: Tokens.font.icon.builders.large.scale(2).build()
                color: Colours.palette.outline
            }

            StyledText {
                text: Tr.tr("No lyrics found")
                color: Colours.palette.outline
                font: Tokens.font.title.medium
            }
        }
    }

    // The current line is kept in the middle, on one animation. Scrolled by hand, it's
    // left alone for a few seconds before it follows the song again.
    StyledFlickable {
        id: lyrics

        readonly property int currentIndex: {
            root.lyricList; // Update when the lyrics change
            return Lyrics.indexForTime(Players.active?.position ?? 0);
        }
        property bool following: true
        // Set while we move it ourselves without the animation, so it isn't taken for a scroll
        property bool jumping

        function follow(animate: bool): void {
            if (following)
                scrollTo(currentIndex, animate);
        }

        function scrollTo(index: int, animate: bool): void {
            lines.forceLayout();
            const item = linesRepeater.itemAt(Math.max(0, index));
            if (!item)
                return;

            // Lines sit half a height down, so the middle of the view is at contentY + height / 2
            const target = item.y + item.height / 2;
            if (animate && visible) {
                // Already on its way there: restarting would only change its pace
                if (scrollAnim.running && scrollAnim.to === target)
                    return;
                scrollAnim.to = target;
                scrollAnim.restart();
            } else {
                scrollAnim.stop();
                jumping = true;
                contentY = target;
                jumping = false;
            }
        }

        anchors.fill: parent
        anchors.topMargin: parent.height * root.fadeAmount / 2
        anchors.bottomMargin: parent.height * root.fadeAmount / 2

        contentWidth: width
        contentHeight: lines.height + height

        opacity: 0
        enabled: opacity > 0

        onCurrentIndexChanged: follow(true)
        onWidthChanged: Qt.callLater(() => lyrics?.follow?.(false))
        onHeightChanged: Qt.callLater(() => lyrics?.follow?.(false))
        onVisibleChanged: {
            if (visible)
                Qt.callLater(() => lyrics?.follow?.(false));
        }
        onContentYChanged: {
            if (scrollAnim.running || jumping)
                return;
            following = false;
            resumeTimer.restart();
        }

        Component.onCompleted: Qt.callLater(() => lyrics?.follow?.(false))

        Connections {
            function onLyricListChanged(): void {
                lyrics.following = true;
                resumeTimer.stop();
                Qt.callLater(() => lyrics?.follow?.(false));
            }

            target: root
        }

        Anim {
            id: scrollAnim

            target: lyrics
            property: "contentY"
            type: Anim.Emphasized
        }

        Timer {
            id: resumeTimer

            interval: 3000
            onTriggered: {
                lyrics.following = true;
                lyrics.follow(true);
            }
        }

        Column {
            id: lines

            y: lyrics.height / 2
            width: lyrics.width
            spacing: Tokens.spacing.small

            // The dashboard builds its panes asynchronously, a few lines per frame, so
            // the current line may only turn up after the first attempts to centre it
            onHeightChanged: Qt.callLater(() => lyrics?.follow?.(false))

            Repeater {
                id: linesRepeater

                model: root.lyricList

                StyledText {
                    id: lyric

                    required property string modelData
                    required property int index
                    readonly property bool isCurrent: index === lyrics.currentIndex
                    property real effectScale: isCurrent ? 1 : 0

                    width: lines.width

                    text: modelData || ". . ."
                    color: isCurrent ? Colours.palette.primary : mouse.containsMouse ? Colours.palette.onSurface : Colours.palette.outline
                    font: Tokens.font.body.medium
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere

                    layer.enabled: effectScale > 0
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: Colours.palette.primary
                        shadowOpacity: 0.5 * lyric.effectScale
                        shadowBlur: 0.6 * lyric.effectScale
                        blur: 0.4 * lyric.effectScale
                    }

                    Behavior on effectScale {
                        Anim {
                            type: Anim.SlowEffects
                        }
                    }

                    MouseArea {
                        id: mouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: {
                            // Straight to the line, not first to the one playing until
                            // the player reports the new position; following from there
                            lyrics.following = true;
                            resumeTimer.stop();
                            lyrics.scrollTo(lyric.index, true);
                            const p = Players.active;
                            if (p)
                                p.position = Lyrics.timeForIndex(lyric.index);
                        }
                    }
                }
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    Behavior on lyricList {
        SequentialAnimation {
            Anim {
                target: lyrics
                property: "opacity"
                to: 0
                type: Anim.DefaultEffects
            }
            PropertyAction {}
            Anim {
                target: lyrics
                property: "opacity"
                to: 1
                type: Anim.SlowEffects
            }
        }
    }
}
