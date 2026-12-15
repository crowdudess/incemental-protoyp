extends Node3D
## Site 9 - the single playable zone. Builds the whole landfill procedurally:
## starting area, medical waste piles, industrial processing area and the restricted cell.
## All are sections of one continuous map.

const OPEN_MIN_Z := -45.0
const OPEN_MAX_Z := 56.0
const MAP_X := 68.0
const RESTRICT_Z := -48.0

var grinder: Grinder
var storage: StorageBin
var generator: GeneratorShed
var subject: TestSubject
var gate: NorthGate
var conveyor: Conveyor
var player: Player
var ui: Node
var events: EventDirector
var obstacles: Array = []        # [[center, radius]] used by worker steering
var worker_spawn := Vector3(-5, 0, 17)
var sorting_table_pos := Vector3(9, 0, 10)
var package_point := Vector3(3, 0, 20)

var _expansion_piles: Array = []
var _floods: Array = []
var _flicker_lights: Array = []
var _rain: GPUParticles3D
var _sun: DirectionalLight3D
var _env: Environment
var _save_t := 0.0
var _lightning_t := 30.0
var _flash := 0.0
var rng := RandomNumberGenerator.new()
var nav: NavigationRegion3D
var _nav_dirty := false
var _nav_t := 0.0

func _ready() -> void:
	rng.seed = 909
	Game.power_on = true
	Game.loot_boost = 1.0
	_setup_input()
	_build_environment()
	_build_ground()
	_build_fences()
	_build_processing_area()
	_build_starting_area()
	_build_piles()
	_build_restricted_area()
	_build_lighting()
	_build_props()
	_build_junk_field()
	_build_rain()
	_build_navigation()
	# player & UI
	ui = preload("res://scripts/ui/ui.gd").new()
	ui.world = self
	add_child(ui)
	player = Player.new()
	player.ui = ui
	add_child(player)
	player.global_position = Vector3(0, 0.2, 15)
	player.rotation.y = 0.0
	ui.player = player
	# systems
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
	# restore inventory-carried state & open gate if already unlocked earlier
	if Game.stats["restricted"] and Game.state.get("gate_open", false):
		gate.open_gate(true)
		Game.state["gate_open"] = false  # re-flagged next frame so the navmesh re-bakes
	Game.say("SITE 9 - Medical Waste Processing. Search the piles, feed the grinder.", Color("d8c890"))
	if Game.state["play_time"] < 1.0:
		Game.say("Hold [E] on a pile to dig. Carry finds to the grinder and press [E].", Color("a09a80"))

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
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("0c0f10")
	sm.sky_horizon_color = Color("2a2e28")
	sm.ground_bottom_color = Color("0a0a08")
	sm.ground_horizon_color = Color("2a2e28")
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("3a4238")
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color("252a24")
	_env.fog_density = 0.028
	_env.fog_sky_affect = 0.9
	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.018
	_env.volumetric_fog_albedo = Color("8a9488")
	_env.volumetric_fog_length = 48.0
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.08
	_env.ssao_enabled = true
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.72
	_env.adjustment_contrast = 1.08
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("7a8ea8")
	_sun.light_energy = 0.28
	_sun.rotation_degrees = Vector3(-50, 35, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)

func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(260, 260)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	g.mesh = pm
	g.material_override = MF.mud()
	g.position = Vector3(0, 0, -20)
	add_child(g)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(300, 1, 300)
	cs.shape = gb
	cs.position = Vector3(0, -0.5, -20)
	body.add_child(cs)
	add_child(body)
	# puddles reflecting the lights
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("141614")
	pmat.roughness = 0.05
	pmat.metallic = 0.3
	for i in 45:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rng.randf_range(0.8, 3.0)
		cm.bottom_radius = cm.top_radius
		cm.height = 0.02
		cm.radial_segments = 16
		p.mesh = cm
		p.material_override = pmat
		p.scale = Vector3(1, 1, rng.randf_range(0.4, 1.0))
		p.rotation.y = rng.randf() * TAU
		p.position = Vector3(rng.randf_range(-MAP_X, MAP_X), 0.01, rng.randf_range(-95, 55))
		add_child(p)
	# low dirt berms along the edges for silhouette
	for i in 26:
		var a := float(i) / 26.0 * TAU
		var pos := Vector3(cos(a) * 95.0, 0, sin(a) * 95.0 - 20.0)
		var berm := MF.lumpy(rng.randf_range(10, 18), rng.randf_range(5, 10), i, MF.junk(), 0.4)
		berm.position = pos
		add_child(berm)

