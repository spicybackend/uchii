#!/usr/bin/env python3
"""Makes app/roms/bios.tsv: size and MD5 of the BIOS files our emulators use.

usage: scripts/make_bios_list.py

The facts come from libretro's System.dat, which is CC BY-SA 4.0, and so is the
list made from it: see packaging/libretro-database-notice.txt. One line each:
system, name the emulator looks for, size, MD5. There are no BIOS files here
and there is no way to get them from here.
"""
import pathlib, re, urllib.request

FROM = "https://raw.githubusercontent.com/libretro/libretro-database/master/dat/System.dat"
SYSTEMS = {
    "Nintendo - Famicom Disk System": "nes", "Nintendo - Gameboy": "gb", "Nintendo - Gameboy Color": "gbc",
    "Nintendo - Game Boy Advance": "gba", "Sega - Mega CD - Sega CD": "segacd", "Sega - Saturn": "saturn",
    "Sega - Dreamcast": "dreamcast", "Sony - PlayStation": "psx", "Sony - PlayStation 2": "ps2", "Arcade": "neogeo",
}
# Files that are no BIOS, or that belong to emulators we do not start.
KEEP = {"nes": r"disksys\.rom", "gb": r"gb_bios\.bin", "gbc": r"gbc_bios\.bin", "neogeo": r"neogeo\.zip", "ps2": r"pcsx2/bios/.*", "saturn": r"[^/]*\.bin"}

system, out = "", []
for line in urllib.request.urlopen(FROM).read().decode().splitlines():
    comment = re.match(r'\s*comment "(.*)"', line)
    rom = re.search(r'rom \( name (?:"([^"]+)"|(\S+)) size (\d+) .*?md5 ([0-9a-f]{32})', line)
    if comment:
        system = SYSTEMS.get(comment[1], "")
    elif rom and system:
        name = rom[1] or rom[2]
        if re.fullmatch(KEEP.get(system, ".*"), name):
            out.append((system, name.removeprefix("pcsx2/bios/"), rom[3], rom[4]))
head = "# From libretro-database's System.dat, CC BY-SA 4.0, github.com/libretro/libretro-database\n"
path = pathlib.Path(__file__).parent.parent / "app/roms/bios.tsv"
path.write_text(head + "".join("\t".join(row) + "\n" for row in out))
print(len(out), "files,", path.stat().st_size, "bytes")
