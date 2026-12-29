#!/usr/bin/env python3
"""Makes a Steam folder with twelve invented games, for screenshots.

usage: scripts/demo_library.py <new folder>
Then start Uchii with UCHII_STEAM_DIR=<folder> and a HOME of its own.
The games and their art (design/demo) are ours, so the pictures can be shown
anywhere. Screenshots with real games in them must not go in this repository.
"""
import json, pathlib, shutil, sys, time

ART = pathlib.Path(__file__).resolve().parent.parent / "design/demo"
# Name, minutes played, days since then, achievements unlocked and in all.
GAMES = [
    ("Kickdrum Kid", 1384, 0, 27, 40), ("Crown of Nine Skies", 4512, 1, 38, 62), ("Fuse Fox", 655, 2, 21, 30),
    ("Mudlark Acres", 9240, 3, 49, 55), ("Helix Siege", 2178, 5, 17, 48), ("Tengu Fist", 1046, 8, 12, 36),
    ("Pivot Pup", 312, 12, 24, 24), ("Rattlecap Racers", 1890, 17, 26, 32), ("The Hush Ward", 498, 26, 7, 21),
    ("Foldborough", 3366, 41, 30, 45), ("Ollie Outlaws", 147, 63, 3, 28), ("Underhoard", 0, None, 0, 50),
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
        shutil.copy(ART / f"{slug}-cover.jpg", cache / "library_600x900.jpg")
    (user / "localconfig.vdf").write_text(
        '"UserLocalConfigStore"\n{\n"Software"\n{\n"Valve"\n{\n"Steam"\n{\n"apps"\n{\n' + apps + "}\n" * 6)
    (user / "librarycache/achievement_progress.json").write_text(json.dumps({"mapCache": progress}))
    print(root)


if len(sys.argv) != 2:
    sys.exit(__doc__)
main(pathlib.Path(sys.argv[1]).absolute())
