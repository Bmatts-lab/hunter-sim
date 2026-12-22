import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
t = F('autotest.gd')
t.rep('''		player.yaw = atan2(-d.x, -d.z); player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	player.set_stance("crouch"); await _wait(30) ''', '''		player.yaw = atan2(-d.x, -d.z) - weapons.sway.x; player.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - weapons.sway.y - weapons.recoil          # the ballistics are tested, not a lucky moment
	player.set_stance("crouch"); await _wait(30) ''')
t.rep('_check(Time.get_ticks_usec() - t0 < 30000, "saving the world doesn\'t stall the game")', 'var took := (Time.get_ticks_usec() - t0) / 1000.0; var t1 := Time.get_ticks_usec(); an.save_world(); _check(took < 30.0, "saving the world doesn\'t stall the game (%.0f ms, of which gathering it %.0f)" % [took, (Time.get_ticks_usec() - t1) / 1000.0])')
t.save()
