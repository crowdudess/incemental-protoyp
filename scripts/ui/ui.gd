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

## Look: a grimy analog console. Dark riveted metal plates, sepia stencil text,
## segmented gauges, stamped key plaques, and film grain over everything.
const C_BG := Color(0.1, 0.095, 0.082, 0.9)
const C_PANEL := Color(0.08, 0.076, 0.066, 0.97)
const C_EDGE := Color("2c2922")
const C_ACCENT := Color("c9a45a")
const C_TEXT := Color("cfc5a6")
const C_DIM := Color("7a7262")
const C_GOOD := Color("a8b878")
const C_BAD := Color("d0603a")
const C_BLOOD := Color("b0302a")
const C_CURE := Color("8ad0a8")
const C_INK := Color("15130e")
const C_PLAQUE := Color("b3a682")

var font_head: Font
var _grain: ColorRect

func _ready() -> void:
	layer = 10
	font = SystemFont.new()
	font.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Menlo", "Liberation Mono", "monospace"])
	var hb := SystemFont.new()
	hb.font_names = PackedStringArray(["DejaVu Sans Condensed", "DejaVu Sans", "Arial Narrow", "Helvetica Neue", "Arial", "sans-serif"])
	hb.font_weight = 700
	var hv := FontVariation.new()
	hv.base_font = hb
	hv.spacing_glyph = 1   # stencilled, spaced-out caps
	font_head = hv
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 15
	th.set_color("font_color", "Label", C_TEXT)
	th.set_stylebox("panel", "PanelContainer", _plate(C_PANEL))
	th.set_stylebox("normal", "Button", _box(Color("1c1c17"), Color("4a4432"), 1, 4))
	th.set_stylebox("hover", "Button", _box(Color("2a281d"), C_ACCENT.darkened(0.2), 1, 4))
	th.set_stylebox("pressed", "Button", _box(Color("3a321e"), C_ACCENT, 1, 4))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_stylebox("disabled", "Button", _box(Color("121210"), Color("26241c"), 1, 4))
	th.set_color("font_color", "Button", C_TEXT)
	th.set_color("font_hover_color", "Button", Color("f4e4b0"))
	th.set_color("font_disabled_color", "Button", Color("5a5648"))
	th.set_stylebox("panel", "TabContainer", _box(Color(0, 0, 0, 0.25), C_EDGE, 1, 4))
	var tsel := _box(Color("2a2619"), C_ACCENT, 0, 4)
	tsel.border_width_bottom = 2
	th.set_stylebox("tab_selected", "TabContainer", tsel)
	th.set_stylebox("tab_unselected", "TabContainer", _box(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0), 0, 4))
	th.set_stylebox("tab_hovered", "TabContainer", _box(Color("1e1c14"), Color(0, 0, 0, 0), 0, 4))
	th.set_color("font_selected_color", "TabContainer", Color("f0d890"))
	th.set_color("font_unselected_color", "TabContainer", C_DIM)
	th.set_color("font_hovered_color", "TabContainer", C_TEXT)
	th.set_stylebox("background", "ProgressBar", _box(Color("161511"), Color(0, 0, 0, 0), 0, 3))
	th.set_stylebox("fill", "ProgressBar", _box(C_ACCENT, Color(0, 0, 0, 0), 0, 3))
	th.set_stylebox("panel", "ItemList", _box(Color(0, 0, 0, 0.3), C_EDGE, 1, 4))
	th.set_stylebox("selected", "ItemList", _box(Color("2e2a1c"), C_ACCENT, 1, 3))
	th.set_stylebox("selected_focus", "ItemList", _box(Color("2e2a1c"), C_ACCENT, 1, 3))
	th.set_stylebox("hovered", "ItemList", _box(Color("1e1c15"), Color(0, 0, 0, 0), 0, 3))
	th.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	th.set_constant("v_separation", "ItemList", 6)
	th.set_stylebox("normal", "OptionButton", _box(Color("1c1c17"), Color("4a4432"), 1, 4))
	th.set_stylebox("hover", "OptionButton", _box(Color("2a281d"), C_ACCENT.darkened(0.2), 1, 4))
	th.set_stylebox("slider", "HSlider", _box(Color("24221a"), Color(0, 0, 0, 0), 0, 3, false, 2))
	th.set_stylebox("grabber_area", "HSlider", _box(C_ACCENT.darkened(0.25), Color(0, 0, 0, 0), 0, 3, false, 2))
	th.set_stylebox("grabber_area_highlight", "HSlider", _box(C_ACCENT, Color(0, 0, 0, 0), 0, 3, false, 2))
	th.set_stylebox("separator", "HSeparator", _line(C_EDGE))
	th.set_constant("separation", "HSeparator", 10)
	th.set_stylebox("panel", "PopupMenu", _box(C_PANEL, C_EDGE, 1, 4))
	_root.theme = th
	_build_hud()
	_build_inventory()
	_build_terminal()
	_build_inspect()
	_build_pause()
	_build_title()
	_build_grain()
	Game.notify.connect(_on_notify)
	# the ending plays a few seconds after the subject is cured, so you see it happen
	Game.cure_found.connect(func(): get_tree().create_timer(7.0).timeout.connect(_play_ending))

