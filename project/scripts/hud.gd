extends CanvasLayer
class_name HUD
## All 2D UI: in-game HUD, scope/binocular overlays, handheld map device, harvest screen and menus.

signal start_pressed
signal settings_changed
signal harvest_closed
signal waypoint_set(pos)
signal time_pick(hour)
signal travel(reserve_id)        # start or switch to another reserve
signal lodge_changed             # bought something or changed the loadout
signal lodge_closed
signal device_closed             # the map's Close button
signal rest_until(hour)
signal reset_game(what)          # "animals" or "all"
signal fast_travel(point)
signal mp_host
signal mp_join(address)
signal mp_leave
signal chat_sent(text)
signal walk_pressed(on)          # walk and watch (true) or an ordinary hunt
signal lesson_pressed(id)

const ACCENT := Color(0.91, 0.64, 0.24)
const PANEL := Color(0.06, 0.08, 0.07, 0.72)
const MUTED := Color(0.66, 0.7, 0.67)

var state := {}          # filled every frame by main: heading, wind, time, player, weapons, cash, prompt, waypoint, bino_range
var root: Control
var hud: Control
var compass: Compass
var wind_rose: WindRose
var stance_icon: StanceIcon
var clock: Label
var cash_lbl: Label
var noise_bar: ProgressBar
var vis_bar: ProgressBar
var hotbar: HBoxContainer
var weapon_name: Label
var ammo: Label
var crosshair: ColorRect
var thermal_rect: ColorRect      # the heat picture, under the scope ring
var scope: ScopeOverlay
var binos: ScopeOverlay
var zoom_lbl: Label
var range_lbl: Label
var prompt: Label
var toast: Label
var toast_t := 0.0
var hitmark: Label
var hit_t := 0.0
var device: PanelContainer
var map_view: MapView
var log_box: RichTextLabel
var harvest_panel: PanelContainer
var harvest_body: RichTextLabel
var harvest_pics: VBoxContainer
var harvest_caption := ""
var photo_rect: TextureRect
var photo_wait: Label
var card_view: Trophy.CardView
var card_next: Button
var viewer: ColorRect
var viewer_pic: TextureRect
var viewer_cap: Label
var menu: Control
var menu_main: VBoxContainer
var menu_settings: VBoxContainer
var start_btn: Button
var season_pick: OptionButton
var cam_view: CamView           # a trail camera's pictures
var loading: Label
var bank_lbl: Label
var bow_sight: BowSight
var range_card: RangeCard
var status_lbl: Label
var lodge: PanelContainer
var lodge_tabs: TabContainer
var lodge_title: Label
var lodge_cash: Label
var shop_list: VBoxContainer
var shop_cat := 0
var loadout_box: VBoxContainer
var trophy_box: RichTextLabel
var photo_head: HBoxContainer
var photo_grid: HFlowContainer
var mount_box: VBoxContainer
var hall: TrophyRoom              # he is walking about in the trophy room
var _thumbs := {}                # photo file -> small texture, loaded when the Trophy Room is first opened
var travel_box: VBoxContainer
var lodge_in_world := false
var lodge_points := []
var reserve_cards := {}
var picked_reserve := ""
var ht_status: Label
var sub_lbl: Label
var net                    # Net (multiplayer)
var menu_mp: VBoxContainer
var mp_status: Label
var mp_buttons := {}
var chat_box: VBoxContainer
var chat_edit: LineEdit
var chat_open := false

func _ready() -> void:
	layer = 10
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.theme = _theme()
	_build_hud()
	_build_device()
	_build_harvest()
	_build_menu()
	_build_lodge()
	_build_chat()
	quiz = Lessons.Quiz.new(); root.add_child(quiz)
	quick = QuickMenu.new(); root.add_child(quick)
	pad_tip = _label("", 15, MUTED); pad_tip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); pad_tip.offset_top = -30; pad_tip.offset_bottom = -8
	pad_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pad_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(pad_tip)
	Controls.hints_changed.connect(_hints); _hints()

# ------------------------------------------------------------------ theme
func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	var sb := StyleBoxFlat.new(); sb.bg_color = PANEL; sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1); sb.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", sb)
	var bn := StyleBoxFlat.new(); bn.bg_color = Color(1, 1, 1, 0.06); bn.border_color = Color(1, 1, 1, 0.15); bn.set_border_width_all(1); bn.set_content_margin_all(12)
	var bh := bn.duplicate(); bh.border_color = ACCENT
	t.set_stylebox("normal", "Button", bn); t.set_stylebox("hover", "Button", bh); t.set_stylebox("pressed", "Button", bh)
	# what the controller or the arrow keys are on: an orange frame (never shown for a mouse click)
	var fo := StyleBoxFlat.new(); fo.draw_center = false; fo.border_color = ACCENT; fo.set_border_width_all(3); fo.set_expand_margin_all(2)
	for c in ["Button", "OptionButton", "CheckBox", "HSlider", "LineEdit", "TabBar"]: t.set_stylebox("focus", c, fo)
	for st in ["pressed", "hover_pressed"]: t.set_stylebox(st, "CheckBox", bn)          # ticked is not the same as picked
	t.set_font_size("font_size", "Button", 18)
	var pb := StyleBoxFlat.new(); pb.bg_color = Color(1, 1, 1, 0.12)
	var pf := StyleBoxFlat.new(); pf.bg_color = ACCENT
	t.set_stylebox("background", "ProgressBar", pb); t.set_stylebox("fill", "ProgressBar", pf)
	return t

func _label(text: String, size := 16, color := Color.WHITE) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7)); l.add_theme_constant_override("shadow_offset_y", 1)
	return l

func _panel(at: Control.LayoutPreset) -> PanelContainer:
	var p := PanelContainer.new(); p.set_anchors_and_offsets_preset(at, Control.PRESET_MODE_MINSIZE, 16)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grow(p, at)
	return p

## Make controls anchored to the right/bottom grow inwards as their content is added.
func _grow(c: Control, at: Control.LayoutPreset) -> void:
	if at in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_RIGHT]: c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if at in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]: c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if at in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM, Control.PRESET_CENTER]: c.grow_horizontal = Control.GROW_DIRECTION_BOTH

# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	root.add_child(hud)
	thermal_rect = ColorRect.new(); thermal_rect.set_anchors_preset(Control.PRESET_FULL_RECT); thermal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thermal_rect.material = Thermal.screen_material(); thermal_rect.visible = false; hud.add_child(thermal_rect)
	scope = ScopeOverlay.new(); scope.mode = 0; scope.hud = self; hud.add_child(scope)
	bow_sight = BowSight.new(); bow_sight.hud = self; hud.add_child(bow_sight)
	binos = ScopeOverlay.new(); binos.mode = 1; hud.add_child(binos)
	finder = Viewfinder.new(); hud.add_child(finder)
	flash = ColorRect.new(); flash.color = Color(1, 1, 1, 0); flash.set_anchors_preset(Control.PRESET_FULL_RECT); flash.mouse_filter = Control.MOUSE_FILTER_IGNORE; flash.visible = false; hud.add_child(flash)
	zoom_lbl = _label("", 15, MUTED); zoom_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 110); _grow(zoom_lbl, Control.PRESET_BOTTOM_RIGHT); hud.add_child(zoom_lbl)
	range_lbl = _label("", 19, Color(0.85, 0.93, 1)); range_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); range_lbl.position.y -= 150
	range_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; range_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH; hud.add_child(range_lbl)

	compass = Compass.new(); compass.hud = self
	compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); compass.custom_minimum_size = Vector2(560, 36)
	compass.size = Vector2(560, 36); compass.position = Vector2(-280, 14); hud.add_child(compass)

	var tl := _panel(Control.PRESET_TOP_LEFT); var tlv := VBoxContainer.new(); tl.add_child(tlv); hud.add_child(tl)
	clock = _label("06:00", 20); cash_lbl = _label("$0", 15, Color(0.5, 0.85, 0.42)); tlv.add_child(clock); tlv.add_child(cash_lbl)

	var tr := _panel(Control.PRESET_TOP_RIGHT); hud.add_child(tr)
	wind_rose = WindRose.new(); wind_rose.hud = self; wind_rose.custom_minimum_size = Vector2(100, 122); tr.add_child(wind_rose)

	var bl := _panel(Control.PRESET_BOTTOM_LEFT); hud.add_child(bl)
	var blh := HBoxContainer.new(); blh.add_theme_constant_override("separation", 14); bl.add_child(blh)
	stance_icon = StanceIcon.new(); stance_icon.hud = self; stance_icon.custom_minimum_size = Vector2(40, 52); blh.add_child(stance_icon)
	var meters := VBoxContainer.new(); blh.add_child(meters)
	for pair in [["NOISE", "noise"], ["VISIBILITY", "vis"]]:
		meters.add_child(_label(pair[0], 11, MUTED))
		var b := ProgressBar.new(); b.custom_minimum_size = Vector2(130, 7); b.show_percentage = false; b.max_value = 1.0
		meters.add_child(b)
		if pair[1] == "noise": noise_bar = b
		else:
			vis_bar = b
			var f := StyleBoxFlat.new(); f.bg_color = Color(0.62, 0.83, 1.0); b.add_theme_stylebox_override("fill", f)

	range_card = RangeCard.new(); range_card.hud = self; range_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	range_card.offset_left = -246; range_card.offset_top = 176; range_card.offset_right = -16; range_card.offset_bottom = 460; hud.add_child(range_card)
	hotbar = HBoxContainer.new(); hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 16)
	hotbar.add_theme_constant_override("separation", 6); _grow(hotbar, Control.PRESET_CENTER_BOTTOM)
	hud.add_child(hotbar)

	var br := _panel(Control.PRESET_BOTTOM_RIGHT); hud.add_child(br)
	var brv := VBoxContainer.new(); br.add_child(brv)
	weapon_name = _label("", 12, MUTED); weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo = _label("", 28); ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	brv.add_child(weapon_name); brv.add_child(ammo)

	crosshair = ColorRect.new(); crosshair.color = Color(1, 1, 1, 0.85); crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER); crosshair.position = Vector2(-2, -2); crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(crosshair)
	hitmark = _label("✕", 30); hitmark.set_anchors_and_offsets_preset(Control.PRESET_CENTER); hitmark.visible = false; hud.add_child(hitmark)

	prompt = _label("", 17); prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER); prompt.position.y += 90
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH; hud.add_child(prompt)
	status_lbl = _label("", 14, Color(0.7, 0.9, 1.0)); status_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	status_lbl.position.y -= 96; status_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN; hud.add_child(status_lbl)
	toast = _label("", 19); toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); toast.position.y = 180
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; toast.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(toast)
	_backed(prompt); _backed(toast); _backed(status_lbl); toast.modulate.a = 0.0

func _backed(l: Label) -> void:
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.03, 0.05, 0.04, 0.55); sb.set_corner_radius_all(5); sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 6; sb.content_margin_bottom = 7
	l.add_theme_stylebox_override("normal", sb)

func set_hotbar(items: Array, index: int) -> void:
	for c in hotbar.get_children(): c.queue_free()
	for i in items.size():
		var it: Dictionary = items[i]
		var p := PanelContainer.new(); p.custom_minimum_size = Vector2(88, 58)
		if i == index:
			var sb := StyleBoxFlat.new(); sb.bg_color = PANEL; sb.border_color = ACCENT; sb.set_border_width_all(1); sb.border_width_bottom = 3
			p.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new(); p.add_child(v)
		v.add_child(_label(str((i + 1) % 10), 12, ACCENT))
		var n := _label(it.name, 13, Color.WHITE if i == index else MUTED)
		v.add_child(n)
		hotbar.add_child(p)

func show_toast(msg: String, secs := 2.5) -> void:
	toast.text = Controls.t(msg); toast.modulate.a = 1.0 if msg != "" else 0.0; toast_t = secs
	# as wide as it needs to be; long ones wrap instead of running off a small screen
	var need: float = toast.get_theme_font("font").get_multiline_string_size(toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34.0; var w := minf(1040.0, minf(root.size.x - 40.0, need))
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if need > w else TextServer.AUTOWRAP_OFF          # (a wrapping label stays as tall as the last one was)
	toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.offset_bottom = toast.offset_top

func hit_marker() -> void:
	hitmark.visible = true; hit_t = 0.25

func show_hud(on: bool) -> void:
	hud.visible = on

var prof_us := 0
func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_nav(dt)
	_process_inner(dt)
	prof_us += Time.get_ticks_usec() - _t0

func _process_inner(dt: float) -> void:
	if state.is_empty() or not hud.visible: return
	var h := int(state.time) % 24; var m := int(fmod(state.time, 1.0) * 60.0)
	clock.text = "%02d:%02d" % [h, m]
	cash_lbl.text = "$%s" % _money(state.cash)
	cash_lbl.visible = not Game.peaceful and Game.lesson == ""
	if flash_t > 0.0: flash_t -= dt; flash.color.a = clampf(flash_t / 0.16, 0.0, 1.0) * 0.8; flash.visible = flash_t > 0.0
	noise_bar.value = state.player.noise; vis_bar.value = state.player.visibility
	var ws = state.weapons; var it: Dictionary = ws.current
	var is_bow: bool = it.kind == "weapon" and it.def.kind == "bow"
	if it.kind == "weapon":
		var aid: String = it.def.ammo[it.ammo_i]
		weapon_name.text = it.def.name + ("  ·  " + Catalog.AMMO[aid].short if it.def.ammo.size() > 1 else "") + ("  — reloading" if ws.reloading > 0.0 else "")
		ammo.text = "%d / %d" % [it.mag, maxi(0, Game.ammo(aid) - it.mag)]
	elif it.kind == "spray":
		weapon_name.text = "Scent Eliminator"; ammo.text = "%d left" % Game.uses("scent_spray")
	elif it.kind == "call":
		weapon_name.text = Catalog.GEAR[it.id].name; ammo.text = Controls.label("fire")
	elif it.kind == "camera":
		weapon_name.text = "Camera"; ammo.text = "%d in the journal" % Game.sightings().size()
	else:
		weapon_name.text = it.name; ammo.text = " "
	var scoped: bool = ws.aim_blend > 0.92 and (it.kind in ["binoculars", "camera"] or (it.kind == "weapon" and it.def.has("zoom")))
	scope.visible = scoped and it.kind == "weapon"
	binos.visible = scoped and it.kind == "binoculars"
	finder.visible = scoped and it.kind == "camera"
	crosshair.visible = not scoped and it.kind == "weapon" and not is_bow
	crosshair.position = state.get("aim_px", root.size / 2.0) - Vector2(2, 2)
	bow_sight.visible = is_bow and ws.draw > 0.2
	status_lbl.text = state.get("status", ""); status_lbl.visible = status_lbl.text != ""
	range_card.visible = state.get("card") != null
	if range_card.visible: range_card.queue_redraw()
	zoom_lbl.visible = scope.visible
	zoom_lbl.text = "%.1fx%s%s" % [ws.scope_zoom, "  ·  holding breath" if ws.holding else ("  ·  out of breath" if ws.winded else ""), "  ·  THERMAL" if ws.thermal_view() else ("  ·  %s: thermal" % Controls.label("thermal") if ws.has_thermal(it) else "")]
	thermal_rect.visible = ws.thermal_view()
	if thermal_rect.visible: thermal_rect.material.set_shader_parameter("t", float(Time.get_ticks_msec() % 100000) * 0.001)
	range_lbl.visible = binos.visible or finder.visible
	var rmax: int = 1500 if Game.owns("binos_rf") else 300
	var rtxt: String = "---" if state.bino_range <= 0 else (Game.dist(state.bino_range) if state.bino_range <= rmax else "beyond " + Game.dist(rmax))
	range_lbl.text = (rtxt if binos.visible else "") + (("\n" + state.bino_id) if state.get("bino_id", "") != "" else "")
	if binos.visible:
		zoom_lbl.visible = true; zoom_lbl.text = "%.0fx" % ws.current.zoom
	elif finder.visible:
		zoom_lbl.visible = true; zoom_lbl.text = "%.1fx  ·  %s takes the picture" % [ws.current.zoom, Controls.label("fire")]
	elif bow_sight.visible:
		zoom_lbl.visible = true; zoom_lbl.text = "Full draw" if ws.draw > 0.98 else "Drawing"
		bow_sight.queue_redraw()
	prompt.text = state.prompt
	prompt.visible = state.prompt != ""
	if toast_t > 0.0:
		toast_t -= dt
		if toast_t < 0.5: toast.modulate.a = maxf(0.0, toast_t / 0.5)
	if hit_t > 0.0:
		hit_t -= dt
		if hit_t <= 0.0: hitmark.visible = false
	compass.queue_redraw(); wind_rose.queue_redraw(); stance_icon.queue_redraw()
	if device.visible: map_view.queue_redraw()

static func _money(v) -> String:
	var s := str(int(v)); var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out; s = s.substr(0, s.length() - 3)
	return s + out

# ------------------------------------------------------------------ device (map)
func _build_device() -> void:
	device = PanelContainer.new(); device.set_anchors_preset(Control.PRESET_CENTER)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.11, 0.14, 0.12); sb.border_color = Color(0.17, 0.19, 0.18); sb.set_border_width_all(12)
	sb.set_corner_radius_all(22); sb.set_content_margin_all(18); sb.shadow_size = 30; sb.shadow_color = Color(0, 0, 0, 0.5)
	device.add_theme_stylebox_override("panel", sb)
	device.visible = false
	root.add_child(device)
	var v := VBoxContainer.new(); device.add_child(v)
	var tabs := TabContainer.new(); tabs.custom_minimum_size = Vector2(760, 800); v.add_child(tabs); device_tabs = tabs; tabs.get_tab_bar().focus_mode = Control.FOCUS_NONE
	var fit := func():          # smaller on a small screen
		tabs.custom_minimum_size.y = clampf(root.size.y - 130.0, 400.0, 800.0)
		device.reset_size(); device.position = (root.size - device.size) / 2.0
	root.resized.connect(fit, CONNECT_DEFERRED); fit.call_deferred()
	map_view = MapView.new(); map_view.hud = self; map_view.name = "Map"; tabs.add_child(map_view)
	tracks_box = RichTextLabel.new(); tracks_box.name = "Tracks"; tracks_box.bbcode_enabled = true; tabs.add_child(tracks_box)
	log_box = RichTextLabel.new(); log_box.name = "Harvest Log"; log_box.bbcode_enabled = true; tabs.add_child(log_box)
	var help := RichTextLabel.new(); help.name = "Controls"; help.bbcode_enabled = true; tabs.add_child(help)
	help_box = help
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 14); v.add_child(bar)
	map_foot = _label("", 13, MUTED); map_foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_foot.size_flags_vertical = Control.SIZE_SHRINK_CENTER; map_foot.clip_text = true; bar.add_child(map_foot)
	var shut := Button.new(); shut.text = "Close"; shut.add_theme_font_size_override("font_size", 14); shut.pressed.connect(func(): device_closed.emit()); bar.add_child(shut)