func _fence(a: Vector3, b: Vector3, h := 3.2, gap_center := Vector3.INF, gap := 0.0) -> void:
	var dir := b - a
	var length := dir.length()
	var n := int(length / 4.0)
	var post_mat := MF.rust()
	for i in n + 1:
		var p := a + dir * (float(i) / n)
		if gap_center != Vector3.INF and p.distance_to(gap_center) < gap / 2.0:
			continue
		add_child(MF.cyl(0.07, 0.07, h, post_mat, p + Vector3(0, h / 2.0, 0), 6))
	var segs: Array = []
	if gap_center == Vector3.INF:
		segs.append([a, b])
	else:
		var u := dir.normalized()
		segs.append([a, gap_center - u * gap / 2.0])
		segs.append([gap_center + u * gap / 2.0, b])
	for s in segs:
		var s0: Vector3 = s[0]
		var s1: Vector3 = s[1]
		var l := s0.distance_to(s1)
		var mid := (s0 + s1) / 2.0
		var mesh := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(l, h)
		mesh.mesh = qm
		var m: StandardMaterial3D = MF.chainlink().duplicate()
		m.uv1_scale = Vector3(l * 2.5, h * 2.5, 1)
		mesh.material_override = m
		mesh.position = mid + Vector3(0, h / 2.0, 0)
		mesh.rotation.y = atan2(-(s1 - s0).z, (s1 - s0).x)
		add_child(mesh)
		# barbed wire on top
		var wire := MF.cyl(0.02, 0.02, l, MF.mat(Color("6a6a60"), 0.5, 0.8), mid + Vector3(0, h + 0.15, 0), 4)
		wire.rotation = Vector3(0, mesh.rotation.y, PI / 2)
		add_child(wire)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(l, h + 1.0, 0.3)
		cs.shape = bs
		body.add_child(cs)
		body.position = mid + Vector3(0, (h + 1.0) / 2.0, 0)
		body.rotation.y = mesh.rotation.y
		add_child(body)

func _build_fences() -> void:
	var x := MAP_X + 1.0
	_fence(Vector3(-x, 0, 58), Vector3(x, 0, 58))
	_fence(Vector3(-x, 0, -99), Vector3(x, 0, -99))
	_fence(Vector3(-x, 0, -99), Vector3(-x, 0, 58))
	_fence(Vector3(x, 0, -99), Vector3(x, 0, 58), 3.2, Vector3(x, 0, 4), 10.0)
	# restricted cell inner fence with the north gate gap
	_fence(Vector3(-x, 0, RESTRICT_Z), Vector3(x, 0, RESTRICT_Z), 4.0, Vector3(0, 0, RESTRICT_Z), 9.0)
	# east truck gate posts
	for z in [-1.0, 9.0]:
		add_child(MF.box(Vector3(0.6, 4, 0.6), MF.hazard(), Vector3(x, 2, z)))
	var s := MF.sign_board("SITE 9 RECEIVING\nMEDICAL WASTE ONLY", 3.0, 1.0)
	s.position = Vector3(x - 0.3, 3.6, 4)
	s.rotation.y = -PI / 2
	add_child(s)

