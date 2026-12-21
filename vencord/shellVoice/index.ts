/*
 * Vencord, a Discord client mod
 * Copyright (c) 2026 koryakaflow
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import { findStoreLazy } from "@webpack";
import { ChannelStore, GuildMemberStore, GuildStore, SelectedChannelStore, UserStore, VoiceStateStore } from "@webpack/common";
import definePlugin, { PluginNative } from "@utils/types";

const Native = VencordNative.pluginHelpers.ShellVoice as PluginNative<typeof import("./native")>;
const SpeakingStore = findStoreLazy("SpeakingStore");

// Who is speaking, from SPEAKING (the store only fills it in for the voice context)
const speaking = new Set<string>();
let queued = false;

function snapshot() {
    const channelId = SelectedChannelStore.getVoiceChannelId();
    const me = UserStore.getCurrentUser()?.id ?? "";
    if (!channelId) return { self: me, channel: null, members: [] };

    const channel = ChannelStore.getChannel(channelId);
    const guildId = channel?.guild_id ?? null;
    const members = Object.values(VoiceStateStore.getVoiceStatesForChannel(channelId)).map(state => {
        const user = UserStore.getUser(state.userId);
        const nick = guildId ? GuildMemberStore.getNick(guildId, state.userId) : null;
        return {
            id: state.userId,
            name: nick || user?.globalName || user?.username || state.userId,
            avatar: user?.getAvatarURL(guildId, 128, false, "png") ?? "",
            speaking: speaking.has(state.userId) || !!SpeakingStore?.isSpeaking?.(state.userId),
            mute: !!(state.mute || state.selfMute || state.suppress),
            deaf: !!(state.deaf || state.selfDeaf),
            stream: !!state.selfStream
        };
    });
    members.sort((a, b) => a.name.localeCompare(b.name));

    return {
        self: me,
        channel: {
            id: channelId,
            name: channel?.name ?? "",
            guild: guildId ? GuildStore.getGuild(guildId)?.name ?? "" : ""
        },
        members
    };
}

// Changes come in bursts (a join is several updates): sent once for each
function update() {
    if (queued) return;
    queued = true;
    setTimeout(() => {
        queued = false;
        Native.send(JSON.stringify(snapshot()));
    }, 0);
}

export default definePlugin({
    name: "ShellVoice",
    description: "Sends who is in your voice channel, and who is speaking, to the shell's overlay over a unix socket",
    authors: [{ name: "koryakaflow", id: 0n }],
    enabledByDefault: true,

    flux: {
        VOICE_STATE_UPDATES: update,
        VOICE_CHANNEL_SELECT: update,
        RTC_CONNECTION_STATE: update,
        GUILD_MEMBER_UPDATE: update,
        SPEAKING({ userId, speakingFlags, context }: { userId: string; speakingFlags: number; context?: string; }) {
            if (context && context !== "default") return;
            const was = speaking.has(userId);
            if (speakingFlags) speaking.add(userId);
            else speaking.delete(userId);
            if (was !== speaking.has(userId)) update();
        }
    },

    start() {
        update();
    },

    stop() {
        speaking.clear();
        Native.send(JSON.stringify({ self: "", channel: null, members: [] }));
    }
});