func toggle_device() -> bool:
	device.visible = not device.visible
	if device.visible:
		device.position = (root.size - device.size) / 2.0
		render_log()
		render_tracks()
		if state.has("player"): map_view.centre_on(state.player.global_position)
	return device.visible

var tracks_box: RichTextLabel
func render_tracks() -> void:
	var tr = state.get("tracks")
	if tr == null or tr.read_log.is_empty():
		tracks_box.text = "[color=#a9b2aa]No tracks read yet.\n\nDeer, elk and bear leave prints wherever they walk. Look for them in meadows, along timber edges and near water. When the prompt appears, press {interact} to read a print: you will see its size, gait, age and direction, and the trail ahead is highlighted in orange so you can follow it. Fresh prints keep lighting up as that deer moves on.[/color]"
		tracks_box.text = Controls.t(tracks_box.text); return
	var t := "[b]Tracks you have read[/b] (newest first)\n\n"
	for i in range(tr.read_log.size() - 1, maxi(-1, tr.read_log.size() - 31), -1): t += tr.read_log[i].line + "\n"
	tracks_box.text = t

func render_log() -> void:
	var hs: Array = Game.profile.harvests
	if hs.is_empty():
		log_box.text = "[color=#a9b2aa]No harvests yet. Get out there.[/color]"; return
	var t := "[table=5][cell][b]Species[/b]  [/cell][cell][b]Weight[/b]  [/cell][cell][b]Score[/b]  [/cell][cell][b]Distance[/b]  [/cell][cell][b]Paid[/b][/cell]"
	for i in range(hs.size() - 1, -1, -1):
		var h: Dictionary = hs[i]
		t += "[cell]%s (%s)  [/cell][cell]%s  [/cell][cell]%s  [/cell][cell]%s  [/cell][cell]$%d[/cell]" % [h.species, h.sex, Game.weight(h.weight), str(h.score), Game.dist(h.distance), int(h.pay)]
	log_box.text = t + "[/table]"

func _controls_text() -> String:
	var ps: String = Controls.bind_set()
	var t := "[table=3][cell][/cell][cell][color=#a9b2aa]Keys and mouse[/color]      [/cell][cell][color=#a9b2aa]Controller[/color][/cell]"
	var row := func(what: String, key: String, pad: String): return "[cell]%s      [/cell][cell][color=#e8a33d]%s[/color]      [/cell][cell][color=#e8a33d]%s[/color][/cell]" % [what, key, pad]
	t += row.call("Walk", "W A S D", "Left stick" if ps == "pad" else "The stick: up, down")
	t += row.call("Look around", "Mouse, arrow keys", "Right stick" if ps == "pad" else "The stick: sideways")
	for a in Controls.ACTIONS:
		if a.id.begins_with("move_") or a.id.begins_with("look_") or a.id.begins_with("slot_") or (a.has("one_hand") and ps == "pad"): continue
		t += row.call(a.name, "Mouse wheel" if a.id in ["next_item", "prev_item"] else Controls.names(a.id, "key"), Controls.names(a.id, ps))
	t += row.call("Belt item 1 to 10", "1 - 0", "-") + row.call("Full screen", "F11", "-")
	return t + "[/table]\n\n[color=#a9b2aa]All of this can be changed under Controls on the main menu, with settings for playing with one hand. Watch the wind arrow: it points where your scent drifts. Deer catch movement far more easily than a still hunter. Aim just behind the front leg, a third of the way up the body, for heart and lungs.[/color]"

# ------------------------------------------------------------------ harvest screen
func _build_harvest() -> void:
	harvest_panel = PanelContainer.new(); harvest_panel.set_anchors_preset(Control.PRESET_CENTER)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.08, 0.1, 0.09, 0.96); sb.border_color = ACCENT; sb.border_width_top = 4; sb.set_content_margin_all(26)
	harvest_panel.add_theme_stylebox_override("panel", sb)
	harvest_panel.visible = false; root.add_child(harvest_panel)
	var cols := HBoxContainer.new(); cols.add_theme_constant_override("separation", 26); harvest_panel.add_child(cols)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); cols.add_child(v)
	harvest_body = RichTextLabel.new(); harvest_body.bbcode_enabled = true; harvest_body.fit_content = true; harvest_body.custom_minimum_size = Vector2(430, 0); harvest_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(harvest_body)
	var b := Button.new(); b.text = "Continue hunting"; v.add_child(b)
	b.pressed.connect(func(): harvest_given = false; harvest_panel.visible = false; harvest_closed.emit())
	give_btn = Button.new(); v.add_child(give_btn)
	give_btn.pressed.connect(func(): harvest_given = true; harvest_panel.visible = false; harvest_closed.emit())
	give_btn.tooltip_text = "Many states have programs like this: hunters bring in a deer, and a butcher prepares it for food banks."
	# the trophy photo over the shot-placement card
	harvest_pics = VBoxContainer.new(); harvest_pics.add_theme_constant_override("separation", 10); cols.add_child(harvest_pics)
	photo_rect = TextureRect.new(); photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo_rect.mouse_filter = Control.MOUSE_FILTER_STOP; photo_rect.tooltip_text = "Click for the full picture"
	photo_rect.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and photo_rect.texture != null: view_photo(photo_rect.texture, harvest_caption))
	photo_wait = _label("Taking the photo…", 14, MUTED); photo_wait.set_anchors_and_offsets_preset(Control.PRESET_CENTER); photo_wait.grow_horizontal = Control.GROW_DIRECTION_BOTH; photo_rect.add_child(photo_wait)
	harvest_pics.add_child(photo_rect)
	card_view = Trophy.CardView.new(); harvest_pics.add_child(card_view)
	card_next = Button.new(); card_next.text = "Next shot"; card_next.add_theme_font_size_override("font_size", 13); card_next.pressed.connect(func(): card_view.next()); harvest_pics.add_child(card_next)
	_build_viewer()

## A photo filling the window; click or Esc puts it away.
func _build_viewer() -> void:
	viewer = ColorRect.new(); viewer.color = Color(0, 0, 0, 0.93); viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); viewer.visible = false; viewer.z_index = 5
	viewer_pic = TextureRect.new(); viewer_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; viewer_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; viewer_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); viewer_pic.offset_bottom = -64; viewer_pic.offset_top = 16; viewer.add_child(viewer_pic)
	viewer_cap = _label("", 17); viewer_cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); viewer_cap.offset_top = -52; viewer_cap.offset_bottom = -20; viewer_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; viewer.add_child(viewer_cap)
	viewer.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: viewer.visible = false)
	root.add_child.call_deferred(viewer)
	cam_view = CamView.new(); root.add_child.call_deferred(cam_view)

func view_photo(tex: Texture2D, caption: String) -> void:
	viewer_pic.texture = tex; viewer_cap.text = caption + "      (%s to close)" % ("click" if not Controls.by_pad else Controls.code_name("b:1")); viewer.visible = true; viewer.move_to_front()

## The photo is ready (null: it couldn't be taken).
func set_photo(tex) -> void:
	photo_rect.texture = tex; photo_wait.visible = tex == null
	if tex == null: photo_wait.text = "No photo"

var harvest_given := false             # the hunter gave the meat to the food pantry
var give_btn: Button
func show_harvest(info: Dictionary) -> void:
	harvest_given = false; var meat: float = info.get("meat", 0.0); give_btn.visible = meat > 0.0
	if meat > 0.0: give_btn.text = "Give the meat to a food pantry: about %d meals  (+$%d)" % [get_parent().meals(meat), roundi(info.pay * get_parent().GIVE_PAY)]
	var t := "[font_size=26][b]%s[/b][/font_size]\n\n" % info.species
	t += "[table=2]"
	for pair in [["SEX", info.sex], ["WEIGHT", Game.weight(info.weight)], ["TROPHY SCORE", info.score_text], ["SHOT DISTANCE", Game.dist(info.distance)],
			["SHOTS TAKEN", str(info.shots)], ["TRACKED", Game.dist(info.tracked)]]:
		t += "[cell][color=#a9b2aa][font_size=12]%s[/font_size][/color]\n[font_size=20]%s[/font_size]          [/cell]" % pair
	t += "[/table]\n\n[color=#a9b2aa]Hit: %s\nTaken with: %s[/color]\n\n" % [info.organs, info.get("weapon", "")]
	t += "[font_size=26][color=%s]%s$%d[/color][/font_size]\n[color=#a9b2aa][font_size=13]%s[/font_size][/color]" % ["#7fc46a" if info.pay >= 0 else "#ff8a66", "+" if info.pay >= 0 else "-", absi(info.pay), info.notes]
	harvest_body.text = t
	harvest_caption = "%s, %s  ·  %s  ·  score %s  ·  %s" % [info.species, info.sex, Game.weight(info.weight), info.score_text, Game.dist(info.distance)]
	photo_rect.texture = null; photo_wait.text = "Taking the photo…"; photo_wait.visible = true
	# as big as the window allows, down to 720p
	var cards: Array = info.get("cards", [])
	var room := root.size - Vector2(430 + 26 * 3 + 40, 52 + 24)
	card_view.visible = cards.size() > 0; card_next.visible = cards.size() > 1
	var tall := room.y - (40.0 if card_next.visible else 0.0) - 10.0
	var pw := clampf(minf(room.x, tall / (0.625 + (0.6 if card_view.visible else 0.0))), 300.0, 640.0)
	photo_rect.custom_minimum_size = Vector2(pw, pw * 0.625); card_view.custom_minimum_size = Vector2(pw, pw * 0.6)
	card_view.show_cards(cards)
	harvest_panel.reset_size()
	harvest_panel.visible = true
	await get_tree().process_frame
	harvest_panel.position = (root.size - harvest_panel.size) / 2.0

