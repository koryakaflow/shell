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
    required property int index
    required property var list

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        // Moving the mouse over it selects it, as the arrow keys do, so there's one thing in focus
        // (which the preview shows). Only on moving, not as the list scrolls under a still pointer.
        onPositionChanged: root.list.currentIndex = root.index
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
                color: root.modelData?.kind === "info" || root.modelData?.kind === "back" ? Colours.palette.m3primary : root.modelData?.kind === "status" && root.modelData?.icon === "error" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }

            // At its own aspect ratio, fitted in. Not rounded: as small as it is, a tall or wide one
            // would come out as a pill.
            Image {
                id: thumb

                anchors.fill: parent

                visible: status === Image.Ready
                asynchronous: true
                // The way back shows its arrow; its thumbnail is for the preview
                source: root.modelData?.kind === "back" ? "" : root.modelData?.thumbnail ?? ""
                sourceSize: Qt.size(192, 192)
                fillMode: Image.PreserveAspectFit
            }
        }

        // A playlist item opens to choose how to download it
        MaterialIcon {
            id: chevron

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            visible: root.modelData?.kind === "entry"
            text: "chevron_right"
            color: Colours.palette.m3onSurfaceVariant
        }

        Item {
            anchors.left: icon.right
            anchors.leftMargin: Tokens.spacing.medium
            anchors.right: chevron.visible ? chevron.left : parent.right
            anchors.rightMargin: chevron.visible ? Tokens.spacing.small : 0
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