# ---------------- areas ----------------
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
	# site office trailer
	var tr := Node3D.new()
	tr.position = Vector3(-12, 0, 13)
	tr.rotation.y = 0.15
	tr.add_child(MF.box(Vector3(7, 2.8, 3), MF.mat(Color("8a8a78"), 0.8, 0.2), Vector3(0, 1.8, 0)))
	tr.add_child(MF.box(Vector3(7.2, 0.15, 3.2), MF.metal(), Vector3(0, 3.25, 0)))
	tr.add_child(MF.box(Vector3(1.0, 2.0, 0.05), MF.mat(Color("3a3a32")), Vector3(1.5, 1.4, 1.53)))
	var win := MF.box(Vector3(1.6, 0.8, 0.05), MF.mat(Color("c8c090"), 0.2, 0.0, Color("c8b070"), 0.8), Vector3(-1.5, 2.0, 1.53))
	tr.add_child(win)
	for x in [-3.0, 3.0]:
		tr.add_child(MF.box(Vector3(0.4, 0.4, 2.8), MF.concrete(), Vector3(x, 0.2, 0)))
	var tl := MF.label("SITE OFFICE", 70)
	tl.position = Vector3(0, 2.9, 1.55)
	tr.add_child(tl)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(7, 3.3, 3)
	cs.shape = bs
	cs.position.y = 1.65
	body.add_child(cs)
	tr.add_child(body)
	var porch := OmniLight3D.new()
	porch.light_color = Color("e8c890")
	porch.light_energy = 1.5
	porch.omni_range = 7.0
	porch.position = Vector3(1.5, 2.8, 2.2)
	tr.add_child(porch)
	_flicker_lights.append(porch)
	add_child(tr)
	add_obstacle(tr.position, 3.8)
	# observation cell with the test subject (open side faces the spawn)
	subject = TestSubject.new()
	subject.position = Vector3(-14, 0, 21)
	add_child(subject)
	add_obstacle(subject.position, 2.8)
	var term := UpgradeTerminal.new()
	term.position = Vector3(-4.5, 0, 9)
	term.rotation.y = 0.5
	add_child(term)
	add_obstacle(term.position, 0.8)
	# small "starter" pile right next to spawn so the first loop is immediate
	_spawn_pile(Vector3(6, 0, 17), 1.8, 0)
	_spawn_pile(Vector3(-5, 0, 22), 2.2, 0)
	# some loose items around spawn to teach pickup
	for i in 6:
		var id = ["gauze", "pillbottle", "syringe", "meds", "gloves", "ivbag"][i]
		LooseItem.spawn(self, id, Vector3(rng.randf_range(-3, 3), 0.4, rng.randf_range(11, 13)))

func _spawn_pile(pos: Vector3, radius: float, tier: int) -> GarbagePile:
	var p := GarbagePile.new()
	p.radius = radius
	p.tier = tier
	if tier == 1:
		p.label_name = "Restricted Waste"
	p.position = pos
	add_child(p)
	add_obstacle(pos, radius * 0.8)
	return p

func _too_close(pos: Vector3, min_d: float) -> bool:
	for o in obstacles:
		if Vector2(o[0].x - pos.x, o[0].z - pos.z).length() < o[1] + min_d:
			return true
	return false

func _build_piles() -> void:
	var placed := 0
	var tries := 0
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	while placed < 14 and tries < 600:
		tries += 1
		var pos := Vector3(r.randf_range(-60, 60), 0, r.randf_range(OPEN_MIN_Z + 4, OPEN_MAX_Z - 4))
		if pos.length() < 17.0 or _too_close(pos, 5.0):
			continue
		_spawn_pile(pos, r.randf_range(2.2, 4.2), 0)
		placed += 1
	# expansion slots: prepared but only activated by Facility Expansion
	tries = 0
	while _expansion_piles.size() < 12 and tries < 600:
		tries += 1
		var pos := Vector3(r.randf_range(-62, 62), 0, r.randf_range(OPEN_MIN_Z + 3, OPEN_MAX_Z - 3))
		if pos.length() < 18.0 or _too_close(pos, 4.5):
			continue
		var marker := MF.sign_board("FUTURE\nEXPANSION", 1.2, 0.6, Color("5a5a4a"), Color("1a1a14"))
		marker.position = pos + Vector3(0, 1.0, 0)
		add_child(marker)
		_expansion_piles.append({"pos": pos, "radius": r.randf_range(2.8, 4.5), "marker": marker, "active": false})
		obstacles.append([pos, 1.0])

