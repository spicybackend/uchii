# Plan: games from your own RomM server

Built for the version after 0.3.0, except the try on a handheld. Written 30 December 2026 from RomM 5.5.2's source, documents and bug reports, then checked against real servers with 5.0.0 and 5.5.2.

[RomM](https://github.com/rommapp/romm) is a server people run at home to keep their ROMs in order. With this, Uchii shows those games beside the ones on the device and fetches one when you want to play it. **Saves are not part of it.** They come later, because a mistake there costs somebody their progress.

## What the player gets

- **Settings > Games and accounts** has a row "RomM". Scan the code, enter the server's address on the phone, approve there. No password is typed or kept.
- Games on the server are in the system pages, with a small cloud on the cover. A system that is only on the server gets a tile too.
- Choosing one shows its size and **Download**. The status bar counts along. After that it is a game like any other.
- **Remove download** in its menu frees the space. The save stays.
- Without the server everything works, with the list from last time.

## Decided

| Question | Answer |
|---|---|
| May Uchii add and delete game files? The README says it only reads them | Yes, but it deletes only what it downloaded itself, and only if the file has not changed since |
| Where do downloads go? | The first ROM folder found, else `~/ROMs`, and the player can change it |
| Oldest RomM version | 5.0, the first with pairing by code. Older ones get "Please update RomM" |
| Plain HTTP | Only for addresses at home, with one sentence about it. Anything else needs HTTPS, and there is no "skip the check" |

## Rules that must hold

1. Ask only for `platforms.read` and `roms.read`.
2. Never follow a redirect with the token: Godot sends it along to the other host. Never log an address. Ask with `RommRequest`, not with Godot's `HTTPRequest`: on a thread that one cannot be ended while a server is silent, which stops the whole picture, and without a thread it takes a small piece per frame, so 700 games took more than ten seconds.
3. File names from the server are not trusted: no `/` or `\`, nothing called `..`, no control characters. A game with such a name is left out, and counted. A hidden file inside a game's folder, such as `.DS_Store`, is only passed over. A game that is itself hidden is left out.
4. Download into a hidden folder beside the target, check the size, and the MD5 where it is that of the file, then rename. Half a game never shows. A file that is there is never written over.
5. Match a server's game to a local file by system, exact name and size. A match never changes the local file.
6. Files are fetched one by one, not as RomM's zip: resuming is simple, and Godot would unpack a zip in memory.
7. Downloads wait while a game runs.
8. Unknown fields and platforms are passed over. RomM changes its answers in minor versions too.

## What real servers do

Tried with 714 invented games on 5.0.0 and 5.5.2. The same on both, unless it says otherwise.

- Pairing needs no login and no CSRF token: `auth/device/init` answers 201 with an 8-letter code, 600 seconds and an interval of 5. Until the player approves, `auth/device/token` answers 400 with `authorization_pending`, later 400 with `expired_token`. Any other POST without a login is refused for want of that token.
- The token has 68 characters, does not run out by itself (`expires_at` is null) and gets only the two rights asked for. 5.5 also says its `id`, needed to sign out; 5.0 does not.
- **A token that no longer works gives 403 on 5.0 and 401 on 5.5.**
- The player can also say no (`access_denied`), allow only one of the two rights, or give the key an end. Asking sooner than the interval gives `slow_down`.
- **Signing out:** with 5.5 a key can end itself, `DELETE /api/client-tokens/{id}`, without any further right. With 5.0 that is refused (403), so Uchii says where to delete it: in RomM under "Client API Tokens".
- A page of 250 games with their files is 650 to 780 KB. 5.5 refuses more than 1000 with 422.
- Files come one by one with their size, category and MD5, and `Range` gives 206 with the right part.
- **What changed:** `updated_after` leaves out the time itself, and times are whole seconds, so Uchii asks from a little before. A game whose file is lost comes with `missing_from_fs`, so that is told. **A game deleted in RomM is not told in any way**, but `GET /api/roms/identifiers` gives the numbers of all games (3 KB for 714) with the same right, so no whole look is needed for it. After a scan 5.0 calls every game changed, 5.5 only those that did.
- Without an order the list is sorted by name, so a new game moves the pages. `order_by=id` works on both.
- A game in a folder lists hidden files too, as category `game`. Files in `update` or `manual` have that category; those in other folders inside count as `game`.
- **Files:** the number in `/api/roms/{number}/files/content/{name}` decides, a wrong name still gives the file. They have an `ETag`, and `If-Range` with it gives 206 while the file is the same and 200 with all of it when it changed. Past the end is 416.
- **MD5:** for a zip it is that of what is inside, on both. For a gz it is of the file on 5.0 and of what is inside on 5.5. For everything else that was tried (smc, bin, cue, chd, iso) it is of the file. So Uchii compares it only for files that are not packed.
- A game of several discs has no `.m3u` unless the player made one. Without it each disc would show as a game, so Uchii writes one.
- Covers come without the key. Their address has a time with a space in it, `?ts=2026-12-29 21:46:36`.
- `platforms` has `slug`, `fs_slug` and `rom_count`. With these folder names slug and folder were equal; GameCube is `ngc`, Mega Drive `genesis`, 32X `sega32`.

## The pieces, in order

Each can be reviewed and tested by itself. The files are in `app/src/romm/`. **1 to 8 are built;** [NOTES.md](../NOTES.md) says how they work. Of 9 the servers are done: a 60 MB game was cut, went on after Uchii was killed, was played with a stand-in emulator and removed again, on 5.0.0 and 5.5.2. A handheld is not.

| # | Piece | Done when |
|---|---|---|
| 1 | `scripts/demo_romm.py`, a stand-in server with invented games. It can also cut a download, ignore `Range`, answer slowly, redirect, and send bad names | The tests can start it, and `UCHII_ROMM` points Uchii to it |
| 2 | `romm_api.gd`: every call, the version, the rules above | A redirect, a refusal, an old version and no answer each end in a clear state |
| 3 | `romm_pair.gd`, with the row in Accounts and the phone page | Pairing works, runs out after ten minutes, and "Remove" signs out |
| 4 | `romm_systems.gd` and `romm_library.gd`: names of systems, the list, what is here already | A large library loads 250 at a time without a stutter, and shows without the server |
| 5 | Cloud mark and the game's page, tiles for systems only on the server | Light and dark, 16:10 and 16:9 |
| 6 | `romm_download.gd`: one queue, resume, free space, stop | A download that is cut goes on where it was, and a full card is said before it starts |
| 7 | Remove download | Files from elsewhere, or changed ones, cannot be removed |
| 8 | README (privacy, "only reads"), the guide, changelog | |
| 9 | Once against a real RomM 5.0 and a current one, then on a handheld | |

Of Uchii's 26 systems 25 are found by RomM's names already. `sega32`, `sfam` and `new-nintendo-3ds` have entries of their own (`RommSystems.MORE`). Switch games are left out and counted, as Uchii has nothing to start them with.

## Later

1. **Earlier saves** on the device, useful without RomM too. Then keeping simple RetroArch saves on RomM, off at first. It needs RomM 5.5, which keeps both versions when two devices disagree. Uchii never decides by time alone, copies before it replaces, and asks when both changed.
2. Collections, descriptions, play time, and BIOS files from the player's own server that match our list.
3. Saves in folders, memory cards shared by all games, and save states.
