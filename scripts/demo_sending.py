"""The part of the stand-in for a RomM server that takes games, see demo_romm.py.

It behaves like RomM 5.5.2: a file comes in pieces of one size, gets its place
when all are there, and shows in the list only after a scan. The first file of a
game makes it; more files for it turn it into a folder of that name.

  norole=1          the player's account may not add games
  noscan=1          nor start a scan
  most=1000000      more bytes at once are refused, as nginx does
  lose=1            the next upload is put together, but the answer gets lost
  stopat=3          nothing answers from this piece on, once
  scan=1            somebody runs a scan, or the slow one ends
  slowscan=1        a scan goes on until scan=1, and no other can start
  blind=1           a scan finds nothing
  failend=2         so often a proxy answers instead when a file is complete
  other=1           the uploads that are open now belong to another user
"""
import json, re, uuid

uploads, waiting, received = {}, [], {}
RIGHTS = {"roms.write", "platforms.write", "tasks.run"}


def is_mine(command, path):
    return command != "GET" and (path.startswith("/api/roms/upload/") or path in ("/api/platforms", "/api/tasks/scan"))


def allowed(scopes, now):
    """What of the asked rights the player's account can give."""
    lost = RIGHTS if now.get("norole") else {"tasks.run"} if now.get("noscan") else set()
    return [s for s in scopes if s not in lost]


def scan(demo):
    demo.now.pop("scanning", 0)
    for platform, name, data in waiting:
        n = demo.add(platform, name, size=len(data))
        keep(demo, demo.roms[n]["files"][0], data)
    waiting.clear()


def keep(demo, f, data):
    f["data"] = data
    f["md5"] = demo.md5(f)
    received[f["path"]] = len(data)


def place(demo, job, data):
    if job["rom"] is None:
        waiting.append((job["platform"], job["name"], data))
        return
    rom = demo.roms[job["rom"]]
    if not rom["folder"]:
        rom |= {"folder": True, "name": rom["name"].rpartition(".")[0]}
    path = (job["folder"] + "/" if job["folder"] else "") + job["name"]
    f = {"id": max(demo.files) + 1, "rom": rom["id"], "path": path, "size": len(data), "category": "game"}
    demo.files[f["id"]] = f
    rom["files"].append(f)
    rom["at"] = demo.moment()
    keep(demo, f, data)


def answer(h, demo, path, body, scopes):
    now, method = demo.now, h.command
    needs = {"/api/platforms": "platforms.write", "/api/tasks/scan": "tasks.run"}.get(path, "roms.write")
    if needs not in scopes:
        return h.send(403, {"detail": "Forbidden"})
    if now.get("most") and len(body) > now["most"]:
        return h.send(413, "<html>413 Request Entity Too Large</html>", "text/html")
    if path == "/api/platforms":
        slug = json.loads(body)["fs_slug"]
        demo.PLATFORMS.append((slug, slug, slug, "bin", 0))
        return h.send(201, demo.show_platforms()[-1])
    if path == "/api/tasks/scan":
        if now.get("scanning"):
            return h.send(409, {"detail": "A scan is already running"})
        if now.get("slowscan"):
            now["scanning"] = 1
        elif not now.get("blind"):
            scan(demo)
        return h.send(202, {"task_id": str(uuid.uuid4()), "status": "queued"})
    if path == "/api/roms/upload/start":
        target = json.loads(body)
        platform, name = int(h.headers["x-upload-platform"]) - 1, target["filename"]
        rom = target.get("rom_id")
        if "/" in name or name.startswith("."):
            return h.send(400, {"detail": "Upload filename must be a plain file name, not a path"})
        if rom is not None and rom not in demo.roms:
            return h.send(404, {"detail": "Rom not found"})
        if rom is not None and any(f["path"].rpartition("/")[2] == name for f in demo.roms[rom]["files"]):
            return h.send(409, {"detail": f"File {name} already exists"})
        if rom is None and (any(r["platform"] == platform and r["name"] == name for r in demo.roms.values()) or any(w[:2] == (platform, name) for w in waiting)):
            return h.send(400, {"detail": f"File {name} already exists"})
        id_ = str(uuid.uuid4())
        uploads[id_] = {"platform": platform, "name": name, "rom": rom, "folder": target.get("folder", ""), "size": int(h.headers["x-upload-total-size"]), "of": int(h.headers["x-upload-total-chunks"]), "parts": {}}
        return h.send(201, {"upload_id": id_})
    if now.pop("other", 0):
        for u in uploads.values():
            u["other"] = True
    m = re.fullmatch(r"/api/roms/upload/([0-9a-f-]+)(/complete|/cancel)?", path)
    job = uploads.get(m[1]) if m else None
    if job and job.get("other"):
        return h.send(403, {"detail": "Forbidden"})
    if m and m[2] == "/complete" and now.get("failend"):
        now["failend"] -= 1
        return h.send(502, "<html>502 Bad Gateway</html>", "text/html")
    if job is None:
        return h.send(204, b"") if m and m[2] == "/cancel" else h.send(404, {"detail": "Upload session not found or expired"})
    if method == "PUT":
        n = int(h.headers["x-chunk-index"])
        if now.get("stopat") == n:
            del now["stopat"]
            h.close_connection = True
            return None
        size = -(-job["size"] // job["of"])
        if n >= job["of"] or len(body) != (size if n < job["of"] - 1 else job["size"] - size * (job["of"] - 1)):
            return h.send(400, {"detail": "Wrong piece"})
        job["parts"][n] = body
        return h.send(200, {"received": len(job["parts"]), "total": job["of"]})
    del uploads[m[1]]
    if m[2] == "/cancel":
        return h.send(204, b"")
    if len(job["parts"]) != job["of"]:
        uploads[m[1]] = job
        return h.send(400, {"detail": "Missing chunks"})
    place(demo, job, b"".join(job["parts"][i] for i in range(job["of"])))
    if now.pop("lose", 0):
        h.close_connection = True
        return None
    return h.send(201, b"")


def told():
    return {"open": len(uploads), "waiting": [w[1] for w in waiting], "received": received}