# ------------------------------------------------------------------ menu
func _build_menu() -> void:
	menu = ColorRect.new(); menu.color = Color(0.03, 0.05, 0.04, 0.82); menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	var center := CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); menu.add_child(center)
	var ver := _label("v" + str(ProjectSettings.get_setting("application/config/version", "0.0.0")), 14, MUTED)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); ver.offset_left = -160; ver.offset_top = -32; ver.offset_right = -14; ver.offset_bottom = -8
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; menu.add_child(ver)
	# where the hunter is saved: the game's own folder (travels on a thumb drive) or this PC only
	var where := _label("Progress saved in the game folder (Saved)" if Game.data_dir_portable else ("Progress saved on this Mac" if Game.on_mac() else "Progress saved on this PC"), 12, MUTED)
	where.tooltip_text = ProjectSettings.globalize_path(Game.PROFILE_PATH); where.mouse_filter = Control.MOUSE_FILTER_PASS
	where.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); where.offset_left = 14; where.offset_top = -30; where.offset_right = 520; where.offset_bottom = -8
	menu.add_child(where)
	var v := VBoxContainer.new(); v.custom_minimum_size = Vector2(660, 0); v.add_theme_constant_override("separation", 10); center.add_child(v)
	var title := HBoxContainer.new(); title.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(title); menu_title = title
	title.add_child(_label("HUNTER", 64)); title.add_child(_label(" SIM", 64, ACCENT))
	sub_lbl = _label("", 16, MUTED); sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sub_lbl)
	_build_update_box(v)
	_build_notice_box(v)
	v.add_child(Control.new())
	picked_reserve = Reserve.id
	menu_main = VBoxContainer.new(); menu_main.add_theme_constant_override("separation", 10); v.add_child(menu_main)
	start_btn = Button.new(); start_btn.text = "Start Hunt"
	var pri := StyleBoxFlat.new(); pri.bg_color = ACCENT; pri.set_content_margin_all(12)
	start_btn.add_theme_stylebox_override("normal", pri); start_btn.add_theme_stylebox_override("hover", pri); start_btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	for st in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: start_btn.add_theme_color_override(st, Color.BLACK)
	var pf := StyleBoxFlat.new(); pf.draw_center = false; pf.border_color = Color.WHITE; pf.set_border_width_all(3); pf.set_expand_margin_all(2); start_btn.add_theme_stylebox_override("focus", pf)
	var cards := HBoxContainer.new(); cards.add_theme_constant_override("separation", 8); menu_main.add_child(cards)
	for rid in Reserve.ORDER:
		var d: Dictionary = Reserve.DEFS[rid]
		var cb := Button.new(); cb.custom_minimum_size = Vector2(214, 132); cb.clip_text = true
		var cv := VBoxContainer.new(); cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10); cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(_label(d.name, 17)); cv.add_child(_label(d.region, 12, ACCENT))
		var bl := _label(d.blurb, 12, MUTED); bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bl.custom_minimum_size = Vector2(190, 0); cv.add_child(bl)
		cv.minimum_size_changed.connect(func(): cb.custom_minimum_size.y = maxf(132.0, cv.get_combined_minimum_size().y + 16.0))     # as tall as its text
		cb.add_child(cv); cards.add_child(cb); reserve_cards[rid] = cb
		cb.pressed.connect(func(): picked_reserve = rid; _refresh_reserves())
	var go := HBoxContainer.new(); go.add_theme_constant_override("separation", 10); menu_main.add_child(go)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; go.add_child(start_btn)
	season_pick = OptionButton.new(); season_pick.custom_minimum_size = Vector2(214, 0); go.add_child(season_pick)
	for s in Season.ORDER: season_pick.add_item(Season.DEFS[s].name)
	season_pick.item_selected.connect(func(i): Game.settings.season = Season.ORDER[i]; Game.save_settings(); settings_changed.emit(); _refresh_reserves())
	start_btn.pressed.connect(func():
		if not _running or Game.peaceful and not _walking_now: walk_pressed.emit(false)
		if picked_reserve != Reserve.id or not _running: travel.emit(picked_reserve)
		else: start_pressed.emit())
	leave_btn = Button.new(); leave_btn.text = "Leave the lesson"; leave_btn.visible = false; menu_main.add_child(leave_btn)
	leave_btn.pressed.connect(func(): lesson_left.emit())
	var rows := []                                                   # side by side, so the menu fits a 720p window
	for i in 4:
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 10); menu_main.add_child(hb); rows.append(hb)
	menu_rows = rows
	var mk := func(i: int, text: String) -> Button:
		var b := Button.new(); b.text = text; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rows[i].add_child(b); return b
	walk_btn = mk.call(0, "Walk and watch (no gun)")
	walk_btn.pressed.connect(func():
		walk_pressed.emit(not Game.peaceful or not _running)
		if picked_reserve != Reserve.id or not _running: travel.emit(picked_reserve)
		else: start_pressed.emit())
	partner_btn = mk.call(0, "")
	partner_btn.pressed.connect(func(): Game.settings.partner = not bool(Game.settings.get("partner", false)); Game.save_settings(); _refresh_reserves(); settings_changed.emit())
	partner_btn.tooltip_text = "Sam follows you, points out animals, pushes the game toward you and helps on a blood trail, for a fifth of what a harvest pays."
	var lbtn: Button = mk.call(0, "Safety lessons")
	lbtn.pressed.connect(func(): _render_lessons(); open_page(menu_lessons))
	var obtn: Button = mk.call(1, "Outfitter & Lodge")
	obtn.pressed.connect(func(): open_lodge(false, "Outfitter", []))
	var mp: Button = mk.call(1, "Multiplayer")
	var kbtn: Button = mk.call(2, "Controls")
	kbtn.pressed.connect(func(): open_page(menu_controls))
	var sbtn: Button = mk.call(2, "Settings"); var rbtn: Button = mk.call(2, "Reset game")
	var cbtn: Button = mk.call(3, "Credits"); var qbtn: Button = mk.call(3, "Quit")
	rbtn.pressed.connect(func(): open_page(menu_reset); _reset_ask.call())
	qbtn.pressed.connect(func(): get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit())
	loading = _label("", 18, ACCENT); loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(loading)
	bank_lbl = _label("", 15, Color(0.5, 0.85, 0.42)); bank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(bank_lbl)
	update_bank()
	_refresh_reserves()

	menu_settings = VBoxContainer.new(); menu_settings.visible = false; menu_settings.add_theme_constant_override("separation", 10); v.add_child(menu_settings)
	# the list scrolls when it is taller than the window; Back stays in reach below it
	var opt_sc := ScrollContainer.new(); opt_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; menu_settings.add_child(opt_sc)
	var opt_pad := MarginContainer.new(); opt_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL; opt_pad.add_theme_constant_override("margin_right", 14); opt_sc.add_child(opt_pad)
	var opts := VBoxContainer.new(); opts.add_theme_constant_override("separation", 10); opt_pad.add_child(opts)
	var fit := func():
		var others := v.get_combined_minimum_size().y - opt_sc.custom_minimum_size.y
		opt_sc.custom_minimum_size.y = clampf(root.size.y - others - 24.0, 160.0, opt_pad.get_combined_minimum_size().y)
	menu_settings.visibility_changed.connect(fit, CONNECT_DEFERRED); root.resized.connect(fit, CONNECT_DEFERRED); updater.changed.connect(fit, CONNECT_DEFERRED)
	var q := OptionButton.new()
	for o in ["low", "medium", "high"]: q.add_item(o.capitalize())
	q.selected = ["low", "medium", "high"].find(Game.settings.quality)
	q.item_selected.connect(func(i): Game.settings.quality = ["low", "medium", "high"][i]; Game.save_settings(); settings_changed.emit())
	opts.add_child(_row("Graphics quality (applies on next start)", q))
	var fs := CheckBox.new(); fs.button_pressed = bool(Game.settings.get("fullscreen", false))
	fs.toggled.connect(func(on): Game.set_fullscreen(on))
	Game.fullscreen_changed.connect(fs.set_pressed_no_signal)
	opts.add_child(_row("Full screen" if Game.on_mac() else "Full screen (F11)", fs))
	var ts := OptionButton.new(); var tkeys: Array = Game.TEXT_SIZES.keys()
	for o in ["Normal", "Large", "Extra large"]: ts.add_item(o)
	ts.selected = maxi(0, tkeys.find(str(Game.settings.get("text_size", "normal"))))
	ts.item_selected.connect(func(i): Game.settings.text_size = tkeys[i]; Game.save_settings(); Game.apply_text_size())
	opts.add_child(_row("Text size (as big as the window has room for)", ts))
	var co := OptionButton.new(); co.add_item("Normal"); co.add_item("Easy to tell apart")
	co.selected = 1 if str(Game.settings.get("colors", "normal")) == "safe" else 0
	co.item_selected.connect(func(i): Game.settings.colors = ["normal", "safe"][i]; Game.save_settings(); settings_changed.emit())
	opts.add_child(_row("Colors (for color blindness: blood is blue instead of red)", co))
	var vs := OptionButton.new(); var vkeys := ["smooth", "off", "classic"]
	for o in ["Smooth", "Off", "Classic"]: vs.add_item(o)
	vs.selected = maxi(0, vkeys.find(str(Game.settings.vsync)))
	vs.item_selected.connect(func(i): Game.settings.vsync = vkeys[i]; Game.save_settings(); Game.apply_vsync())
	opts.add_child(_row("V-Sync (Smooth is best; Off may tear; Classic drops to 30 fps when busy)", vs))
	var fl := OptionButton.new()
	for o in ["Match screen (%d fps)" % roundi(Game.screen_hz()), "60 fps", "30 fps (quiet, cool)", "No limit"]: fl.add_item(o)
	fl.selected = maxi(0, Game.FPS_LIMITS.find(str(Game.settings.get("fps_limit", "screen"))))
	fl.item_selected.connect(func(i): Game.settings.fps_limit = Game.FPS_LIMITS[i]; Game.save_settings(); Game.apply_vsync())
	opts.add_child(_row("Frame limit (lower = less work for the graphics card)", fl))
	var rs := OptionButton.new()
	for o in ["Auto (drops only when the game can't keep up)", "100% (sharpest)", "85%", "70%", "55% (fastest)"]: rs.add_item(o)
	rs.selected = maxi(0, Game.RENDER_SCALES.find(str(Game.settings.get("render_scale", "auto"))))
	rs.item_selected.connect(func(i): Game.settings.render_scale = Game.RENDER_SCALES[i]; Game.save_settings(); Game.apply_render_scale())
	opts.add_child(_row("Render resolution (lower = faster on slow graphics cards)", rs))
	var gm := OptionButton.new(); var gkeys: Array = Game.graphics_modes()
	for k in gkeys: gm.add_item(Game.graphics_mode_name(k))
	gm.selected = maxi(0, gkeys.find(Game.graphics_mode()))
	var gnote := _label("", 13, Color(0.75, 0.75, 0.7))
	var show_note := func():
		var now: String = Game.running_graphics_mode(); var next: String = gkeys[gm.selected]
		gnote.text = "Running now: %s." % Game.graphics_mode_name(now) + ("" if now == next else "  Restart the game to switch.")
	gm.item_selected.connect(func(i): Game.set_graphics_mode(gkeys[i]); show_note.call())
	show_note.call()
	opts.add_child(_row("Graphics mode (if the game crashes or looks wrong, try OpenGL)", gm))
	opts.add_child(gnote)
	var un := OptionButton.new(); un.add_item("Yards"); un.add_item("Metres")
	un.selected = 0 if Game.yards() else 1
	un.item_selected.connect(func(i): Game.settings.yards = i == 0; Game.save_settings(); settings_changed.emit())
	opts.add_child(_row("Distances (rangefinder, sight pins, scope marks)", un))
	opts.add_child(_row("Mouse sensitivity (more under Controls)", _slider(0.2, 3.0, Game.settings.sensitivity, func(x): Game.settings.sensitivity = x; Game.save_settings())))
	opts.add_child(_row("Volume", _slider(0.0, 1.0, Game.settings.volume, func(x): Game.settings.volume = x; Game.save_settings())))
	opts.add_child(_row("Field of view", _slider(55.0, 90.0, Game.settings.fov, func(x): Game.settings.fov = x; Game.save_settings(); settings_changed.emit())))
	var dl := OptionButton.new()
	var dls := [[1440.0, "Real time (24 h)"], [240.0, "4 hours"], [120.0, "2 hours"], [60.0, "1 hour"], [48.0, "48 minutes"], [24.0, "24 minutes"], [12.0, "12 minutes"]]
	for o in dls: dl.add_item(o[1])
	dl.selected = maxi(0, dls.map(func(o): return o[0]).find(float(Game.settings.day_minutes)))
	dl.item_selected.connect(func(i): Game.settings.day_minutes = dls[i][0]; Game.save_settings())
	opts.add_child(_row("Length of a full day", dl))
	var tp := OptionButton.new()
	var tps := [[5.67, "Dawn 05:40"], [8.0, "Morning 08:00"], [12.0, "Midday 12:00"], [15.5, "Afternoon 15:30"], [18.5, "Dusk 18:30"], [22.0, "Night 22:00"]]
	for o in tps: tp.add_item(o[1])
	tp.selected = maxi(0, tps.map(func(o): return o[0]).find(float(Game.settings.start_hour)))
	tp.item_selected.connect(func(i): Game.settings.start_hour = tps[i][0]; Game.save_settings(); time_pick.emit(tps[i][0]))
	opts.add_child(_row("Time of day (start time, or jump now)", tp))
	var wxc := CheckBox.new(); wxc.button_pressed = bool(Game.settings.get("precip", true))
	wxc.toggled.connect(func(on): Game.settings.precip = on; Game.save_settings())
	opts.add_child(_row("Rain and snow", wxc))
	var htc := CheckBox.new(); htc.button_pressed = bool(Game.settings.head_tracking)
	htc.toggled.connect(func(on): Game.settings.head_tracking = on; Game.save_settings(); settings_changed.emit())
	opts.add_child(_row("Head tracking (OpenTrack, UDP port 4242)", htc))
	var hty := CheckBox.new(); hty.button_pressed = bool(Game.settings.ht_inv_yaw)
	hty.toggled.connect(func(on): Game.settings.ht_inv_yaw = on; Game.save_settings())
	var htp := CheckBox.new(); htp.button_pressed = bool(Game.settings.ht_inv_pitch)
	htp.toggled.connect(func(on): Game.settings.ht_inv_pitch = on; Game.save_settings())
	var hh := HBoxContainer.new(); hh.add_child(_label("turn  ", 13, MUTED)); hh.add_child(hty); hh.add_child(_label("   nod  ", 13, MUTED)); hh.add_child(htp)
	opts.add_child(_row("Head tracking: reverse direction", hh))
	ht_status = _label("", 13, MUTED); opts.add_child(ht_status)
	var back := Button.new(); back.text = "Back"; menu_settings.add_child(back)
	sbtn.pressed.connect(func(): open_page(menu_settings))
	back.pressed.connect(func(): open_page(menu_main))
	_build_reset_menu(v)
	_build_mp_menu(v)
	_build_lessons_menu(v)
	_build_controls_menu(v)
	mp.pressed.connect(func(): open_page(menu_mp); _refresh_mp())
	var credits := RichTextLabel.new(); credits.visible = false; credits.custom_minimum_size = Vector2(460, 320); credits.bbcode_enabled = true
	credits.text = FileAccess.get_file_as_string("res://CREDITS.md").replace("# ", "").replace("## ", "")
	v.add_child(credits)
	cbtn.pressed.connect(func(): credits.visible = not credits.visible)
	menu_credits = credits

## Shows one page of the menu and hides the others.
func open_page(p: Control) -> void:
	for q in [menu_main, menu_settings, menu_reset, menu_mp, menu_lessons, menu_controls]: q.visible = q == p
	menu_credits.visible = false; Controls.capture = Callable(); bank_lbl.visible = p == menu_main; menu_title.visible = p == menu_main or root.size.y > 800.0; sub_lbl.visible = p == menu_main

## The controller's back button in the menu. False on the front page.
func menu_back() -> bool:
	if quiz.visible: quiz.close(); return true
	if menu_credits.visible: menu_credits.visible = false; return true
	if menu_main.visible: return false
	open_page(menu_main); return true

# ------------------------------------------------------------------ safety lessons
func _build_lessons_menu(v: VBoxContainer) -> void:
	menu_lessons = VBoxContainer.new(); menu_lessons.visible = false; menu_lessons.add_theme_constant_override("separation", 10); v.add_child(menu_lessons)

