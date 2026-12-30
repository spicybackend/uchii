"""The part of demo_romm.py that keeps saves: channels, snapshots and what is in them, as RomM 5.5 does it.

It answers like the real one, tried side by side with 5.5.2. What can be told to it, all through /_demo:
  lost=1        takes the next push and closes the connection instead of answering
  other=1       sends other bytes of the same length instead of a save or state
  short=1       sends only half of them
  odd=1         answers with snapshots that make no sense
  nosaves=1     the key may not do anything with saves
  hardcore=1    refuses as for a save from hardcore mode
  small=N       takes no more than N bytes
  wipe=1        deletes every channel
  saves=1       says what is there (the answer has it under "saves")
"""
import hashlib, io, json, re, time, uuid, zipfile
from datetime import datetime, timezone

channels, snaps, blobs, pins = {}, {}, {}, set()


def md5(data):
    return hashlib.md5(data).hexdigest()


def content_hash(data):
    if data[:4] != b"PK\3\4":
        return md5(data)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        return md5("\n".join(f"{n}:{md5(z.read(n))}" for n in sorted(z.namelist())).encode())


def moment():
    return datetime.now(timezone.utc).isoformat()


def keep(name, data, **more):
    n = max(blobs, default=0) + 1
    stem, _, end = name.rpartition(".")
    blobs[n] = {"id": n, "name": f"{stem} [{datetime.now(timezone.utc):%Y-%m-%d_%H-%M-%S-%f}"[:-3] + f"].{end}", "data": data, "hash": content_hash(data), "shot": None, **more}
    return n


def show_shot(n):
    return {"id": n, "download_path": f"/api/screenshots/{n}/content"} if n else None


def show(n):
    s = snaps.get(n)
    if s is None:
        return None
    b = blobs.get(s["save"])
    return {"id": s["id"], "digest": "sha256:0", "kind": s["kind"], "parent_snapshot_id": s["parent"], "channel_id": s["channel"], "author_user_id": 1, "device": {"id": s["device"], "name": s["by"], "client": "uchii", "is_own": True},
            "emulator": s["emulator"], "rom_id": 1, "rom_sha1": None, "save_target": None, "is_hardcore": False, "is_pinned": n in pins, "pin_count": int(n in pins), "is_public": False, "created_at": s["at"], "held_by": [],
            "save": b and {"id": b["id"], "file_name": b["name"], "file_size_bytes": len(b["data"]), "content_hash": b["hash"], "identity_hash": b["hash"], "shape": b["shape"], "format": b["format"], "emulator": s["emulator"], "emulator_version": None,
                           "core": b["core"], "core_version": b["version"], "download_path": "", "screenshot": None},
            "states": {c: {k: {"id": v, "file_name": blobs[v]["name"], "file_size_bytes": len(blobs[v]["data"]), "content_hash": blobs[v]["hash"], "emulator_version": None, "core_version": None, "download_path": "", "screenshot": show_shot(blobs[v]["shot"])}
                           for k, v in slots.items()} for c, slots in s["states"].items()}, "thumbnail": None}


def show_channel(c):
    return {"id": c["id"], "label": c["label"], "is_public": False, "is_hardcore": False, "is_own": c.get("own", True), "owner_username": "admin", "current_snapshot_id": c["current"], "rom_id": 1, "rom_file_id": c["file"], "created_at": c["at"], "updated_at": c["at"],
            "current": show(c["current"]), "snapshot_count": sum(s["channel"] == c["id"] for s in snaps.values())}


def form(body, kind):
    """`{ name: (file name, bytes) }` of a form with files."""
    edge = b"--" + re.search("boundary=(.+)", kind)[1].encode()
    out = {}
    for part in body.split(edge)[1:-1]:
        head, _, data = part.partition(b"\r\n\r\n")
        name = re.search(rb' name="([^"]*)"', head)[1].decode()
        file = re.search(rb'filename="([^"]*)"', head)
        out[name] = (file and file[1].decode(), data[:-2])
    return out


def digest(save, states):
    return blobs[save]["hash"] if save else None, {c: {k: blobs[v]["hash"] for k, v in s.items()} for c, s in states.items() if s}


