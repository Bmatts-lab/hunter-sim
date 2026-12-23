extends RefCounted
class_name FPGrips
## Where the hands go on everything that is carried, and how they move: working the action, loading, calling.
## GRIPS: in the held model's space (muzzle toward -Z): p = where the palm rests, f = the way the fingers point,
## n = the way the palm faces. Fingers close by themselves unless a curl is given; "body" places are on the hunter.

const POCKET_R := {"p": Vector3(0.2, -0.52, -0.16), "f": Vector3(0.1, -0.6, -0.8), "n": Vector3(-1, 0, 0), "free": true, "body": true,
	"curl": [[20, 25, 20], [45, 50, 25], [50, 50, 30], [55, 55, 30], [60, 55, 30]]}
const POCKET_L := {"p": Vector3(-0.16, -0.52, -0.2), "f": Vector3(0.0, -0.6, -0.8), "n": Vector3(1, 0, 0), "free": true, "body": true,
	"curl": [[20, 25, 20], [45, 50, 25], [50, 50, 30], [55, 55, 30], [60, 55, 30]]}
const TRIGGER := [null, [22, 38, 25]]          # thumb closes itself, first finger on the trigger
const PINCH := [[15, 20, 25], [50, 35, 20], [55, 45, 25], [65, 60, 30], [70, 65, 35]]
const FIST := [[25, 35, 30], [65, 75, 45], [68, 78, 45], [70, 80, 45], [72, 82, 45]]
const OPEN := [[5, 10, 10], [25, 25, 15], [28, 28, 15], [30, 30, 15], [34, 34, 18]]

