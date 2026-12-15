class_name NorthGate
extends Node3D
## The gate into the Restricted Cell. Locked until the keycard is purchased;
## then swipe at the card reader to open it.

var opened := false
var _left: Node3D
var _right: Node3D
var _body: StaticBody3D
var _reader_lamp: MeshInstance3D
var _width := 8.0

func _ready() -> void:
	add_to_group("interactable")
	var m := MF.metal()
	for x in [-_width / 2.0 - 0.3, _width / 2.0 + 0.3]:
		add_child(MF.box(Vector3(0.5, 4.5, 0.5), MF.rust(), Vector3(x, 2.25, 0)))
		var light := OmniLight3D.new()
		light.light_color = Color("ff3020")
		light.light_energy = 1.5
		light.omni_range = 8.0
		light.position = Vector3(x, 4.7, 0.5)
		add_child(light)
		add_child(MF.sphere(0.15, MF.mat(Color("ff3020"), 0.3, 0.0, Color("ff3020"), 3.0), Vector3(x, 4.65, 0)))
	_left = _make_leaf(-1)
	_right = _make_leaf(1)
	var sign := MF.sign_board("RESTRICTED CELL\nLEVEL 4 BIOHAZARD\nKEYCARD ONLY", 3.0, 1.2, Color("8a1a14"), Color("e8d8b0"))
	sign.position = Vector3(0, 4.0, 0.3)
	add_child(sign)
	# card reader
	var reader := Node3D.new()
	reader.position = Vector3(_width / 2.0 + 1.2, 0, 0.8)
	add_child(reader)
	reader.add_child(MF.box(Vector3(0.12, 1.3, 0.12), m, Vector3(0, 0.65, 0)))
	reader.add_child(MF.box(Vector3(0.3, 0.45, 0.15), MF.mat(Color("2a2a26"), 0.6, 0.4), Vector3(0, 1.45, 0)))
	_reader_lamp = MF.sphere(0.04, MF.mat(Color("ff2020"), 0.3, 0.0, Color("ff2020"), 4.0), Vector3(0, 1.6, 0.09))
	reader.add_child(_reader_lamp)
	var rb := StaticBody3D.new()
	var rcs := CollisionShape3D.new()
	var rbs := BoxShape3D.new()
	rbs.size = Vector3(0.4, 1.8, 0.3)
	rcs.shape = rbs
	rcs.position.y = 0.9
	rb.add_child(rcs)
	reader.add_child(rb)
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(_width, 4.0, 0.4)
	cs.shape = bs
	cs.position.y = 2.0
	_body.add_child(cs)
	add_child(_body)

func _make_leaf(side: int) -> Node3D:
	var leaf := Node3D.new()
	leaf.position = Vector3(side * _width / 4.0, 0, 0)
	add_child(leaf)
	var w := _width / 2.0
	leaf.add_child(MF.box(Vector3(w, 0.12, 0.12), MF.metal(), Vector3(0, 3.8, 0)))
	leaf.add_child(MF.box(Vector3(w, 0.12, 0.12), MF.metal(), Vector3(0, 0.2, 0)))
	leaf.add_child(MF.box(Vector3(0.12, 3.7, 0.12), MF.metal(), Vector3(-w / 2.0, 2.0, 0)))
	leaf.add_child(MF.box(Vector3(0.12, 3.7, 0.12), MF.metal(), Vector3(w / 2.0, 2.0, 0)))
	var mesh := MF.box(Vector3(w, 3.6, 0.02), MF.chainlink(), Vector3(0, 2.0, 0), false)
	(mesh.mesh as BoxMesh).size = Vector3(w, 3.6, 0.02)
	var cm: StandardMaterial3D = MF.chainlink().duplicate()
	cm.uv1_scale = Vector3(w * 3.0, 3.6 * 3.0, 1)
	cm.uv1_triplanar = false
	mesh.material_override = cm
	leaf.add_child(mesh)
	var stripe := MF.box(Vector3(w, 0.3, 0.05), MF.hazard(), Vector3(0, 2.0, 0.05))
	leaf.add_child(stripe)
	return leaf

func _process(_d: float) -> void:
	var c := Color("40ff60") if Game.stats["restricted"] else Color("ff2020")
	(_reader_lamp.material_override as StandardMaterial3D).emission = c

func interact_prompt(_player) -> String:
	if opened:
		return ""
	if Game.stats["restricted"]:
		return "[E] Swipe keycard"
	return "[color=#c06040]RESTRICTED - North Gate Keycard required (terminal)[/color]"

func interact_hold_time(_player) -> float:
	return 0.0

func interact(_player) -> void:
	if opened:
		return
	if not Game.stats["restricted"]:
		Sfx.play("deny", -2.0, 0.0)
		return
	open_gate()

func open_gate(silent := false) -> void:
	opened = true
	_body.collision_layer = 0
	_body.queue_free()  # also drops it from the navmesh source on the next re-bake
	if not silent:
		Sfx.play("beep", -2.0, 0.0)
		Sfx.play_at("gate", global_position + Vector3(0, 2, 0), 2.0, 0.0)
		Game.say("The north gate grinds open. The air smells different here.", Color("a0ff90"))
		Sfx.play("heartbeat", -2.0, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_left, "position:x", -_width * 0.75, 0.1 if silent else 3.0)
	tw.tween_property(_right, "position:x", _width * 0.75, 0.1 if silent else 3.0)
