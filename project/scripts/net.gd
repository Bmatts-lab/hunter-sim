extends Node
class_name Net
## Co-op multiplayer (see MULTIPLAYER_PLAN.md). One player hosts, friends join by address.
## The host runs the world (time, weather, wind) and every animal; each player runs their own hunter and
## their own save. Hunters' states are relayed through the host; animals stream from the host as puppets.

signal status_changed(text: String)

const PORT := 24565
const MAX_PEERS := 7                 # plus the host = 8 hunters
const ANIM_NAMES := ["Stand_Eating_01", "Stand_Idle_02", "Stand_Breathing_01", "Lying_Breathing_01", "Walk", "Trot", "Run", "Sprint",
	"Death_Stand_R01", AnimalManager.TURKEY_WALK, AnimalManager.TURKEY_STRUT,
	"Wolf|Wolf_WalkFast_F", "Wolf|Wolf_Howl", "Fox|Fox_WalkFast_F", "Fox|Fox_Stand", "Fox|Fox_Howl", "Racoon_Walk", "Racoon_Idle", "Racoon_StandUp-Idle",
	"metarig|walk", "metarig|run", "metarig|idle", "metarig|eating", "metarig|idle_001",
	"gait_trot", "gait_gallop", "collapse_l", "collapse_r", "stand_square"]
const STATES := ["graze", "alert", "flee", "wounded", "dead"]

var m                                # the main scene
var active := false
var is_host := false
var my_id := 1
var peers := {}                      # peer id -> {name, ready, hunter (RemoteHunter or null)}
var status := ""
var external_ip := ""
## What the host knows about how friends can reach it; shown in the Multiplayer menu.
## upnp: "asking", "open", "no_router" or "refused"; public: the address the internet sees ("" until known)
var reach := {"upnp": "", "public": "", "router_ip": ""}
var _upnp: UPNP = null
var _upnp_thread: Thread = null
var _send_t := 0.0
var _world_t := 0.0
var _anim_t := 0.0
var _anim_slow_t := 0.0
var _join_addr := ""

func _set_status(t: String) -> void:
	status = t; status_changed.emit(t); print("net: ", t)

static func version() -> String: return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
func my_name() -> String: return str(Game.settings.get("player_name", "Hunter")).strip_edges().left(20)
func peer_name(id: int) -> String:
	if id == my_id: return my_name()
	return str(peers.get(id, {}).get("name", "Hunter %d" % id))
func is_client() -> bool: return active and not is_host

# ------------------------------------------------------------ starting and stopping
## Open the game to friends. Call once this player's world is built.
func host() -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PEERS)
	if err != OK:
		_set_status("Could not open port %d (is another copy hosting?)" % PORT); return false
	multiplayer.multiplayer_peer = peer
	active = true; is_host = true; my_id = 1
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected); multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	reach = {"upnp": "asking" if not Game.testing else "", "public": "", "router_ip": ""}
	_host_report()
	if not Game.testing:
		_upnp_thread = Thread.new(); _upnp_thread.start(_upnp_open)
		_ask_public_ip()
	return true

## The host's own address as the internet sees it (asks api.ipify.org, which only replies with that address).
func _ask_public_ip() -> void:
	var http := HTTPRequest.new(); http.timeout = 8.0; add_child(http)
	http.request_completed.connect(func(result, code, _h, body):
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			var ip: String = (body as PackedByteArray).get_string_from_utf8().strip_edges()
			if ip.is_valid_ip_address(): reach.public = ip
		http.queue_free()
		if active and is_host: _host_report())
	http.request("https://api.ipify.org")

## A Tailscale (100.64.0.0/10) address on this PC, if Tailscale is running.
static func tailscale_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("100.") and a.count(".") == 3:
			var b := int(a.get_slice(".", 1))
			if b >= 64 and b <= 127: return a
	return ""

## Carrier-grade NAT: the router's own "internet" address is private or in the shared 100.64/10 block, or differs
## from what the internet sees. Then no port can be opened from home, whatever the router says.
func behind_cgnat() -> bool:
	var r: String = reach.router_ip
	if r == "": return false
	if r.begins_with("10.") or r.begins_with("192.168.") or r.begins_with("172."): return true
	if r.begins_with("100.") and int(r.get_slice(".", 1)) >= 64 and int(r.get_slice(".", 1)) <= 127: return true
	return reach.public != "" and r != reach.public

