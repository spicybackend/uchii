class_name WeekStart
## The first day of the week where the player lives: 0 is Sunday, as in Godot.
## Neither Godot nor Windows says it, so this goes by the country in the
## language of the system. The lists are those of Unicode's CLDR; every other
## country starts on Monday.

const SUNDAY := "AG AS BD BR BS BT BW BZ CA CO DM DO ET GT GU HK HN ID IL IN IS JM JP KE KH KR LA MH MM MO MT MX MZ NI NP PA PE PH PK PR PT PY SA SG SV TH TT TW UM US VE VI WS YE ZA ZW"
const SATURDAY := "AF BH DJ DZ EG IQ IR JO KW LY OM QA SD SY"


static func here() -> int:
	return of(_locale())


## `locale`: such as "en_NZ.UTF-8" or "zh_Hans_HK".
static func of(locale: String) -> int:
	for part: String in locale.get_slice(".", 0).get_slice("@", 0).replace("-", "_").split("_").slice(1):
		if part.length() == 2:
			return 0 if part in SUNDAY.split(" ") else 6 if part in SATURDAY.split(" ") else 1
	return 1


## On Linux dates can follow another country than the words do.
static func _locale() -> String:
	for name: String in ["LC_ALL", "LC_TIME", "LANG"]:
		if OS.get_environment(name) != "":
			return OS.get_environment(name)
	return OS.get_locale()
