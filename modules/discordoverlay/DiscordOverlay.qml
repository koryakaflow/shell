pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services

// Who is in your Discord voice channel, in a corner over everything (fullscreen games too), as
// Discord's own overlay has it on Windows. Clicks go through it. Settings in utilities.discordOverlay
// (Settings > Services > Discord overlay).
//
// Where it sits is a corner (or the middle of a side) and how far from it (offsetX/Y). Moving it
// (from its settings: DiscordVoice.editing) is a window of its own over the whole screen, dimmed,
// so the list can be dragged without the window moving under the pointer, and so it can have its
// own layer namespace (caelestia-discord-overlay-move) for compositor rules. Let go, the nearest
// corner or side and the distance from it are kept.
//
// No more rows than maxMembers, or than fit on the screen: those speaking and you first, the rest
// by name, the last row "+N" for the others.
Scope {
    Variants {
        model: Screens.screens

        Scope {
            id: scope

            required property ShellScreen modelData

            readonly property var config: GlobalConfig.utilities.discordOverlay
            readonly property string position: config.position
            // A corner, or the middle of the left or right edge ("left", "right")
            readonly property bool atTop: position.startsWith("top")
            readonly property bool atMiddle: position === "left" || position === "right"
            readonly property bool atRight: position.endsWith("right")
            readonly property bool editing: DiscordVoice.editing && Hypr.focusedMonitor?.name === modelData.name

            readonly property HyprlandMonitor monitor: Hypr.monitorFor(modelData)
            readonly property bool hasFullscreen: {
                const special = monitor?.lastIpcObject.specialWorkspace?.name;
                const ws = special ? Hypr.workspaces.values.find(w => w.name === special) : monitor?.activeWorkspace;
                return ws?.toplevels.values.some(t => t.lastIpcObject.fullscreen > 1) ?? false;
            }

            // Stand-ins while it's being moved and nobody is there to show
            readonly property var sample: [
                {
                    id: "sample-you",
                    name: Tr.tr("You"),
                    avatar: "",
                    speaking: true,
                    mute: false,
                    deaf: false,
                    stream: true
                },
                {
                    id: "sample-friend",
                    name: Tr.tr("Friend"),
                    avatar: "",
                    speaking: false,
                    mute: true,
                    deaf: false,
                    stream: false
                }
            ]
            readonly property var members: (editing && !(DiscordVoice.members ?? []).length ? sample : (DiscordVoice.members ?? [])).filter(m => editing || !config.speakingOnly || m.speaking)

            // Clear of caelestia's frame and bar, which go away over fullscreen windows
            readonly property real frame: hasFullscreen ? 0 : overlay.contentItem.Config.border.thickness
            readonly property real bar: hasFullscreen ? 0 : (ShellState.componentsFor(modelData)?.bar?.implicitWidth ?? frame)
            readonly property real gap: overlay.contentItem.Tokens.padding.large
            // Room round the list inside the window, so the names' shadows aren't cut off
            readonly property real pad: 8
            readonly property color speakingColour: {
                const c = config.speakingColour;
                if (c === "secondary")
                    return Colours.palette.m3secondary;
                if (c === "tertiary")
                    return Colours.palette.m3tertiary;
                if (c === "green")
                    return "#23a55a"; // Discord's
                if (c === "white")
                    return "white";
                return Colours.palette.m3primary;
            }

            // Rows there's room for: maxMembers, and never more than fit on the screen
            readonly property real rowHeight: Math.round(36 * config.scale) + Math.round(overlay.contentItem.Tokens.spacing.extraSmall * config.scale)
            readonly property int limit: Math.max(1, Math.min(config.maxMembers, Math.floor((modelData.height - (frame + gap) * 2) / rowHeight)))
            readonly property var picked: {
                if (members.length <= limit)
                    return members;
                // One row goes to "+N"
                const room = limit - 1;
                const keep = new Set(members.filter(m => m.speaking || m.id === DiscordVoice.self).slice(0, room).map(m => m.id));
                for (const m of members) {
                    if (keep.size >= room)
                        break;
                    keep.add(m.id);
                }
                return members.filter(m => keep.has(m.id));
            }
            readonly property int hidden: members.length - picked.length

            // By the focused window's class (windowFilter: off, only, except), the patterns matched
            // whole and ignoring case
            readonly property bool windowAllowed: {
                const mode = config.windowFilter;
                if (mode !== "only" && mode !== "except")
                    return true;
                const cls = Hyprland.activeToplevel?.lastIpcObject?.class ?? "";
                const hit = config.windows.values.some(entry => {
                    if (!entry.enabled || !entry.id)
                        return false;
                    try {
                        return new RegExp(`^(?:${entry.id})$`, "i").test(cls);
                    } catch (e) {
                        return entry.id.toLowerCase() === cls.toLowerCase();
                    }
                });
                return mode === "only" ? hit : !hit;
            }

            readonly property bool active: config.enabled && !editing && DiscordVoice.channel !== null && members.length > 0 && (!config.fullscreenOnly || hasFullscreen) && windowAllowed

            // From the screen's edges to the list, where it's in a corner (left/right, top/bottom)
            readonly property real edgeX: (atRight ? frame : bar) + gap + config.offsetX
            // From the top or bottom edge; at the middle of a side, from the middle (either way)
            readonly property real edgeY: atMiddle ? config.offsetY : frame + gap + config.offsetY

            StyledWindow {
                id: overlay

                contentItem.Config.screen: scope.modelData.name
                contentItem.Tokens.screen: scope.modelData.name

                screen: scope.modelData
                name: "discord-overlay"
                visible: scope.active || list.opacity > 0
                color: "transparent"

                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region {}

                // At the middle of a side, held from the top at what centres it (the compositor
                // would centre it with neither, but then it couldn't be moved off the middle)
                anchors.top: scope.atTop || scope.atMiddle
                anchors.bottom: !scope.atTop && !scope.atMiddle
                anchors.left: !scope.atRight
                anchors.right: scope.atRight
                margins.top: scope.atMiddle ? (scope.modelData.height - implicitHeight) / 2 + scope.edgeY : scope.edgeY - scope.pad
                margins.bottom: scope.edgeY - scope.pad
                margins.left: scope.edgeX - scope.pad
                margins.right: scope.edgeX - scope.pad

                implicitWidth: Math.max(1, list.implicitWidth + scope.pad * 2)
                implicitHeight: Math.max(1, list.implicitHeight + scope.pad * 2)

                MemberList {
                    id: list

                    x: scope.pad
                    y: scope.pad
                    members: scope.picked
                    hidden: scope.hidden
                    config: scope.config
                    speakingColour: scope.speakingColour
                    atRight: scope.atRight
                    opacity: scope.active ? 1 : 0

                    Behavior on opacity {
                        Anim {
                            type: Anim.DefaultEffects
                        }
                    }
                }
            }

            LazyLoader {
                active: scope.editing

                StyledWindow {
                    id: mover

                    // Where the list goes on the screen, as the overlay would have it
                    function placeX(): real {
                        return scope.atRight ? scope.modelData.width - scope.edgeX - moving.width : scope.edgeX;
                    }

                    function placeY(): real {
                        if (scope.atMiddle)
                            return (scope.modelData.height - moving.height) / 2 + scope.edgeY;
                        return scope.atTop ? scope.edgeY : scope.modelData.height - scope.edgeY - moving.height;
                    }

                    // Let go somewhere: the nearest corner (or the middle of the side, in the middle
                    // third of the screen's height), and how far it is from it
                    function drop(): void {
                        const config = scope.config;
                        const width = scope.modelData.width;
                        const height = scope.modelData.height;
                        const centreY = moving.y + moving.height / 2;
                        const right = moving.x + moving.width / 2 > width / 2;
                        const middle = centreY > height / 3 && centreY < height * 2 / 3;
                        const top = centreY < height / 2;
                        const baseX = (right ? scope.frame : scope.bar) + scope.gap;
                        const fromX = right ? width - moving.x - moving.width : moving.x;
                        config.offsetX = Math.round(fromX - baseX);
                        if (middle) {
                            config.position = right ? "right" : "left";
                            config.offsetY = Math.round(centreY - height / 2);
                        } else {
                            const fromY = top ? moving.y : height - moving.y - moving.height;
                            config.position = `${top ? "top" : "bottom"}-${right ? "right" : "left"}`;
                            config.offsetY = Math.round(fromY - scope.frame - scope.gap);
                        }
                        moving.x = Qt.binding(() => mover.placeX());
                        moving.y = Qt.binding(() => mover.placeY());
                    }

                    contentItem.Config.screen: scope.modelData.name
                    contentItem.Tokens.screen: scope.modelData.name

                    screen: scope.modelData
                    name: "discord-overlay-move"
                    color: Qt.alpha(Colours.palette.m3scrim, 0.35)

                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                    anchors.top: true
                    anchors.bottom: true
                    anchors.left: true
                    anchors.right: true

                    Item {
                        anchors.fill: parent
                        focus: true
                        Keys.onReturnPressed: DiscordVoice.editing = false
                        Keys.onEnterPressed: DiscordVoice.editing = false
                        Keys.onEscapePressed: DiscordVoice.editing = false
                    }

                    MemberList {
                        id: moving

                        x: mover.placeX()
                        y: mover.placeY()
                        members: scope.picked
                        hidden: scope.hidden
                        config: scope.config
                        speakingColour: scope.speakingColour
                        atRight: scope.atRight
                        allNames: true
                    }

                    // An outline round it, which takes the pointer, and it goes with the pointer
                    StyledRect {
                        x: moving.x - Tokens.padding.small
                        y: moving.y - Tokens.padding.small
                        width: moving.width + Tokens.padding.small * 2
                        height: moving.height + Tokens.padding.small * 2
                        radius: Tokens.rounding.medium
                        color: "transparent"
                        border.width: 2
                        border.color: Colours.palette.m3primary

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        }

                        DragHandler {
                            id: drag

                            target: moving
                            xAxis.minimum: 0
                            xAxis.maximum: scope.modelData.width - moving.width
                            yAxis.minimum: 0
                            yAxis.maximum: scope.modelData.height - moving.height
                            onActiveChanged: {
                                if (!active)
                                    mover.drop();
                            }
                        }
                    }

                    // What to do, and done
                    StyledRect {
                        anchors.centerIn: parent
                        implicitWidth: hint.implicitWidth + Tokens.padding.large * 2
                        implicitHeight: hint.implicitHeight + Tokens.padding.large * 2
                        radius: Tokens.rounding.large
                        color: Colours.tPalette.m3surfaceContainer

                        ColumnLayout {
                            id: hint

                            anchors.centerIn: parent
                            spacing: Tokens.spacing.medium

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: Tr.tr("Drag the Discord overlay where you want it")
                                font: Tokens.font.title.small
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: Tr.tr("It keeps to the nearest corner, or the middle of the side. Enter or Esc when done")
                                color: Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.body.small
                            }

                            IconTextButton {
                                Layout.alignment: Qt.AlignHCenter
                                icon: "check"
                                text: Tr.tr("Done")
                                onClicked: DiscordVoice.editing = false
                            }
                        }
                    }
                }
            }
        }
    }
}
