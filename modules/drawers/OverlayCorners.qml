import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components.containers
import qs.components.effects

// The screen's rounded corners (border.screenRounding), over everything: a fullscreen window too when
// border.screenRoundingFullscreen is on. Not the drawers' own window, which is under a fullscreen one
// and would lift its panels over it with it
StyledWindow {
    id: root

    required property real radius

    name: "screen-corners"
    animType: StyledWindow.NoAnim

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    visible: radius > 0

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    InvertedCorners {
        anchors.fill: parent
        active: true // loaded already when they grow from nothing
        radius: root.radius
    }
}
