class_name GeneratorShed
extends Node3D
## Power plant. One generator unit is visible per Generators upgrade level.
## Bolted to the side is a blood tank: fill it with plasma (from a carried can, or on its own
## through Plasma Tubing) and the generators burn it for Blood Overdrive, which drives the
## shredder harder while the plasma lasts. The power never goes out.

var _units: Array = []
var _hum: AudioStreamPlayer3D
var _lamp: MeshInstance3D
var _glow: OmniLight3D
var _fuel_fluid: MeshInstance3D
var _intake: Node3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("generator")
	var c := MF.concrete()
	add_child(MF.box(Vector3(5, 0.2, 7), c, Vector3(0, 0.1, -1.5)))
	# breaker box
	add_child(MF.box(Vector3(0.15, 1.6, 0.15), MF.metal(), Vector3(2.2, 0.8, 1.7)))
	add_child(MF.box(Vector3(0.8, 1.0, 0.35), MF.mat(Color("6a6a5a"), 0.7, 0.4), Vector3(2.2, 1.5, 1.7)))
	_lamp = MF.sphere(0.07, MF.mat(Color("40ff60"), 0.3, 0.0, Color("40ff60"), 3.0), Vector3(2.2, 1.85, 1.9))
	add_child(_lamp)
	var lbl := MF.label("MAIN BREAKER", 40, Color("d8c890"))
	lbl.position = Vector3(2.2, 2.2, 1.7)
	add_child(lbl)
	var sign := MF.sign_board("HIGH VOLTAGE\nKEEP CLEAR", 1.4, 0.7)
	sign.position = Vector3(-2.3, 1.8, 1.9)
	add_child(sign)
	_build_intake()
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff2018")
	_glow.light_energy = 0.0
	_glow.omni_range = 6.0
	_glow.position = Vector3(0, 1.8, -1.0)
	add_child(_glow)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.streams["generator"]
	_hum.unit_size = 3.0
	_hum.max_distance = 30.0
	_hum.volume_db = -6.0
	_hum.bus = "SFX"
	add_child(_hum)
	_hum.play()
	_add_unit()  # base generator
	Game.stats_changed.connect(_refresh)
	_refresh()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.8, 2.0, 0.4)
	cs.shape = bs
	cs.position = Vector3(2.2, 1.0, 1.7)
	body.add_child(cs)
	add_child(body)

## The blood tank: a rusted drum with a glass slot, a flesh funnel on top and a hose into the units.
func _build_intake() -> void:
	_intake = Node3D.new()
	_intake.position = Vector3(3.4, 0, -1.0)
	add_child(_intake)
	var corroded := MF.rust()
	_intake.add_child(MF.cyl(0.42, 0.46, 1.3, corroded, Vector3(0, 0.65, 0), 14))
	_intake.add_child(MF.box(Vector3(0.12, 1.0, 0.3), MF.glass(Color("302020"), 0.3), Vector3(0.4, 0.7, 0)))
	_fuel_fluid = MF.box(Vector3(0.1, 0.95, 0.26), MF.plasma_mat(), Vector3(0.38, 0.2, 0), false)
	_intake.add_child(_fuel_fluid)
	for y in [0.15, 0.65, 1.15]:
		_intake.add_child(MF.cyl(0.47, 0.47, 0.06, MF.mat(Color("4a4440"), 0.6, 0.6), Vector3(0, y, 0), 14))
	_intake.add_child(MF.cyl(0.32, 0.1, 0.35, MF.wet(Color("8a3a32"), 0.2), Vector3(0, 1.45, 0), 12))
	var lip := MF.lumpy(0.3, 0.12, 911, MF.wet(Color("6a1a18"), 0.15), 0.45)
	lip.position = Vector3(0, 1.58, 0)
	_intake.add_child(lip)
	_intake.add_child(MF.tube([Vector3(-0.3, 0.9, 0), Vector3(-1.0, 0.9, 0.0)], 0.06))
	var sign := MF.label("BLOOD TANK", 34, Color("ff7060"))
	sign.position = Vector3(0, 1.95, 0)
	_intake.add_child(sign)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.46
	shape.height = 1.6
	cs.shape = shape
	cs.position.y = 0.8
	body.add_child(cs)
	_intake.add_child(body)

func _refresh() -> void:
	while _units.size() < 1 + int(Game.stats["generators"]):
		_add_unit()

