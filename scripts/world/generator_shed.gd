class_name GeneratorShed
extends Node3D
## Power plant. One generator unit is visible per Generators upgrade level.
## During a power outage, hold E on the breaker to restart.

var _units: Array = []
var _hum: AudioStreamPlayer3D
var _lamp: MeshInstance3D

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

func _process(_d: float) -> void:
	_hum.volume_db = lerpf(_hum.volume_db, -6.0 if Game.power_on else -70.0, 0.05)
	(_lamp.material_override as StandardMaterial3D).emission = Color("40ff60") if Game.power_on else Color("ff2020")
	for u in _units:
		u.position.x += sin(Time.get_ticks_msec() * 0.07 + u.position.z) * 0.0006 if Game.power_on else 0.0

func interact_prompt(_player) -> String:
	if not Game.power_on:
		return "[Hold E] [color=#ff6040]Restart the generators[/color]"
	return "Generators: %.0f / %.0f kW" % [Game.stats["power_draw"], Game.stats["power_cap"]]

func interact_hold_time(_player) -> float:
	return 3.5 if not Game.power_on else -1.0

func interact(_player) -> void:
	restore_power()

func restore_power() -> void:
	if Game.power_on:
		return
	Game.power_on = true
	Sfx.play("power_up", 0.0, 0.0)
	Game.say("Power restored.", Color("a0d080"))
