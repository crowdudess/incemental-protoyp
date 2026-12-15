extends Node3D
## Site 9 - THE PIT. An underground medical-waste dump. You were thrown down the disposal
## chute with the rest of the garbage and survived. Everything you need is on the steel
## platform in the middle; the rest is a cavern of junk you can walk on.
## One continuous zone: the landing mound under the chute, the junk dunes with waste piles,
## the central processing platform, and the Restricted Cell behind the north wall.

const CAVE_X := 62.0
const CAVE_Z_MIN := -98.0
const CAVE_Z_MAX := 58.0
const CEILING := 32.0
const RESTRICT_Z := -48.0
const PLATFORM := Rect2(-20, -9, 36, 35)     # x, z, w, d  (top surface at y = 0)
const MARGIN_Y := -1.6                        # junk level right around the platform
const CHUTE := Vector3(0, 0, 41)              # chute centre (x, z)
const CATWALK_HALF := 2.0
const GRID := 1.0                             # terrain cell size (m)

var grinder: Grinder
var storage: StorageBin
var generator: GeneratorShed
var subject: TestSubject
var gate: NorthGate
var conveyor: Conveyor
var player: Player
var ui: Node
var events: EventDirector
var obstacles: Array = []        # [[center, radius]] used for placement checks
var worker_spawn := Vector3(-5, 0, 17)
var sorting_table_pos := Vector3(9, 0, 10)
var package_point := Vector3(3, 0, 20)

var _expansion_piles: Array = []
var _floods: Array = []
var _flicker_lights: Array = []
var _drips: GPUParticles3D
var _env: Environment
var _save_t := 0.0
var _rumble_t := 40.0
var _surge := 0.0
var rng := RandomNumberGenerator.new()
var nav: NavigationRegion3D
var _nav_dirty := false
var _nav_t := 0.0
var _noise := FastNoiseLite.new()
var _hx := 0
var _hz := 0
var _heights := PackedFloat32Array()
var _chute_light: SpotLight3D

func _ready() -> void:
	rng.seed = 909
	Game.power_on = true
	Game.loot_boost = 1.0
	_setup_input()
	_build_environment()
	_build_terrain()
	_build_cave()
	_build_chute()
	_build_platform()
	_build_processing_area()
	_build_starting_area()
	_build_restricted_area()
	_build_piles()
	_build_lighting()
	_build_big_props()
	_build_junk_field()
	_build_particles()
	_build_navigation()
	# player & UI
	ui = preload("res://scripts/ui/ui.gd").new()
	ui.world = self
	add_child(ui)
	player = Player.new()
	player.ui = ui
	add_child(player)
	if Game.state.get("intro_done", false):
		player.global_position = Vector3(0, 0.2, 15)
	else:
		# the intro: you start inside the chute and fall into the pit
		player.global_position = Vector3(CHUTE.x, CEILING - 4.0, CHUTE.z)
		player.rotation.y = 0.0
	ui.player = player
	var wm := WorkerManager.new()
	wm.name = "Workers"
	wm.world = self
	add_child(wm)
	events = EventDirector.new()
	events.world = self
	add_child(events)
	Game.stats_changed.connect(_on_stats)
	Game.upgrade_bought.connect(_on_upgrade)
	_on_stats()
	if Game.stats["restricted"] and Game.state.get("gate_open", false):
		gate.open_gate(true)
		Game.state["gate_open"] = false  # re-flagged next frame so the navmesh re-bakes
	if Game.state.get("intro_done", false):
		Game.say("SITE 9 - THE PIT. Search the junk, feed the grinder, find the cure.", Color("d8c890"))

## Called by the UI once the player hits the ground at the end of the intro fall.
func intro_landed() -> void:
	Game.state["intro_done"] = true
	Sfx.play("drop", 6.0, 0.0)
	Sfx.play("clank", 0.0, 0.1)
	player.shake(1.0)
	Game.say("You survived the fall. Nobody is coming down here for you.", Color("d8c890"))
	Game.say("Get to the platform in the middle. Hold [E] on a junk pile to dig.", Color("a09a80"))