func _add_unit() -> void:
	var k := _units.size()
	var u := Node3D.new()
	u.position = Vector3(-1.2 + (k % 2) * 2.4, 0.2, -(k / 2) * 2.0)
	u.add_child(MF.box(Vector3(1.8, 1.2, 1.4), MF.mat(Color("8a6a1a"), 0.8, 0.3), Vector3(0, 0.6, 0)))
	u.add_child(MF.box(Vector3(1.85, 0.2, 1.45), MF.metal(), Vector3(0, 1.25, 0)))
	u.add_child(MF.cyl(0.08, 0.08, 0.8, MF.rust(), Vector3(0.6, 1.6, -0.4), 6))
	u.add_child(MF.box(Vector3(0.5, 0.3, 0.02), MF.mat(Color("1a1a1a")), Vector3(0, 0.8, 0.71)))
	# a blood line into every unit's block, glowing while it burns plasma
	u.add_child(MF.tube([Vector3(-0.9, 0.3, 0.3), Vector3(-0.6, 1.0, 0.72), Vector3(0.0, 1.05, 0.72)], 0.035))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.8, 1.4, 1.4)
	cs.shape = bs
	cs.position.y = 0.7
	body.add_child(cs)
	u.add_child(body)
	add_child(u)
	_units.append(u)
	if k > 0:
		u.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(u, "scale", Vector3.ONE, 0.8)

func _process(delta: float) -> void:
	var od := Game.overdrive()
	var t := Time.get_ticks_msec() / 1000.0
	_hum.volume_db = lerpf(_hum.volume_db, -2.0 if od else -6.0, 0.05)
	_hum.pitch_scale = lerpf(_hum.pitch_scale, 1.35 if od else 1.0, minf(1.0, delta * 2.0))
	(_lamp.material_override as StandardMaterial3D).emission = Color("ff3020") if od else Color("40ff60")
	_glow.light_energy = lerpf(_glow.light_energy, (1.6 + sin(t * 11.0) * 0.4) if od else 0.0, minf(1.0, delta * 4.0))
	var shake := 0.0018 if od else 0.0006
	for u in _units:
		u.position.x += sin(t * 70.0 + u.position.z) * shake
	var f := clampf(float(Game.state["gen_fuel"]) / Game.GEN_FUEL_CAP, 0.0, 1.0)
	_fuel_fluid.visible = f > 0.005
	_fuel_fluid.scale.y = maxf(0.02, f)
	_fuel_fluid.position.y = 0.2 + 0.95 * f / 2.0

func fuel_text() -> String:
	return "Blood tank [color=#ff6060]%.1f / %d L[/color]" % [float(Game.state["gen_fuel"]), int(Game.GEN_FUEL_CAP)]

func interact_prompt(_player) -> String:
	var od := "no plasma: carry a can here for Blood Overdrive"
	if Game.overdrive():
		od = "[color=#ff5040]BLOOD OVERDRIVE  +%d%% grinder speed[/color]" % int(Game.stats["overdrive_bonus"] * 100.0)
	return "Generators %.0f / %.0f kW   %s   %s" % [Game.stats["power_draw"], Game.stats["power_cap"], fuel_text(), od]

func interact_hold_time(_player) -> float:
	return -1.0

func interact(_player) -> void:
	pass

func can_prompt(_player, can: LooseItem) -> String:
	if can.can_liters() < 0.05:
		return "[color=#c06040]The can is empty: fill it at the plasma tanks[/color]"
	if float(Game.state["gen_fuel"]) >= Game.GEN_FUEL_CAP - 0.05:
		return "[color=#c0a060]The blood tank is full[/color]  " + fuel_text()
	return "[E] Pour the plasma into the generator   " + fuel_text()

func can_use(_player, can: LooseItem) -> void:
	var got := Game.fuel_generator(can.can_liters())
	if got <= 0.0:
		Sfx.play("deny", -8.0, 0.0)
		return
	can.set_can_liters(can.can_liters() - got)
	Sfx.play_at("bubble", intake_position() + Vector3(0, 1.4, 0), -2.0, 0.2)
	Sfx.play("power_up", -8.0, 0.1)
	Game.say("Poured %.1f L into the generator. Blood Overdrive." % got, Color("ff6050"))

func intake_position() -> Vector3:
	return global_position + _intake.position
