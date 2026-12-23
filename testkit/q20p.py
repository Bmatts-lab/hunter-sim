from pl import F
f = F('catalog.gd'); f.rep('"power": 0.27, "pen": 0.22, "pellets": 9', '"power": 0.27, "pen": 0.29, "pellets": 9'); f.save()
f = F('hud.gd')
f.rep('''	toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.offset_bottom = toast.offset_top
''', '''	toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.offset_bottom = toast.offset_top
	toast.set_deferred("offset_bottom", toast.offset_top)          # and only as tall, now that it has wrapped at its new width
''')
f.save()
f = F('CHANGELOG.md', r'E:\Claude\hunter-godot')
f.rep('''- Fixed: the guide for new hunters''', '''- Fixed: a close, perfect heart shot with buckshot on an elk only counted now and then, depending on how it stood.
- Fixed: the guide for new hunters''')
f.save()
