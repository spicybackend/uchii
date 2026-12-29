#!/usr/bin/env python3
"""Makes a Steam folder with ten invented games, for screenshots.

usage: scripts/demo_library.py <new folder>
Then start Uchii with UCHII_STEAM_DIR=<folder> and a HOME of its own.
The games and their art (design/demo) are ours, so the pictures can be shown
anywhere. Screenshots with real games in them must not go in this repository.
"""
import json, pathlib, shutil, sys, time

ART = pathlib.Path(__file__).resolve().parent.parent / "design/demo"
# Name, minutes played, days since then, achievements unlocked and in all.
GAMES = [
    ("Lantern Bay", 2712, 0, 31, 42), ("Deepgrove", 1475, 1, 18, 50), ("Starhopper Kit", 388, 2, 9, 24),
    ("Saltwind", 5230, 4, 40, 61), ("Tiny Orchard", 7980, 6, 55, 60), ("The Last Tram", 214, 9, 6, 18),
    ("Paper Kingdoms", 940, 14, 12, 35), ("Moss and Mortar", 131, 21, 3, 28), ("Comet Kart", 1820, 30, 22, 30), ("Iron Petals", 0, None, 0, 40),
]


def main(root):
    if root.exists():
        sys.exit(f"{root} is already there.")
    user = root / "userdata/1/config"
    (root / "steamapps/common").mkdir(parents=True)
    (user / "librarycache").mkdir(parents=True)
    apps, progress = "", []
    for n, (name, minutes, days, done, total) in enumerate(GAMES):
        app = 9000001 + n
        last = 0 if days is None else int(time.time()) - days * 86400 - 3600
        (root / f"steamapps/appmanifest_{app}.acf").write_text(
            f'"AppState"\n{{\n"appid" "{app}"\n"name" "{name}"\n"StateFlags" "4"\n"installdir" "{name}"\n"LastPlayed" "{last}"\n}}\n')
        apps += f'"{app}"\n{{\n"LastPlayed" "{last}"\n"Playtime" "{minutes}"\n}}\n'
        progress.append([app, {"unlocked": done, "total": total}])
        cache = root / f"appcache/librarycache/{app}"
        cache.mkdir(parents=True)
        slug = name.lower().replace(" ", "-")
        shutil.copy(ART / f"{slug}.jpg", cache / "library_hero.jpg")
        shutil.copy(ART / f"{slug}-logo.png", cache / "logo.png")
    (user / "localconfig.vdf").write_text(
        '"UserLocalConfigStore"\n{\n"Software"\n{\n"Valve"\n{\n"Steam"\n{\n"apps"\n{\n' + apps + "}\n" * 6)
    (user / "librarycache/achievement_progress.json").write_text(json.dumps({"mapCache": progress}))
    print(root)


if len(sys.argv) != 2:
    sys.exit(__doc__)
main(pathlib.Path(sys.argv[1]).absolute())
