extends Node
class_name Updater
## Keeps Hunter Sim up to date from its GitHub Releases page.
## On the main menu it asks GitHub for the latest release; if that is newer than this copy it offers to update.
## Updating downloads the release zip into the save folder, then a small batch script waits for the game to close,
## unpacks the zip over the game folder and starts the game again. Saves (cash, gear, trophies, settings and the
## graphics mode) live in %APPDATA%\Godot\app_userdata\Hunter Sim and are never touched.
##
## On a Mac it only says that a new version is out and opens the download page: macOS makes the player approve
## a downloaded app by hand anyway, so swapping it behind their back would only leave one that won't open.
##
## The repository is the project setting hunter_sim/update_repo ("owner/name"). Tests can point it elsewhere with
## the command-line option  -- update_api=<url of a JSON file shaped like GitHub's releases/latest reply>.

signal changed

## idle, checking, current, available, downloading, installing, failed, off
var state := "idle"
var latest := ""             # the newest version, without the "v"
var notes := ""              # what's new (the release's description)
var page_url := ""           # the release's web page (for a manual download)
var asset_url := ""
var asset_name := ""
var asset_size := 0
var message := ""
var _http: HTTPRequest

static func repo() -> String: return str(ProjectSettings.get_setting("hunter_sim/update_repo", ""))
static func current() -> String: return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))

## Is version a newer than b? ("0.10.0" > "0.9.3"; a leading "v" is ignored)
static func newer(a: String, b: String) -> bool:
	var pa := a.trim_prefix("v").split("."); var pb := b.trim_prefix("v").split(".")
	for i in 3:
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y: return x > y
	return false

func _api_url() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("update_api="): return a.substr(11)
	if repo() == "": return ""
	return "https://api.github.com/repos/%s/releases/latest" % repo()

## Whether an update installs itself (Windows) or the button opens the download page (Mac).
static func installs() -> bool: return OS.get_name() == "Windows"
static func asset_suffix() -> String: return "-macos.zip" if OS.get_name() == "macOS" else "-windows.zip"

## Only an exported build looks for updates (the editor copy is the source).
func can_update() -> bool:
	if _api_url() == "" or not OS.get_name() in ["Windows", "macOS"]: return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("update_api="): return true
	return OS.has_feature("template") and not Game.testing

func _to(s: String, msg := "") -> void:
	state = s; message = msg; changed.emit()

const HEADERS := ["User-Agent: HunterSim-updater", "Accept: application/vnd.github+json"]

func check() -> void:
	if not can_update(): _to("off"); return
	if state in ["checking", "downloading", "installing"]: return
	_to("checking", "Checking for updates…")
	_http = HTTPRequest.new(); _http.timeout = 15.0; add_child(_http)
	_http.request_completed.connect(_on_checked, CONNECT_ONE_SHOT)
	if _http.request(_api_url(), HEADERS) != OK: _to("failed", "Couldn't check for updates (no internet?)")