## The address to give friends: the internet address when the port is open, else Tailscale's, else the home one.
func best_address() -> String:
	var ts := tailscale_address()
	if reach.upnp == "open" and reach.public != "" and not behind_cgnat(): return reach.public
	if ts != "": return ts
	if reach.public != "" and reach.upnp != "no_router" and not behind_cgnat(): return reach.public
	return local_addresses()[0]

## Spells out every way friends can reach this host.
func _host_report() -> void:
	var lines := PackedStringArray()
	lines.append("Hosting on UDP port %d." % PORT)
	var lan := PackedStringArray()
	for a in local_addresses(): if not a.begins_with("100."): lan.append(a)
	if not lan.is_empty(): lines.append("Same house / same Wi-Fi:  %s" % ", ".join(lan))
	var ts := tailscale_address()
	if ts != "": lines.append("Tailscale:  %s   (works from anywhere when your friend is on your tailnet)" % ts)
	match str(reach.upnp):
		"asking": lines.append("Internet:  checking your router…")
		"open":
			if behind_cgnat():
				lines.append("Internet:  your provider shares one internet address between many homes (carrier-grade NAT), so friends can't reach you directly. Use Tailscale (see the README) - or let a friend with an ordinary connection host.")
			else:
				lines.append("Internet:  %s   (your router opened the port - send this to friends)" % (reach.public if reach.public != "" else reach.router_ip))
		"no_router":
			lines.append("Internet:  %s - but your router didn't answer the request to open the port (UPnP is off or unsupported). Forward UDP %d to this PC in your router, or use Tailscale (see the README)." % [reach.public if reach.public != "" else "?", PORT])
		"refused":
			lines.append("Internet:  %s - but your router refused to open port %d. Forward UDP %d to this PC by hand, or use Tailscale (see the README)." % [reach.public if reach.public != "" else "?", PORT, PORT])
	_set_status("\n".join(lines))


func join(address: String) -> bool:
	var host_s := address.strip_edges(); var port := PORT
	if host_s.contains(":"):
		port = int(host_s.get_slice(":", 1)); host_s = host_s.get_slice(":", 0)
	if host_s == "": _set_status("Type the host's address first"); return false
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host_s, port)
	if err != OK: _set_status("Could not start connecting (%s)" % error_string(err)); return false
	multiplayer.multiplayer_peer = peer
	active = true; is_host = false; _join_addr = address
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected); multiplayer.connection_failed.connect(_on_failed)
		multiplayer.server_disconnected.connect(_on_server_gone)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_set_status("Connecting to %s:%d…" % [host_s, port])
	return true

func leave() -> void:
	if not active: return
	if _upnp != null: _upnp.delete_port_mapping(PORT, "UDP")
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for id in peers: if peers[id].get("hunter"): peers[id].hunter.queue_free()
	peers.clear(); active = false; is_host = false; Season.host = ""
	_set_status("")

func _exit_tree() -> void:
	if _upnp_thread != null: _upnp_thread.wait_to_finish()
	if _upnp != null: _upnp.delete_port_mapping(PORT, "UDP")

static func local_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) >= 16 and int(a.get_slice(".", 1)) <= 31) or a.begins_with("25.") or a.begins_with("100."):
			out.append(a)
	if out.is_empty(): out.append("127.0.0.1")
	return out

## Ask the router to forward the port (UPnP), so friends over the internet can reach the host. Runs on a thread.
func _upnp_open() -> void:
	var u := UPNP.new()
	if u.discover(2000, 2) != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		call_deferred("_upnp_done", "no_router", ""); return
	var ext := u.query_external_address()
	if u.add_port_mapping(PORT, PORT, "Hunter Sim", "UDP") != UPNP.UPNP_RESULT_SUCCESS:
		call_deferred("_upnp_done", "refused", ext); return
	_upnp = u
	call_deferred("_upnp_done", "open", ext)

func _upnp_done(result: String, router_ip: String) -> void:
	reach.upnp = result; reach.router_ip = router_ip; external_ip = router_ip
	if active and is_host: _host_report()

