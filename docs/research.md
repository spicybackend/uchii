# Research, 29 December 2026

Sources are project READMEs, sites and press. Nothing here was installed or run.

## Who already does this

| Launcher | Runs on | What it is | Gap for us |
|---|---|---|---|
| [Heronite](https://heronite.app/) | Windows, Linux, Steam Deck | Steam, Epic, GOG, Amazon, emulators. Rust, GPL-3.0. Console mode with 8 layouts and 7 themes. 814 GitHub stars, 32.5K downloads (its own figure) | Looks like a media app. Themes are flat cover rows |
| [Chrysalis](https://github.com/voerasdotcom/chrysalis) | Windows, SteamOS, Linux | Openly modelled on Cocoon 3. Rust, no licence. First pushed 24 Dec 2026, 4 stars | Steam is the only store on Linux. Not tested on a Steam Deck or in Game Mode |
| [Winhanced](https://120hertz.com/winhanced-1-0-free-console-style-launcher-windows-11-handhelds-overlay-free-supported-devices/) | Windows 11 | All stores, overlay, power and fan control. Free, paid early access | No Linux |
| [Scarlett](https://github.com/Eltarras/scarlett) | Windows 11 | Xbox mode home app, themes. MIT. Original Legion Go is "experimental" | No Linux |
| [Vela](https://github.com/novaprod/Vela) | Windows 10/11 | Console home screen, nine layouts | No SteamOS |
| [Playnite](https://github.com/JosefNemec/Playnite) | Windows | Mature library manager, many fullscreen themes. MIT, 14.8K stars | No Linux |
| [CosmoU](https://github.com/Eryski/CosmoU) | PC | Nintendo emulator launcher with Wii U, Wii and 3DS looks | Nintendo emulators only |
| [Cocoon](https://cocoon-shell.com/) | Android | 3DS-inspired. README says Linux and Windows releases are being worked on | Could arrive on PC at any time |
| [iiSU](https://iisu.network/) | Android | Wii U / 3DS-inspired. A community project runs it on PC inside an Android VM | No native PC version found |

## What Cocoon and iiSU do well
- Selected game drives the whole screen (banner, title, facts).
- Mixed tile sizes, folders per platform, zoom levels with saved layouts.
- Widgets, sounds and jingles, themes as shareable packs.
- Game info with achievements, time to beat and an activity log.
- Controller hints always visible.

## Point of difference (proposal)
"All your games in one grid" is taken. What was not found: a launcher whose home is a *place*.
1. A room, not a grid: real cases on a shelf, light that follows the time of day, a case you open.
2. The same experience on Windows and SteamOS/Bazzite.
3. Small on purpose: find, browse and play. No store management, fan curves or overlays.

## Finding games
- **Steam:** `libraryfolders.vdf` and `appmanifest_*.acf`. Launch with `steam://rungameid/<id>`.
- **Epic's older launcher, Windows:** JSON `*.item` files in `%ProgramData%\Epic\EpicGamesLauncher\Data\Manifests`.
- **Epic's new launcher, Windows and Linux:** `installations.jsonl` in its data folder. See NOTES.md, "Epic's own launcher".
- **Epic through Heroic:** Legendary's `installed.json`.
- **ROMs:** folder per system; ES-DE's `ROMs/<system>` layout is the common one.

## Artwork
- Steam's own CDN served covers, hero art and logos for all 16 test games with no key.
- SteamGridDB: free key per user. IGDB: Twitch client ID and secret.
- ScreenScraper: needs developer credentials, granted on request. They cannot be published in open source code.
- LaunchBox and libretro thumbnails: no key needed, according to Tandem's docs.

## Stack (not decided)
- Tauri uses WebKitGTK on Linux; developers report poor rendering performance there.
- Electron is consistent across both systems but heavier (one benchmark: 409 MB against 172 MB).
- Heronite and Chrysalis are both native Rust.
- Needs a small prototype measured on the Legion Go before choosing.

## Name checks
RDAP lookups on 29 December; "free" means no registration was found. Not a trademark search.

| Name | Domains | Conflicts seen |
|---|---|---|
| Uchii | .app .gg .dev .games free | A defunct Chinese-learning app. Double i sits close to iiSU |
| Tuku | .gg free, .app taken | None found among launchers |
| Nuku | .gg and .games free, .app and .dev taken | A cosy virtual pet app has this name on Google Play |
| Puku | .gg free, .app taken | A Steam game called PukuNana |
| Hibi | .gg free, .app taken | None found among launchers |
| Hokko | .app .gg .dev free | Hokko Life, a cosy game on Steam |

Ruled out: Nori, Irori, Mochi and Cubby (existing launchers), Yuu (too near Yuzu), Wuu (too near Wii U).

## Heronite theming, checked 29 December 2026 (v2.5.0)
Read the source and docs, and ran the release build with a fake library and three test themes.

- A console theme is one JSON file plus one background picture. It picks from 8 built-in layouts and sets options. No custom layout, CSS or code.
- The 8 layouts are a Rust enum with one hand-written screen each (`app/src/collection/console/layouts`).
- Fonts: 5 choices. Corners: 3 choices. Background: one picture.
- Desktop themes do have their own layout language, but console mode does not use it.
- Extensions can add shelves and widgets to console mode, but their screens there are shown as controller lists.

| Direction | As a theme |
|---|---|
| B Pocket | Colours, square tiles, focus ring and light mode work. No contained banner, folders, zoom, mixed dock or facts chips as drawn |
| A Channels | Light tile mosaic works. No equal wide channels, curved clock bar, console channels or "add a channel" |
| C Room | Background picture only. No shelf placement, cases, time of day or opening case |

### Reuse
- Heronite's game-finding crates (steam, epic, emulation, metadata, data, launch) have no dependency on its UI toolkit. They compiled on their own on Linux. Not tried on Windows, and not yet called from our code.
- Licence is GPL-3.0-only, so an app built on them must be GPL-3.0 too.
- They are internal crates with no promise of a stable API: pin a version.
