from pl import F
f = F('animals.gd')
i = f.s.index("					if target_speed == 0.0: target_speed = sp.trot * 0.8 if young"); j = f.s.index("\n", i); line = f.s[i:j]
assert line.count("; turn_to = goal") == 1
f.s = f.s[:i] + line.replace("; turn_to = goal", "") + "\n					turn_to = goal" + f.s[j:]
f.save()

f = F('stands.gd')
f.rep('''	for k in sets: if sets[k].kind == "blind" and spots.size() < 8:''', '''	for q in bare: spots.append(Vector4(q.x, q.z, 0.72, 0.0))
	for k in sets: if sets[k].kind == "blind" and spots.size() < 8:''')
f.rep('''var _fabric: ShaderMaterial
''', '''var bare := []                        # scrapes near the hunter (BuckSign): no grass there either
var _fabric: ShaderMaterial
''')
f.save()
