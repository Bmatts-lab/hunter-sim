extends RefCounted
class_name Goals
## Things to work toward: a list of goals in three groups, counted from the hunter's own log, journal and lessons (so what
## was already done counts too). Each pays a little once, and enough of them earn a better title.

const PAY := [60, 160, 400]
const GROUPS := ["First season", "Seasoned", "Old hand"]
const RANKS := [[0, "New hunter"], [4, "Hunter"], [11, "Seasoned hunter"], [20, "Old hand"], [30, "Master hunter"]]
## id, group, name, what to do, how many (0: as many as there are kinds of animals)
const LIST := [
	["first", 0, "First harvest", "Harvest any animal.", 1],
	["clean", 0, "One good shot", "Harvest an animal with a single shot through the vitals.", 1],
	["sign", 0, "Reading the woods", "Read tracks, blood, rubs or scrapes 10 times.", 10],
	["shoot", 0, "Shoot or don't shoot", "Get every scene right in that safety lesson.", 1],
	["group", 0, "Sighted in", "Three shots within 2 inches of each other on the 100 paper at the range.", 1],
	["photo5", 0, "Watching", "Photograph 5 kinds of animals alive.", 5],
	["turkey", 0, "Turkey dinner", "Harvest a wild turkey.", 1],
	["sit", 0, "Patience", "Harvest an animal from a blind, a tree stand or a tower.", 1],
	["deer3", 1, "Three deer", "Harvest a black-tailed, a mule and a white-tailed deer.", 3],
	["elk", 1, "Big country", "Harvest an elk.", 1],
	["bear", 1, "Bear country", "Harvest a bear.", 1],
	["moose", 1, "North woods giant", "Harvest a moose.", 1],
	["bow", 1, "Close enough", "Harvest an animal with a bow or crossbow.", 1],
	["called", 1, "Talked in", "Harvest an animal that came to your call or decoy.", 1],
	["rut", 1, "November", "Harvest a buck with 8 points or more in the rut.", 1],
	["snow", 1, "Cold hands", "Harvest an animal in the snow season.", 1],
	["trail", 1, "Stayed on the trail", "Find an animal that ran 100 yards or more after your shot.", 1],
	["cam", 1, "Caught on camera", "Get a buck with 8 points or more on a trail camera.", 1],
	["team", 1, "Good team", "Harvest an animal with a partner along.", 1],
	["give", 1, "Good neighbor", "Give the meat of an animal to a food pantry.", 1],
	["wall", 1, "On the wall", "Have the taxidermist mount an animal for the trophy room.", 1],
	["far", 2, "Long shot", "A clean one-shot harvest from 300 yards or more.", 1],
	["old", 2, "The old one", "Harvest a buck of 5 years or older.", 1],
	["points12", 2, "Heavy antlers", "Harvest a buck or bull with 12 points or more.", 1],
	["ram", 2, "High country", "Harvest a bighorn ram.", 1],
	["recurve", 2, "Stick and string", "Harvest a deer or elk with the recurve bow.", 1],
	["smoke", 2, "One shot, make it count", "Harvest an elk, moose or bear with the muzzleloader.", 1],
	["streak", 2, "Ten for ten", "Ten harvests in a row, each with one clean shot.", 10],
	["all", 2, "Every kind", "Harvest every kind of animal in the game.", 0],
	["photos", 2, "Full journal", "Photograph every kind of animal alive.", 0],
	["meals", 2, "A thousand meals", "Give meat for 1,000 meals to the food pantry.", 1000],
	["wall12", 2, "A full wall", "Have 12 animals mounted.", 12],
	["lessons", 2, "Safe hunter", "Get everything right in all five safety lessons.", 5],
]

static func kinds() -> Array:
	var out := []
	for rid in Reserve.ORDER:
		for k in Reserve.DEFS[rid].species:
			var n: String = AnimalManager.SPECIES[k].name
			if not n in out: out.append(n)
	return out

static func need(g: Array) -> int: return int(g[4]) if int(g[4]) > 0 else kinds().size()

static func _base(h: Dictionary) -> String:
	for k in AnimalManager.SPECIES: if AnimalManager.SPECIES[k].name == h.species: return AnimalManager.SPECIES[k].base
	return ""
static func _clean(h: Dictionary) -> bool: return bool(h.get("clean", false))
## Fined harvests (young animals, a sow with cubs) count for nothing.
static func _log() -> Array: return Game.profile.harvests.filter(func(h): return int(h.pay) >= 0)
static func counted(what: String) -> int: return int(Game.profile.get("counts", {}).get(what, 0))

