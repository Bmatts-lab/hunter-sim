exec(open("E:/Claude/hunter-godot/testkit/q21a.py").read().split("# ---- partner:")[0])
A = "animals.gd"
sub(A, '"scale": [0.96, 1.18], "zone": 1.6,', '"scale": [0.96, 1.18], "zone": 1.35, "lift": 0.25,')
sub(A, '"scale": [0.58, 0.68], "zone": 1.3,', '"scale": [0.58, 0.68], "zone": 1.2,')
sub(A, '"scale": [0.55, 0.72], "zone": 1.35,', '"scale": [0.55, 0.72], "zone": 1.15,')
sub(A, '		var fwd := (chest - pelvis).normalized()\n		var s: float = scale_f * sp.zone\n', '		if sp.has("lift"): var lift: Vector3 = up * scale_f * float(sp.lift); neck += lift; chest += lift; spine += lift; pelvis += lift          # a moose stands taller than its bones: its chest is carried above them\n		var fwd := (chest - pelvis).normalized()\n		var s: float = scale_f * sp.zone\n')
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
