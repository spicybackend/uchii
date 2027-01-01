#!/usr/bin/env python3
"""A stand-in for a RomM server, with invented games, for tests and screenshots.

usage: scripts/demo_romm.py [--port 8940] [--games 60] [--tied] [name=value ...]
Then start Uchii with UCHII_ROMM=http://127.0.0.1:8940, and enter any address.
Port 0 takes a free one. The first line it prints is its address. With --tied it
ends with the program that started it.

It answers like RomM 5.5.2, or 5.0.0 with version=5.0.0. GET /_demo shows what
was asked and changes how it behaves, as do the names after the options:

  version=4.9.0     another version
  approve=CODE      the player says yes (deny=CODE: no). CODE can be "last"
  fewer=1           the player allows only one of the two rights
  interval=1        seconds between two questions while pairing
  expires=2         seconds until a code runs out
  dead=1            no token is good any more
  slow=3            seconds before each answer
  silent=1          no answer at all
  redirect=URL      everything is somewhere else now
  nowhere=1         404 for everything, like a proxy while the server starts
  lost=1            404 for each file the first time it is asked for
  html=1            a web page instead of an answer, like a proxy's login
  huge=1            an answer without end
  broken=1          an answer that stops half way
  busy=1            too many questions
  bad=1             adds games with names that must not become files
  cut=1000          the next file breaks off after so many bytes
  norange=1         always sends a file from its start
  pace=100000       bytes of a file in a second
  hang=1000         the next file falls silent after so many bytes
  swap=ID           this file has other bytes from now on, which RomM has not
                    noticed (grow=ID: one more; renew=ID: that, and it noticed)
  big=4000          adds a PlayStation game of so many megabytes
  add=NAME          a new SNES game, of 4 KB, or of so many with kilo=300 (NAME
                    can end in .zip) (gone=ID: its file is lost, delete=ID: it
                    is no longer in the list, which nothing else tells)
  early=1000000     a larger piece of a file is refused before all of it came
  forget=1          empties the list of what was asked
  and what demo_saves.py knows about saves, and demo_sending.py about games
  that are sent to it
"""
import hashlib, json, os, re, secrets, struct, sys, threading, time, zlib
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, quote, unquote, urlsplit

sys.dont_write_bytecode = True
import demo_saves, demo_sending

A = "Amber Copper Crystal Dusty Ember Frosty Golden Hidden Ivory Jolly Little Lucky Mellow Midnight Misty Ocean Paper Quiet Rusty Silver Sunny Tiny Velvet Winter".split()
B = "Bakery Balloon Caravan Castle Comet Dragon Express Falls Garden Harbour Island Kingdom Lantern Meadow Orchard Pirate Quest Racer Rocket Safari Temple Voyage Wizard Workshop".split()
# RomM's names, which are not always Uchii's: slug, folder, name, type, share of the games.
PLATFORMS = [("snes", "snes", "Super Nintendo Entertainment System", "sfc", 30), ("gba", "gba", "Game Boy Advance", "gba", 25), ("genesis", "megadrive", "Sega Mega Drive/Genesis", "md", 15),
             ("ngc", "gc", "Nintendo GameCube", "iso", 6), ("sega32", "sega32", "Sega 32X", "32x", 4), ("sfam", "sfam", "Super Famicom", "sfc", 5), ("psx", "psx", "PlayStation", "chd", 8),
             ("a-folder-of-mine", "n64", "A folder of mine", "z64", 3), ("psvita", "psvita", "PlayStation Vita", "zip", 2), ("switch", "switch", "Nintendo Switch", "nsp", 2)]
NOTHING = "igdb_id sgdb_id moby_id ss_id ra_id launchbox_id hasheous_id tgdb_id flashpoint_id hltb_id gamelist_id libretro_id slug summary youtube_video_id path_manual path_video screenshot_path".split()
NOTHING_NEW = "demozoo_id pouet_id csdb_id steam_id version title_id save_target save_target_layout upc".split()
SOURCES = "igdb moby ss launchbox hasheous flashpoint hltb gamelist manual".split()
SOURCES_NEW = "demozoo pouet csdb steam".split()
START = datetime(2026, 12, 1, tzinfo=timezone.utc)
SCOPES = {"platforms.read", "roms.read"}

