pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.I18n
import qs.utils

// The capture just taken, shown in the preview drawer (preview/Wrapper.qml) of its
// screen. It's already on the clipboard by then, so the preview only offers a short
// while to edit or save it; when that passes the temporary file is cleared.
Singleton {
    id: root

    // How long the preview waits for a click, while not hovered.
    readonly property int timeout: 3000
    readonly property string saveDir: `${Paths.pictures}/Screenshots`

    // Local path of the capture being previewed, empty while there's none.
    property string capturePath
    property ShellScreen screen
    // Fraction of the timeout still left, shown as a draining bar under the capture.
    property real remaining: 1
    // The pointer is over the preview, or it's tucked away for a bar popout: the countdown waits.
    property bool held
    property bool yielding
    readonly property bool waiting: held || yielding

    function newSavePath(): string {
        return `${saveDir}/Screenshot_${Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss")}.png`;
    }

    function capture(path: string, target: ShellScreen): void {
        dismiss();
        screen = target;
        capturePath = path;
        countdown.restart();
        if (waiting)
            countdown.pause();
    }

    // Put the preview away and clear the capture's temporary file.
    function dismiss(): void {
        countdown.stop();
        if (capturePath)
            CUtils.deleteFile(Qt.resolvedUrl(capturePath));
        capturePath = "";
    }

    // Hand the capture to the editor, which takes over its temporary file.
    function edit(): void {
        if (!capturePath)
            return;
        countdown.stop();
        editorComp.createObject(root, {
            capturePath: capturePath,
            screen: screen
        });
        capturePath = "";
    }

    // A copy goes to the screenshots folder; the original stays for the editor until then.
    function save(): void {
        if (!capturePath || saveProcess.running)
            return;
        countdown.stop();
        saveProcess.savePath = newSavePath();
        saveProcess.command = ["sh", "-c", "mkdir -p \"$1\" && cp -- \"$2\" \"$3\"", "sh", saveDir, capturePath, saveProcess.savePath];
        saveProcess.running = true;
    }

    onWaitingChanged: {
        if (!countdown.running)
            return;
        if (waiting)
            countdown.pause();
        else
            countdown.resume();
    }

    Component {
        id: editorComp

        ScreenshotEditor {}
    }

    // Stopping it (to edit or save) doesn't count as finishing: only a lapse dismisses.
    NumberAnimation {
        id: countdown

        target: root
        property: "remaining"
        from: 1
        to: 0
        duration: root.timeout
        onFinished: root.dismiss()
    }

    Process {
        id: saveProcess

        property string savePath

        onExited: code => { // qmllint disable signal-handler-parameters
            if (code !== 0) {
                Toaster.toast(Tr.tr("Failed to save screenshot"), Paths.shortenHome(savePath), "error", Toast.Error);
                countdown.restart();
                return;
            }
            Toaster.toast(Tr.tr("Screenshot saved"), Paths.shortenHome(savePath), "save", Toast.Success);
            root.dismiss();
        }
    }
}
