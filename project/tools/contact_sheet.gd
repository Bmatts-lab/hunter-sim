extends SceneTree
## Montage of test screenshots: godot --headless --path project -s tools/contact_sheet.gd -- <dir> <out.jpg> <cols> name,name,...
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var names := a[3].split(","); var cols := int(a[2]); var w := int(a[5]) if a.size() > 5 else 400; var h := int(a[6]) if a.size() > 6 else 225
	var crop := float(a[4]) if a.size() > 4 else 0.6
	var o := Image.create_empty(cols * w, ceili(float(names.size()) / cols) * h, false, Image.FORMAT_RGB8)
	for i in names.size():
		var m := Image.load_from_file(a[0].path_join(names[i] + ".png"))
		if m == null: continue
		var s := m.get_size()
		m = m.get_region(Rect2i(int(s.x * (1 - crop) / 2), int(s.y * (1 - crop) / 2), int(s.x * crop), int(s.y * crop)))
		m.resize(w, h, Image.INTERPOLATE_LANCZOS); m.convert(Image.FORMAT_RGB8)
		o.blit_rect(m, Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
	o.save_jpg(a[1], 0.9); quit()
