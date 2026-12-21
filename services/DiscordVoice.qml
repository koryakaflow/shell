pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Your Discord voice channel: who is in it, who is speaking, who is muted. From Vencord's ShellVoice
// userplugin (vencord/shellVoice here; vencord/install.sh builds it in), which connects to this socket while
// Discord runs and sends it as a JSON object per line: all of it on connecting, again on every change.
Singleton {
    id: root

    // The connected clients (Discord; a second one while it restarts), each with what it last sent:
    // shown is the latest, and when a client goes, what the others have
    property list<QtObject> clients
    property QtObject source
    readonly property int connections: clients.length
    readonly property bool connected: connections > 0
    // { id, name, guild }, or null when not in a voice channel
    property var channel: null
    // [{ id, name, avatar, speaking, mute, deaf }], by name
    property var members: []
    property string self
    // The overlay is being moved (from its settings): shown, with stand-ins if need be, and draggable
    property bool editing

    function apply(state: var): void {
        self = state?.self ?? "";
        channel = state?.channel ?? null;
        members = state?.members ?? [];
    }

    function drop(client: QtObject): void {
        if (!clients.includes(client))
            return;
        clients = clients.filter(c => c !== client);
        if (source === client) {
            source = null;
            for (const c of clients)
                if (c.state)
                    source = c;
            apply(source?.state ?? null);
        }
    }

    // qs ipc call discordOverlay move | done | state
    IpcHandler {
        function move(): void {
            root.editing = true;
        }

        function done(): void {
            root.editing = false;
        }

        // What it has from Discord, for looking into it
        function state(): string {
            return JSON.stringify({
                connections: root.connections,
                self: root.self,
                channel: root.channel,
                members: root.members.length
            });
        }

        target: "discordOverlay"
    }

    SocketServer {
        active: true
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/caelestia-discord-voice.sock`

        handler: Socket {
            id: client

            property var state: null

            Component.onCompleted: root.clients = [...root.clients, client]
            Component.onDestruction: root.drop(client)

            onConnectedChanged: {
                if (!connected)
                    root.drop(client);
            }

            parser: SplitParser {
                onRead: line => {
                    try {
                        client.state = JSON.parse(line);
                        root.source = client;
                        root.apply(client.state);
                    } catch (e) {
                        console.warn("DiscordVoice: bad state", e);
                    }
                }
            }
        }
    }
}
