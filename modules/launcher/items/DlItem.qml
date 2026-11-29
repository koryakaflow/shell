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

    // The row itself, for the list's highlight; the gap under it is part of it (the list has none
    // here), so it grows and shrinks along with it
    readonly property real rowHeight: Tokens.sizes.launcher.itemHeight
    readonly property bool isChild: modelData?.child ?? false

    // An expanded item's options grow out under it and shrink back as it collapses, pushing the rows
    // below along as they do, rather than the rows sliding over them. Only just after it expands:
    // one coming back into view as the list scrolls is there at once.
    property bool grown: !isChild || Date.now() - Downloads.expandedAt > 400
    readonly property bool collapsing: isChild && Downloads.collapsingEntry === modelData?.owner
    readonly property bool shown: grown && !collapsing

    Component.onCompleted: {
        if (!grown)
            Qt.callLater(() => grown = true);
    }

    implicitHeight: shown ? rowHeight + Tokens.spacing.small : 0
    opacity: shown ? 1 : 0
    clip: true

    anchors.left: parent?.left
    anchors.right: parent?.right

    Behavior on implicitHeight {
        enabled: root.isChild

        Anim {
            type: Anim.Standard
        }
    }

    Behavior on opacity {
        enabled: root.isChild

        Anim {
            type: Anim.DefaultEffects
        }
    }

    StateLayer {
        anchors.fill: undefined
        width: parent.width
        height: root.rowHeight

        radius: Tokens.rounding.large
        onClicked: {
            if (Downloads.activate(root.modelData))
                root.list.screenState.launcher = false;
        }
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: Tokens.padding.small
        height: root.rowHeight - Tokens.padding.small * 2
        // An expanded item's options are indented under it
        anchors.leftMargin: Tokens.padding.medium + (root.modelData?.child ? Tokens.padding.extraLarge : 0)
        anchors.rightMargin: Tokens.padding.medium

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
                color: root.modelData?.kind === "info" ? Colours.palette.m3primary : root.modelData?.kind === "status" && root.modelData?.icon === "error" ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                fontStyle: Tokens.font.icon.builders.large.scale(1.3).build()
            }

            // At its own aspect ratio, fitted in. Not rounded: as small as it is, a tall or wide one
            // would come out as a pill.
            Image {
                id: thumb

                anchors.fill: parent

                visible: status === Image.Ready
                asynchronous: true
                // An expanded item's options show their icons; their thumbnail (the item's) is for the preview
                source: root.modelData?.child ? "" : root.modelData?.thumbnail ?? ""
                sourceSize: Qt.size(192, 192)
                fillMode: Image.PreserveAspectFit
            }
        }

        // A playlist item expands to show how it can be downloaded
        MaterialIcon {
            id: chevron

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            visible: root.modelData?.kind === "entry"
            text: Downloads.openEntry === root.modelData?.index ? "expand_less" : "expand_more"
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
