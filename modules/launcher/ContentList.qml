pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import qs.utils
import qs.modules.launcher.services

Item {
    id: root

    required property var content
    required property ScreenState screenState
    required property var panels
    required property real maxHeight
    required property SearchBar search
    required property int padding
    required property int rounding

    readonly property bool showWallpapers: search.text.startsWith(`${GlobalConfig.launcher.actionPrefix}wallpaper `)
    readonly property var picker: Pickers.forText(search.text) // The open picker (i.e. emoji), if any
    readonly property bool showPicker: picker !== null
    readonly property bool showClipboard: GlobalConfig.launcher.clipboard.enabled && search.text.startsWith(`${GlobalConfig.launcher.actionPrefix}clip `)
    readonly property bool showDownloads: search.text.startsWith(`${GlobalConfig.launcher.actionPrefix}dl `)
    // The link in the downloads mode, looked at as it's typed or pasted in
    readonly property string downloadUrl: showDownloads ? search.text.slice(`${GlobalConfig.launcher.actionPrefix}dl `.length).trim().split(/\s+/)[0] : ""
    onDownloadUrlChanged: {
        if (showDownloads)
            Downloads.setUrl(downloadUrl);
    }
    // Each time it's entered, it starts afresh, not on the link of the last time
    onShowDownloadsChanged: {
        if (showDownloads)
            Downloads.setUrl(downloadUrl);
    }


    // Nothing to preview with an empty clipboard, so it doesn't leave a blank panel beside the message.
    // Kept as it was while the clipboard goes, so it goes as it was rather than first losing the preview.
    property bool showPreview
    readonly property var currentList: showWallpapers ? wallpaperList.item : showPicker ? pickerList.item : showClipboard ? clipList.item : showDownloads ? dlList.item : appList.item // Can be a ListView, PathView or PickerList, so can't type properly
    property string animState: showWallpapers ? "wallpapers" : showPicker ? "picker" : showClipboard ? "clipboard" : showDownloads ? "downloads" : "apps"

    // Kept so the picker doesn't lose its source while fading out
    property var lastPicker

    // Opened straight into a mode (i.e. by the clipboard shortcut), it comes out already in that mode
    // rather than coming out as the app list and then turning into it
    property bool ready
    Component.onCompleted: {
        Qt.callLater(() => ready = true);
        if (showDownloads)
            Downloads.setUrl(downloadUrl);
    }

    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom

    clip: true
    state: animState

    onPickerChanged: {
        if (picker)
            lastPicker = picker;
    }

    Binding {
        target: root
        property: "showPreview"
        value: GlobalConfig.launcher.clipboard.showPreview && Clipboard.entries.length > 0
        when: root.showClipboard
        restoreMode: Binding.RestoreNone
    }

    states: [
        State {
            name: "apps"

            PropertyChanges {
                root.implicitWidth: root.Tokens.sizes.launcher.itemWidth
                root.implicitHeight: Math.min(root.maxHeight, appList.implicitHeight > 0 ? appList.implicitHeight : empty.implicitHeight)
                appList.active: true
            }

            AnchorChanges {
                anchors.left: root.parent.left
                anchors.right: root.parent.right
            }
        },
        State {
            name: "picker"

            PropertyChanges {
                root.implicitWidth: root.Tokens.sizes.launcher.itemWidth
                root.implicitHeight: Math.min(root.maxHeight, pickerList.implicitHeight > 0 ? pickerList.implicitHeight : empty.implicitHeight)
                pickerList.active: true
            }

            AnchorChanges {
                anchors.left: root.parent.left
                anchors.right: root.parent.right
            }
        },
        State {
            name: "clipboard"

            PropertyChanges {
                root.implicitWidth: root.Tokens.sizes.launcher.itemWidth + (root.showPreview ? root.Tokens.sizes.launcher.clipPreviewWidth : 0)
                root.implicitHeight: {
                    const h = clipList.implicitHeight > 0 ? clipList.implicitHeight : empty.implicitHeight;
                    return Math.min(root.maxHeight, root.showPreview ? Math.max(h, root.Tokens.sizes.launcher.clipMinHeight) : h);
                }
                clipList.active: true
                clipPreview.active: root.showPreview
            }
        },
        State {
            name: "downloads"

            PropertyChanges {
                root.implicitWidth: root.Tokens.sizes.launcher.itemWidth + root.Tokens.sizes.launcher.clipPreviewWidth
                // Always 6 items tall, so it doesn't jump around as the link is fetched
                root.implicitHeight: Math.min(root.maxHeight, (root.Tokens.sizes.launcher.itemHeight + root.Tokens.spacing.small) * 6 - root.Tokens.spacing.small)
                dlList.active: true
                dlPreview.active: true
            }
        },
        State {
            name: "wallpapers"

            PropertyChanges {
                root.implicitWidth: Math.max(root.Tokens.sizes.launcher.itemWidth * 1.2, wallpaperList.implicitWidth)
                root.implicitHeight: root.Tokens.sizes.launcher.wallpaperHeight
                wallpaperList.active: true
            }
        }
    ]

    Behavior on animState {
        enabled: root.ready

        SequentialAnimation {
            Anim {
                target: root
                property: "opacity"
                from: 1
                to: 0
                type: Anim.DefaultEffects
            }
            PropertyAction {}
            Anim {
                target: root
                property: "opacity"
                from: 0
                to: 1
                type: Anim.DefaultEffects
            }
        }
    }

    Loader {
        id: appList

        active: false

        anchors.fill: parent

        sourceComponent: AppList {
            objectName: "launcherAppList"

            search: root.search
            screenState: root.screenState
            frozen: root.showClipboard || root.showDownloads
        }
    }

    // Its own list too, for the same reason as the clipboard's
    Loader {
        id: dlList

        active: false

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: dlPreview.left

        sourceComponent: AppList {
            objectName: "launcherDlList"

            search: root.search
            screenState: root.screenState
            frozen: !root.showDownloads
        }
    }

    Loader {
        id: dlPreview

        active: false

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: active ? Tokens.sizes.launcher.clipPreviewWidth : 0

        sourceComponent: DlPreview {
            option: dlList.item?.currentItem?.modelData ?? null
            list: dlList.item
            screenState: root.screenState
        }
    }

    // A list of its own rather than the app list in another mode, so switching between them is like
    // switching to and from the wallpapers: one fades out as it was, then the other comes in
    Loader {
        id: clipList

        active: false

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: clipPreview.left

        sourceComponent: AppList {
            objectName: "launcherClipList"

            search: root.search
            screenState: root.screenState
            frozen: !root.showClipboard
        }
    }

    Loader {
        id: clipPreview

        active: false

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: active ? Tokens.sizes.launcher.clipPreviewWidth : 0

        sourceComponent: ClipPreview {
            entry: clipList.item?.currentItem?.modelData ?? null
            list: clipList.item
            screenState: root.screenState
        }
    }

    Loader {
        id: pickerList

        active: false

        anchors.fill: parent

        sourceComponent: PickerList {
            objectName: "launcherPickerList"

            search: root.search
            screenState: root.screenState
            source: root.picker ?? root.lastPicker
        }
    }

    Loader {
        id: wallpaperList

        asynchronous: true
        active: false

        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter

        sourceComponent: WallpaperList {
            objectName: "launcherWallpaperList"

            search: root.search
            screenState: root.screenState
            panels: root.panels
            content: root.content
        }
    }

    Row {
        id: empty

        opacity: root.currentList?.count === 0 ? 1 : 0
        scale: root.currentList?.count === 0 ? 1 : 0.5

        spacing: Tokens.spacing.medium
        padding: Tokens.padding.large

        // Centred on the list, not on the list and the preview beside it
        anchors.horizontalCenter: root.state === "clipboard" ? clipList.horizontalCenter : root.state === "downloads" ? dlList.horizontalCenter : parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter

        MaterialIcon {
            text: root.state === "downloads" ? (Downloads.error ? "error" : Downloads.loading ? "cloud_sync" : "link") : root.state === "wallpapers" ? "wallpaper_slideshow" : root.state === "clipboard" && Clipboard.entries.length === 0 ? "content_paste_off" : "manage_search"
            color: Colours.palette.onSurfaceVariant
            fontStyle: Tokens.font.icon.extraLarge

            anchors.verticalCenter: parent.verticalCenter
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                text: root.state === "downloads" ? (Downloads.error ? "Couldn't get that link" : Downloads.loading ? "Fetching info…" : "Paste a link") : root.state === "wallpapers" ? Tr.tr("No wallpapers found") : root.state === "clipboard" && Clipboard.entries.length === 0 ? Tr.tr("Clipboard is empty") : Tr.tr("No results")
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.body.builders.large.weight(Font.Medium).build()
            }

            StyledText {
                text: root.state === "downloads" ? (Downloads.loading ? "Asking yt-dlp what's there" : "Videos, audio and playlists, with yt-dlp") : root.state === "wallpapers" && Wallpapers.model.entries.length === 0 ? Tr.tr("Try putting some wallpapers in %1").arg(Paths.shortenHome(LibConfig.wallpapersDir)) : root.state === "clipboard" && Clipboard.entries.length === 0 ? Tr.tr("Copy something and it will show up here") : Tr.tr("Try searching for something else")
                color: Colours.palette.onSurfaceVariant
                font: Tokens.font.body.medium
            }
        }

        // Fades in, but goes at once as a list comes, rather than showing through it
        Behavior on opacity {
            enabled: root.currentList?.count === 0

            Anim {
                type: Anim.DefaultEffects
            }
        }

        Behavior on scale {
            Anim {}
        }
    }

    Behavior on implicitWidth {
        enabled: root.ready && root.screenState.launcher

        Anim {}
    }

    Behavior on implicitHeight {
        enabled: root.ready && root.screenState.launcher

        Anim {}
    }
}
