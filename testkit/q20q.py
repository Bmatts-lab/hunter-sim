from pl import F
f = F('hud.gd')
f.rep('''	toast.set_deferred("offset_bottom", toast.offset_top)          # and only as tall, now that it has wrapped at its new width
''', '')
f.rep('''func _process_inner(dt: float) -> void:
''', '''func _process_inner(dt: float) -> void:
	if toast.size.y > toast.get_combined_minimum_size().y + 1.0: toast.offset_bottom = toast.offset_top          # only as tall as its text, once that has wrapped at its new width
''')
f.save()
f = F('autotest.gd')
f.rep('''await _shot("a1_%s_use" % id); await _wait(8);''', '''await _shot("a1_%s_use" % id); _check(m.hud.toast.size.y <= m.hud.toast.get_line_count() * 30.0 + 16.0, "the message box is as tall as its text (%d lines, %.0f px)" % [m.hud.toast.get_line_count(), m.hud.toast.size.y]); await _wait(8);''')
f.save()
