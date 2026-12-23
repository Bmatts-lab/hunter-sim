exec(open("E:/Claude/hunter-godot/testkit/q21a.py").read().split("# ---- partner:")[0])
A = "autotest.gd"
sub(A, "		for x in an.deer.filter(func(x): return not x.dead and not x.young and x.sp.base == trial[1] and x.male == trial[2]).slice(0, 16):\n			var q := Vector3.INF\n",
"		var pool: Array = an.deer.filter(func(x): return not x.dead and not x.young and x.sp.base == trial[1] and x.male == trial[2]).slice(0, 16)\n		while pool.size() > 0 and pool.size() < 16: pool.append_array(pool.slice(0, 16 - pool.size()))          # few toms: each is tried more than once\n		for x in pool:\n			var q := Vector3.INF\n")
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
