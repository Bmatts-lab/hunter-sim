from pl import F
f = F('hud.gd')
f.rep('''	if toast.size.y > toast.get_combined_minimum_size().y + 1.0: toast.offset_bottom = toast.offset_top          # only as tall as its text, once that has wrapped at its new width
''', '')
f.rep('''	var w := minf(1040.0, minf(root.size.x - 40.0, toast.get_theme_font("font").get_multiline_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34.0))
''', '''	var need: float = toast.get_theme_font("font").get_multiline_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34.0; var w := minf(1040.0, minf(root.size.x - 40.0, need))
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if need > w else TextServer.AUTOWRAP_OFF          # (a wrapping label stays as tall as the last one was)
''')
f.save()