func _setup_input() -> void:
	var binds := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E],
		"inventory": [KEY_TAB, KEY_I], "flashlight": [KEY_F], "pause": [KEY_ESCAPE, KEY_P],
	}
	for action in binds:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in binds[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	if not InputMap.has_action("click"):
		InputMap.add_action("click")
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("click", mb)
	# left mouse also interacts
	var mi := InputEventMouseButton.new()
	mi.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("interact", mi)

# ---------------- environment ----------------
func _build_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color("040504")
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("2a3228")
	_env.ambient_light_energy = 0.35
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.2
	_env.fog_enabled = true
	_env.fog_light_color = Color("0e110e")
	_env.fog_density = 0.03
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.03
	_env.volumetric_fog_albedo = Color("9aa498")
	_env.volumetric_fog_emission = Color("050605")
	_env.volumetric_fog_length = 64.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.8
	_env.glow_bloom = 0.1
	_env.ssao_enabled = true
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.75
	_env.adjustment_contrast = 1.1
	we.environment = _env
	add_child(we)

# ---------------- terrain: dunes of compacted junk ----------------
func _platform_dist(x: float, z: float) -> float:
	var dx := maxf(maxf(PLATFORM.position.x - x, x - PLATFORM.end.x), 0.0)
	var dz := maxf(maxf(PLATFORM.position.y - z, z - PLATFORM.end.y), 0.0)
	return Vector2(dx, dz).length()

func _raw_height(x: float, z: float) -> float:
	var h := MARGIN_Y + 0.4 + _noise.get_noise_2d(x, z) * 3.2 + _noise.get_noise_2d(x * 3.1 + 100, z * 3.1) * 0.6
	# junk slopes up toward the cave walls
	var edge := minf(minf(CAVE_X - absf(x), z - CAVE_Z_MIN), CAVE_Z_MAX - z)
	h += clampf((18.0 - edge) / 18.0, 0.0, 1.0) * 7.0
	# the landing mound under the chute
	var cd := Vector2(x - CHUTE.x, z - CHUTE.z).length()
	h += maxf(0.0, 1.0 - cd / 11.0) * 4.5
	# a cleared apron around the platform so the ramps land
	var pd := _platform_dist(x, z)
	h = lerpf(MARGIN_Y, h, smoothstep(5.0, 14.0, pd))
	# under the catwalk and at the restricted landing
	if absf(x) < CATWALK_HALF + 3.0 and z < PLATFORM.position.y and z > -56.0:
		h = minf(h, -2.6)
	var rl := Vector2(x, z + 64.0).length()
	h = lerpf(MARGIN_Y, h, smoothstep(5.0, 11.0, rl)) if z < -54.0 and absf(x) < 14.0 else h
	return h

func height_at(x: float, z: float) -> float:
	var fx := clampf((x + CAVE_X) / GRID, 0.0, _hx - 1.001)
	var fz := clampf((z - CAVE_Z_MIN) / GRID, 0.0, _hz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := _heights[iz * _hx + ix]
	var b := _heights[iz * _hx + ix + 1]
	var c := _heights[(iz + 1) * _hx + ix]
	var d := _heights[(iz + 1) * _hx + ix + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

func _build_terrain() -> void:
	_noise.seed = 77
	_noise.frequency = 0.035
	_noise.fractal_octaves = 4
	_hx = int(CAVE_X * 2.0 / GRID) + 1
	_hz = int((CAVE_Z_MAX - CAVE_Z_MIN) / GRID) + 1
	_heights.resize(_hx * _hz)
	for iz in _hz:
		for ix in _hx:
			_heights[iz * _hx + ix] = _raw_height(-CAVE_X + ix * GRID, CAVE_Z_MIN + iz * GRID)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for iz in _hz - 1:
		for ix in _hx - 1:
			var x0 := -CAVE_X + ix * GRID
			var z0 := CAVE_Z_MIN + iz * GRID
			var p00 := Vector3(x0, _heights[iz * _hx + ix], z0)
			var p10 := Vector3(x0 + GRID, _heights[iz * _hx + ix + 1], z0)
			var p01 := Vector3(x0, _heights[(iz + 1) * _hx + ix], z0 + GRID)
			var p11 := Vector3(x0 + GRID, _heights[(iz + 1) * _hx + ix + 1], z0 + GRID)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
				faces.append(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MF.terrain()
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

# ---------------- the cavern ----------------
func _wall(size: Vector3, pos: Vector3, m: Material) -> void:
	add_child(MF.box(size, m, pos))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	add_child(body)

func _build_cave() -> void:
	var rock := MF.rock()
	var h := CEILING + 14.0
	var mid_y := CEILING / 2.0 - 2.0
	var zc := (CAVE_Z_MAX + CAVE_Z_MIN) / 2.0
	var zl := CAVE_Z_MAX - CAVE_Z_MIN
	_wall(Vector3(2, h, zl + 4), Vector3(-CAVE_X - 1, mid_y, zc), rock)
	_wall(Vector3(2, h, zl + 4), Vector3(CAVE_X + 1, mid_y, zc), rock)
	_wall(Vector3(CAVE_X * 2 + 4, h, 2), Vector3(0, mid_y, CAVE_Z_MAX + 1), rock)
	_wall(Vector3(CAVE_X * 2 + 4, h, 2), Vector3(0, mid_y, CAVE_Z_MIN - 1), rock)
	# ceiling (concrete) with steel beams and pipes
	_wall(Vector3(CAVE_X * 2 + 4, 2, zl + 4), Vector3(0, CEILING + 1, zc), MF.concrete())
	var steel := MF.rust()
	for z in range(int(CAVE_Z_MIN) + 6, int(CAVE_Z_MAX), 12):
		add_child(MF.box(Vector3(CAVE_X * 2, 0.8, 0.5), steel, Vector3(0, CEILING - 0.4, z)))
	for x in [-30.0, -10.0, 10.0, 30.0]:
		var pipe := MF.cyl(0.4, 0.4, zl, MF.metal(), Vector3(x, CEILING - 1.4, zc), 8)
		pipe.rotation.x = PI / 2
		add_child(pipe)
	# craggy rock along the wall bases
	for i in 70:
		var side := i % 4
		var t := rng.randf()
		var p := Vector3.ZERO
		match side:
			0: p = Vector3(-CAVE_X, 0, lerpf(CAVE_Z_MIN, CAVE_Z_MAX, t))
			1: p = Vector3(CAVE_X, 0, lerpf(CAVE_Z_MIN, CAVE_Z_MAX, t))
			2: p = Vector3(lerpf(-CAVE_X, CAVE_X, t), 0, CAVE_Z_MAX)
			_: p = Vector3(lerpf(-CAVE_X, CAVE_X, t), 0, CAVE_Z_MIN)
		var r := MF.lumpy(rng.randf_range(4, 9), rng.randf_range(6, 16), i, rock, 0.5)
		r.position = p + Vector3(0, height_at(clampf(p.x, -CAVE_X, CAVE_X), clampf(p.z, CAVE_Z_MIN, CAVE_Z_MAX)) - 1.0, 0)
		add_child(r)
	# concrete support pillars rising out of the junk
	for p in [Vector3(-36, 0, 24), Vector3(36, 0, 24), Vector3(-36, 0, -26), Vector3(36, 0, -26),
			Vector3(-30, 0, -76), Vector3(30, 0, -76), Vector3(0, 0, -30), Vector3(-24, 0, 46), Vector3(24, 0, 46)]:
		var base := height_at(p.x, p.z) - 2.0
		var len := CEILING - base
		_wall(Vector3(2.2, len, 2.2), Vector3(p.x, base + len / 2.0, p.z), MF.concrete())
		add_child(MF.box(Vector3(2.3, 0.4, 2.3), MF.hazard(), Vector3(p.x, height_at(p.x, p.z) + 1.4, p.z)))
		obstacles.append([p, 1.8])

# ---------------- the chute you were thrown down ----------------
func _build_chute() -> void:
	var c := Vector3(CHUTE.x, 0, CHUTE.z)
	var bottom := 19.0
	var top := CEILING
	var hgt := top - bottom
	var w := 6.0
	var rust := MF.rust()
	for s in [[Vector3(w, hgt, 0.4), Vector3(0, 0, w / 2.0)], [Vector3(w, hgt, 0.4), Vector3(0, 0, -w / 2.0)],
			[Vector3(0.4, hgt, w), Vector3(w / 2.0, 0, 0)], [Vector3(0.4, hgt, w), Vector3(-w / 2.0, 0, 0)]]:
		_wall(s[0], c + s[1] + Vector3(0, bottom + hgt / 2.0, 0), rust)
	# flared mouth
	add_child(MF.box(Vector3(w + 1.2, 0.6, w + 1.2), MF.hazard(), c + Vector3(0, bottom, 0)))
	var lbl := MF.label("DISPOSAL CHUTE 9\nNO RETURN", 160, Color("b0a070"))
	lbl.position = c + Vector3(0, bottom - 1.2, w / 2.0 + 0.7)
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(lbl)
	# cold light from far above, falling down the shaft into the fog
	_chute_light = SpotLight3D.new()
	_chute_light.light_color = Color("a8c0e0")
	_chute_light.light_energy = 10.0
	_chute_light.spot_range = 45.0
	_chute_light.spot_angle = 16.0
	_chute_light.shadow_enabled = true
	_chute_light.light_volumetric_fog_energy = 3.0
	_chute_light.position = c + Vector3(0, top - 0.5, 0)
	_chute_light.rotation.x = -PI / 2
	add_child(_chute_light)
	obstacles.append([c, 6.0])

# ---------------- the central platform ----------------
func _build_platform() -> void:
	var r := PLATFORM
	var center := Vector3(r.position.x + r.size.x / 2.0, -3.0, r.position.y + r.size.y / 2.0)
	_wall(Vector3(r.size.x, 6.0, r.size.y), center, MF.concrete())
	# steel deck plates & hazard edging
	add_child(MF.box(Vector3(r.size.x - 0.4, 0.04, r.size.y - 0.4), MF.metal(), Vector3(center.x, 0.02, center.z)))
	for e in [[Vector3(r.size.x, 0.06, 0.4), Vector3(center.x, 0.03, r.position.y + 0.2)], [Vector3(r.size.x, 0.06, 0.4), Vector3(center.x, 0.03, r.end.y - 0.2)],
			[Vector3(0.4, 0.06, r.size.y), Vector3(r.position.x + 0.2, 0.03, center.z)], [Vector3(0.4, 0.06, r.size.y), Vector3(r.end.x - 0.2, 0.03, center.z)]]:
		add_child(MF.box(e[0], MF.hazard(), e[1]))
	var label := MF.label("PROCESSING PLATFORM", 220, Color("6a6040"))
	label.rotation.x = -PI / 2
	label.position = Vector3(center.x, 0.06, r.end.y - 3.0)
	add_child(label)
	# exits: ramps south/east/west, catwalk north
	var exits := [[Vector3(0, 0, r.end.y), Vector3(0, 0, 1)], [Vector3(r.end.x, 0, 8), Vector3(1, 0, 0)], [Vector3(r.position.x, 0, 4), Vector3(-1, 0, 0)]]
	for e in exits:
		_ramp(e[0], e[1], 7.0, -MARGIN_Y + 0.05, 4.0)
	# railings with gaps at the exits
	_railing(Vector3(r.position.x, 0, r.position.y), Vector3(-CATWALK_HALF, 0, r.position.y))
	_railing(Vector3(CATWALK_HALF, 0, r.position.y), Vector3(r.end.x, 0, r.position.y))
	_railing(Vector3(r.position.x, 0, r.end.y), Vector3(-2.2, 0, r.end.y))
	_railing(Vector3(2.2, 0, r.end.y), Vector3(r.end.x, 0, r.end.y))
	_railing(Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, 5.8))
	_railing(Vector3(r.end.x, 0, 10.2), Vector3(r.end.x, 0, r.end.y))
	_railing(Vector3(r.position.x, 0, r.position.y), Vector3(r.position.x, 0, 1.8))
	_railing(Vector3(r.position.x, 0, 6.2), Vector3(r.position.x, 0, r.end.y))
	# support legs going down into the junk
	for x in [r.position.x + 1, r.end.x - 1]:
		for z in [r.position.y + 1, r.end.y - 1]:
			add_child(MF.box(Vector3(1.2, 8, 1.2), MF.rust(), Vector3(x, -4, z)))

func _ramp(top: Vector3, dir: Vector3, length: float, drop: float, width: float) -> void:
	var root := Node3D.new()
	root.position = top
	root.rotation.y = atan2(dir.x, dir.z)
	add_child(root)
	var a := atan2(drop, length)
	var l := sqrt(length * length + drop * drop)
	var piv := Node3D.new()
	piv.rotation.x = a
	root.add_child(piv)
	var t := 0.3
	var size := Vector3(width, t, l)
	var pos := Vector3(0, -t / 2.0, l / 2.0)
	piv.add_child(MF.box(size, MF.metal(), pos))
	for sx in [-width / 2.0, width / 2.0]:
		piv.add_child(MF.box(Vector3(0.12, 0.25, l), MF.hazard(), Vector3(sx, 0.05, l / 2.0)))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	piv.add_child(body)

func _railing(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.2:
		return
	var mid := (a + b) / 2.0
	var yaw := atan2(d.x, d.z)
	var rail := Node3D.new()
	rail.position = mid
	rail.rotation.y = yaw
	add_child(rail)
	var m := MF.mat(Color("8a7a2a"), 0.6, 0.5)
	rail.add_child(MF.box(Vector3(0.06, 0.06, len), m, Vector3(0, 1.05, 0)))
	rail.add_child(MF.box(Vector3(0.04, 0.04, len), m, Vector3(0, 0.55, 0)))
	for i in int(len / 2.0) + 1:
		rail.add_child(MF.box(Vector3(0.06, 1.05, 0.06), m, Vector3(0, 0.52, -len / 2.0 + i * minf(2.0, len))))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.15, 1.1, len)
	cs.shape = bs
	cs.position.y = 0.55
	body.add_child(cs)
	rail.add_child(body)

func _build_processing_area() -> void:
	grinder = Grinder.new()
	add_child(grinder)
	add_obstacle(Vector3(0, 0, -1), 4.2)
	storage = StorageBin.new()
	storage.position = Vector3(7, 0, 5)
	add_child(storage)
	add_obstacle(storage.position, 1.8)
	conveyor = Conveyor.new()
	add_child(conveyor)
	conveyor.setup(grinder, storage, Vector3(5.6, 1.3, 4.3), Vector3(1.0, 1.9, 2.2))
	generator = GeneratorShed.new()
	generator.position = Vector3(-13, 0, -1)
	add_child(generator)
	add_obstacle(generator.position + Vector3(0, 0, -1.5), 3.0)
	# sorting table (sorter workers stand here)
	var table := Node3D.new()
	table.position = sorting_table_pos
	table.add_child(MF.box(Vector3(2.4, 0.08, 1.0), MF.metal(), Vector3(0, 0.95, 0)))
	for xx in [-1.1, 1.1]:
		for zz in [-0.4, 0.4]:
			table.add_child(MF.box(Vector3(0.08, 0.95, 0.08), MF.rust(), Vector3(xx, 0.47, zz)))
	for i in 7:
		var item := MF.item_mesh(["gauze", "pillbottle", "syringe", "meds", "ivbag", "gloves", "tubing"][i])
		item.position = Vector3(-0.9 + i * 0.3, 1.05, randf_range(-0.3, 0.3))
		table.add_child(item)
	var tl := MF.label("SORTING", 60)
	tl.position = Vector3(0, 1.8, 0)
	tl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	table.add_child(tl)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("c8d8c0")
	lamp.light_energy = 1.0
	lamp.omni_range = 4.0
	lamp.position.y = 2.4
	table.add_child(lamp)
	_flicker_lights.append(lamp)
	add_child(table)
	add_obstacle(sorting_table_pos, 1.3)
	# warning signs around the processing area
	var signs := [
		["DANGER\nMOVING MACHINERY", Vector3(-4.5, 0, 5.5), 0.3],
		["BIOHAZARD\nWASTE PROCESSING", Vector3(5, 0, -6), PI],
		["NO SMOKING\nOXYGEN IN USE", Vector3(-7, 0, -4), PI / 2],
	]
	for s in signs:
		var post := MF.box(Vector3(0.08, 1.6, 0.08), MF.metal(), s[1] + Vector3(0, 0.8, 0))
		add_child(post)
		var b := MF.sign_board(s[0], 1.3, 0.7)
		b.position = s[1] + Vector3(0, 1.8, 0)
		b.rotation.y = s[2]
		add_child(b)

func _build_starting_area() -> void:
	# maintenance office on the platform
	var tr := Node3D.new()
	tr.position = Vector3(-12, 0, 13)
	tr.rotation.y = 0.0
	tr.add_child(MF.box(Vector3(7, 2.8, 3), MF.mat(Color("8a8a78"), 0.8, 0.2), Vector3(0, 1.6, 0)))
	tr.add_child(MF.box(Vector3(7.2, 0.15, 3.2), MF.metal(), Vector3(0, 3.05, 0)))
	tr.add_child(MF.box(Vector3(1.0, 2.0, 0.05), MF.mat(Color("3a3a32")), Vector3(1.5, 1.2, 1.53)))
	tr.add_child(MF.box(Vector3(1.6, 0.8, 0.05), MF.mat(Color("c8c090"), 0.2, 0.0, Color("c8b070"), 0.8), Vector3(-1.5, 1.8, 1.53)))
	var tl := MF.label("MAINTENANCE", 70)
	tl.position = Vector3(0, 2.7, 1.55)
	tr.add_child(tl)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(7, 3.1, 3)
	cs.shape = bs
	cs.position.y = 1.55
	body.add_child(cs)
	tr.add_child(body)
	var porch := OmniLight3D.new()
	porch.light_color = Color("e8c890")
	porch.light_energy = 1.5
	porch.omni_range = 7.0
	porch.position = Vector3(1.5, 2.6, 2.2)
	porch.set_meta("base", 1.5)
	tr.add_child(porch)
	_flicker_lights.append(porch)
	add_child(tr)
	obstacles.append([tr.position, 3.8])
	subject = TestSubject.new()
	subject.position = Vector3(-14, 0, 21)
	add_child(subject)
	obstacles.append([subject.position, 2.8])
	var term := UpgradeTerminal.new()
	term.position = Vector3(-4.5, 0, 9)
	term.rotation.y = 0.5
	add_child(term)
	obstacles.append([term.position, 0.8])
	for i in 6:
		var id: String = ["gauze", "pillbottle", "syringe", "meds", "gloves", "ivbag"][i]
		LooseItem.spawn(self, id, Vector3(rng.randf_range(-3, 3), 0.4, rng.randf_range(11, 13)))

func _spawn_pile(pos: Vector3, radius: float, tier: int) -> GarbagePile:
	var p := GarbagePile.new()
	p.radius = radius
	p.tier = tier
	if tier == 1:
		p.label_name = "Restricted Waste"
	p.position = Vector3(pos.x, height_at(pos.x, pos.z) - 0.3, pos.z)
	add_child(p)
	add_obstacle(pos, radius * 0.9)
	return p

func _too_close(pos: Vector3, min_d: float) -> bool:
	for o in obstacles:
		if Vector2(o[0].x - pos.x, o[0].z - pos.z).length() < o[1] + min_d:
			return true
	return false

func _in_open(p: Vector3, pad := 0.0) -> bool:
	if absf(p.x) > CAVE_X - 8.0 - pad or p.z > CAVE_Z_MAX - 8.0 - pad or p.z < RESTRICT_Z + 4.0 + pad:
		return false
	if _platform_dist(p.x, p.z) < 6.0 + pad:
		return false
	if absf(p.x) < CATWALK_HALF + 4.0 and p.z < PLATFORM.position.y:
		return false
	return true

func _build_piles() -> void:
	var placed := 0
	var tries := 0
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	while placed < 16 and tries < 800:
		tries += 1
		var pos := Vector3(r.randf_range(-52, 52), 0, r.randf_range(RESTRICT_Z + 8, CAVE_Z_MAX - 10))
		if not _in_open(pos, 2.0) or _too_close(pos, 5.0):
			continue
		_spawn_pile(pos, r.randf_range(2.6, 4.6), 0)
		placed += 1
	tries = 0
	while _expansion_piles.size() < 12 and tries < 800:
		tries += 1
		var pos := Vector3(r.randf_range(-54, 54), 0, r.randf_range(RESTRICT_Z + 6, CAVE_Z_MAX - 9))
		if not _in_open(pos, 1.0) or _too_close(pos, 4.5):
			continue
		var marker := MF.sign_board("FUTURE\nEXPANSION", 1.2, 0.6, Color("5a5a4a"), Color("1a1a14"))
		marker.position = pos + Vector3(0, height_at(pos.x, pos.z) + 1.2, 0)
		add_child(marker)
		_expansion_piles.append({"pos": pos, "radius": r.randf_range(3.0, 4.8), "marker": marker, "active": false})
		obstacles.append([pos, 3.0])

func _build_restricted_area() -> void:
	# concrete wall across the cavern; the catwalk passes through the gate
	var wall_h := 16.0
	var half := 4.0
	var side_w := CAVE_X - half
	_wall(Vector3(side_w, wall_h, 1.2), Vector3(-(half + side_w / 2.0), wall_h / 2.0 - 6.0, RESTRICT_Z), MF.concrete())
	_wall(Vector3(side_w, wall_h, 1.2), Vector3(half + side_w / 2.0, wall_h / 2.0 - 6.0, RESTRICT_Z), MF.concrete())
	_wall(Vector3(half * 2.0, 6.0, 1.2), Vector3(0, -3.1, RESTRICT_Z), MF.concrete())          # under the catwalk
	_wall(Vector3(half * 2.0, 6.0, 1.2), Vector3(0, 7.0, RESTRICT_Z), MF.concrete())           # lintel
	for i in 5:
		var s := MF.sign_board("WARNING\nLEVEL 4 BIOHAZARD\nRESPIRATOR REQUIRED", 1.8, 1.0, Color("8a1a14"), Color("e8d8b0"))
		s.position = Vector3(-48 + i * 24, 3.5, RESTRICT_Z + 0.65)
		if absf(s.position.x) > 6.0:
			add_child(s)
	# catwalk from the platform to the gate and on into the cell
	var z0 := PLATFORM.position.y
	var z1 := -56.0
	var len := z0 - z1
	_wall(Vector3(CATWALK_HALF * 2.0, 0.3, len), Vector3(0, -0.15, (z0 + z1) / 2.0), MF.metal())
	_railing(Vector3(-CATWALK_HALF, 0, z0), Vector3(-CATWALK_HALF, 0, z1))
	_railing(Vector3(CATWALK_HALF, 0, z0), Vector3(CATWALK_HALF, 0, z1))
	for z in range(int(z1) + 2, int(z0), 6):
		add_child(MF.box(Vector3(0.3, 8, 0.3), MF.rust(), Vector3(-CATWALK_HALF + 0.2, -4.2, z)))
		add_child(MF.box(Vector3(0.3, 8, 0.3), MF.rust(), Vector3(CATWALK_HALF - 0.2, -4.2, z)))
	_ramp(Vector3(0, 0, z1), Vector3(0, 0, -1), 7.0, -MARGIN_Y + 0.05, CATWALK_HALF * 2.0)
	gate = NorthGate.new()
	gate.position = Vector3(0, 0, RESTRICT_Z + 0.8)
	add_child(gate)
	var r := RandomNumberGenerator.new()
	r.seed = 777
	var placed := 0
	var tries := 0
	while placed < 7 and tries < 500:
		tries += 1
		var pos := Vector3(r.randf_range(-50, 50), 0, r.randf_range(CAVE_Z_MIN + 10, RESTRICT_Z - 8))
		if absf(pos.x) < 9 and pos.z > -70:
			continue
		if _too_close(pos, 5.0):
			continue
		_spawn_pile(pos, r.randf_range(2.8, 4.2), 1)
		placed += 1
	# abandoned lab trailer
	var lab := Node3D.new()
	lab.position = Vector3(-30, height_at(-30, -70) - 0.3, -70)
	lab.rotation.y = 0.4
	lab.add_child(MF.box(Vector3(10, 3, 3.4), MF.mat(Color("c8c8c0"), 0.7, 0.2), Vector3(0, 1.9, 0)))
	lab.add_child(MF.box(Vector3(10.1, 0.4, 3.5), MF.mat(Color("2a6a8a"), 0.7), Vector3(0, 2.5, 0)))
	var ll := MF.label("HALVORSEN BIOMEDICAL - MOBILE LAB 3", 60, Color("1a2a3a"))
	ll.position = Vector3(0, 1.6, 1.72)
	lab.add_child(ll)
	var lb := StaticBody3D.new()
	var lcs := CollisionShape3D.new()
	var lbs := BoxShape3D.new()
	lbs.size = Vector3(10, 3.6, 3.4)
	lcs.shape = lbs
	lcs.position.y = 1.8
	lb.add_child(lcs)
	lab.add_child(lb)
	var flick := OmniLight3D.new()
	flick.light_color = Color("a0ffb0")
	flick.light_energy = 1.5
	flick.omni_range = 9.0
	flick.position = Vector3(2, 3.2, 2.5)
	lab.add_child(flick)
	_flicker_lights.append(flick)
	add_child(lab)
	add_obstacle(lab.position, 5.5)
	# grid marker N-4 - the survey's thermal anomaly (environmental storytelling)
	var stake := Node3D.new()
	stake.position = Vector3(22, height_at(22, -84), -84)
	stake.add_child(MF.box(Vector3(0.08, 1.4, 0.08), MF.mat(Color("a02020")), Vector3(0, 0.7, 0)))
	stake.add_child(MF.box(Vector3(0.5, 0.3, 0.02), MF.mat(Color("e0d0b0")), Vector3(0, 1.3, 0.05)))
	var sl := MF.label("N-4", 50, Color("a02020"), 0)
	sl.position = Vector3(0, 1.3, 0.07)
	stake.add_child(sl)
	add_child(stake)
	# red emergency lighting in the cell
	for p in [Vector3(-25, 0, -60), Vector3(25, 0, -60), Vector3(0, 0, -85), Vector3(-40, 0, -88), Vector3(40, 0, -88)]:
		_hanging_lamp(p, Color("ff3020"), 2.0, true)

# ---------------- lighting ----------------
func _hanging_lamp(p: Vector3, color: Color, energy: float, working: bool) -> void:
	var lamp_y := minf(CEILING - 3.0, height_at(p.x, p.z) + rng.randf_range(9.0, 14.0)) if absf(p.x) < CAVE_X else 10.0
	if _platform_dist(p.x, p.z) == 0.0:
		lamp_y = rng.randf_range(6.0, 8.0)
	var chain := MF.cyl(0.02, 0.02, CEILING - lamp_y, MF.mat(Color("3a3a36"), 0.6, 0.8), Vector3(p.x, (CEILING + lamp_y) / 2.0, p.z), 4)
	add_child(chain)
	add_child(MF.cyl(0.15, 0.45, 0.35, MF.mat(Color("2a3028"), 0.6, 0.5), Vector3(p.x, lamp_y + 0.15, p.z), 10))
	var bulb := MF.sphere(0.12, MF.mat(color, 0.3, 0.0, color, 3.0 if working else 0.0), Vector3(p.x, lamp_y - 0.05, p.z))
	add_child(bulb)
	if working:
		var l := OmniLight3D.new()
		l.light_color = color
		l.light_energy = energy
		l.omni_range = 16.0
		l.omni_attenuation = 1.4
		l.position = Vector3(p.x, lamp_y - 0.3, p.z)
		l.set_meta("base", energy)
		l.set_meta("bulb", bulb)
		l.set_meta("bad", rng.randf() < 0.35)   # some lamps are badly failing
		add_child(l)
		_flicker_lights.append(l)

func _build_lighting() -> void:
	# lamps over the platform
	for p in [Vector3(-14, 0, -4), Vector3(0, 0, -6), Vector3(10, 0, -4), Vector3(-8, 0, 6), Vector3(10, 0, 9),
			Vector3(-16, 0, 17), Vector3(0, 0, 18), Vector3(10, 0, 22)]:
		_hanging_lamp(p, Color("c8e0c8"), 2.2, true)
	# sparse lamps over the junk, many dead
	for x in range(-48, 49, 16):
		for z in range(-40, 56, 16):
			var p := Vector3(x + rng.randf_range(-4, 4), 0, z + rng.randf_range(-4, 4))
			if _platform_dist(p.x, p.z) < 4.0:
				continue
			_hanging_lamp(p, Color("b8d8b0") if rng.randf() < 0.8 else Color("e0b070"), 2.0, rng.randf() < 0.55)
	# floodlights restored by Industrial Lighting: big ceiling-hung spots
	var flood_spots := [Vector3(-20, 0, 30), Vector3(20, 0, 30), Vector3(-30, 0, 5), Vector3(30, 0, 5),
		Vector3(-25, 0, -25), Vector3(25, 0, -25), Vector3(0, 0, 45), Vector3(-45, 0, 40), Vector3(-20, 0, -72), Vector3(20, 0, -72)]
	for p in flood_spots:
		var fy := CEILING - 1.5
		add_child(MF.box(Vector3(1.6, 0.6, 1.0), MF.metal(), Vector3(p.x, fy, p.z)))
		var lens := MF.box(Vector3(1.4, 0.05, 0.8), MF.mat(Color("2a2a28"), 0.2), Vector3(p.x, fy - 0.33, p.z))
		add_child(lens)
		var spot := SpotLight3D.new()
		spot.light_color = Color("d8e0f0")
		spot.light_energy = 0.0
		spot.spot_range = 45.0
		spot.spot_angle = 35.0
		spot.light_volumetric_fog_energy = 1.5
		spot.position = Vector3(p.x, fy - 0.4, p.z)
		spot.rotation.x = -PI / 2
		add_child(spot)
		_floods.append({"light": spot, "lens": lens})

func _barrel(pos: Vector3, color: Color) -> void:
	var y := height_at(pos.x, pos.z)
	var b := MF.cyl(0.3, 0.3, 0.9, MF.mat(color, 0.7, 0.4), Vector3(pos.x, y + 0.4, pos.z), 12)
	add_child(b)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 0.9
	cs.shape = sh
	body.add_child(cs)
	body.position = b.position
	add_child(body)

# ---------------- props you can walk on ----------------
func _build_big_props() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 2024
	var entries: Array = []
	var shapes := {}
	var holder := Node3D.new()
	holder.name = "BigProps"
	add_child(holder)
	var count := 0
	for i in 2600:
		if count >= 520:
			break
		var p := Vector3(r.randf_range(-CAVE_X + 3, CAVE_X - 3), 0, r.randf_range(CAVE_Z_MIN + 3, CAVE_Z_MAX - 3))
		if absf(p.z - RESTRICT_Z) < 2.0 or _platform_dist(p.x, p.z) < 5.0:
			continue
		if absf(p.x) < CATWALK_HALF + 3.5 and p.z < PLATFORM.position.y and p.z > -64.0:
			continue
		if Vector2(p.x - CHUTE.x, p.z - CHUTE.z).length() < 5.0:
			continue
		if _too_close(p, 1.0):
			continue
		var kind := JunkKit.pick_big(r)
		var sz: Vector3 = JunkKit.BIG[kind]
		var y := height_at(p.x, p.z) - 0.25
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.18, 0.18)) * Basis(Vector3.FORWARD, r.randf_range(-0.18, 0.18))
		if kind in ["fridge", "cabinet", "vending", "server"] and r.randf() < 0.5:
			basis = basis * Basis(Vector3.FORWARD, PI / 2)  # toppled over
		var xf := Transform3D(basis, Vector3(p.x, y, p.z))
		_add_big(kind, xf, entries, shapes, holder, r)
		count += 1
		# stack something on top now and then
		if r.randf() < 0.22 and kind not in ["container", "car"]:
			var top := JunkKit.pick_big(r)
			if top in ["container", "car", "vending", "server"]:
				top = "tv"
			var top_y := (xf * Vector3(0, sz.y, 0)).y if absf(basis.y.y) > 0.9 else y + sz.x * 0.5
			var xf2 := Transform3D(Basis(Vector3.UP, r.randf() * TAU), Vector3(p.x + r.randf_range(-0.2, 0.2), top_y, p.z + r.randf_range(-0.2, 0.2)))
			_add_big(top, xf2, entries, shapes, holder, r)
		obstacles.append([p, maxf(sz.x, sz.z) * 0.5])
	var built := JunkKit.build(entries, true)
	for kind in built:
		var mmi: MultiMeshInstance3D = built[kind]["node"]
		mmi.visibility_range_end = 120.0
		holder.add_child(mmi)

func _add_big(kind: String, xf: Transform3D, entries: Array, shapes: Dictionary, holder: Node3D, r: RandomNumberGenerator) -> void:
	var sz: Vector3 = JunkKit.BIG[kind]
	var shade := r.randf_range(0.45, 0.9)
	entries.append([kind, xf, Color(shade, shade, shade)])
	if not shapes.has(kind):
		var bs := BoxShape3D.new()
		bs.size = sz
		shapes[kind] = bs
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shapes[kind]
	cs.position = Vector3(0, sz.y / 2.0, 0)
	body.add_child(cs)
	body.transform = xf
	holder.add_child(body)

## Thousands of small junk objects carpeting the dunes. The dunes themselves are the
## walkable surface, so you walk on top of the junk everywhere.
func _build_junk_field() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31337
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.04
	var entries: Array = []
	for i in 34000:
		var p := Vector3(r.randf_range(-CAVE_X + 1, CAVE_X - 1), 0, r.randf_range(CAVE_Z_MIN + 1, CAVE_Z_MAX - 1))
		if absf(p.z - RESTRICT_Z) < 1.5:
			continue
		var density := n.get_noise_2d(p.x, p.z) * 0.5 + 0.6
		if r.randf() > density * density * 1.6 + 0.1:
			continue
		if _platform_dist(p.x, p.z) < 0.6:
			continue
		var kind := JunkKit.pick_kind(r)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35))
		if kind in ["cylinder", "drum", "jug"] and r.randf() < 0.7:
			basis = basis * Basis(Vector3.FORWARD, PI / 2)
		var y := height_at(p.x, p.z) - 0.18
		if density > 0.75 and r.randf() < 0.3:
			y += r.randf_range(0.1, 0.3)
		var shade := r.randf_range(0.45, 0.9)
		entries.append([kind, Transform3D(basis.scaled(Vector3.ONE * r.randf_range(0.8, 1.2)), Vector3(p.x, y, p.z)), Color(shade, shade, shade)])
	var field := Node3D.new()
	field.name = "JunkField"
	add_child(field)
	var built := JunkKit.build(entries, false)
	for kind in built:
		var mmi: MultiMeshInstance3D = built[kind]["node"]
		mmi.visibility_range_end = 90.0
		field.add_child(mmi)
	# scattered loose finds to reward exploring
	for i in 18:
		var p := Vector3(r.randf_range(-50, 50), 0, r.randf_range(RESTRICT_Z + 6, CAVE_Z_MAX - 8))
		if not _in_open(p):
			continue
		LooseItem.spawn(self, Game.roll_loot(0, 1.5, false), Vector3(p.x, height_at(p.x, p.z) + 0.8, p.z))

