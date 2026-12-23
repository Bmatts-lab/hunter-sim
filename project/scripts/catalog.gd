extends RefCounted
class_name Catalog
## Everything the outfitter sells: weapons, ammunition, optics, calls, clothing and field gear.
## Weapon and ammunition entries double as the ballistic definitions used by WeaponSystem.

## "pen": how far the load drives into a deer, in metres, at full speed (tougher animals and lost speed shorten it).
const AMMO := {
	"a243": {"name": ".243 Win Soft-point", "short": ".243", "box": 20, "price": 47, "vel": 910.0, "drag": 0.00055, "power": 1.0, "pen": 0.75,
		"desc": "100 gr soft-point. Flat and mild: right for deer, light for elk and bear."},
	"a300": {"name": ".300 Magnum Soft-point", "short": ".300", "box": 20, "price": 75, "vel": 900.0, "drag": 0.00042, "power": 1.75, "pen": 1.3,
		"desc": "180 gr bonded soft-point. Carries the energy for elk and bear at any sensible range."},
	"a12buck": {"name": "12 GA 00 Buckshot", "short": "00 Buck", "box": 10, "price": 31, "vel": 400.0, "drag": 0.0032, "power": 0.27, "pen": 0.29, "pellets": 9, "spread": 0.02,
		"desc": "Nine pellets. Devastating inside 35 m, useless much beyond 50."},
	"a12slug": {"name": "12 GA Rifled Slug", "short": "Slug", "box": 10, "price": 39, "vel": 480.0, "drag": 0.0017, "power": 1.6, "pen": 0.8,
		"desc": "One heavy slug. Hits like a truck out to about 90 m, then drops fast."},
	"a44": {"name": ".357 Magnum JSP", "short": ".357", "box": 12, "price": 36, "vel": 440.0, "drag": 0.0012, "power": 0.9, "pen": 0.5,
		"desc": "158 gr jacketed soft-point for the revolver. Keep shots under 60 m."},
	"a223": {"name": ".223 Rem 55 gr Varmint", "short": ".223", "box": 20, "price": 32, "vel": 990.0, "drag": 0.0009, "power": 0.55, "pen": 0.38,
		"desc": "Fast, light, frangible varmint bullet. Perfect on coyotes and foxes, too light for deer."},
	"a2250": {"name": ".22-250 Rem 55 gr Varmint", "short": ".22-250", "box": 20, "price": 48, "vel": 1100.0, "drag": 0.0008, "power": 0.6, "pen": 0.38,
		"desc": "The fastest cartridge in the store. Laser-flat out to 400 m on predators; light for deer."},
	"a65": {"name": "6.5 Creedmoor 143 gr Hunting", "short": "6.5 CM", "box": 20, "price": 62, "vel": 820.0, "drag": 0.0003, "power": 1.25, "pen": 1.1,
		"desc": "Long, sleek bullet that holds its speed. The long-range deer and elk round."},
	"a3006": {"name": ".30-06 Springfield 165 gr", "short": ".30-06", "box": 20, "price": 52, "vel": 860.0, "drag": 0.00045, "power": 1.5, "pen": 1.2,
		"desc": "A century of elk, moose and bear. Hits hard at every sensible range."},
	"a4570": {"name": ".45-70 Govt 405 gr", "short": ".45-70", "box": 20, "price": 70, "vel": 400.0, "drag": 0.0011, "power": 1.9, "pen": 1.2,
		"desc": "Huge, slow lead. Stops anything inside 150 m, then falls like a rock."},
	"a50": {"name": ".50 Cal Sabot + Powder", "short": ".50 Cal", "box": 15, "price": 45, "vel": 520.0, "drag": 0.0011, "power": 1.5, "pen": 0.9,
		"desc": "290 gr sabot bullet over two powder pellets, with a percussion cap. One shot, make it count."},
	"bolt": {"name": "Crossbow Bolts, Broadhead", "short": "Bolts", "box": 6, "price": 70, "vel": 122.0, "drag": 0.0006, "power": 0.95, "pen": 0.75, "cut": 1.3,
		"desc": "400 gr carbon bolts with fixed broadheads. Kill by bleeding, like arrows, but flatter."},
	"arrow": {"name": "Carbon Arrows, Broadhead", "short": "Arrows", "box": 6, "price": 55, "vel": 90.0, "drag": 0.0006, "power": 0.8, "pen": 0.7, "cut": 1.3,
		"desc": "Fixed-blade broadheads. They kill by bleeding: a double-lung hit is everything."},
}

