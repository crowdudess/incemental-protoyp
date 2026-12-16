class_name PlasmaTanks
extends Node3D
## The plasma blood line. The shredder squeezes plasma out of organs and blood
## and pipes it through a flesh hose into a bank of rusted tanks. From there:
##  - the Feeder Plasma Line feeds the conveyor belt, which burns plasma to run,
##  - the Generator Plasma Line pumps it on its own into the generator's blood tank,
##  - or you fill a Plasma Can here and carry it to the generator yourself.
## Nothing here is free: you start with an empty concrete pad and buy every tank, can and
## hose at the terminal (PLASMA BLOOD). One tank stands per Buy Plasma Tank level.

const GRINDER_ROUTE := [Vector3(2.3, 0.9, -0.6), Vector3(2.9, 0.1, -0.6), Vector3(12.3, 0.1, -0.6), Vector3(12.65, 0.45, -1.0)]
const FEEDER_ROUTE := [Vector3(13.2, 0.25, -0.45), Vector3(13.2, 0.1, 3.7), Vector3(6.4, 0.1, 3.7), Vector3(6.1, 1.15, 4.1)]
const GEN_ROUTE := [Vector3(13.75, 0.25, -1.0), Vector3(15.4, 0.1, -1.0), Vector3(15.4, 0.1, -8.3), Vector3(-9.3, 0.1, -8.3), Vector3(-9.3, 0.1, -2.9), Vector3(-9.55, 0.6, -2.4)]

var _tanks: Array = []        # {root, fluid}
var _feeder_hose: Node3D
var _gen_hose: Node3D
var _drain_hose: Node3D
var _pad_sign: Node3D
var _cans: Array = []         # LooseItem per can, index = slot in Game.state["cans"]
var _flow_glow := 0.0         # hose glow, kicked up whenever plasma moves
var _gurgle_t := 0.0
var _label: Label3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("plasma_tanks")
	position = Vector3(13.2, 0, -1)
	_label = MF.label("PLASMA", 42, Color("ff6060"))
	_label.position = Vector3(-0.6, 2.75, 0.0)
	_label.rotation.y = -PI / 2
	add_child(_label)
	# an empty pad until you buy the first tank
	add_child(MF.box(Vector3(1.6, 0.1, 8.6), MF.concrete(), Vector3(0, 0.05, -3.4)))
	_pad_sign = MF.sign_board("PLASMA TANKS\nBUY AT TERMINAL", 2.4, 1.1, Color("6a1a14"), Color("e8c8b0"))
	_pad_sign.position = Vector3(0, 1.2, 0)
	_pad_sign.rotation.y = -PI / 2
	add_child(_pad_sign)
	Game.stats_changed.connect(_refresh)
	_refresh.call_deferred()

func _refresh() -> void:
	while _tanks.size() < int(Game.stats["plasma_tanks"]):
		_add_tank()
	_pad_sign.visible = _tanks.is_empty()
	_label.visible = not _tanks.is_empty()
	if Game.stats["plasma_drain"] and _drain_hose == null:
		_drain_hose = MF.tube(GRINDER_ROUTE, 0.08)
		get_parent().add_child(_drain_hose)
	if Game.stats["feeder_line"] and _feeder_hose == null:
		_feeder_hose = MF.tube(FEEDER_ROUTE, 0.06)
		get_parent().add_child(_feeder_hose)
	if Game.stats["tubing_flow"] > 0.0 and _gen_hose == null:
		_gen_hose = MF.tube(GEN_ROUTE, 0.07)
		get_parent().add_child(_gen_hose)
		Game.say("Plasma tubing hooked up: the tanks now pump into the generator.", Color("ff7070"))
	_sync_cans()

## Tank k stands in a row going north, its glass window facing the platform (-X).
func tank_pos(k: int) -> Vector3:
	return Vector3(0, 0, -k * 1.35)