now: dict = {"version": "5.5.2", "interval": 5, "expires": 600}
roms, files, codes, tokens, asked = {}, {}, {}, {}, []
clock = [0]
lost = set()


def is_new():
    return tuple(int(n) for n in re.findall(r"\d+", now["version"] or "99")[:2]) >= (5, 5)


def moment():
    clock[0] += 1
    return (START + timedelta(seconds=clock[0])).isoformat()


def content(file, start=0, end=None):
    """The bytes of an invented file: always the same, and nothing in them."""
    end = file["size"] if end is None else end
    if "data" in file:
        return file["data"][start:end]
    row = bytes((i + file["id"] + file.get("other", 0)) % 251 for i in range(251))
    first = start % 251
    return (row * ((end - start) // 251 + 2))[first:first + end - start]


def md5(file):
    if file["path"].endswith(".zip"):
        return hashlib.md5(b"what is inside").hexdigest()
    h = hashlib.md5()
    for at in range(0, file["size"], 1 << 24):
        h.update(content(file, at, min(file["size"], at + (1 << 24))))
    return h.hexdigest()


def at_saves(path):
    return re.match(r"/api/(channels|snapshots|saves|states|screenshots)\b", path) is not None


def add(platform, name, parts=None, size=4096):
    """`parts`: (path below the game's folder, size, category) for a game of several files."""
    n = max(roms, default=0) + 1
    rom = {"id": n, "platform": platform, "name": name, "at": moment(), "gone": False, "files": [], "folder": parts is not None}
    for path, bytes_, category in parts or [(name, size, "game")]:
        f = {"id": max(files, default=5000) + 1, "rom": n, "path": path, "size": bytes_, "category": category}
        f["md5"] = md5(f)
        files[f["id"]] = f
        rom["files"].append(f)
    roms[n] = rom
    return n


def fill(count):
    n = 0
    for p, (_, _, _, kind, share) in enumerate(PLATFORMS):
        for i in range(max(1, count * share // 100)):
            k = (i * 37 + p * 101) % (len(A) * len(B))
            title = f"{A[k % len(A)]} {B[k // len(A)]}" + (f" {i // (len(A) * len(B)) + 2}" if i >= len(A) * len(B) else "")
            size = 1024 + n % 4096
            if kind == "chd" and i % 3 == 1:
                add(p, f"{title} (Europe)", [(f"{title} (Europe) (Disc {d}).chd", 300_000 + d, "game") for d in (1, 2)] + [("manual/Book.pdf", 900, "manual"), (".DS_Store", 6148, "game")])
            elif kind == "chd":
                add(p, f"{title} (USA).chd", size=2_000_000 + n)
            else:
                add(p, f"{title} (World).{kind}", size=size)
            n += 1


def add_bad():
    for name in ("../../Climber (World).sfc", ".hidden (World).sfc", "..", "Back\\slash.sfc", "New\nline.sfc", ""):
        add(0, name)
    add(6, "Folder (World)", [("Fine.chd", 100, "game"), ("../../Out.chd", 100, "game")])
    add(6, "..", [("Fine.chd", 100, "game")])


def show_file(rom, f):
    base = f"roms/{PLATFORMS[rom['platform']][1]}"
    below = f"{rom['name']}/" if rom["folder"] else ""
    path, _, name = f"{base}/{below}{f['path']}".rpartition("/")
    if not rom["folder"]:
        path, name = base, f["path"]
    out = {"id": f["id"], "rom_id": rom["id"], "file_name": name, "file_path": path, "file_size_bytes": f["size"], "full_path": f"{path}/{name}", "is_top_level": path in (base, f"{base}/{rom['name']}"),
           "created_at": rom["at"], "updated_at": rom["at"], "last_modified": rom["at"], "crc_hash": "", "md5_hash": f["md5"], "sha1_hash": "", "ra_hash": None, "chd_sha1_hash": "",
           "archive_members": None, "category": f["category"], "track_meta": None}
    if is_new():
        out |= {"missing_from_fs": rom["gone"], "doc_meta": None}
    return out


def show_rom(rom, with_files):
    slug, folder, name, _, _ = PLATFORMS[rom["platform"]]
    stem = rom["name"] if rom["folder"] else rom["name"].rpartition(".")[0]
    title = stem.split(" (")[0]
    tops = 1 if not rom["folder"] else sum("/" not in f["path"] for f in rom["files"])
    # RomM puts a time with a space in it behind the picture's address.
    cover = f"/assets/romm/resources/roms/{rom['platform'] + 1}/{rom['id']}/cover/%s.png?ts={rom['at'][:19].replace('T', ' ')}" if rom["id"] % 4 else ""
    out = dict.fromkeys(NOTHING) | {s + "_metadata": {} for s in SOURCES} | {
        "id": rom["id"], "platform_id": rom["platform"] + 1, "platform_slug": slug, "platform_fs_slug": folder, "platform_custom_name": "", "platform_display_name": name,
        "fs_name": rom["name"], "fs_name_no_tags": title, "fs_name_no_ext": stem, "fs_extension": "" if rom["folder"] else rom["name"].rpartition(".")[2], "fs_path": f"roms/{folder}",
        "fs_size_bytes": sum(f["size"] for f in rom["files"]), "full_path": f"roms/{folder}/{rom['name']}", "name": title, "name_sort_key": title.lower(), "alternative_names": [],
        "metadatum": {"rom_id": rom["id"], "genres": [], "franchises": [], "collections": [], "companies": [], "game_modes": [], "age_ratings": [], "player_count": "1", "first_release_date": None, "average_rating": None},
        "path_cover_small": cover and cover % "small", "path_cover_large": cover and cover % "big", "url_cover": "", "has_manual": False, "has_soundtrack": False, "url_manual": "",
        "is_identifying": False, "is_unidentified": True, "is_identified": False, "revision": "", "regions": ["World"], "languages": [], "tags": [],
        "crc_hash": "", "md5_hash": rom["files"][0]["md5"], "sha1_hash": "", "ra_hash": "", "has_simple_single_file": not rom["folder"], "has_nested_single_file": rom["folder"] and tops == 1, "has_multiple_files": tops > 1,
        "created_at": rom["at"], "updated_at": rom["at"], "missing_from_fs": rom["gone"], "has_notes": False,
        "rom_user": {"id": -1, "user_id": -1, "rom_id": -1, "created_at": rom["at"], "updated_at": rom["at"], "last_played": None, "is_main_sibling": False, "backlogged": False, "now_playing": False, "hidden": False,
                     "rating": 0, "difficulty": 0, "completion": 0, "status": None},
        "merged_screenshots": [], "merged_ra_metadata": {}, "files": [show_file(rom, f) for f in rom["files"]] if with_files else [], "sibling_roms": []}
    if is_new():
        out |= dict.fromkeys(NOTHING_NEW) | {s + "_metadata": {} for s in SOURCES_NEW} | {"is_easyrpg_game": False, "has_jsdos_bundle": False, "is_physical": False, "has_file_on_disk": not rom["gone"]}
        out["metadatum"] |= {"publishers": [], "developers": []}
        out["rom_user"]["pinned_media"] = None
    return out


def show_platforms():
    out = []
    for i, (slug, folder, name, _, _) in enumerate(PLATFORMS):
        mine = [r for r in roms.values() if r["platform"] == i]
        one = dict.fromkeys("sgdb_id moby_id launchbox_id ss_id ra_id hasheous_id tgdb_id flashpoint_id igdb_id igdb_slug moby_slug hltb_slug libretro_slug category generation family_name family_slug url url_logo".split()) | {
            "id": i + 1, "slug": slug, "fs_slug": folder, "rom_count": len(mine), "name": name, "custom_name": "", "firmware": [], "created_at": START.isoformat(), "updated_at": START.isoformat(),
            "fs_size_bytes": sum(f["size"] for r in mine for f in r["files"]), "is_unidentified": False, "is_identified": True, "missing_from_fs": False, "display_name": name, "firmware_count": 0}
        if is_new():
            one |= {"description": "", "first_release_year": None, "abbreviation": "", "alternative_names": []}
        out.append(one)
    return out


def picture(n, wide=132, high=176):
    """A plain cover in one of a few colours, as a PNG."""
    colour = [(214, 92, 78), (76, 201, 240), (240, 180, 60), (110, 180, 110), (150, 110, 200)][n % 5]
    light = bytes(min(255, c + 45) for c in colour)
    lines = b"".join(b"\0" + (light if (y // 22 + n) % 4 == 0 else bytes(colour)) * wide for y in range(high))
    part = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", wide, high, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress(lines)) + part(b"IEND", b"")


def change(name, value):
    if name in ("approve", "deny"):
        code = list(codes.values())[-1]["user_code"] if value == "last" and codes else value
        for c in codes.values():
            if c["user_code"] == code:
                c["state"] = name
    elif name == "add":
        add(0, value if value.endswith(".zip") else value + " (World).sfc", size=now.get("kilo", 4) * 1024)
    elif name == "gone":
        roms[int(value)] |= {"gone": True, "at": moment()}
    elif name == "delete":
        for f in roms.pop(int(value))["files"]:
            del files[f["id"]]
    elif name == "bad":
        add_bad()
    elif name == "forget":
        asked.clear()
    elif name == "scan":
        demo_sending.scan(sys.modules[__name__])
    elif name == "wipe":
        demo_saves.wipe()
    elif name in ("swap", "renew"):
        f = files[int(value)]
        f["other"] = f.get("other", 0) + 7
        if name == "renew":
            f["size"] += 1
            f["md5"] = md5(f)
            roms[f["rom"]]["at"] = moment()
    elif name == "grow":
        files[int(value)]["more"] = 1
    elif name == "big":
        add(6, "Enormous (World).chd", size=int(value) * 1000000)
    else:
        now[name] = value if name in ("version", "redirect", "at") else int(value)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def send(self, code, body, kind="application/json", more={}):
        body = body if isinstance(body, bytes) else body.encode() if isinstance(body, str) else json.dumps(body, ensure_ascii=False).encode()
        self.send_response(code)
        for k, v in {"Content-Type": kind, "Content-Length": len(body), **more}.items():
            self.send_header(k, str(v))
        self.end_headers()
        self.wfile.write(body)

    def answer(self):
        at = urlsplit(self.path)
        q = {k: v[-1] for k, v in parse_qs(at.query, keep_blank_values=True).items()}
        if self.command == "PUT" and 0 < now.get("early", 0) < int(self.headers.get("Content-Length") or 0):
            # As nginx does it: it says no at once, and reads no further.
            self.send(413, "<html>413 Request Entity Too Large</html>", "text/html")
            time.sleep(1)
            self.close_connection = True
            return None
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if at.path == "/_demo":
            for k, v in q.items():
                if k != "sent":
                    change(k, v)
            return self.send(200, {"now": now, "asked": asked, "tokens": len(tokens), "codes": [c["user_code"] for c in codes.values()]} | ({"saves": demo_saves.told()} if "saves" in q else {}) | ({"sent": demo_sending.told()} if "sent" in q else {}))
        if at.path == "/pair/device":
            code = re.sub("[^A-Z0-9]", "", q.get("user_code", ""))
            return self.send(200, f"<!doctype html><meta name='viewport' content='width=device-width'><title>Stand-in RomM</title><h1>Authorize device</h1><p>Code {code}</p><p><a href='/_demo?approve={code}'>Approve</a></p>", "text/html")
        asked.append({"method": self.command, "path": unquote(self.path), "host": self.headers.get("Host"), "token": "Authorization" in self.headers, "range": self.headers.get("Range")})
        if now.get("silent"):
            time.sleep(60)
            return None
        time.sleep(now.get("slow", 0))
        if now.get("redirect"):
            return self.send(302, b"", more={"Location": now["redirect"] + self.path})
        if now.get("nowhere"):
            return self.send(404, "404 page not found", "text/plain")
        if now.get("html"):
            return self.send(200, "<!doctype html><title>Sign in</title><h1>Sign in to go on</h1>", "text/html")
        if now.get("busy"):
            return self.send(429, {"detail": "Too many attempts. Try again later."})
        if now.get("huge") or now.get("broken"):
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(4_000_000_000 if now.get("huge") else 5000))
            self.end_headers()
            self.wfile.write(b'[{"id": 1, ')
            self.close_connection = True
            return None
        if not at.path.startswith(("/api/", "/assets/")):
            return self.send(200, "<!doctype html><title>RomM</title>", "text/html")
        self.query = parse_qs(at.query)
        return self.api(at.path, q, body)

    do_GET = do_POST = do_PUT = do_DELETE = do_PATCH = answer

    def api(self, path, q, body):
        if path == "/api/heartbeat" and self.command == "GET":
            return self.send(200, {"SYSTEM": {"VERSION": now["version"], "SHOW_SETUP_WIZARD": False}, "FILESYSTEM": {"FS_PLATFORMS": [p[1] for p in PLATFORMS]}})
        if path.startswith("/assets/romm/resources/") and self.command == "GET":
            m = re.fullmatch(r"/assets/romm/resources/roms/\d+/(\d+)/cover/(small|big)\.png", path)
            return self.send(200, picture(int(m[1])), "image/png") if m else self.send(404, "<h1>404</h1>", "text/html")
        if path == "/api/auth/device/init" and self.command == "POST":
            return self.pair(json.loads(body))
        if path == "/api/auth/device/token" and self.command == "POST":
            return self.poll(json.loads(body).get("device_code"))
        token = tokens.get((self.headers.get("Authorization") or "").removeprefix("Bearer "))
        if token is None or now.get("dead"):
            if self.command != "GET" and "Authorization" not in self.headers:
                return self.send(403, "CSRF token verification failed", "text/plain; charset=utf-8")
            return self.send(401, {"detail": "Not authenticated"}) if is_new() else self.send(403, {"detail": "Forbidden"})
        if is_new() and at_saves(path):
            if now.get("nosaves") or not {"assets.read", "assets.write"} <= set(token["scopes"]):
                return self.send(403, {"detail": "Forbidden"})
            demo_saves.answer(self, path, self.query, body, now, files, token["device"])
            return None
        if is_new() and demo_sending.is_mine(self.command, path):
            return demo_sending.answer(self, sys.modules[__name__], path, body, token["scopes"])
        if self.command == "DELETE":
            if path == f"/api/client-tokens/{token['id']}" and is_new():
                tokens.pop(self.headers["Authorization"].removeprefix("Bearer "))
                return self.send(200, None)
            return self.send(403, {"detail": "Forbidden"})
        needs = "platforms.read" if path == "/api/platforms" else "roms.read"
        if needs not in token["scopes"]:
            return self.send(403, {"detail": "Forbidden"})
        if path == "/api/platforms":
            return self.send(200, show_platforms())
        if path == "/api/roms/identifiers":
            return self.send(200, sorted(roms))
        if path == "/api/roms":
            return self.list(q)
        m = re.fullmatch(r"/api/roms/(\d+)/files/content/(.+)", path)
        if m and int(m[1]) in files and now.get("lost") and m[1] not in lost:
            lost.add(m[1])
            return self.send(404, {"detail": "Not Found"})
        if m and int(m[1]) in files:
            return self.file(files[int(m[1])])
        return self.send(404, {"detail": "Not Found"})

    def pair(self, wants):
        if not all(wants.get(k) for k in ("client_device_identifier", "name", "client", "requested_scopes")):
            return self.send(422, {"detail": "Field required"})
        c = {"user_code": "".join(secrets.choice("ABCDEFGHJKMNPQRSTUVWXYZ23456789") for _ in range(8)), "until": time.time() + now["expires"], "last": 0, "state": "", "scopes": wants["requested_scopes"], "device": {"id": hashlib.md5(wants["client_device_identifier"].encode()).hexdigest(), "name": wants["name"]}}
        secret = secrets.token_hex(32)
        codes[secret] = c
        return self.send(201, {"device_code": secret, "user_code": c["user_code"], "verification_path": "/pair/device", "verification_path_complete": "/pair/device?user_code=" + c["user_code"],
                               "expires_in": now["expires"], "interval": now["interval"]})

    def poll(self, secret):
        c = codes.get(secret)
        soon = c and time.time() - c["last"] < now["interval"]
        if c:
            c["last"] = time.time()
        problem = "expired_token" if c is None or time.time() > c["until"] else "access_denied" if c["state"] == "deny" else "" if c["state"] else "slow_down" if soon else "authorization_pending"
        if problem:
            return self.send(400, {"detail": problem})
        del codes[secret]
        token = "rmm_" + secrets.token_hex(32)
        tokens[token] = {"id": max((t["id"] for t in tokens.values()), default=0) + 1, "scopes": [s for s in demo_sending.allowed(sorted(c["scopes"]), now) if not (now.get("nosaves") and s.startswith("assets"))][:1 if now.get("fewer") else None], "device": c["device"]}
        out = {"access_token": token, "device_id": c["device"]["id"], "scopes": tokens[token]["scopes"], "expires_at": None}
        return self.send(200, out | ({"id": tokens[token]["id"]} if is_new() else {}))

    def list(self, q):
        limit, offset = int(q.get("limit", 50)), int(q.get("offset", 0))
        if limit > 1000 and is_new():
            return self.send(422, {"detail": "Input should be less than or equal to 1000"})
        after = q.get("updated_after", "")
        some = [r for r in roms.values() if r["at"] > after]
        some.sort(key=lambda r: r["id"] if q.get("order_by") == "id" else r["name"].lower())
        out = {"items": [show_rom(r, q.get("with_files") == "true") for r in some[offset:offset + limit]], "total": len(some), "limit": limit, "offset": offset, "char_index": {}, "rom_id_index": [r["id"] for r in some]}
        return self.send(200, out | ({} if is_new() else {"filter_values": {}}))

    def file(self, f):
        whole = f["size"] + f.get("more", 0)
        start, end = 0, whole
        m = re.fullmatch(r"bytes=(\d+)-(\d*)", self.headers.get("Range") or "")
        tag = f'"{f["id"]:x}-{whole:x}-{f.get("other", 0)}"'
        part = bool(m) and not now.get("norange") and self.headers.get("If-Range", tag) == tag
        if part:
            start, end = int(m[1]), min(end, int(m[2]) + 1 if m[2] else end)
            if start >= whole:
                return self.send(416, b"", more={"Content-Range": f"bytes */{whole}"})
        self.send_response(206 if part else 200)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Content-Length", str(end - start))
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("ETag", tag)
        self.send_header("Content-Disposition", "attachment; filename*=UTF-8''" + quote(f["path"].rpartition("/")[2]))
        if part:
            self.send_header("Content-Range", f"bytes {start}-{end - 1}/{whole}")
        self.end_headers()
        cut, hang, pace = now.pop("cut", 0), now.pop("hang", 0), now.get("pace", 0)
        stop = min(end, start + (cut or hang)) if cut or hang else end
        step = max(1, pace // 20) if pace else 1 << 20
        for at in range(start, stop, step):
            self.wfile.write(content(f, at, min(stop, at + step)))
            time.sleep(0.05 if pace else 0)
        if hang:
            time.sleep(60)
        self.close_connection = bool(cut or hang)
        return None


def main(args):
    port, count = 8940, 60
    while args:
        a = args.pop(0)
        if a == "--port":
            port = int(args.pop(0))
        elif a == "--games":
            count = int(args.pop(0))
        elif a == "--tied":
            threading.Thread(target=lambda: (sys.stdin.read(), os._exit(0)), daemon=True).start()
        elif "=" in a and not a.startswith("-"):
            now["later"] = now.get("later", []) + [a.split("=", 1)]
        else:
            sys.exit(__doc__)
    fill(count)
    for name, value in now.pop("later", []):
        change(name, value)
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    server.daemon_threads = True
    server.handle_error = lambda *_: None  # Uchii may hang up half way
    print(f"http://127.0.0.1:{server.server_port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


main(sys.argv[1:])
