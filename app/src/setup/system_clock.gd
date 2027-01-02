class_name SystemClock
## Whether the system shows the time as 19:30 instead of 7:30 pm.
##
## Linux has no switch for it that every desktop uses, only the country that
## dates and times follow. So this goes by the country, as WeekStart does.

## Where the day has 24 hours on the clock. Only those on which both lists agree:
## Unicode's CLDR (timeData in supplementalData.xml) and the C library of Linux
## (t_fmt in its locales), looked up in January 2027. They differ for New Zealand,
## Australia and much of Latin America, for example. In Great Britain and North
## Macedonia they only do for a smaller language.
const DAY_OF_24 := "AC AD AF AI AO AR AT AW AX AZ BA BE BF BG BI BJ BL BQ BR BW BY BZ CC CD CF CG CH CI CK CL CM CN CP CV CW CX CZ DE DG DK EA EE ES FI FK FO FR GA GB GE GF GG GI GL GN GP GQ GS GW HR HT HU IC ID IE IL IM IO IR IS IT JE JP KG KM KZ LA LI LK LT LU LV MA MC MD ME MF MG MK ML MN MQ MS MT MU MV MZ NC NE NF NL NO NR NU PF PL PM PN PT PY RE RO RS RU RW SC SE SH SI SJ SK SM SN SR ST SX TA TF TG TH TJ TL TM TR UA UG UY UZ VA VN WF XK YT ZA ZM ZW"
## Canada writes it in two ways.
const DAY_OF_24_TOO: Array[String] = ["fr_CA"]
const CONF := "/etc/locale.conf"
const ASKED := -2
const KEY := "HKCU\\Control Panel\\International"

## What Windows said, and the worker that asks it.
static var _said := ""
static var _task := -1


## What the system uses; false when it does not say.
static func is_24() -> bool:
	if not WindowsEmulators.is_here():
		return by_country(_locales())
	ask()
	if _task != ASKED:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = ASKED
	return by_windows(_said)


## On Windows a program has to be asked. Called early, nobody waits for it.
static func ask() -> void:
	if WindowsEmulators.is_here() and _task == -1:
		_task = WorkerThreadPool.add_task(func() -> void:
			var out := []
			if OS.execute("reg", ["query", KEY], out) == 0:
				_said = "".join(out))


## The first one that names a country decides. "C" names none.
static func by_country(locales: Array[String]) -> bool:
	for locale in locales:
		var parts := locale.get_slice(".", 0).get_slice("@", 0).replace("-", "_").split("_")
		for part in parts.slice(1):
			if part.length() == 2:
				return part in DAY_OF_24.split(" ") or parts[0] + "_" + part in DAY_OF_24_TOO
	return false


## In the order the C library goes by. In Game Mode a session can have none, then
## that of the system counts.
static func _locales(conf := CONF) -> Array[String]:
	var out: Array[String] = []
	for name: String in ["LC_ALL", "LC_TIME", "LANG"]:
		out.append(OS.get_environment(name))
	var f := FileAccess.open(conf, FileAccess.READ) if FileAccess.file_exists(conf) else null
	var has := {}
	while f and not f.eof_reached():
		var line := f.get_line().strip_edges()
		has[line.get_slice("=", 0)] = line.get_slice("=", 1).replace("\"", "").replace("'", "")
	for name: String in ["LC_TIME", "LANG"]:
		out.append(has.get(name, ""))
	return out


## `said`: the lines of `reg query`, such as "    sShortTime    REG_SZ    HH:mm".
## That is what the clock of Windows shows; `iTime` is from before it.
static func by_windows(said: String) -> bool:
	var has := {}
	for m in RegEx.create_from_string("(?m)^\\s*(\\w+)\\s+REG_SZ[ \\t]+(.*?)\\s*$").search_all(said):
		has[m.get_string(1)] = m.get_string(2)
	var form := RegEx.create_from_string("'[^']*'").sub(has.get("sShortTime", ""), "", true)
	return form.contains("H") if form.containsn("h") else has.get("iTime") == "1"