func _box(bg: Color, edge: Color, w := 2, radius := 0, shadow := false, margin := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	s.anti_aliasing = true
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 10
	return s

## A riveted metal plate: hard corners, a dark outer edge and a lighter worn top edge.
func _plate(bg: Color, margin := 12) -> StyleBoxFlat:
	var s := _box(bg, Color("3a362c"), 2, 2, true, margin)
	s.border_width_bottom = 3
	s.border_color = Color("3a362c")
	s.expand_margin_top = 0
	s.shadow_size = 6
	s.shadow_color = Color(0, 0, 0, 0.55)
	return s

## Four rivets in the corners of a plate (added as an overlay child).
func _rivets(p: Control) -> void:
	var r := Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.draw.connect(func():
		var m := 6.0
		var pad := 10.0
		var sz := p.size
		var tl := r.global_position - p.global_position
		for c in [Vector2(m, m), Vector2(sz.x - m, m), Vector2(m, sz.y - m), Vector2(sz.x - m, sz.y - m)]:
			var at: Vector2 = c - tl
			r.draw_circle(at + Vector2(0.6, 0.8), 2.6, Color(0, 0, 0, 0.6))
			r.draw_circle(at, 2.4, Color("4a463c"))
			r.draw_circle(at - Vector2(0.7, 0.7), 1.0, Color("8a8270")))
	p.add_child(r)
	p.resized.connect(r.queue_redraw)

## Film grain, scanlines and a dark vignette over the whole screen.
func _build_grain() -> void:
	_grain = ColorRect.new()
	_grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float grain = 0.06;
uniform float lines = 0.045;
uniform float vignette = 0.55;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	float t = floor(TIME * 24.0);
	float n = hash(floor(FRAGCOORD.xy / 1.5) + t * 17.0) - 0.5;
	float scan = sin(FRAGCOORD.y * 3.14159) * 0.5 + 0.5;
	vec2 d = uv - 0.5;
	float v = smoothstep(0.35, 0.95, length(d * vec2(1.15, 1.0)));
	float dark = v * vignette + scan * lines;
	COLOR = vec4(vec3(0.5 + n), abs(n) * grain * 2.0);
	COLOR = mix(COLOR, vec4(0.02, 0.018, 0.012, 1.0), clamp(dark, 0.0, 1.0));
	COLOR.a = clamp(abs(n) * grain * 2.0 + dark, 0.0, 0.85);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_grain.material = m
	_root.add_child(_grain)
	_root.move_child(_grain, 0)   # under the interface: the world is grainy, the readouts stay crisp

## Faint CRT scanlines behind a screen's content.
func _scanlines() -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	float s = sin(FRAGCOORD.y * 3.14159 * 0.5) * 0.5 + 0.5;
	float flick = 0.96 + 0.04 * sin(TIME * 50.0);
	COLOR = vec4(0.0, 0.0, 0.0, s * 0.22 * flick);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r

func _line(c: Color) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = c
	l.thickness = 1
	return l

func _label(text: String, size := 16, color := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _head(text: String, size := 16, color := C_TEXT) -> Label:
	var l := _label(text, size, color)
	l.add_theme_font_override("font", font_head)
	return l

## A segmented analog gauge (lit cells, like an old LED/lamp strip). It is a ProgressBar
## underneath, so value/max_value work as usual; change its colour with _bar_color().
func _bar(color: Color, height := 6) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, maxi(height, 5) + 2)
	b.max_value = 1.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	b.set_meta("color", color)
	b.draw.connect(func():
		var c: Color = b.get_meta("color")
		var w := b.size.x
		var h := b.size.y
		b.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.55))
		var cell := 7.0 if h <= 6.0 else 9.0
		var n := maxi(1, int((w - 2.0) / cell))
		var cw := (w - 2.0) / n
		var f := b.value / maxf(0.0001, b.max_value)
		var lit := int(round(f * n))
		for i in n:
			var r := Rect2(1.0 + i * cw + 0.5, 1.0, cw - 1.5, h - 2.0)
			if i < lit:
				b.draw_rect(r, c)
				b.draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), c.lightened(0.35))
			else:
				b.draw_rect(r, Color(c.darkened(0.75), 0.6)))
	return b

func _bar_color(b: ProgressBar, c: Color) -> void:
	if b.get_meta("color") != c:
		b.set_meta("color", c)
		b.queue_redraw()

## Turns "[E]", "[LMB]", "[Hold E]" in prompt text into amber keycaps.
var _key_re: RegEx

func _keycaps(text: String) -> String:
	if _key_re == null:
		_key_re = RegEx.new()
		_key_re.compile("\\[(Hold )?([A-Z][A-Z0-9/]*)\\]")
	var out := ""
	var last := 0
	for m in _key_re.search_all(text):
		out += text.substr(last, m.get_start() - last)
		if m.get_string(1) != "":
			out += "[color=#7a7262]HOLD[/color] "
		out += "[bgcolor=#b3a682][color=#15130e][b] %s [/b][/color][/bgcolor]" % m.get_string(2)
		last = m.get_end()
	return out + text.substr(last)

