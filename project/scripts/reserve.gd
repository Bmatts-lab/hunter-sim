extends RefCounted
class_name Reserve
## Layout of the hunting reserves: rivers, lakes, coast, trails, lodge, camps, towers, place names,
## wildlife and look. Shared by the terrain builder (tools/) and the running game.
## Call Reserve.select(id) before using anything else; every function then answers for that reserve.

const SIZE := 2048.0
const ORDER := ["cascade", "granite", "northwoods", "prairie"]
const DEFS := {
	"cascade": {
		"name": "Cascade Valley", "region": "Pacific Northwest coast",
		"blurb": "Rain-fed fir and cedar timber running down to the sea. River meadows, two lakes and a long driftwood shore.",
		"seed": 7331, "sea": true, "creek": true,
		"river": [170.0, 0.0028, 0.6, 55.0, 0.0097, 2.0], "river_from": -99999.0, "river_name": "Cascade River",
		"relief": [34.0, 75.0, 60.0, 120.0], "ridge_pow": 2.0, "snowline": 9999.0, "treeline": 150.0, "forest": 0.0,
		"lakes": [
			{"name": "Mirror Lake", "z": -350.0, "on_river": true, "rx": 150.0, "rz": 115.0},
			{"name": "Heron Lake", "x": 540.0, "z": 380.0, "rx": 125.0, "rz": 105.0},
			{"name": "Alder Pond", "x": -420.0, "z": -520.0, "rx": 60.0, "rz": 50.0}],
		"places": [["Saltwater Bay", -930.0, 60.0, false], ["Otter Creek", -480.0, 322.0, false], ["East Ridge Lookout", 820.0, 150.0, false],
			["Driftwood Point", -730.0, -660.0, false], ["Cascade River", 0.0, 700.0, true]],
		"species": {"deer": 58, "elk": 18, "bear": 5, "turkey": 14},
		"grass": {"base": Color(0.07, 0.10, 0.035), "tip": Color(0.36, 0.42, 0.17), "dry": Color(0.52, 0.46, 0.26), "dry_amount": 0.18},
		"tint": {"meadow": Color(0.92, 1.0, 0.82), "meadow2": Color(1.0, 0.98, 0.8), "forest": Color(0.8, 0.76, 0.7), "wet": Color(0.7, 0.68, 0.62)},
		"air": {"fog": 1.0, "haze": Color(0.62, 0.7, 0.78), "clouds": 0.5, "temp": 9.0},
	},
	"granite": {
		"name": "Granite Peaks", "region": "Rocky Mountain high country",
		"blurb": "A glacier-cut basin under snow-capped summits. Golden parks, a cold blue lake and steep timbered benches. Long shots, big elk, bighorn on the slopes and pronghorn in the open.",
		"seed": 4127, "sea": false, "creek": false,
		"river": [120.0, 0.0035, 1.2, 40.0, 0.011, 0.4], "river_from": -300.0, "river_name": "Stone Creek",
		"relief": [44.0, 95.0, 175.0, 290.0], "rim": [430.0, 1080.0], "valley_w": 1.7, "dry_ground": 1.0, "ridge_pow": 2.4, "snowline": 228.0, "treeline": 165.0, "forest": -0.12,
		"lakes": [
			{"name": "Sapphire Lake", "z": -300.0, "on_river": true, "rx": 190.0, "rz": 140.0},
			{"name": "Marmot Tarn", "x": -520.0, "z": 250.0, "rx": 58.0, "rz": 48.0},
			{"name": "Eagle Tarn", "x": 540.0, "z": 520.0, "rx": 66.0, "rz": 52.0}],
		"places": [["Granite Lookout", 760.0, -180.0, false], ["The Cirque", -40.0, -720.0, false], ["Elk Parks", -330.0, 640.0, false], ["Stone Creek", 0.0, 660.0, true]],
		"species": {"mule": 42, "rm_elk": 20, "grizzly": 3, "bear": 3, "bighorn": 10, "pronghorn": 12},
		"grass": {"base": Color(0.10, 0.10, 0.04), "tip": Color(0.50, 0.46, 0.20), "dry": Color(0.66, 0.55, 0.28), "dry_amount": 0.5},
		"tint": {"meadow": Color(1.0, 0.95, 0.68), "meadow2": Color(1.0, 0.88, 0.6), "forest": Color(0.84, 0.8, 0.72), "wet": Color(0.74, 0.72, 0.66)},
		"air": {"fog": 0.45, "haze": Color(0.6, 0.72, 0.88), "clouds": 0.3, "temp": 4.0},
	},
	"northwoods": {
		"name": "Loon Lake Lowlands", "region": "Northwoods lake country",
		"blurb": "Flat spruce country stitched with lakes, beaver ponds and open sedge bogs. Whitetails slip along every shoreline, and moose wade in the bogs.",
		"seed": 9052, "sea": false, "creek": false,
		"river": [260.0, 0.0021, 2.0, 90.0, 0.0063, 0.5], "river_from": -99999.0, "river_name": "Blackwater River",
		"relief": [8.0, 17.0, 11.0, 42.0], "valley_w": 1.2, "valley_pow": 0.42, "dry_ground": 0.85, "ridge_pow": 2.0, "snowline": 9999.0, "treeline": 900.0, "forest": 0.05,
		"lakes": [
			{"name": "Loon Lake", "x": -390.0, "z": -250.0, "rx": 230.0, "rz": 170.0},
			{"name": "Pike Lake", "x": 470.0, "z": 300.0, "rx": 150.0, "rz": 120.0},
			{"name": "Beaver Pond", "z": 420.0, "on_river": true, "rx": 70.0, "rz": 55.0},
			{"name": "Moose Bog", "x": 500.0, "z": -520.0, "rx": 82.0, "rz": 60.0},
			{"name": "Little Loon", "x": -560.0, "z": 500.0, "rx": 78.0, "rz": 62.0},
			{"name": "Cranberry Pond", "x": -130.0, "z": -660.0, "rx": 58.0, "rz": 44.0}],
		"places": [["Sedge Flats", -200.0, 180.0, false], ["Spruce Island", 700.0, -80.0, false], ["Blackwater River", 0.0, 720.0, true]],
		"species": {"whitetail": 62, "bear": 7, "rm_elk": 8, "turkey": 18, "moose": 6},
		"grass": {"base": Color(0.09, 0.09, 0.035), "tip": Color(0.44, 0.42, 0.18), "dry": Color(0.62, 0.5, 0.25), "dry_amount": 0.36},
		"tint": {"meadow": Color(0.98, 0.98, 0.74), "meadow2": Color(1.0, 0.9, 0.66), "forest": Color(0.8, 0.77, 0.7), "wet": Color(0.66, 0.64, 0.58)},
		"air": {"fog": 0.8, "haze": Color(0.66, 0.72, 0.78), "clouds": 0.6, "temp": 6.0},
	},
	"prairie": {
		"name": "Coyote Creek", "region": "High plains ranch country · night",
		"blurb": "Rolling shortgrass prairie, a winding creek, stock ponds and pine draws. Always night: call in coyotes, foxes, bobcats and raccoons.",
		"seed": 6619, "sea": false, "creek": false, "night": true,
		"river": [140.0, 0.0025, 0.3, 50.0, 0.008, 1.1], "river_from": -99999.0, "river_name": "Coyote Creek",
		"relief": [10.0, 24.0, 16.0, 46.0], "valley_w": 1.4, "valley_pow": 0.6, "dry_ground": 1.0, "ridge_pow": 2.0, "snowline": 9999.0, "treeline": 900.0, "forest": -0.42,
		"lakes": [
			{"name": "Windmill Tank", "x": 420.0, "z": -300.0, "rx": 46.0, "rz": 36.0},
			{"name": "Cattle Pond", "x": -480.0, "z": 350.0, "rx": 56.0, "rz": 42.0},
			{"name": "Mud Hole", "x": -300.0, "z": -560.0, "rx": 32.0, "rz": 26.0}],
		"places": [["Badger Draw", 520.0, 180.0, false], ["Sage Flat", -560.0, -120.0, false], ["Coyote Creek", 0.0, 700.0, true]],
		"species": {"coyote": 18, "fox": 14, "raccoon": 16, "bobcat": 8},
		"grass": {"base": Color(0.12, 0.10, 0.05), "tip": Color(0.62, 0.55, 0.30), "dry": Color(0.72, 0.62, 0.36), "dry_amount": 0.65},
		"tint": {"meadow": Color(1.0, 0.92, 0.66), "meadow2": Color(1.0, 0.86, 0.6), "forest": Color(0.86, 0.8, 0.7), "wet": Color(0.74, 0.7, 0.62)},
		"air": {"fog": 0.5, "haze": Color(0.55, 0.6, 0.7), "clouds": 0.35, "temp": 2.0},
	},
}

