/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 koryakaflow
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { IpcMainInvokeEvent } from "electron";
import { createConnection, Socket } from "net";
import { join } from "path";

// The voice channel's state, a JSON object per line, to the shell (caelestia's DiscordVoice
// service, which listens here): all of it on connecting and again on every change. The shell
// may not be running, or restart: tried again every few seconds, quietly.
const socketPath = join(process.env.XDG_RUNTIME_DIR || "/tmp", "caelestia-discord-voice.sock");

let socket: Socket | null = null;
let connected = false;
let retry: ReturnType<typeof setTimeout> | null = null;
let last = "";

function connect() {
    if (socket || retry) return;

    socket = createConnection(socketPath);
    socket.on("connect", () => {
        connected = true;
        if (last) socket!.write(last + "\n");
    });
    socket.on("error", () => { }); // "close" follows
    socket.on("close", () => {
        connected = false;
        socket = null;
        retry = setTimeout(() => {
            retry = null;
            connect();
        }, 3000);
    });
}

export function send(_: IpcMainInvokeEvent, json: string) {
    last = json;
    if (connected) socket!.write(json + "\n");
    else connect();
}
