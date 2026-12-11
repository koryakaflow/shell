pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services
import qs.modules.areapicker

Item {
    id: root

    required property ShellScreen screen
    required property string path

    readonly property int padding: Tokens.padding.large
    // Captures are usually screen sized, so keep it a thumbnail
    readonly property real maxImageWidth: Math.max(1, Math.round(screen.width / 5))
    readonly property real maxImageHeight: Math.max(1, Math.round(screen.height / 5))

    implicitWidth: Math.max(captureImage.implicitWidth, footer.implicitWidth) + padding * 2
    implicitHeight: captureImage.implicitHeight + footer.implicitHeight + padding * 2 + Tokens.spacing.medium

    HoverHandler {
        onHoveredChanged: Screenshots.held = hovered
    }

    ClipRect {
        id: captureImage

        anchors.top: parent.top
        anchors.topMargin: root.padding
        anchors.horizontalCenter: parent.horizontalCenter

        implicitWidth: img.width
        implicitHeight: img.height
        radius: Tokens.rounding.large
        color: Colours.tPalette.m3surfaceContainerHigh

        Image {
            id: img

            // Never blown up past the thumbnail, so a small capture previews small
            readonly property real previewScale: implicitWidth > 0 && implicitHeight > 0 ? Math.min(1, root.maxImageWidth / implicitWidth, root.maxImageHeight / implicitHeight) : 1

            // Not decoded at full size just to be shown as a thumbnail
            sourceSize: Qt.size(root.maxImageWidth * 2, root.maxImageHeight * 2)
            width: Math.round(implicitWidth * previewScale)
            height: Math.round(implicitHeight * previewScale)
            anchors.centerIn: parent
            asynchronous: true
            cache: false
            fillMode: Image.PreserveAspectFit
            source: root.path ? Qt.resolvedUrl(root.path) : ""
        }

        // How long is left before the capture is let go
        StyledRect {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            implicitWidth: parent.width * Screenshots.remaining
            implicitHeight: 3
            color: Colours.palette.m3primary
        }

        StateLayer {
            onClicked: Screenshots.edit()
        }
    }

    RowLayout {
        id: footer

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        spacing: Tokens.spacing.small

        MaterialIcon {
            text: "screenshot_monitor"
            color: Colours.palette.m3primary
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.spacing.extraSmall
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Copied")
                font: Tokens.font.title.small
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: Tr.tr("Click to edit")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.small
                elide: Text.ElideRight
            }
        }

        IconButton {
            icon: "edit"
            type: IconButton.Tonal
            onClicked: Screenshots.edit()
        }

        IconButton {
            icon: "save"
            type: IconButton.Filled
            onClicked: Screenshots.save()
        }
    }
}