# ================= HUD =================
var _meters := {}            # name -> {box, name, val, bar}
var _sub_rate: Label
var _streak_badge: PanelContainer
var _streak_lbl: Label
var _last_streak := 0
var _warn_panel: PanelContainer
var _prompt_panel: PanelContainer
var _targeting := false

func _meter(parent: Control, title: String, color: Color) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	parent.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var n := _head(title, 11, C_DIM)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	var v := _label("", 12, C_TEXT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	var b := _bar(color, 5)
	box.add_child(b)
	return {"box": box, "name": n, "val": v, "bar": b}

func _set_meter(key: String, value: String, frac: float, color := Color(0, 0, 0, 0)) -> void:
	var m: Dictionary = _meters[key]
	m["val"].text = value
	m["bar"].value = clampf(frac, 0.0, 1.0)
	if color.a > 0.0:
		_bar_color(m["bar"], color)

func _build_hud() -> void:
	var tl := PanelContainer.new()
	_hud_panel = tl
	tl.position = Vector2(18, 18)
	tl.custom_minimum_size = Vector2(290, 0)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_stylebox_override("panel", _plate(C_BG, 16))
	_root.add_child(tl)
	_rivets(tl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	tl.add_child(v)
	v.add_child(_head("FUNDS", 10, C_DIM))
	_money = _head("$0", 30, Color("e4d4a0"))
	v.add_child(_money)
	var rr := HBoxContainer.new()
	v.add_child(rr)
	_rate = _label("$0/s", 13, C_GOOD)
	_rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.add_child(_rate)
	_sub_rate = _label("", 13, C_DIM)
	rr.add_child(_sub_rate)
	_lifetime = _label("", 11, C_DIM)
	_lifetime.visible = false   # lifetime totals live in the terminal's RECORDS tab
	v.add_child(_lifetime)
	v.add_child(HSeparator.new())
	_meters["bag"] = _meter(v, "BAG", C_GOOD)
	_weight_lbl = _meters["bag"]["name"]
	_weight_bar = _meters["bag"]["bar"]
	v.add_child(HSeparator.new())
	_meters["grinder"] = _meter(v, "GRINDER HOPPER", C_ACCENT)
	_meters["storage"] = _meter(v, "STORAGE", Color("9a8e6a"))
	_meters["power"] = _meter(v, "POWER", Color("a8a890"))
	_meters["plasma"] = _meter(v, "PLASMA TANKS", C_BLOOD)
	_meters["fuel"] = _meter(v, "GENERATOR BLOOD", Color("c84030"))
	_status = _label("", 11, C_DIM)   # kept for anything still writing status text
	_status.visible = false
	v.add_child(_status)
	v.add_child(HSeparator.new())
	_depth = _label("", 12, Color("c0a060"))
	v.add_child(_depth)
	_meters["cure"] = _meter(v, "CURE SIGNAL", C_CURE)
	_cure_lbl = _meters["cure"]["name"]
	_cure_lbl.add_theme_color_override("font_color", C_CURE.darkened(0.2))
	_cure_bar = _meters["cure"]["bar"]
	# crosshair: a dot that grows a ring when you look at something usable
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.size = Vector2(24, 24)
	_crosshair.position = Vector2(-12, -12)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(func():
		var c := Vector2(12, 12)
		_crosshair.draw_circle(c, 2.6, Color(0, 0, 0, 0.6))
		_crosshair.draw_circle(c, 1.7, Color(C_TEXT, 0.9))
		if _targeting:
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				_crosshair.draw_line(c + d * 6.0, c + d * 10.0, Color(0, 0, 0, 0.6), 3.0)
				_crosshair.draw_line(c + d * 6.0, c + d * 10.0, C_PLAQUE, 1.5))
	_root.add_child(_crosshair)
	# prompt: a dark pill under the crosshair with keycaps
	_prompt_panel = PanelContainer.new()
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := _box(Color(0.055, 0.052, 0.045, 0.9), Color("1a1814"), 2, 2, true, 9)
	pill.shadow_size = 4
	pill.content_margin_left = 18
	pill.content_margin_right = 18
	_prompt_panel.add_theme_stylebox_override("panel", pill)
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	_prompt_panel.add_child(pv)
	_prompt = RichTextLabel.new()
	_prompt.bbcode_enabled = true
	_prompt.fit_content = true
	_prompt.scroll_active = false
	_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_override("normal_font", font)
	_prompt.add_theme_font_size_override("normal_font_size", 15)
	_prompt.add_theme_color_override("default_color", C_TEXT)
	pv.add_child(_prompt)
	_hold = _bar(C_ACCENT, 4)
	_hold.visible = false
	pv.add_child(_hold)
	# streak badge and warning banner, top centre
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.position = Vector2(-250, 18)
	top.size = Vector2(500, 0)
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top)
	_streak_badge = PanelContainer.new()
	var sb := _box(Color("231c10", 0.95), Color("6a5634"), 2, 2, true, 8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	_streak_badge.add_theme_stylebox_override("panel", sb)
	_streak_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_streak_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streak_badge.visible = false
	top.add_child(_streak_badge)
	_streak_lbl = _head("", 16, Color("e8c070"))
	_streak_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_streak_badge.add_child(_streak_lbl)
	_warn_panel = PanelContainer.new()
	var wb := _box(Color("2a0e0a", 0.95), Color("7a2a1a"), 2, 2, true, 8)
	wb.content_margin_left = 18
	wb.content_margin_right = 18
	_warn_panel.add_theme_stylebox_override("panel", wb)
	_warn_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_warn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warn_panel.visible = false
	top.add_child(_warn_panel)
	_power_warn = _head("", 14, Color("f0a080"))
	_power_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn_panel.add_child(_power_warn)
	# notification toasts, top right
	_feed = VBoxContainer.new()
	_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_feed.position = Vector2(-438, 18)
	_feed.size = Vector2(420, 0)
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed.add_theme_constant_override("separation", 6)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed)
	# key hints, bottom centre, as keycaps
	_hint_rt = RichTextLabel.new()
	_hint_rt.bbcode_enabled = true
	_hint_rt.fit_content = true
	_hint_rt.scroll_active = false
	_hint_rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint_rt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_rt.size = Vector2(1100, 24)
	_hint_rt.position = Vector2(-550, -34)
	_hint_rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_rt.add_theme_font_override("normal_font", font)
	_hint_rt.add_theme_font_size_override("normal_font_size", 11)
	_hint_rt.add_theme_color_override("default_color", Color(0.8, 0.76, 0.64, 0.9))
	_root.add_child(_hint_rt)
	_hint_lbl = _label("", 1)   # legacy handle: visibility is mirrored onto _hint_rt
	_hint_lbl.visible = false
	_fps_lbl = _label("", 12, C_GOOD)
	_fps_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fps_lbl.position = Vector2(-90, -30)
	_fps_lbl.visible = false
	_root.add_child(_fps_lbl)

var _hint_rt: RichTextLabel

func set_prompt(text: String) -> void:
	var t := ("[center]" + _keycaps(text) + "[/center]") if text != "" else ""
	if _prompt.text != t:
		_prompt.text = t
		_prompt_panel.visible = t != ""
		_prompt_panel.reset_size()
		_targeting = t != ""
		_crosshair.queue_redraw()

func set_hold(p: float) -> void:
	_hold.visible = p >= 0.0
	_hold.value = clampf(p, 0.0, 1.0)
	if p >= 0.0 and not _prompt_panel.visible:
		_prompt_panel.visible = true

func _on_notify(text: String, color: Color) -> void:
	var card := PanelContainer.new()
	var st := _box(Color(0.055, 0.052, 0.045, 0.9), color.darkened(0.35), 0, 2, false, 7)
	st.border_width_left = 3
	st.content_margin_left = 12
	card.add_theme_stylebox_override("panel", st)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label("> " + text, 13, color.lerp(C_TEXT, 0.55))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(396, 0)
	card.add_child(l)
	_feed.add_child(card)
	if _feed.get_child_count() > 6:
		_feed.get_child(0).queue_free()
	card.modulate.a = 0.0
	var tw := card.create_tween()  # bound to the card: dies with it
	tw.tween_property(card, "modulate:a", 1.0, 0.18)
	tw.tween_interval(6.0)
	tw.tween_property(card, "modulate:a", 0.0, 1.2)
	tw.tween_callback(card.queue_free)

func _process(delta: float) -> void:
	var st: Dictionary = Game.stats
	_money.text = Game.money_str(Game.state["money"])
	_rate.text = "+%s/s" % Game.money_str(Game.earn_rate)
	_sub_rate.text = "x%.2f value" % st["value_mult"]
	_lifetime.text = "Lifetime %s  ·  %d processed" % [Game.money_str(Game.state["lifetime"]), Game.state["processed"]]
	var w := Game.inv_weight()
	var wf := w / maxf(0.01, float(st["carry_cap"]))
	_weight_lbl.text = st["gear_name"].to_upper()
	_set_meter("bag", "%.1f / %.0f kg  ·  %d" % [w, st["carry_cap"], Game.state["inventory"].size()], wf,
		C_GOOD if wf < 0.7 else (C_ACCENT if wf < 0.95 else C_BAD))
	if world and world.grinder:
		var g: Grinder = world.grinder
		var od := Game.overdrive()
		_meters["grinder"]["name"].text = "GRINDER  OVERDRIVE" if od else "GRINDER"
		_meters["grinder"]["name"].add_theme_color_override("font_color", Color("e06a4a") if od else C_DIM)
		_set_meter("grinder", "%d / %d  ·  x%.2f" % [g.queue.size(), st["input_cap"], Game.grind_speed()], float(g.queue.size()) / maxf(1.0, st["input_cap"]))
		_set_meter("storage", "%d / %d" % [Game.state["storage"].size(), st["storage_cap"]], float(Game.state["storage"].size()) / maxf(1.0, st["storage_cap"]))
		var low: bool = st["power_ratio"] < 1.0
		_set_meter("power", "%.0f / %.0f kW%s" % [st["power_draw"], st["power_cap"], "  LOW" if low else ""], st["power_draw"] / maxf(0.01, st["power_cap"]), C_BAD if low else Color("a8a890"))
		var has_tanks: bool = st["plasma_tanks"] > 0
		_meters["plasma"]["box"].visible = has_tanks
		_meters["fuel"]["box"].visible = has_tanks or float(Game.state["gen_fuel"]) > 0.0
		if has_tanks:
			_set_meter("plasma", "%.1f / %d L" % [float(Game.state["plasma"]), int(st["plasma_cap"])], float(Game.state["plasma"]) / maxf(1.0, st["plasma_cap"]))
		_set_meter("fuel", "%.1f / %d L" % [float(Game.state["gen_fuel"]), int(Game.GEN_FUEL_CAP)], float(Game.state["gen_fuel"]) / Game.GEN_FUEL_CAP,
			Color("ff5040") if od else Color("7a3a30"))
	# streak badge pops every time the streak grows
	var on_streak := Game.streak >= 2 and Game.streak_bonus() > 0.0
	_streak_badge.visible = on_streak
	if on_streak:
		_streak_lbl.text = "STREAK x%d   +%d%% VALUE" % [Game.streak, int(round(Game.streak_bonus() * 100.0))]
		if Game.streak != _last_streak:
			_streak_badge.pivot_offset = _streak_badge.size / 2.0
			_streak_badge.scale = Vector2.ONE * 1.18
			create_tween().tween_property(_streak_badge, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
		_streak_badge.modulate.a = clampf(Game.streak_left / 1.0, 0.35, 1.0)
	_last_streak = Game.streak
	_depth.text = ""
	_depth.visible = false
	if world and world.field and player:
		var f: JunkField = world.field
		var pp: Vector3 = player.global_position
		var dc := f.col_at(pp.x, pp.z)
		var dd := f.depth_dug(dc)
		if dd >= 0.5 and absf(pp.y - f.surface_of(dc)) < 2.0:
			_depth.visible = true
			if dd >= JunkField.DEEP_TIER:
				_depth.text = "DEPTH %.1f m  ·  SEALED LAYER" % dd
				_depth.add_theme_color_override("font_color", Color("80ff90"))
			else:
				_depth.text = "DEPTH %.1f m  ·  sealed layer at %.0f m" % [dd, JunkField.DEEP_TIER]
				_depth.add_theme_color_override("font_color", Color("c0a060"))
	var notes: int = Game.state["notes"].size()
	_cure_lbl.text = "CURE SIGNAL%s" % ("  ·  DIG DEEPER" if notes >= 3 and not st["restricted"] else "")
	_set_meter("cure", "%d / %d notes" % [notes, LoreDB.NOTES.size()], Game.cure_signal())
	if Game.state["cure_found"]:
		_cure_lbl.text = "THE CURE  ·  RECOVERED"
	var warn := ""
	if not Game.power_on:
		warn = "POWER OUTAGE"
	elif world and world.grinder.jammed:
		warn = "GRINDER JAMMED"
	elif world and world.conveyor and world.conveyor.dry and Game.stats["auto_feed"] and not Game.state["storage"].is_empty():
		warn = "FEEDER DRY  ·  NO PLASMA IN THE TANKS" if Game.stats["feeder_line"] else "FEEDER DEAD  ·  BUY THE FEEDER PLASMA LINE"
	if Game.loot_boost > 1.0:
		warn = "DISCOVERY SURGE" if warn == "" else warn
	if Game.value_buff > 0.0 and warn == "":
		warn = "LAB FINDINGS  ·  x2 VALUE  %ds" % int(Game.value_buff)
	_power_warn.text = warn
	_warn_panel.visible = warn != "" and _hud_panel.visible
	_warn_panel.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
	var show_cross: bool = not is_modal() and not _inspect_panel.visible and Settings.get_v("show_crosshair")
	_crosshair.visible = show_cross
	_prompt_panel.position = Vector2(_root.size.x / 2.0 - _prompt_panel.size.x / 2.0, _root.size.y / 2.0 + 34.0)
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
	_inv_panel.add_theme_stylebox_override("panel", _plate(C_PANEL, 20))
	_rivets(_inv_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_inv_panel.add_child(v)
	var hr := HBoxContainer.new()
	v.add_child(hr)
	var ht := _head("BAG CONTENTS", 20, Color("e4d4a0"))
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(ht)
	hr.add_child(_label("[TAB] CLOSE", 11, C_DIM))
	v.add_child(HSeparator.new())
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
const T_GREEN := Color("e8b060")   # warm amber phosphor
const T_DIM := Color("8a6a3a")
const T_BG := Color(0.035, 0.025, 0.012, 0.98)
var _term_cat_tabs := {}     # category id -> tab index

func _build_terminal() -> void:
	_term_panel = _center_panel(Vector2(1180, 690))
	var tp := _box(T_BG, Color("1a1814"), 10, 4, true, 22)
	tp.border_color = Color("24211b")   # a thick metal bezel round the screen
	_term_panel.add_theme_stylebox_override("panel", tp)
	_term_panel.add_child(_scanlines())
	_rivets(_term_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_term_panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	top.add_child(tv)
	tv.add_child(_head("HALVORSEN WASTE SERVICES", 20, T_GREEN))
	tv.add_child(_label("SITE 9 TERMINAL  ·  %d upgrade tiers on record  ·  [ESC] log off" % UpgradeDB.total_tiers(), 11, T_DIM))
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.45), Color("5a4420"), 1, 2, false, 8))
	top.add_child(mp)
	_term_money = _head("", 22, Color("ffd890"))
	mp.add_child(_term_money)
	var close := Button.new()
	close.text = "X"
	close.custom_minimum_size = Vector2(40, 40)
	close.pressed.connect(_close_all)
	top.add_child(close)
	_term_tabs = TabContainer.new()
	_term_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_term_tabs.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.25), Color("4a3418"), 1, 2, false, 10))
	var ts := _box(Color("2a1c0a"), T_GREEN, 0, 2, false, 8)
	ts.border_width_bottom = 2
	_term_tabs.add_theme_stylebox_override("tab_selected", ts)
	_term_tabs.add_theme_color_override("font_selected_color", T_GREEN)
	_term_tabs.add_theme_color_override("font_unselected_color", T_DIM)
	_term_tabs.add_theme_color_override("font_hovered_color", Color("f0d0a0"))
	_term_tabs.add_theme_font_size_override("font_size", 13)
	v.add_child(_term_tabs)
	_build_tree_tab()
	for cat in UpgradeDB.CATEGORIES:
		var sc := ScrollContainer.new()
		sc.name = cat["name"]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_term_tabs.add_child(sc)
		_term_cat_tabs[cat["id"]] = _term_tabs.get_tab_count() - 1
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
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
	_records.add_theme_font_override("bold_font", font_head)
	_records.add_theme_color_override("default_color", Color("e0c090"))
	_records.meta_clicked.connect(_on_record_link)
	rec_scroll.add_child(_records)
	_protocol = VBoxContainer.new()
	_protocol.name = "PROTOCOL"
	_term_tabs.add_child(_protocol)
	_term_tabs.tab_changed.connect(func(_i): Sfx.play("click", -8.0); _refresh_terminal(true))

