pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

// Beside the downloads mode's list: what's behind the link, the option selected, and the downloads
// going on
Item {
    id: root

    required property var option
    required property var list
    required property ScreenState screenState

    readonly property var info: Downloads.info
    readonly property bool isPlaylist: info?._type === "playlist"

    function copyLink(): void {
        Quickshell.execDetached(["wl-copy", Downloads.info?.webpage_url || Downloads.url]);
    }

    StyledRect {
        anchors.fill: parent
        anchors.margins: Tokens.padding.small

        clip: true
        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Tokens.padding.medium

            spacing: Tokens.spacing.medium

            Item {
                Layout.fillWidth: true
                implicitHeight: typeBadge.implicitHeight

                Badge {
                    id: typeBadge

                    anchors.left: parent.left

                    primary: true
                    icon: root.info ? (root.isPlaylist ? "playlist_play" : "movie") : "download"
                    label: root.info ? (root.isPlaylist ? "Playlist" : "Video") : "Downloads"
                }

                Badge {
                    anchors.right: parent.right

                    visible: label !== ""
                    label: root.isPlaylist ? `${root.info.entries?.length ?? 0} items` : Downloads.formatDuration(root.info?.duration ?? 0)
                }
            }

            // What's behind the link, or how fetching it is going
            Item {
                id: area

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 48

                // The size something of the given size is shown at in here, at its aspect ratio
                function fit(natural: size): size {
                    if (natural.width <= 0 || natural.height <= 0)
                        return Qt.size(0, 0);
                    const scale = Math.min(width / natural.width, height / natural.height);
                    return Qt.size(natural.width * scale, natural.height * scale);
                }

                ClipRect {
                    readonly property size fitted: area.fit(Qt.size(thumb.implicitWidth, thumb.implicitHeight))

                    anchors.centerIn: parent
                    width: fitted.width
                    height: fitted.height

                    visible: !!root.info && thumb.status === Image.Ready
                    radius: Tokens.rounding.medium

                    Image {
                        id: thumb

                        anchors.fill: parent

                        asynchronous: true
                        source: root.info?.thumbnail ?? root.info?.thumbnails?.[root.info.thumbnails.length - 1]?.url ?? ""
                        sourceSize: Qt.size(640, 640)
                    }
                }

                Column {
                    anchors.centerIn: parent

                    visible: !root.info
                    spacing: Tokens.spacing.small

                    LoadingIndicator {
                        anchors.horizontalCenter: parent.horizontalCenter

                        visible: Downloads.loading
                        implicitSize: 48
                    }

                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter

                        visible: !Downloads.loading
                        text: Downloads.error ? "error" : "link"
                        color: Downloads.error ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter

                        width: Math.min(implicitWidth, area.width)
                        text: Downloads.loading ? "Fetching info…" : Downloads.error || "Paste a link to download"
                        color: Downloads.error ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true

                visible: !!root.info
                spacing: 0

                StyledText {
                    Layout.fillWidth: true

                    text: root.info?.title ?? ""
                    font: Tokens.font.body.medium
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true

                    text: [root.info?.uploader ?? root.info?.channel ?? "", root.option ? `${root.option.label}${root.option.detail ? ` • ${root.option.detail}` : ""}` : ""].filter(Boolean).join("\n")
                    color: Colours.palette.m3outline
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }
            }

            // The latest downloads, with how they're going
            Repeater {
                model: Downloads.jobs.slice(0, 2)

                ColumnLayout {
                    id: job

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            text: job.modelData.running ? "downloading" : job.modelData.done ? "download_done" : "error"
                            color: job.modelData.failed ? Colours.palette.m3error : Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.fillWidth: true

                            text: job.modelData.title
                            font: Tokens.font.label.medium
                            elide: Text.ElideRight
                        }

                        StyledText {
                            text: job.modelData.running ? [`${Math.round(job.modelData.progress * 100)}%`, job.modelData.speed, job.modelData.eta].filter(Boolean).join(" • ") : job.modelData.done ? "Done" : job.modelData.cancelled ? "Cancelled" : "Failed"
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.small
                        }

                        Item {
                            implicitWidth: cancelIcon.implicitHeight
                            implicitHeight: cancelIcon.implicitHeight

                            visible: job.modelData.running

                            StateLayer {
                                radius: Tokens.rounding.full
                                onClicked: Downloads.cancel(job.modelData)
                            }

                            MaterialIcon {
                                id: cancelIcon

                                anchors.centerIn: parent
                                text: "close"
                                color: Colours.palette.m3onSurfaceVariant
                            }
                        }
                    }

                    StyledProgressBar {
                        Layout.fillWidth: true
                        implicitHeight: Tokens.padding.small

                        visible: job.modelData.running
                        value: job.modelData.progress
                        wavy: true
                    }
                }
            }

            Flow {
                Layout.fillWidth: true

                spacing: Tokens.spacing.small

                HintButton {
                    visible: !!root.option
                    keys: "↵"
                    label: root.option?.kind === "more" ? "Show" : "Download"
                    onClicked: {
                        if (Downloads.activate(root.option))
                            root.screenState.launcher = false;
                    }
                }

                HintButton {
                    visible: !!root.info
                    keys: "⌥↵"
                    label: "Audio"
                    onClicked: {
                        if (Downloads.startAudio())
                            root.screenState.launcher = false;
                    }
                }

                HintButton {
                    visible: !!root.info
                    keys: "⌥C"
                    label: "Copy link"
                    onClicked: root.copyLink()
                }

                HintButton {
                    visible: Downloads.jobs.some(j => !j.running)
                    keys: "⌥X"
                    label: "Clear finished"
                    onClicked: Downloads.clearFinished()
                }
            }
        }
    }

    component Badge: StyledRect {
        id: badge

        property string icon
        property bool primary
        required property string label

        implicitWidth: badgeRow.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: badgeRow.implicitHeight + Tokens.padding.small

        radius: Tokens.rounding.full
        color: primary ? Colours.palette.m3secondaryContainer : Colours.palette.m3surfaceContainerHighest

        Row {
            id: badgeRow

            anchors.centerIn: parent

            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                anchors.verticalCenter: parent.verticalCenter

                visible: badge.icon !== ""
                text: badge.icon
                color: badge.primary ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter

                text: badge.label
                color: badge.primary ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
            }
        }
    }
}
