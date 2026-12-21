#pragma once

#include <qstring.h>
#include <qvariantlist.h>
#include <qvariantmap.h>

#include "settings/objectnode.hpp"
#include "common.hpp"

namespace caelestia::shell::config {

using Qt::StringLiterals::operator""_s;
using settings::vmap;

class UtilitiesToasts : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesToasts, settings::ObjectNode)

    CONFIG_PROPERTY(QString, fullscreen, u"off"_s)
    CONFIG_PROPERTY(bool, configLoaded, true)
    CONFIG_PROPERTY(bool, chargingChanged, true)
    CONFIG_PROPERTY(bool, gameModeChanged, true)
    CONFIG_PROPERTY(bool, dndChanged, true)
    CONFIG_PROPERTY(bool, audioOutputChanged, true)
    CONFIG_PROPERTY(bool, audioInputChanged, true)
    CONFIG_PROPERTY(bool, capsLockChanged, true)
    CONFIG_PROPERTY(bool, numLockChanged, true)
    CONFIG_PROPERTY(bool, kbLayoutChanged, true)
    CONFIG_PROPERTY(bool, kbLimit, true)
    CONFIG_PROPERTY(bool, vpnChanged, true)
    CONFIG_PROPERTY(bool, nowPlaying, false)
};

class UtilitiesVpnProvider : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesVpnProvider, settings::ObjectNode)

    CONFIG_PROPERTY(QString, id, {})
    CONFIG_PROPERTY(QString, name, {})
    CONFIG_PROPERTY(QString, displayName, {})
    CONFIG_PROPERTY(QString, interface, {})
    CONFIG_PROPERTY(QStringList, connectCmd, {})
    CONFIG_PROPERTY(QStringList, disconnectCmd, {})
};
CONFIG_LIST_TYPE(UtilitiesVpnProvider, UtilitiesVpnProviderList)

class UtilitiesVpn : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesVpn, settings::ObjectNode)

    CONFIG_PROPERTY(bool, enabled, false)
    CONFIG_LIST(UtilitiesVpnProviderList, provider, {})
    CONFIG_PROPERTY(QString, selectedProvider, {})
};

class UtilitiesCards : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesCards, settings::ObjectNode)

    CONFIG_PROPERTY(bool, keepAwake, true)
    CONFIG_PROPERTY(bool, recorder, true)
    CONFIG_PROPERTY(bool, quickToggles, true)
};

class UtilitiesGameMode : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesGameMode, settings::ObjectNode)

    CONFIG_PROPERTY(QVariantMap, options,
        vmap({
            { u"animations:enabled"_s, 0 },
            { u"decoration:shadow:enabled"_s, 0 },
            { u"decoration:blur:enabled"_s, 0 },
            { u"general:gaps_in"_s, 0 },
            { u"general:gaps_out"_s, 0 },
            { u"general:border_size"_s, 1 },
            { u"decoration:rounding"_s, 0 },
            { u"general:allow_tearing"_s, 1 },
        }))
};

// Who is in your Discord voice channel, over everything (from Vencord's ShellVoice plugin)
class UtilitiesDiscordOverlay : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesDiscordOverlay, settings::ObjectNode)

    CONFIG_PROPERTY(bool, enabled, true)
    // top-left, top-right, bottom-left, bottom-right
    CONFIG_PROPERTY(QString, position, u"top-left"_s)
    // How far from that corner, past the usual gap (dragged in Settings > Discord overlay > Move)
    CONFIG_PROPERTY(int, offsetX, 0)
    CONFIG_PROPERTY(int, offsetY, 0)
    // Only over a fullscreen window, as in a game
    CONFIG_PROPERTY(bool, fullscreenOnly, false)
    // By the focused window's class: off, only (shown only over these), except (hidden over these)
    CONFIG_PROPERTY(QString, windowFilter, u"off"_s)
    // Window classes, matched whole and ignoring case, as regular expressions (osu!, steam_app_.*)
    CONFIG_LIST(EntryList, windows, {})
    // always, speaking, never
    CONFIG_PROPERTY(QString, names, u"always"_s)
    // Only those speaking, rather than everyone in the channel
    CONFIG_PROPERTY(bool, speakingOnly, false)
    // Rows at most (never more than fit on the screen); the last is "+N" when there are more
    CONFIG_PROPERTY(int, maxMembers, 10)
    // The whole of it: avatars, names, gaps
    CONFIG_PROPERTY(qreal, scale, 1)
    // The ring and name of whoever speaks: primary, secondary, tertiary, green, white
    CONFIG_PROPERTY(QString, speakingColour, u"primary"_s)
    CONFIG_PROPERTY(bool, boldNames, false)
    // Names on a plate; without one, white with a shadow
    CONFIG_PROPERTY(bool, background, true)
};

class UtilitiesConfig : public settings::ObjectNode {
    CONFIG_NODE(UtilitiesConfig, settings::ObjectNode)

    CONFIG_PROPERTY(bool, enabled, true)
    CONFIG_PROPERTY(int, maxToasts, 4)
    CONFIG_PROPERTY(bool, showOnHover, true)
    CONFIG_SUBOBJECT(UtilitiesCards, cards)
    CONFIG_GLOBAL_SUBOBJECT(UtilitiesToasts, toasts)
    CONFIG_GLOBAL_SUBOBJECT(UtilitiesVpn, vpn)
    CONFIG_GLOBAL_SUBOBJECT(UtilitiesGameMode, gameMode)
    CONFIG_GLOBAL_SUBOBJECT(UtilitiesDiscordOverlay, discordOverlay)
    CONFIG_LIST(EntryList, quickToggles,
        DEFAULT_ARG({
            LIST_ENTRY(wifi, true),
            LIST_ENTRY(bluetooth, true),
            LIST_ENTRY(mic, true),
            LIST_ENTRY(settings, true),
            LIST_ENTRY(gameMode, true),
            LIST_ENTRY(wallpaperPlaying, true),
            LIST_ENTRY(dnd, true),
            LIST_ENTRY(vpn, false),
        }))
};

} // namespace caelestia::shell::config
