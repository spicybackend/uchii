class_name SaveJudge
## What to do about a save that is here and on the server. No clock is asked:
## what counts is whether each side is still what it was when they were last the
## same. The table is in docs/romm-plan.md.

enum { NOTHING, SAME, SEND, FETCH, ASK }


## `here`, `was` and `there` are `[save, state]`, each "" for none. `was` is
## what was here at the last time, or empty before the first, and `moved` says
## that the server has another snapshot since. `there` is empty when it has
## none.
static func judge(here: Array, was: Array, there: Array, moved: bool) -> int:
	var is_none := here == ["", ""]
	if there.is_empty():
		# Deleted there, or not there yet. One that was deleted stays here, and
		# only something new goes there again.
		return NOTHING if is_none or here == was else SEND
	if are_same(here, there):
		return SAME
	if is_none:
		return FETCH
	if not moved and here == was:
		return NOTHING
	# One of them is the other and a state more, so nothing could be lost.
	if same(here[0], there[0]) and here[1] == "":
		return FETCH if moved or was.is_empty() else NOTHING
	if same(here[0], there[0]) and there[1] == "":
		return SEND
	if was.is_empty():
		return ASK
	if not moved:
		return SEND
	if here != was:
		return ASK
	# It would have to take our save away without giving another.
	return FETCH if there[0] != "" or here[0] == "" else ASK


## A zip from the server only knows the first part of the word for its save.
static func same(a: String, b: String) -> bool:
	return a == b or (a != "" and b != "" and a.left(SaveUnit.SHORT) == b.left(SaveUnit.SHORT))


static func are_same(a: Array, b: Array) -> bool:
	return same(a[0], b[0]) and a[1] == b[1]
