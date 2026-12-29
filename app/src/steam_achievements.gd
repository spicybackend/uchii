class_name SteamAchievements
## What Steam itself noted about achievements on this computer. No key and no
## network needed. Steam keeps the total, and a dozen each of the newest
## unlocked and of those still open.


## Unlocked and total by app id.
static func counts(user: String) -> Dictionary:
	var out := {}
	var j: Variant = _json(user + "/config/librarycache/achievement_progress.json")
	for one: Variant in j.get("mapCache", []) if j is Dictionary and j.get("mapCache") is Array else []:
		if one is Array and one.size() == 2 and one[1] is Dictionary and int(one[1].get("total", 0)) > 0:
			out[str(int(one[0]))] = Vector2i(int(one[1].get("unlocked", 0)), int(one[1].total))
	return out


## `{ done, total, list: [{ name, about, icon, got, share }] }`, unlocked ones
## first, then the ones most players have.
static func of(user: String, id: String) -> Dictionary:
	var out := {"done": 0, "total": 0, "list": []}
	var j: Variant = _json("%s/config/librarycache/%s.json" % [user, id])
	for part: Variant in j if j is Array else []:
		if not (part is Array and part.size() == 2 and part[0] is String and part[0] == "achievements" and part[1] is Dictionary):
			continue
		var data: Variant = part[1].get("data")
		if not data is Dictionary:
			continue
		out.done = int(data.get("nAchieved", 0))
		out.total = int(data.get("nTotal", 0))
		var seen := {}
		for key: String in ["vecHighlight", "vecAchievedHidden", "vecUnachieved"]:
			for a: Variant in data.get(key, []) if data.get(key) is Array else []:
				if a is Dictionary and not seen.has(a.get("strID")):
					seen[a.get("strID")] = true
					out.list.append({
						"name": str(a.get("strName", "")), "about": str(a.get("strDescription", "")), "icon": str(a.get("strImage", "")),
						"got": int(a.get("rtUnlocked", 0)) if a.get("bAchieved") == true else 0, "share": float(a.get("flAchieved", 0.0)),
					})
	out.list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.got > b.got if a.got != b.got else a.share > b.share)
	return out


static func _json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null