func _build_particles() -> void:
	# water dripping from the ceiling and dust hanging in the air around the player
	_drips = GPUParticles3D.new()
	_drips.amount = 900
	_drips.lifetime = 2.5
	_drips.visibility_aabb = AABB(Vector3(-30, -40, -30), Vector3(60, 60, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(25, 0.5, 25)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 1.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, -9.8, 0)
	_drips.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.01, 0.18)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.6, 0.7, 0.7, 0.3)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qm.material = rm
	_drips.draw_pass_1 = qm
	add_child(_drips)
	var dust := GPUParticles3D.new()
	dust.name = "Dust"
	dust.amount = 400
	dust.lifetime = 12.0
	dust.visibility_aabb = AABB(Vector3(-20, -10, -20), Vector3(40, 20, 40))
	var dm := ParticleProcessMaterial.new()
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = Vector3(15, 5, 15)
	dm.gravity = Vector3(0, -0.02, 0)
	dm.initial_velocity_min = 0.0
	dm.initial_velocity_max = 0.15
	dm.spread = 180.0
	dust.process_material = dm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.02, 0.02)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.8, 0.8, 0.7, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = sm
	dust.draw_pass_1 = sq
	add_child(dust)

# ---------------- navigation ----------------
## Workers path along a navmesh baked at runtime from every static collider on layer 1.
func _build_navigation() -> void:
	add_to_group("navsource")
	nav = NavigationRegion3D.new()
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nm.geometry_source_group_name = &"navsource"
	nm.agent_radius = 0.6
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.3
	nm.cell_height = 0.25
	nm.filter_baking_aabb = AABB(Vector3(-64, -4, -100), Vector3(128, 18, 160))
	nav.navigation_mesh = nm
	add_child(nav)
	NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, 0.3)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, 0.25)
	nav.bake_finished.connect(func(): _nav_ready = true)
	nav.bake_navigation_mesh.call_deferred(true)