func _build_restricted_area() -> void:
	gate = NorthGate.new()
	gate.position = Vector3(0, 0, RESTRICT_Z)
	add_child(gate)
	var r := RandomNumberGenerator.new()
	r.seed = 777
	var placed := 0
	var tries := 0
	while placed < 7 and tries < 400:
		tries += 1
		var pos := Vector3(r.randf_range(-58, 58), 0, r.randf_range(-94, RESTRICT_Z - 7))
		if absf(pos.x) < 6 and pos.z > RESTRICT_Z - 12:
			continue
		if _too_close(pos, 5.0):
			continue
		_spawn_pile(pos, r.randf_range(2.5, 4.0), 1)
		placed += 1
	# abandoned lab trailer
	var lab := Node3D.new()
	lab.position = Vector3(-30, 0, -70)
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
	stake.position = Vector3(22, 0, -84)
	stake.add_child(MF.box(Vector3(0.08, 1.4, 0.08), MF.mat(Color("a02020")), Vector3(0, 0.7, 0)))
	stake.add_child(MF.box(Vector3(0.5, 0.3, 0.02), MF.mat(Color("e0d0b0")), Vector3(0, 1.3, 0.05)))
	var sl := MF.label("N-4", 50, Color("a02020"), 0)
	sl.position = Vector3(0, 1.3, 0.07)
	stake.add_child(sl)
	add_child(stake)
	# biohazard barrels
	for i in 30:
		var pos := Vector3(r.randf_range(-62, 62), 0, r.randf_range(-96, RESTRICT_Z - 3))
		if _too_close(pos, 1.5):
			continue
		_barrel(pos, Color("a8861c") if r.randf() < 0.5 else Color("6a1a14"))
	for i in 3:
		var sign := MF.sign_board("WARNING\nLEVEL 4 BIOHAZARD\nRESPIRATOR REQUIRED", 1.8, 1.0, Color("8a1a14"), Color("e8d8b0"))
		sign.position = Vector3(-30 + i * 30, 2.2, RESTRICT_Z - 0.4)
		add_child(sign)

func _barrel(pos: Vector3, color: Color) -> void:
	var b := MF.cyl(0.3, 0.3, 0.9, MF.mat(color, 0.7, 0.4), pos + Vector3(0, 0.45, 0), 12)
	if randf() < 0.3:
		b.rotation.z = PI / 2
		b.position.y = 0.3
	add_child(b)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 0.9
	cs.shape = sh
	body.add_child(cs)
	body.position = pos + Vector3(0, 0.45, 0)
	add_child(body)

func _build_lighting() -> void:
	# flickering fluorescent street lamps (always present, some broken)
	var lamp_spots := [Vector3(-6, 0, 4), Vector3(10, 0, 2), Vector3(4, 0, 12), Vector3(-10, 0, 7),
		Vector3(0, 0, -10), Vector3(-25, 0, 20), Vector3(28, 0, 18), Vector3(30, 0, -20), Vector3(-30, 0, -25),
		Vector3(8, 0, RESTRICT_Z + 3), Vector3(-8, 0, RESTRICT_Z + 3), Vector3(45, 0, 4)]
	for p in lamp_spots:
		_lamp_post(p, rng.randf() < 0.75)
	# floodlight towers restored by Industrial Lighting
	var flood_spots := [Vector3(-14, 0, 8), Vector3(14, 0, -6), Vector3(-26, 0, -8), Vector3(26, 0, 30),
		Vector3(-28, 0, 36), Vector3(40, 0, -30), Vector3(-44, 0, -36), Vector3(50, 0, 40),
		Vector3(-20, 0, -70), Vector3(25, 0, -75)]
	for p in flood_spots:
		var tower := Node3D.new()
		tower.position = p
		tower.add_child(MF.box(Vector3(0.3, 9, 0.3), MF.rust(), Vector3(0, 4.5, 0)))
		tower.add_child(MF.box(Vector3(1.6, 0.6, 0.4), MF.metal(), Vector3(0, 9.0, 0)))
		var lens := MF.box(Vector3(1.4, 0.45, 0.05), MF.mat(Color("2a2a28"), 0.2), Vector3(0, 9.0, 0.22))
		tower.add_child(lens)
		var spot := SpotLight3D.new()
		spot.light_color = Color("d8e0f0")
		spot.light_energy = 0.0
		spot.spot_range = 34.0
		spot.spot_angle = 55.0
		spot.shadow_enabled = false
		spot.position = Vector3(0, 9.0, 0.4)
		spot.rotation.x = -1.0
		tower.add_child(spot)
		var aim := Vector3(0, 0, 0) if p.z > RESTRICT_Z else Vector3(0, 0, -72)
		tower.rotation.y = atan2(aim.x - p.x, aim.z - p.z)
		add_child(tower)
		_floods.append({"light": spot, "lens": lens})
		add_obstacle(p, 0.5)

