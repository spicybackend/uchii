# Working on Uchii

Uchii is a [Godot 4.8](https://godotengine.org) app in GDScript. [NOTES.md](../NOTES.md) says what was decided and how the trickier parts work.

## Build

This needs only `bash`, `curl` and `python3` on Linux, so it also works on Bazzite itself. The first run fetches Godot (about 1.4 GB) into `~/.local/share/uchii-tools`.

```sh
scripts/test.sh          # the tests, in groups side by side
scripts/test.sh romm     # only app/tests/romm_tests.gd
scripts/build.sh         # the Linux package, in dist/
scripts/build.sh all     # and the Windows one
```

## Run it on a handheld

On the handheld, once, in a Desktop Mode terminal: set a password with `passwd` if there is none, and turn on SSH (`ujust ssh enable` on Bazzite). Then on your computer:

```sh
scripts/device.sh setup user@bazzite   # once: copies your SSH key
scripts/device.sh push                 # build, send, install, restart
scripts/device.sh logs                 # follow the log
scripts/device.sh shot                 # a picture of its screen
scripts/device.sh report               # all of it in one folder
```

Do the first `push` in Desktop Mode with Steam open, so Steam can add Uchii. After that it works in Game Mode too.

## Screenshots

Pictures in this repository show made-up games only, never real ones: their art is not ours to share.

```sh
scripts/demo_library.py /tmp/demo
HOME=/tmp/demo-home UCHII_STEAM_DIR=/tmp/demo build/linux/uchii
```

`UCHII_HEROIC_DIR` and `UCHII_EPIC_DIR` do the same for Heroic and Epic's launcher, and `UCHII_XBOX=off` leaves out the games of the Xbox app. `UCHII_START=off` starts no store game. The tests on Windows need `UCHII_HELPER`, the path of `uchii-helper.exe` from `scripts/helper.sh`.

For ROM games, `scripts/demo_roms.py /tmp/roms` makes empty files with invented names; start Uchii with `UCHII_ROM_BASES=/tmp/roms`. `UCHII_COVERS` and `UCHII_CORES` take another address for covers and cores.

`scripts/demo_romm.py` is a stand-in for a [RomM](https://github.com/rommapp/romm) server. Start Uchii with `UCHII_ROMM=http://127.0.0.1:8940` and it talks to that one, whatever address the player enters. It can also misbehave, such as cut a download or fall silent: `scripts/demo_romm.py --help` says how. For a small drive, start Uchii in `unshare -rm` with a small tmpfs as its ROM folder.

`UCHII_SETUP=off` never shows the first setup, and `UCHII_SETUP=on` shows it at every start, also to somebody who has settings. Without it only a new player sees it: use an empty `HOME`. For pictures of anything else, turn it off.

`UCHII_UPDATES` takes another address for the look for a new version, which asks for `/repos/spicybackend/uchii/releases/latest` there.

The pictures are in `docs/images`, 1600 pixels wide.

## Logo and art

`design/brand.pen` ([pen.dev](https://pen.dev)) holds the logo, colours, Steam art and README banners. `app/icon.svg` is the same mark, written by hand.
