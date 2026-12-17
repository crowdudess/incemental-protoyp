class_name UpgradeTree
extends Control
## The upgrade tree: a pannable, zoomable map of nodes branching out from THE PIT.
## A node can be bought once its parent has a level. Nodes one step past what you can
## reach show as "?"; anything further is hidden until you get closer.
## Drag to pan, mouse wheel to zoom, click a node to select it (double-click buys).

signal selected(id: String)
signal buy(id: String)

const NODE := Vector2(128, 60)
const AMBER := Color("e8b060")
const DIM := Color("8a6a3a")

var font: Font
var font_head: Font
var selected_id := ""
var _canvas: Control
var _nodes := {}          # id -> Button
var _dragging := false
var _drag_moved := 0.0
var _zoom := 0.68
var _t := 0.0

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_canvas.draw.connect(_draw_edges)
	add_child(_canvas)
	var pos := UpgradeDB.layout()
	for id in pos:
		var b := Button.new()
		b.custom_minimum_size = NODE
		b.size = NODE
		b.position = pos[id] - NODE / 2.0
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 12)
		if font_head:
			b.add_theme_font_override("font", font_head)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.gui_input.connect(_node_input.bind(id))
		_canvas.add_child(b)
		_nodes[id] = b
	resized.connect(center_view)
	refresh()

## Put THE PIT in the middle of the view.
func center_view() -> void:
	_zoom = 0.68
	_canvas.scale = Vector2.ONE * _zoom
	_canvas.position = size / 2.0

func _node_input(ev: InputEvent, id: String) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and _drag_moved < 6.0:
		if id == "" or state(id) == "rumor":
			return
		if selected_id == id and Time.get_ticks_msec() - _last_click < 400:
			buy.emit(id)
		select(id)
		_last_click = Time.get_ticks_msec()

var _last_click := 0

func select(id: String) -> void:
	selected_id = id
	selected.emit(id)
	refresh()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_dragging = ev.pressed
			if ev.pressed:
				_drag_moved = 0.0
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var old := _zoom
			_zoom = clampf(_zoom * (1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), 0.45, 1.6)
			# zoom about the cursor
			var local: Vector2 = (ev.position - _canvas.position) / old
			_canvas.scale = Vector2.ONE * _zoom
			_canvas.position = ev.position - local * _zoom
			accept_event()
	elif ev is InputEventMouseMotion and (_dragging or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		_canvas.position += ev.relative
		_drag_moved += ev.relative.length()

## owned / maxed / buy (affordable) / poor (can't afford) / locked (an extra requirement
## is missing) / rumor (parent not owned yet, shown as "?") / hidden.
func state(id: String) -> String:
	if id == "":
		return "root"
	var s := Game.upgrade_state(id)
	if s["maxed"]:
		return "maxed"
	if s["level"] > 0:
		return "owned_buy" if s["affordable"] else "owned"
	var p := UpgradeDB.parent_of(id)
	var parent_owned := p == "" or Game.level(p) > 0
	if parent_owned:
		if s["locked"]:
			return "locked"
		return "buy" if s["affordable"] else "poor"
	var gp := UpgradeDB.parent_of(p)
	if gp == "" or Game.level(gp) > 0:
		return "rumor"
	return "hidden"

func refresh() -> void:
	for id in _nodes:
		var b: Button = _nodes[id]
		var st := state(id)
		b.visible = st != "hidden"
		if id == "":
			b.text = "THE PIT"
		elif st == "rumor":
			b.text = "?"
		else:
			var u := UpgradeDB.get_upgrade(id)
			b.text = "%s\n%d/%d" % [u["name"].to_upper(), Game.level(id), u["max"]]
		_style(b, st, id == selected_id)
	_canvas.queue_redraw()

func _style(b: Button, st: String, sel: bool) -> void:
	var key := st + ("*" if sel else "")
	if b.get_meta("style_key", "") == key:
		return
	b.set_meta("style_key", key)
	var bg := Color(0.06, 0.04, 0.02, 0.95)
	var edge := DIM
	var fc := Color("c8a878")
	match st:
		"root":
			bg = Color("3a2810"); edge = AMBER; fc = Color("ffe0a0")
		"maxed":
			bg = Color("4a3a18"); edge = Color("d8c080"); fc = Color("fff0c0")
		"owned", "owned_buy":
			bg = Color("2e1e0c"); edge = AMBER; fc = Color("ffe8c0")
		"buy":
			bg = Color("1e1408"); edge = AMBER.lightened(0.1); fc = Color("ffe8c0")
		"poor":
			bg = Color("120c06"); edge = Color("5a4426"); fc = Color("9a8060")
		"locked":
			bg = Color("0e0b08"); edge = Color("3a3020"); fc = Color("6a5a44")
		"rumor":
			bg = Color("0a0806"); edge = Color("2e2618"); fc = Color("5a4a34")
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color.WHITE if sel else edge
	s.set_border_width_all(3 if sel else 2)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(4)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 4
	for k in ["normal", "disabled"]:
		b.add_theme_stylebox_override(k, s)
	var h := s.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.12)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, fc)
	b.set_meta("state", st)

func _draw_edges() -> void:
	var pos := UpgradeDB.layout()
	for id in pos:
		if id == "":
			continue
		var b: Button = _nodes[id]
		if not b.visible:
			continue
		var p := UpgradeDB.parent_of(id)
		var a: Vector2 = pos[p]
		var c: Vector2 = pos[id]
		var st: String = b.get_meta("state", "")
		var lit := Game.level(id) > 0
		var col := AMBER if lit else (Color(AMBER, 0.45) if st in ["buy", "poor", "locked"] else Color(0.35, 0.28, 0.18, 0.35))
		var w := 4.0 if lit else 2.0
		_canvas.draw_line(a, c, Color(0, 0, 0, 0.6), w + 3.0, true)
		_canvas.draw_line(a, c, col, w, true)
		if lit:
			# a pulse of light running out along owned lines
			var f := fmod(_t * 0.6 + a.length() * 0.002, 1.0)
			_canvas.draw_circle(a.lerp(c, f), 3.0, Color(1, 0.85, 0.5, 0.8))

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	# affordable nodes breathe
	var k := 0.5 + 0.5 * sin(_t * 4.0)
	for id in _nodes:
		var b: Button = _nodes[id]
		var st: String = b.get_meta("state", "")
		b.modulate = Color(1, 1, 1, 1).lerp(Color(1.25, 1.1, 0.8, 1), k) if st in ["buy", "owned_buy"] else Color.WHITE
	_canvas.queue_redraw()