func _lamp_post(p: Vector3, working: bool) -> void:
	add_child(MF.box(Vector3(0.15, 5.5, 0.15), MF.metal(), p + Vector3(0, 2.75, 0)))
	add_child(MF.box(Vector3(1.6, 0.1, 0.1), MF.metal(), p + Vector3(0.7, 5.45, 0)))
	var tube := MF.box(Vector3(1.0, 0.08, 0.12), MF.mat(Color("d0e0d8"), 0.2, 0.0, Color("c0e8d0"), 2.0 if working else 0.0), p + Vector3(1.0, 5.35, 0))
	add_child(tube)
	if working:
		var l := OmniLight3D.new()
		l.light_color = Color("b8e0c8")
		l.light_energy = 1.6
		l.omni_range = 11.0
		l.position = p + Vector3(1.0, 5.1, 0)
		add_child(l)
		_flicker_lights.append(l)
		l.set_meta("tube", tube)
	add_obstacle(p, 0.3)

func _build_props() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 99
	# shipping containers
	for i in 9:
		var pos := Vector3(r.randf_range(-62, 62), 0, r.randf_range(-40, 52))
		if pos.length() < 20 or _too_close(pos, 4.0):
			continue
		var c := Node3D.new()
		c.position = pos
		c.rotation.y = r.randf() * PI
		var col = [Color("6a2a1a"), Color("2a4a5a"), Color("5a5a2a"), Color("3a3a3a")][r.randi() % 4]
		c.add_child(MF.box(Vector3(2.4, 2.6, 6.0), MF.mat(col, 0.8, 0.4), Vector3(0, 1.3, 0)))
		for k in 10:
			c.add_child(MF.box(Vector3(2.45, 2.4, 0.06), MF.mat(col.darkened(0.3), 0.8, 0.4), Vector3(0, 1.3, -2.8 + k * 0.62)))
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.4, 2.6, 6.0)
		cs.shape = bs
		cs.position.y = 1.3
		body.add_child(cs)
		c.add_child(body)
		add_child(c)
		add_obstacle(pos, 3.2)
	# wrecked ambulance
	var amb := Node3D.new()
	amb.position = Vector3(-38, 0, 12)
	amb.rotation = Vector3(0, 0.8, 0.12)
	amb.add_child(MF.box(Vector3(2.2, 2.2, 5.0), MF.mat(Color("c8c4b0"), 0.8, 0.2), Vector3(0, 1.4, 0)))
	amb.add_child(MF.box(Vector3(2.25, 0.3, 5.05), MF.mat(Color("8a1a14"), 0.8), Vector3(0, 1.4, 0)))
	amb.add_child(MF.box(Vector3(0.5, 0.15, 0.3), MF.mat(Color("ff2020"), 0.3, 0.0, Color("ff2020"), 0.6), Vector3(0, 2.6, 2.2)))
	var ab := StaticBody3D.new()
	var acs := CollisionShape3D.new()
	var abs_ := BoxShape3D.new()
	abs_.size = Vector3(2.2, 2.6, 5.0)
	acs.shape = abs_
	acs.position.y = 1.3
	ab.add_child(acs)
	amb.add_child(ab)
	add_child(amb)
	add_obstacle(amb.position, 3.0)
	# scattered bags, barrels, sharps bins, gurneys
	for i in 140:
		var pos := Vector3(r.randf_range(-66, 66), 0, r.randf_range(-44, 56))
		if pos.length() < 12 or _too_close(pos, 0.8):
			continue
		var k := r.randi() % 6
		if k == 0:
			_barrel(pos, [Color("3a4a3a"), Color("6a1a14"), Color("a8861c")][r.randi() % 3])
		elif k == 1:
			var g := MF.box(Vector3(0.6, 0.7, 0.5), MF.mat(Color("a8861c"), 0.7), pos + Vector3(0, 0.35, 0))
			g.rotation.y = r.randf() * TAU
			add_child(g)
		elif k == 2:
			var gur := Node3D.new()
			gur.position = pos
			gur.rotation = Vector3(0, r.randf() * TAU, r.randf_range(-0.3, 0.3))
			gur.add_child(MF.box(Vector3(0.7, 0.08, 1.9), MF.mat(Color("8a9a9a"), 0.6), Vector3(0, 0.7, 0)))
			gur.add_child(MF.box(Vector3(0.65, 0.1, 1.8), MF.mat(Color("4a3a2a"), 0.9), Vector3(0, 0.78, 0)))
			for xx in [-0.3, 0.3]:
				for zz in [-0.8, 0.8]:
					gur.add_child(MF.cyl(0.02, 0.02, 0.7, MF.metal(), Vector3(xx, 0.35, zz), 4))
			add_child(gur)
		else:
			var bag := MF.lumpy(r.randf_range(0.3, 0.5), r.randf_range(0.25, 0.4), i, MF.red_bag() if k == 3 else MF.bag(), 0.35)
			bag.position = pos
			add_child(bag)
	# a few loose items scattered across the landfill to reward exploring
	for i in 16:
		var pos := Vector3(r.randf_range(-60, 60), 0.5, r.randf_range(-42, 54))
		if pos.length() < 10:
			continue
		var id := Game.roll_loot(0, 1.5, false)
		LooseItem.spawn(self, id, pos)

