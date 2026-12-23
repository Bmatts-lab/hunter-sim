extends RefCounted
class_name Season
## The time of year: early fall, the November rut, or late season with snow on the ground. Picked on the main menu and kept
## in the settings; in a multiplayer hunt everyone has the host's. Safety lessons are always in early fall.

const ORDER := ["fall", "rut", "winter"]
const DEFS := {
	"fall": {"name": "Early fall", "temp": 0.0, "snow": 0.0,
		"about": "Early fall: mild days. The elk are bugling, and the deer keep to their feed, water and bedding."},
	"rut": {"name": "November, the rut", "temp": -5.0, "snow": 0.0,
		"about": "The rut: bucks are on their feet all day looking for does. They tend scrapes, and come to grunts and rattling antlers."},
	"winter": {"name": "Late season, snow", "temp": -15.0, "snow": 0.9,
		"about": "Late season: snow on the ground. Tracks are easy to follow, and the deer feed through much of the day."},
}

static var host := ""            # a joined player: the season of the hunt he is in

static func id() -> String:
	if Game.lesson != "": return "fall"
	var s := host if host != "" else str(Game.settings.get("season", "fall"))
	return s if DEFS.has(s) else "fall"
static func def() -> Dictionary: return DEFS[id()]
static func rut() -> bool: return id() == "rut"
static func winter() -> bool: return id() == "winter"