## Maps hunted at night only: the clock runs from dusk to just before dawn, then goes back to dusk.
const NIGHT_START := 19.75
const NIGHT_END := 5.25
static func night_only() -> bool: return bool(cfg.get("night", false))

static var id := "cascade"
static var cfg: Dictionary = DEFS["cascade"]

static func select(new_id: String) -> void:
	id = new_id if DEFS.has(new_id) else "cascade"
	cfg = DEFS[id]

static func dir() -> String:
	return "res://assets/terrain/%s/" % id

static func lakes() -> Array: return cfg.lakes

## [name, x, z] for every label drawn on the map (lakes first).
static func places() -> Array:
	var out := []
	for l in cfg.lakes:
		var c := lake_center(l); out.append([l.name, c.x, c.y])
	for p in cfg.places: out.append([p[0], (river_x(p[2]) + p[1]) if p[3] else p[1], p[2]])
	return out

static func river_x(z: float) -> float:
	var r: Array = cfg.river
	return r[0] * sin(z * r[1] + r[2]) + r[3] * sin(z * r[4] + r[5])

static func coast_x(z: float) -> float:
	if not cfg.sea: return -99999.0
	return -820.0 + 85.0 * sin(z * 0.0041 + 1.0) + 38.0 * sin(z * 0.0113)

