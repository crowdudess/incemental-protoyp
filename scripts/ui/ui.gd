extends CanvasLayer
## All 2D interface: industrial HUD, inventory, terminal (opened from the physical kiosk),
## inspection overlay, pause menu, title card and ending sequence.

var world: Node
var player: Node

var font: SystemFont
var _root: Control
# HUD
var _money: Label
var _rate: Label
var _lifetime: Label
var _weight_bar: ProgressBar
var _weight_lbl: Label
var _status: Label
var _cure_bar: ProgressBar
var _cure_lbl: Label
var _prompt: RichTextLabel
var _hold: ProgressBar
var _feed: VBoxContainer
var _crosshair: Control
var _power_warn: Label
var _depth: Label
# panels
var _inv_panel: PanelContainer
var _inv_list: ItemList
var _inv_detail: RichTextLabel
var _inv_ids: Array = []
var _term_panel: PanelContainer
var _term_tabs: TabContainer
var _term_money: Label
var _term_rows := {}
var _records: RichTextLabel
var _protocol: VBoxContainer
var _inspect_panel: PanelContainer
var _inspect_text: RichTextLabel
var _inspect_cb: Callable
var _pause_panel: PanelContainer
var _title_panel: Control
var _ending: Control
var _pending_ending := false
var _refresh_t := 0.0

const C_BG := Color(0.06, 0.065, 0.055, 0.92)
const C_EDGE := Color("8a7a3a")
const C_TEXT := Color("d0c8a8")
const C_DIM := Color("807a64")
const C_GOOD := Color("9ad070")
const C_BAD := Color("d06040")

func _ready() -> void:
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "Liberation Mono", "monospace"])
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 16
	th.set_color("font_color", "Label", C_TEXT)
	th.set_stylebox("panel", "PanelContainer", _box(C_BG, C_EDGE))
	th.set_stylebox("normal", "Button", _box(Color("1e1f1a"), Color("5a5236")))
	th.set_stylebox("hover", "Button", _box(Color("2c2b20"), C_EDGE))
	th.set_stylebox("pressed", "Button", _box(Color("3a3624"), Color("d8c070")))
	th.set_stylebox("disabled", "Button", _box(Color("141411"), Color("2a2820")))
	th.set_color("font_color", "Button", C_TEXT)
	th.set_color("font_disabled_color", "Button", Color("5a5648"))
	th.set_stylebox("panel", "TabContainer", _box(Color(0, 0, 0, 0.3), Color("3a3424")))
	th.set_stylebox("tab_selected", "TabContainer", _box(Color("2c2b20"), C_EDGE))
	th.set_stylebox("tab_unselected", "TabContainer", _box(Color("141411"), Color("3a3424")))
	th.set_stylebox("tab_hovered", "TabContainer", _box(Color("22211a"), Color("5a5236")))
	th.set_color("font_selected_color", "TabContainer", Color("e8d890"))
	th.set_color("font_unselected_color", "TabContainer", C_DIM)
	th.set_stylebox("background", "ProgressBar", _box(Color("141411"), Color("3a3424")))
	th.set_stylebox("fill", "ProgressBar", _box(Color("8a7a2a"), Color("8a7a2a")))
	th.set_stylebox("panel", "ItemList", _box(Color(0, 0, 0, 0.3), Color("3a3424")))
	_root.theme = th
	_build_hud()
	_build_inventory()
	_build_terminal()
	_build_inspect()
	_build_pause()
	_build_title()
	Game.notify.connect(_on_notify)
	# the ending plays a few seconds after the subject is cured, so you see it happen
	Game.cure_found.connect(func(): get_tree().create_timer(7.0).timeout.connect(_play_ending))

