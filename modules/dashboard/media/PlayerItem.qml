import Quickshell.Services.Mpris
import qs.components.controls
import qs.services

// A player in the media tab's player selector
MenuItem {
    required property MprisPlayer modelData

    icon: modelData === Players.active ? "check" : ""
    text: Players.getIdentity(modelData)
    activeIcon: "animated_images"
}
