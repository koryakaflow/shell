import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.Ipc
import qs.components.annotation
import qs.components.filedialog
import qs.modules.overlays
import qs.utils

Scope {
    id: root

    property PickRegionRequest regionRequest
    property ScreenshotRequest scRequest

    // Save copies the image as well (services.screenshots.copyOnSave), before the file is even picked
    function copyOnSave(path: string): void {
        if (GlobalConfig.services.screenshots.copyOnSave)
            Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", path]);
    }

    QtObject {
        id: dummy
    }

    IpcServer {
        onPickRegionRequested: req => {
            root.regionRequest = req;
            regionSelect.open = true;
        }

        onScreenshotRequested: req => {
            root.scRequest = req;
            capture.annotate = req.annotate;
            capture.region = req.region;
            capture.open = true;
        }

        onAnnotateRequested: req => {
            annotationComp.createObject(dummy, {
                request: req
            });
        }

        onPickFileRequested: req => {
            // The CLI's Save of a screenshot: named by services.screenshots, and without a dialog at
            // all when that saves straight into the folder
            const screenshot = req.mode === PickFileMode.Save && req.title === "Save screenshot";
            if (screenshot && GlobalConfig.services.screenshots.save === "folder") {
                req.respond(Screenshots.freePath(LibConfig.screenshotsDir, new Date()));
                return;
            }

            const props = {
                request: req,
                activeAsync: true
            };
            if (req.title)
                props.title = req.title;
            if (req.initialDir)
                props.initialDir = req.initialDir === "/" ? [""] : req.initialDir.split("/");
            if (screenshot)
                props.initialName = Screenshots.fileName(new Date());
            else if (req.initialName)
                props.initialName = req.initialName;
            if (req.nameFilters)
                props.nameFilters = req.nameFilters;
            if (req.filter)
                props.filters = req.filter;
            if (req.mode === PickFileMode.Save)
                props.save = true;

            fileDialogComp.createObject(dummy, props);
        }
    }

    RegionSelectOverlay {
        id: regionSelect

        onSelected: region => root.regionRequest?.respond(region)
        onCancelled: root.regionRequest?.reject()
    }

    Connections {
        function onCancelled(): void {
            regionSelect.open = false;
        }

        target: root.regionRequest
    }

    CaptureOverlay {
        id: capture

        onSaved: path => {
            root.copyOnSave(path);
            root.scRequest?.respond(path);
        }
        onCopied: path => root.scRequest?.respondCopied(path)
        onFailed: root.scRequest?.reject(IpcError.Failed)
        onUnsupported: root.scRequest?.reject(IpcError.Failed)
        onCancelled: root.scRequest?.reject()
    }

    Connections {
        function onCancelled(): void {
            capture.open = false;
        }

        target: root.scRequest
    }

    Component {
        id: annotationComp

        AnnotationWindow {
            required property AnnotateRequest request

            file: request.file

            onSaved: path => {
                root.copyOnSave(path);
                request.respond(path);
                destroy();
            }
            onCopied: path => {
                request.respondCopied(path);
                destroy();
            }
            onFailed: {
                request.reject(IpcError.Failed);
                destroy();
            }
            onCancelled: {
                request.reject();
                destroy();
            }
            Component.onCompleted: request.cancelled.connect(() => destroy())
        }
    }

    Component {
        id: fileDialogComp

        FileDialog {
            required property PickFileRequest request

            onAccepted: path => {
                request.respond(path);
                destroy();
            }
            onRejected: {
                request.reject();
                destroy();
            }
            Component.onCompleted: request.cancelled.connect(() => destroy())
        }
    }
}