const WEAPONS := {
	"rifle243": {"name": ".243 Bolt-Action Rifle", "slot": ".243 Rifle", "kind": "rifle", "ammo": ["a243"], "model": "rifle", "price": 0,
		"magazine": 4, "zoom": [3.0, 9.0], "cycle_time": 1.15, "reload_time": 2.8, "sway": 1.0, "recoil": 0.045, "zero": 100.0, "holds": [200.0, 300.0, 400.0, 500.0], "loud": 650.0, "pitch": 1.0, "db": 0.0,
		"desc": "Your first rifle. Light recoil, 3-9x scope, zeroed at {100}. A deer rifle through and through.",
		"stats": {"Power": 0.45, "Range": 0.8, "Handling": 0.8, "Quiet": 0.1}},
	"rifle300": {"name": ".300 Magnum Bolt-Action Rifle", "slot": ".300 Rifle", "kind": "rifle", "ammo": ["a300"], "model": "rifle", "tint": Color(0.5, 0.42, 0.38), "price": 3800,
		"magazine": 3, "zoom": [3.0, 9.0], "cycle_time": 1.3, "reload_time": 3.0, "sway": 1.12, "recoil": 0.08, "zero": 200.0, "holds": [300.0, 400.0, 500.0, 600.0], "loud": 800.0, "pitch": 0.84, "db": 2.0,
		"desc": "Heavy-barrelled magnum zeroed at {200}. The rifle for elk and bear; it kicks and it is loud.",
		"stats": {"Power": 0.95, "Range": 1.0, "Handling": 0.55, "Quiet": 0.0}},
	"ar223": {"name": ".223 Semi-Auto Rifle", "slot": ".223 Semi", "kind": "rifle", "ammo": ["a223"], "model": "ar15", "price": 3250,
		"magazine": 5, "zoom": [1.5, 6.0], "own_scope": true, "cycle_time": 0.22, "reload_time": 2.4, "sway": 0.95, "recoil": 0.028, "zero": 100.0,
		"holds": [200.0, 300.0, 400.0], "loud": 600.0, "pitch": 1.15, "db": -1.0,
		"desc": "Light, handy and fast: a shot every quarter second with its own 1.5-6x optic, zeroed at {100}. A predator gun.",
		"stats": {"Power": 0.3, "Range": 0.65, "Handling": 0.95, "Quiet": 0.15}},
	"rifle2250": {"name": ".22-250 Varmint Rifle", "slot": ".22-250", "kind": "rifle", "ammo": ["a2250"], "model": "r700", "tint": Color(0.75, 0.72, 0.62), "price": 2750,
		"magazine": 4, "zoom": [3.0, 9.0], "cycle_time": 1.1, "reload_time": 2.8, "sway": 0.85, "recoil": 0.025, "zero": 200.0,
		"holds": [300.0, 400.0, 500.0], "loud": 640.0, "pitch": 1.2, "db": -1.0,
		"desc": "Heavy-barrel varmint rifle zeroed at {200}. Flat enough to hold dead-on for most fox and coyote shots.",
		"stats": {"Power": 0.3, "Range": 0.95, "Handling": 0.75, "Quiet": 0.1}},
	"rifle65": {"name": "6.5 Creedmoor Bolt-Action", "slot": "6.5 CM", "kind": "rifle", "ammo": ["a65"], "model": "r700", "price": 4250,
		"magazine": 4, "zoom": [3.0, 9.0], "cycle_time": 1.15, "reload_time": 2.9, "sway": 0.9, "recoil": 0.05, "zero": 200.0,
		"holds": [300.0, 400.0, 500.0, 600.0, 700.0], "loud": 680.0, "pitch": 1.02, "db": 0.0,
		"desc": "Mild recoil and a bullet that bucks the wind. Zeroed at {200}, with marks out to {700}.",
		"stats": {"Power": 0.65, "Range": 1.0, "Handling": 0.75, "Quiet": 0.1}},
	"rifle3006": {"name": ".30-06 Bolt-Action Rifle", "slot": ".30-06", "kind": "rifle", "ammo": ["a3006"], "model": "r700", "tint": Color(0.55, 0.45, 0.35), "price": 3750,
		"magazine": 4, "zoom": [3.0, 9.0], "cycle_time": 1.25, "reload_time": 3.0, "sway": 1.05, "recoil": 0.07, "zero": 200.0,
		"holds": [300.0, 400.0, 500.0, 600.0], "loud": 760.0, "pitch": 0.9, "db": 1.5,
		"desc": "The classic all-round big-game rifle, zeroed at {200}. Plenty for elk and bear.",
		"stats": {"Power": 0.85, "Range": 0.9, "Handling": 0.65, "Quiet": 0.0}},
	"lever4570": {"name": ".45-70 Lever-Action", "slot": ".45-70", "kind": "rifle", "ammo": ["a4570"], "model": "lever", "price": 3000,
		"magazine": 4, "zoom": [1.5, 5.0], "own_scope": true, "cycle_time": 0.75, "reload_time": 0.6, "per_round": true, "sway": 1.0, "recoil": 0.1,
		"zero": 100.0, "holds": [150.0, 200.0, 250.0], "loud": 780.0, "pitch": 0.75, "db": 2.0,
		"desc": "Brush gun with a 1.5-5x scope. Loads one round at a time through the gate. Devastating close, done past {250}.",
		"stats": {"Power": 1.0, "Range": 0.35, "Handling": 0.85, "Quiet": 0.0}},
	"muzzle50": {"name": ".50 Cal Muzzleloader", "slot": "Muzzleloader", "kind": "rifle", "ammo": ["a50"], "model": "muzzle", "price": 2100,
		"magazine": 1, "ads_zoom": 1.3, "cycle_time": 0.5, "reload_time": 9.0, "auto_reload": true, "sway": 1.1, "recoil": 0.11, "zero": 75.0,
		"loud": 720.0, "pitch": 0.7, "db": 2.0,
		"desc": "Percussion rifle with open sights, zeroed at {75}. One shot, then nine seconds of powder, patch and ramrod.",
		"stats": {"Power": 0.8, "Range": 0.3, "Handling": 0.55, "Quiet": 0.0}},
	"shotgun12": {"name": "12 GA Pump-Action Shotgun", "slot": "Shotgun", "kind": "shotgun", "ammo": ["a12buck", "a12slug"], "model": "shotgun", "price": 1700,
		"magazine": 5, "ads_zoom": 1.25, "cycle_time": 0.7, "reload_time": 0.55, "per_round": true, "sway": 0.8, "recoil": 0.07, "zero": 40.0, "loud": 600.0, "pitch": 0.72, "db": 1.0,
		"desc": "Bead-sighted pump gun for thick timber. Press {ammo_type} to switch between buckshot and slugs.",
		"stats": {"Power": 0.8, "Range": 0.25, "Handling": 0.9, "Quiet": 0.1}},
	"revolver44": {"name": ".357 Magnum Revolver", "slot": "Revolver", "kind": "handgun", "ammo": ["a44"], "model": "revolver", "price": 1400,
		"magazine": 6, "ads_zoom": 1.2, "cycle_time": 0.42, "reload_time": 3.4, "sway": 1.5, "recoil": 0.09, "zero": 40.0, "loud": 560.0, "pitch": 0.95, "db": 0.0,
		"desc": "Six shots of .357 Magnum behind iron sights. A follow-up gun for close work on wounded game.",
		"stats": {"Power": 0.55, "Range": 0.2, "Handling": 0.7, "Quiet": 0.1}},
	"bow_compound": {"name": "Compound Bow, 70 lb", "slot": "Compound", "kind": "bow", "ammo": ["arrow"], "model": "compound", "price": 2800,
		"magazine": 1, "ads_zoom": 1.15, "draw_time": 0.7, "hold": 9.0, "vel": 92.0, "power_mul": 1.0, "cycle_time": 1.0, "reload_time": 0.0, "sway": 0.75, "recoil": 0.0, "zero": 20.0,
		"pins": [20.0, 30.0, 40.0, 50.0], "loud": 22.0, "pitch": 1.0, "db": -8.0,
		"desc": "Hold right mouse to draw, left mouse to release. Pins at 20, 30, 40 and {50}. Nearly silent: the herd often stays.",
		"stats": {"Power": 0.5, "Range": 0.15, "Handling": 0.6, "Quiet": 1.0}},
	"xbow": {"name": "Compound Crossbow", "slot": "Crossbow", "kind": "crossbow", "ammo": ["bolt"], "model": "xbow", "price": 3600,
		"magazine": 1, "zoom": [1.5, 5.0], "own_scope": true, "cycle_time": 0.4, "reload_time": 3.5, "auto_reload": true, "sway": 0.8, "recoil": 0.0,
		"zero": 20.0, "holds": [30.0, 40.0, 50.0, 60.0], "loud": 30.0, "pitch": 1.0, "db": -6.0,
		"desc": "Scoped crossbow, zeroed at {20} with marks to {60}. Quiet, no drawing to hold, but slow to cock.",
		"stats": {"Power": 0.55, "Range": 0.25, "Handling": 0.7, "Quiet": 0.95}},
	"bow_recurve": {"name": "Recurve Bow, 50 lb", "slot": "Recurve", "kind": "bow", "ammo": ["arrow"], "model": "recurve", "price": 1100,
		"magazine": 1, "ads_zoom": 1.08, "draw_time": 0.5, "hold": 3.5, "vel": 62.0, "power_mul": 0.75, "cycle_time": 0.9, "reload_time": 0.0, "sway": 1.0, "recoil": 0.0, "zero": 15.0,
		"pins": [15.0], "loud": 16.0, "pitch": 1.1, "db": -10.0,
		"desc": "Wood and string, one aiming ring set for {15}. The hardest and most honest way to hunt.",
		"stats": {"Power": 0.35, "Range": 0.08, "Handling": 0.75, "Quiet": 1.0}},
}