const GRIPS := {
	"rifle": {
		"R": {"p": Vector3(0.03, -0.075, 0.085), "f": Vector3(-0.05, -0.45, -0.9), "n": Vector3(-1, 0.1, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.07, -0.3), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"knob": {"p": Vector3(0.066, -0.06, -0.015), "f": Vector3(-0.55, -0.1, -0.85), "n": Vector3(-0.75, 0.1, 0.6), "curl": FIST, "free": true, "part": "bolt", "slide": true},
		"port": {"p": Vector3(0.078, 0.04, -0.01), "f": Vector3(-0.72, 0.1, -0.68), "n": Vector3(-0.4, -0.85, 0.2), "curl": PINCH, "free": true},
		"pocket": POCKET_R},
	"r700": {
		"R": {"p": Vector3(0.03, -0.085, -0.16), "f": Vector3(-0.05, -0.5, -0.87), "n": Vector3(-1, 0.1, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.11, -0.5), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"knob": {"p": Vector3(0.078, -0.075, -0.205), "f": Vector3(-0.55, -0.1, -0.85), "n": Vector3(-0.75, 0.1, 0.6), "curl": FIST, "free": true, "part": "bolt", "slide": true},
		"port": {"p": Vector3(0.078, 0.02, -0.26), "f": Vector3(-0.72, 0.1, -0.68), "n": Vector3(-0.4, -0.85, 0.2), "curl": PINCH, "free": true},
		"pocket": POCKET_R},
	"shotgun": {
		"R": {"p": Vector3(0.025, -0.095, 0.05), "f": Vector3(-0.05, -0.45, -0.9), "n": Vector3(-1, 0.1, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.1, -0.46), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0), "part": "pump"},
		"port": {"p": Vector3(-0.02, -0.135, -0.14), "f": Vector3(0.35, 0.1, -0.95), "n": Vector3(0.1, 1, 0.1), "curl": PINCH, "free": true},
		"pocket": POCKET_L},
	"lever": {
		"R": {"p": Vector3(0.028, -0.09, -0.2), "f": Vector3(-0.05, -0.5, -0.87), "n": Vector3(-1, 0.1, 0.0), "curl": TRIGGER},
		"lever": {"p": Vector3(0.028, -0.1, -0.21), "f": Vector3(-0.05, -0.75, -0.65), "n": Vector3(-1, 0.1, 0.0), "curl": FIST, "free": true, "part": "lever"},
		"L": {"p": Vector3(0, -0.08, -0.55), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"port": {"p": Vector3(0.045, -0.085, -0.31), "f": Vector3(-0.35, 0.1, -0.95), "n": Vector3(-0.8, 0.6, 0.0), "curl": PINCH, "free": true},
		"pocket": POCKET_R},
	"ar15": {
		"R": {"p": Vector3(0.02, -0.19, -0.215), "f": Vector3(-0.05, -0.5, -0.86), "n": Vector3(-1, 0.0, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.1, -0.55), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"mag": {"p": Vector3(-0.014, -0.25, -0.4), "f": Vector3(0.1, -0.15, -1), "n": Vector3(1, 0, 0), "part": "mag"},
		"handle": {"p": Vector3(0.03, -0.035, -0.17), "f": Vector3(-0.4, 0.05, -0.9), "n": Vector3(-0.6, -0.75, 0.2), "curl": PINCH, "free": true, "part": "handle"},
		"pocket": POCKET_L},
	"muzzle": {
		"R": {"p": Vector3(0.025, -0.07, -0.215), "f": Vector3(-0.05, -0.45, -0.9), "n": Vector3(-1, 0.1, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.06, -0.56), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"hold": {"p": Vector3(-0.03, -0.03, -0.85), "f": Vector3(0.2, -0.95, 0.1), "n": Vector3(1, 0.2, 0.0)},
		"pour": {"p": Vector3(0.055, -0.02, -1.14), "f": Vector3(-0.9, -0.3, 0.1), "n": Vector3(-0.3, 0.5, 0.8), "curl": PINCH, "free": true},
		"rod": {"p": Vector3(0.02, -0.043, -1.1), "f": Vector3(-0.15, 0.1, -1.0), "n": Vector3(-1, 0, 0.1), "curl": FIST, "free": true, "part": "rod"},
		"cap": {"p": Vector3(0.06, 0.03, -0.3), "f": Vector3(-0.6, -0.45, -0.65), "n": Vector3(-0.5, -0.8, 0.1), "curl": PINCH, "free": true},
		"pocket": POCKET_R},
	"revolver": {
		"R": {"p": Vector3(0.02, -0.07, 0.062), "f": Vector3(-0.1, -0.22, -1), "n": Vector3(-1, 0.0, 0.12), "curl": TRIGGER},
		"L": {"p": Vector3(-0.034, -0.095, 0.04), "f": Vector3(0.35, -0.25, -0.9), "n": Vector3(0.95, 0.15, 0.3), "curl": [[10, 10, 10], [60, 75, 35], [62, 78, 35], [64, 80, 35], [66, 82, 35]], "fit": false},
		"open": {"p": Vector3(-0.055, -0.045, 0.0), "f": Vector3(0.3, 0.2, -0.95), "n": Vector3(0.95, 0.1, 0.2), "curl": PINCH, "free": true},
		"load": {"p": Vector3(-0.07, -0.04, 0.085), "f": Vector3(0.3, 0.1, -0.95), "n": Vector3(0.8, -0.6, 0.2), "curl": PINCH, "free": true},
		"pocket": POCKET_L},
	"xbow": {
		"R": {"p": Vector3(0.02, -0.165, -0.325), "f": Vector3(-0.05, -0.5, -0.86), "n": Vector3(-1, 0.0, 0.0), "curl": TRIGGER},
		"L": {"p": Vector3(0, -0.14, -0.63), "f": Vector3(0.9, 0.05, -0.45), "n": Vector3(-0.1, 1, 0)},
		"cock": {"p": Vector3(0.05, -0.03, -0.62), "f": Vector3(-0.75, -0.55, -0.4), "n": Vector3(-0.3, -0.9, 0.35), "curl": FIST, "free": true, "part": "cock"},
		"nock": {"p": Vector3(0.05, 0.02, -0.5), "f": Vector3(-0.7, -0.5, -0.5), "n": Vector3(-0.4, -0.9, 0.1), "curl": PINCH, "free": true},
		"pocket": POCKET_R},
	"compound": {
		"L": {"p": Vector3(-0.03, -0.06, 0.02), "f": Vector3(-0.35, 0.0, -0.95), "n": Vector3(0.95, 0, -0.35)},
		"R": {"p": Vector3(0.03, -0.012, 0.212), "f": Vector3(-0.35, 0.0, -0.95), "n": Vector3(-0.95, 0, 0.35), "curl": [[25, 30, 20], [50, 75, 30], [52, 75, 30], [54, 75, 30], [65, 80, 40]], "free": true, "part": "nock"},
		"pocket": POCKET_R,
		"quiver": {"p": Vector3(0.26, 0.02, 0.12), "f": Vector3(0.0, 0.8, 0.6), "n": Vector3(-1, 0, 0), "free": true, "body": true, "curl": PINCH}},
	"recurve": {
		"L": {"p": Vector3(-0.012, -0.03, 0.02), "f": Vector3(-0.35, 0.0, -0.95), "n": Vector3(0.95, 0, -0.35)},
		"R": {"p": Vector3(0.03, 0.018, 0.2), "f": Vector3(-0.35, 0.0, -0.95), "n": Vector3(-0.95, 0, 0.35), "curl": [[25, 30, 20], [50, 75, 30], [52, 75, 30], [54, 75, 30], [65, 80, 40]], "free": true, "part": "nock"},
		"pocket": POCKET_R,
		"quiver": {"p": Vector3(0.26, 0.02, 0.12), "f": Vector3(0.0, 0.8, 0.6), "n": Vector3(-1, 0, 0), "free": true, "body": true, "curl": PINCH}},
	"binoculars": {
		"R": {"p": Vector3(0.06, -0.012, -0.005), "f": Vector3(-0.15, 0.75, -0.6), "n": Vector3(-1, 0.1, -0.1)},
		"L": {"p": Vector3(-0.06, -0.012, -0.005), "f": Vector3(0.15, 0.75, -0.6), "n": Vector3(1, 0.1, -0.1)}},
	"camera": {
		"R": {"p": Vector3(0.062, -0.012, 0.012), "f": Vector3(-0.2, 0.55, -0.8), "n": Vector3(-1, 0.05, -0.1)},
		"L": {"p": Vector3(-0.01, -0.036, -0.045), "f": Vector3(0.75, 0.05, -0.6), "n": Vector3(0.1, 1, 0.1)}},
	"scent_spray": {"R": {"p": Vector3(0.026, 0.0, 0.0), "f": Vector3(0.0, 0.0, -1), "n": Vector3(-1, 0, 0)}},
	"call_deer": {"R": {"p": Vector3(0.026, -0.01, 0.0), "f": Vector3(0.0, 0.1, -1), "n": Vector3(-1, 0, 0)}},
	"call_grunt": {"R": {"p": Vector3(0.005, -0.017, -0.02), "f": Vector3(-0.8, 0.15, -0.5), "n": Vector3(0.1, 1, 0)}},
	"rattle": {
		"R": {"p": Vector3(0.1, -0.045, 0.0), "f": Vector3(-0.35, 0.25, -0.9), "n": Vector3(-0.9, 0.3, 0.3), "curl": FIST, "free": true, "part": "a1"},
		"L": {"p": Vector3(-0.1, -0.045, 0.0), "f": Vector3(0.35, 0.25, -0.9), "n": Vector3(0.9, 0.3, 0.3), "curl": FIST, "free": true, "part": "a-1"}},
	"ecaller": {"R": {"p": Vector3(0.026, -0.02, 0.011), "f": Vector3(-0.1, 0.25, -1), "n": Vector3(-1, 0, 0.1)}},
	"call_predator": {"R": {"p": Vector3(0.005, -0.015, -0.02), "f": Vector3(-0.8, 0.15, -0.5), "n": Vector3(0.1, 1, 0)}},
	"call_turkey": {"R": {"p": Vector3(0.0, -0.022, -0.02), "f": Vector3(-0.8, 0.15, -0.5), "n": Vector3(0.1, 1, 0)}},
	"call_elk": {"R": {"p": Vector3(0.0, -0.025, -0.02), "f": Vector3(-0.8, 0.15, -0.5), "n": Vector3(0.1, 1, 0)}},
	"device": {"L": {"p": Vector3(-0.012, -0.03, -0.012), "f": Vector3(0.45, 0.85, 0.0), "n": Vector3(0, 0, 1)}},
}

## How a part turns: the point and the axis (parts that only slide need no entry).
const PIVOT := {
	"rifle": {"bolt": [Vector3(0.002, -0.017, 0), Vector3(0, 0, 1)], "bolt_b": [Vector3(0.002, -0.017, 0), Vector3(0, 0, 1)]},
	"r700": {"bolt": [Vector3(0.005, -0.0445, 0), Vector3(0, 0, 1)]},
	"lever": {"lever": [Vector3(0, -0.085, -0.345), Vector3(1, 0, 0)], "hammer": [Vector3(0, -0.06, -0.28), Vector3(1, 0, 0)]},
	"muzzle": {"hammer": [Vector3(0.012, -0.03, -0.31), Vector3(1, 0, 0)]},
	"revolver": {"cylinder": [Vector3(-0.012, -0.052, 0), Vector3(0, 0, 1)]},
}

const UP := Vector3.ZERO
## What the hands and parts do. Times run 0..1 over the weapon's cycle or reload time.
## L / R: [time, grip]; parts: [time, degrees, slide]; body (the whole weapon): [time, shift, turn in degrees];
## prop: [from, to, thing, hand (0 left, 1 right)]; snd: [time, clip, dB, pitch].
const MOVES := {
	"rifle": {
		"cycle": {"R": [[0.1, "R"], [0.27, "knob"], [0.78, "knob"], [0.95, "R"]],
			"parts": {"bolt": [[0.28, 0, UP], [0.37, 60, UP], [0.5, 60, Vector3(0, 0, 0.085)], [0.55, 60, Vector3(0, 0, 0.085)], [0.68, 60, UP], [0.76, 0, UP]],
				"bolt_b": [[0.37, 0, UP], [0.5, 0, Vector3(0, 0, 0.085)], [0.55, 0, Vector3(0, 0, 0.085)], [0.68, 0, UP]]}},
		"reload": {"R": [[0.0, "R"], [0.07, "knob"], [0.2, "knob"], [0.3, "pocket"], [0.42, "port"], [0.48, "port"], [0.57, "pocket"], [0.69, "port"], [0.75, "port"], [0.81, "knob"], [0.94, "knob"], [1.0, "R"]],
			"parts": {"bolt": [[0.08, 0, UP], [0.12, 60, UP], [0.19, 60, Vector3(0, 0, 0.085)], [0.83, 60, Vector3(0, 0, 0.085)], [0.89, 60, UP], [0.94, 0, UP]],
				"bolt_b": [[0.12, 0, UP], [0.19, 0, Vector3(0, 0, 0.085)], [0.83, 0, Vector3(0, 0, 0.085)], [0.89, 0, UP]]},
			"body": [[0.0, UP, UP], [0.1, Vector3(-0.05, 0.0, 0.02), Vector3(6, 4, 16)], [0.88, Vector3(-0.05, 0.0, 0.02), Vector3(6, 4, 16)], [1.0, UP, UP]],
			"prop": [[0.33, 0.47, "cartridge", 1], [0.6, 0.74, "cartridge", 1]], "snd": [[0.1, "bolt", -8.0, 0.95], [0.46, "reload", -8.0, 1.1], [0.73, "reload", -8.0, 1.0], [0.89, "bolt2", -6.0, 1.0]]}},
	"r700": {
		"cycle": {"R": [[0.1, "R"], [0.27, "knob"], [0.78, "knob"], [0.95, "R"]],
			"parts": {"bolt": [[0.28, 0, UP], [0.37, 60, UP], [0.5, 60, Vector3(0, 0, 0.07)], [0.55, 60, Vector3(0, 0, 0.07)], [0.68, 60, UP], [0.76, 0, UP]]}},
		"reload": {"R": [[0.0, "R"], [0.07, "knob"], [0.2, "knob"], [0.3, "pocket"], [0.42, "port"], [0.48, "port"], [0.57, "pocket"], [0.69, "port"], [0.75, "port"], [0.81, "knob"], [0.94, "knob"], [1.0, "R"]],
			"parts": {"bolt": [[0.08, 0, UP], [0.12, 60, UP], [0.19, 60, Vector3(0, 0, 0.07)], [0.83, 60, Vector3(0, 0, 0.07)], [0.89, 60, UP], [0.94, 0, UP]]},
			"body": [[0.0, UP, UP], [0.1, Vector3(-0.05, 0.0, 0.02), Vector3(6, 4, 16)], [0.88, Vector3(-0.05, 0.0, 0.02), Vector3(6, 4, 16)], [1.0, UP, UP]],
			"prop": [[0.33, 0.47, "cartridge", 1], [0.6, 0.74, "cartridge", 1]], "snd": [[0.1, "bolt", -8.0, 0.95], [0.46, "reload", -8.0, 1.1], [0.73, "reload", -8.0, 1.0], [0.89, "bolt2", -6.0, 1.0]]}},
	"shotgun": {
		"cycle": {"parts": {"pump": [[0.18, 0, UP], [0.45, 0, Vector3(0, 0, 0.095)], [0.52, 0, Vector3(0, 0, 0.095)], [0.82, 0, UP]]}, "body": [[0.15, UP, UP], [0.45, Vector3(0, -0.01, 0.015), Vector3(2, 0, 2)], [0.9, UP, UP]]},
		"reload": {"L": [[0.0, "pocket"], [0.12, "pocket"], [0.5, "port"], [0.68, "port"], [1.0, "pocket"]],
			"body": [[0.0, Vector3(-0.06, 0.02, 0.02), Vector3(10, 8, 18)], [1.0, Vector3(-0.06, 0.02, 0.02), Vector3(10, 8, 18)]], "prop": [[0.05, 0.62, "shell", 0]]}},
	"lever": {
		"cycle": {"R": [[0.06, "R"], [0.2, "lever"], [0.8, "lever"], [0.95, "R"]],
			"parts": {"lever": [[0.2, 0, UP], [0.45, 58, UP], [0.52, 58, UP], [0.78, 0, UP]], "hammer": [[0.0, 35, UP], [0.3, 35, UP], [0.45, 0, UP]]},
			"body": [[0.15, UP, UP], [0.45, Vector3(0, 0.0, 0.01), Vector3(4, 0, -4)], [0.9, UP, UP]]},
		"reload": {"R": [[0.0, "pocket"], [0.12, "pocket"], [0.5, "port"], [0.68, "port"], [1.0, "pocket"]],
			"body": [[0.0, Vector3(-0.07, 0.0, 0.02), Vector3(8, 6, 22)], [1.0, Vector3(-0.07, 0.0, 0.02), Vector3(8, 6, 22)]], "prop": [[0.05, 0.62, "cartridge", 1]]}},
	"ar15": {
		"cycle": {"parts": {"carrier": [[0.0, 0, UP], [0.3, 0, Vector3(0, 0, 0.06)], [0.75, 0, UP]]}},
		"reload": {"L": [[0.0, "L"], [0.13, "mag"], [0.62, "mag"], [0.74, "L"]], "R": [[0.7, "R"], [0.79, "handle"], [0.89, "handle"], [0.97, "R"]],
			"parts": {"mag": [[0.17, 0, UP], [0.32, 0, Vector3(-0.06, -0.4, 0.14)], [0.4, 0, Vector3(-0.06, -0.4, 0.14)], [0.54, 0, Vector3(0, -0.05, 0.01)], [0.59, 0, UP]],
				"handle": [[0.79, 0, UP], [0.86, 0, Vector3(0, 0, 0.06)], [0.89, 0, UP]], "carrier": [[0.79, 0, UP], [0.86, 0, Vector3(0, 0, 0.06)], [0.89, 0, UP]]},
			"body": [[0.0, UP, UP], [0.14, Vector3(-0.04, 0.03, 0.0), Vector3(9, 6, -14)], [0.62, Vector3(-0.04, 0.03, 0.0), Vector3(9, 6, -14)], [0.75, Vector3(-0.03, 0.0, 0.0), Vector3(4, 0, 6)], [0.9, Vector3(-0.03, 0.0, 0.0), Vector3(4, 0, 6)], [1.0, UP, UP]],
			"snd": [[0.17, "bolt", -8.0, 1.2], [0.58, "reload", -5.0, 0.9], [0.88, "bolt2", -5.0, 1.2]]}},
	"muzzle": {
		"cycle": {"parts": {"hammer": [[0.0, 0, UP]]}},
		"reload": {"L": [[0.0, "L"], [0.1, "hold"], [0.72, "hold"], [0.8, "L"]],
			"R": [[0.02, "R"], [0.09, "pocket"], [0.16, "pour"], [0.24, "pour"], [0.29, "pocket"], [0.34, "pour"], [0.39, "pour"], [0.43, "rod"], [0.67, "rod"], [0.72, "pocket"], [0.79, "pocket"], [0.85, "cap"], [0.91, "cap"], [0.98, "R"]],
			"parts": {"rod": [[0.43, 0, UP], [0.47, 0, Vector3(0, 0, -0.42)], [0.49, 0, Vector3(0, 0.028, -0.42)], [0.52, 0, Vector3(0, 0.028, -0.06)], [0.55, 0, Vector3(0, 0.028, -0.3)], [0.58, 0, Vector3(0, 0.028, -0.06)], [0.62, 0, Vector3(0, 0.028, -0.42)], [0.64, 0, Vector3(0, 0, -0.42)], [0.67, 0, UP]],
				"hammer": [[0.78, 0, UP], [0.82, -35, UP], [0.92, -35, UP], [0.95, 0, UP]]},
			"body": [[0.0, UP, UP], [0.1, Vector3(-0.13, -1.0, 0.1), Vector3(70, 0, 0)], [0.7, Vector3(-0.13, -1.0, 0.1), Vector3(70, 0, 0)], [0.8, Vector3(-0.07, 0.0, 0.0), Vector3(6, 6, 14)], [0.93, Vector3(-0.07, 0.0, 0.0), Vector3(6, 6, 14)], [1.0, UP, UP]],
			"prop": [[0.12, 0.25, "charge", 1], [0.31, 0.39, "cartridge", 1]],
			"snd": [[0.18, "step_leaf_0", -22.0, 1.6], [0.47, "bolt", -12.0, 0.8], [0.52, "reload", -10.0, 0.7], [0.58, "reload", -9.0, 0.7], [0.66, "bolt", -12.0, 0.8], [0.9, "bolt2", -8.0, 1.2]]}},
	"revolver": {
		"cycle": {},
		"reload": {"L": [[0.0, "L"], [0.09, "open"], [0.2, "open"], [0.28, "pocket"], [0.4, "load"], [0.48, "load"], [0.56, "pocket"], [0.67, "load"], [0.75, "load"], [0.84, "open"], [0.92, "open"], [1.0, "L"]],
			"parts": {"cylinder": [[0.1, 0, UP], [0.17, 80, UP], [0.85, 80, UP], [0.91, 0, UP]]},
			"body": [[0.0, UP, UP], [0.1, Vector3(-0.08, 0.02, 0.02), Vector3(12, 6, 0)], [0.2, Vector3(-0.1, 0.02, 0.04), Vector3(58, 6, 0)], [0.25, Vector3(-0.1, 0.02, 0.04), Vector3(58, 6, 0)], [0.36, Vector3(-0.1, 0.0, 0.0), Vector3(-22, 10, -10)], [0.78, Vector3(-0.1, 0.0, 0.0), Vector3(-22, 10, -10)], [0.9, Vector3(-0.06, 0.01, 0.0), Vector3(4, 4, 0)], [1.0, UP, UP]],
			"prop": [[0.31, 0.47, "cartridge", 0], [0.58, 0.74, "cartridge", 0]], "snd": [[0.14, "bolt", -10.0, 1.3], [0.22, "reload", -10.0, 1.3], [0.46, "reload", -9.0, 1.2], [0.73, "reload", -9.0, 1.2], [0.9, "bolt2", -8.0, 1.3]]}},
	"xbow": {
		"cycle": {},
		"reload": {"R": [[0.0, "R"], [0.12, "cock"], [0.48, "cock"], [0.58, "pocket"], [0.7, "nock"], [0.8, "nock"], [0.93, "R"]],
			"parts": {"cock": [[0.16, 0, UP], [0.46, 0, Vector3(0, 0, 0.26)]]},
			"body": [[0.0, UP, UP], [0.13, Vector3(-0.1, 0.0, 0.02), Vector3(-7, 6, 4)], [0.5, Vector3(-0.1, 0.0, 0.02), Vector3(-7, 6, 4)], [0.62, Vector3(-0.06, 0.0, 0.0), Vector3(4, 6, 8)], [0.84, Vector3(-0.06, 0.0, 0.0), Vector3(4, 6, 8)], [1.0, UP, UP]],
			"prop": [[0.6, 0.78, "bolt", 1]], "snd": [[0.2, "bolt", -14.0, 0.6], [0.32, "bolt", -14.0, 0.65], [0.46, "bolt2", -6.0, 0.8], [0.78, "reload", -9.0, 1.1]]}},
	"compound": {"cycle": {"R": [[0.0, "R"], [0.3, "quiver"], [0.42, "quiver"], [0.78, "R"], [0.88, "R"], [1.0, "pocket"]], "prop": [[0.36, 0.74, "arrow", 1]]}},
	"recurve": {"cycle": {"R": [[0.0, "R"], [0.3, "quiver"], [0.42, "quiver"], [0.78, "R"], [0.88, "R"], [1.0, "pocket"]], "prop": [[0.36, 0.74, "arrow", 1]]}},
}

## The two keys around time t and how far between them (eased): [key a, key b, 0..1]
static func at(track: Array, t: float) -> Array:
	if t <= track[0][0]: return [track[0], track[0], 0.0]
	for i in range(1, track.size()):
		if t < track[i][0]:
			var k: float = (t - track[i - 1][0]) / (track[i][0] - track[i - 1][0])
			return [track[i - 1], track[i], k * k * (3.0 - 2.0 * k)]
	return [track[-1], track[-1], 0.0]

static func part_x(kind: String, part: String, deg: float, slide: Vector3) -> Transform3D:
	var pv: Array = PIVOT.get(kind, {}).get(part, [])
	if pv.is_empty() or deg == 0.0: return Transform3D(Basis(), slide)
	var b := Basis(pv[1], deg_to_rad(deg))
	return Transform3D(b, pv[0] - b * pv[0] + slide)

## Every part of a move at time t: {name: transform}
static func parts_at(kind: String, move: Dictionary, t: float) -> Dictionary:
	var out := {}
	for n in move.get("parts", {}):
		var k := at(move.parts[n], t)
		out[n] = part_x(kind, n, lerpf(k[0][1], k[1][1], k[2]), (k[0][2] as Vector3).lerp(k[1][2], k[2]))
	return out

## One hand's list for FPArms.pose at time t.
static func hand_at(kind: String, move: Dictionary, side: String, t: float, px: Dictionary):
	var g: Dictionary = GRIPS[kind]
	if not move.has(side): return [[side, 1.0, px.get(g[side].get("part", ""), Transform3D())]] if g.has(side) else null
	var k := at(move[side], t)
	var out := []
	for e in [[k[0][1], 1.0 - k[2]], [k[1][1], k[2]]]:
		if e[1] > 0.0:
			var x: Transform3D = px.get(g[e[0]].get("part", ""), Transform3D())
			# a hand on a bolt handle goes where the handle goes but turns only a little with it
			if g[e[0]].get("slide", false): x = Transform3D(Basis(), x * g[e[0]].p - g[e[0]].p)
			out.append([e[0], e[1], x])
	return out

## The whole weapon's shift and turn (degrees) at time t.
static func body_at(move: Dictionary, t: float) -> Array:
	if not move.has("body"): return [Vector3.ZERO, Vector3.ZERO]
	var k := at(move.body, t)
	return [(k[0][1] as Vector3).lerp(k[1][1], k[2]), (k[0][2] as Vector3).lerp(k[1][2], k[2])]
