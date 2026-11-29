pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

// Beside the downloads mode's list: the thumbnail of what's behind the link (or how getting it is
// going), and the downloads going on
Item {
    id: root

    required property var option
    required property var list
    required property ScreenState screenState

    readonly property var info: Downloads.info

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

                    // Also while the next one loads, the last one still showing
                    visible: !!root.info && (thumb.status === Image.Ready || thumb.status === Image.Loading && thumb.implicitWidth > 0)
                    radius: Tokens.rounding.medium

                    Image {
                        id: thumb

                        anchors.fill: parent

                        asynchronous: true
                        // The last one stays while moving through the list, rather than a blank in between
                        retainWhileLoading: true
                        source: Downloads.previewOf(root.option)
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

            // The downloads going on, with how they're going
            Repeater {
                model: Downloads.jobs.slice(0, 3)

                ColumnLayout {
                    id: job

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: Tokens.spacing.extraSmall

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spacing.small

                        MaterialIcon {
                            text: "downloading"
                            color: Colours.palette.m3primary
                        }

                        StyledText {
                            Layout.fillWidth: true

                            text: job.modelData.title
                            font: Tokens.font.label.medium
                            elide: Text.ElideRight
                        }

                        StyledText {
                            text: [`${Math.round(job.modelData.progress * 100)}%`, job.modelData.speed, job.modelData.eta].filter(Boolean).join(" • ")
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.small
                        }

                        Item {
                            implicitWidth: cancelIcon.implicitHeight
                            implicitHeight: cancelIcon.implicitHeight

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

                        value: job.modelData.progress
                        wavy: true
                    }
                }
            }

            Flow {
                Layout.fillWidth: true

                spacing: Tokens.spacing.small

                HintButton {
                    visible: !!root.option && root.option.kind !== "status"
                    keys: "↵"
                    label: root.option?.kind === "entry" ? (Downloads.openEntry === root.option.index ? "Collapse" : "Expand") : "Download"
                    onClicked: {
                        if (Downloads.activate(root.option))
                            root.screenState.launcher = false;
                    }
                }

                HintButton {
                    visible: !!root.info
                    keys: "⌥↵"
                    label: root.option?.kind === "entry" ? "Best quality" : "Audio"
                    onClicked: {
                        if (Downloads.quick(root.option))
                            root.screenState.launcher = false;
                    }
                }
            }
        }
    }
}
