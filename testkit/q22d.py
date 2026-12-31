p='project/scripts/trophy_room.gd'; s=open(p,encoding='utf-8').read()
def r(a,b,n=1):
    global s
    assert a in s,a[:70]; s=s.replace(a,b,n)
r("	# the door, and a window in each gable end with the country behind it\n	var z := HZ - 0.15\n","	# the door, and a window in each gable end with the country behind it\n	var z := HZ - 0.15\n	things.append({\"at\": Vector3(0, 1.35, z), \"r\": 0.6, \"door\": true})\n")
r('''	if at == null: return
	var img''','''	if at == null: return
	if at.has("door"): leave(); return
	var img''')
r('''	if at == null or at.has("photo"): return''','''	if at == null or at.has("photo") or at.has("door"): return''')
r('''	if at != null:
		_cap.text''','''	if at != null and at.has("door"):
		_cap.text = ""; _sub.text = ""; _keys.text = Controls.t("[{interact}]  Back to the lodge")
	elif at != null:
		_cap.text''')
r('''or e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); leave(); return''','''or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _open != null: use()                                 # first the photo, then the room
		else: leave()
		return''')
open(p,'w',encoding='utf-8',newline='\n').write(s)
p='project/scripts/autotest.gd'; s=open(p,encoding='utf-8').read()
r('''room.pitch = 0.06; await _wait(30); await _shot("he_menu"); room.leave(); await _wait(5)''','''room.pitch = 0.06; await _wait(30); await _shot("he_menu"); room.leave(); await _wait(5)
	# one hand on the mouse: hold to walk, click to use, and out by the door
	Controls.set_option("one_hand", "mouse"); hud.visit_hall(); room = hud.hall; await _wait_until(func(): return room.ready_to_walk, 30.0)
	room.pos = Vector3(3.4, TrophyRoom.EYE, 3.2); room.yaw = 0.0; room.pitch = 0.0; await _wait(4); _mb(1, true); await _wait(70); _mb(1, false); await _wait(4)
	_check(room.pos.z < 2.6, "one hand: holding the button walks (z %.2f)" % room.pos.z); var z1: float = room.pos.z; await _wait(20); _check(absf(room.pos.z - z1) < 0.01, "one hand: letting go stops")
	room.pos = Vector3(0, TrophyRoom.EYE, 3.0); room.yaw = PI; await _wait(4); _check(room.at != null and room.at.has("door"), "one hand: at the door: " + room._keys.text); await _click(1); await _wait(8)
	_check(hud.hall == null and hud.lodge.visible, "one hand: a click on the door leaves"); Controls.set_option("one_hand", "off"); await _wait(3)''')
open(p,'w',encoding='utf-8',newline='\n').write(s)
