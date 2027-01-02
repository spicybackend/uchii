---
title: Your own RomM server
description: Set up RomM on a computer at home, put your ROMs on it and connect Uchii.
order: 10
---

[RomM](https://romm.app) is a free server that keeps your ROMs in one place at home. Uchii shows the games on it beside those on your device, and fetches one when you want to play it.

<p class="callout note">RomM is made by other people and has its own <a href="https://docs.romm.app/latest/">documentation</a>. This page is the shortest way to a server that works with Uchii. It brings no games: use copies of what you own.</p>

**Already have RomM 5.0 or newer?** Go straight to [Connect Uchii](#connect-uchii).

## What you need

- A computer that stays on, such as a home server or a NAS, with [Docker](https://docs.docker.com/engine/install/) and Docker Compose. `docker compose version` should print a version.
- RomM **5.0 or newer**. The steps below install 5.5.
- Your ROMs on that computer, or room for them.
- Uchii on Linux or Windows, set up for [emulated games](/docs/emulated/). On Windows, keeping saves on the server is new and was only tried with a stand-in for RomM.

On **Unraid, Synology or TrueNAS**, follow [RomM's own steps](https://docs.romm.app/latest/install/) for it instead, then go on at [Put your games in](#put-your-games-in).

## Set up the server

These steps are for a server with Linux. Do them on the server itself, in a terminal or over SSH.

### 1. Make a folder and the passwords

```sh
mkdir -p ~/romm/library/roms ~/romm/assets ~/romm/config
cd ~/romm
[ -e .env ] || (umask 077; cat > .env <<EOF
LIBRARY=./library
DB_PASSWORD=$(openssl rand -hex 24)
DB_ROOT_PASSWORD=$(openssl rand -hex 24)
AUTH_KEY=$(openssl rand -hex 32)
EOF
)
```

This makes up three long passwords and keeps them in a file called `.env` that only you can read. You never have to type them. Keep that file: without it, RomM cannot open its database.

**Your ROMs are somewhere else?** Open `.env` and change `LIBRARY` to the folder that has `roms` in it. For `/mnt/games/roms`, that is `LIBRARY=/mnt/games`.

### 2. Say what to run

Open a new file with `nano docker-compose.yml`, paste this in, then save with **Ctrl+O**, **Enter** and leave with **Ctrl+X**. You only change something if another program already uses port 8080, see below.

```yaml
services:
  romm:
    image: rommapp/romm:5.5
    container_name: romm
    restart: unless-stopped
    environment:
      DB_HOST: romm-db
      DB_NAME: romm
      DB_USER: romm-user
      DB_PASSWD: ${DB_PASSWORD}
      ROMM_AUTH_SECRET_KEY: ${AUTH_KEY}
      HASHEOUS_API_ENABLED: "true"
      ENABLE_RESCAN_ON_FILESYSTEM_CHANGE: "true"
    volumes:
      - ${LIBRARY}:/romm/library
      - ./assets:/romm/assets
      - ./config:/romm/config
      - resources:/romm/resources
      - redis:/redis-data
    ports:
      - "8080:8080"
    depends_on:
      romm-db:
        condition: service_healthy

  romm-db:
    image: mariadb:11
    container_name: romm-db
    restart: unless-stopped
    environment:
      MARIADB_ROOT_PASSWORD: ${DB_ROOT_PASSWORD}
      MARIADB_DATABASE: romm
      MARIADB_USER: romm-user
      MARIADB_PASSWORD: ${DB_PASSWORD}
    volumes:
      - database:/var/lib/mysql
    healthcheck:
      test:
        - CMD
        - healthcheck.sh
        - --connect
        - --innodb_initialized
      start_period: 60s
      interval: 10s
      timeout: 5s
      retries: 10

volumes:
  resources:
  redis:
  database:
```

**Port 8080 is taken?** Change the **first** number, for example `"8090:8080"`, and use that one from here on.

### 3. Start it

```sh
cd ~/romm
docker compose up -d
```

The first time takes a few minutes. Then find the server's address:

```sh
ip route get 1.1.1.1
```

The number after `src`, such as `192.168.1.50`, is the one. On your phone or another computer, open `http://192.168.1.50:8080` with your own number. If the page does not open yet, give it another minute.

Your router can give the server another number one day. To prevent that, look for **DHCP reservation** or **static address** in the router's settings.

### 4. Make your account

RomM asks three things the first time:

1. **Setup library structure.** Systems it found in your folder are listed already. You can tick more to get empty folders for them, or go on with **Next**.
2. **Create an admin user.** Choose a user name and a good password. Do this right away, as until then anyone on your network could.
3. **Check metadata sources.** Go on with **Finish**. One source, Hasheous, is on already and needs no key. It gets a fingerprint of each file, not the file, and sends back names and covers. For more covers, [add other sources](https://docs.romm.app/latest/getting-started/metadata-providers/) later.

Then log in.

## Put your games in

Each system has its own folder inside `roms`:

```text
roms/
  snes/
    Amber Bakery (USA).sfc
  gba/
    Copper Safari (Europe).gba
  psx/
    Two Moons (Europe)/
      Two Moons (Europe) (Disc 1).chd
      Two Moons (Europe) (Disc 2).chd
```

A game of several files gets a folder of its own. These folder names work for the systems Uchii plays:

| System | Folder |
|---|---|
| NES, SNES, Nintendo 64 | `nes`, `snes`, `n64` |
| Game Boy, Color, Advance | `gb`, `gbc`, `gba` |
| Nintendo DS, 3DS | `nds`, `n3ds` |
| GameCube, Wii, Wii U | `gc`, `wii`, `wiiu` |
| PlayStation 1, 2, Portable | `psx`, `ps2`, `psp` |
| Master System, Game Gear | `mastersystem`, `gamegear` |
| Mega Drive, 32X, Mega CD | `megadrive`, `sega32x`, `segacd` |
| Saturn, Dreamcast | `saturn`, `dreamcast` |
| Neo Geo, arcade | `neogeo`, `arcade` or `mame` |

These are the names EmuDeck uses, so a collection from there can stay as it is.

Now let RomM look at them: choose **Run scan** on its home page, then **Scan**.

RomM notices new files by itself only when `ENABLE_RESCAN_ON_FILESYSTEM_CHANGE` is on, as in the compose file on this page. It then takes about five minutes. Otherwise, choose **Scan** again after you add games.

A game that is **Not identified** still works. It only has no cover or description from the internet.

## Connect Uchii

Your handheld and your phone have to be on the same network as the server.

1. On Uchii, open **Settings > Games and accounts > RomM** and scan the code with your phone.
2. Under **RomM**, enter the address you open it with in your browser, such as `192.168.1.50:8080`, and choose **Connect**.
3. When it says **Found it**, choose **Approve on RomM** and log in there.
4. RomM shows **Authorize device**, with `platforms.read` and `roms.read`, two more if you [keep your saves there](#keep-your-saves-there), and three more if you [send games to it](#send-games-to-it). Leave them on, leave **Token expires in** at **Never**, and choose **Approve**. Uchii says **Connected** a few seconds later, and how many games it found.

You have ten minutes for this. Uchii never sees your password, and with the first two rights it can look at your games and fetch them, but change nothing on the server. To cut it off, choose **Remove** on the Accounts screen, or delete Uchii in RomM under **Client API Tokens**. Saves and games that still wait are sent if you connect the same server again.

| Uchii says | What to do |
|---|---|
| **Could not be reached** | Is the server on, and is the handheld on the same network? |
| **No RomM there** | Check the address, also the number after the colon |
| **Please update RomM** | Uchii needs RomM 5.0 or newer |
| **Needs https** | The address is outside your home, see [Away from home](#away-from-home) |
| **Connect it again** | The key was deleted on the server. Do the four steps once more |

## Download a game

Games on your server stand among the others on the page of their system, with a small cloud on the cover. Search finds them too. A system that is only on the server gets a tile as well.

1. Choose a game with a cloud. Uchii shows how large it is.
2. Choose **Download**. The cloud becomes a ring that fills up, and the status bar counts along.
3. When it is here, the cloud is gone. Play it like any other game.

You can choose several: they come one after the other. To stop one, choose it again, or open **Activity** from the status bar.

- **While you play**, downloads wait, and go on when you are back.
- **After a lost connection, sleep or a restart**, a download goes on where it was.
- **A game shows only when all of it is here** and Uchii has checked its size, and its checksum where RomM has one for the file.
- **Without the server**, the list from last time stays, and everything you downloaded works.

New games on the server show up after a while. To see them at once, choose RomM in **Settings > Games and accounts** and **Check again**.

### All of them in a list

**Settings > Games and accounts > Games on your server** lists every game by system, with its size and whether it is here already. Below the list Uchii says how many games it left out, and why.

- Search in it, or show only the games that are **Not here** or **Here**.
- Open a game to download it or to stop its download.
- **All of these** does something for every game in the list now. **Download these** first shows how many are not here yet, how large they are together and how much space is free. If they do not fit, nothing starts.

### Where it goes

Into the folder for that system, in the first ROM folder Uchii finds. If you have none, it makes `ROMs` in your home folder. If the system already has a folder there, such as `sfc` or `Super Nintendo`, Uchii uses that one.

To choose another place, such as a card, open **Settings > Emulated games > Downloads go to**, or **Where it goes** on the game itself. While that card is out, all downloads wait for it and go on by themselves once it is back. They never go to another drive instead.

Uchii never replaces a file that is there already. If one with the same name is in the way, it says so and leaves it alone.

### Remove a download

Open the game's menu with **X** and choose **Remove download**. Uchii says how much space that frees, and asks once. Your saves stay, the cloud comes back, and you can download the game again.

This is only there for games Uchii downloaded itself. If the file has changed since, for example because you patched it, Uchii leaves it alone. Nothing is ever deleted on the server.

If you remove Uchii, your downloads stay.

### Hide the games on the server

Turn off **Games on your RomM server** in **Settings > Emulated games**. Uchii stays connected.

| Uchii says | What to do |
|---|---|
| **Your downloads wait** | The server does not answer, or the card you chose for them is out. **Activity** says which. They go on when it is back, or choose **Try again** there |
| **There is not enough room** | Remove something, or choose another folder under **Downloads go to** |
| **Another file with its name is there** | Move or rename that file, then download again |
| **The file on your server is not the one RomM knows** | Run **Scan** in RomM, then download again |
| **Uchii cannot play this kind of file** | Uchii has no emulator that takes it, so it does not offer the download |

## Send games to it

Put a game from your device on the server, for your other devices or as a second copy. This needs **RomM 5.5 or newer**.

1. Open the game's menu with **X** and choose **Send to RomM**. It is there for each ROM that your server does not have.
2. The first time, Uchii asks you to connect your server once more, because its key may only read games so far. Scan the code, and approve it in RomM.
3. Choose **Send it**. The status bar counts along, and says when the game is on your server. That takes a little longer than the sending, as RomM has to find the game first.

**Its save goes along** if you [keep your saves there](#keep-your-saves-there) and the game is one of [those that can](#which-games). The question before says whether it does.

- **Your own file stays** where it is, and nothing on your server is replaced. If it has another file with that name, Uchii says so and leaves it alone.
- **A game of discs or tracks**, with a `.cue`, `.gdi` or `.m3u`, goes there as one game with all its files.
- **While you play**, sending waits. After a lost connection, sleep or a restart it goes on where it was.
- **A system your server does not have yet** gets its folder there.
- **Switch games** go there as well. Updates and add-ons in files of their own do not: Uchii only sends the game.
- Not possible: games that are a whole folder, such as those for PlayStation 3.

### Many at once

**Settings > Games and accounts > Games to send** lists the ROMs your server does not have. Search or pick a system to choose fewer, then choose **All of these > Send to RomM**. Uchii shows how many there are and how large they are together, and asks once.

You can open a single game there too, and send just that one.

### What Uchii may do there

RomM lists three more rights for this:

| Right | What for |
|---|---|
| `roms.write` | Adding a game. Nothing works without it |
| `platforms.write` | Making the folder of a system your server does not have |
| `tasks.run` | Asking RomM to look for new games right away |

You can turn off the last two. Without `tasks.run` a new game shows after RomM's next scan: with the compose file on this page about five minutes later, else when somebody chooses **Scan**. A game of several files then needs two scans.

Your account on the server must be allowed to add games. Whoever set up the server can, and so can an **Editor**. Only an admin can give `tasks.run`.

To take these rights back, turn off **Send games to RomM** in **Settings > Games and accounts** and connect your server once more.

| Uchii says | What to do |
|---|---|
| **Connect your server again** | The key may not add games. Scan the code and approve the new rights |
| **Your account on that server may only look at games** | Ask whoever runs the server to make you an Editor, then connect it again |
| **Your server has another file with this name** | Rename one of the two |
| **RomM shows it after its next scan** | Choose **Scan** in RomM, or wait for it |
| **Something in front of your server takes only small files** | In nginx, raise `client_max_body_size` to at least `1m` |

## Keep your saves there

Play a game on one device and go on with it on another. Turn on **Settings > Games and accounts > Keep saves on RomM**. It is off at first and needs **RomM 5.5 or newer**.

If you connected your server before, Uchii asks you to do that once more, because its key may only read games so far. RomM then lists two more rights, `assets.read` and `assets.write`. Leave all four on. Do the same on each device.

- **After a game**, Uchii sends its save to your server and tells you when it is there. **Activity** has it too.
- **Before a game**, it looks for a newer one for up to a few seconds. Press **B** to skip that.
- **Without the server**, games start as always. What could not be sent waits, and goes within a minute after the server is back, while Uchii is open and no game runs. Uchii tells you that a save waits, and again when it was sent.
- **Save states too** sends the state you saved last from the quick settings. With **Start at your last saved state** you go on right where you were. A state only fits the same core, so choose the same one on both devices under **Start with**. For PlayStation 2 it is the place where you closed the game, about 20 MB, and your own slots stay on this device. Keep PCSX2 at about the same version on both: if the place does not fit, Uchii tells you, the game goes on from what is on this device, and the other place stays on your server.
- **Send and fetch now** does all games at once. Use it before you leave home.

### See how your saves stand

**Your saves**, in the same place and in **Settings > Emulated games**, lists every game with a save, here or on your server. Uchii asks your server when you open it. The list only shows how things stand, and changes nothing.

| The list says | What it means |
|---|---|
| **The same on both** | Nothing to do |
| **Newer on your server** | Uchii fetches it before the game starts |
| **Newer here** | It goes to your server after you play |
| **Waits to be sent** | It goes when your server can be reached |
| **Two saves to choose from** | You played on both. Open the game to choose one |
| **Only here** | Your server has none. It goes there after you play |
| **Only on your server** | From another device. The game itself may not be here either |
| **Not sent to your server** | Open the game to see why. An older save can still be there |
| **On both last time**, **Changed here since**, **Not checked yet** | Your server has not answered, so this is only what Uchii remembers |

- **Show** narrows the list down to one of these.
- Open a game to see when and how large each save is, and which device it is from.
- **All saves > Look at all saves now** sends and fetches what is newer for every game, the same as **Send and fetch now**.

### When you played on both

If both devices went on without the server in between, Uchii asks which save you want before the game starts, with the device and the time of each. **The other one is kept**, on your device and on your server. With **Decide later** you play on with the save here, and Uchii asks again until you choose.

### Get an earlier save back

Open the game's menu with **X**, then **Saves > Earlier saves**. Uchii puts a copy there each time another save takes the place of yours, and keeps the last 8 for each game. Going back to one keeps the save you had, too.

RomM has a history as well, on the page of the game. A save you delete there stays on your devices.

### Which games

The game has to be on your server, start in RetroArch or PCSX2 with Uchii's settings, and have a save of its own.

| Works | Stays on your device |
|---|---|
| NES, SNES, Nintendo 64 | Dreamcast, Mega CD, Saturn, as games share one memory |
| Game Boy, Color, Advance | Neo Geo, arcade |
| Master System, Mega Drive, 32X, Game Gear, with the same core on both | DS, 3DS, PSP, GameCube, Wii, Wii U |
| PlayStation, if its memory card has only this game | Games in another emulator than RetroArch and PCSX2 |
| PlayStation 2 in PCSX2, each game by itself | PlayStation 2 cards that PCSX2 keeps as a folder, and games with a card of their own in **Game Properties** |

**Saves** in a game's menu says why one stays, and lets you leave a game out.

### PlayStation 2 memory cards

All PlayStation 2 games share one or two memory cards. Uchii takes only the save of the game you played off the card, and when it fetches one, it puts that back and leaves the saves of your other games as they are.

- **It never touches a card while PCSX2 runs**, also if you started PCSX2 yourself. The save then waits for the next time.
- **The card from before is kept.** The last 3 of each are in `~/.local/share/uchii/earlier_cards`, or `%APPDATA%\uchii\earlier_cards` on Windows. The saves of each game are under **Earlier saves** as well. If you start a game while the card is held by another program, and save on a new one, the old card stays there too, and its name begins with `was away`.
- **If you choose another card in PCSX2**, Uchii asks which save you want before it sends or replaces anything.
- **If you delete a save on the card** to make room, **Send and fetch now** leaves it on your server. It comes back when you start that game.
- **Games of several discs** keep their save with the first disc. Start that one first on another device, so that Uchii fetches the save.
- Packed discs, such as `.chd`, do not tell Uchii which game they are. Your server usually knows. If not, start the game once.

| Uchii says | What to do |
|---|---|
| **Needs RomM 5.5** | [Update your server](#update-and-back-up) |
| **Connect your server again** | The key may not keep saves. Scan the code and approve all four rights |
| **1 save waits for your server** | The words beside it say why, such as **Could not be reached**. It goes by itself later, or choose **Try again** in **Activity** |
| **3 saves are not up to date** | They were not sent or fetched. The words below it in **Activity** say why, for example that PCSX2 is open. Do what they say, then choose **Try again** |
| The save from your server **does not fit on the memory card** | Delete something on the card, in the game or in the PlayStation's own menu |
| **Save state stays here** | Something in front of your server takes only small files. In nginx that is `client_max_body_size` |

## Away from home

At home, `http` and the server's number are fine. Uchii does not use plain `http` over the internet, because others could read along. Do not open port 8080 in your router either. Two safe ways:

- **[Tailscale](https://tailscale.com)** on the server and the handheld is the easiest. Use the server's Tailscale number, which starts with `100.`, as the address.
- **A web address of your own with `https`**, through a [reverse proxy](https://docs.romm.app/latest/install/reverse-proxy/). One that shows a login page of its own first will keep Uchii out.

## Update and back up

To update:

```sh
cd ~/romm
docker compose pull
docker compose up -d
```

This stays within RomM 5.5. For a newer one, first read what [its release](https://github.com/rommapp/romm/releases) says, then change the number in `docker-compose.yml`.

What matters most is your `roms` folder: keep a copy of it on another drive. If your saves are on the server, copy the `assets` folder too. To keep RomM's accounts and lists too, save its database, and the `.env` file with it:

```sh
docker exec romm-db sh -c \
  'mariadb-dump -uroot -p"$MARIADB_ROOT_PASSWORD" romm' \
  > romm-backup.sql
```

## When something is wrong

| What you see | What to do |
|---|---|
| The page does not open | Run `docker compose ps`. Both should be **Up**. If not, `docker compose logs romm` says why |
| It opens on the server, but not on your phone | Is the phone on the same Wi-Fi, and not on a guest network? A firewall on the server has to let port 8080 through |
| **port is already allocated** | Another program uses 8080. Change the first number, as in [step 2](#2-say-what-to-run) |
| RomM says no games were found | The folder in `LIBRARY` must have `roms` in it, not the games themselves. After a change, start it again as in [step 3](#3-start-it) |
| **Access denied** for `romm-user` in the log | The passwords in `.env` changed after the first start. Put the old file back |
| **Permission denied** on Fedora and similar | Add `:z` after `/romm/library`, `/romm/assets` and `/romm/config` in `docker-compose.yml` |

## Next

- [Emulated games](/docs/emulated/): emulators, BIOS files and saves.
- [Playing emulated games](/docs/emulated-play/): states, fast forward, covers and borders.