func _add_tank() -> void:
	var k := _tanks.size()
	var root := Node3D.new()
	root.position = tank_pos(k)
	add_child(root)
	var corroded := MF.rust()
	var steel := MF.mat(Color("4a4440"), 0.6, 0.6)
	var flesh := MF.wet(Color("8a3a32"), 0.22)
	var raw := MF.wet(Color("6a1a18"), 0.15)
	# base ring and the shell, open at the front where the glass is
	root.add_child(MF.cyl(0.58, 0.62, 0.18, corroded, Vector3(0, 0.09, 0), 14))
	for i in 10:
		var a := PI * 1.28 + i * (PI * 1.44 / 9.0)
		var panel := MF.box(Vector3(0.34, 2.0, 0.06), corroded, Vector3(cos(a) * 0.5, 1.15, sin(a) * 0.5))
		panel.rotation.y = -a + PI / 2
		root.add_child(panel)
	var glass := MF.cyl(0.47, 0.47, 2.0, MF.glass(Color("402020"), 0.25), Vector3(0, 1.15, 0), 16)
	root.add_child(glass)
	var fluid := MF.cyl(0.42, 0.42, 1.9, MF.plasma_mat(), Vector3(0, 1.1, 0), 14)
	root.add_child(fluid)
	for y in [0.3, 1.15, 2.0]:
		root.add_child(MF.cyl(0.54, 0.54, 0.08, steel, Vector3(0, y, 0), 16))
	var cap := MF.sphere(0.52, corroded, Vector3(0, 2.15, 0), 14)
	cap.scale = Vector3(1, 0.45, 1)
	root.add_child(cap)
	root.add_child(MF.cyl(0.06, 0.06, 0.4, steel, Vector3(0.15, 2.45, 0), 8))
	# gauge on the shell
	var gauge := MF.cyl(0.09, 0.09, 0.04, MF.mat(Color("d8d0b8"), 0.5), Vector3(-0.2, 1.7, -0.48), 12)
	gauge.rotation.x = PI / 2
	root.add_child(gauge)
	# flesh grown over the base and creeping up the shell
	for i in 6:
		var a := float(i) / 6.0 * TAU + k
		var lump := MF.lumpy(0.18 + (i % 3) * 0.05, 0.16, 300 + k * 10 + i, flesh if i % 2 == 0 else raw, 0.45)
		lump.position = Vector3(cos(a) * 0.55, 0.15 + (i % 3) * 0.25, sin(a) * 0.55)
		root.add_child(lump)
	var vein := MF.tube([Vector3(0.5, 0.2, 0.2), Vector3(0.52, 1.1, 0.25), Vector3(0.45, 1.9, 0.1)], 0.03, raw)
	root.add_child(vein)
	# manifold to the tank before it
	if k > 0:
		var prev := tank_pos(k - 1)
		root.add_child(MF.tube([Vector3(0, 0.25, 0), Vector3(prev.x - root.position.x, 0.25, prev.z - root.position.z)], 0.06))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.6
	shape.height = 2.4
	cs.shape = shape
	cs.position.y = 1.2
	body.add_child(cs)
	root.add_child(body)
	_tanks.append({"root": root, "fluid": fluid})
	if k > 0:
		root.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(root, "scale", Vector3.ONE, 0.8)

# ---------------- portable cans ----------------
func can_spot(i: int) -> Vector3:
	return global_position + Vector3(-1.2, 0.6, 1.0 - i * 0.55)

func _sync_cans() -> void:
	var cans: Array = Game.state["cans"]
	while cans.size() < int(Game.stats["plasma_cans"]):
		cans.append(0.0)
	while _cans.size() < cans.size():
		_cans.append(null)
	for i in _cans.size():
		var li = _cans[i]
		if li == null or not is_instance_valid(li) or li.is_queued_for_deletion():
			_cans[i] = _spawn_can(i)