## Something worth counting happened (a track was read, a buck walked past a camera).
static func note(what: String, n := 1) -> void:
	if not Game.profile.has("counts"): Game.profile.counts = {}
	Game.profile.counts[what] = counted(what) + n

static func _different(l: Array, key: String) -> int:
	var got := {}
	for x in l: got[x[key]] = true
	return got.size()

static func have(id: String) -> int:
	var hs := _log()
	match id:
		"first": return mini(hs.size(), 1)
		"clean": return int(hs.any(_clean))
		"sign", "meals": return counted(id)
		"shoot":
			var l: Dictionary = Game.profile.get("lessons", {}).get("shoot", {})
			return int(not l.is_empty() and int(l.right) == int(l.of))
		"group": return mini(counted("group"), 1)
		"photo5", "photos": return _different(Game.sightings(), "species")
		"ram": return int(hs.any(func(h): return _base(h) == "bighorn" and str(h.sex) == "Ram"))
		"turkey", "elk", "bear", "moose": return int(hs.any(func(h): return _base(h) == id))
		"sit": return int(hs.any(func(h): return str(h.get("from", "")) != ""))
		"deer3": return _different(hs.filter(func(h): return _base(h) == "deer"), "species")
		"bow": return int(hs.any(func(h): return str(h.get("weapon", "")) in ["bow_compound", "bow_recurve", "xbow"]))
		"called": return int(hs.any(func(h): return bool(h.get("called", false))))
		"rut": return int(hs.any(func(h): return str(h.get("season", "")) == "rut" and int(h.get("points", 0)) >= 8 and _base(h) == "deer"))
		"snow": return int(hs.any(func(h): return str(h.get("season", "")) == "winter"))
		"trail": return int(hs.any(func(h): return float(h.get("tracked", 0.0)) >= 91.0))
		"cam": return mini(counted("cam_buck"), 1)
		"team": return int(hs.any(func(h): return bool(h.get("team", false))))
		"give": return int(hs.any(func(h): return float(h.get("gave", 0.0)) > 0.0))
		"far": return int(hs.any(func(h): return _clean(h) and float(h.distance) >= 274.0))
		"old": return int(hs.any(func(h): return float(h.get("years", 0.0)) >= 5.0 and str(h.sex) == "Buck"))
		"points12": return int(hs.any(func(h): return int(h.get("points", 0)) >= 12))
		"recurve": return int(hs.any(func(h): return str(h.get("weapon", "")) == "bow_recurve" and _base(h) in AnimalManager.HOOFED))
		"smoke": return int(hs.any(func(h): return str(h.get("weapon", "")) == "muzzle50" and _base(h) in ["elk", "bear", "moose"]))
		"streak":
			var best := 0; var run := 0
			for h in hs:
				run = run + 1 if _clean(h) else 0
				best = maxi(best, run)
			return best
		"wall", "wall12": return TrophyRoom.made()
		"all": return _different(hs, "species")
		"lessons":
			var n := 0; var ls: Dictionary = Game.profile.get("lessons", {})
			for l in LessonBook.LIST: if ls.has(l.id) and int(ls[l.id].right) == int(ls[l.id].of): n += 1
			return n
	return 0

static func done(id: String) -> bool: return Game.profile.get("goals", {}).has(id)
static func count() -> int: return Game.profile.get("goals", {}).size()
static func rank() -> String:
	var name := ""
	for r in RANKS: if count() >= int(r[0]): name = r[1]
	return name
## [how many goals the next title takes, its name], or [] at the top.
static func next_rank() -> Array:
	for r in RANKS: if count() < int(r[0]): return r
	return []

## Marks goals that have been reached since the last look, and pays for them. Returns what to tell the hunter ("" for nothing).
## The first look at an older hunter's log only marks them: that work was paid for long ago.
static func check() -> String:
	var first: bool = not Game.profile.has("goals")
	if first: Game.profile.goals = {}
	var was := rank(); var got := []; var pay := 0
	for g in LIST:
		if done(g[0]) or have(g[0]) < need(g): continue
		Game.profile.goals[g[0]] = Time.get_unix_time_from_system(); got.append(g[2])
		if not first: pay += int(PAY[g[1]])
	if got.is_empty(): return ""
	Game.profile.cash = int(Game.profile.cash) + pay; Game.save_profile()
	if first: return "New: goals, at the lodge. You have already reached %d of %d, which makes you: %s." % [got.size(), LIST.size(), rank()]
	return "Goal reached: %s  ·  +$%d%s" % [", ".join(got), pay, "" if rank() == was else "\nYour new title: %s" % rank()]
