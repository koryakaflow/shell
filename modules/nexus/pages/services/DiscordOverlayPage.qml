import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import qs.components
import qs.components.controls
import Quickshell.Hyprland
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> positionItems: [
        MenuItem {
            text: Tr.tr("Top left")
            icon: "north_west"
        },
        MenuItem {
            text: Tr.tr("Top right")
            icon: "north_east"
        },
        MenuItem {
            text: Tr.tr("Left middle")
            icon: "west"
        },
        MenuItem {
            text: Tr.tr("Right middle")
            icon: "east"
        },
        MenuItem {
            text: Tr.tr("Bottom left")
            icon: "south_west"
        },
        MenuItem {
            text: Tr.tr("Bottom right")
            icon: "south_east"
        }
    ]
    readonly property list<string> positionValues: ["top-left", "top-right", "left", "right", "bottom-left", "bottom-right"]

    readonly property list<MenuItem> nameItems: [
        MenuItem {
            text: Tr.trCtx("Always", "show names in the Discord overlay")
            icon: "badge"
        },
        MenuItem {
            text: Tr.trCtx("While speaking", "show names in the Discord overlay")
            icon: "record_voice_over"
        },
        MenuItem {
            text: Tr.trCtx("Never", "show names in the Discord overlay")
            icon: "visibility_off"
        }
    ]
    readonly property list<string> nameValues: ["always", "speaking", "never"]

    readonly property list<MenuItem> colourItems: [
        MenuItem {
            text: Tr.trCtx("Accent", "Discord overlay speaking colour")
            icon: "palette"
        },
        MenuItem {
            text: Tr.trCtx("Secondary", "Discord overlay speaking colour")
            icon: "palette"
        },
        MenuItem {
            text: Tr.trCtx("Tertiary", "Discord overlay speaking colour")
            icon: "palette"
        },
        MenuItem {
            text: Tr.trCtx("Discord green", "Discord overlay speaking colour")
            icon: "circle"
        },
        MenuItem {
            text: Tr.trCtx("White", "Discord overlay speaking colour")
            icon: "circle"
        }
    ]
    readonly property list<string> colourValues: ["primary", "secondary", "tertiary", "green", "white"]

    readonly property list<MenuItem> filterItems: [
        MenuItem {
            text: Tr.trCtx("Any window", "Discord overlay window filter")
            icon: "select_window"
        },
        MenuItem {
            text: Tr.trCtx("Only these", "Discord overlay window filter")
            icon: "check_circle"
        },
        MenuItem {
            text: Tr.trCtx("All but these", "Discord overlay window filter")
            icon: "block"
        }
    ]
    readonly property list<string> filterValues: ["off", "only", "except"]

    // The open windows' classes, each once, for adding
    readonly property var openWindows: {
        const seen = new Set();
        const windows = [];
        for (const t of Hyprland.toplevels.values) {
            const cls = t.lastIpcObject?.class ?? "";
            if (!cls || seen.has(cls))
                continue;
            seen.add(cls);
            windows.push({
                id: cls,
                label: `${cls} — ${t.title}`
            });
        }
        return windows;
    }

    function addWindow(cls: string): void {
        cls = cls.trim();
        if (!cls || GlobalConfig.utilities.discordOverlay.windows.values.some(e => e.id === cls))
            return;
        GlobalConfig.utilities.discordOverlay.windows.insert({
            id: cls,
            enabled: true
        });
    }

    title: Tr.tr("Discord overlay")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.padding.small
            Layout.bottomMargin: Tokens.spacing.medium
            text: DiscordVoice.connected ? Tr.tr("Who is in your voice channel, in a corner over everything. Connected to Discord.") : Tr.tr("Who is in your voice channel, in a corner over everything. Needs Vencord's ShellVoice plugin; Discord isn't connected.")
            color: Colours.palette.outline
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        ToggleRow {
            first: true
            text: Tr.tr("Show overlay")
            checked: GlobalConfig.utilities.discordOverlay.enabled
            onToggled: GlobalConfig.utilities.discordOverlay.enabled = checked
        }

        ToggleRow {
            text: Tr.tr("Only in fullscreen")
            subtext: Tr.tr("Only over a fullscreen window, as in a game")
            checked: GlobalConfig.utilities.discordOverlay.fullscreenOnly
            onToggled: GlobalConfig.utilities.discordOverlay.fullscreenOnly = checked
        }

        SelectRow {
            label: Tr.tr("Position")
            subtext: Tr.tr("The corner, or the middle of the side, it keeps to")
            menuItems: root.positionItems
            active: root.positionItems[Math.max(0, root.positionValues.indexOf(GlobalConfig.utilities.discordOverlay.position))]
            onSelected: item => {
                const position = root.positionValues[root.positionItems.indexOf(item)];
                const middle = p => p === "left" || p === "right";
                // From a corner to the middle of a side or back, the distance means something else
                if (middle(position) !== middle(GlobalConfig.utilities.discordOverlay.position))
                    GlobalConfig.utilities.discordOverlay.offsetY = 0;
                GlobalConfig.utilities.discordOverlay.position = position;
            }
        }

        RowButton {
            icon: "open_with"
            text: Tr.tr("Move")
            subtext: Tr.tr("Drag it anywhere on the screen")
            onClicked: DiscordVoice.editing = true
        }

        RowButton {
            icon: "restart_alt"
            text: Tr.tr("Reset position")
            subtext: Tr.tr("Back where it keeps to, at the usual distance")
            disabled: GlobalConfig.utilities.discordOverlay.offsetX === 0 && GlobalConfig.utilities.discordOverlay.offsetY === 0
            onClicked: {
                GlobalConfig.utilities.discordOverlay.offsetX = 0;
                GlobalConfig.utilities.discordOverlay.offsetY = 0;
            }
        }

        SelectRow {
            label: Tr.tr("Names")
            subtext: Tr.tr("When names show beside the avatars")
            menuItems: root.nameItems
            active: root.nameItems[Math.max(0, root.nameValues.indexOf(GlobalConfig.utilities.discordOverlay.names))]
            onSelected: item => GlobalConfig.utilities.discordOverlay.names = root.nameValues[root.nameItems.indexOf(item)]
        }

        StepperRow {
            label: Tr.tr("Most members")
            subtext: Tr.tr("Those speaking and you first; never more than fit on the screen")
            value: GlobalConfig.utilities.discordOverlay.maxMembers
            from: 1
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.utilities.discordOverlay.maxMembers = Math.round(v)
        }

        ToggleRow {
            text: Tr.tr("Only those speaking")
            subtext: Tr.tr("Rather than everyone in the channel")
            checked: GlobalConfig.utilities.discordOverlay.speakingOnly
            onToggled: GlobalConfig.utilities.discordOverlay.speakingOnly = checked
        }

        SelectRow {
            label: Tr.tr("Speaking colour")
            subtext: Tr.tr("The ring, and the name on a plate, of whoever speaks")
            menuItems: root.colourItems
            active: root.colourItems[Math.max(0, root.colourValues.indexOf(GlobalConfig.utilities.discordOverlay.speakingColour))]
            onSelected: item => GlobalConfig.utilities.discordOverlay.speakingColour = root.colourValues[root.colourItems.indexOf(item)]
        }

        ToggleRow {
            text: Tr.tr("Bold names")
            checked: GlobalConfig.utilities.discordOverlay.boldNames
            onToggled: GlobalConfig.utilities.discordOverlay.boldNames = checked
        }

        ToggleRow {
            text: Tr.tr("Background")
            subtext: Tr.tr("Names on a plate; without one, white with a shadow")
            checked: GlobalConfig.utilities.discordOverlay.background
            onToggled: GlobalConfig.utilities.discordOverlay.background = checked
        }

        StepperRow {
            last: true
            label: Tr.tr("Size")
            subtext: Tr.tr("Of the whole overlay, in percent")
            value: Math.round(GlobalConfig.utilities.discordOverlay.scale * 100)
            from: 50
            to: 250
            stepSize: 10
            onMoved: v => GlobalConfig.utilities.discordOverlay.scale = Math.round(v) / 100
        }

        // Windows
        SectionHeader {
            text: Tr.tr("Windows")
        }

        SelectRow {
            first: true
            last: GlobalConfig.utilities.discordOverlay.windowFilter === "off"
            label: Tr.tr("Show over")
            subtext: Tr.tr("By the focused window's class")
            // The last row on the page: the menu goes up, not off the bottom of the window
            menuOnTop: true
            menuItems: root.filterItems
            active: root.filterItems[Math.max(0, root.filterValues.indexOf(GlobalConfig.utilities.discordOverlay.windowFilter))]
            onSelected: item => GlobalConfig.utilities.discordOverlay.windowFilter = root.filterValues[root.filterItems.indexOf(item)]
        }

        ListEditor {
            function labelFor(item: var): string {
                return item.id;
            }

            function toggledFor(item: var): bool {
                return item.enabled;
            }

            visible: GlobalConfig.utilities.discordOverlay.windowFilter !== "off"
            z: 1
            values: GlobalConfig.utilities.discordOverlay.windows.values
            onItemMoved: (from, to) => GlobalConfig.utilities.discordOverlay.windows.move(from, to)
            onItemRemoved: index => GlobalConfig.utilities.discordOverlay.windows.remove(index)
            onItemToggled: (index, checked) => GlobalConfig.utilities.discordOverlay.windows.at(index).enabled = checked
        }

        DialogSelectButton {
            visible: GlobalConfig.utilities.discordOverlay.windowFilter !== "off"
            rootParent: root.flickable
            icon: "add"
            label: Tr.tr("Add an open window")
            header: Tr.tr("Add a window")
            acceptLabel: Tr.trCtx("Add", "button")
            model: root.openWindows
            onAccepted: root.addWindow(selectedItem ?? "")
        }

        TextFieldRow {
            visible: GlobalConfig.utilities.discordOverlay.windowFilter !== "off"
            last: true
            label: Tr.tr("Add a class")
            subtext: Tr.tr("A regular expression, matched whole, ignoring case: steam_app_.*")
            placeholderText: "osu!"
            onEditingFinished: v => {
                root.addWindow(v);
                field.text = "";
            }
        }
}
}