var _nav_ready := false

func nav_map() -> RID:
	return get_world_3d().navigation_map

func nav_ready() -> bool:
	return _nav_ready

## Request a re-bake (gate opened, new piles, event containers). Throttled.
func mark_nav_dirty() -> void:
	_nav_dirty = true

# ---------------- runtime ----------------
func add_obstacle(pos: Vector3, radius: float) -> void:
	obstacles.append([Vector3(pos.x, 0, pos.z), radius])
	if is_node_ready():
		mark_nav_dirty()

func random_open_point() -> Vector3:
	for i in 300:
		var p := Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(RESTRICT_Z + 6, CAVE_Z_MAX - 9))
		if _in_open(p, 1.0) and not _too_close(p, 2.5):
			p.y = height_at(p.x, p.z)
			return p
	return Vector3(30, height_at(30, 30), 30)

func pick_pile_for_worker(from: Vector3) -> GarbagePile:
	var cands: Array = []
	for p in get_tree().get_nodes_in_group("piles"):
		if p is SearchContainer or p.contents < 1.0:
			continue
		if p.tier == 1 and not (Game.stats["hazmat"] and gate.opened):
			continue
		cands.append([p.global_position.distance_to(from) + rng.randf() * 20.0, p])
	if cands.is_empty():
		return null
	cands.sort_custom(func(a, b): return a[0] < b[0])
	return cands[0][1]

