pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.launcher.items
import qs.modules.launcher.services

Item {
    id: root

    required property var entry
    required property var list
    required property ScreenState screenState

    // What's on screen trails the selected entry until the new content has loaded,
    // so skimming through the list doesn't flash placeholder content in between
    property var shown: null
    property string fullText
    property bool textLoaded
    property string loadingKey

    readonly property string key: entry ? Clipboard.keyOf(entry) : ""

    // A copied image or video file (its path, or a file:// URI to it) is previewed like an image.
    // With several files, the first one.
    // Known from the list's preview of it already, so it isn't shown as text while the text loads
    readonly property string mediaUri: {
        if (!shown || shown.image)
            return "";
        const first = (textLoaded ? fullText : shown.preview).trim().split("\n")[0].trim();
        if (first.startsWith("file://"))
            return first;
        return first.startsWith("/") ? `file://${encodeURI(first)}` : "";
    }
    readonly property string mediaExt: mediaUri.slice(mediaUri.lastIndexOf(".") + 1).toLowerCase()
    readonly property string mediaKind: {
        if (/^(png|jpe?g|webp|gif|bmp|svg|avif|tiff?|jxl)$/.test(mediaExt))
            return "image";
        if (/^(mp4|mkv|webm|mov|avi|m4v|wmv|flv|mpe?g|ts)$/.test(mediaExt))
            return "video";
        return "";
    }
    property string videoThumb
    readonly property string mediaSource: mediaKind === "image" ? mediaUri : mediaKind === "video" && videoThumb ? `file://${videoThumb}` : ""
    // Only once it has loaded: a file that's gone or can't be read stays as text
    readonly property bool showsMedia: mediaKind !== "" && mediaImage.status === Image.Ready
    // Neither the text nor the image until it's known which of them it is
    readonly property bool mediaPending: mediaKind !== "" && (mediaImage.status === Image.Loading || thumbProc.running)

    onMediaUriChanged: {
        videoThumb = "";
        thumbProc.running = false;
        if (mediaKind !== "video")
            return;

        const out = `${Clipboard.imageDir}/thumb-${Qt.md5(mediaUri)}.png`;
        thumbProc.out = out;
        thumbProc.exec(["sh", "-c", 'mkdir -p "$(dirname "$2")" && { [ -s "$2" ] || ffmpegthumbnailer -i "$1" -o "$2" -s 720 -q 8; }', "sh", decodeURIComponent(mediaUri.slice(7)), out]);
    }

    Process {
        id: thumbProc

        property string out

        onExited: code => {
            if (code === 0)
                root.videoThumb = out;
        }
    }

    readonly property string infoText: {
        if (!shown)
            return "";
        if (showsMedia)
            return mediaExt.toUpperCase();
        if (shown.image || !textLoaded)
            return shown.info ?? "";

        const max = GlobalConfig.launcher.clipboard.previewMaxChars;
        return fullText.length >= max ? Tr.tr("%1+ chars").arg(max) : Tr.trN("%n char", "%n chars", fullText.length);
    }

    function load(): void {
        loadTimer.stop();
        textProc.running = false;

        // Images load themselves
        if (!entry || entry.image)
            return;

        if (!shown) {
            // Nothing on screen yet, so show the preview text right away
            shown = Clipboard.snapshot(entry);
            fullText = "";
            textLoaded = false;
        }

        loadTimer.restart();
    }

    onKeyChanged: load()
    Component.onCompleted: load()

    // Debounced so skimming the list doesn't decode every entry
    Timer {
        id: loadTimer

        interval: 80
        onTriggered: {
            if (!root.entry)
                return;
            root.loadingKey = root.key;
            textProc.exec(Clipboard.textCommand(root.entry));
        }
    }

    Process {
        id: textProc

        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.entry || root.entry.image || root.loadingKey !== root.key)
                    return;

                root.fullText = text.slice(0, GlobalConfig.launcher.clipboard.previewMaxChars);
                root.textLoaded = true;
                root.shown = Clipboard.snapshot(root.entry);
            }
        }
    }

    StyledRect {
        id: card

        anchors.fill: parent
        anchors.margins: Tokens.padding.small

        visible: !!root.entry && !!root.shown
        clip: true
        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large

        Item {
            id: inner

            anchors.fill: parent
            anchors.margins: Tokens.padding.medium

            Item {
                id: header

                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right

                implicitHeight: typeBadge.implicitHeight

                Badge {
                    id: typeBadge

                    anchors.left: parent.left

                    primary: true
                    icon: root.shown?.image ? "image" : root.showsMedia ? (root.mediaKind === "video" ? "movie" : "image") : "notes"
                    label: root.shown?.image ? Tr.tr("Image") : root.showsMedia ? (root.mediaKind === "video" ? Tr.tr("Video file") : Tr.tr("Image file")) : Tr.tr("Text")
                }

                Badge {
                    anchors.right: parent.right

                    label: root.infoText
                }
            }

            // Text sits on a sheet filling this; an image (copied, or a copied image or video file) is
            // shown on its own instead, fitted in it and rounded at its own edges
            Item {
                id: area

                anchors.top: header.bottom
                anchors.topMargin: Tokens.spacing.medium
                anchors.bottom: buttons.top
                anchors.bottomMargin: Tokens.spacing.medium
                anchors.left: parent.left
                anchors.right: parent.right

                // The size something of the given size is shown at in here, at its aspect ratio
                function fit(natural: size): size {
                    if (natural.width <= 0 || natural.height <= 0)
                        return Qt.size(0, 0);
                    const scale = Math.min(width / natural.width, height / natural.height);
                    return Qt.size(natural.width * scale, natural.height * scale);
                }

                ClipRect {
                    anchors.fill: parent

                    visible: !!root.shown && !root.shown.image && !root.showsMedia && !root.mediaPending
                    radius: Tokens.rounding.medium
                    color: Colours.palette.m3surfaceContainerLowest

                    StyledText {
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium

                        text: root.textLoaded ? root.fullText : (root.shown?.preview ?? "")
                        font: Tokens.font.body.small
                        wrapMode: Text.Wrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignTop
                    }
                }

                ClipRect {
                    readonly property size fitted: area.fit(clipImage.item?.naturalSize ?? Qt.size(0, 0))

                    anchors.centerIn: parent
                    width: fitted.width
                    height: fitted.height

                    visible: root.shown?.image ?? false
                    radius: Tokens.rounding.medium

                    Loader {
                        id: clipImage

                        anchors.fill: parent

                        // Stays around while an image is on screen, even if a text entry is selected
                        active: (root.entry?.image ?? false) || (root.shown?.image ?? false)

                        sourceComponent: ClipImage {
                            entry: root.entry?.image ? root.entry : root.shown
                            fillMode: Image.Stretch
                            onLoaded: {
                                if (!root.entry?.image || Clipboard.keyOf(entry) !== root.key)
                                    return;

                                root.shown = Clipboard.snapshot(root.entry);
                                root.textLoaded = false;
                            }
                        }
                    }
                }

                ClipRect {
                    readonly property size fitted: area.fit(Qt.size(mediaImage.implicitWidth, mediaImage.implicitHeight))

                    anchors.centerIn: parent
                    width: fitted.width
                    height: fitted.height

                    visible: root.showsMedia
                    radius: Tokens.rounding.medium

                    Image {
                        id: mediaImage

                        anchors.fill: parent

                        asynchronous: true
                        source: root.mediaSource
                        sourceSize: Qt.size(1024, 1024)
                    }
                }
            }

            Flow {
                id: buttons

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom

                spacing: Tokens.spacing.small

                HintButton {
                    keys: "↵"
                    label: Tr.tr("Copy")
                    onClicked: {
                        Clipboard.copy(root.entry);
                        root.screenState.launcher = false;
                    }
                }

                HintButton {
                    keys: "⌥↵"
                    label: Tr.tr("Paste")
                    onClicked: {
                        Clipboard.paste(root.entry);
                        root.screenState.launcher = false;
                    }
                }

                HintButton {
                    keys: "⌥P"
                    label: root.entry?.pinned ? Tr.tr("Unpin") : Tr.tr("Pin")
                    onClicked: root.list?.togglePinClip(root.entry)
                }

                HintButton {
                    keys: "Del"
                    label: Tr.tr("Delete")
                    onClicked: root.list?.removeClip(root.entry)
                }

                HintButton {
                    keys: "⌥Del"
                    label: Clipboard.confirmingClear ? Tr.tr("Confirm") : Tr.tr("Clear")
                    danger: Clipboard.confirmingClear
                    onClicked: Clipboard.clear()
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

    component HintButton: StyledRect {
        id: button

        required property string keys
        required property string label
        property bool danger

        signal clicked

        implicitWidth: buttonText.implicitWidth + Tokens.padding.medium * 2
        implicitHeight: buttonText.implicitHeight + Tokens.padding.small * 2

        radius: Tokens.rounding.full
        color: danger ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHigh

        StateLayer {
            radius: button.radius
            onClicked: button.clicked()
        }

        StyledText {
            id: buttonText

            anchors.centerIn: parent

            text: `${button.keys} ${button.label}`
            color: button.danger ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.small
        }
    }
}