# ---- the upgrade tree tab ----
var _tree: UpgradeTree
var _td := {}   # detail panel widgets

func _build_tree_tab() -> void:
	var h := HBoxContainer.new()
	h.name = "UPGRADE TREE"
	h.add_theme_constant_override("separation", 10)
	_term_tabs.add_child(h)
	_tree = UpgradeTree.new()
	_tree.font = font
	_tree.font_head = font_head
	_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(_tree)
	_tree.selected.connect(func(_id): _refresh_tree_detail())
	_tree.buy.connect(func(id): _buy(id))
	var d := PanelContainer.new()
	d.custom_minimum_size = Vector2(290, 0)
	d.add_theme_stylebox_override("panel", _box(Color(0.06, 0.04, 0.02, 0.9), Color("4a3418"), 1, 2, false, 14))
	h.add_child(d)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	d.add_child(dv)
	_td["name"] = _head("SELECT A NODE", 16, Color("f8e0b0"))
	_td["name"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_td["name"])
	_td["lvl"] = _label("", 12, T_DIM)
	dv.add_child(_td["lvl"])
	_td["bar"] = _bar(T_GREEN.darkened(0.2), 4)
	dv.add_child(_td["bar"])
	_td["desc"] = _label("Click a node on the tree to see what it does. Nodes branch out from THE PIT: buy one to open the ones behind it.", 12, Color("a8884e"))
	_td["desc"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_td["desc"])
	var eff := RichTextLabel.new()
	eff.bbcode_enabled = true
	eff.fit_content = true
	eff.scroll_active = false
	eff.add_theme_font_override("normal_font", font)
	eff.add_theme_font_size_override("normal_font_size", 13)
	eff.add_theme_color_override("default_color", Color("e8d890"))
	dv.add_child(eff)
	_td["eff"] = eff
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(sp)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 58)
	btn.add_theme_font_override("font", font_head)
	btn.add_theme_font_size_override("font_size", 15)
	btn.pressed.connect(func():
		if _tree.selected_id != "":
			_buy(_tree.selected_id))
	btn.visible = false
	dv.add_child(btn)
	_td["btn"] = btn
	_td["btn_state"] = ""
	var hint := _label("DRAG or WHEEL to scroll  ·  CTRL+WHEEL zoom\nDOUBLE-CLICK a node to buy", 10, T_DIM)
	dv.add_child(hint)
	var rc := Button.new()
	rc.text = "RE-CENTRE"
	rc.add_theme_font_size_override("font_size", 11)
	rc.pressed.connect(_tree.center_view)
	dv.add_child(rc)