func _box(bg: Color, edge: Color, w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_content_margin_all(8)
	return s

func _label(text: String, size := 16, color := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

# ================= HUD =================
func _build_hud() -> void:
	var tl := PanelContainer.new()
	_hud_panel = tl
	tl.position = Vector2(16, 16)
	tl.custom_minimum_size = Vector2(300, 0)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(tl)
	var v := VBoxContainer.new()
	tl.add_child(v)
	_money = _label("$0", 30, Color("e8d890"))
	v.add_child(_money)
	_rate = _label("$0/s", 15, C_GOOD)
	v.add_child(_rate)
	_lifetime = _label("", 13, C_DIM)
	v.add_child(_lifetime)
	v.add_child(HSeparator.new())
	_weight_lbl = _label("", 14)
	v.add_child(_weight_lbl)
	_weight_bar = ProgressBar.new()
	_weight_bar.show_percentage = false
	_weight_bar.custom_minimum_size = Vector2(0, 10)
	v.add_child(_weight_bar)
	_status = _label("", 13, C_DIM)
	v.add_child(_status)
	v.add_child(HSeparator.new())
	_depth = _label("", 13, Color("c0a060"))
	v.add_child(_depth)
	_cure_lbl = _label("CURE SIGNAL", 13, Color("40ffb0"))
	v.add_child(_cure_lbl)
	_cure_bar = ProgressBar.new()
	_cure_bar.show_percentage = false
	_cure_bar.custom_minimum_size = Vector2(0, 8)
	_cure_bar.add_theme_stylebox_override("fill", _box(Color("1a8a5a"), Color("40ffb0"), 1))
	v.add_child(_cure_bar)
	# crosshair
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.6)
	_crosshair.size = Vector2(4, 4)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position = Vector2(-2, -2)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)
	# prompt
	_prompt = RichTextLabel.new()
	_prompt.bbcode_enabled = true
	_prompt.fit_content = true
	_prompt.scroll_active = false
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.size = Vector2(700, 40)
	_prompt.position = Vector2(-350, 40)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_override("normal_font", font)
	_prompt.add_theme_font_size_override("normal_font_size", 17)
	_prompt.add_theme_color_override("default_color", C_TEXT)
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_root.add_child(_prompt)
	_hold = ProgressBar.new()
	_hold.set_anchors_preset(Control.PRESET_CENTER)
	_hold.size = Vector2(220, 8)
	_hold.position = Vector2(-110, 22)
	_hold.show_percentage = false
	_hold.max_value = 1.0
	_hold.visible = false
	_hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hold)
	# notification feed
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.position = Vector2(-470, 16)
	_feed.size = Vector2(450, 0)
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed)
	# power warning
	_power_warn = _label("", 22, C_BAD)
	_power_warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_power_warn.position = Vector2(-200, 70)
	_power_warn.size = Vector2(400, 30)
	_power_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_power_warn)
	# key hints
	var hint := _label("WASD move  SHIFT sprint  E use/dig/bag  LMB grab/throw  RMB suck  Q fire tank  TAB inventory  F flashlight  ESC menu", 12, Color(0.6, 0.58, 0.5, 0.6))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(16, -28)
	_root.add_child(hint)
	_hint_lbl = hint
	_fps_lbl = _label("", 13, Color("9ad070"))
	_fps_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_lbl.position = Vector2(-110, -28)
	_fps_lbl.visible = false
	_root.add_child(_fps_lbl)

func set_prompt(text: String) -> void:
	if _prompt.text != text:
		_prompt.text = "[center]" + text + "[/center]" if text != "" else ""

func set_hold(p: float) -> void:
	_hold.visible = p >= 0.0
	_hold.value = clampf(p, 0.0, 1.0)

func _on_notify(text: String, color: Color) -> void:
	var l := _label(text, 15, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(450, 0)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	_feed.add_child(l)
	if _feed.get_child_count() > 7:
		_feed.get_child(0).queue_free()
	var tw := l.create_tween()  # bound to the label: dies with it
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.5)
	tw.tween_callback(l.queue_free)

func _process(delta: float) -> void:
	var st: Dictionary = Game.stats
	_money.text = Game.money_str(Game.state["money"])
	_rate.text = "%s/s   x%.2f value" % [Game.money_str(Game.earn_rate), st["value_mult"]]
	_lifetime.text = "Lifetime %s   Processed %d" % [Game.money_str(Game.state["lifetime"]), Game.state["processed"]]
	var w := Game.inv_weight()
	_weight_lbl.text = "%s  %.1f / %.1f kg  (%d items)" % [st["gear_name"].to_upper(), w, st["carry_cap"], Game.state["inventory"].size()]
	_weight_bar.max_value = st["carry_cap"]
	_weight_bar.value = w
	if world and world.grinder:
		var g: Grinder = world.grinder
		_status.text = "GRINDER %s  hopper %d/%d  ch %d  x%.2f speed\nSTORAGE %d/%d   POWER %.0f/%.0f kW%s\nPLASMA %.1f/%d L   GENERATOR %.1f/%d L%s" % [
			"OVERDRIVE" if Game.overdrive() else "ON", g.queue.size(), st["input_cap"], st["chambers"], Game.grind_speed(),
			Game.state["storage"].size(), st["storage_cap"], st["power_draw"], st["power_cap"],
			"  [LOW]" if st["power_ratio"] < 1.0 else "",
			float(Game.state["plasma"]), int(st["plasma_cap"]), float(Game.state["gen_fuel"]), int(Game.GEN_FUEL_CAP),
			"  BLOOD OVERDRIVE" if Game.overdrive() else ""]
		if Game.streak >= 2 and Game.streak_bonus() > 0.0:
			_status.text += "\nSTREAK x%d  +%d%% value" % [Game.streak, int(round(Game.streak_bonus() * 100.0))]
	_depth.text = ""
	if world and world.field and player:
		var f: JunkField = world.field
		var pp: Vector3 = player.global_position
		var dc := f.col_at(pp.x, pp.z)
		var dd := f.depth_dug(dc)
		if dd >= 0.5 and absf(pp.y - f.surface_of(dc)) < 2.0:
			if dd >= JunkField.DEEP_TIER:
				_depth.text = "DEPTH %.1f m  -  SEALED LAYER" % dd
				_depth.add_theme_color_override("font_color", Color("80ff90"))
			else:
				_depth.text = "DEPTH %.1f m  (sealed layer at %.0f m)" % [dd, JunkField.DEEP_TIER]
				_depth.add_theme_color_override("font_color", Color("c0a060"))
	_cure_bar.value = Game.cure_signal() * 100.0
	var notes: int = Game.state["notes"].size()
	_cure_lbl.text = "CURE SIGNAL  %d/%d notes%s" % [notes, LoreDB.NOTES.size(), "  - DIG DEEPER" if notes >= 3 and not st["restricted"] else ""]
	if Game.state["cure_found"]:
		_cure_lbl.text = "THE CURE - RECOVERED"
	var warn := ""
	if not Game.power_on:
		warn = "POWER OUTAGE"
	elif world and world.grinder.jammed:
		warn = "GRINDER JAMMED"
	elif world and world.conveyor and world.conveyor.dry and Game.stats["auto_feed"] and not Game.state["storage"].is_empty():
		warn = "FEEDER DRY - NO PLASMA IN THE TANKS" if Game.stats["feeder_line"] else "FEEDER DEAD - BUY THE FEEDER PLASMA LINE"
	if Game.loot_boost > 1.0:
		warn = "DISCOVERY SURGE" if warn == "" else warn
	if Game.value_buff > 0.0 and warn == "":
		warn = "LAB FINDINGS: x2 VALUE  %ds" % int(Game.value_buff)
	_power_warn.text = warn
	_power_warn.visible = warn != "" and fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.7
	_crosshair.visible = not is_modal() and not _inspect_panel.visible and Settings.get_v("show_crosshair")
	_unstuck_cd = maxf(0.0, _unstuck_cd - delta)
	if _fps_lbl.visible:
		_fps_lbl.text = "%d FPS" % Engine.get_frames_per_second()
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.25
		if _term_panel.visible:
			_refresh_terminal()