func _on_checked(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free(); _http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_to("failed", "Couldn't check for updates (no internet?)" if result != HTTPRequest.RESULT_SUCCESS else "Couldn't check for updates (GitHub said %d)" % code); return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY: _to("failed", "Couldn't read the update information"); return
	latest = str(data.get("tag_name", "")).trim_prefix("v")
	notes = str(data.get("body", ""))
	page_url = str(data.get("html_url", ""))
	asset_url = ""
	for a in data.get("assets", []):
		if str(a.get("name", "")).ends_with(asset_suffix()):
			asset_url = str(a.browser_download_url); asset_name = str(a.name); asset_size = int(a.get("size", 0))
	if latest == "" or not newer(latest, current()): _to("current", "Up to date (v%s)" % current()); return
	if asset_url == "": _to("failed", "v%s is out, but its download isn't ready yet - try again in a few minutes" % latest); return
	_to("available", "Update available: v%s (you have v%s)" % [latest, current()])
	if OS.get_cmdline_user_args().has("update_now"): download()          # tests: install without a click

# ------------------------------------------------------------ download and install
func _update_dir() -> String: return ProjectSettings.globalize_path("user://update")

func download() -> void:
	if state != "available" or not installs(): return
	DirAccess.make_dir_recursive_absolute(_update_dir())
	var zip := _update_dir().path_join(asset_name)
	_http = HTTPRequest.new(); _http.timeout = 0.0; _http.download_chunk_size = 1 << 20
	_http.download_file = zip; add_child(_http)
	_http.request_completed.connect(_on_downloaded, CONNECT_ONE_SHOT)
	if _http.request(asset_url, ["User-Agent: HunterSim-updater"]) != OK: _to("failed", "Couldn't start the download"); return
	_to("downloading", "Downloading v%s…" % latest)

## 0..1 while downloading.
func progress() -> float:
	if state != "downloading" or _http == null or asset_size <= 0: return 0.0
	return clampf(float(_http.get_downloaded_bytes()) / asset_size, 0.0, 1.0)

func _process(_dt: float) -> void:
	if state == "downloading": changed.emit()

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	var zip := _update_dir().path_join(asset_name)
	_http.queue_free(); _http = null
	var size := FileAccess.get_size(zip) if FileAccess.file_exists(zip) else 0
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or (asset_size > 0 and size != asset_size):
		DirAccess.remove_absolute(zip)
		_to("failed", "The download didn't finish (%s). Try again, or get it from the Releases page." % ("got %d of %d MB" % [size >> 20, asset_size >> 20] if size > 0 else "no connection")); return
	_install(zip)

## Writes the installer script, starts it, and closes the game so the files can be replaced.
func _install(zip: String) -> void:
	var game_dir := OS.get_executable_path().get_base_dir().replace("/", "\\")
	var exe := OS.get_executable_path().get_file()
	var stage := _update_dir().path_join("stage").replace("/", "\\")
	var z := zip.replace("/", "\\")
	var pid := OS.get_process_id()
	var lines := PackedStringArray([
		"@echo off",
		"title Updating Hunter Sim",
		"echo Updating Hunter Sim to v%s - this takes a minute. Your hunter, money and gear are safe." % latest,
		":wait",
		"tasklist /FI \"PID eq %d\" 2>nul | find \"%d\" >nul && (timeout /t 1 /nobreak >nul & goto wait)" % [pid, pid],
		"rmdir /s /q \"%s\" 2>nul" % stage,
		"mkdir \"%s\"" % stage,
		"tar -xf \"%s\" -C \"%s\"" % [z, stage],
		"if errorlevel 1 goto fail",
		"set \"SRC=%s\"" % stage,
		"if not exist \"%s\\%s\" for /d %%%%D in (\"%s\\*\") do set \"SRC=%%%%D\"" % [stage, exe, stage],
		"robocopy \"%%SRC%%\" \"%s\" /E /R:5 /W:1 /NFL /NDL /NJH /NJS /NP >nul" % game_dir,
		"if errorlevel 8 goto fail",
		"rmdir /s /q \"%s\"" % stage,
		"del \"%s\"" % z,
		"start \"\" \"%s\\%s\"" % [game_dir, exe],
		"exit /b 0",
		":fail",
		"echo.",
		"echo The update could not be installed in %s" % game_dir,
		"echo Download it from %s instead and unzip it over the old one. Your progress is safe." % (page_url if page_url != "" else "the Hunter Sim Releases page"),
		"pause",
	])
	var bat := _update_dir().path_join("apply_update.bat")
	var f := FileAccess.open(bat, FileAccess.WRITE)
	if f == null: _to("failed", "Couldn't write the installer script"); return
	f.store_string("\r\n".join(lines) + "\r\n"); f.close()
	_to("installing", "Installing v%s - the game will close and start again…" % latest)
	await get_tree().create_timer(0.8).timeout
	if OS.create_process("cmd.exe", ["/c", bat.replace("/", "\\")], true) <= 0:
		_to("failed", "Couldn't start the installer"); return
	get_tree().quit()