## Ground height under a point, including platform, catwalk, props and piles (raycast).
func ground_y(p: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, -8, 0), 1)
	var hit := space.intersect_ray(q)
	return hit["position"].y if hit else height_at(p.x, p.z)

func _on_stats() -> void:
	var lights: int = Game.stats["lights"]
	for i in _floods.size():
		var on := i < lights
		_floods[i]["light"].light_energy = 6.0 if on else 0.0
		_floods[i]["lens"].material_override = MF.mat(Color("e0e8f0"), 0.2, 0.0, Color("e0e8ff"), 3.0) if on else MF.mat(Color("2a2a28"), 0.2)
		_floods[i]["on"] = on
	var want: int = Game.stats["extra_piles"]
	for i in _expansion_piles.size():
		var e: Dictionary = _expansion_piles[i]
		if i < want and not e["active"]:
			e["active"] = true
			e["marker"].queue_free()
			var p := _spawn_pile(e["pos"], e["radius"], 0)
			p.scale = Vector3(1, 0.01, 1)
			create_tween().tween_property(p, "scale", Vector3.ONE, 2.0)

func _on_upgrade(id: String, _lvl: int) -> void:
	if id == "keycard":
		Game.say("Keycard acquired. Swipe it at the north gate.", Color("a0ff90"))