const GEAR := {
	"scope_lr": {"name": "4-16x50 Long-Range Scope", "price": 1300, "desc": "Fits every bolt rifle. Zoom from 4x to 16x for cross-canyon shots."},
	"binos_rf": {"name": "10x42 Rangefinder Binoculars", "price": 960, "desc": "Zoom 6-12x and laser ranging to 1,500 m. The basic pair is fixed 8x and ranges to 300 m."},
	"call_deer": {"name": "Deer Bleat Call", "price": 225, "desc": "Doe bleat can. Deer within about 200 m may walk in to look. Works on all deer."},
	"call_grunt": {"name": "Grunt Call", "price": 110, "desc": "Talks like a buck. In the rut, bucks within about 230 m come to see who it is; at other times only now and then. Bull moose answer it too."},
	"rattle": {"name": "Rattling Antlers", "price": 160, "desc": "A pair of shed antlers to knock together, like two bucks fighting. In the rut it can bring a mature buck from 450 m away, in a hurry. Does and young bucks keep clear."},
	"call_elk": {"name": "Elk Bugle Tube", "price": 360, "desc": "Challenge bugle. Bulls within 450 m may answer and come in; cows drift toward it."},
	"call_turkey": {"name": "Turkey Gobble Call", "price": 175, "desc": "Shaker tube that throws a gobble. Toms within 350 m may gobble back and walk in; hens ignore it."},
	"decoy_deer": {"name": "Doe Decoy", "price": 240, "desc": "A life-size doe that stands where you put it with {set_up}. Bucks that see it within about 150 m walk over, most of all in the rut, and watch it instead of you."},
	"decoy_turkey": {"name": "Hen Turkey Decoy", "price": 130, "desc": "Set it out with {set_up} in an open spot. Toms that see it come strutting in, and keep their eyes on it. Goes well with the gobble call."},
	"scope_pro": {"name": "5-25x56 Precision Scope", "price": 3000, "desc": "Fits every bolt rifle. 25x for the longest shots. Replaces the 4-16x."},
	"thermal_scope": {"name": "Thermal Rifle Scope", "price": 9750, "desc": "Fits every scoped gun. Press {thermal} while aiming to switch between day view and thermal: warm animals glow white in total darkness."},
	"thermal_mono": {"name": "Thermal Monocular", "price": 5250, "desc": "Handheld thermal viewer that replaces the binoculars' view at night. Press {thermal} while looking through it."},
	"call_predator": {"name": "Rabbit Distress Call", "price": 95, "desc": "Mouth call that screams like a hurt rabbit. Foxes and coyotes within about 400 m may come running."},
	"ecaller": {"name": "Electronic Predator Caller", "price": 1200, "desc": "Speaker you set on the ground and play from a distance. Pulls predators to it, not to you, from up to 600 m."},
	"atv": {"name": "Hunting Quad (ATV)", "price": 12000, "desc": "A green 4x4 quad parked at the lodge and at both camps. Press {interact} to get on, {steer} to drive and steer, {brake} to brake, {interact} to get off. It covers ground fast, but every animal within about {300} hears the engine. You cannot shoot from the saddle."},
	"blind": {"name": "Pop-Up Ground Blind", "price": 975, "desc": "A camo hub blind that folds up on your back. In the field, press {set_up} to set it up and {interact} to get in; {set_up} beside it packs it away. Animals hardly see you inside, and hear and smell you less. Shoot out of the windows. It stays where you leave it."},
	"treestand": {"name": "Hang-On Tree Stand", "price": 800, "desc": "A steel platform with climbing sticks. Stand against a tall bare trunk and press {set_up} to hang it, {interact} to climb. It comes with a full-body harness and a lifeline, so you are clipped in from the ground up. About 16 feet up, your scent blows over their heads and few animals look up. It stays where you leave it. (Coyote Creek's cottonwoods fork too low for it.)"},
	"trailcam": {"name": "Trail Cameras (set of four)", "price": 680, "desc": "Strap one to a tree, or stand it on its stake, with {set_up}. It takes a picture of every animal that walks past, with the time and temperature, also while you sleep. Walk back and press {interact} to look through them. Best at water, on the edge of a meadow, and over a scrape."},
	"suppressor": {"name": "Rifle Suppressor", "price": 1800, "desc": "Threads onto every rifle except the muzzleloader. Shots carry about 40% as far, and animals past {80} can't tell where a shot came from: they often run the wrong way. 20% less kick and a smaller muzzle flash. The bullet still cracks."},
	"bipod": {"name": "Folding Bipod", "price": 400, "desc": "Folds down under the rifle: 60% less sway lying prone, 30% less crouched. Rifles and the crossbow."},
	"scent_spray": {"name": "Scent Eliminator (3 uses)", "price": 90, "uses": 3, "desc": "Each use cuts how far your scent carries by two thirds for five minutes."},
	"camo_forest": {"name": "Forest Camo Set", "price": 840, "desc": "Jacket, trousers, gloves and face mask. Animals see you 20% less easily."},
	"ghillie": {"name": "Ghillie Suit", "price": 3000, "desc": "Full leaf suit. Animals see you 40% less easily. Replaces the camo set."},
	"boots_soft": {"name": "Soft-Sole Stalking Boots", "price": 760, "desc": "Quiet rubber soles. Your footsteps carry 28% less far."},
	"sticks": {"name": "Shooting Sticks", "price": 440, "desc": "A steady rest whenever you stand or crouch still: 40% less sway on every weapon."},
}