func _render_lessons() -> void:
	for c in menu_lessons.get_children(): menu_lessons.remove_child(c); c.queue_free()
	menu_lessons.add_child(_label("Hunter safety lessons", 24, ACCENT))
	var say := _label("For new hunters, and for anybody who hasn't been out since last season. Every answer is explained, and in the field you see where your shot went.", 14, MUTED)
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; say.custom_minimum_size = Vector2(640, 0); menu_lessons.add_child(say)
	for l in LessonBook.LIST:
		var best: Dictionary = Game.profile.get("lessons", {}).get(l.id, {})
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = "%s   ·   %s%s" % [l.name, l.what, "   ·   best %d of %d" % [int(best.right), int(best.of)] if not best.is_empty() else ""]
		if not best.is_empty() and int(best.right) == int(best.of): b.add_theme_color_override("font_color", Color(0.6, 0.88, 0.5))
		menu_lessons.add_child(b); b.pressed.connect(func(): lesson_pressed.emit(l.id))
	var note := _label(LessonBook.NOT_A_COURSE + " Season dates, tags and distances are up to your state.", 14, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; note.custom_minimum_size = Vector2(640, 0); menu_lessons.add_child(note)
	var back := Button.new(); back.text = "Back"; menu_lessons.add_child(back); back.pressed.connect(func(): open_page(menu_main))

func ask_questions(id: String) -> void:
	menu_lessons.visible = false; quiz.start(id); quiz.move_to_front(); pad_tip.move_to_front()
	if not quiz.closed.is_connected(_after_quiz): quiz.closed.connect(_after_quiz)
func _after_quiz() -> void: _render_lessons(); open_page(menu_lessons)

# ------------------------------------------------------------------ controls page
func _build_controls_menu(v: VBoxContainer) -> void:
	menu_controls = VBoxContainer.new(); menu_controls.visible = false; menu_controls.add_theme_constant_override("separation", 10); v.add_child(menu_controls)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.follow_focus = true; menu_controls.add_child(sc)
	var pad := MarginContainer.new(); pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pad.add_theme_constant_override("margin_right", 14); sc.add_child(pad)
	var o := VBoxContainer.new(); o.add_theme_constant_override("separation", 10); pad.add_child(o)
	var fit := func():
		var others := v.get_combined_minimum_size().y - sc.custom_minimum_size.y
		sc.custom_minimum_size.y = clampf(root.size.y - others - 50.0, 160.0, pad.get_combined_minimum_size().y)
	menu_controls.visibility_changed.connect(fit, CONNECT_DEFERRED); root.resized.connect(fit, CONNECT_DEFERRED); updater.changed.connect(fit, CONNECT_DEFERRED)
	var pick := func(label: String, key: String, choices: Array) -> OptionButton:
		var b := OptionButton.new()
		for c in choices: b.add_item(c[1])
		b.selected = maxi(0, choices.map(func(c): return c[0]).find(Controls.opt(key)))
		b.item_selected.connect(func(i): Controls.set_option(key, choices[i][0]))
		o.add_child(_row(label, b)); return b
	var tick := func(label: String, key: String) -> void:
		var b := CheckBox.new(); b.button_pressed = bool(Controls.opt(key)); b.toggled.connect(func(on): Controls.set_option(key, on)); o.add_child(_row(label, b))
	o.add_child(_label("How you play", 20, ACCENT))
	pick.call("Hands", "one_hand", Controls.ONE_HAND)
	hands_lbl = _label("", 14, MUTED); hands_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hands_lbl.custom_minimum_size = Vector2(620, 0); o.add_child(hands_lbl)
	var hold := [["hold", "Hold the button"], ["toggle", "Press once"]]
	pick.call("Aiming", "aim_mode", hold)
	pick.call("Running", "run_mode", hold)
	pick.call("Holding your breath", "breath_mode", hold + [["auto", "By itself while you aim"]])
	pick.call("How steady your hands are", "steady", [["normal", "Normal"], ["steady", "Steadier"], ["rock", "Rock steady"]])
	tick.call("Reload by itself when the gun is empty", "auto_reload")
	o.add_child(_label("Game controller", 20, ACCENT))
	pad_pick = OptionButton.new(); o.add_child(_row("Controller", pad_pick))
	pad_pick.item_selected.connect(func(i): Controls.set_option("pad_pick", pad_pick.get_item_metadata(i)))
	_list_pads(); Controls.pads_changed.connect(_list_pads)
	o.add_child(_row("Turning speed", _slider(0.3, 2.5, float(Controls.opt("pad_sens")), func(x): Controls.set_option("pad_sens", x))))
	tick.call("Aiming help: turn slower on an animal", "aim_help")
	tick.call("Look up and down reversed", "invert_y")
	tick.call("Swap sticks: walk with the right, look with the left", "swap_sticks")
	tick.call("Vibration", "vibrate")
	o.add_child(_label("Buttons", 20, ACCENT))
	bind_box = GridContainer.new(); bind_box.columns = 3; bind_box.add_theme_constant_override("h_separation", 10); bind_box.add_theme_constant_override("v_separation", 6); o.add_child(bind_box)
	var again := Button.new(); again.text = "Put all the buttons back the way they were"; o.add_child(again); again.pressed.connect(func(): Controls.reset_binds())
	var back := Button.new(); back.text = "Back"; menu_controls.add_child(back); back.pressed.connect(func(): open_page(menu_main))
	_render_binds()

func _list_pads() -> void:
	pad_pick.clear()
	var rows := [["auto", "Automatic" + (": " + Input.get_joy_name(Controls.pad) if Controls.pad >= 0 else ": none found")], ["none", "Off"]]
	for d in Controls.pads(): rows.append([Input.get_joy_name(d), Input.get_joy_name(d)])
	for r in rows: pad_pick.add_item(r[1]); pad_pick.set_item_metadata(pad_pick.item_count - 1, r[0])
	pad_pick.selected = maxi(0, rows.map(func(r): return r[0]).find(Controls.opt("pad_pick")))

const HANDS := {
	"off": "Keys and mouse, or a game controller held in both hands. Switch between them whenever you like.",
	"mouse": "Everything with the mouse. {aim} raises and lowers the gun, and click then fires. With the gun down, click does what the screen offers, or starts and stops walking; hold it down to walk. The wheel changes what you hold, or zooms while you aim. {quick} opens a ring with everything else, the menu included.",
	"pad_left": "Left half of a controller. The stick walks and turns, and aims when the gun is up. {aim} raises and lowers the gun. {do} fires, or does what the screen offers. {quick} opens a ring with everything else.",
	"pad_right": "Right half of a controller. The stick walks and turns, and aims when the gun is up. {aim} raises and lowers the gun. {do} fires, or does what the screen offers. {quick} opens a ring with everything else."}
var _asking := ""
func _render_binds() -> void:
	var ps: String = Controls.bind_set(); var was := get_viewport().gui_get_focus_owner(); var keep: String = was.get_meta("bind", "") if was != null else ""
	for c in bind_box.get_children(): bind_box.remove_child(c); c.queue_free()
	for t in ["", "Key or mouse", "Controller"]: bind_box.add_child(_label(t, 13, MUTED))
	for a in Controls.ACTIONS:
		if a.has("one_hand") and ps == "pad": continue
		var l := _label(a.name, 14); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bind_box.add_child(l)
		for set_name in ["key", ps]:
			var tag: String = "%s/%s" % [set_name, a.id]
			var b := Button.new(); b.custom_minimum_size.x = 150; b.add_theme_font_size_override("font_size", 14); b.set_meta("bind", tag)
			b.text = "Press a button…" if _asking == tag else Controls.names(a.id, set_name)
			var fixed: bool = set_name != "key" and (a.id.begins_with("move_") or a.id.begins_with("look_"))
			if fixed: b.text = "Stick"; b.disabled = true
			elif set_name != "key" and Controls.pad < 0: b.disabled = true
			if b.disabled: b.focus_mode = Control.FOCUS_NONE
			bind_box.add_child(b)
			if tag == keep: b.grab_focus.call_deferred()
			b.pressed.connect(func(): _asking = tag; b.text = "Press a button…"; _listen(a.id, set_name))

func _listen(id: String, set_name: String) -> void:
	Controls.capture = func(code: String, from_pad: bool):
		if from_pad != (set_name != "key"):
			if code == "k:%d" % KEY_ESCAPE: _asking = ""; _render_binds()
			else: _listen.call_deferred(id, set_name)                  # the wrong device: keep waiting
			return
		_asking = ""
		if code == "k:%d" % KEY_ESCAPE and id != "pause": _render_binds()
		else: Controls.rebind(id, set_name, code)

# ------------------------------------------------------------------ working the screens without a mouse
var quiz: Lessons.Quiz
var quick: QuickMenu
var pad_tip: Label
var finder: Viewfinder
var flash: ColorRect
var flash_t := 0.0
var device_tabs: TabContainer
var help_box: RichTextLabel
var map_foot: Label
var menu_lessons: VBoxContainer
var menu_controls: VBoxContainer
var menu_credits: RichTextLabel
var menu_title: Control
var menu_rows := []
var hands_lbl: Label
var pad_pick: OptionButton
var bind_box: GridContainer
var walk_btn: Button
var partner_btn: Button
var leave_btn: Button
var _walking_now := false
var _focus_at := Vector2.ZERO
signal lesson_left

func blink() -> void: flash_t = 0.16

## The names of the buttons changed: say everything again.
func _hints() -> void:
	if map_foot == null: return
	var stick := "Stick" if Controls.one_stick() else "Left stick"
	map_foot.text = ("%s: move the map  ·  %s: waypoint in the middle, again to clear it" % [stick, Controls.code_name("b:9" if Controls.bind_set() == "pad_left" else "b:0")]) if Controls.by_pad else Controls.t("Click the map to set a waypoint  ·  right-click to clear  ·  {interact} on hoof prints reads them  ·  {device} closes")
	help_box.text = _controls_text(); hands_lbl.text = Controls.t(HANDS[Controls.mode()])
	lodge_tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL if Controls.one_stick() else Control.FOCUS_NONE
	_render_binds()
	if lodge.visible: _render_shop()

## The screen on top that wants buttons pressed, or null while hunting.
func _top_panel() -> Control:
	if viewer.visible or quick.visible or hall != null: return null
	for p in [cam_view, harvest_panel, device, lodge, quiz, menu]: if p.visible: return p
	return null

func _can_focus(c: Control) -> bool:
	return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and c.disabled)

func _focusables(n: Node, out: Array) -> Array:
	for c in n.get_children():
		if c is Control:
			if not c.visible: continue
			if _can_focus(c): out.append(c)
		_focusables(c, out)
	return out

## Moving from button to button is done here, not by the engine: its own choice jumps past whole columns.
const WAYS := {"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN}
var _way := ""
var _way_t := 0.0
func _own_keys(c: Control, act: String) -> bool:           # what uses left and right (or all four) itself
	return c is LineEdit or ((c is Slider or c is TabBar) and act in ["ui_left", "ui_right"])

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion): return
	var own := get_viewport().gui_get_focus_owner()
	if own == null or _top_panel() == null: return
	for act in WAYS: if e.is_action_pressed(act, true) and not _own_keys(own, act): get_viewport().set_input_as_handled(); return

## The next button in that direction: near, and as little as possible to the side.
func _step(top: Control, own: Control, act: String) -> void:
	if _own_keys(own, act): return
	var d: Vector2 = WAYS[act]; var side := Vector2(absf(d.y), absf(d.x)); var a := own.get_global_rect(); var best: Control = null; var bs := INF
	for c in _focusables(top, []):
		if c == own: continue
		var b: Rect2 = c.get_global_rect(); var ahead := (b.get_center() - a.get_center()).dot(d)
		var gap := maxf(0.0, (b.position - a.end).dot(d) if d.x + d.y > 0.0 else (b.end - a.position).dot(d))
		if ahead < 6.0 or (b.get_center() - a.get_center()).abs().dot(d.abs()) < (a.size.dot(d.abs()) + b.size.dot(d.abs())) * 0.3: continue
		var off := maxf(0.0, maxf(b.position.dot(side) - a.end.dot(side), a.position.dot(side) - b.end.dot(side)))
		var s := gap + off * 3.0 + absf((b.get_center() - a.get_center()).dot(side)) * 0.05
		if d.x != 0.0 and off > 120.0: continue                   # sideways stays in the row
		if s < bs: bs = s; best = c
	if best == null and d.x != 0.0:                                 # nothing in the row: the nearest on that side, a little up or down
		for c in _focusables(top, []):
			var b: Rect2 = c.get_global_rect(); var gap: float = (b.position.x - a.end.x) * d.x if d.x > 0.0 else a.position.x - b.end.x
			if c != own and gap > -2.0 and absf(b.get_center().y - a.get_center().y) + gap < bs: bs = absf(b.get_center().y - a.get_center().y) + gap; best = c
	if best != null: best.grab_focus()

## With a controller or the arrow keys something is always picked: the first button of a screen that opens, or the one
## nearest to where the last one was if that is gone (a shop item just bought). The right stick scrolls.
func _nav(dt: float) -> void:
	var top := _top_panel(); var own := get_viewport().gui_get_focus_owner()
	var map_up: bool = device.visible and device_tabs.current_tab == 0
	if pad_tip.visible != (Controls.by_pad and top != null): pad_tip.visible = Controls.by_pad and top != null
	if pad_tip.visible:
		var tabs := "" if not (device.visible or lodge.visible) else "        %s / %s  other pages" % [Controls.names("prev_item", Controls.bind_set()), Controls.names("next_item", Controls.bind_set())]
		if Controls.bind_set() == "pad_right" and tabs != "": tabs = "        %s  other pages" % Controls.names("next_item", "pad_right")
		pad_tip.text = "%s  choose        %s  back%s" % [Controls.code_name("b:9" if Controls.bind_set() == "pad_left" else "b:0"), Controls.code_name("a:4+" if Controls.bind_set() == "pad_left" else "b:1"), tabs]
	if top == null or not Controls.nav: return
	if Controls.by_pad and map_up:
		if own != null: own.release_focus()
		return
	if own != null and top.is_ancestor_of(own) and _can_focus(own):
		_focus_at = own.get_global_rect().get_center()
		var now := ""
		for act in WAYS: if Input.is_action_pressed(act): now = act
		if now != _way: _way = now; _way_t = 0.42; if now != "": _step(top, own, now)
		elif now != "":                                               # held down: keeps going
			_way_t -= dt
			if _way_t <= 0.0: _way_t = 0.11; _step(top, own, now)
	elif own == null or not own is LineEdit:
		var all := _focusables(top, [])
		if all.is_empty(): return
		var best: Control = all[0]
		if own != null or _focus_at != Vector2.ZERO:
			var bd := INF
			for c in all:
				var d: float = c.get_global_rect().get_center().distance_to(_focus_at)
				if d < bd and d < 160.0: bd = d; best = c
		if start_btn.is_visible_in_tree() and _focus_at == Vector2.ZERO: best = start_btn
		_focus_at = Vector2.ZERO
		for act in WAYS: if Input.is_action_pressed(act): _way = act; _way_t = 0.42          # this press only shows what is picked
		best.grab_focus()
	if Controls.by_pad and not Controls.one_stick():
		var y := Input.get_joy_axis(Controls.pad, JOY_AXIS_RIGHT_Y)
		if absf(y) > 0.2: _scroll(top, y * absf(y) * dt * 1500.0)

func _scroll(n: Node, by: float) -> bool:
	for c in n.get_children():
		if c is Control and not c.visible: continue
		if c is ScrollContainer and c.get_v_scroll_bar().max_value > c.size.y + 1.0: c.scroll_vertical += int(by); return true
		if c is RichTextLabel and c.get_v_scroll_bar().max_value > c.size.y + 1.0: c.get_v_scroll_bar().value += by; return true
		if _scroll(c, by): return true
	return false

## Turns the page of the map or the lodge, and marks the map. True if the button did something.
func pad_tab(e: InputEvent) -> bool:
	var tabs: TabContainer = device_tabs if device.visible else (lodge_tabs if lodge.visible else null)
	if tabs == null or viewer.visible: return false
	var by := int(e.is_action_pressed("next_item")) - int(e.is_action_pressed("prev_item"))
	if by != 0: tabs.current_tab = posmod(tabs.current_tab + by, tabs.get_tab_count()); return true
	if device.visible and tabs.current_tab == 0 and e.is_action_pressed("ui_accept"): map_view.mark_middle(); return true
	return false

# ------------------------------------------------------------------ reset game
var menu_reset: VBoxContainer
var _reset_ask := Callable()
func _build_reset_menu(v: VBoxContainer) -> void:
	menu_reset = VBoxContainer.new(); menu_reset.visible = false; menu_reset.add_theme_constant_override("separation", 12); v.add_child(menu_reset)
	menu_reset.add_child(_label("Reset game", 24, ACCENT))
	var say := func(t: String) -> Label:
		var l := _label(t, 14, MUTED); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(640, 0); menu_reset.add_child(l); return l
	say.call("The animals on every reserve stay where you left them from one hunt to the next, and the ones you kill stay dead. Nothing comes back until you reset it here.")
	var wl := OptionButton.new(); var keys: Array = Game.WILDLIFE.keys()
	for k in keys: wl.add_item(Game.WILDLIFE[k][0])
	wl.selected = maxi(0, keys.find(str(Game.settings.wildlife)))
	menu_reset.add_child(_row("How many animals to put out", wl))
	menu_reset.add_child(HSeparator.new())
	var a := Button.new(); menu_reset.add_child(a)
	say.call("Every reserve is filled with new animals. You keep your money, gear, trophies and photos.")
	var b := Button.new(); menu_reset.add_child(b)
	say.call("Also takes away your money, gear, ammunition and harvest log, so you earn it all again from one rifle. Settings and photos are kept, and so is a copy of your old hunter.")
	var back := Button.new(); back.text = "Back"; menu_reset.add_child(back)
	var warn := StyleBoxFlat.new(); warn.bg_color = Color(0.55, 0.16, 0.1); warn.set_content_margin_all(12)
	# each needs a second click: the first turns the button red and asks
	_reset_ask = func(armed := ""):
		a.text = "Click again to bring all the animals back" if armed == "animals" else "Bring the animals back"
		b.text = "Click again to start over with nothing" if armed == "all" else "Start over completely"
		for p in [[a, "animals"], [b, "all"]]:
			p[0].set_meta("armed", armed == p[1])
			for st in ["normal", "hover"]:
				if armed == p[1]: p[0].add_theme_stylebox_override(st, warn)
				else: p[0].remove_theme_stylebox_override(st)
	for p in [[a, "animals"], [b, "all"]]:
		p[0].pressed.connect(func():
			if not p[0].get_meta("armed", false): _reset_ask.call(p[1]); return
			Game.settings.wildlife = keys[wl.selected]; Game.save_settings(); reset_game.emit(p[1]); _reset_ask.call())
	_reset_ask.call()
	back.pressed.connect(func(): open_page(menu_main))

