class_name UpgradeTerminal
extends Node3D
## A physical CRT kiosk. Walk up and press E to open the upgrade/records interface.

var _screen: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_child(MF.box(Vector3(0.9, 1.1, 0.7), MF.green_metal(), Vector3(0, 0.55, 0)))
	var head := MF.box(Vector3(0.9, 0.75, 0.75), MF.mat(Color("8a8a78"), 0.8), Vector3(0, 1.45, -0.05))
	head.rotation.x = -0.25
	add_child(head)
	_screen = MF.box(Vector3(0.7, 0.5, 0.02), MF.mat(Color("062a12"), 0.2, 0.0, Color("1a8a3a"), 1.2), Vector3(0, 1.5, 0.34))
	_screen.rotation.x = -0.25
	add_child(_screen)
	var l := MF.label("SITE 9 // TERMINAL\n> UPGRADES\n> RECORDS\n> PROTOCOL", 26, Color("6aff9a"), 0)
	l.position = Vector3(0, 1.52, 0.36)
	l.rotation.x = -0.25
	l.pixel_size = 0.004
	add_child(l)
	add_child(MF.box(Vector3(0.8, 0.05, 0.35), MF.mat(Color("2a2a26")), Vector3(0, 1.08, 0.45)))
	var light := OmniLight3D.new()
	light.light_color = Color("40ff80")
	light.light_energy = 0.8
	light.omni_range = 3.0
	light.position = Vector3(0, 1.5, 0.8)
	add_child(light)
	var sign := MF.label("UPGRADES", 80, Color("d8c890"))
	sign.position = Vector3(0, 2.15, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sign)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.9, 1.9, 0.8)
	cs.shape = bs
	cs.position.y = 0.95
	body.add_child(cs)
	add_child(body)

func _process(delta: float) -> void:
	_t += delta
	var m: StandardMaterial3D = _screen.material_override
	m.emission_energy_multiplier = (1.0 + sin(_t * 30.0) * 0.05 + (0.5 if randf() < 0.02 else 0.0)) if Game.power_on else 0.05

func interact_prompt(_player) -> String:
	if not Game.power_on:
		return "[color=#c06040]Terminal dark - no power[/color]"
	return "[E] Use upgrade terminal"

func interact_hold_time(_player) -> float:
	return 0.0 if Game.power_on else -1.0

func interact(player) -> void:
	player.open_terminal()