const SHOP := [
	{"cat": "Rifles", "ids": ["rifle243", "rifle2250", "ar223", "rifle65", "rifle3006", "rifle300", "lever4570", "muzzle50"]},
	{"cat": "Shotguns & Handguns", "ids": ["shotgun12", "revolver44"]},
	{"cat": "Bows & Crossbows", "ids": ["bow_compound", "bow_recurve", "xbow"]},
	{"cat": "Ammunition", "ids": ["a243", "a2250", "a223", "a65", "a3006", "a300", "a4570", "a50", "a12buck", "a12slug", "a44", "arrow", "bolt"]},
	{"cat": "Optics", "ids": ["scope_lr", "scope_pro", "binos_rf", "thermal_scope", "thermal_mono"]},
	{"cat": "Calls, Decoys, Scent", "ids": ["call_deer", "call_grunt", "rattle", "call_elk", "call_turkey", "call_predator", "ecaller", "decoy_deer", "decoy_turkey", "scent_spray"]},
	{"cat": "Clothing & Gear", "ids": ["camo_forest", "ghillie", "boots_soft", "sticks", "bipod", "suppressor"]},
	{"cat": "Stands & Cameras", "ids": ["blind", "treestand", "trailcam"]},
	{"cat": "Getting Around", "ids": ["atv"]},
]

## What a harvest is worth before bonuses: a little for the animal, more for a good one. Hunting well for something like
## twenty-five hours buys everything in the store. (Before 0.19 an afternoon did.)
static func pay(sp: Dictionary, score: float) -> float:
	return sp.base_pay * (0.47 if sp.base in AnimalManager.SMALL else 0.27) + score * 1.0

static func item(id: String) -> Dictionary:
	if WEAPONS.has(id): return WEAPONS[id]
	if AMMO.has(id): return AMMO[id]
	return GEAR.get(id, {})

static func kind(id: String) -> String:
	return "weapon" if WEAPONS.has(id) else ("ammo" if AMMO.has(id) else ("uses" if GEAR.get(id, {}).has("uses") else "gear"))
