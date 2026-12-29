#!/usr/bin/env python3
"""Makes a folder with empty files named after invented ROM games, for screenshots.

usage: scripts/demo_roms.py <new folder>
Then start Uchii with UCHII_ROM_BASES=<folder>. There is no game in any file.
"""
import pathlib, sys

A = "Amber Copper Crystal Dusty Ember Frosty Golden Hidden Ivory Jolly Little Lucky Mellow Midnight Misty Ocean Paper Quiet Rusty Silver Sunny Tiny Velvet Winter".split()
B = "Bakery Balloon Caravan Castle Comet Dragon Express Falls Garden Harbour Island Kingdom Lantern Meadow Orchard Pirate Quest Racer Rocket Safari Temple Voyage Wizard Workshop".split()
SYSTEMS = {"snes": ("sfc", 150), "nes": ("nes", 46), "gba": ("gba", 64), "gb": ("gb", 21), "n64": ("z64", 18), "psx": ("chd", 33), "ps2": ("iso", 27),
           "psp": ("iso", 12), "gc": ("rvz", 14), "wii": ("wbfs", 9), "n3ds": ("3ds", 11), "nds": ("nds", 24), "megadrive": ("md", 40), "dreamcast": ("gdi", 8), "switch": ("nsp", 3)}


def main(root):
    if root.exists():
        sys.exit(f"{root} is already there.")
    for k, (system, (ext, count)) in enumerate(SYSTEMS.items()):
        folder = root / "Emulation/roms" / system
        folder.mkdir(parents=True)
        (folder / "systeminfo.txt").write_text("made up\n")
        for i in range(count):
            n = (i * 37 + k * 101) % (len(A) * len(B))
            (folder / f"{A[n % len(A)]} {B[n // len(A)]} (World).{ext}").touch()
    odd = root / "roms/From an old disk"
    odd.mkdir(parents=True)
    for name in ("Paper Comet", "Quiet Harbour", "Tiny Rocket", "Ocean Racer"):
        (odd / f"{name}.chd").touch()
    print(root)


if len(sys.argv) != 2:
    sys.exit(__doc__)
main(pathlib.Path(sys.argv[1]).absolute())
