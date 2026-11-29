pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.launcher.services

// A way to download what's behind the link in the downloads mode: what it is (at the top, which
// downloads it at its best), a preset, or a format
Item {
    id: root

    required property var modelData
    required property var list

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        onClicked: {
            if (Downloads.activate(root.modelData))
                root.list.screenState.launcher = false;
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Tokens.padding.medium
        anchors.rightMargin: Tokens.padding.medium
        anchors.margins: Tokens.padding.small

        // Its thumbnail, if it has its own (what's behind the link, or an item of a playlist), else
        // an icon for what it downloads
        // As wide as a 16:9 thumbnail, so the text lines up whatever's beside it
        Item {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: parent.height * 0.8
            implicitWidth: implicitHeight * 16 / 9

            MaterialIcon {
                anchors.centerIn: parent

                visible: thumb.status !== Image.Ready
                text: root.modelData?.icon ?? "download"
                color: root.modelData?.kind === "info" ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }

            // At its own aspect ratio, fitted in, and rounded at its own edges
            ClipRect {
                readonly property real fit: thumb.implicitWidth > 0 && thumb.implicitHeight > 0 ? Math.min(icon.width / thumb.implicitWidth, icon.height / thumb.implicitHeight) : 0

                anchors.centerIn: parent
                width: thumb.implicitWidth * fit
                height: thumb.implicitHeight * fit

                visible: thumb.status === Image.Ready
                radius: Tokens.rounding.small

                Image {
                    id: thumb

                    anchors.fill: parent

                    asynchronous: true
                    source: root.modelData?.thumbnail ?? ""
                    sourceSize: Qt.size(192, 192)
                }
            }
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.right: parent.right
            anchors.verticalCenter: icon.verticalCenter

            implicitHeight: name.implicitHeight + desc.implicitHeight

            StyledText {
                id: name

                anchors.left: parent.left
                anchors.right: parent.right

                text: root.modelData?.label ?? ""
                color: Colours.palette.m3onSurface
                font: Tokens.font.body.medium
                elide: Text.ElideRight
            }

            StyledText {
                id: desc

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: name.bottom

                text: root.modelData?.detail ?? ""
                font: Tokens.font.body.small
                color: Colours.palette.m3outline
                elide: Text.ElideRight
            }
        }
    }
}