# ------------------------------------------------------------------ multiplayer menu
func _build_mp_menu(v: VBoxContainer) -> void:
	menu_mp = VBoxContainer.new(); menu_mp.visible = false; menu_mp.add_theme_constant_override("separation", 10); v.add_child(menu_mp)
	var intro := _label("Hunt the same reserve with up to 7 friends. Everyone keeps their own cash, gear and trophies.", 14, MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; menu_mp.add_child(intro)
	var name_edit := LineEdit.new(); name_edit.placeholder_text = "Your name"; name_edit.max_length = 20
	name_edit.text = str(Game.settings.player_name)
	name_edit.text_changed.connect(func(t): Game.settings.player_name = t.strip_edges())
	menu_mp.add_child(_row("Your name (shown to the others)", name_edit))
	name_edit.custom_minimum_size.x = 260
	var host_b := Button.new(); host_b.text = "Host a hunt on the reserve picked above"
	host_b.pressed.connect(func():
		if str(Game.settings.player_name) == "": Game.settings.player_name = "Host"
		Game.save_settings(); mp_host.emit())
	menu_mp.add_child(host_b)
	var addr := LineEdit.new(); addr.placeholder_text = "Host's address, e.g. 203.0.113.7 or 192.168.1.20"
	addr.text = str(Game.settings.mp_address); addr.custom_minimum_size.x = 340
	var join_b := Button.new(); join_b.text = "Join"
	var jh := HBoxContainer.new(); jh.add_theme_constant_override("separation", 8)
	addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL; jh.add_child(addr); jh.add_child(join_b)
	menu_mp.add_child(jh)
	var do_join := func():
		if str(Game.settings.player_name) == "": Game.settings.player_name = "Hunter"
		Game.save_settings(); mp_join.emit(addr.text.strip_edges())
	join_b.pressed.connect(do_join)
	addr.text_submitted.connect(func(_t): do_join.call())
	var leave_b := Button.new(); leave_b.text = "Leave the multiplayer hunt"
	leave_b.pressed.connect(func(): mp_leave.emit(); _refresh_mp())
	menu_mp.add_child(leave_b)
	mp_buttons = {"host": host_b, "join": join_b, "leave": leave_b, "addr": addr, "name": name_edit}
	mp_status = _label("", 14, ACCENT); mp_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; mp_status.custom_minimum_size = Vector2(640, 0)
	menu_mp.add_child(mp_status)
	var copy_b := Button.new(); copy_b.text = "Copy my address for friends"; copy_b.visible = false
	copy_b.pressed.connect(func():
		var a: String = net.best_address()
		DisplayServer.clipboard_set(a); copy_b.text = "Copied %s - paste it to your friend" % a)
	menu_mp.add_child(copy_b)
	mp_buttons["copy"] = copy_b
	var help := _label("Same house: join with the host's 192.168… address. Different houses: the game asks the host's router to open UDP port 24565 and shows the address to send. If the router can't (or the internet provider shares addresses), install Tailscale on both PCs - free, takes 5 minutes, steps in the README - and join with the host's 100.x address. Both players need the same game version (the game updates itself from the main menu).", 12, MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; help.custom_minimum_size = Vector2(640, 0); menu_mp.add_child(help)
	var back := Button.new(); back.text = "Back"; menu_mp.add_child(back)
	back.pressed.connect(func(): open_page(menu_main))

func attach_net(n) -> void:
	net = n
	net.status_changed.connect(func(_t): _refresh_mp())

func _refresh_mp() -> void:
	if menu_mp == null or net == null: return
	var on: bool = net.active
	mp_buttons.host.disabled = on; mp_buttons.join.disabled = on; mp_buttons.addr.editable = not on; mp_buttons.name.editable = not on
	mp_buttons.leave.visible = on
	mp_buttons.copy.visible = on and net.is_host
	if not on: mp_buttons.copy.text = "Copy my address for friends"
	var t: String = net.status
	if on:
		var names := [net.my_name() + " (you)"]
		for id in net.peers: names.append(net.peers[id].name)
		t += "\nHunters: " + ", ".join(names)
	mp_status.text = t

# ------------------------------------------------------------------ chat
func _build_chat() -> void:
	chat_box = VBoxContainer.new(); chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chat_box.offset_left = 18; chat_box.offset_top = -420; chat_box.offset_right = 560; chat_box.offset_bottom = -150
	chat_box.alignment = BoxContainer.ALIGNMENT_END; chat_box.add_theme_constant_override("separation", 2)
	root.add_child(chat_box)
	chat_edit = LineEdit.new(); chat_edit.visible = false; chat_edit.placeholder_text = "Say something (Enter to send, Esc to close)"
	chat_edit.max_length = 200; chat_edit.custom_minimum_size = Vector2(520, 0)
	chat_box.add_child(chat_edit)
	chat_edit.text_submitted.connect(func(t):
		if t.strip_edges() != "": chat_sent.emit(t)
		close_chat())
	chat_edit.gui_input.connect(func(e): if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE: close_chat(); chat_edit.accept_event())

func open_chat() -> void:
	chat_open = true; chat_edit.text = ""; chat_edit.visible = true
	chat_edit.grab_focus.call_deferred()

func close_chat() -> void:
	chat_open = false; chat_edit.visible = false; chat_edit.release_focus()

## A chat message (from = "" for a notice like "Sam joined the hunt").
func chat_line(from: String, text: String) -> void:
	var l := _label(text if from == "" else "%s:  %s" % [from, text], 15, MUTED if from == "" else Color(1.0, 0.86, 0.66))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(520, 0)
	chat_box.add_child(l); chat_box.move_child(chat_edit, -1)
	while chat_box.get_child_count() > 9: chat_box.get_child(0).queue_free(); chat_box.remove_child(chat_box.get_child(0))
	var tw := create_tween(); tw.tween_interval(14.0); tw.tween_property(l, "modulate:a", 0.0, 2.0); tw.tween_callback(l.queue_free)
	_refresh_mp()

# ------------------------------------------------------------------ updates
var updater: Updater
var upd_box: PanelContainer
var upd_lbl: Label
var upd_btn: Button
var upd_bar: ProgressBar

## A one-time message from the save (e.g. the 0.10 cash rescale), with an OK button that clears it.
var notice_box: PanelContainer
func _build_notice_box(parent: Control) -> void:
	notice_box = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.2, 0.17, 0.1, 0.92); sb.set_corner_radius_all(4); sb.set_content_margin_all(10)
	sb.border_color = ACCENT; sb.set_border_width_all(1)
	notice_box.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); notice_box.add_child(h)
	var lbl := _label(str(Game.profile.get("notice", "")), 15); lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(lbl)
	var ok := Button.new(); ok.text = "OK"; ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(ok)
	ok.pressed.connect(func():
		Game.profile.erase("notice"); Game.save_profile(); notice_box.visible = false)
	notice_box.visible = str(Game.profile.get("notice", "")) != ""
	parent.add_child(notice_box)

## A strip under the title: "Update available: vX  [Update now]", a progress bar while downloading, or nothing.
func _build_update_box(parent: Control) -> void:
	updater = Updater.new(); add_child(updater)
	upd_box = PanelContainer.new(); upd_box.visible = false
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.16, 0.2, 0.14, 0.9); sb.set_corner_radius_all(4); sb.set_content_margin_all(8)
	sb.border_color = ACCENT; sb.set_border_width_all(1)
	upd_box.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); upd_box.add_child(h)
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(col)
	upd_lbl = _label("", 15); upd_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(upd_lbl)
	upd_bar = ProgressBar.new(); upd_bar.max_value = 1.0; upd_bar.show_percentage = false; upd_bar.custom_minimum_size.y = 8; upd_bar.visible = false; col.add_child(upd_bar)
	upd_btn = Button.new(); upd_btn.text = "Update now"; h.add_child(upd_btn)
	upd_btn.pressed.connect(func():
		if updater.state == "available" and not updater.installs(): OS.shell_open(updater.page_url)
		elif updater.state == "available": updater.download()
		elif updater.state == "failed": updater.state = "idle"; updater.check())
	parent.add_child(upd_box)
	updater.changed.connect(_refresh_update)
	updater.check.call_deferred()

func _refresh_update() -> void:
	var st := updater.state
	# quiet when there is nothing to do: up to date, switched off, or still asking
	upd_box.visible = st in ["available", "downloading", "installing", "failed"]
	upd_lbl.text = updater.message
	if st == "available" and updater.notes.strip_edges() != "":
		upd_lbl.text += "\n" + updater.notes.strip_edges().left(300)
	upd_bar.visible = st == "downloading"
	if st == "downloading":
		upd_bar.value = updater.progress()
		upd_lbl.text = "%s %d%% of %d MB" % [updater.message, int(updater.progress() * 100.0), updater.asset_size >> 20]
	upd_btn.visible = st in ["available", "failed"]
	upd_btn.text = ("Update now" if updater.installs() else "Get it") if st == "available" else "Try again"

func _row(label: String, ctl: Control) -> HBoxContainer:
	var h := HBoxContainer.new(); var l := _label(label, 15); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l); ctl.custom_minimum_size.x = 180; h.add_child(ctl); return h

func _slider(lo: float, hi: float, val: float, cb: Callable) -> HSlider:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = (hi - lo) / 100.0; s.value = val
	s.value_changed.connect(cb); return s

func update_bank() -> void:
	var n: int = Game.profile.harvests.size()
	bank_lbl.text = "%s · Bank: $%s · %d harvest%s" % [Goals.rank(), _money(Game.profile.cash), n, "" if n == 1 else "s"]

var _running := false
func show_menu(on: bool, resume := false) -> void:
	menu.visible = on; toast.visible = not on
	_running = resume
	picked_reserve = Reserve.id
	_walking_now = on and Game.peaceful
	open_page(menu_main); _focus_at = Vector2.ZERO
	var learning: bool = Game.lesson != ""
	leave_btn.visible = learning
	for i in 3: menu_rows[i].visible = not learning
	_refresh_reserves()
	update_bank()

func _refresh_reserves() -> void:
	for rid in reserve_cards:
		reserve_cards[rid].get_parent().visible = Game.lesson == ""
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(1, 1, 1, 0.1 if rid == picked_reserve else 0.04)
		sb.border_color = ACCENT if rid == picked_reserve else Color(1, 1, 1, 0.14); sb.set_border_width_all(2 if rid == picked_reserve else 1)
		for st in ["normal", "hover", "pressed"]: reserve_cards[rid].add_theme_stylebox_override(st, sb)
	var d: Dictionary = Reserve.DEFS[picked_reserve]
	sub_lbl.text = "%s · %s" % [d.name, d.region]
	var left: Array = Game.profile.get("left", {}).get(picked_reserve, [])
	if left.size() == 2: sub_lbl.text += "  ·  %d of %d animals left" % [int(left[0]), int(left[1])]
	season_pick.visible = Game.lesson == ""; season_pick.selected = Season.ORDER.find(Season.id())
	season_pick.disabled = Season.host != ""; season_pick.tooltip_text = "The host's season" if Season.host != "" else str(Season.def().about)
	if not _running: start_btn.text = "Start Hunt"
	else: start_btn.text = ("Go on with the lesson" if Game.lesson != "" else ("Walk on" if Game.peaceful else "Resume Hunt")) if picked_reserve == Reserve.id else "Travel to %s" % d.name
	partner_btn.text = "Partner: Sam comes along" if Game.settings.get("partner", false) else "Partner: just me"; partner_btn.disabled = net != null and net.active
	walk_btn.text = "Walk and watch (no gun)" if not (_running and Game.peaceful) else "Pick up your gun and hunt"

# ------------------------------------------------------------------ lodge: outfitter, loadout, trophies, rest & travel
func _build_lodge() -> void:
	lodge = PanelContainer.new()
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.09, 0.08, 0.97); sb.border_color = ACCENT; sb.border_width_top = 4; sb.set_content_margin_all(22)
	sb.shadow_size = 40; sb.shadow_color = Color(0, 0, 0, 0.6)
	lodge.add_theme_stylebox_override("panel", sb)
	lodge.visible = false; root.add_child(lodge)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); lodge.add_child(v)
	var top := HBoxContainer.new(); v.add_child(top)
	lodge_title = _label("Lodge", 26); lodge_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(lodge_title)
	lodge_cash = _label("$0", 22, Color(0.5, 0.85, 0.42)); top.add_child(lodge_cash)
	lodge_tabs = TabContainer.new(); lodge_tabs.custom_minimum_size = Vector2(980, 600); v.add_child(lodge_tabs)
	var fit := func():          # smaller in a small window, with room for the line of hints below it
		lodge_tabs.custom_minimum_size.y = clampf(root.size.y - 235.0, 380.0, 600.0); lodge.reset_size(); lodge.position = ((root.size - lodge.size) / 2.0).max(Vector2.ZERO)
	root.resized.connect(fit, CONNECT_DEFERRED); fit.call_deferred()
	# outfitter
	var shop := HBoxContainer.new(); shop.name = "Outfitter"; shop.add_theme_constant_override("separation", 14); lodge_tabs.add_child(shop)
	var cats := VBoxContainer.new(); cats.custom_minimum_size = Vector2(210, 0); cats.add_theme_constant_override("separation", 6); shop.add_child(cats)
	for i in Catalog.SHOP.size():
		var b := Button.new(); b.text = Catalog.SHOP[i].cat; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; cats.add_child(b)
		b.pressed.connect(func(): shop_cat = i; _render_shop())
	var sc := ScrollContainer.new(); sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.follow_focus = true; shop.add_child(sc)
	shop_list = VBoxContainer.new(); shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; shop_list.add_theme_constant_override("separation", 8); sc.add_child(shop_list)
	# loadout
	var lsc := ScrollContainer.new(); lsc.name = "Loadout"; lodge_tabs.add_child(lsc)
	loadout_box = VBoxContainer.new(); loadout_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; loadout_box.add_theme_constant_override("separation", 10); lsc.add_child(loadout_box)
	var trs := ScrollContainer.new(); trs.name = "Trophy Room"; trs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lodge_tabs.add_child(trs)
	var trv := VBoxContainer.new(); trv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; trv.add_theme_constant_override("separation", 12); trs.add_child(trv)
	mount_box = VBoxContainer.new(); mount_box.add_theme_constant_override("separation", 8); trv.add_child(mount_box)
	photo_head = HBoxContainer.new(); photo_head.add_child(_label("Photos", 20, ACCENT)); var gap := Control.new(); gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; photo_head.add_child(gap)
	var pf := Button.new(); pf.text = "Open the photo folder"; pf.add_theme_font_size_override("font_size", 13); pf.pressed.connect(func(): OS.shell_open(Game.photo_dir())); photo_head.add_child(pf); trv.add_child(photo_head)
	photo_grid = HFlowContainer.new(); photo_grid.add_theme_constant_override("h_separation", 10); photo_grid.add_theme_constant_override("v_separation", 10); trv.add_child(photo_grid)
	trophy_box = RichTextLabel.new(); trophy_box.bbcode_enabled = true; trophy_box.fit_content = true; trophy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; trv.add_child(trophy_box)
	var jsc := ScrollContainer.new(); jsc.name = "Wildlife Journal"; jsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; jsc.follow_focus = true; lodge_tabs.add_child(jsc)
	journal_box = VBoxContainer.new(); journal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; journal_box.add_theme_constant_override("separation", 12); jsc.add_child(journal_box)
	trs.follow_focus = true
	var tsc := ScrollContainer.new(); tsc.follow_focus = true; tsc.name = "Rest & Travel"; lodge_tabs.add_child(tsc)
	travel_box = VBoxContainer.new(); travel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; travel_box.add_theme_constant_override("separation", 8); tsc.add_child(travel_box)
	var csc := ScrollContainer.new(); csc.follow_focus = true; csc.name = "Trail Cameras"; csc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lodge_tabs.add_child(csc)
	cams_box = VBoxContainer.new(); cams_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cams_box.add_theme_constant_override("separation", 10); csc.add_child(cams_box)
	var gsc := ScrollContainer.new(); gsc.follow_focus = true; gsc.name = "Goals"; gsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; lodge_tabs.add_child(gsc)
	goals_box = VBoxContainer.new(); goals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; goals_box.add_theme_constant_override("separation", 8); gsc.add_child(goals_box)
	lodge_tabs.tab_changed.connect(func(_i): _render_lodge())
	var close := Button.new(); close.text = "Leave"; v.add_child(close)
	close.pressed.connect(close_lodge)

func open_lodge(in_world: bool, title: String, points: Array) -> void:
	lodge_in_world = in_world; lodge_points = points
	lodge_title.text = title
	lodge.visible = true
	_render_lodge()
	await get_tree().process_frame
	lodge.position = (root.size - lodge.size) / 2.0

func close_lodge() -> void:
	if not lodge.visible: return
	lodge.visible = false
	lodge_closed.emit()

func _render_lodge() -> void:
	lodge_cash.text = "$%s" % _money(Game.profile.cash)
	_render_shop(); _render_loadout(); _render_trophies(); _render_travel()
	if lodge_tabs.current_tab == 3: _render_journal()
	if lodge_tabs.current_tab == 5: _render_cams()
	if lodge_tabs.current_tab == 6: _render_goals()
	update_bank()

func _stat_bar(name: String, v: float) -> Control:
	var h := HBoxContainer.new()
	var l := _label(name, 11, MUTED); l.custom_minimum_size = Vector2(62, 0); h.add_child(l)
	var b := ProgressBar.new(); b.custom_minimum_size = Vector2(110, 6); b.show_percentage = false; b.max_value = 1.0; b.value = v; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b); return h