static func lake_center(l: Dictionary) -> Vector2:
	return Vector2(river_x(l.z) if l.get("on_river", false) else l.x, l.z)

## Otter Creek (Cascade Valley): runs west from the river (at z = 250) to the sea, widening into an estuary.
static func creek_z(x: float) -> float:
	var x0 := river_x(250.0)
	return 250.0 + (x0 - x) / (x0 + 1024.0) * 80.0 + 26.0 * sin(x * 0.012)

## Signed distance (m) to the nearest water body: [distance (negative inside lakes/sea), blend width, kind]
## kind: 0 river, 1 creek, 2 lake, 3 sea
static func water_dist(x: float, z: float, wob: float) -> Array:
	var best: Array = [99999.0, 240.0, 0]
	for e in waters(x, z, wob):
		if e[0] < best[0]: best = e
	return best

## Every water body near (x, z), as water_dist describes one.
static func waters(x: float, z: float, wob: float) -> Array:
	var out := []
	var from: float = cfg.river_from
	if z > from: out.append([absf(x - river_x(z)), 240.0, 0])
	elif z > from - 400.0: out.append([Vector2(x - river_x(from), z - from).length(), 240.0, 0])
	if cfg.creek:
		var x0 := river_x(250.0)
		var t := clampf((x0 - x) / (x0 + 1024.0), 0.0, 1.0)
		var d := absf(z - creek_z(x)) - t * t * 34.0 + maxf(0.0, x - x0) * 2.0
		out.append([d / 0.8, 190.0, 1])
	for l in cfg.lakes:
		var c := lake_center(l)
		var q := Vector2((x - c.x) / l.rx, (z - c.y) / l.rz)
		var d: float = (q.length() - 1.0 - wob * 0.22) * minf(l.rx, l.rz)
		out.append([d, 210.0, 2])
	if cfg.sea:
		var ds := x - coast_x(z) - wob * 30.0
		out.append([ds, 330.0, 3])
	return out

# ------------------------------------------------------------ trails
static func _spline(pts: Array, step := 2.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(i - 1, 0)]; var p1: Vector2 = pts[i]; var p2: Vector2 = pts[i + 1]; var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		var n := maxi(2, int(p1.distance_to(p2) / step))
		for k in n:
			var t := float(k) / n
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(pts[-1])
	return out

## The main trail follows the river on its east bank and swings out around any lake on the river.
static func river_trail_x(z: float) -> float:
	var x := river_x(z) + 110.0 + 22.0 * sin(z * 0.013)
	for l in cfg.lakes:
		if l.get("on_river", false): x += (l.rx - 25.0) * exp(-pow((z - l.z) / (l.rz * 1.52), 2.0))
	return x

static func _rt(z: float) -> Vector2: return Vector2(river_trail_x(z), z)

