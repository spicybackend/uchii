---
title: Install
description: Put Uchii on a Linux handheld, a Linux computer or a Windows machine.
order: 1
---

Uchii is one small download. Find your device below, then follow its steps.

## Which device

| Your device | How | State |
|---|---|---|
| Legion Go with Bazzite | [Linux handhelds](#linux-handhelds) | <span class="pill tested">Used and tested</span> |
| Steam Deck, ROG Ally, Legion Go S and others with SteamOS or Bazzite | [Linux handhelds](#linux-handhelds) | <span class="pill should">Should work, not officially tested</span> |
| A Linux computer | [Linux computers](#linux-computers) | <span class="pill starts">Checked that it starts</span> <span class="pill-note">on Ubuntu 22.04, Debian 12, Fedora 41 and Arch</span> |
| A handheld or computer with Windows | [Windows](#windows) | <span class="pill early">Early</span><span class="pill-note"><span class="visually-hidden">: </span>tried on Windows 11 in a virtual machine, not on a handheld</span> |

Tried it on something else? Please [say how it went](https://github.com/spicybackend/uchii/issues).

## Linux handhelds

1. Hold the power button and choose **Switch to Desktop**.
2. Open Steam there once, and leave it open. The installer needs it to add Uchii to your library.
3. Open a terminal (Konsole or Ptyxis) and paste this:

   ```sh
   mkdir -p ~/Downloads/uchii
   curl -fL -o ~/Downloads/uchii.tar.gz https://github.com/spicybackend/uchii/releases/latest/download/uchii-linux-x86_64.tar.gz \
     && tar xzf ~/Downloads/uchii.tar.gz -C ~/Downloads/uchii --strip-components=1 \
     && ~/Downloads/uchii/install.sh
   ```

   It needs no password and touches only your own folders. Uchii goes into `~/.local/lib/uchii`.
4. Read the last line it prints. **Asked Steam to add it** or **Already in your Steam library** means you are done. If it tells you how to add it yourself, follow [Add it to Steam](/docs/steam/).
5. Go back to **Game Mode**. Uchii is in your library under **Non-Steam**.

<p class="callout note">If Uchii's cover is missing in Steam, restart Steam once.</p>

## Linux computers

Paste the same lines from step 3 into a terminal. Uchii appears in your applications menu.

You need:

- a 64-bit system
- glibc 2.34 or newer (Ubuntu 20.04 is too old)
- Steam, the Epic Games Launcher or Heroic, for the games

To start Uchii from Steam as well, see [Add it to Steam](/docs/steam/).

## Windows

1. Download [uchii-windows-x86_64.zip](https://github.com/spicybackend/uchii/releases/latest/download/uchii-windows-x86_64.zip).
2. Unpack it to a folder that can stay where it is, such as `C:\Games\Uchii`.
3. Start `uchii.exe`. It is not signed, so Windows may warn you: choose **More info**, then **Run anyway**.

<p class="callout warn">The Windows version was tried on Windows 11 in a virtual machine, but not on a handheld, and only with a simulated controller, so tell us how it goes.</p>

<div class="box" data-icon="linux-logo-bold">

### Linux only for now

Choosing what the extra buttons of a handheld do works on Linux only.

Not tried on Windows yet: brightness, battery and sleep, a real handheld, games from Game Pass, and keeping saves on a real RomM server.

</div>

## The first start

Uchii looks for your games and goes through a few short steps with you:

1. **Hello:** press the button you use to say yes. Uchii learns from it which button confirms.
2. **Games:** what was found. Turn off a store you do not want to see, or add a folder with ROMs.
3. **Emulators:** only if a game needs something that is not here. One press installs the emulators you ticked, while you go on.
4. **Look:** light or dark, the colour, the size of the tiles and the clock.
5. **Buttons:** the one that opens the quick settings. Press it to try it, or choose [another one](/docs/controls/#the-uchii-button). With only a keyboard, you learn its key instead.
6. **Accounts:** scan a code with your phone to add keys. All of it can wait.

**Menu** skips the rest at any point, and everything works without it. If you close Uchii in the middle, it goes on there the next time.

### Set it up again

**Settings > Help and about > Set up Uchii again** shows how everything is now. Change one part, or choose **Go through all of it**. Nothing changes until you choose something.

**Start fresh** there puts the look, controls, sounds and messages back to how they were at first, and begins the setup again. Your home screen with the stores you turned off, your folders and your accounts go back only if you tick them. Your games, saves, emulators, chosen artwork and play time always stay.

## Next

- [Add it to Steam](/docs/steam/), so it starts in Game Mode.
- [Controls](/docs/controls/), to find your way round.