func _refresh_tree_detail() -> void:
	if _tree == null:
		return
	_tree.refresh()
	var id := _tree.selected_id
	if id == "":
		return
	var u := UpgradeDB.get_upgrade(id)
	var s := Game.upgrade_state(id)
	var l: int = s["level"]
	_td["name"].text = u["name"].to_upper()
	_td["lvl"].text = "LEVEL %d / %d" % [l, u["max"]]
	_td["bar"].value = float(l) / maxf(1.0, float(u["max"]))
	_td["desc"].text = u["desc"]
	var btn: Button = _td["btn"]
	btn.visible = true
	var state := ""
	if s["maxed"]:
		state = "max"
		_td["eff"].text = "%s\n[color=#8a7a5a]MAXED[/color]" % UpgradeDB.effect_text(id, l)
		btn.text = "MAXED"
	elif s["locked"]:
		state = "lock"
		var need: Array = []
		var rq := UpgradeDB.reqs(id)
		for k in rq:
			if Game.level(k) < int(rq[k]):
				need.append(UpgradeDB.get_upgrade(k)["name"])
		_td["eff"].text = "[color=#6a5a44]NEEDS: %s[/color]" % ", ".join(need)
		btn.text = "LOCKED"
	else:
		state = "buy" if s["affordable"] else "poor"
		_td["eff"].text = "NOW   %s\n[color=#e8b060]NEXT[/color]  [color=#ffe8c0]%s[/color]" % [UpgradeDB.effect_text(id, l), UpgradeDB.effect_text(id, l + 1)]
		btn.text = "BUY  %s" % Game.money_str(s["cost"])
	btn.disabled = state != "buy"
	if _td["btn_state"] != state:
		_td["btn_state"] = state
		_style_buy(btn, state)

