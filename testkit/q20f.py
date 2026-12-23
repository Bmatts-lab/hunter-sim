from pl import F
f = F('audio.gd'); f.rep('var fall := r.randf_range(75.0, 130.0) * (0.6 + f / 3000.0)', 'var fall: float = r.randf_range(75.0, 130.0) * (0.6 + f / 3000.0)'); f.save()
f = F('buck_sign.gd'); f.rep('var p := c + Vector3(sin(a), 0, cos(a)) * (fit[2]', 'var p: Vector3 = c + Vector3(sin(a), 0, cos(a)) * (fit[2]'); f.save()
f = F('trailcam.gd')
f.rep('	var to := p - c.pos; to.y = 0.0; var d := to.length()', '	var to: Vector3 = p - c.pos; to.y = 0.0; var d := to.length()')
f.rep('		var d := Vector2(c.pos.x - p.x, c.pos.z - p.z).length()', '		var d: float = Vector2(c.pos.x - p.x, c.pos.z - p.z).length()')
f.save()