func _process(delta: float) -> void:
	if player:
		_drips.global_position = player.global_position + Vector3(0, 12, 0)
		get_node("Dust").global_position = player.global_position
	if Game.paused_world:
		return
	if gate.opened and not Game.state["gate_open"]:
		Game.state["gate_open"] = true
		mark_nav_dirty()
	_nav_t -= delta
	if _nav_dirty and _nav_t <= 0.0 and _nav_ready and not nav.is_baking():
		_nav_dirty = false
		_nav_t = 5.0
		nav.bake_navigation_mesh(true)
	# flickering lamps; everything goes dark in an outage (except the chute's light from above)
	_surge = maxf(0.0, _surge - delta)
	for l in _flicker_lights:
		var base: float = l.get_meta("base", 1.6)
		var e: float
		if not Game.power_on:
			e = 0.0
		elif _surge > 0.0:
			e = base * (randf() * 1.4)
		elif l.get_meta("bad", false) and randf() < 0.08:
			e = randf() * 0.3 * base
		elif randf() < 0.012:
			e = randf() * 0.4 * base
		else:
			e = lerpf(l.light_energy, base, delta * 10.0)
		l.light_energy = e
		var bulb = l.get_meta("bulb") if l.has_meta("bulb") else null
		if bulb:
			(bulb.material_override as StandardMaterial3D).emission_energy_multiplier = e * 1.5
	for f in _floods:
		f["light"].light_energy = (6.0 if f.get("on", false) else 0.0) if Game.power_on else 0.0
	_chute_light.light_energy = 10.0 + sin(Time.get_ticks_msec() * 0.0007) * 2.0
	# the chute rumbles now and then, junk rattles down, the lights surge
	_rumble_t -= delta
	if _rumble_t <= 0.0:
		_rumble_t = rng.randf_range(35.0, 90.0)
		_surge = 0.8
		Sfx.play_at("clank_far", Vector3(CHUTE.x, 15, CHUTE.z), 4.0, 0.3, 120.0)
		_drop_junk(rng.randi_range(3, 7), false)
	var d := player.global_position.length() if player else 100.0
	Sfx.set_ambient_db("buzz", (-30.0 + clampf(1.0 - d / 25.0, 0.0, 1.0) * 10.0) if Game.power_on else -80.0)
	_save_t += delta
	if _save_t > 20.0:
		_save_t = 0.0
		Game.save_game()

