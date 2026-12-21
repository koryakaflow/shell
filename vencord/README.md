# Vencord plugins

[Vencord](https://vencord.dev) plugins for this shell. **ShellVoice** sends who's in your Discord
voice channel (and who's speaking) to the shell's Discord overlay.

Vencord plugins of your own can't be added to a ready-made Vencord, so `install.sh` builds Vencord
from source with them and makes Discord load it. It works with the official Discord app (stable,
PTB or Canary). Flatpak, Vesktop and Equibop aren't handled.

## Install

Needs `git`, `nodejs` and `npm` (on Arch: `sudo pacman -S git nodejs npm`). Start Discord once
first, then:

```sh
./install.sh
```

Restart Discord (Quit from the tray, then start it) and turn the overlay on in the shell's settings:
Services → Discord overlay.

Vencord's source goes to `~/src/Vencord`. To keep it somewhere else, set `VENCORD_DIR` every time you
run the script: `VENCORD_DIR=~/somewhere ./install.sh`.

## Updates

Nothing to do: Vencord updates itself when Discord starts, and keeps itself in place when Discord
updates.

Run `./install.sh` again when:

- Vencord shows an update error (sometimes its updates need new packages, which only the script
  installs)
- you've changed a plugin here, or pulled a shell update that changed one
- Discord starts without Vencord, or something else looks broken

It's always safe to run: it updates, rebuilds and fixes whatever's missing, and skips what's
already done.

## Uninstall

```sh
./install.sh --uninstall
```

Discord gets its own app back. Vencord's source (`~/src/Vencord`) and settings (`~/.config/Vencord`)
are kept; delete them if you don't need them.
