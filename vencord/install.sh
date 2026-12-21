#!/usr/bin/env bash
# Builds Vencord from source with this shell's userplugins (the folders here: ShellVoice, which
# feeds the Discord overlay) and makes Discord load that build. Safe to run again at any time: it
# updates Vencord, recopies the plugins, rebuilds and repairs the patch. See README.md
#
#   install.sh              install, update or repair
#   install.sh --uninstall  give Discord back its own app (Vencord's source and settings stay)
#
#   VENCORD_DIR  where Vencord's source is kept (default ~/src/Vencord)

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
vencord="${VENCORD_DIR:-$HOME/src/Vencord}"
config="${XDG_CONFIG_HOME:-$HOME/.config}"

say() { printf '\e[1;34m::\e[0m %s\n' "$*"; }
fail() {
    printf '\e[1;31merror:\e[0m %s\n' "$1" >&2
    shift
    for line in "$@"; do printf '       %s\n' "$line" >&2; done
    exit 1
}

# Discord keeps each version it updates to in <config>/<branch>/app-<version>; the newest one runs
newest_apps() {
    local branch
    for branch in discord discordptb discordcanary; do
        printf '%s\n' "$config/$branch"/app-*/resources | sort -V | tail -n 1 | grep -v '\*' || true
    done
}

discord_running() { pgrep -x 'Discord|DiscordPTB|DiscordCanary' >/dev/null; }

uninstall() {
    local restored=0 resources
    for resources in "$config"/discord{,ptb,canary}/app-*/resources; do
        [ -f "$resources/_app.asar" ] || continue
        mv -f "$resources/_app.asar" "$resources/app.asar"
        say "Restored ${resources%/resources}"
        restored=1
    done
    [ "$restored" = 1 ] || say "Discord isn't patched, nothing to restore"
    say "Done: restart Discord. Vencord's source ($vencord) and settings ($config/Vencord) are kept, delete them if you like"
}

if [ "${1:-}" = "--uninstall" ]; then
    uninstall
    exit
elif [ -n "${1:-}" ]; then
    sed -n '2,9s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
    exit
fi

# Everything it needs, checked first so it doesn't stop halfway
for tool in git node npm; do
    command -v "$tool" >/dev/null ||
        fail "$tool isn't installed" "Install it (on Arch: sudo pacman -S git nodejs npm) and run this again"
done
[ "$(node -p 'process.versions.node.split(".")[0]')" -ge 18 ] ||
    fail "Node.js $(node -v) is too old, Vencord needs 18 or newer" "Update it (on Arch: sudo pacman -S nodejs) and run this again"

if [ -d "$vencord/.git" ]; then
    say "Updating Vencord in $vencord"
    git -C "$vencord" pull --ff-only ||
        fail "Couldn't update $vencord: it has changes of its own" \
            "See them with: git -C $vencord status" \
            "Throw them away with: git -C $vencord reset --hard origin/HEAD (then run this again)"
else
    say "Downloading Vencord into $vencord"
    git clone https://github.com/Vendicated/Vencord "$vencord"
fi

# Copied in afresh (they're kept here): userplugins is Vencord's place for them, ignored by its
# git. Not linked: the build resolves its import aliases (@webpack, @utils) only inside its tree
mkdir -p "$vencord/src/userplugins"
for plugin in "$here"/*/; do
    name="$(basename "$plugin")"
    rm -rf "$vencord/src/userplugins/$name"
    cp -r "${plugin%/}" "$vencord/src/userplugins/$name"
done

# The pnpm Vencord asks for, run without installing it
pnpm_version="$(sed -n 's/.*"packageManager": *"pnpm@\([^"]*\)".*/\1/p' "$vencord/package.json")"
pnpm() {
    (cd "$vencord" && npm exec --yes "pnpm@$pnpm_version" -- "$@")
}

say "Building"
pnpm install --frozen-lockfile
pnpm build

# Discord loads Vencord from the patcher.js its app.asar names: its own app.asar is moved aside to
# _app.asar (Vencord starts it) and replaced by a stub that requires this build's patcher. Vencord
# moves the stub along itself when Discord updates
patcher="$vencord/dist/patcher.js"
write_stub() {
    node - "$1" "$patcher" <<'EOF'
const fs = require("fs");
const [out, patcher] = process.argv.slice(2);
const files = [
    ["index.js", `require(${JSON.stringify(patcher)})`],
    ["package.json", '{\n\t"name": "discord",\n\t"main": "index.js"\n}'],
].map(([name, text]) => [name, Buffer.from(text)]);
// asar: a pickled JSON header (sizes and offsets of the files), then the files back to back
let offset = 0;
const header = { files: {} };
for (const [name, data] of files) {
    header.files[name] = { size: data.length, offset: String(offset) };
    offset += data.length;
}
const json = Buffer.from(JSON.stringify(header));
const padded = Math.ceil(json.length / 4) * 4;
const head = Buffer.alloc(16 + padded);
head.writeUInt32LE(4, 0);
head.writeUInt32LE(padded + 8, 4);
head.writeUInt32LE(padded + 4, 8);
head.writeUInt32LE(json.length, 12);
json.copy(head, 16);
fs.writeFileSync(out, Buffer.concat([head, ...files.map(([, data]) => data)]));
EOF
}

apps="$(newest_apps)"
if [ -z "$apps" ]; then
    say "Discord wasn't found in $config, starting Vencord's own installer to pick it"
    pnpm inject
else
    while read -r resources; do
        app="${resources%/resources}"
        target="$(grep -aos 'require("[^"]*patcher\.js")' "$resources/app.asar" | sed 's/^require("\(.*\)")$/\1/' || true)"
        if [ -n "$target" ] && [ "$(realpath -q "$target")" = "$(realpath "$patcher")" ]; then
            say "$app already loads this build"
            continue
        fi
        # Not patched yet: keep Discord's own app. Patched by another Vencord: only the stub changes
        [ -f "$resources/_app.asar" ] || mv "$resources/app.asar" "$resources/_app.asar"
        write_stub "$resources/app.asar"
        say "Patched $app"
    done <<<"$apps"
fi

if discord_running; then
    say "Done: restart Discord (Quit from the tray, then start it) to load the new build"
else
    say "Done: start Discord"
fi
