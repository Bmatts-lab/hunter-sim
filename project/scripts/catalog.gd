extends RefCounted
class_name Catalog
## Everything the outfitter sells: weapons, ammunition, optics, calls, clothing and field gear.
## Weapon and ammunition entries double as the ballistic definitions used by WeaponSystem.

const AMMO := {
	"a243": {"name": ".243 Win Soft-point", "short": ".243", "box": 20, "price": 36, "vel": 910.0, "drag": 0.00055, "power": 1.0,
		"desc": "100 gr soft-point. Flat and mild: right for deer, light for elk and bear."},
	"a300": {"name": ".300 Magnum Soft-point", "short": ".300", "box": 20, "price": 58, "vel": 900.0, "drag": 0.00042, "power": 1.75,
		"desc": "180 gr bonded soft-point. Carries the energy for elk and bear at any sensible range."},
	"a12buck": {"name": "12 GA 00 Buckshot", "short": "00 Buck", "box": 10, "price": 24, "vel": 400.0, "drag": 0.0032, "power": 0.27, "pellets": 9, "spread": 0.02,
		"desc": "Nine pellets. Devastating inside 35 m, useless much beyond 50."},
	"a12slug": {"name": "12 GA Rifled Slug", "short": "Slug", "box": 10, "price": 30, "vel": 480.0, "drag": 0.0017, "power": 1.6,
		"desc": "One heavy slug. Hits like a truck out to about 90 m, then drops fast."},
	"a44": {"name": ".357 Magnum JSP", "short": ".357", "box": 12, "price": 28, "vel": 440.0, "drag": 0.0012, "power": 0.9,
		"desc": "158 gr jacketed soft-point for the revolver. Keep shots under 60 m."},
	"arrow": {"name": "Carbon Arrows, Broadhead", "short": "Arrows", "box": 6, "price": 42, "vel": 90.0, "drag": 0.0006, "power": 0.8, "cut": 1.3,
		"desc": "Fixed-blade broadheads. They kill by bleeding: a double-lung hit is everything."},
}

const WEAPONS := {
	"rifle243": {"name": ".243 Bolt-Action Rifle", "slot": ".243 Rifle", "kind": "rifle", "ammo": ["a243"], "model": "rifle", "price": 0,
		"magazine": 4, "zoom": [3.0, 9.0], "cycle_time": 1.15, "reload_time": 2.8, "sway": 1.0, "recoil": 0.045, "zero": 100.0, "loud": 650.0, "pitch": 1.0, "db": 0.0,
		"desc": "Your first rifle. Light recoil, 3-9x scope, zeroed at 100 m. A deer rifle through and through.",
		"stats": {"Power": 0.45, "Range": 0.8, "Handling": 0.8, "Quiet": 0.1}},
	"rifle300": {"name": ".300 Magnum Bolt-Action Rifle", "slot": ".300 Rifle", "kind": "rifle", "ammo": ["a300"], "model": "rifle", "tint": Color(0.5, 0.42, 0.38), "price": 1900,
		"magazine": 3, "zoom": [3.0, 9.0], "cycle_time": 1.3, "reload_time": 3.0, "sway": 1.12, "recoil": 0.08, "zero": 150.0, "loud": 800.0, "pitch": 0.84, "db": 2.0,
		"desc": "Heavy-barrelled magnum zeroed at 150 m. The rifle for elk and bear; it kicks and it is loud.",
		"stats": {"Power": 0.95, "Range": 1.0, "Handling": 0.55, "Quiet": 0.0}},
	"shotgun12": {"name": "12 GA Pump-Action Shotgun", "slot": "Shotgun", "kind": "shotgun", "ammo": ["a12buck", "a12slug"], "model": "shotgun", "price": 850,
		"magazine": 5, "ads_zoom": 1.25, "cycle_time": 0.7, "reload_time": 0.55, "per_round": true, "sway": 0.8, "recoil": 0.07, "zero": 40.0, "loud": 600.0, "pitch": 0.72, "db": 1.0,
		"desc": "Bead-sighted pump gun for thick timber. Press X to switch between buckshot and slugs.",
		"stats": {"Power": 0.8, "Range": 0.25, "Handling": 0.9, "Quiet": 0.1}},
	"revolver44": {"name": ".357 Magnum Revolver", "slot": "Revolver", "kind": "handgun", "ammo": ["a44"], "model": "revolver", "price": 700,
		"magazine": 6, "ads_zoom": 1.2, "cycle_time": 0.42, "reload_time": 3.4, "sway": 1.5, "recoil": 0.09, "zero": 40.0, "loud": 560.0, "pitch": 0.95, "db": 0.0,
		"desc": "Six shots of .357 Magnum behind iron sights. A follow-up gun for close work on wounded game.",
		"stats": {"Power": 0.55, "Range": 0.2, "Handling": 0.7, "Quiet": 0.1}},
	"bow_compound": {"name": "Compound Bow, 70 lb", "slot": "Compound", "kind": "bow", "ammo": ["arrow"], "model": "compound", "price": 1400,
		"magazine": 1, "ads_zoom": 1.15, "draw_time": 0.7, "hold": 9.0, "vel": 92.0, "power_mul": 1.0, "cycle_time": 1.0, "reload_time": 0.0, "sway": 0.75, "recoil": 0.0, "zero": 20.0,
		"pins": [20.0, 30.0, 40.0, 50.0], "loud": 22.0, "pitch": 1.0, "db": -8.0,
		"desc": "Hold right mouse to draw, left mouse to release. Pins at 20, 30, 40 and 50 m. Nearly silent: the herd often stays.",
		"stats": {"Power": 0.5, "Range": 0.15, "Handling": 0.6, "Quiet": 1.0}},
	"bow_recurve": {"name": "Recurve Bow, 50 lb", "slot": "Recurve", "kind": "bow", "ammo": ["arrow"], "model": "recurve", "price": 550,
		"magazine": 1, "ads_zoom": 1.08, "draw_time": 0.5, "hold": 3.5, "vel": 62.0, "power_mul": 0.75, "cycle_time": 0.9, "reload_time": 0.0, "sway": 1.0, "recoil": 0.0, "zero": 15.0,
		"pins": [15.0], "loud": 16.0, "pitch": 1.1, "db": -10.0,
		"desc": "Wood and string, one aiming ring set for 15 m. The hardest and most honest way to hunt.",
		"stats": {"Power": 0.35, "Range": 0.08, "Handling": 0.75, "Quiet": 1.0}},
}

