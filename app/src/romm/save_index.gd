class_name SaveIndex
extends RefCounted
## Which game on the server each game here is, and which games here share a
## name. Asked for every game in a row, so it is worked out once and kept until
## one of the lists is another.

var _romm: RommLibrary
var _local := []
var _is_here := {}
## `{ key of a game here: lowest number there }`
var _numbers := {}
## `{ system and name of the save: { file name: true } }`
var _names := {}


func _init(romm: RommLibrary) -> void:
	_romm = romm


func _fresh() -> void:
	if is_same(_local, _romm.local()) and is_same(_is_here, _romm.all_here()):
		return
	_local = _romm.local()
	_is_here = _romm.all_here()
	_numbers.clear()
	_names.clear()
	for n: int in _is_here:
		_numbers[_is_here[n]] = mini(n, _numbers.get(_is_here[n], n))
	for one: Array in _local:
		_names.get_or_add(one[0] + "/" + SaveUnit.stem(one[1]), {})[String(one[1]).get_file()] = true


## The same game on the server as `g`, or null. If it is there twice, every
## device has to come to the same one.
func twin(g: Game) -> RommGame:
	_fresh()
	return _romm.numbered(_numbers[g.key()]) if _numbers.has(g.key()) else null


## Another file here has the same name but for its ending, so both would use
## one save.
func shares_name(g: Game) -> bool:
	_fresh()
	return _names.get(SaveNotes.id_of(g), {}).size() > 1