## Carpet the landfill floor with thousands of individual junk objects (MultiMesh),
## patchy via noise, kept clear around the processing area, paths and buildings.
func _build_junk_field() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31337
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.04
	var entries: Array = []
	for i in 30000:
		var p := Vector3(r.randf_range(-67, 67), 0, r.randf_range(-97, 57))
		if absf(p.z - RESTRICT_Z) < 2.5:
			continue
		var density := n.get_noise_2d(p.x, p.z) * 0.5 + 0.5
		if p.z < RESTRICT_Z:
			density += 0.2
		if r.randf() > density * density * 1.8 + 0.05:
			continue
		if p.length() < 14.0:
			continue
		if absf(p.x) < 3.0 and p.z > RESTRICT_Z - 8.0 and p.z < 22.0:
			continue  # main road from spawn to the north gate
		if p.x > 10.0 and absf(p.z - 4.0) < 3.5:
			continue  # truck road from the east gate
		if _too_close(p, 0.5):
			continue
		var kind := JunkKit.pick_kind(r)
		var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.25, 0.25))
		if kind in ["cylinder", "drum", "jug"] and r.randf() < 0.7:
			basis = basis * Basis(Vector3.FORWARD, PI / 2)
		var y := -0.05
		# occasional stacking: a second layer on dense patches
		if density > 0.65 and r.randf() < 0.35:
			y = r.randf_range(0.15, 0.4)
			basis = basis * Basis(Vector3.FORWARD, r.randf_range(-0.5, 0.5))
		var shade := r.randf_range(0.5, 0.95)
		entries.append([kind, Transform3D(basis.scaled(Vector3.ONE * r.randf_range(0.8, 1.15)), p + Vector3(0, y, 0)), Color(shade, shade, shade)])
	var field := Node3D.new()
	field.name = "JunkField"
	add_child(field)
	var built := JunkKit.build(entries, true)
	for kind in built:
		var mmi: MultiMeshInstance3D = built[kind]["node"]
		mmi.visibility_range_end = 110.0
		field.add_child(mmi)

func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 6000
	_rain.lifetime = 1.2
	_rain.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(25, 1, 25)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.008, 0.35)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.7, 0.75, 0.8, 0.16)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	qm.material = rm
	_rain.draw_pass_1 = qm
	add_child(_rain)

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
	nm.filter_baking_aabb = AABB(Vector3(-70, -1, -100), Vector3(140, 8, 160))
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
	for i in 200:
		var p := Vector3(rng.randf_range(-58, 58), 0, rng.randf_range(OPEN_MIN_Z + 4, OPEN_MAX_Z - 4))
		if p.length() > 16 and not _too_close(p, 3.0):
			return p
	return Vector3(30, 0, 30)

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