const GEAR := {
	"scope_lr": {"name": "4-16x50 Long-Range Scope", "price": 650, "desc": "Fits both rifles. Zoom from 4x to 16x for cross-canyon shots."},
	"binos_rf": {"name": "10x42 Rangefinder Binoculars", "price": 480, "desc": "Zoom 6-12x and laser ranging to 1,500 m. The basic pair is fixed 8x and ranges to 300 m."},
	"call_deer": {"name": "Deer Bleat Call", "price": 110, "desc": "Doe bleat can. Deer within about 200 m may walk in to look. Works on all deer."},
	"call_elk": {"name": "Elk Bugle Tube", "price": 180, "desc": "Challenge bugle. Bulls within 450 m may answer and come in; cows drift toward it."},
	"call_turkey": {"name": "Turkey Gobble Call", "price": 90, "desc": "Shaker tube that throws a gobble. Toms within 350 m may gobble back and walk in; hens ignore it."},
	"scent_spray": {"name": "Scent Eliminator (3 uses)", "price": 45, "uses": 3, "desc": "Each use cuts how far your scent carries by two thirds for five minutes."},
	"camo_forest": {"name": "Forest Camo Set", "price": 420, "desc": "Jacket, trousers, gloves and face mask. Animals see you 20% less easily."},
	"ghillie": {"name": "Ghillie Suit", "price": 1500, "desc": "Full leaf suit. Animals see you 40% less easily. Replaces the camo set."},
	"boots_soft": {"name": "Soft-Sole Stalking Boots", "price": 380, "desc": "Quiet rubber soles. Your footsteps carry 28% less far."},
	"sticks": {"name": "Shooting Sticks", "price": 220, "desc": "A steady rest whenever you stand or crouch still: 40% less sway on every weapon."},
}

const SHOP := [
	{"cat": "Rifles", "ids": ["rifle243", "rifle300"]},
	{"cat": "Shotguns & Handguns", "ids": ["shotgun12", "revolver44"]},
	{"cat": "Bows", "ids": ["bow_compound", "bow_recurve"]},
	{"cat": "Ammunition", "ids": ["a243", "a300", "a12buck", "a12slug", "a44", "arrow"]},
	{"cat": "Optics", "ids": ["scope_lr", "binos_rf"]},
	{"cat": "Calls & Scent", "ids": ["call_deer", "call_elk", "call_turkey", "scent_spray"]},
	{"cat": "Clothing & Gear", "ids": ["camo_forest", "ghillie", "boots_soft", "sticks"]},
]

static func item(id: String) -> Dictionary:
	if WEAPONS.has(id): return WEAPONS[id]
	if AMMO.has(id): return AMMO[id]
	return GEAR.get(id, {})

static func kind(id: String) -> String:
	return "weapon" if WEAPONS.has(id) else ("ammo" if AMMO.has(id) else ("uses" if GEAR.get(id, {}).has("uses") else "gear"))