func _spawn_can(i: int) -> LooseItem:
	var li := LooseItem.spawn(get_parent(), "plasmacan", can_spot(i))
	li.set_meta("can_index", i)
	li.refresh_can()
	return li

func cans() -> Array:
	return _cans

# ---------------- flow ----------------
func _process(delta: float) -> void:
	if Game.paused_world:
		return
	var frac := clampf(float(Game.state["plasma"]) / maxf(1.0, float(Game.stats["plasma_cap"])), 0.0, 1.0)
	var t := Time.get_ticks_msec() / 1000.0
	for tk in _tanks:
		var f: MeshInstance3D = tk["fluid"]
		var h := maxf(0.01, frac)
		f.scale.y = lerpf(f.scale.y, h, delta * 3.0)
		f.position.y = 0.15 + 1.9 * f.scale.y / 2.0 + sin(t * 2.0) * 0.005
		f.visible = frac > 0.002
	# the tubing pumps plasma into the generator on its own
	var flow := float(Game.stats["tubing_flow"])
	if flow > 0.0 and float(Game.state["gen_fuel"]) < Game.GEN_FUEL_CAP - 0.01:
		var moved := Game.take_plasma(minf(flow * delta, Game.GEN_FUEL_CAP - float(Game.state["gen_fuel"])))
		if moved > 0.0:
			Game.fuel_generator(moved)
			pulse(0.6)
	_flow_glow = maxf(0.0, _flow_glow - delta * 0.8)
	var hose := MF.flesh_hose_mat()
	hose.emission_energy_multiplier = minf(1.0, _flow_glow) * (0.08 + 0.07 * sin(t * 9.0))
	MF.plasma_mat().emission_energy_multiplier = 0.35 + 0.12 * sin(t * 2.3)
	_label.text = "PLASMA  %d / %d L" % [int(Game.state["plasma"]), int(Game.stats["plasma_cap"])]
	_gurgle_t -= delta
	if Engine.get_process_frames() % 120 == 0:
		_sync_cans()

## Plasma moved through the hoses: make them throb.
func pulse(amount := 1.0) -> void:
	_flow_glow = minf(1.5, _flow_glow + amount)
	if _gurgle_t <= 0.0 and amount >= 1.0:
		_gurgle_t = 1.2
		Sfx.play_at("bubble", global_position + Vector3(0, 1, 0), -10.0, 0.2)

# ---------------- interaction ----------------
func interact_prompt(_player) -> String:
	if _tanks.is_empty():
		return "Empty tank pad: buy a Plasma Tank at the terminal (PLASMA BLOOD)"
	var line := "Plasma tanks  [color=#ff6060]%.1f / %d L[/color]" % [float(Game.state["plasma"]), int(Game.stats["plasma_cap"])]
	if not Game.stats["plasma_drain"]:
		line += "   [color=#c06040]no drain line from the grinder[/color]"
	elif Game.stats["tubing_flow"] <= 0.0:
		line += "   fill a plasma can here and carry it to the generator"
	return line

func interact_hold_time(_player) -> float:
	return -1.0

func interact(_player) -> void:
	pass

func can_prompt(_player, can: LooseItem) -> String:
	if can.can_liters() >= Game.can_cap() - 0.05:
		return "[color=#c0a060]The can is full[/color]"
	if float(Game.state["plasma"]) < 0.05:
		return "[color=#c06040]The tanks are empty[/color]"
	return "[E] Fill the can from the tanks (%.1f L in the tanks)" % float(Game.state["plasma"])

func can_use(_player, can: LooseItem) -> void:
	var got := Game.take_plasma(Game.can_cap() - can.can_liters())
	if got <= 0.0:
		Sfx.play("deny", -8.0, 0.0)
		return
	can.set_can_liters(can.can_liters() + got)
	pulse(1.0)
	Sfx.play_at("bubble", can.global_position, -4.0, 0.2)
	Game.say("Filled the can: %.1f L of plasma." % can.can_liters(), Color("ff7070"))
