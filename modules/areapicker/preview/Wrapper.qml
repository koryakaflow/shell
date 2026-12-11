pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components
import qs.modules.areapicker

// The screenshot preview: a drawer out of the bottom edge, next to the bar, while a
// capture taken on this screen waits to be edited or saved (see Screenshots.qml).
Item {
    id: root

    required property ShellScreen screen
    // Tucked away for now, the countdown waiting, while something else needs its corner
    property bool yielding

    readonly property bool hasCapture: Screenshots.capturePath !== "" && Screenshots.screen?.name === screen.name
    readonly property bool shouldBeActive: hasCapture && !yielding
    property real offsetScale: shouldBeActive ? 0 : 1
    // Kept through the closing animation, after the capture itself is gone
    property string path

    visible: offsetScale < 1
    anchors.bottomMargin: (-implicitHeight - 5) * offsetScale
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    onHasCaptureChanged: Screenshots.yielding = hasCapture && yielding
    onYieldingChanged: Screenshots.yielding = hasCapture && yielding

    Connections {
        function onCapturePathChanged(): void {
            if (root.hasCapture)
                root.path = Screenshots.capturePath;
        }

        target: Screenshots
    }

    Content {
        id: content

        anchors.top: parent.top
        anchors.left: parent.left

        screen: root.screen
        path: root.path
    }
}
