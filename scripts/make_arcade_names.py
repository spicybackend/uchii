#!/usr/bin/env python3
"""Makes app/roms/arcade_names.txt.gz: the full name of every arcade short name.

usage: scripts/make_arcade_names.py

The lists come from ES-DE, which made them from MAME's own and gives them away
as CC0. One line each: short name, tab, full name. Nothing after the tab: that
file is a BIOS or a part, not a game.
"""
import gzip, pathlib, re, urllib.request, html

FROM = "https://gitlab.com/es-de/emulationstation-de/-/raw/master/resources/MAME/"
get = lambda name: urllib.request.urlopen(FROM + name).read().decode("utf-8")
names = {html.unescape(a): html.unescape(b) for a, b in re.findall(r"<mamename>(.*?)</mamename>\s*<realname>(.*?)</realname>", get("mamenames.xml"), re.S)}
for file, tag in (("mamebioses.xml", "bios"), ("mamedevices.xml", "device")):
    names.update((n, "") for n in re.findall(rf"<{tag}>(.*?)</{tag}>", get(file)))
text = "".join(f"{a}\t{b}\n" for a, b in sorted(names.items()))
out = pathlib.Path(__file__).parent.parent / "app/roms/arcade_names.txt.gz"
out.write_bytes(gzip.compress(text.encode(), 9, mtime=0))
print(len(names), "names,", out.stat().st_size, "bytes")
