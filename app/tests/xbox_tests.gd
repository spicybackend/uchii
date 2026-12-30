extends RefCounted
## Checks for games of the Xbox app. All made up.

const PACKAGE := "Moss.QuailQuest_1.2.3.0_x64__8wekyb3d8bbwe"

var t: SceneTree
var base := OS.get_user_data_dir() + "/test-xbox"


func _init(runner: SceneTree) -> void:
	t = runner


func run() -> void:
	t.wipe(base)
	names()
	reading()
	starting()
	pictures()
	t.wipe(base)


func names() -> void:
	const SAID := "\r\nHKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\GamingServices\\PackageRepository\\Package\r\n    %s    REG_SZ    {A-1}#Moss\r\n    odd one    REG_SZ    x\r\n    Other_1_x64__a    REG_DWORD    0x1\r\n\r\n"
	t.eq(XboxLibrary.packages(SAID % PACKAGE), [PACKAGE], "the games on the list")
	t.eq(XboxLibrary.packages("ERROR: nothing there"), [], "no list")
	t.eq(XboxLibrary.family(PACKAGE), "Moss.QuailQuest_8wekyb3d8bbwe", "its name without the version, so its tile stays after an update")
	t.eq([XboxLibrary.family("Moss_1.0_x64__../up"), XboxLibrary.family("Moss"), XboxLibrary.family("a b_1_x64__c")], ["", "", ""], "nothing else gets through")
	t.eq(XboxLibrary.value("HKEY\r\n    PackageRootFolder    REG_SZ    C:\\Xbox Games\\Quail\\Content\r\n", "PackageRootFolder"), "C:\\Xbox Games\\Quail\\Content", "a folder with a space")


func manifest(title: String, app := '<Application Executable="q.exe" Id="Game">') -> String:
	return '<?xml version="1.0"?><Package><Properties><DisplayName>%s</DisplayName></Properties><Applications>%s</Applications></Package>' % [title, app]


func reading() -> void:
	t.put(base + "/a/AppxManifest.xml", manifest("Quail &amp; Friends"))
	var g := XboxLibrary.read(PACKAGE, base + "/a")
	t.eq([g.key(), g.title, g.xbox_app, g.folder, g.store_name(), g.starts_in(), g.by_heroic()], ["xbox:Moss.QuailQuest_8wekyb3d8bbwe", "Quail & Friends", "Game", base + "/a", "Xbox", "Xbox", false], "what is known of a game")
	t.eq(g.playtime_text(), "Not played here yet", "only Uchii counts its time")
	t.put(base + "/b/AppxManifest.xml", manifest("ms-resource:AppName"))
	t.eq(XboxLibrary.read(PACKAGE, base + "/b").title, "QuailQuest", "at worst the name of the package")
	t.put(base + "/b/MicrosoftGame.config", '<Game><ShellVisuals DefaultDisplayName="Quail Quest" /></Game>')
	t.eq(XboxLibrary.read(PACKAGE, base + "/b").title, "Quail Quest", "the name is in the game's own file")
	t.put(base + "/c/AppxManifest.xml", manifest("Hats", ""))
	t.put(base + "/d/AppxManifest.xml", manifest("Bad", '<Application Id="a b&amp;c">'))
	t.eq([XboxLibrary.read(PACKAGE, base + "/c"), XboxLibrary.read(PACKAGE, base + "/d"), XboxLibrary.read(PACKAGE, base + "/none")], [null, null, null], "add-ons, nonsense and what is gone")


func starting() -> void:
	var g := XboxLibrary.read(PACKAGE, base + "/a")
	t.eq(Launcher.link(g), "shell:AppsFolder\\Moss.QuailQuest_8wekyb3d8bbwe!Game", "how Windows starts it")
	g.xbox_app = "Game & calc"
	t.eq(Launcher.launch(g), 0, "nothing odd is started")


func pictures() -> void:
	const AT := "//store-images.s-microsoft.com/image/"
	var images := [{"ImagePurpose": "TitledHeroArt", "Uri": AT + "titled"}, {"ImagePurpose": "Poster", "Uri": AT + "poster"}, {"ImagePurpose": "SuperHeroArt", "Uri": AT + "wide"}, {"ImagePurpose": 7}, "odd"]
	var said := func(all: Array) -> Dictionary: return {"Products": [{"LocalizedProperties": [{"Images": all}]}]}
	var there := {"cover": "https:" + AT + "poster?w=900&h=1350&q=90", "hero": "https:" + AT + "wide?w=1920&h=1080&q=90"}
	t.eq(XboxArt.addresses(said.call(images)), there, "the best picture for each")
	t.eq(XboxArt.addresses(said.call([{"ImagePurpose": "Poster", "Uri": "//elsewhere.example/x"}])), {}, "only from Microsoft's own server")
	t.eq([XboxArt.addresses(null), XboxArt.addresses({"Products": []}), XboxArt.addresses({"Products": [{"LocalizedProperties": 7}]})], [{}, {}, {}], "an answer without any")
	var g := XboxLibrary.read(PACKAGE, base + "/a")
	t.eq(g.art_urls, {}, "nothing known yet")
	var a := XboxArt.new()
	a._answered(0, null, g)
	t.eq(FileAccess.file_exists(XboxArt._file(g)), false, "offline it is asked again later")
	a._answered(200, said.call(images), g)
	t.eq([g.art_urls, XboxLibrary.read(PACKAGE, base + "/a").art_urls], [there, there], "asked once, and known from then on")
	a.free()
	t.wipe(ProjectSettings.globalize_path("user://art/xbox"))