static func trails() -> Array:
	var river := PackedVector2Array()
	var z: float = maxf(-830.0, cfg.river_from - 40.0)
	while z <= 830.0:
		river.append(_rt(z)); z += 2.0
	match id:
		"granite":
			var tarn := _spline([_rt(210.0), Vector2(river_x(215.0), 216.0), Vector2(river_x(220.0) - 140.0, 232.0), Vector2(-330, 300), Vector2(-430, 318), Vector2(-455, 262)])
			var summit := _spline([_rt(-110.0), Vector2(430, -150), Vector2(540, -95), Vector2(640, -130), Vector2(700, -200), Vector2(760, -180)])
			var parks := _spline([_rt(560.0), Vector2(river_x(565.0), 566.0), Vector2(river_x(570.0) - 150.0, 590.0), Vector2(-250, 660), Vector2(-390, 650)])
			return [{"name": "Creek Trail", "pts": river}, {"name": "Tarn Trail", "pts": tarn}, {"name": "Summit Trail", "pts": summit}, {"name": "Elk Parks Trail", "pts": parks}]
		"northwoods":
			var portage := _spline([Vector2(-150, -235), Vector2(-60, -170), Vector2(40, -150), _rt(-120.0), _rt(-60.0)])
			var pike := _spline([_rt(190.0), Vector2(345, 215), Vector2(395, 175), Vector2(470, 160)])
			var bog := _spline([_rt(-430.0), Vector2(360, -470), Vector2(430, -425), Vector2(520, -432), Vector2(610, -470), Vector2(700, -420), Vector2(720, -300), Vector2(700, -80)])
			var loon := _spline([_rt(330.0), Vector2(river_x(335.0), 336.0), Vector2(river_x(340.0) - 150.0, 350.0), Vector2(-260, 390), Vector2(-400, 400), Vector2(-470, 470)])
			return [{"name": "River Trail", "pts": river}, {"name": "Loon Portage", "pts": portage}, {"name": "Pike Lake Spur", "pts": pike}, {"name": "Bog Trail", "pts": bog}, {"name": "Little Loon Trail", "pts": loon}]
	if id == "prairie":
		var tank := _spline([_rt(-200.0), Vector2(river_trail_x(-215.0) + 80.0, -240.0), Vector2(330, -260), Vector2(375, -255)])
		var pond := _spline([_rt(300.0), Vector2(river_x(305.0), 306.0), Vector2(river_x(310.0) - 130.0, 318.0), Vector2(-330, 330), Vector2(-415, 335)])
		var draw := _spline([_rt(120.0), Vector2(300, 150), Vector2(420, 175), Vector2(520, 180), Vector2(640, 150)])
		return [{"name": "Creek Trail", "pts": river}, {"name": "Tank Trail", "pts": tank}, {"name": "Pond Trail", "pts": pond}, {"name": "Badger Draw Trail", "pts": draw}]
	var lake := _spline([_rt(120.0), Vector2(330, 195), Vector2(440, 235), Vector2(560, 232), Vector2(690, 262), Vector2(770, 215), Vector2(820, 150)])
	var coast := _spline([_rt(-80.0), Vector2(river_x(-85.0), -88.0), Vector2(river_x(-90.0) - 150.0, -105.0), Vector2(-350, -185),
		Vector2(-500, -300), Vector2(-545, -430), Vector2(-640, -420), Vector2(-715, -470), Vector2(-735, -560), Vector2(-730, -660)])
	return [{"name": "River Trail", "pts": river}, {"name": "Lake Trail", "pts": lake}, {"name": "Coast Trail", "pts": coast}]

# ------------------------------------------------------------ lodge, camps, towers
static func lodge_pos() -> Vector2:
	match id:
		"granite": return Vector2(river_trail_x(380.0) + 24.0, 380.0)
		"northwoods": return Vector2(river_trail_x(-60.0) + 24.0, -40.0)
	return Vector2(river_trail_x(0.0) + 24.0, 0.0)

## The lodge's shooting range: [bench x, bench z, the way it points (radians, 0 = +Z, a quarter turn = +X)].
## Picked by tools/find_range.gd: the bench can see all the way to 400 yards.
static func range_line() -> Array:
	var p: Array = {"granite": [20.0, 19.0, 0.0], "northwoods": [80.0, 23.0, 108.0], "prairie": [10.0, 19.0, 0.0]}.get(id, [170.0, 27.0, 153.0])
	var b: Vector2 = lodge_pos() + Vector2(sin(deg_to_rad(p[0])), cos(deg_to_rad(p[0]))) * p[1]
	return [b.x, b.y, deg_to_rad(p[2])]

## Outpost camps: [name, x, z]. You can rest, re-supply and fast travel at them.
static func camps() -> Array:
	match id:
		"granite": return [["Tarn Camp", -440.0, 285.0], ["Lookout Camp", 742.0, -168.0]]
		"northwoods": return [["Pike Lake Camp", 478.0, 146.0], ["Little Loon Camp", -452.0, 455.0]]
		"prairie": return [["Windmill Camp", 478.0, -222.0], ["Cattle Pond Camp", -398.0, 286.0]]
	return [["Heron Lake Camp", 585.0, 216.0], ["Driftwood Camp", -712.0, -640.0]]

## Hunting tower hints: [x, z]. The game moves each to the nearest open, level spot.
static func towers() -> Array:
	match id:
		"granite": return [Vector2(-300, 620), Vector2(330, 120), Vector2(-180, -80), Vector2(420, 640)]
		"northwoods": return [Vector2(-200, 180), Vector2(330, -250), Vector2(240, 560), Vector2(-640, 120)]
		"prairie": return [Vector2(300, 100), Vector2(-250, -80), Vector2(-150, 520), Vector2(220, -560)]
	return [Vector2(380, -120), Vector2(-300, 60), Vector2(300, 560), Vector2(-250, -500)]

## Flattened building pads: [x, z, radius]
static func pads() -> Array:
	var lp := lodge_pos()
	var out := [[lp.x, lp.y, 26.0]]
	for c in camps(): out.append([c[1], c[2], 13.0])
	return out