func _render_shop() -> void:
	for c in shop_list.get_children(): c.queue_free()
	var cat: Dictionary = Catalog.SHOP[shop_cat]
	shop_list.add_child(_label(cat.cat, 20, ACCENT))
	for id in cat.ids:
		var it := Catalog.item(id); var kind := Catalog.kind(id)
		var card := PanelContainer.new(); shop_list.add_child(card)
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 16); card.add_child(h)
		var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(info)
		info.add_child(_label(it.name, 18))
		var d := _label(Controls.t(Game.text(it.desc)), 13, MUTED); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.custom_minimum_size = Vector2(380, 0); info.add_child(d)
		if kind == "ammo": info.add_child(_label("Box of %d  ·  you have %d" % [it.box, Game.ammo(id)], 13, Color(0.75, 0.85, 1.0)))
		elif kind == "uses": info.add_child(_label("You have %d uses" % Game.uses(id), 13, Color(0.75, 0.85, 1.0)))
		elif kind == "weapon":
			var am: Dictionary = Catalog.AMMO[it.ammo[0]]
			info.add_child(_label("Magazine %d  ·  %s  ·  %s" % [it.magazine, am.name, Game.velocity(it.get("vel", am.vel))], 12, Color(0.75, 0.85, 1.0)))
		if it.has("stats"):
			var sv := VBoxContainer.new(); sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(sv)
			for s in it.stats: sv.add_child(_stat_bar(s, it.stats[s]))
		var buy := VBoxContainer.new(); buy.custom_minimum_size = Vector2(130, 0); buy.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(buy)
		var owned: bool = kind in ["weapon", "gear"] and Game.owns(id)
		var pl := _label("Owned" if owned else "$%s" % _money(it.price), 18, MUTED if owned else Color(0.5, 0.85, 0.42)); pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; buy.add_child(pl)
		if not owned:
			var b := Button.new(); b.text = "Buy"; b.disabled = int(Game.profile.cash) < int(it.price); buy.add_child(b)
			b.pressed.connect(func():
				var err := Game.buy(id)
				show_toast(("Bought: " + it.name + (". Press {set_up} in the field to set it up." if id in ["blind", "treestand", "trailcam"] else "")) if err == "" else err, 3.0)
				lodge_changed.emit(); _render_lodge())

func _render_loadout() -> void:
	for c in loadout_box.get_children(): c.queue_free()
	loadout_box.add_child(_label("Weapons carried", 20, ACCENT))
	var owned_w := []
	for id in Catalog.WEAPONS:
		if Game.owns(id): owned_w.append(id)
	for slot in 2:
		var ob := OptionButton.new(); ob.custom_minimum_size = Vector2(360, 0)
		var ids := owned_w.duplicate()
		if slot == 1: ids.push_front("")
		for id in ids: ob.add_item("None" if id == "" else Catalog.WEAPONS[id].name)
		ob.selected = maxi(0, ids.find(str(Game.profile.loadout[slot])))
		ob.item_selected.connect(func(i):
			var other := 1 - slot
			if ids[i] != "" and str(Game.profile.loadout[other]) == ids[i]: Game.profile.loadout[other] = Game.profile.loadout[slot]     # swap
			Game.profile.loadout[slot] = ids[i]
			if str(Game.profile.loadout[0]) == "": Game.profile.loadout[0] = "rifle243"
			Game.save_profile(); lodge_changed.emit(); _render_loadout())
		loadout_box.add_child(_row("Primary (first on the belt)" if slot == 0 else "Secondary (second on the belt)", ob))
	loadout_box.add_child(_label("Ammunition", 20, ACCENT))
	var at := ""
	for id in Catalog.AMMO: at += "%s:  %d      " % [Catalog.AMMO[id].short, Game.ammo(id)]
	loadout_box.add_child(_label(at, 15))
	loadout_box.add_child(_label("Always with you", 20, ACCENT))
	var gear := ["Binoculars (%s)" % ("10x42 rangefinder" if Game.owns("binos_rf") else "8x, ranging to " + Game.dist(300)), "Scout handheld", "Rifle scope: %s" % ("5-25x precision" if Game.owns("scope_pro") else ("4-16x long range" if Game.owns("scope_lr") else "3-9x"))]
	for id in Catalog.GEAR:
		if Game.owns(id) and not id in ["scope_lr", "scope_pro", "binos_rf"]: gear.append(Catalog.GEAR[id].name)
	if Game.uses("scent_spray") > 0: gear.append("Scent eliminator × %d" % Game.uses("scent_spray"))
	var gl := _label("  ·  ".join(gear), 14, MUTED); gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; gl.custom_minimum_size = Vector2(900, 0); loadout_box.add_child(gl)
	var tip := _label("Clothing, boots, optics and shooting sticks work as soon as you own them. Calls and scent spray appear on your belt after the Scout, but only the calls something on this reserve answers to.", 13, MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; tip.custom_minimum_size = Vector2(900, 0); loadout_box.add_child(tip)

## The door to the trophy room and the taxidermist's list.
func _render_mounts() -> void:
	for c in mount_box.get_children(): mount_box.remove_child(c); c.queue_free()
	var up := TrophyRoom.hung(); var offers := TrophyRoom.offers()
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 14); mount_box.add_child(row)
	var go := Button.new(); go.text = "Walk into the trophy room"; go.add_theme_font_size_override("font_size", 18); go.pressed.connect(visit_hall); row.add_child(go)
	row.add_child(_label("%d of %d places filled" % [up.size(), TrophyRoom.places()], 15, MUTED))
	if offers.is_empty() and up.is_empty():
		mount_box.add_child(_label("Harvest an animal and the taxidermist can mount it for you.", 14, MUTED)); return
	if not offers.is_empty():
		mount_box.add_child(_label("Taxidermist", 20, ACCENT))
		var say := _label("Your best animals that aren't on the wall. Pay once, and you can take a mount down and hang it again for free.", 14, MUTED); say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; mount_box.add_child(say)
		var grid := GridContainer.new(); grid.columns = 2 if Game.settings.get("text_size", "normal") == "normal" else 1; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 6); mount_box.add_child(grid)
		for h in offers:
			var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.add_child(box)
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(1, 1, 1, 0.05); sb.set_content_margin_all(8); sb.set_corner_radius_all(4); box.add_theme_stylebox_override("panel", sb)
			var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); box.add_child(line)
			var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); line.add_child(v)
			v.add_child(_label("%s, %s" % [h.species, h.sex], 15)); v.add_child(_label("score %s  ·  %s" % [str(h.score), Game.dist(h.distance)], 13, MUTED))
			var paid: bool = int(h.get("mount", 0)) == 2; var cost := TrophyRoom.price(h); var b := Button.new(); b.add_theme_font_size_override("font_size", 14); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.text = "Hang it again" if paid else "Mount it: $%s" % _money(cost); line.add_child(b)
			var room := TrophyRoom.free_places(TrophyRoom.KIND[TrophyRoom.base_of(h)]) > 0
			b.disabled = not room or (not paid and int(Game.profile.cash) < cost)
			if not room: b.text = "No room left"
			b.pressed.connect(func():
				var no := TrophyRoom.hang(h); var told := "" if no != "" else Goals.check()
				show_toast(no if no != "" else "The %s hangs in the trophy room.%s" % [str(h.species), "\n" + told if told != "" else ""], 6.0)
				_focus_at = b.get_global_rect().get_center(); _render_lodge())
	if not up.is_empty():
		mount_box.add_child(_label("On the wall", 20, ACCENT))
		var flow := HFlowContainer.new(); flow.add_theme_constant_override("h_separation", 8); flow.add_theme_constant_override("v_separation", 6); mount_box.add_child(flow)
		for h in up:
			var b := Button.new(); b.text = "%s %s   (take down)" % [h.species, str(h.score)]; b.add_theme_font_size_override("font_size", 13); flow.add_child(b)
			b.pressed.connect(func(): TrophyRoom.take_down(h); _focus_at = b.get_global_rect().get_center(); _render_lodge())
	mount_box.add_child(HSeparator.new())

signal hall_open(room)
## Into the trophy room. The lodge screen waits behind it.
func visit_hall() -> void:
	if hall != null: return
	var own := get_viewport().gui_get_focus_owner()
	if own != null: own.release_focus()
	hall = TrophyRoom.new(); hall_open.emit(hall)              # main hands it the animals, the fire's sound and the daylight
	hall.left.connect(func(): hall = null; _render_lodge())
	root.add_child(hall)

const PHOTOS_SHOWN := 24
func _render_photos() -> void:
	for c in photo_grid.get_children(): photo_grid.remove_child(c); c.queue_free()
	var hs: Array = Game.profile.harvests
	for i in range(hs.size() - 1, -1, -1):
		if photo_grid.get_child_count() >= PHOTOS_SHOWN: break
		var h: Dictionary = hs[i]
		_thumb(photo_grid, str(h.get("photo", "")), "%s, %s  ·  %s  ·  score %s  ·  %s" % [h.species, h.sex, Game.weight(h.weight), str(h.score), Game.dist(h.distance)], "%s  ·  %s" % [h.species, str(h.score)])
	photo_head.visible = photo_grid.get_child_count() > 0; photo_grid.visible = photo_head.visible

## A small picture that opens full size. Nothing if the file is gone.
func _thumb(grid: Control, file: String, cap: String, under: String) -> void:
	if file == "": return
	if not _thumbs.has(file):
		var img := Game.load_photo(file)
		if img != null: img.resize(int(190.0 * img.get_width() / img.get_height()), 190, Image.INTERPOLATE_LANCZOS)
		_thumbs[file] = ImageTexture.create_from_image(img) if img != null else null
	if _thumbs[file] == null: _thumbs.erase(file); return            # deleted by hand, or still being written
	var b := TextureButton.new(); b.texture_normal = _thumbs[file]; b.ignore_texture_size = true; b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED; b.custom_minimum_size = Vector2(228, 142)
	b.tooltip_text = cap; b.focus_mode = Control.FOCUS_ALL
	b.focus_entered.connect(func(): b.self_modulate = Color(1.35, 1.2, 0.95)); b.focus_exited.connect(func(): b.self_modulate = Color.WHITE)
	b.pressed.connect(func():
		var full := Game.load_photo(file)
		if full != null: view_photo(ImageTexture.create_from_image(full), cap))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); v.add_child(b); v.add_child(_label(under, 12, MUTED)); grid.add_child(v)

# ------------------------------------------------------------------ trail cameras
var cams_box: VBoxContainer
## What each camera on this reserve has seen, the newest place first.
func _render_cams() -> void:
	for c in cams_box.get_children(): cams_box.remove_child(c); c.queue_free()
	var up := {}
	for c in Game.profile.get("cams", {}).get(Reserve.id, []): up[int(c.key)] = c
	var by := {}
	for p in TrailCams._pics():
		if not by.has(int(p.key)): by[int(p.key)] = []
		by[int(p.key)].append(p)
	cams_box.add_child(_label("%s: %d of %d cameras out" % [Reserve.cfg.name, up.size(), TrailCams.MOST if Game.owns("trailcam") else 0], 20, ACCENT))
	var say := "Every place you have had a camera here. The bars show the hours at which animals passed: be there then."
	if not Game.owns("trailcam"): say = "The outfitter sells a set of four trail cameras. Put them where animals walk, and they show you who comes by, and when."
	elif by.is_empty(): say = "No pictures yet. In the field, {set_up} puts a camera up. Try the edge of a meadow, the water, or a scrape, then rest until morning and go and look."
	var l := _label(Controls.t(say), 14, MUTED); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(900, 0); cams_box.add_child(l)
	var keys := by.keys(); keys.sort(); keys.reverse()
	for k in keys:
		var list: Array = by[k]; var last: Dictionary = list[-1]
		var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 14); cams_box.add_child(head)
		var t := _label("Camera %s   ·   %s%s" % [last.cam, last.place, "" if up.has(k) else "   (taken down)"], 17); t.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(t)
		var b := Button.new(); b.text = "Look through %d picture%s" % [list.size(), "" if list.size() == 1 else "s"]; head.add_child(b)
		b.pressed.connect(func(): cam_view.open("Trail camera %s   ·   %s" % [last.cam, last.place], list))
		var bars := CamView.Hours.new(); bars.pics = list; bars.custom_minimum_size = Vector2(620, 64); cams_box.add_child(bars)

# ------------------------------------------------------------------ wildlife journal
var journal_box: VBoxContainer
func _render_journal() -> void:
	for c in journal_box.get_children(): journal_box.remove_child(c); c.queue_free()
	var seen := {}; var ss := Game.sightings()
	for s in ss: seen[s.species] = seen.get(s.species, 0) + 1
	var kinds := 0; var lines := []
	for rid in Reserve.ORDER:
		var names := []
		for k in Reserve.DEFS[rid].species:
			var n: String = AnimalManager.SPECIES[k].name; kinds += 0 if n in lines else 1; lines.append(n)
			names.append("[color=#8fd07a]%s (%d)[/color]" % [n, seen[n]] if seen.has(n) else "[color=#7d877f]%s[/color]" % n)
		lines.append("%s"); names.push_front("[color=#e8a33d]%s:[/color]  " % Reserve.DEFS[rid].name)
		var r := RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.text = names[0] + "   ·   ".join(names.slice(1)); r.focus_mode = Control.FOCUS_NONE; journal_box.add_child(r)
	var all := {}
	for rid in Reserve.ORDER: for k in Reserve.DEFS[rid].species: all[AnimalManager.SPECIES[k].name] = true
	var head := _label("%d of %d kinds photographed" % [seen.size(), all.size()], 20, ACCENT); journal_box.add_child(head); journal_box.move_child(head, 0)
	var say := _label("Choose \"Walk and watch\" on the main menu to go out with a camera instead of a gun. Every animal you photograph goes in here." if ss.is_empty() else "Newest first. The pictures are ordinary files in the photo folder.", 14, MUTED); journal_box.add_child(say)
	var grid := HFlowContainer.new(); grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 10); journal_box.add_child(grid)
	for i in range(ss.size() - 1, -1, -1):
		if grid.get_child_count() >= PHOTOS_SHOWN: break
		var s: Dictionary = ss[i]
		_thumb(grid, str(s.photo), "%s, %s  ·  %s  ·  %s  ·  %s" % [s.species, str(s.sex).to_lower(), str(s.doing).to_lower(), Game.dist(s.dist), Reserve.DEFS.get(s.reserve, {}).get("name", "")], "%s  ·  %s" % [s.species, str(s.doing).to_lower()])

var goals_box: VBoxContainer
const DONE := Color(0.56, 0.82, 0.48)
func _render_goals() -> void:
	Goals.check()
	for c in goals_box.get_children(): goals_box.remove_child(c); c.queue_free()
	var nx := Goals.next_rank()
	goals_box.add_child(_label(Goals.rank(), 24, ACCENT))
	goals_box.add_child(_label("%d of %d goals reached%s" % [Goals.count(), Goals.LIST.size(), "" if nx.is_empty() else "  ·  %d more for the title %s" % [int(nx[0]) - Goals.count(), nx[1]]], 15, MUTED))
	var gave := Goals.counted("meals")
	if gave > 0: goals_box.add_child(_label("Meat for about %s meals given to the food pantry" % _money(gave), 15, DONE))
	for i in Goals.GROUPS.size():
		goals_box.add_child(_label("%s   ($%d each)" % [Goals.GROUPS[i], Goals.PAY[i]], 19, ACCENT))
		var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 10); grid.add_theme_constant_override("v_separation", 8); goals_box.add_child(grid)
		for g in Goals.LIST:
			if int(g[1]) != i: continue
			var ok := Goals.done(g[0]); var need := Goals.need(g); var have := mini(Goals.have(g[0]), need)
			var box := PanelContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; box.custom_minimum_size = Vector2(440, 0); grid.add_child(box)
			var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.3, 0.5, 0.25, 0.28) if ok else Color(1, 1, 1, 0.05); sb.set_content_margin_all(9); sb.set_corner_radius_all(4)
			if ok: sb.border_color = DONE; sb.border_width_left = 4
			box.add_theme_stylebox_override("panel", sb)
			var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 1); box.add_child(v)
			var top := HBoxContainer.new(); v.add_child(top)
			var name := _label(g[2], 16, Color.WHITE if ok else Color(0.88, 0.9, 0.88)); name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(name)
			top.add_child(_label("Done" if ok else ("%s of %s" % [_money(have), _money(need)] if need > 1 else ""), 14, DONE if ok else MUTED))
			var what := _label(g[3], 13, MUTED); what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(what)