# ================= input =================
func is_modal() -> bool:
	return _inv_panel.visible or _term_panel.visible or _pause_panel.visible or _title_panel.visible or (_ending != null and _ending.visible)

func _unhandled_input(event: InputEvent) -> void:
	if _title_panel.visible:
		if event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed:
			_start_game()
			get_viewport().set_input_as_handled()
		return
	if _ending and _ending.visible:
		return
	if _inspect_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
			_close_inspect()
			get_viewport().set_input_as_handled()
		return
	if _rebinding != "":
		return
	if event.is_action_pressed("pause"):
		if _term_panel.visible or _inv_panel.visible:
			_close_all()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		if _term_panel.visible or _pause_panel.visible:
			return
		if _inv_panel.visible:
			_close_all()
		else:
			_open_inventory()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not is_modal() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _close_all() -> void:
	_inv_panel.visible = false
	_term_panel.visible = false
	_pause_panel.visible = false
	if _pause_dim:
		_pause_dim.visible = false
	Game.paused_world = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _show_modal(p: Control) -> void:
	p.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _center_panel(size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = size
	p.size = size
	p.position = -size / 2.0
	p.visible = false
	_root.add_child(p)
	return p

# ================= inventory =================
func _build_inventory() -> void:
	_inv_panel = _center_panel(Vector2(860, 520))
	var v := VBoxContainer.new()
	_inv_panel.add_child(v)
	v.add_child(_label("INVENTORY  -  [TAB] close", 20, Color("e8d890")))
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	_inv_list = ItemList.new()
	_inv_list.custom_minimum_size = Vector2(380, 0)
	_inv_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_list.add_theme_font_override("font", font)
	_inv_list.item_selected.connect(_inv_select)
	h.add_child(_inv_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	_inv_detail = RichTextLabel.new()
	_inv_detail.bbcode_enabled = true
	_inv_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inv_detail.add_theme_font_override("normal_font", font)
	_inv_detail.add_theme_font_override("bold_font", font)
	right.add_child(_inv_detail)
	var btns := HBoxContainer.new()
	right.add_child(btns)
	var drop := Button.new()
	drop.text = "Drop one"
	drop.pressed.connect(func(): _inv_drop(false))
	btns.add_child(drop)
	var drop_all := Button.new()
	drop_all.text = "Drop all of these"
	drop_all.pressed.connect(func(): _inv_drop(true))
	btns.add_child(drop_all)
	var insp := Button.new()
	insp.text = "Inspect"
	insp.pressed.connect(_inv_inspect)
	btns.add_child(insp)

func _open_inventory() -> void:
	_refresh_inventory()
	_show_modal(_inv_panel)

func _refresh_inventory() -> void:
	var counts := {}
	for id in Game.state["inventory"]:
		counts[id] = int(counts.get(id, 0)) + 1
	_inv_ids = counts.keys()
	_inv_ids.sort_custom(func(a, b): return ItemDB.rarity_index(a) > ItemDB.rarity_index(b))
	_inv_list.clear()
	for id in _inv_ids:
		var d: Dictionary = ItemDB.ITEMS[id]
		var idx := _inv_list.add_item("%2dx %s" % [counts[id], Game.item_name(id)])
		_inv_list.set_item_custom_fg_color(idx, ItemDB.rarity_color(id))
	var total := 0.0
	for id in Game.state["inventory"]:
		total += Game.item_value(id)
	_inv_detail.text = "[color=#807a64]%.1f / %.1f kg carried\nEstimated grinder value: %s\n\nSelect an item.[/color]" % [Game.inv_weight(), Game.stats["carry_cap"], Game.money_str(total)]
	if _inv_ids.is_empty():
		_inv_detail.text = "[color=#807a64]Your bag is empty. Go dig.[/color]"

func _inv_select(i: int) -> void:
	var id: String = _inv_ids[i]
	_inv_detail.text = _item_bbcode(id)

func _item_bbcode(id: String) -> String:
	var d: Dictionary = ItemDB.ITEMS[id]
	var col := ItemDB.rarity_color(id).to_html(false)
	return "[color=#%s][b]%s[/b][/color]\n[color=#807a64]%s  |  %s[/color]\n\nWeight: %.1f kg\nBase value: %s\nGrinder value now: [color=#9ad070]%s[/color]\n\n%s" % [
		col, Game.item_name(id), ItemDB.RARITY_LABELS[d["rarity"]], d["cat"], d["weight"],
		Game.money_str(d["value"]), Game.money_str(Game.item_value(id)), Game.item_desc(id)]

func _inv_drop(all: bool) -> void:
	var sel := _inv_list.get_selected_items()
	if sel.is_empty():
		return
	var id: String = _inv_ids[sel[0]]
	var inv: Array = Game.state["inventory"]
	var n := 0
	while inv.has(id) and (all or n == 0):
		inv.erase(id)
		n += 1
		var p: Vector3 = player.hand_position() + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
		LooseItem.spawn(world, id, p, -player.camera.global_transform.basis.z * 1.5)
	Game.inventory_changed.emit()
	Sfx.play("drop", -6.0)
	_refresh_inventory()

func _inv_inspect() -> void:
	var sel := _inv_list.get_selected_items()
	if sel.is_empty():
		return
	var id: String = _inv_ids[sel[0]]
	_close_all()
	player.inspect(id, -1)

# ================= terminal =================
func _build_terminal() -> void:
	_term_panel = _center_panel(Vector2(1000, 640))
	_term_panel.add_theme_stylebox_override("panel", _box(Color(0.02, 0.06, 0.03, 0.96), Color("2a8a4a")))
	var v := VBoxContainer.new()
	_term_panel.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var title := _label("SITE 9 // HALVORSEN WASTE SERVICES TERMINAL", 18, Color("6aff9a"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_term_money = _label("", 20, Color("e8d890"))
	top.add_child(_term_money)
	var close := Button.new()
	close.text = " X "
	close.pressed.connect(_close_all)
	top.add_child(close)
	v.add_child(_label("%d upgrade tiers on record. [ESC] to log off." % UpgradeDB.total_tiers(), 12, Color("3a8a5a")))
	_term_tabs = TabContainer.new()
	_term_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_term_tabs)
	for cat in UpgradeDB.CATEGORIES:
		var sc := ScrollContainer.new()
		sc.name = cat["name"]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_term_tabs.add_child(sc)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(list)
		for u in UpgradeDB.UPGRADES:
			if u["cat"] != cat["id"]:
				continue
			list.add_child(_upgrade_row(u))
	var rec_scroll := ScrollContainer.new()
	rec_scroll.name = "RECORDS"
	_term_tabs.add_child(rec_scroll)
	_records = RichTextLabel.new()
	_records.bbcode_enabled = true
	_records.fit_content = true
	_records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_records.add_theme_font_override("normal_font", font)
	_records.add_theme_font_override("bold_font", font)
	_records.add_theme_color_override("default_color", Color("a0d8b0"))
	_records.meta_clicked.connect(_on_record_link)
	rec_scroll.add_child(_records)
	_protocol = VBoxContainer.new()
	_protocol.name = "PROTOCOL"
	_term_tabs.add_child(_protocol)
	_term_tabs.tab_changed.connect(func(_i): Sfx.play("click", -8.0); _refresh_terminal(true))

func _upgrade_row(u: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0, 0.1, 0.04, 0.5), Color("1a4a2a"), 1))
	var h := HBoxContainer.new()
	p.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(info)
	var name_l := _label(u["name"], 17, Color("c8f0d0"))
	info.add_child(name_l)
	var desc := _label(u["desc"], 13, Color("6a9a7a"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.add_child(desc)
	var eff := _label("", 13, Color("e8d890"))
	info.add_child(eff)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(190, 56)
	btn.pressed.connect(func(): _buy(u["id"]))
	h.add_child(btn)
	_term_rows[u["id"]] = {"name": name_l, "eff": eff, "btn": btn}
	return p

func _buy(id: String) -> void:
	if Game.try_buy(id):
		Sfx.play("beep", -4.0, 0.0)
		Sfx.play("cash", -8.0, 0.0)
		var u := UpgradeDB.get_upgrade(id)
		Game.say("Purchased: %s (Lv %d)" % [u["name"], Game.level(id)], Color("6aff9a"))
	else:
		Sfx.play("deny", -6.0, 0.0)
	_refresh_terminal(true)

func open_terminal() -> void:
	Sfx.play("beep", -6.0, 0.0)
	_refresh_terminal(true)
	_show_modal(_term_panel)

func _refresh_terminal(full := false) -> void:
	_term_money.text = Game.money_str(Game.state["money"]) + "  "
	for id in _term_rows:
		var r: Dictionary = _term_rows[id]
		var u := UpgradeDB.get_upgrade(id)
		var s := Game.upgrade_state(id)
		var l: int = s["level"]
		r["name"].text = "%s   [Lv %d/%d]" % [u["name"], l, u["max"]]
		if s["maxed"]:
			r["eff"].text = "Current: %s   (MAX)" % UpgradeDB.effect_text(id, l)
			r["btn"].text = "MAXED"
			r["btn"].disabled = true
		elif s["locked"]:
			var reqs: Array = []
			for k in u["req"]:
				reqs.append(UpgradeDB.get_upgrade(k)["name"])
			r["eff"].text = "Requires: " + ", ".join(reqs)
			r["btn"].text = "LOCKED"
			r["btn"].disabled = true
		else:
			r["eff"].text = "%s  ->  %s" % [UpgradeDB.effect_text(id, l), UpgradeDB.effect_text(id, l + 1)]
			r["btn"].text = "BUY\n" + Game.money_str(s["cost"])
			r["btn"].disabled = not s["affordable"]
	if full:
		_refresh_records()
		_refresh_protocol()

func _refresh_records() -> void:
	var s: Dictionary = Game.state
	var t := int(s["play_time"])
	var txt := "[b]OPERATION RECORDS[/b]\n"
	txt += "Lifetime earnings: %s\nItems processed: %d\nPiles searched: %d   (deep: %d)\nContainers opened: %d\nEvents survived: %d\nActive time: %dh %02dm %02ds\n" % [
		Game.money_str(s["lifetime"]), s["processed"], s["searches"], s["restricted_searches"], int(s.get("cracked", 0)), s["events"], t / 3600, (t / 60) % 60, t % 60]
	var p: Dictionary = s["prestige"]
	if int(p["runs"]) > 0:
		txt += "Decontamination cycles: %d   Hope: %d   Cures recovered: %d\n" % [p["runs"], p["hope"], p["cures"]]
	txt += "\n[b]DISCOVERY LOG[/b]  (%d / %d catalogued)\n" % [s["found"].size(), ItemDB.ITEMS.size() - 1]
	for rar in ItemDB.RARITY_ORDER:
		for id in ItemDB.ITEMS:
			var d: Dictionary = ItemDB.ITEMS[id]
			if d.get("tool", false):
				continue
			if d["rarity"] != rar:
				continue
			if s["found"].has(id):
				txt += "[color=#%s]%-28s[/color] x%d   %s\n" % [ItemDB.rarity_color(id).to_html(false), Game.item_name(id), int(s["found"][id]), Game.money_str(d["value"])]
			else:
				txt += "[color=#2a5a3a]%-28s[/color]\n" % "??? (%s)" % ItemDB.RARITY_LABELS[rar]
	txt += "\n[b]SERUM TEST LOG[/b]  (%d injections, %d subjects lost)\n" % [s["tests"], s["subjects_lost"]]
	for id in SerumDB.EFFECTS:
		var sd: Dictionary = ItemDB.ITEMS[id]
		if s["identified"].has(id):
			txt += "[color=#%s]%s[/color] (%s)\n   [color=#6a9a7a]%s[/color]\n" % [sd["color"].to_html(false), sd["name"], sd.get("unknown", "-"), SerumDB.EFFECTS[id]["text"]]
		else:
			txt += "[color=#2a5a3a]%s - untested[/color]\n" % sd.get("unknown", "???")
	txt += "\n[b]RECOVERED DOCUMENTS[/b]  (%d / %d) - click to read\n" % [s["notes"].size(), LoreDB.NOTES.size()]
	for i in LoreDB.NOTES.size():
		if s["notes"].has(i):
			txt += "[url=note:%d]> %s[/url]\n" % [i, LoreDB.NOTES[i]["title"]]
		else:
			txt += "[color=#2a5a3a]> [REDACTED][/color]\n"
	_records.text = txt

func _on_record_link(meta) -> void:
	var m := str(meta)
	if m.begins_with("note:"):
		var i := int(m.substr(5))
		var n: Dictionary = LoreDB.NOTES[i]
		_records.text = "[url=back]< BACK[/url]\n\n[b]%s[/b]\n\n%s\n\n[url=back]< BACK[/url]" % [n["title"], n["body"]]
	else:
		_refresh_records()

func _refresh_protocol() -> void:
	for c in _protocol.get_children():
		c.queue_free()
	var p: Dictionary = Game.state["prestige"]
	var txt := _label("DECONTAMINATION PROTOCOL (New Game+)", 20, Color("6aff9a"))
	_protocol.add_child(txt)
	var body := _label("Burn the site down to bare mud and start over with what you have learned.\n" +
		"Resets money, upgrades, inventory and records. Keeps HOPE.\n\n" +
		"Each HOPE: +10% material value, +5% search speed (permanent).\n" +
		"Recovering THE CURE grants +10 HOPE and doubles all value forever.\n\n" +
		"Available after %s lifetime earnings or after recovering the cure.\n\n" % Game.money_str(1000000) +
		"Current HOPE: %d    Cycles: %d    Cures: %d\nHOPE gained if you reset now: +%d" % [p["hope"], p["runs"], p["cures"], Game.prestige_gain()], 15, Color("a0d8b0"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_protocol.add_child(body)
	var b := Button.new()
	b.text = "INITIATE DECONTAMINATION" if Game.prestige_available() else "LOCKED"
	b.disabled = not Game.prestige_available()
	b.custom_minimum_size = Vector2(320, 50)
	b.pressed.connect(func():
		Sfx.play("power_down", 0.0, 0.0)
		Game.do_prestige())
	_protocol.add_child(b)

# ================= inspect =================
func _build_inspect() -> void:
	_inspect_panel = PanelContainer.new()
	_inspect_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_inspect_panel.custom_minimum_size = Vector2(760, 0)
	_inspect_panel.position = Vector2(-380, -250)
	_inspect_panel.visible = false
	_root.add_child(_inspect_panel)
	_inspect_text = RichTextLabel.new()
	_inspect_text.bbcode_enabled = true
	_inspect_text.fit_content = true
	_inspect_text.custom_minimum_size = Vector2(740, 0)
	_inspect_text.add_theme_font_override("normal_font", font)
	_inspect_text.add_theme_font_override("bold_font", font)
	_inspect_text.add_theme_color_override("default_color", C_TEXT)
	_inspect_panel.add_child(_inspect_text)

func show_inspect(id: String, note: int, on_close: Callable) -> void:
	_inspect_cb = on_close
	var txt := _item_bbcode(id)
	if note >= 0:
		var n: Dictionary = LoreDB.NOTES[note]
		txt += "\n\n[color=#d8cfa8][b]%s[/b]\n%s[/color]\n[color=#40ffb0]Cure signal strengthened.[/color]" % [n["title"], n["body"]]
	elif ItemDB.ITEMS[id].get("lore", false) and Game.state["notes"].size() >= LoreDB.NOTES.size():
		txt += "\n\n[color=#807a64]Nothing in here you haven't already read.[/color]"
	txt += "\n\n[color=#807a64]Move the mouse to turn it over.   [E] stow it.[/color]"
	_inspect_text.text = txt
	_inspect_panel.visible = true
	await get_tree().process_frame
	var h := _inspect_text.get_content_height() + 24.0
	_inspect_panel.offset_left = -380.0
	_inspect_panel.offset_right = 380.0
	_inspect_panel.offset_bottom = -40.0
	_inspect_panel.offset_top = -40.0 - h

func _close_inspect() -> void:
	_inspect_panel.visible = false
	if _inspect_cb.is_valid():
		_inspect_cb.call()
	if _pending_ending:
		_pending_ending = false
		_play_ending()

# ================= pause =================
var _rebinding := ""
var _bind_buttons := {}
var _setting_ctrls := {}     # key -> [control, value label, formatter]
var _unstuck_cd := 0.0
var _hud_panel: Control
var _hint_lbl: Label
var _fps_lbl: Label
var _pause_tabs: TabContainer
var _pause_dim: ColorRect

func _build_pause() -> void:
	_pause_dim = ColorRect.new()
	_pause_dim.color = Color(0, 0, 0, 0.55)
	_pause_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_dim.visible = false
	_root.add_child(_pause_dim)
	_pause_panel = _center_panel(Vector2(940, 620))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	_pause_panel.add_child(h)
	# left: actions
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(230, 0)
	left.add_theme_constant_override("separation", 8)
	h.add_child(left)
	left.add_child(_label("PAUSED", 28, Color("e8d890")))
	var sub := _label("The pit waits. Nothing runs while you are away.", 12, C_DIM)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(sub)
	left.add_child(HSeparator.new())
	left.add_child(_menu_button("Resume", _toggle_pause))
	left.add_child(_menu_button("Unstuck", func(): _do_unstuck(false)))
	left.add_child(_menu_button("Return to platform", func(): _do_unstuck(true)))
	left.add_child(_menu_button("Save now", func(): Game.save_game(); Game.say("Progress saved.", C_GOOD)))
	left.add_child(HSeparator.new())
	var wipe := _menu_button("Wipe save (hold Shift)", func():
		if Input.is_key_pressed(KEY_SHIFT):
			Game.wipe())
	wipe.add_theme_color_override("font_color", C_BAD)
	left.add_child(wipe)
	left.add_child(_menu_button("Save & quit", func(): Game.save_game(); get_tree().quit()))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	var tip := _label("Unstuck puts you back on top of the junk where you stand. Return to platform takes you back to the start.", 11, C_DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(tip)
	# right: settings tabs
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(_label("SETTINGS", 18, Color("e8d890")))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(tabs)
	_pause_tabs = tabs
	# audio
	var au := _settings_tab(tabs, "Audio")
	_slider_row(au, "Master volume", "vol_master", 0.0, 1.0, 0.05, _pct)
	_slider_row(au, "Effects (grinder, digging, steps)", "vol_sfx", 0.0, 1.0, 0.05, _pct)
	_slider_row(au, "Ambience (drone, wind, drips)", "vol_ambience", 0.0, 1.0, 0.05, _pct)
	_check_row(au, "Mute when the window loses focus", "mute_unfocused")
	# graphics
	var gr := _settings_tab(tabs, "Graphics")
	_option_row(gr, "Window", "window_mode", ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"])
	_check_row(gr, "V-Sync", "vsync")
	_option_row(gr, "Frame rate limit", "max_fps", ["Unlimited", "30", "60", "120", "144", "240"], [0, 30, 60, 120, 144, 240])
	_slider_row(gr, "Render resolution", "render_scale", 0.5, 1.0, 0.05, _pct)
	_option_row(gr, "Anti-aliasing", "aa", ["Off", "FXAA", "MSAA 2x", "MSAA 4x", "TAA"])
	_option_row(gr, "Shadows", "shadows", ["Off", "Low", "Medium", "High"])
	_slider_row(gr, "Junk render distance", "view_range", 35.0, 120.0, 5.0, func(x): return "%d m" % int(x))
	_slider_row(gr, "Field of view", "fov", 60.0, 110.0, 1.0, func(x): return "%d" % int(x))
	_slider_row(gr, "Brightness", "brightness", 0.5, 2.0, 0.05, _pct)
	_check_row(gr, "Ambient occlusion (SSAO)", "ssao")
	_check_row(gr, "Glow / bloom", "glow")
	_check_row(gr, "Volumetric fog", "vol_fog")
	_check_row(gr, "Show FPS counter", "show_fps")
	# controls
	var co := _settings_tab(tabs, "Controls")
	_slider_row(co, "Mouse sensitivity", "mouse_sens", 0.0005, 0.006, 0.0001, func(x): return "%.1f" % (x * 1000.0))
	_check_row(co, "Invert mouse Y", "invert_y")
	_check_row(co, "Head bob", "head_bob")
	co.add_child(HSeparator.new())
	co.add_child(_label("Key bindings: click one, then press a key or mouse button (Esc cancels)", 12, C_DIM))
	for pair in Settings.REBINDABLE:
		var row := _row(co, pair[1])
		var b := Button.new()
		b.custom_minimum_size = Vector2(200, 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var action: String = pair[0]
		b.pressed.connect(func(): _start_rebind(action))
		row.add_child(b)
		_bind_buttons[action] = b
	# interface
	var it := _settings_tab(tabs, "Interface")
	_check_row(it, "Show HUD", "show_hud")
	_check_row(it, "Show key hints", "show_hints")
	_check_row(it, "Show crosshair", "show_crosshair")
	# footer
	var foot := HBoxContainer.new()
	right.add_child(foot)
	var fl := _label("Settings save automatically.", 12, C_DIM)
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(fl)
	foot.add_child(_menu_button("Reset to defaults", func(): Settings.reset_defaults()))
	Settings.changed.connect(_sync_settings)
	_sync_settings()

func _pct(x: float) -> String:
	return "%d%%" % int(round(x * 100.0))

func _menu_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(cb)
	return b

func _settings_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	sc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	return v

func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := _label(text, 14)
	l.custom_minimum_size = Vector2(270, 0)
	row.add_child(l)
	return row

func _slider_row(parent: Control, text: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	var row := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var val := _label("", 14, Color("e8d890"))
	val.custom_minimum_size = Vector2(64, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	s.value_changed.connect(func(x):
		val.text = fmt.call(x)
		Settings.set_v(key, x))
	_setting_ctrls[key] = [s, val, fmt]

func _check_row(parent: Control, text: String, key: String) -> void:
	var row := _row(parent, text)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var c := CheckButton.new()
	c.flat = true
	c.focus_mode = Control.FOCUS_NONE
	row.add_child(c)
	c.toggled.connect(func(on): Settings.set_v(key, on))
	_setting_ctrls[key] = [c, null, null]

func _option_row(parent: Control, text: String, key: String, items: Array, values: Array = []) -> void:
	var row := _row(parent, text)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in items.size():
		o.add_item(items[i], i)
	row.add_child(o)
	o.item_selected.connect(func(i): Settings.set_v(key, values[i] if values.size() > 0 else i))
	_setting_ctrls[key] = [o, null, values]

## Puts every control back in step with Settings (after loading, or a reset).
func _sync_settings() -> void:
	for key in _setting_ctrls:
		var c = _setting_ctrls[key][0]
		var val = Settings.get_v(key)
		if c is HSlider:
			c.set_value_no_signal(float(val))
			_setting_ctrls[key][1].text = _setting_ctrls[key][2].call(float(val))
		elif c is CheckButton:
			c.set_pressed_no_signal(bool(val))
		elif c is OptionButton:
			var values: Array = _setting_ctrls[key][2]
			var idx: int = values.find(val) if values.size() > 0 else int(val)
			c.select(maxi(0, idx))
	for action in _bind_buttons:
		_bind_buttons[action].text = "Press a key..." if action == _rebinding else Settings.bind_label(action)
	if _hud_panel:
		_hud_panel.visible = Settings.get_v("show_hud")
		_hint_lbl.visible = Settings.get_v("show_hints")
		var k := func(a): return Settings.bind_label(a).to_upper()
		_hint_lbl.text = "%s%s%s%s move  %s sprint  %s use/dig/bag  %s grab/throw  %s suck  %s drop from bag  %s fire tank  %s inventory  %s flashlight  ESC menu" % [
			k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right"), k.call("sprint"),
			k.call("interact"), _short(k.call("grab")), _short(k.call("suck")), k.call("drop"), k.call("shoot"), k.call("inventory"), k.call("flashlight")]
		_fps_lbl.visible = Settings.get_v("show_fps")

func _short(lbl: String) -> String:
	return {"LEFT MOUSE": "LMB", "RIGHT MOUSE": "RMB", "MIDDLE MOUSE": "MMB"}.get(lbl, lbl)

func _start_rebind(action: String) -> void:
	_rebinding = action
	_sync_settings()

func _input(event: InputEvent) -> void:
	if _rebinding == "":
		return
	var done := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode != KEY_ESCAPE:
			Settings.rebind(_rebinding, event)
		done = true
	elif event is InputEventMouseButton and event.pressed and event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		Settings.rebind(_rebinding, event)
		done = true
	if done:
		_rebinding = ""
		_sync_settings()
		get_viewport().set_input_as_handled()

func _do_unstuck(to_spawn: bool) -> void:
	if world == null or player == null:
		return
	if _unstuck_cd > 0.0 and not to_spawn:
		Game.say("Unstuck is recharging (%ds)." % ceili(_unstuck_cd), C_DIM)
		return
	world.unstuck(player, to_spawn)
	_unstuck_cd = 0.0 if to_spawn else 3.0
	_close_all()
	Game.say("Back at the platform." if to_spawn else "Pulled yourself free.", C_GOOD)

func _toggle_pause() -> void:
	if _pause_panel.visible:
		_rebinding = ""
		_close_all()
	else:
		Game.paused_world = true
		_sync_settings()
		_pause_dim.visible = true
		_show_modal(_pause_panel)

# ================= title =================
func _build_title() -> void:
	_title_panel = ColorRect.new()
	(_title_panel as ColorRect).color = Color(0, 0, 0, 0.82)
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_title_panel)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-400, -170)
	v.custom_minimum_size = Vector2(800, 340)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_panel.add_child(v)
	var t := _label("THE CURE", 64, Color("c8d8a0"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var t2 := _label("WASTE PROCESSOR", 28, Color("8a7a3a"))
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t2)
	var tag := _label("\"One man's garbage is another man's last hope.\"", 16, C_DIM)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 40)
	v.add_child(gap)
	if not Game.state.get("intro_done", false):
		var story := _label("They said you saw too much at Halvorsen Biomedical.\nThey put you in a bag with the rest of the medical waste\nand fed you down Disposal Chute 9.\n\nYou were not supposed to survive the fall.", 15, Color("b0a888"))
		story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(story)
		var gap2 := Control.new()
		gap2.custom_minimum_size = Vector2(0, 20)
		v.add_child(gap2)
	var cont := "CLICK TO CONTINUE YOUR SHIFT" if Game.state["play_time"] > 1.0 else "CLICK TO FALL"
	var c := _label(cont, 18, Color("e8d890"))
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	var hint := _label("Headphones recommended.", 12, C_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	Game.paused_world = true

func _start_game() -> void:
	var tw := create_tween()
	tw.tween_property(_title_panel, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): _title_panel.visible = false)
	_title_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.paused_world = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play("clank", -6.0)

# ================= ending =================
func _play_ending() -> void:
	Game.paused_world = true
	Game.save_game()
	_ending = ColorRect.new()
	(_ending as ColorRect).color = Color(0, 0, 0, 0)
	_ending.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_ending)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-450, -220)
	v.custom_minimum_size = Vector2(900, 440)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	_ending.add_child(v)
	var tw := create_tween()
	tw.tween_property(_ending, "color:a", 1.0, 3.0)
	Sfx.play("discover3", 0.0, 0.0)
	for line in LoreDB.ENDING:
		var l := _label(line, 20, Color("c8e8d0"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.modulate.a = 0.0
		v.add_child(l)
		tw.tween_property(l, "modulate:a", 1.0, 1.5)
		tw.tween_interval(1.6)
	var title := _label("THE CURE HAS BEEN RECOVERED", 30, Color("40ffb0"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate.a = 0.0
	v.add_child(title)
	tw.tween_property(title, "modulate:a", 1.0, 2.0)
	tw.tween_callback(func(): Sfx.play("heartbeat", 0.0, 0.0))
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.modulate.a = 0.0
	v.add_child(btns)
	var keep := Button.new()
	keep.text = "Keep running the site"
	keep.custom_minimum_size = Vector2(280, 48)
	keep.pressed.connect(func():
		_ending.queue_free()
		_ending = null
		_close_all())
	btns.add_child(keep)
	var ng := Button.new()
	ng.text = "Decontamination Protocol (+%d HOPE)" % Game.prestige_gain()
	ng.custom_minimum_size = Vector2(380, 48)
	ng.pressed.connect(func(): Game.do_prestige())
	btns.add_child(ng)
	tw.tween_property(btns, "modulate:a", 1.0, 1.5)