def push(parts, device, now):
    m = json.loads(parts["manifest"][1])
    if now.get("hardcore"):
        return 409, {"hardcore_downgrade": True}
    c = channels.get(m["channel_id"])
    if c is None:
        return 404, {"detail": "Channel not found"}
    if any(len(d) > now.get("small", 1 << 30) for _, d in parts.values()):
        return 413, {"detail": "too large"}
    parent = snaps.get(m.get("expected_current_id"))
    if m.get("expected_current_id") and parent is None:
        return 404, {"detail": "Parent snapshot not found"}
    missing, save, states = [], None, {k: dict(v) for k, v in (parent["states"] if parent else {}).items()}

    def find(key, hash_, **more):
        for b in blobs.values():
            if b["hash"] == hash_:
                return b["id"]
        if key not in parts:
            missing.append(key)
            return None
        name, data = parts[key]
        if content_hash(data) != hash_:
            missing.append("wrong hash " + key)
            return None
        n = keep(name, data, **more)
        if key + ":screenshot" in parts:
            blobs[n]["shot"] = keep(*parts[key + ":screenshot"])
        return n

    if "save" not in m:
        save = parent and parent["save"]
    elif m["save"]:
        save = find("save", m["save"]["hash"], shape=m["save"]["shape"], format=m["save"]["format"], core=m.get("core"), version=m.get("core_version"))
    for core, slots in m.get("states", {}).items():
        states[core] = {k: find(f"state:{core}:{k}", h) for k, h in slots.items()}
    if missing:
        return 400, {"missing": missing}
    current = snaps.get(c["current"])
    if current and digest(current["save"], current["states"]) == digest(save, states):
        return 200, show(c["current"])
    n = max(snaps, default=0) + 1
    moved = c["current"] != m.get("expected_current_id")
    snaps[n] = {"id": n, "kind": "branch" if moved else "channel", "parent": m.get("expected_current_id"), "channel": c["id"], "device": device["id"], "by": device["name"], "emulator": m.get("emulator"), "save": save, "states": states, "at": now.get("at") or moment()}
    if moved:
        return 409, {"current": show(c["current"]), "branch": show(n), "reason": "moved"}
    c["current"] = n
    return 201, show(n)


def answer(h, path, q, body, now, files, device):
    """True when the path was one of these."""
    if not re.match(r"/api/(channels|snapshots|saves|states|screenshots)\b", path):
        return False
    if path == "/api/channels" and h.command == "GET":
        if any(int(n) not in files for n in q.get("rom_file_id", [])):
            h.send(404, {"detail": "ROM file not found"})
        elif now.get("odd"):
            h.send(200, [{"id": "x", "label": 3, "current": {"id": "<b>"}}])
        else:
            h.send(200, [show_channel(c) for c in channels.values() if str(c["file"]) in q.get("rom_file_id", [])])
    elif path == "/api/channels" and h.command == "POST":
        w = json.loads(body)
        c = {"id": str(uuid.uuid4()), "label": w["label"], "file": w["rom_file_id"], "current": None, "at": moment()}
        channels[c["id"]] = c
        h.send(201, show_channel(c))
    elif path == "/api/snapshots" and h.command == "POST":
        code, out = push(form(body, h.headers["Content-Type"]), device, now)
        if now.pop("lost", 0):
            h.close_connection = True
            return True
        h.send(code, out)
    elif (m := re.fullmatch(r"/api/snapshots/(\d+)", path)) and h.command == "PATCH":
        if int(m[1]) not in snaps:
            h.send(404, {"detail": "Snapshot not found"})
        else:
            (pins.add if json.loads(body)["is_pinned"] else pins.discard)(int(m[1]))
            h.send(200, show(int(m[1])))
    elif (m := re.fullmatch(r"/api/(saves|states|screenshots)/(\d+)/content", path)) and int(m[2]) in blobs:
        data = blobs[int(m[2])]["data"]
        if now.get("other"):
            data = bytes(b ^ 1 for b in data)
        if now.get("short"):
            data = data[:len(data) // 2]
        time.sleep(now.get("slowly", 0))
        h.send(200, data, "application/octet-stream")
    else:
        h.send(404, {"detail": "Not Found"})
    return True


def told():
    return {"channels": [show_channel(c) for c in channels.values()], "snapshots": [show(n) for n in snaps]}


def wipe():
    channels.clear()
    snaps.clear()
    blobs.clear()
    pins.clear()