func _upgrade_row(u: Dictionary) -> Control:
	var p := PanelContainer.new()
	var card := _box(Color(0.08, 0.05, 0.02, 0.55), Color("4a3418"), 1, 2, false, 12)
	card.border_width_left = 4
	p.add_theme_stylebox_override("panel", card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	h.add_child(info)
	var nr := HBoxContainer.new()
	info.add_child(nr)
	var name_l := _head(u["name"].to_upper(), 14, Color("f8e0b0"))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(name_l)
	var lvl := _label("", 12, T_DIM)
	nr.add_child(lvl)
	var bar := _bar(T_GREEN.darkened(0.3), 3)
	info.add_child(bar)
	var desc := _label(u["desc"], 12, Color("a8884e"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.add_child(desc)
	var eff := RichTextLabel.new()
	eff.bbcode_enabled = true
	eff.fit_content = true
	eff.scroll_active = false
	eff.add_theme_font_override("normal_font", font)
	eff.add_theme_font_size_override("normal_font_size", 13)
	eff.add_theme_color_override("default_color", Color("e8d890"))
	info.add_child(eff)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(170, 64)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_override("font", font_head)
	btn.add_theme_font_size_override("font_size", 15)
	btn.pressed.connect(func(): _buy(u["id"]))
	h.add_child(btn)
	_term_rows[u["id"]] = {"name": name_l, "lvl": lvl, "bar": bar, "eff": eff, "btn": btn, "card": card, "state": ""}
	return p

func _style_buy(btn: Button, state: String) -> void:
	var c: Color
	match state:
		"buy": c = Color("d89a40")
		"poor": c = Color("5a4630")
		"max": c = Color("8a7a5a")
		_: c = Color("2e2820")
	var n := _box(Color(c, 0.22), c, 1, 6, false, 8)
	var hv := _box(Color(c, 0.4), c.lightened(0.3), 1, 6, false, 8)
	var pr := _box(Color(c, 0.6), c.lightened(0.5), 1, 6, false, 8)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", pr)
	btn.add_theme_stylebox_override("disabled", n)
	var fc: Color = {"buy": Color("ffe8c0"), "poor": Color("8a7458"), "max": Color("c8b890")}.get(state, Color("5a5040"))
	btn.add_theme_color_override("font_color", fc)
	btn.add_theme_color_override("font_disabled_color", fc)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)

func _buy(id: String) -> void:
	if Game.try_buy(id):
		Sfx.play("beep", -4.0, 0.0)
		Sfx.play("cash", -8.0, 0.0)
		var u := UpgradeDB.get_upgrade(id)
		Game.say("Purchased: %s (Lv %d)" % [u["name"], Game.level(id)], Color("e8b060"))
		var r: Dictionary = _term_rows[id]
		var b: Button = r["btn"]
		b.pivot_offset = b.size / 2.0
		b.scale = Vector2.ONE * 0.92
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	else:
		Sfx.play("deny", -6.0, 0.0)
	_refresh_terminal(true)

func open_terminal() -> void:
	Sfx.play("beep", -6.0, 0.0)
	_refresh_terminal(true)
	_show_modal(_term_panel)

func _refresh_terminal(full := false) -> void:
	_term_money.text = Game.money_str(Game.state["money"])
	var can_buy := {}
	for id in _term_rows:
		var r: Dictionary = _term_rows[id]
		var u := UpgradeDB.get_upgrade(id)
		var s := Game.upgrade_state(id)
		var l: int = s["level"]
		r["lvl"].text = "LV %d / %d" % [l, u["max"]]
		r["bar"].value = float(l) / maxf(1.0, float(u["max"]))
		var state := ""
		if s["maxed"]:
			state = "max"
			r["eff"].text = "%s   [color=#8a7a5a]MAXED[/color]" % UpgradeDB.effect_text(id, l)
			r["btn"].text = "MAXED"
		elif s["locked"]:
			state = "lock"
			var reqs: Array = []
			var rq := UpgradeDB.reqs(id)
			for k in rq:
				if Game.level(k) < int(rq[k]):
					reqs.append(UpgradeDB.get_upgrade(k)["name"])
			r["eff"].text = "[color=#6a5a44]NEEDS: %s[/color]" % ", ".join(reqs)
			r["btn"].text = "LOCKED"
		else:
			state = "buy" if s["affordable"] else "poor"
			if s["affordable"]:
				can_buy[u["cat"]] = int(can_buy.get(u["cat"], 0)) + 1
			r["eff"].text = "%s  [color=#e8b060]>>[/color]  [color=#ffe8c0]%s[/color]" % [UpgradeDB.effect_text(id, l), UpgradeDB.effect_text(id, l + 1)]
			r["btn"].text = "BUY\n%s" % Game.money_str(s["cost"])
		r["btn"].disabled = state != "buy"
		if r["state"] != state:
			r["state"] = state
			_style_buy(r["btn"], state)
			var edge: Color = {"buy": Color("e8a040"), "poor": Color("5a4020"), "max": Color("8a7a5a")}.get(state, Color("2e2820"))
			(r["card"] as StyleBoxFlat).border_color = edge
			r["name"].add_theme_color_override("font_color", Color("6a5a44") if state == "lock" else Color("f8e0b0"))
			_bar_color(r["bar"], Color("8a7a5a") if state == "max" else T_GREEN.darkened(0.2))
	for cat in UpgradeDB.CATEGORIES:
		var n: int = can_buy.get(cat["id"], 0)
		_term_tabs.set_tab_title(_term_cat_tabs[cat["id"]], cat["name"] + ("  %d" % n if n > 0 else ""))
	_refresh_tree_detail()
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
	var txt := _label("DECONTAMINATION PROTOCOL (New Game+)", 20, Color("e8b060"))
	_protocol.add_child(txt)
	var body := _label("Burn the site down to bare mud and start over with what you have learned.\n" +
		"Resets money, upgrades, inventory and records. Keeps HOPE.\n\n" +
		"Each HOPE: +10% material value, +5% search speed (permanent).\n" +
		"Recovering THE CURE grants +10 HOPE and doubles all value forever.\n\n" +
		"Available after %s lifetime earnings or after recovering the cure.\n\n" % Game.money_str(1000000) +
		"Current HOPE: %d    Cycles: %d    Cures: %d\nHOPE gained if you reset now: +%d" % [p["hope"], p["runs"], p["cures"], Game.prestige_gain()], 15, Color("e0c090"))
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
	_pause_panel.add_theme_stylebox_override("panel", _plate(C_PANEL, 22))
	_rivets(_pause_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	_pause_panel.add_child(h)
	# left: actions
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(230, 0)
	left.add_theme_constant_override("separation", 8)
	h.add_child(left)
	left.add_child(_head("PAUSED", 28, Color("e4d4a0")))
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
	right.add_child(_head("SETTINGS", 16, Color("e4d4a0")))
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
	_check_row(it, "Film grain, scanlines and vignette", "film_grain")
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
		_hint_rt.visible = _hint_lbl.visible
		var k := func(a): return _cap(Settings.bind_label(a).to_upper())
		_hint_rt.text = "[center]%s%s%s%s move   %s sprint   %s use / dig / bag   %s grab / throw   %s suck   %s drop   %s fire   %s bag   %s light   %s menu[/center]" % [
			k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right"), k.call("sprint"),
			k.call("interact"), _cap(_short(Settings.bind_label("grab").to_upper())), _cap(_short(Settings.bind_label("suck").to_upper())), k.call("drop"), k.call("shoot"), k.call("inventory"), k.call("flashlight"), _cap("ESC")]
		_fps_lbl.visible = Settings.get_v("show_fps")
	if _grain:
		_grain.visible = Settings.get_v("film_grain")

## A small dim keycap for the hint bar.
func _cap(k: String) -> String:
	return "[bgcolor=#5a5444][color=#e8dcb8] %s [/color][/bgcolor]" % k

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
	var t := _head("THE CURE", 68, Color("d8cca8"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var t2 := _head("WASTE PROCESSOR", 22, Color("8a7a5a"))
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
	var c := _head(cont, 16, Color("c9a45a"))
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