# ------------------------------------------------------------ handshake
## Loading a reserve freezes the game for several seconds at a time; don't let ENet drop the link meanwhile.
func _patient(peer_id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null: return
	var pp := mp.get_peer(peer_id)
	if pp: pp.set_timeout(64, 60000, 120000)

func _on_connected() -> void:
	my_id = multiplayer.get_unique_id()
	_patient(1)
	_set_status("Connected. Checking versions…")
	_hello.rpc_id(1, my_name(), version())

func _on_failed() -> void:
	active = false
	_set_status("Could not reach %s.\n- Check the address (the host sees it in their Multiplayer menu) and that they are in a hunt.\n- Over the internet the host's router must let UDP port %d in; if theirs can't, use Tailscale (see the README) and join with their 100.x address.\n- You both need the same game version (%s)." % [_join_addr, PORT, version()])
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func _on_server_gone() -> void:
	_set_status("The host left the game.")
	active = false; Season.host = ""
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	m.on_host_left()

func _on_peer_connected(id: int) -> void:
	if is_host:
		peers[id] = {"name": "Hunter %d" % id, "ready": false, "hunter": null}
		_patient(id)

func _on_peer_disconnected(id: int) -> void:
	if not peers.has(id): return
	var n: String = peers[id].name
	print("net: %s (peer %d) disconnected" % [n, id])
	if peers[id].get("hunter"): peers[id].hunter.queue_free()
	peers.erase(id)
	if m.stands: m.stands.take_all(id)
	m.hud.chat_line("", "%s left the hunt" % n)

@rpc("any_peer", "call_remote", "reliable")
func _hello(pname: String, ver: String) -> void:
	if not is_host: return
	var id := multiplayer.get_remote_sender_id()
	if ver != version():
		_rejected.rpc_id(id, "The host has Hunter Sim v%s and you have v%s. Both players need the same version." % [version(), ver])
		get_tree().create_timer(1.0).timeout.connect(func(): if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	peers[id] = {"name": pname.strip_edges().left(20) if pname.strip_edges() != "" else "Hunter %d" % id, "ready": false, "hunter": null}
	var roster := {1: my_name()}
	for pid in peers: roster[pid] = peers[pid].name
	_welcome.rpc_id(id, Reserve.id, world_state(), roster)
	for pid in peers:
		if pid != id: _peer_added.rpc_id(pid, id, peers[id].name)
	m.hud.chat_line("", "%s joined the hunt" % peers[id].name)

@rpc("authority", "call_remote", "reliable")
func _rejected(why: String) -> void:
	_set_status(why)
	leave()

@rpc("authority", "call_remote", "reliable")
func _welcome(reserve_id: String, ws: Dictionary, roster: Dictionary) -> void:
	for pid in roster:
		if int(pid) != my_id: peers[int(pid)] = {"name": roster[pid], "ready": true, "hunter": null}
	_set_status("Joined %s's hunt on %s. Loading…" % [roster.get(1, "the host"), Reserve.DEFS.get(reserve_id, {}).get("name", reserve_id)])
	m.join_world(reserve_id, ws)

@rpc("authority", "call_remote", "reliable")
func _peer_added(id: int, pname: String) -> void:
	peers[id] = {"name": pname, "ready": false, "hunter": null}
	m.hud.chat_line("", "%s joined the hunt" % pname)

## A joining player has built the world: send them every animal.
@rpc("any_peer", "call_remote", "reliable")
func _in_world() -> void:
	if not is_host: return
	var id := multiplayer.get_remote_sender_id()
	if not peers.has(id): return
	peers[id].ready = true
	_animal_snapshot.rpc_id(id, m.animals.snapshot())
	_world.rpc_id(id, world_state())

@rpc("authority", "call_remote", "reliable")
func _animal_snapshot(list: Array) -> void:
	m.animals.load_snapshot(list)
	_set_status("In %s's hunt" % peer_name(1))
	m.on_joined()

# ------------------------------------------------------------ world: time, weather, wind
func world_state() -> Dictionary:
	var w = m.world; var wd = m.wind
	return {"time": w.time_of_day, "cover": w.cover, "cover_t": w.cover_target, "clock": m.animals.tracks.clock if m.animals and m.animals.tracks else 0.0,
		"wa": wd.angle, "wta": wd.target_angle, "wb": wd.base, "wtb": wd.target_base, "wt": wd.t, "day": float(Game.settings.day_minutes), "wx": w.weather.pack(), "season": Season.id()}

@rpc("authority", "call_remote", "reliable")
func _world(ws: Dictionary) -> void:
	apply_world(ws)

func apply_world(ws: Dictionary) -> void:
	if m.reading: return                                                # (the clock is somewhere else while a trail camera's card is read)
	if m.world == null or m.wind == null or not m.started: return     # still loading: the welcome copy is applied on arrival
	var w = m.world; var wd = m.wind
	# small drift is eased away; a jump (the host rested) is taken at once
	var dt_h: float = wrapf(float(ws.time) - w.time_of_day, -12.0, 12.0)
	w.time_of_day = fposmod(w.time_of_day + (dt_h if absf(dt_h) > 0.05 else dt_h * 0.5), 24.0)
	w.cover = ws.cover; w.cover_target = ws.cover_t; w.weather.frozen = false; w._weather_t = 1e9
	w.weather.unpack(ws.get("wx", []))
	if Season.host != str(ws.get("season", "")): Season.host = str(ws.get("season", "")); m.new_season()
	wd.angle = ws.wa; wd.target_angle = ws.wta; wd.base = ws.wb; wd.target_base = ws.wtb; wd.t = ws.wt; wd.change = 1e9
	m.day_minutes_override = ws.day
	if m.animals and m.animals.tracks and absf(float(ws.clock) - m.animals.tracks.clock) > 0.05: m.animals.tracks.clock = ws.clock

# ------------------------------------------------------------ every frame
func tick(dt: float) -> void:
	if not active or m.player == null: return
	# my hunter, 15 times a second, to everyone (the host relays)
	_send_t -= dt
	if _send_t <= 0.0 and (is_host or m.joined):
		_send_t = 1.0 / 15.0
		_p.rpc(_pack_me())
	if not is_host: return
	_world_t -= dt
	if _world_t <= 0.0 and not m.reading:
		_world_t = 1.0
		var ws := world_state()
		for id in peers:
			if peers[id].ready: _world.rpc_id(id, ws)
	# animals: 10 Hz within 800 m of each hunter, 2 Hz for the rest of the reserve
	_anim_t -= dt; _anim_slow_t -= dt
	var fast := _anim_t <= 0.0; var slow := _anim_slow_t <= 0.0
	if fast: _anim_t = 0.1
	if slow: _anim_slow_t = 0.5
	if fast or slow:
		for id in peers:
			var pr: Dictionary = peers[id]
			if not pr.ready or pr.hunter == null: continue
			var data: PackedFloat32Array = m.animals.pack_states(pr.hunter.global_position, fast, slow)
			if data.size() > 0: _animals.rpc_id(id, data)

func _pack_me() -> PackedFloat32Array:
	var p: Hunter = m.player
	var flags := (1 if p.moving else 0) | (2 if p.running else 0) | (4 if p.perch != null else 0) | (8 if p.flashlight.visible else 0)
	var q = p.riding
	if q != null: flags |= RemoteHunter.RIDING
	var item := 0
	if m.weapons:
		var it: Dictionary = m.weapons.current
		var key: String = str(it.def.model) if it.kind == "weapon" else ("binoculars" if it.kind == "camera" else str(it.kind))    # weapons by model (rifle, shotgun, bow...)
		item = RemoteHunter.ITEMS.find(key) + 1
		if m.weapons.aiming: flags |= RemoteHunter.AIMING
	return PackedFloat32Array([p.global_position.x, p.global_position.y, p.global_position.z, p.yaw, p.pitch,
		["stand", "crouch", "prone"].find(p.stance), flags, p.noise, p.visibility, p.scent_factor(), item, p.eye,
		p.noise_reach, q.heading if q != null else 0.0, q.speed if q != null else 0.0, q.steer if q != null else 0.0])

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _p(s: PackedFloat32Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == my_id or s.size() < 12 or m.world == null: return
	if not peers.has(id): peers[id] = {"name": "Hunter %d" % id, "ready": true, "hunter": null}
	var pr: Dictionary = peers[id]
	if pr.hunter == null:
		pr.hunter = RemoteHunter.new(); pr.hunter.pname = pr.name; pr.hunter.world = m.world; pr.hunter.sfx = m.sfx
		m.add_child(pr.hunter)
	pr.hunter.receive(s)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _animals(data: PackedFloat32Array) -> void:
	if m.animals: m.animals.apply_states(data)

## Hunters other than me, for animal senses (host) and the map.
func remote_hunters() -> Array:
	var out := []
	for id in peers:
		if peers[id].get("hunter") != null and is_instance_valid(peers[id].hunter): out.append(peers[id].hunter)
	return out

# ------------------------------------------------------------ hunting events
## Client -> host: a shot was fired (animals hear it); everyone else hears it too.
func send_shot(origin: Vector3, loud: float, kind := "gun") -> void:
	_shot.rpc(origin, loud, kind)

@rpc("any_peer", "call_remote", "reliable")
func _shot(origin: Vector3, loud: float, kind: String) -> void:
	if is_host and not kind.begins_with("range:"): m.animals.on_gunshot(origin, loud, kind == "quiet")
	m.remote_gunshot(origin, kind)

## Client -> host: my bullet struck animal `nid`.
func send_hit(nid: int, zones: Array, energy: float, from: Vector3, cut: float) -> void:
	var zs := []
	for z in zones: zs.append({"name": z.name, "type": z.type, "bleed": z.bleed})
	_hit.rpc_id(1, nid, zs, energy, from, cut)

@rpc("any_peer", "call_remote", "reliable")
func _hit(nid: int, zones: Array, energy: float, from: Vector3, cut: float) -> void:
	if not is_host: return
	var a = m.animals.by_id.get(nid)
	if a == null or a.dead: return
	if a.shooter == 0: a.shooter = multiplayer.get_remote_sender_id()
	a.apply_hit(zones, energy, from, cut)

## Client -> host: blew a game call at pos.
func send_call(id: String, pos: Vector3) -> void: _call.rpc_id(1, id, pos)

@rpc("any_peer", "call_remote", "reliable")
func _call(id: String, pos: Vector3) -> void:
	if is_host: m.animals.on_call(id, pos)

## Host -> everyone: an animal event (alarm snort, hooves, a call, spooked, died, blood, removed, spawned).
func animal_event(kind: String, nid: int, data = null) -> void:
	if is_host and active: _a_event.rpc(kind, nid, data)

@rpc("authority", "call_remote", "reliable")
func _a_event(kind: String, nid: int, data) -> void:
	if m.animals: m.animals.on_net_event(kind, nid, data)

## Harvested by this player: the host takes the carcass away for everyone.
func send_harvested(nid: int) -> void:
	if is_host: m.animals.remove_by_id(nid)
	else: _harvested.rpc_id(1, nid)

@rpc("any_peer", "call_remote", "reliable")
func _harvested(nid: int) -> void:
	if is_host: m.animals.remove_by_id(nid)

# ------------------------------------------------------------ blinds and tree stands
## Tell the others about mine: set up at [x, z, yaw], or packed away ([]). Everyone draws everyone's.
func send_hide(kind: String, at: Array) -> void:
	if active: _hide.rpc(kind, at)

@rpc("any_peer", "call_remote", "reliable")
func _hide(kind: String, at: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if m.stands == null or not kind in ["blind", "stand"]: return
	if at.size() == 3: m.stands.put(id, kind, [float(at[0]), float(at[1]), float(at[2])], peer_name(id))
	else: m.stands.take(id, kind)

## A hunter has just arrived: he shows his and asks for ours.
func swap_hides() -> void:
	for k in m.stands.sets: if m.stands.sets[k].owner == 0: _hide.rpc(m.stands.sets[k].kind, m.stands.sets[k].at)
	_show_hides.rpc()

@rpc("any_peer", "call_remote", "reliable")
func _show_hides() -> void:
	var id := multiplayer.get_remote_sender_id()
	if m.stands == null: return
	for k in m.stands.sets: if m.stands.sets[k].owner == 0: _hide.rpc_id(id, m.stands.sets[k].kind, m.stands.sets[k].at)
	if is_host and m.signs != null: _signs.rpc_id(id, m.signs.save())

## The rubs and scrapes, for a hunter who has just arrived.
@rpc("authority", "call_remote", "reliable")
func _signs(list: Array) -> void:
	if m.signs != null: m.signs.put(list)

# ------------------------------------------------------------ chat
func send_chat(text: String) -> void:
	text = text.strip_edges().left(200)
	if text == "": return
	m.hud.chat_line(my_name(), text)
	if active: _chat.rpc(my_name(), text)

@rpc("any_peer", "call_remote", "reliable")
func _chat(from: String, text: String) -> void:
	m.hud.chat_line(from.left(20), text.left(200))

## Host -> one player or everyone: a short notice on screen.
@rpc("authority", "call_remote", "reliable")
func _notice(text: String) -> void:
	m.hud.show_toast(text, 5.0)

func notice_all(text: String) -> void:
	if is_host and active: _notice.rpc(text)