## Junk tumbling out of the chute mouth. Purely physical debris that settles and fades.
func _drop_junk(n: int, loud := true) -> void:
	for i in n:
		var kind := JunkKit.pick_kind(rng)
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = 1
		var mi := MeshInstance3D.new()
		mi.mesh = JunkKit.mesh(kind)
		mi.material_override = JunkKit.material()
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz: Vector2 = JunkKit.SIZE[kind]
		bs.size = Vector3(sz.x * 1.6, sz.y, sz.x * 1.6)
		cs.shape = bs
		cs.position.y = sz.y / 2.0
		rb.add_child(cs)
		add_child(rb)
		rb.global_position = Vector3(CHUTE.x + rng.randf_range(-2, 2), 18.0 + rng.randf() * 3.0, CHUTE.z + rng.randf_range(-2, 2))
		rb.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
		rb.linear_velocity = Vector3(rng.randf_range(-2, 2), -2, rng.randf_range(-2, 2))
		var tw := rb.create_tween()
		tw.tween_interval(25.0 + rng.randf() * 10.0)
		tw.tween_property(rb, "scale", Vector3.ONE * 0.01, 1.0)
		tw.tween_callback(rb.queue_free)
	if loud:
		Sfx.play_at("drop", Vector3(CHUTE.x, 5, CHUTE.z), 8.0, 0.1, 120.0)

## A waste delivery: a load crashes down the chute and forms a fresh pile on the mound.
func run_truck() -> void:
	Sfx.play_at("truck", Vector3(CHUTE.x, 25, CHUTE.z), 6.0, 0.0, 140.0)
	_surge = 2.5
	get_tree().create_timer(2.5).timeout.connect(func():
		_drop_junk(30)
		var spot := Vector3(CHUTE.x + rng.randf_range(-3, 3), 0, CHUTE.z - 7.0)
		var p := GarbagePile.new()
		p.radius = 3.2
		p.luck_bonus = 2.0
		p.temporary = true
		p.label_name = "Fresh Chute Load"
		p.position = Vector3(spot.x, height_at(spot.x, spot.z) - 0.3, spot.z)
		add_child(p)
		p.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(p, "scale", Vector3.ONE, 1.2)
		for pile in get_tree().get_nodes_in_group("piles"):
			if not pile.temporary:
				pile.refill(0.5)
		Game.say("A fresh load crashed down the chute. All piles topped up.", Color("e0c060")))