func _render_trophies() -> void:
	if lodge_tabs.current_tab == 2: _render_mounts(); _render_photos()
	var hs: Array = Game.profile.harvests
	if hs.is_empty():
		trophy_box.text = "[color=#a9b2aa]The wall is bare. Your harvests will hang here: best of each species first, then the full log.[/color]"; return
	var best := {}
	var total := 0
	for h in hs:
		total += int(h.pay)
		if not best.has(h.species) or float(h.score) > float(best[h.species].score): best[h.species] = h
	var t := "[font_size=20][color=#e8a33d]Best of each species[/color][/font_size]\n\n[table=5]"
	for sp in best:
		var h: Dictionary = best[sp]
		t += "[cell][b]%s[/b]   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]score %s   [/cell][cell]%s[/cell]" % [sp, h.sex, Game.weight(h.weight), str(h.score), Game.dist(h.distance)]
	t += "[/table]\n\n[font_size=20][color=#e8a33d]Harvest log[/color][/font_size]   %d animals · $%s earned\n\n[table=6]" % [hs.size(), _money(total)]
	t += "[cell][b]Species[/b]   [/cell][cell][b]Sex[/b]   [/cell][cell][b]Weight[/b]   [/cell][cell][b]Score[/b]   [/cell][cell][b]Shot[/b]   [/cell][cell][b]Paid[/b][/cell]"
	for i in range(hs.size() - 1, maxi(-1, hs.size() - 41), -1):
		var h: Dictionary = hs[i]
		t += "[cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]%s   [/cell][cell]$%d[/cell]" % [h.species, h.sex, Game.weight(h.weight), str(h.score), Game.dist(h.distance), int(h.pay)]
	trophy_box.text = t + "[/table]"

func _render_travel() -> void:
	for c in travel_box.get_children(): c.queue_free()
	if lodge_in_world:
		travel_box.add_child(_label("Rest", 20, ACCENT))
		var rh := HBoxContainer.new(); rh.add_theme_constant_override("separation", 6); travel_box.add_child(rh)
		for o in [[5.5, "Until dawn"], [8.0, "Until morning"], [12.0, "Until midday"], [15.5, "Until afternoon"], [18.25, "Until dusk"], [22.0, "Until night"]]:
			var b := Button.new(); b.text = o[1]; rh.add_child(b)
			b.pressed.connect(func(): rest_until.emit(o[0]); close_lodge())
		travel_box.add_child(_label("Fast travel in this reserve", 20, ACCENT))
		for p in lodge_points:
			if not p.kind in ["lodge", "camp"]: continue
			var b := Button.new(); b.text = p.name; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; travel_box.add_child(b)
			b.pressed.connect(func(): fast_travel.emit(p); close_lodge())
	travel_box.add_child(_label("Reserves", 20, ACCENT))
	for rid in Reserve.ORDER:
		var d: Dictionary = Reserve.DEFS[rid]
		var names := []
		for k in d.species: names.append("%s" % AnimalManager.SPECIES[k].name)
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.disabled = rid == Reserve.id and lodge_in_world
		b.text = "%s  —  %s%s\n%s" % [d.name, d.region, "   (you are here)" if rid == Reserve.id and lodge_in_world else "", ", ".join(names)]
		travel_box.add_child(b)
		b.pressed.connect(func(): lodge.visible = false; travel.emit(rid))


# ================================================================== custom-drawn widgets
## The mark for an animal that was shot and not harvested: a cross where it was hit, a filled dot where it lies.
const SHOT := Color(1.0, 0.3, 0.55)
static func draw_shot(on: Control, p: Vector2, r: float, found: bool) -> void:
	if found:
		on.draw_circle(p, r + 1.5, Color.BLACK); on.draw_circle(p, r, SHOT); return
	for w in [[5.0, Color.BLACK], [2.5, SHOT]]:
		on.draw_line(p + Vector2(-r, -r), p + Vector2(r, r), w[1], w[0]); on.draw_line(p + Vector2(-r, r), p + Vector2(r, -r), w[1], w[0])

class Compass extends Control:
	var hud
	const PX := 3.0
	func _draw() -> void:
		var s: Dictionary = hud.state
		if s.is_empty(): return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.07, 0.6))
		var heading: float = s.heading
		var cx := size.x / 2.0
		var font := get_theme_default_font()
		var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
		for d in range(-360, 721, 15):
			var x := cx + (d - heading) * PX
			if x < 0 or x > size.x: continue
			var n := posmod(d, 360)
			if names.has(n):
				var big := n % 90 == 0
				var txt: String = names[n]
				var fs := 17 if big else 13
				var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(x - w / 2.0, 24), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if big else Color(0.8, 0.8, 0.8))
			else:
				draw_line(Vector2(x, 4), Vector2(x, 12), Color(1, 1, 1, 0.35), 1.0)
				var t := str(n); var w2 := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				draw_string(font, Vector2(x - w2 / 2.0, 26), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.4))
		for sh in s.get("shots", []):              # animals hit and not yet harvested
			var at: Vector3 = sh.pos if sh.found == null else sh.found
			var me: Vector3 = s.player.global_position
			var off := wrapf(rad_to_deg(atan2(at.x - me.x, -(at.z - me.z))) - heading, -180.0, 180.0)
			if absf(off) < 92.0: HUD.draw_shot(self, Vector2(cx + off * PX, 14), 5.0, sh.found != null)
		if s.waypoint != null:
			var pp: Vector3 = s.player.global_position
			var b := fposmod(rad_to_deg(atan2(s.waypoint.x - pp.x, -(s.waypoint.z - pp.z))), 360.0)
			var rel := wrapf(b - heading, -180.0, 180.0)
			if absf(rel) < 92.0:
				var x := cx + rel * PX
				draw_colored_polygon(PackedVector2Array([Vector2(x, 6), Vector2(x + 6, 14), Vector2(x, 22), Vector2(x - 6, 14)]), ACCENT)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, size.y), Vector2(cx + 6, size.y), Vector2(cx, size.y - 8)]), ACCENT)

class WindRose extends Control:
	var hud
	func _draw() -> void:
		var s: Dictionary = hud.state
		if s.is_empty(): return
		var c := Vector2(size.x / 2.0, 48)
		draw_arc(c, 44, 0, TAU, 48, Color(1, 1, 1, 0.3), 2.0)
		var rel := deg_to_rad(s.wind.bearing() - s.heading)
		var pts := PackedVector2Array([Vector2(0, -36), Vector2(9, -16), Vector2(3, -16), Vector2(3, 30), Vector2(-3, 30), Vector2(-3, -16), Vector2(-9, -16)])
		for i in pts.size(): pts[i] = c + pts[i].rotated(rel)
		draw_colored_polygon(pts, Color(0.62, 0.83, 1.0))
		draw_circle(c, 4, Color.WHITE)
		var font := get_theme_default_font()
		var t := "Wind " + Game.wind_speed(s.wind.speed)
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(c.x - w / 2.0, 114), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.78, 0.75))

## The last paper target hit on the shooting range, as a spotter would see it: every hole, the group and where it sits.
class RangeCard extends Control:
	var hud
	func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _draw() -> void:
		var c = hud.state.get("card")
		if c == null: return
		var font := get_theme_default_font()
		draw_rect(Rect2(Vector2.ZERO, size), HUD.PANEL); draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.12), false, 1.0)
		var face := Rect2(10, 10, size.x - 20, size.x - 20)
		var k: float = face.size.x / c.size; var m := face.get_center(); var ring: float = c.ring
		var ink := Color(0.05, 0.05, 0.05); var grid := Color(0.55, 0.62, 0.66, 0.35)
		draw_rect(face, Color(0.92, 0.9, 0.83))
		for i in range(1, int(c.size)):
			draw_line(face.position + Vector2(i * k, 0), face.position + Vector2(i * k, face.size.y), grid)
			draw_line(face.position + Vector2(0, i * k), face.position + Vector2(face.size.x, i * k), grid)
		for i in range(3, 6):
			if ring * i * 2.0 < c.size: draw_arc(m, ring * i * k, 0, TAU, 64, ink, 1.0, true)
		draw_circle(m, ring * 2.0 * k, ink); draw_arc(m, ring * k, 0, TAU, 48, Color(0.9, 0.9, 0.9), 1.0, true)
		draw_circle(m, ring * 0.4 * k, HUD.ACCENT)
		var holes: Array = c.holes
		for i in holes.size():
			var p: Vector2 = m + Vector2(holes[i].x, -holes[i].y) * k
			var last: bool = i == holes.size() - 1
			draw_circle(p, 4.5 if last else 3.5, Color(1.0, 0.25, 0.2) if last else Color(0.86, 1.0, 0.1)); draw_circle(p, 1.6, Color.BLACK)
		var y := face.end.y + 20
		draw_string(font, Vector2(12, y), "Target at " + c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HUD.ACCENT); y += 19
		for line in ShootingRange.reading(holes).split("\n"):
			draw_string(font, Vector2(12, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14); y += 18

class StanceIcon extends Control:
	var hud
	func _draw() -> void:
		var s: Dictionary = hud.state
		if s.is_empty(): return
		var col := Color.WHITE; var w := 3.4
		match s.player.stance:
			"stand":
				draw_circle(Vector2(20, 7), 5, col)
				for seg in [[Vector2(20, 12), Vector2(20, 31)], [Vector2(20, 16), Vector2(11, 26)], [Vector2(20, 16), Vector2(29, 26)], [Vector2(20, 31), Vector2(13, 50)], [Vector2(20, 31), Vector2(27, 50)]]:
					draw_line(seg[0], seg[1], col, w, true)
			"crouch":
				draw_circle(Vector2(17, 18), 5, col)
				for seg in [[Vector2(18, 23), Vector2(22, 36)], [Vector2(19, 26), Vector2(30, 32)], [Vector2(22, 36), Vector2(31, 41)], [Vector2(31, 41), Vector2(29, 50)], [Vector2(22, 36), Vector2(13, 43)], [Vector2(13, 43), Vector2(15, 50)]]:
					draw_line(seg[0], seg[1], col, w, true)
			"prone":
				draw_circle(Vector2(34, 40), 5, col)
				draw_line(Vector2(29, 43), Vector2(10, 44), col, w, true); draw_line(Vector2(10, 44), Vector2(2, 46), col, w, true)
				draw_line(Vector2(27, 43), Vector2(37, 48), col, w, true)

## Labels for marks that sit too close together to label in place (bow pins, scope holdover marks): the labels
## stack in a column at x_text, at least 17 px apart and centred on the marks, each joined to its mark by a thin line.
static func callouts(ci: CanvasItem, font: Font, pts: Array, labels: Array, colors: Array, x_text: float) -> void:
	var ys := []
	for i in pts.size(): ys.append(maxf(pts[i].y, ys[i - 1] + 17.0) if i > 0 else pts[i].y)
	var shift := 0.0
	for i in pts.size(): shift += (ys[i] - pts[i].y) / pts.size()
	for i in pts.size():
		var y: float = ys[i] - shift
		var a: Vector2 = pts[i] + Vector2(24, 0); var b := Vector2(x_text - 6, y)
		ci.draw_polyline(PackedVector2Array([a, Vector2(a.x + 10, a.y), b]), Color(0, 0, 0, 0.75), 2.5, true)
		ci.draw_polyline(PackedVector2Array([a, Vector2(a.x + 10, a.y), b]), Color(colors[i], 0.8), 1.0, true)
		ci.draw_string_outline(font, Vector2(x_text, y + 5), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.85))
		ci.draw_string(font, Vector2(x_text, y + 5), labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, colors[i])

class ScopeOverlay extends Control:
	var mode := 0   # 0 = rifle scope, 1 = binoculars
	var hud
	var _bino_mat: ShaderMaterial
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _draw() -> void:
		var c := size / 2.0
		var r := size.y * 0.44
		var black := Color(0, 0, 0)
		if mode == 0:
			# mask outside a circle with a thick ring polygon
			_ring(c, r, maxf(size.x, size.y), black)
			draw_arc(c, r, 0, TAU, 128, Color(0, 0, 0, 0.6), r * 0.04)
			var thick := r * 0.022; var thin := maxf(1.2, r * 0.0035); var gap := r * 0.14
			draw_line(Vector2(c.x - r, c.y), Vector2(c.x - gap, c.y), black, thick); draw_line(Vector2(c.x + gap, c.y), Vector2(c.x + r, c.y), black, thick)
			draw_line(Vector2(c.x, c.y + gap), Vector2(c.x, c.y + r), black, thick); draw_line(Vector2(c.x, c.y - r), Vector2(c.x, c.y - gap), black, thick)
			draw_line(Vector2(c.x - gap, c.y), Vector2(c.x + gap, c.y), black, thin); draw_line(Vector2(c.x, c.y - gap), Vector2(c.x, c.y + gap), black, thin)
			_holdover(c, r, thin)
		else:
			# smooth twin-circle mask drawn by a shader (replaces the old jagged scanline mask)
			if _bino_mat == null:
				_bino_mat = ShaderMaterial.new(); var sh := Shader.new()
				sh.code = "shader_type canvas_item; uniform vec2 res = vec2(16.0, 9.0); void fragment(){ vec2 p = (UV - 0.5) * res / res.y; float r = 0.40; float d = min(length(p - vec2(-0.25, 0.0)), length(p - vec2(0.25, 0.0))); float edge = smoothstep(r - 0.035, r + 0.004, d); float vign = smoothstep(r * 0.4, r, d); float glint = smoothstep(r - 0.05, r - 0.015, d) * (1.0 - edge) * max(0.0, -p.y) * 0.6; vec2 a = abs(p); float br = step(abs(max(a.x, a.y) - 0.035), 0.0013) * step(0.02, min(a.x, a.y)); vec4 mask = vec4(0.01, 0.015, 0.03, max(edge, vign * 0.5)); mask = mix(mask, vec4(0.6, 0.75, 1.0, 0.25), glint); COLOR = mix(mask, vec4(0.95, 0.3, 0.15, 0.9), br * (1.0 - edge)); }"
				_bino_mat.shader = sh; material = _bino_mat
			_bino_mat.set_shader_parameter("res", size)
			draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
			return
			var r2 := size.y * 0.36
			var pts := PackedVector2Array()
			# draw black everywhere except two overlapping circles: build per-scanline rects
			var step := 2.0
			var y := 0.0
			while y < size.y:
				var spans := []
				for cx in [c.x - r2 * 0.62, c.x + r2 * 0.62]:
					var dy := y - c.y
					if absf(dy) < r2:
						var dx := sqrt(r2 * r2 - dy * dy); spans.append([cx - dx, cx + dx])
				if spans.is_empty():
					draw_rect(Rect2(0, y, size.x, step), black)
				else:
					var lo: float = spans[0][0]; var hi: float = spans[-1][1]
					draw_rect(Rect2(0, y, lo, step), black); draw_rect(Rect2(hi, y, size.x - hi, step), black)
				y += step
	## Holdover marks on the lower post: one bar per distance, where to put on the animal at that range
	## (worked out from the loaded ammunition and the zoom, so they're right at any magnification).
	func _holdover(c: Vector2, r: float, thin: float) -> void:
		if hud == null or hud.state.is_empty(): return
		var holds: Array = hud.state.get("holds", [])
		if holds.is_empty(): return
		var k := (size.y * 0.5) / tan(deg_to_rad(float(hud.state.get("fov", 70.0))) * 0.5)
		var font := get_theme_default_font()
		var ink := Color(0, 0, 0)
		var pts := []; var lbls := []; var cols := []
		var gap_px := INF; var last_y := c.y
		for i in holds.size():
			var y: float = c.y + tan(holds[i][1]) * k
			if y > c.y + r * 0.9: break
			gap_px = minf(gap_px, y - last_y); last_y = y
			pts.append(Vector2(c.x, y)); lbls.append(str(int(holds[i][0]))); cols.append(Color(1, 1, 1, 0.95))
		var zero: int = int(hud.state.get("zero", 0))
		var note := "Zero %d %s · marks in %s" % [zero, Game.unit(), "yards" if Game.yards() else "metres"]
		if pts.size() and gap_px >= 3.0:
			for i in pts.size():
				var w := r * (0.05 - 0.007 * i)
				draw_line(pts[i] - Vector2(w, 0), pts[i] + Vector2(w, 0), ink, thin * 1.6)
			HUD.callouts(self, font, pts, lbls, cols, c.x + r * 0.16)
		elif pts.size():
			note = "Zoom in to see the holdover marks · zero %d %s" % [zero, Game.unit()]
		draw_string_outline(font, Vector2(c.x - r * 0.42, c.y + r * 0.82), note, HORIZONTAL_ALIGNMENT_CENTER, r * 0.84, 13, 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(c.x - r * 0.42, c.y + r * 0.82), note, HORIZONTAL_ALIGNMENT_CENTER, r * 0.84, 13, Color(1, 1, 1, 0.8))

	func _ring(c: Vector2, r_in: float, r_out: float, col: Color) -> void:
		var n := 96
		for i in n:
			var a0 := TAU * i / n; var a1 := TAU * (i + 1) / n
			draw_colored_polygon(PackedVector2Array([c + Vector2(cos(a0), sin(a0)) * r_in, c + Vector2(cos(a0), sin(a0)) * r_out,
				c + Vector2(cos(a1), sin(a1)) * r_out, c + Vector2(cos(a1), sin(a1)) * r_in]), col)
	func _process(_dt: float) -> void:
		if visible: queue_redraw()

