pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils

// The apps playing audio, each with its own volume: what Settings > Audio > App volumes has, as a
// panel under the player. Only what plays (Stream/Output/Audio), not recordings.
StyledRect {
    id: root

    readonly property list<PwNode> streams: Audio.streams.filter(s => s.properties["media.class"] === "Stream/Output/Audio")
    // Up to this many rows before it scrolls
    readonly property int maxRows: 4
    readonly property real rowHeight: 24 + Tokens.spacing.extraSmall + Tokens.padding.medium * 2

    implicitHeight: header.implicitHeight + Tokens.padding.medium * 2 + Tokens.spacing.small + (streams.length === 0 ? empty.implicitHeight : Math.min(streams.length, maxRows) * (rowHeight + list.spacing) - list.spacing)

    color: Colours.tPalette.surfaceContainer
    radius: Tokens.rounding.large

    RowLayout {
        id: header

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.small

        MaterialIcon {
            text: "tune"
            color: Colours.palette.onSurfaceVariant
        }

        StyledText {
            Layout.fillWidth: true
            text: Tr.tr("App volumes")
            color: Colours.palette.onSurfaceVariant
            font: Tokens.font.body.medium
        }

        StyledText {
            visible: root.streams.length > 0
            text: Tr.trN("%n app", "%n apps", root.streams.length)
            color: Colours.palette.outline
            font: Tokens.font.label.small
        }
    }

    StyledText {
        id: empty

        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.margins: Tokens.padding.medium
        anchors.topMargin: Tokens.spacing.small
        visible: root.streams.length === 0
        text: Tr.tr("No apps playing audio")
        color: Colours.palette.outline
        font: Tokens.font.body.small
    }

    StyledListView {
        id: list

        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.medium
        anchors.topMargin: Tokens.spacing.small
        clip: true
        spacing: Tokens.spacing.extraSmall
        model: root.streams

        delegate: ColumnLayout {
            id: row

            required property PwNode modelData
            readonly property real volume: modelData?.audio?.volume ?? 0
            readonly property bool muted: modelData?.audio?.muted ?? false
            readonly property string iconName: modelData?.properties["application.icon-name"] ?? ""

            width: list.width
            height: root.rowHeight
            spacing: Tokens.spacing.extraSmall

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.small

                // The app's icon if it has one; a click mutes it
                Item {
                    implicitWidth: 24
                    implicitHeight: 24

                    IconImage {
                        id: appIcon

                        anchors.fill: parent
                        visible: status === Image.Ready && !row.muted
                        source: row.iconName ? Quickshell.iconPath(row.iconName, true) : ""
                        asynchronous: true
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: !appIcon.visible
                        text: Icons.getVolumeIcon(row.volume, row.muted)
                        color: row.muted ? Colours.palette.error : Colours.palette.onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    StateLayer {
                        anchors.margins: -Tokens.padding.extraSmall
                        radius: Tokens.rounding.full
                        onClicked: Audio.setStreamMuted(row.modelData, !row.muted)
                    }
                }

                StyledText {
                    Layout.fillWidth: !media.visible
                    text: Audio.getStreamName(row.modelData)
                    color: row.muted ? Colours.palette.outline : Colours.palette.onSurface
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }

                // What it plays, to tell the same app's streams apart
                StyledText {
                    id: media

                    Layout.fillWidth: true
                    visible: text
                    text: Audio.getStreamMedia(row.modelData)
                    color: Colours.palette.outline
                    font: Tokens.font.body.small
                    elide: Text.ElideRight
                }

                StyledText {
                    text: row.muted ? Tr.tr("Muted") : Strings.percentOne(row.volume)
                    color: Colours.palette.outline
                    font: Tokens.font.label.medium
                }
            }

            // No wheel on it: the wheel scrolls the list
            StyledSlider {
                Layout.fillWidth: true
                implicitHeight: Tokens.padding.medium * 2

                enabled: !row.muted
                to: GlobalConfig.services.maxVolume
                value: row.volume
                onInteraction: v => Audio.setStreamVolume(row.modelData, v)
            }
        }
    }
}
