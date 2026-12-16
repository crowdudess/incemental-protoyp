class_name Conveyor
extends Node3D
## Automatic Feeder: a belt of stitched hide on rusted rollers, from the storage bin to the
## grinder intake. It runs on plasma blood from the tanks (Game.FEED_COST liters per item
## carried) and stops dead when the tanks run dry.
## Items visibly ride the belt; an optical sorter arch appears with Automatic Sorting.

var grinder: Grinder
var storage: StorageBin
var start := Vector3.ZERO
var end := Vector3.ZERO
var _riders: Array = []          # [{id, node, t}]
var _spawn_t := 0.0
var _belt_mat: StandardMaterial3D
var _built := false
var _sorter: Node3D
var _scan: SpotLight3D
var _rollers: Array = []
var dry := false                 # true while the belt has no plasma to run on

func setup(g: Grinder, s: StorageBin, a: Vector3, b: Vector3) -> void:
	grinder = g
	storage = s
	start = a
	end = b
	Game.stats_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if Game.stats["auto_feed"] and not _built:
		_build()
	if _built and Game.stats["sorting"] > 0 and _sorter == null:
		_build_sorter()

func _build() -> void:
	_built = true
	var dir := end - start
	var length := Vector2(dir.x, dir.z).length()
	var mid := (start + end) / 2.0
	var root := Node3D.new()
	add_child(root)
	root.look_at_from_position(mid, Vector3(end.x, mid.y, end.z), Vector3.UP)
	var pitch := atan2(end.y - start.y, length)
	var belt_root := Node3D.new()
	belt_root.rotation.x = pitch
	root.add_child(belt_root)
	# the belt: stretched, stitched hide
	_belt_mat = StandardMaterial3D.new()
	_belt_mat.albedo_texture = MF.noise_tex("hidebelt", 5, 0.25, [Color("7a2a24"), Color("b8706a"), Color("8a3a30"), Color("4a1210")], 64, 3)
	_belt_mat.uv1_scale = Vector3(1, length * 1.5, 1)
	_belt_mat.roughness = 0.35
	_belt_mat.clearcoat_enabled = true
	_belt_mat.clearcoat = 0.6
	belt_root.add_child(MF.box(Vector3(0.9, 0.08, length), _belt_mat))
	var stitch := MF.mat(Color("140c0a"), 0.9)
	for i in int(length / 0.4):
		belt_root.add_child(MF.box(Vector3(0.7, 0.01, 0.025), stitch, Vector3(0, 0.045, -length / 2.0 + 0.2 + i * 0.4), false))
	# rusted side rails with flesh bulging out between the bolts
	var corroded := MF.rust()
	for sx in [-0.48, 0.48]:
		belt_root.add_child(MF.box(Vector3(0.08, 0.2, length), corroded, Vector3(sx, 0.05, 0)))
		for i in int(length / 0.9):
			var lump := MF.lumpy(0.07, 0.06, 500 + i + int(sx * 10), MF.wet(Color("7a2a24"), 0.2), 0.5)
			lump.position = Vector3(sx * 1.08, 0.05, -length / 2.0 + 0.45 + i * 0.9)
			belt_root.add_child(lump)
	# rollers at each end and under the middle
	for z in [-length / 2.0, 0.0, length / 2.0]:
		var r := MF.cyl(0.1, 0.1, 1.0, corroded, Vector3(0, -0.06, z), 10)
		r.rotation.z = PI / 2
		belt_root.add_child(r)
		_rollers.append(r)
	for i in int(length / 1.5) + 1:
		var z := -length / 2.0 + i * 1.5
		var h := lerpf(start.y, end.y, float(i * 1.5) / length)
		var leg := MF.box(Vector3(0.1, h, 0.1), corroded, Vector3(0, -h / 2.0, z))
		belt_root.add_child(leg)
	root.scale = Vector3(1, 1, 0.01)
	create_tween().tween_property(root, "scale", Vector3.ONE, 1.5)
	Game.say("Automatic feeder online. It runs on plasma blood from the tanks.", Color("a0d080"))

func _build_sorter() -> void:
	_sorter = Node3D.new()
	var p := start.lerp(end, 0.4)
	add_child(_sorter)
	_sorter.look_at_from_position(p, Vector3(end.x, p.y, end.z), Vector3.UP)
	var m := MF.metal()
	_sorter.add_child(MF.box(Vector3(0.15, 1.4, 0.3), m, Vector3(-0.65, 0.4, 0)))
	_sorter.add_child(MF.box(Vector3(0.15, 1.4, 0.3), m, Vector3(0.65, 0.4, 0)))
	_sorter.add_child(MF.box(Vector3(1.45, 0.3, 0.4), MF.green_metal(), Vector3(0, 1.1, 0)))
	var lbl := MF.label("OPTICAL SORTER", 40, Color("90d0ff"))
	lbl.position = Vector3(0, 1.1, 0.21)
	_sorter.add_child(lbl)
	_scan = SpotLight3D.new()
	_scan.light_color = Color("60b0ff")
	_scan.light_energy = 3.0
	_scan.spot_range = 2.0
	_scan.spot_angle = 20.0
	_scan.position = Vector3(0, 0.95, 0)
	_scan.rotation.x = -PI / 2
	_sorter.add_child(_scan)

func _process(delta: float) -> void:
	if not _built or Game.paused_world:
		return
	dry = not Game.stats["feeder_line"] or float(Game.state["plasma"]) < Game.FEED_COST
	var on := Game.power_on and not dry
	var spd: float = Game.stats["conveyor_speed"] * (1.0 if on else 0.0)
	_belt_mat.uv1_offset.y -= delta * spd * 0.5
	for r in _rollers:
		r.rotation.x -= delta * spd * 4.0
	if _scan:
		_scan.rotation.z = sin(Time.get_ticks_msec() * 0.004) * 0.5
		_scan.visible = on
	_spawn_t += delta * spd
	var in_flight := _riders.size()
	if _spawn_t >= 1.0:
		_spawn_t = 0.0
		if not Game.state["storage"].is_empty() and grinder.space_left() > in_flight and Game.take_plasma(Game.FEED_COST) > 0.0:
			var tanks := get_tree().get_first_node_in_group("plasma_tanks")
			if tanks:
				tanks.pulse(0.4)
			var id: String = storage.take(1)[0]
			var n := MF.item_mesh(id)
			add_child(n)
			n.global_position = start + Vector3(0, 0.15, 0)
			_riders.append({"id": id, "node": n, "t": 0.0})
	var length := start.distance_to(end)
	var done: Array = []
	for r in _riders:
		r["t"] += delta * spd * 1.4 / length
		r["node"].global_position = start.lerp(end, minf(1.0, r["t"])) + Vector3(0, 0.15, 0)
		if r["t"] >= 1.0:
			done.append(r)
	for r in done:
		_riders.erase(r)
		r["node"].queue_free()
		if grinder.add_items([r["id"]], end + Vector3(0, 0.3, 0)) == 0:
			Game.state["storage"].push_front(r["id"])
