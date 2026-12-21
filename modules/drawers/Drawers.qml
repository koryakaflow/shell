pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services

Variants {
    model: Screens.screens

    Scope {
        id: scope

        required property ShellScreen modelData

        Exclusions {
            screen: scope.modelData
            bar: content.bar
        }

        ContentWindow {
            id: content

            screen: scope.modelData
        }

        LazyLoader {
            // Kept while there are corners at all, hidden at none (as over fullscreen without them), so
            // they never wait for a window to be made
            active: content.screenCorners

            OverlayCorners {
                screen: scope.modelData
                radius: content.screenCornerRadius
            }
        }
    }
}