func _on_stats() -> void:
	var lights: int = Game.stats["lights"]
	for i in _floods.size():
		var on := i < lights
		_floods[i]["light"].light_energy = 4.0 if on else 0.0
		_floods[i]["lens"].material_override = MF.mat(Color("e0e8f0"), 0.2, 0.0, Color("e0e8ff"), 3.0) if on else MF.mat(Color("2a2a28"), 0.2)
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
		_rain.global_position = player.global_position + Vector3(0, 14, 0)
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
	# flicker fluorescent lights; everything goes dark in an outage
	for l in _flicker_lights:
		if not Game.power_on:
			l.light_energy = 0.0
			continue
		var base := 1.6
		if randf() < 0.02:
			l.light_energy = randf() * 0.4
		else:
			l.light_energy = lerpf(l.light_energy, base, delta * 10.0)
	for f in _floods:
		if not Game.power_on:
			f["light"].light_energy = 0.0
		elif f["lens"].material_override.emission_enabled:
			f["light"].light_energy = 4.0
	# lightning
	_lightning_t -= delta
	if _lightning_t <= 0.0:
		_lightning_t = rng.randf_range(25.0, 70.0)
		_flash = 1.0
		get_tree().create_timer(rng.randf_range(1.0, 3.0)).timeout.connect(func(): Sfx.play("clank_far", -6.0, 0.5))
	if _flash > 0.0:
		_flash -= delta * 2.5
		var f := maxf(0.0, _flash) * (1.0 if randf() < 0.6 else 0.3)
		_sun.light_energy = 0.28 + f * 2.5
		_env.ambient_light_energy = 0.55 + f * 1.2
	# proximity buzz from the processing-area lights
	var d := player.global_position.length() if player else 100.0
	Sfx.set_ambient_db("buzz", (-30.0 + clampf(1.0 - d / 25.0, 0.0, 1.0) * 10.0) if Game.power_on else -80.0)
	_save_t += delta
	if _save_t > 20.0:
		_save_t = 0.0
		Game.save_game()

func run_truck() -> void:
	var truck := Node3D.new()
	truck.add_child(MF.box(Vector3(2.6, 2.8, 6.0), MF.mat(Color("5a6a4a"), 0.8, 0.3), Vector3(0, 1.9, -1.0)))
	truck.add_child(MF.box(Vector3(2.5, 2.2, 2.0), MF.mat(Color("8a7a3a"), 0.7, 0.3), Vector3(0, 1.6, 3.2)))
	truck.add_child(MF.box(Vector3(2.2, 0.8, 0.05), MF.glass(Color("102020"), 0.8), Vector3(0, 2.2, 4.22)))
	for x in [-1.3, 1.3]:
		for z in [-3.0, -1.0, 3.2]:
			var w := MF.cyl(0.5, 0.5, 0.4, MF.mat(Color("111111")), Vector3(x, 0.5, z))
			w.rotation.z = PI / 2
			truck.add_child(w)
	for x in [-0.8, 0.8]:
		var hl := SpotLight3D.new()
		hl.light_color = Color("fff0c0")
		hl.light_energy = 5.0
		hl.spot_range = 25.0
		hl.spot_angle = 30.0
		hl.position = Vector3(x, 1.2, 4.3)
		truck.add_child(hl)
	add_child(truck)
	truck.position = Vector3(95, 0, 4)
	truck.rotation.y = -PI / 2
	Sfx.play_at("truck", Vector3(60, 1, 4), 6.0, 0.0, 120.0)
	var tw := create_tween()
	tw.tween_property(truck, "position", Vector3(50, 0, 4), 4.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.0)
	tw.tween_callback(func():
		var p := GarbagePile.new()
		p.radius = 3.0
		p.luck_bonus = 2.0
		p.temporary = true
		p.label_name = "Fresh Shipment"
		p.position = Vector3(43, 0, 4)
		add_child(p)
		p.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(p, "scale", Vector3.ONE, 1.5)
		for pile in get_tree().get_nodes_in_group("piles"):
			if not pile.temporary:
				pile.refill(0.5)
		Sfx.play_at("drop", Vector3(43, 1, 4), 6.0, 0.0, 80.0)
		Game.say("Shipment dumped by the east gate. All piles topped up.", Color("e0c060")))
	tw.tween_interval(2.0)
	tw.tween_property(truck, "position", Vector3(100, 0, 4), 5.0).set_ease(Tween.EASE_IN)
	tw.tween_callback(truck.queue_free)
