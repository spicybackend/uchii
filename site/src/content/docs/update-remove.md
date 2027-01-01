---
title: Update or remove
description: Get the newest Uchii, or take it off your device, with or without your settings.
order: 11
---

Updating keeps your home screen, settings and keys. Removing can keep them too, in case you come back.

## See what is new

**Settings > Help and about > Look for a new version** tells you whether there is one. If there is, a row in the same place opens what is new in it, how to update, and a code for your phone that leads to its page.

Uchii can also **Check by itself**, every day, every week or every month. That is off at first. A new version is told once in the status bar, and then waits in **Help and about**, with a dot. Uchii never installs it by itself. [Privacy](/docs/privacy/#new-versions) says what it asks for.

The [changelog](https://github.com/spicybackend/uchii/blob/main/CHANGELOG.md) lists what changed in each version, and the [releases page](https://github.com/spicybackend/uchii/releases) has every download.

## Update

### Linux

Run the same lines you installed with:

```sh
mkdir -p ~/Downloads/uchii
curl -fL -o ~/Downloads/uchii.tar.gz https://github.com/spicybackend/uchii/releases/latest/download/uchii-linux-x86_64.tar.gz \
  && tar xzf ~/Downloads/uchii.tar.gz -C ~/Downloads/uchii --strip-components=1 \
  && ~/Downloads/uchii/install.sh
```

This always fetches the newest version. It is safe to run even while Uchii is open; the new version starts the next time you open it. Your Steam shortcut stays as it is.

### Windows

1. Download the newest [uchii-windows-x86_64.zip](https://github.com/spicybackend/uchii/releases/latest/download/uchii-windows-x86_64.zip).
2. Unpack it and replace your Uchii folder with the new one.

Your settings are kept apart from that folder, so they stay.

## Remove

### Linux

Run this in a terminal:

```sh
~/.local/lib/uchii/uninstall.sh
```

That removes Uchii and its entry in your applications menu. It also removes the pictures it gave its Steam shortcut, unless you changed them since. Your settings, art and logs stay in `~/.local/share/uchii`.

To remove those too, add `--all`:

```sh
~/.local/lib/uchii/uninstall.sh --all
```

The saves of your [emulated games](/docs/emulated/#saves) stay even then. At the end it says what is still there and where:

| Folder in `~/.local/share/uchii` | What is in it |
|---|---|
| `saves` | Saves, save states and memory cards, with a folder for each system |
| `earlier` | Saves from before another one took their place |
| `earlier_cards` | Whole PlayStation 2 memory cards from before Uchii changed them |
| `emulators` | Seldom: saves of an emulator that could not be given the folder above |

To remove all of these as well, add `--saves` too. They cannot be got back. Without `--all`, `--saves` removes them and keeps your settings.

If you set `XDG_DATA_HOME`, all of this is in `uchii` in that folder instead. An emulator with **Your own** settings keeps its saves in its own folder, which Uchii never touches.

### Windows

Uchii on Windows is just the folder you unpacked. Delete it to remove Uchii. Your settings, art and logs stay in `%APPDATA%\uchii`.

**The saves of your emulated games are in that folder too.** To keep them, leave these where they are and delete only the rest, or copy them to another place first:

| Folder in `%APPDATA%\uchii` | What is in it |
|---|---|
| `saves` | Saves, save states and memory cards, with a folder for each system |
| `earlier` | Saves from before another one took their place |
| `earlier_cards` | Whole PlayStation 2 memory cards from before Uchii changed them |
| `emulators` | The settings of each emulator. Seldom there are saves in it too, if `saves` has no folder for a system you played. Keep it if you are not sure |

If you install Uchii again, it finds them there. Delete all of `%APPDATA%\uchii` only if you want to lose your saves as well: they cannot be got back.

An emulator with **Your own** settings keeps its saves in its own folder, which Uchii never touches.

### Take it out of Steam

Removing Uchii does not take its shortcut out of Steam. If it is still in your library, right-click Uchii in Steam and choose **Manage > Remove non-Steam game**.