class MapView extends Control:
	var hud
	var tex: Texture2D
	var world_size := 2048.0
	var zoom := 1.0                 # 1 = whole reserve, up to 8x
	var center := Vector2.ZERO      # world XZ at the middle of the view
	var _drag_from = null
	var _dragged := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP; clip_contents = true
	func _side() -> float: return minf(size.x, size.y)
	func _mpp() -> float: return world_size / zoom / _side()      # metres per pixel
	func _to_world(px: Vector2) -> Vector2: return center + (px - Vector2.ONE * _side() / 2.0) * _mpp()
	func _to_px(x: float, z: float) -> Vector2: return (Vector2(x, z) - center) / _mpp() + Vector2.ONE * _side() / 2.0
	func _clamp_center() -> void:
		var half := world_size / zoom / 2.0
		center = center.clamp(Vector2.ONE * (-world_size / 2.0 + half), Vector2.ONE * (world_size / 2.0 - half))
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton:
			if e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
				var before := _to_world(e.position)
				zoom = clampf(zoom * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 1.0, 8.0)
				center += before - _to_world(e.position); _clamp_center(); queue_redraw()
			elif e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					_drag_from = e.position; _dragged = false
				else:
					if not _dragged:
						var w := _to_world(e.position); hud.waypoint_set.emit(Vector3(w.x, 0, w.y))
					_drag_from = null
			elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed: hud.waypoint_set.emit(null)
		elif e is InputEventMouseMotion and _drag_from != null:
			if e.position.distance_to(_drag_from) > 4.0: _dragged = true
			if _dragged:
				center -= e.relative * _mpp(); _clamp_center(); queue_redraw()
	## A stick moves the map under a cross in the middle, the triggers (or up and down on the D-pad) zoom.
	func _process(dt: float) -> void:
		if not Controls.by_pad or Controls.pad < 0 or not is_visible_in_tree(): return
		var ax := 2 if Controls.mode() == "pad_right" else 0; var j: int = Controls.pad
		var v := Vector2(Input.get_joy_axis(j, ax as JoyAxis), Input.get_joy_axis(j, (ax + 1) as JoyAxis))
		if v.length() > 0.2: center += v * v.length() * dt * world_size / zoom * 0.7; _clamp_center()
		var z := float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP)) - float(Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN)) + Controls.throttle()
		if ax == 2: z += float(Input.is_joy_button_pressed(j, JOY_BUTTON_Y)) - float(Input.is_joy_button_pressed(j, JOY_BUTTON_X))
		if absf(z) > 0.1: zoom = clampf(zoom * exp(z * dt * 1.4), 1.0, 8.0); _clamp_center()
	## A waypoint under the cross, or none if it is already there.
	func mark_middle() -> void:
		var w = hud.state.get("waypoint")
		hud.waypoint_set.emit(null if w != null and Vector2(w.x, w.z).distance_to(center) < 14.0 * _mpp() else Vector3(center.x, 0, center.y))
	func centre_on(p: Vector3) -> void:
		center = Vector2(p.x, p.z); _clamp_center()
	func _draw() -> void:
		var s: Dictionary = hud.state
		if tex == null or s.is_empty(): return
		var side := minf(size.x, size.y)
		var tw := float(tex.get_width())
		var view := world_size / zoom
		var src := Rect2((center - Vector2.ONE * view / 2.0 + Vector2.ONE * world_size / 2.0) / world_size * tw, Vector2.ONE * view / world_size * tw)
		draw_texture_rect_region(tex, Rect2(0, 0, side, side), src)
		var font := get_theme_default_font()
		var gstep := 100.0 if zoom >= 2.0 else 256.0
		var g0 := _to_world(Vector2.ZERO); var g1 := _to_world(Vector2.ONE * side)
		var gx := ceilf(g0.x / gstep) * gstep
		while gx < g1.x:
			var px := _to_px(gx, 0).x; draw_line(Vector2(px, 0), Vector2(px, side), Color(0, 0, 0, 0.18)); gx += gstep
		var gz := ceilf(g0.y / gstep) * gstep
		while gz < g1.y:
			var pz := _to_px(0, gz).y; draw_line(Vector2(0, pz), Vector2(side, pz), Color(0, 0, 0, 0.18)); gz += gstep
		if s.has("lodge"):
			var l := _to_px(s.lodge.x, s.lodge.z)
			draw_rect(Rect2(l - Vector2(5, 5), Vector2(10, 10)), Color(0.17, 0.11, 0.06)); draw_string(font, l + Vector2(8, 5), "Lodge", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ACCENT)
		for h in Game.profile.harvests:
			if h.has("x") and h.get("reserve", "cascade") == Reserve.id: draw_circle(_to_px(h.x, h.z), 4, Color(0.85, 0.33, 0.31))
		for pt in s.get("points", []):
			var q := _to_px(pt.pos.x, pt.pos.z)
			if pt.kind == "camp":
				draw_colored_polygon(PackedVector2Array([q + Vector2(0, -7), q + Vector2(7, 5), q + Vector2(-7, 5)]), Color(0.93, 0.87, 0.7))
				draw_string(font, q + Vector2(9, 5), pt.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)
			elif pt.kind == "atv":
				draw_circle(q, 5, Color(0.42, 0.66, 0.36))
				draw_arc(q, 5, 0, TAU, 16, Color(0.1, 0.14, 0.1), 1.5)
				if zoom >= 2.0: draw_string(font, q + Vector2(9, 4), "Quad", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.6, 0.85, 0.55))
			elif pt.kind == "hide":
				var leaf := Color(0.5, 0.78, 0.45)
				if Stands.DECOYS.has(pt.what): draw_circle(q, 4.5, leaf); draw_line(q + Vector2(0, 4), q + Vector2(0, 9), leaf, 2.0)
				elif pt.what == "blind": draw_colored_polygon(PackedVector2Array([q + Vector2(-6, 5), q + Vector2(-4, -4), q + Vector2(4, -4), q + Vector2(6, 5)]), leaf)
				else: draw_line(q + Vector2(0, -7), q + Vector2(0, 7), leaf, 2.5); draw_line(q + Vector2(0, -2), q + Vector2(6, -2), leaf, 2.5)
				if zoom >= 2.0: draw_string(font, q + Vector2(9, 4), pt.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.92, 0.65))
			elif pt.kind == "cam":
				draw_rect(Rect2(q - Vector2(6, 4), Vector2(12, 9)), Color(0.1, 0.12, 0.1)); draw_rect(Rect2(q - Vector2(6, 4), Vector2(12, 9)), Color(0.75, 0.85, 1.0), false, 1.5); draw_circle(q + Vector2(0, 0.5), 2.2, Color(0.75, 0.85, 1.0))
				if zoom >= 2.0: draw_string(font, q + Vector2(9, 4), pt.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 0.88, 1.0))
			elif pt.kind == "range":
				draw_circle(q, 6, Color(0.95, 0.9, 0.75)); draw_circle(q, 4, Color(0.1, 0.1, 0.1)); draw_circle(q, 1.6, ACCENT)
				if zoom >= 2.0: draw_string(font, q + Vector2(9, 4), "Range", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.9, 0.75))
			elif pt.kind == "tower":
				draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(0.95, 0.9, 0.75), false, 2.0)
				if zoom >= 2.0: draw_string(font, q + Vector2(8, 4), pt.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.9, 0.75))
		for pl in Reserve.places():
			var pq := Vector2(pl[1], pl[2]); var pp2 := _to_px(pq.x, pq.y)
			if pp2.x > 0 and pp2.y > 0 and pp2.x < side and pp2.y < side:
				var tw2 := font.get_string_size(pl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string_outline(font, pp2 - Vector2(tw2 / 2.0, 0), pl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
				draw_string(font, pp2 - Vector2(tw2 / 2.0, 0), pl[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.93, 0.95, 0.9))
		var hd = s.get("heard")
		if hd != null and float(s.clock) - float(hd.at) < 0.25:
			var hq := _to_px(hd.x, hd.z)
			draw_arc(hq, 10, 0, TAU, 24, Color(0.5, 0.85, 1.0), 2.0); draw_circle(hq, 3, Color(0.5, 0.85, 1.0))
			draw_string(font, hq + Vector2(13, 4), hd.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.92, 1.0))
		var tr = s.get("tracks")
		if tr:
			for i in tr.highlighted: draw_circle(_to_px(tr.pos[i].x, tr.pos[i].z), 2.0, Color(1.0, 0.6, 0.15))
			for e in tr.read_log:
				var lp := _to_px(e.x, e.z)
				draw_polyline(PackedVector2Array([lp + Vector2(0, -6), lp + Vector2(6, 0), lp + Vector2(0, 6), lp + Vector2(-6, 0), lp + Vector2(0, -6)]), Color(1.0, 0.6, 0.15), 2.0)
		for sh in s.get("shots", []):            # animals hit and not yet harvested
			var sq := _to_px(sh.pos.x, sh.pos.z)
			var tag: String = sh.name + ("  ·  shot here" if sh.found == null else "  ·  lying here")
			var tq := sq
			if sh.found != null:
				tq = _to_px(sh.found.x, sh.found.z)
				draw_dashed_line(sq, tq, SHOT, 1.5, 5.0); HUD.draw_shot(self, tq, 5.0, true)
			HUD.draw_shot(self, sq, 5.0, false)
			draw_string_outline(font, tq + Vector2(10, 5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.75))
			draw_string(font, tq + Vector2(10, 5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.72, 0.82))
		for f in s.get("friends", []):          # other hunters in a multiplayer hunt
			var fq := _to_px(f.x, f.z)
			draw_circle(fq, 6, Color(1.0, 0.42, 0.08)); draw_arc(fq, 6, 0, TAU, 16, Color.BLACK, 1.5)
			draw_string_outline(font, fq + Vector2(9, 5), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
			draw_string(font, fq + Vector2(9, 5), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.75, 0.5))
		var pp: Vector3 = s.player.global_position
		if s.waypoint != null:
			var w := _to_px(s.waypoint.x, s.waypoint.z)
			draw_polyline(PackedVector2Array([w + Vector2(0, -9), w + Vector2(7, 0), w + Vector2(0, 9), w + Vector2(-7, 0), w + Vector2(0, -9)]), ACCENT, 3.0)
			draw_string(font, w + Vector2(10, -8), Game.dist(Vector2(s.waypoint.x - pp.x, s.waypoint.z - pp.z).length()), HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		var c := _to_px(pp.x, pp.z)
		var a := deg_to_rad(s.heading)
		var arrow := PackedVector2Array([Vector2(0, -11), Vector2(7, 8), Vector2(0, 4), Vector2(-7, 8)])
		for i in arrow.size(): arrow[i] = c + arrow[i].rotated(a)
		draw_colored_polygon(arrow, Color.WHITE); arrow.append(arrow[0]); draw_polyline(arrow, Color.BLACK, 2.0)
		var bar_n := 100.0 if zoom >= 2.5 else 200.0
		var bar := Game.u(bar_n)
		draw_rect(Rect2(10, side - 30, 150, 22), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(16, side - 18, bar / _mpp(), 3), Color.WHITE)
		draw_string(font, Vector2(22 + bar / _mpp(), side - 13), "%d %s" % [int(bar_n), Game.unit()], HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
		draw_rect(Rect2(side - 170, side - 140, 160, 130), Color(0, 0, 0, 0.6))
		var ly := side - 120.0
		for item in [["You", Color.WHITE], ["Waypoint", ACCENT], ["Your harvests", Color(0.85, 0.33, 0.31)], ["Shot, not harvested", SHOT], ["Tracks read / trail", Color(1.0, 0.6, 0.15)], ["Water", Color(0.2, 0.36, 0.44)]]:
			draw_circle(Vector2(side - 156, ly - 4), 5, item[1]); draw_string(font, Vector2(side - 144, ly), item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12); ly += 20
		draw_string(font, Vector2(14, 22), ("Triggers" if Controls.by_pad else "Wheel") + ": zoom %.1fx  ·  dark green = timber, pale = meadow, brown = trails, ▲ camp, □ tower" % zoom, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
		if Controls.by_pad:
			var mid := Vector2.ONE * side * 0.5
			for q in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: draw_line(mid + q * 5.0, mid + q * 16.0, Color.BLACK, 4.0); draw_line(mid + q * 5.0, mid + q * 16.0, ACCENT, 2.0)
		draw_string(font, Vector2(side - 46, 26), "N ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)


## Looking through the camera: the frame of the picture, thirds, and a mark in the middle that turns green on an animal.
class Viewfinder extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _process(_dt: float) -> void:
		if visible: queue_redraw()
	func _draw() -> void:
		var w := minf(size.x, size.y * 1.5); var r := Rect2((size.x - w) * 0.5, 0, w, size.y); var c := size * 0.5
		for x in [Rect2(0, 0, r.position.x, size.y), Rect2(r.end.x, 0, size.x - r.end.x, size.y)]: draw_rect(x, Color(0, 0, 0, 0.88))
		for k in [1.0 / 3.0, 2.0 / 3.0]:
			draw_line(Vector2(r.position.x + w * k, 0), Vector2(r.position.x + w * k, size.y), Color(1, 1, 1, 0.13)); draw_line(Vector2(r.position.x, size.y * k), Vector2(r.end.x, size.y * k), Color(1, 1, 1, 0.13))
		var got: bool = get_parent().get_parent().get_parent().state.get("bino_id", "") != ""
		var col := Color(0.5, 0.95, 0.45) if got else Color(1, 1, 1, 0.7); var b := size.y * 0.07; var e := b * 0.45
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var p := c + Vector2(b * 1.35 * sx, b * sy); draw_polyline(PackedVector2Array([p - Vector2(e * sx, 0), p, p - Vector2(0, e * sy)]), col, 2.0)

class BowSight extends Control:
	var hud
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	func _draw() -> void:
		var s: Dictionary = hud.state
		if s.is_empty(): return
		var c: Vector2 = s.get("aim_px", size / 2.0)
		var pins: Array = s.get("pins", [])
		var k := (size.y * 0.5) / tan(deg_to_rad(float(s.get("fov", 70.0))) * 0.5)
		var font := get_theme_default_font()
		var cols := [Color(0.35, 1.0, 0.35), Color(1.0, 0.9, 0.25), Color(1.0, 0.35, 0.25), Color(0.35, 1.0, 0.35)]
		if pins.size() > 1:
			draw_arc(c + Vector2(0, tan(pins[-1][1]) * k * 0.5), tan(pins[-1][1]) * k * 0.5 + 34.0, 0, TAU, 64, Color(0, 0, 0, 0.75), 5.0)
		var pts := []; var lbls := []; var pc := []
		for i in pins.size():
			var p := c + Vector2(0, tan(pins[i][1]) * k)
			if pins.size() > 1:
				draw_line(p + Vector2(4, 0), p + Vector2(22, 0), Color(0, 0, 0, 0.8), 2.0)
				draw_circle(p, 3.2, cols[i % 4])
				pts.append(p); lbls.append("%d %s" % [int(pins[i][0]), Game.unit()]); pc.append(cols[i % 4])
			else:
				draw_arc(p, 9.0, 0, TAU, 24, Color(1, 1, 1, 0.5), 1.5)
		if pts.size(): HUD.callouts(self, font, pts, lbls, pc, c.x + 70.0)
