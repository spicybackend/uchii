class_name XboxArt
extends Web
## Asks Microsoft's store once where the pictures of an Xbox game are: what is
## installed has only small icons. ArtDownload then fetches them.

## The addresses of one more game are known.
signal known(game: Game)

const STORE := "https://displaycatalog.mp.microsoft.com/v7.0/products/lookup?alternateId=PackageFamilyName&value=%s&market=US&languages=en-us&fieldsTemplate=details"
const PICTURES := "https://store-images.s-microsoft.com/"
## The best one first, and the size to ask for.
const PARTS := {
	"cover": [["Poster", "BrandedKeyArt"], "?w=900&h=1350&q=90"],
	"hero": [["SuperHeroArt", "TitledHeroArt"], "?w=1920&h=1080&q=90"],
}

var _asked := {}


static func _file(g: Game) -> String:
	return "user://art/xbox/%s/addresses.json" % g.id


## Puts the addresses that are known on `g`.
static func dress(g: Game) -> void:
	var all := StoreFiles.json(_file(g))
	for part: String in PARTS:
		if StoreFiles.text(all, part).begins_with(PICTURES):
			g.art_urls[part] = all[part]


func fill(games: Array[Game]) -> void:
	for g in games:
		if g.store == "xbox" and Game.safe_id(g.id) and not _asked.has(g.id) and not SafeFile.is_there(_file(g)):
			_asked[g.id] = true
			ask(STORE % g.id, PackedStringArray(), _answered.bind(g))


func _answered(code: int, json: Variant, g: Game) -> void:
	if code not in [200, 404]:
		# Offline maybe: the next look for games asks again.
		_asked.erase(g.id)
		return
	SafeFile.write_text(_file(g), JSON.stringify(addresses(json)))
	dress(g)
	known.emit(g)


static func addresses(json: Variant) -> Dictionary:
	var out := {}
	var at: Variant = json
	for step: Variant in ["Products", 0, "LocalizedProperties", 0, "Images"]:
		if step is String:
			at = at.get(step) if at is Dictionary else null
		else:
			at = at[step] if at is Array and at.size() > step else null
	for part: String in PARTS:
		for kind: String in PARTS[part][0]:
			for i: Variant in at if at is Array else []:
				if not out.has(part) and i is Dictionary and StoreFiles.text(i, "ImagePurpose") == kind and ("https:" + StoreFiles.text(i, "Uri")).begins_with(PICTURES):
					out[part] = "https:" + i.Uri + PARTS[part][1]
	return out
