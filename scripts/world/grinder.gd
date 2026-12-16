class_name Grinder
extends Node3D
## THE GRINDER. Heart of the operation. Items are dumped into the intake chute,
## wait in the hopper queue, then get chewed up in one or more processing chambers.
## Everything about it is physical: rollers spin, sparks fly, chambers bolt on as you upgrade.

signal processed(id: String, value: float)

var queue: Array = []            # item ids waiting in hopper
var slots: Array = []            # [{id, t, dur, node}]
var jammed := false
var _hopper_nodes: Array = []    # meshes of queued items, piled in the chute
var _rollers: Array = []
var _chambers: Array = []
var _sparks: CPUParticles3D
var _smoke: CPUParticles3D
var _beacon: SpotLight3D
var _beacon_pivot: Node3D
var _warn_lights: Array = []
var _hum: AudioStreamPlayer3D
var _load_snd: AudioStreamPlayer3D
var _shake := 0.0
var _body_root: Node3D
var _chute_top := Vector3(0, 1.25, 2.4)
var _time := 0.0
var panel: Node3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("grinder")
	_build()
	Game.stats_changed.connect(_refresh_chambers)
	Game.stats_changed.connect(_refresh_blades)
	_refresh_chambers()
	_refresh_blades()
	_build_mouth()

# ---- the mouth: physical items thrown / fired into the intake get ground up ----
var _mouth: Area3D
var _mouth_t := 0.0
var _reject_t := 0.0

func _build_mouth() -> void:
	_mouth = Area3D.new()
	_mouth.collision_layer = 0
	_mouth.collision_mask = 4
	_mouth.monitoring = true
	_mouth.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	# only the cutters bite: things fall down the pit under gravity and are caught when
	# they land on the shafts. A solid bed over the shafts holds them there while the
	# hopper is full.
	bs.size = Vector3(PIT.size.x - 0.2, 1.0, PIT.size.y - 0.2)
	cs.shape = bs
	cs.position = Vector3(PIT.position.x + PIT.size.x / 2.0, SHAFT_Y + 0.6, PIT.position.y + PIT.size.y / 2.0)
	_mouth.add_child(cs)
	add_child(_mouth)
	var bed := StaticBody3D.new()
	_add_box_col(bed, Vector3(PIT.size.x - 0.2, 0.2, PIT.size.y - 0.2), Vector3(PIT.position.x + PIT.size.x / 2.0, SHAFT_Y + 0.05, PIT.position.y + PIT.size.y / 2.0))
	add_child(bed)
	_mouth.body_entered.connect(_swallow)

func _swallow(body: Node) -> void:
	if not (body is LooseItem) or body.is_queued_for_deletion() or body.has_meta("held"):
		return
	var id: String = body.item_id
	if not Game.grindable(id):
		if _reject_t <= 0.0:
			_reject_t = 2.0
			Game.say("The grinder spits out the %s. Keep it." % Game.item_name(id), Color("c0a060"))
			Sfx.play_at("deny", global_position, -6.0)
		# the shafts kick it back up and out over the front lip
		body.linear_velocity = Vector3(randf_range(-0.8, 0.8), 8.5, 2.6)
		body.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0
		Sfx.play_at("clank", body.global_position, -4.0, 0.2)
		return
	if add_items([id], body.global_position, body.global_basis) > 0:
		_burst(body.global_position, _bits_color(id), 10, 0.6)
		Sfx.play_at("crunch", body.global_position, -6.0, 0.3)
		body.remove_from_group("loose_items")
		body.queue_free()
	else:
		# hopper full: it sits rattling on the cutters until there is room
		body.linear_velocity += Vector3(randf_range(-0.4, 0.4), 1.2, randf_range(-0.4, 0.4))

func _check_mouth(delta: float) -> void:
	_reject_t -= delta
	_mouth_t -= delta
	if _mouth_t > 0.0:
		return
	_mouth_t = 0.4
	for b in _mouth.get_overlapping_bodies():
		_swallow(b)

## The pit in the deck (local space). Items fall through PIT_TOP into the shafts.
const PIT := Rect2(-2.0, -1.5, 4.0, 4.0)     # x, z, w, d
const PIT_FLOOR := -3.6
const SHAFT_Y := -2.35

func _build() -> void:
	var rust := MF.rust()
	var metal := MF.metal()
	var steel := MF.mat(Color("6a6e70"), 0.45, 0.85)
	var dark := MF.mat(Color("0c0c0a"), 0.95)
	var cx := PIT.position.x + PIT.size.x / 2.0
	var cz := PIT.position.y + PIT.size.y / 2.0
	_body_root = Node3D.new()
	add_child(_body_root)
	var b := _body_root
	var body := StaticBody3D.new()
	add_child(body)
	# --- the pit: steel-lined shaft sunk into the platform ---
	var x0 := PIT.position.x
	var x1 := PIT.end.x
	var z0 := PIT.position.y
	var z1 := PIT.end.y
	var depth := -PIT_FLOOR
	for w in [[Vector3(PIT.size.x, depth, 0.1), Vector3(cx, PIT_FLOOR / 2.0, z0)], [Vector3(PIT.size.x, depth, 0.1), Vector3(cx, PIT_FLOOR / 2.0, z1)],
			[Vector3(0.1, depth, PIT.size.y), Vector3(x0, PIT_FLOOR / 2.0, cz)], [Vector3(0.1, depth, PIT.size.y), Vector3(x1, PIT_FLOOR / 2.0, cz)]]:
		add_child(MF.box(w[0], rust, w[1]))
	add_child(MF.box(Vector3(PIT.size.x, 0.1, PIT.size.y), dark, Vector3(cx, PIT_FLOOR, cz)))
	_add_box_col(body, Vector3(PIT.size.x + 1, 0.4, PIT.size.y + 1), Vector3(cx, PIT_FLOOR - 0.2, cz))
	# sloped hopper plates funnel everything down into the cutters
	var throat := Vector2(1.45, 1.0)
	for side in [-1.0, 1.0]:
		var plate := Node3D.new()
		plate.position = Vector3(cx + side * PIT.size.x / 2.0, -0.15, cz)
		plate.rotation.z = side * 0.62
		plate.add_child(MF.box(Vector3(0.08, 1.9, PIT.size.y - 0.1), steel, Vector3(-side * 0.04, -0.95, 0)))
		var pb := StaticBody3D.new()
		var pcs := CollisionShape3D.new()
		var pbs := BoxShape3D.new()
		pbs.size = Vector3(0.1, 1.9, PIT.size.y - 0.1)
		pcs.shape = pbs
		pcs.position = Vector3(-side * 0.04, -0.95, 0)
		pb.add_child(pcs)
		plate.add_child(pb)
		add_child(plate)
	for side in [-1.0, 1.0]:
		var plate := Node3D.new()
		plate.position = Vector3(cx, -0.15, cz + side * PIT.size.y / 2.0)
		plate.rotation.x = -side * 0.55
		plate.add_child(MF.box(Vector3(PIT.size.x - 0.1, 1.7, 0.08), steel, Vector3(0, -0.85, -side * 0.04)))
		add_child(plate)
	# rim: heavy hazard-striped steel frame flush with the deck, a low curb to trip on
	for e in [[Vector3(PIT.size.x + 0.6, 0.22, 0.3), Vector3(cx, 0.11, z0 - 0.15)], [Vector3(PIT.size.x + 0.6, 0.22, 0.3), Vector3(cx, 0.11, z1 + 0.15)],
			[Vector3(0.3, 0.22, PIT.size.y), Vector3(x0 - 0.15, 0.11, cz)], [Vector3(0.3, 0.22, PIT.size.y), Vector3(x1 + 0.15, 0.11, cz)]]:
		add_child(MF.box(e[0], MF.hazard(), e[1]))
		_add_box_col(body, e[0], e[1])
	# --- the cutters: four counter-rotating hooked-disc shafts ---
	var shaft_z := [cz - 0.85, cz - 0.28, cz + 0.28, cz + 0.85]
	var disc_mat := MF.mat(Color("7a7e80"), 0.35, 0.9)
	var tooth_mat := MF.mat(Color("9a9890"), 0.3, 0.95)
	var blood := MF.wet(Color("4a0a08"), 0.3)
	for i in 4:
		var sh := Node3D.new()
		sh.position = Vector3(cx, SHAFT_Y, shaft_z[i])
		var core := MF.cyl(0.13, 0.13, throat.x * 2.0 + 0.6, steel)
		core.rotation.z = PI / 2
		sh.add_child(core)
		for k in 11:
			var dx := -throat.x + 0.13 + k * 0.265 + (0.13 if i % 2 == 1 else 0.0)
			if absf(dx) > throat.x:
				continue
			var disc := MF.cyl(0.3, 0.3, 0.1, disc_mat, Vector3(dx, 0, 0), 10)
			disc.rotation.z = PI / 2
			sh.add_child(disc)
			for t in 3:
				var hook := Node3D.new()
				hook.position.x = dx
				hook.rotation.x = TAU * t / 3.0 + k * 0.7
				var tooth := MF.box(Vector3(0.09, 0.14, 0.16), blood if (k + t + i) % 5 == 0 else tooth_mat, Vector3(0, 0.33, 0.04))
				tooth.rotation.x = 0.5
				hook.add_child(tooth)
				sh.add_child(hook)
		# bearing blocks in the pit walls
		for sx in [x0 + 0.12, x1 - 0.12]:
			add_child(MF.box(Vector3(0.22, 0.4, 0.4), MF.green_metal(), Vector3(sx, SHAFT_Y, shaft_z[i])))
		add_child(sh)
		_rollers.append(sh)
	_throat_x = throat.x
	# a hot, sick glow from the cutting chamber below
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff5a20")
	glow.light_energy = 2.5
	glow.omni_range = 5.0
	glow.position = Vector3(cx, PIT_FLOOR + 0.5, cz)
	add_child(glow)
	_warn_lights.append([null, glow])
	var pit_lamp := SpotLight3D.new()
	pit_lamp.light_color = Color("e0e8f0")
	pit_lamp.light_energy = 3.0
	pit_lamp.spot_range = 5.0
	pit_lamp.spot_angle = 50.0
	pit_lamp.position = Vector3(cx, -0.4, z1 - 0.3)
	pit_lamp.rotation.x = -1.2
	add_child(pit_lamp)
	add_child(MF.box(Vector3(0.3, 0.15, 0.2), MF.mat(Color("2a2a28"), 0.5, 0.6), Vector3(cx, -0.3, z1 - 0.15)))
	var sludge := MF.lumpy(1.6, 0.25, 9, MF.wet(Color("2a0e0a"), 0.35), 0.3)
	sludge.position = Vector3(cx, PIT_FLOOR + 0.05, cz)
	add_child(sludge)
	# --- gantry over the pit: sign, beacon, warning lights, back splash guard ---
	for sx in [x0 - 0.45, x1 + 0.45]:
		b.add_child(MF.box(Vector3(0.3, 4.6, 0.3), rust, Vector3(sx, 2.3, z0 - 0.3)))
		_add_box_col(body, Vector3(0.3, 4.6, 0.3), Vector3(sx, 2.3, z0 - 0.3))
	b.add_child(MF.box(Vector3(PIT.size.x + 1.2, 0.5, 0.4), rust, Vector3(cx, 4.4, z0 - 0.3)))
	# splash guard hangs over the back edge so overshooting throws drop into the pit
	var guard := MF.box(Vector3(PIT.size.x + 0.6, 3.6, 0.12), MF.mat(Color("3a3c3a"), 0.6, 0.7), Vector3(cx, 2.15, z0 + 0.1))
	b.add_child(guard)
	_add_box_col(body, Vector3(PIT.size.x + 0.6, 3.6, 0.2), Vector3(cx, 2.15, z0 + 0.1))
	b.add_child(MF.box(Vector3(PIT.size.x + 0.4, 0.5, 0.05), MF.hazard(), Vector3(cx, 3.6, z0 + 0.18)))
	var title := MF.label("WASTE SHREDDER  UNIT 01", 90, Color("d8c890"))
	title.position = Vector3(cx, 2.8, z0 + 0.18)
	b.add_child(title)
	var warn := MF.label("DANGER - DO NOT ENTER PIT\nROTATING CUTTERS BELOW", 48, Color("c04030"))
	warn.position = Vector3(cx, 2.0, z0 + 0.18)
	b.add_child(warn)
	for sx in [x0 - 0.45, x1 + 0.45]:
		var lm := MF.sphere(0.14, MF.mat(Color("ff8a20"), 0.4, 0.0, Color("ff8a20"), 3.0), Vector3(sx, 4.8, z0 - 0.3))
		b.add_child(lm)
		var ol := OmniLight3D.new()
		ol.light_color = Color("ff8a30")
		ol.light_energy = 1.2
		ol.omni_range = 7.0
		ol.position = Vector3(sx, 4.8, z0 + 0.2)
		b.add_child(ol)
		_warn_lights.append([lm, ol])
	_beacon_pivot = Node3D.new()
	_beacon_pivot.position = Vector3(cx, 4.65, z0 - 0.3)
	b.add_child(_beacon_pivot)
	_beacon_pivot.add_child(MF.cyl(0.18, 0.2, 0.3, MF.mat(Color("ffa020"), 0.3, 0.0, Color("ffa020"), 2.0), Vector3(0, 0.15, 0)))
	_beacon = SpotLight3D.new()
	_beacon.light_color = Color("ff9020")
	_beacon.light_energy = 6.0
	_beacon.spot_range = 30.0
	_beacon.spot_angle = 18.0
	_beacon.position.y = 0.2
	_beacon.rotation.x = -0.25
	_beacon_pivot.add_child(_beacon)
	# work light hanging over the pit
	var cl := OmniLight3D.new()
	cl.light_color = Color("d0c8a0")
	cl.light_energy = 1.8
	cl.omni_range = 7.0
	cl.position = Vector3(cx, 3.8, cz)
	add_child(cl)
	# safety railings on the sides (the front is open so you can dump into it)
	for sx in [x0 - 0.35, x1 + 0.35]:
		for zz in [z0 + 0.2, cz, z1 - 0.2]:
			add_child(MF.box(Vector3(0.07, 1.1, 0.07), MF.mat(Color("c8a020"), 0.5, 0.5), Vector3(sx, 0.55, zz)))
		add_child(MF.box(Vector3(0.06, 0.06, PIT.size.y), MF.mat(Color("c8a020"), 0.5, 0.5), Vector3(sx, 1.1, cz)))
		add_child(MF.box(Vector3(0.05, 0.05, PIT.size.y), MF.mat(Color("c8a020"), 0.5, 0.5), Vector3(sx, 0.6, cz)))
		_add_box_col(body, Vector3(0.12, 1.15, PIT.size.y), Vector3(sx, 0.58, cz))
	# --- drive: electric motor + gearbox on the deck beside the pit ---
	var motor_x := x0 - 1.6
	b.add_child(MF.box(Vector3(1.5, 1.3, 2.4), MF.green_metal(), Vector3(motor_x, 0.65, cz)))
	var motor := MF.cyl(0.55, 0.55, 1.6, MF.mat(Color("2a4a6a"), 0.5, 0.6), Vector3(motor_x - 1.4, 0.65, cz), 14)
	motor.rotation.z = PI / 2
	b.add_child(motor)
	for k in 6:
		var fin := MF.cyl(0.6, 0.6, 0.05, metal, Vector3(motor_x - 0.8 - k * 0.24, 0.65, cz), 14)
		fin.rotation.z = PI / 2
		b.add_child(fin)
	b.add_child(MF.box(Vector3(0.7, 0.5, 0.6), MF.mat(Color("2a2a28"), 0.7), Vector3(motor_x - 1.4, 1.4, cz)))
	var mlbl := MF.label("400 kW", 40, Color("c8c090"))
	mlbl.position = Vector3(motor_x - 1.4, 0.65, cz + 0.57)
	b.add_child(mlbl)
	_add_box_col(body, Vector3(3.2, 1.4, 2.4), Vector3(motor_x - 0.7, 0.7, cz))
	# exhaust stack rising from below the deck behind the gantry
	b.add_child(MF.cyl(0.45, 0.55, 8.0, rust, Vector3(x1 + 1.3, 4.0, z0 - 1.4), 12))
	b.add_child(MF.cyl(0.55, 0.55, 0.3, metal, Vector3(x1 + 1.3, 8.0, z0 - 1.4), 12))
	_add_box_col(body, Vector3(1.1, 8.0, 1.1), Vector3(x1 + 1.3, 4.0, z0 - 1.4))
	var duct := MF.cyl(0.3, 0.3, 1.6, rust, Vector3(x1 + 0.6, 0.3, z0 - 1.4), 10)
	duct.rotation.z = PI / 2
	b.add_child(duct)
	# particles: sparks and blood mist kick up out of the pit
	_sparks = CPUParticles3D.new()
	_sparks.amount = 50
	_sparks.lifetime = 0.8
	_sparks.emitting = false
	_sparks.position = Vector3(cx, SHAFT_Y + 0.3, cz)
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 25.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 6.5
	_sparks.gravity = Vector3(0, -9.8, 0)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(1.3, 0.1, 0.8)
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	sm.material = MF.mat(Color("ffb040"), 0.5, 0.0, Color("ffb040"), 4.0)
	_sparks.mesh = sm
	add_child(_sparks)
	_smoke = CPUParticles3D.new()
	_smoke.amount = 30
	_smoke.lifetime = 5.0
	_smoke.position = Vector3(x1 + 1.3, 8.2, z0 - 1.4)
	_smoke.direction = Vector3(0.3, 1, 0)
	_smoke.spread = 15.0
	_smoke.initial_velocity_min = 1.0
	_smoke.initial_velocity_max = 2.0
	_smoke.gravity = Vector3(0.4, 0.3, 0)
	_smoke.scale_amount_min = 1.0
	_smoke.scale_amount_max = 3.0
	var smm := SphereMesh.new()
	smm.radius = 0.5
	smm.height = 1.0
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.25, 0.25, 0.22, 0.25)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smm.material = smat
	_smoke.mesh = smm
	add_child(_smoke)
	# audio
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.streams["grinder"]
	_hum.unit_size = 6.0
	_hum.max_distance = 70.0
	_hum.volume_db = -4.0
	_hum.bus = "SFX"
	_hum.position = Vector3(cx, -1.0, cz)
	add_child(_hum)
	_hum.play()
	_load_snd = AudioStreamPlayer3D.new()
	_load_snd.stream = Sfx.streams["grind_load"]
	_load_snd.unit_size = 5.0
	_load_snd.max_distance = 60.0
	_load_snd.volume_db = -60.0
	_load_snd.bus = "SFX"
	_load_snd.position = Vector3(cx, -1.5, cz)
	add_child(_load_snd)
	_load_snd.play()
	_chute_top = Vector3(cx, 0.6, cz)
	# control panel at the pit's front corner
	panel = GrinderPanel.new()
	panel.grinder = self
	panel.position = Vector3(x1 + 1.3, 0, z1 + 0.6)
	panel.rotation.y = -0.5
	add_child(panel)

## Walking into the pit: the cutters catch you and the machine throws you back out.
func _pit_check() -> void:
	var pl = get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	var lp: Vector3 = to_local(pl.global_position)
	if lp.y < -0.9 and PIT.grow(0.2).has_point(Vector2(lp.x, lp.z)):
		pl.global_position = to_global(Vector3(PIT.position.x + PIT.size.x / 2.0, 0.3, PIT.end.y + 1.6))
		pl.velocity = Vector3(0, 3, 4)
		if pl.has_method("shake"):
			pl.shake(1.2)
		Sfx.play("crunch", 2.0, 0.0)
		Sfx.play("alarm", -8.0, 0.0)
		Game.say("You fell into the shredder pit. The emergency stop kicked in. Barely.", Color("ff5040"))

func _add_box_col(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)

func _refresh_chambers() -> void:
	var want: int = Game.stats["chambers"] - 1
	while _chambers.size() < want:
		var k := _chambers.size()
		var side := -1.0 if k % 2 == 0 else 1.0
		var offset = 0.9 + floor(k / 2.0) * 1.75
		var c := Node3D.new()
		c.position = Vector3(side * offset, 0, -4.6)
		c.add_child(MF.box(Vector3(1.5, 3.2, 3.2), MF.green_metal(), Vector3(0, 1.6, 0)))
		c.add_child(MF.box(Vector3(1.6, 0.25, 3.3), MF.metal(), Vector3(0, 3.3, 0)))
		var win := MF.box(Vector3(1.0, 0.6, 0.05), MF.mat(Color("ff7a20"), 0.3, 0.0, Color("ff6a10"), 2.5), Vector3(0, 2.0, 1.62))
		c.add_child(win)
		var pipe := MF.cyl(0.18, 0.18, 2.6, MF.metal(), Vector3(0, 2.8, 2.0), 8)
		pipe.rotation.x = PI / 2
		c.add_child(pipe)
		var lbl := MF.label("CHAMBER %02d" % (k + 2), 60, Color("c8c090"))
		lbl.position = Vector3(0, 2.9, 1.64)
		c.add_child(lbl)
		var body := StaticBody3D.new()
		c.add_child(body)
		_add_box_col(body, Vector3(1.5, 3.4, 3.2), Vector3(0, 1.7, 0))
		add_child(c)
		_chambers.append(c)
		c.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(c, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

# ---- Extra Cutter Blades: big serrated saws welded between the discs, one per level ----
var _throat_x := 1.5
var _extra_blades: Array = []

func _refresh_blades() -> void:
	var want := int(Game.stats.get("extra_blades", 0))
	while _extra_blades.size() < want and not _rollers.is_empty():
		var j := _extra_blades.size()
		var sh: Node3D = _rollers[j % _rollers.size()]
		var slot := j / _rollers.size()
		var dx := -_throat_x + 0.4 + slot * 0.795 + (0.265 if (j % 2) == 1 else 0.0)
		dx = clampf(dx, -_throat_x + 0.2, _throat_x - 0.2)
		var saw := Node3D.new()
		saw.position.x = dx
		var plate := MF.cyl(0.5, 0.5, 0.035, MF.mat(Color("8a5a3a"), 0.4, 0.8), Vector3.ZERO, 16)
		plate.rotation.z = PI / 2
		saw.add_child(plate)
		var gore := MF.wet(Color("5a0c0a"), 0.25)
		var edge := MF.mat(Color("b0aca0"), 0.25, 0.95)
		for t in 14:
			var piv := Node3D.new()
			piv.rotation.x = TAU * t / 14.0
			var tooth := MF.box(Vector3(0.04, 0.14, 0.11), gore if t % 4 == 0 else edge, Vector3(0, 0.55, 0.03))
			tooth.rotation.x = 0.6
			piv.add_child(tooth)
			saw.add_child(piv)
		sh.add_child(saw)
		_extra_blades.append(saw)
		if j > 0 or is_inside_tree():
			saw.scale = Vector3.ONE * 0.05
			create_tween().tween_property(saw, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)

func running() -> bool:
	return Game.power_on and not jammed

func space_left() -> int:
	return maxi(0, int(Game.stats["input_cap"]) - queue.size())

## Accept items into the hopper; returns how many were accepted.
func add_items(ids: Array, from := Vector3.INF, basis := Basis()) -> int:
	var n := mini(ids.size(), space_left())
	for i in n:
		var id: String = ids[i]
		queue.append(id)
		var m := MF.item_mesh(id)
		add_child(m)
		var target := Vector3(randf_range(-1.2, 1.2), SHAFT_Y + 0.45 + min(_hopper_nodes.size(), 16) * 0.05, PIT.position.y + PIT.size.y / 2.0 + randf_range(-0.9, 0.9))
		var start := to_local(from) if from != Vector3.INF else _chute_top + Vector3(0, 0.5, 0.5)
		m.position = start
		if from != Vector3.INF:
			# keep the caught item exactly as it landed, then it is pulled into the teeth
			m.basis = global_basis.inverse() * basis * m.basis
		else:
			m.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var tw := create_tween()
		tw.tween_property(m, "position", target, 0.35 + i * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_hopper_nodes.append(m)
	if n > 0:
		Sfx.play_at("drop", global_position + _chute_top, -4.0)
	return n

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	_check_mouth(delta)
	_time += delta
	var on := running()
	var chambers: int = Game.stats["chambers"]
	# fill free slots
	if on:
		while slots.size() < chambers and not queue.is_empty():
			var id: String = queue.pop_front()
			var node: Node3D = _hopper_nodes.pop_front() if not _hopper_nodes.is_empty() else null
			var w := float(ItemDB.ITEMS[id]["weight"])
			# big heavy things take longer to chew through
			var dur := (0.9 + pow(w, 0.75) * 0.35) / maxf(0.05, Game.grind_speed())
			slots.append({"id": id, "t": 0.0, "dur": dur, "node": node})
			if node and dur > 0.3:
				var tw := create_tween()
				tw.tween_property(node, "position", Vector3(randf_range(-1.0, 1.0), SHAFT_Y + 0.35, PIT.position.y + PIT.size.y / 2.0 + randf_range(-0.3, 0.3)), 0.25)
	# Blood Overdrive burns the generator's plasma only while the cutters are chewing
	if on and not slots.is_empty() and Game.overdrive():
		Game.state["gen_fuel"] = maxf(0.0, float(Game.state["gen_fuel"]) - float(Game.stats["fuel_burn"]) * delta)
	# advance slots
	var done: Array = []
	for s in slots:
		if on:
			s["t"] += delta
		var node: Node3D = s["node"]
		if node and is_instance_valid(node):
			var f: float = clampf(s["t"] / s["dur"], 0.0, 1.0)
			node.scale = Vector3.ONE * lerpf(1.0, 0.1, f) * (1.0 + sin(_time * 50.0) * 0.08)
			node.position.y = lerpf(SHAFT_Y + 0.35, SHAFT_Y - 0.2, f)
			node.rotation.x += delta * 12.0
			s["bits_t"] = float(s.get("bits_t", 0.0)) - delta
			if on and s["bits_t"] <= 0.0:
				s["bits_t"] = 0.25
				_burst(node.global_position + Vector3(0, 0.2, 0), _bits_color(s["id"]), 6, 0.35)
		if s["t"] >= s["dur"]:
			done.append(s)
	for s in done:
		slots.erase(s)
		_finish(s)
	# visuals
	var load := float(slots.size()) / maxf(1.0, chambers)
	var spin = (6.0 + load * 6.0) * Game.grind_speed() if on else 0.0
	for i in _rollers.size():
		_rollers[i].rotation.x += delta * spin * (1.0 if i == 0 else -1.0)
	_sparks.emitting = on and not slots.is_empty()
	_smoke.emitting = on
	_beacon_pivot.visible = Game.power_on
	_beacon_pivot.rotation.y += delta * (6.0 if jammed else 2.5)
	_beacon.light_color = Color("ff2a20") if jammed else Color("ff9020")
	for wl in _warn_lights:
		if wl[0] == null:
			wl[1].light_energy = (2.0 + load * 2.5 + randf() * 0.4) if Game.power_on else 0.0
			continue
		var flick := 1.0
		if jammed:
			flick = 1.0 if fmod(_time, 0.5) < 0.25 else 0.0
		elif randf() < 0.03:
			flick = 0.2
		wl[1].light_energy = 1.2 * flick if Game.power_on else 0.0
		wl[1].light_color = Color("ff2020") if jammed else Color("ff8a30")
	_shake = lerpf(_shake, load if on else 0.0, delta * 4.0)
	_body_root.position = Vector3(sin(_time * 37.0), sin(_time * 53.0), 0) * 0.012 * _shake
	_pit_check()
	_hum.volume_db = lerpf(_hum.volume_db, -4.0 if on else -60.0, delta * 2.0)
	_load_snd.volume_db = lerpf(_load_snd.volume_db, (-14.0 + load * 10.0) if on and not slots.is_empty() else -60.0, delta * 6.0)
	_hum.pitch_scale = 0.9 + 0.15 * load + 0.1 * minf(2.0, Game.grind_speed() - 1.0) * 0.5

func _finish(s: Dictionary) -> void:
	var id: String = s["id"]
	var node = s["node"]
	if node and is_instance_valid(node):
		_burst(node.global_position, _bits_color(id), 18, 0.8)
		node.queue_free()
	var bonus := Game.streak_hit()
	var value := Game.item_value(id) * (1.0 + bonus)
	Game.add_money(value)
	Game.state["processed"] += 1
	processed.emit(id, value)
	var txt := "+" + Game.money_str(value)
	if Game.streak >= 2 and bonus > 0.0:
		txt += "  x%d" % Game.streak
	_popup(txt, ItemDB.rarity_color(id))
	_collect_plasma(id)
	Sfx.play_at("crunch", global_position + Vector3(0, -1, 0.5), -4.0, 0.2)
	if ItemDB.rarity_index(id) >= 2:
		Sfx.play_at("cash", global_position + Vector3(0, 1, 2), -2.0, 0.0)

## Organs and blood spray red, everything else spits shreds of its own colour.
## The cutters squeeze the plasma out and the drain valves pipe it to the tanks.
var _plasma_hint := false

func _collect_plasma(id: String) -> void:
	var l := ItemDB.plasma(id) * float(Game.stats.get("plasma_mult", 1.0))
	if l <= 0.0:
		return
	if not Game.stats["plasma_drain"]:
		# no tank or no drain line bought yet: it runs off into the pit
		if not _plasma_hint and l >= 1.0:
			_plasma_hint = true
			Game.say("Plasma blood runs off the cutters into the pit. Buy a Plasma Tank and the Grinder Drain Line to keep it.", Color("ff7070"))
		return
	var got := Game.add_plasma(l)
	Game.state["plasma_total"] = float(Game.state.get("plasma_total", 0.0)) + got
	var tanks := get_tree().get_first_node_in_group("plasma_tanks")
	if tanks and got > 0.0:
		tanks.pulse(1.0)
	if got > 0.0 and l >= 1.0:
		_popup("+%.1f L plasma" % got, Color("ff4040"))

func _bits_color(id: String) -> Color:
	var d: Dictionary = ItemDB.ITEMS[id]
	if d["cat"] in ["Organs", "Biological"]:
		return Color("7a0c0a")
	return d.get("color", Color("808080"))

## A one-shot spray of shredded bits flying up out of the cutters.
func _burst(at: Vector3, color: Color, amount: int, power: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 35.0
	p.initial_velocity_min = 2.0 * power
	p.initial_velocity_max = 5.0 * power
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.03, 0.05)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	bm.material = mat
	p.mesh = bm
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func _popup(text: String, color: Color) -> void:
	var l := MF.label(text, 72, color, 10)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(randf_range(-1.0, 1.0), 1.0, PIT.position.y + PIT.size.y / 2.0 + 0.5)
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", 3.6, 1.6)
	tw.tween_property(l, "modulate:a", 0.0, 1.6).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)

func jam() -> void:
	if jammed:
		return
	jammed = true
	Game.say("GRINDER JAMMED - clear it at the control panel", Color("ff5040"))
	Sfx.play_at("clank", global_position + Vector3(0, 1, 2), 4.0, 0.0)
	Sfx.play("alarm", -6.0, 0.0)

func unjam() -> void:
	if not jammed:
		return
	jammed = false
	Sfx.play_at("power_up", global_position, 0.0, 0.0)
	Game.say("Grinder running again.", Color("a0d080"))

# ---- hopper interaction (the grinder root is the hopper target) ----
## Nothing to click: throw things in (LMB), drop them in from your bag (G) or fire them
## in with the Suction Pack (Q). Gravity does the rest.
func interact_prompt(_player) -> String:
	var cap: int = Game.stats["input_cap"]
	var status := "[color=#807060](shredding %d/%d)[/color]" % [queue.size(), cap]
	if space_left() == 0:
		return "[color=#c06040]Cutters full[/color] %s" % status
	return "Shredder pit %s - throw waste in, or stand at the edge and drop it from your bag [G]" % status

func interact_hold_time(_player) -> float:
	return -1.0

## Old click-to-dump, kept for tests and tools: puts the bag's grindable items straight in.
func interact(player) -> void:
	var items: Array = Game.state["inventory"].filter(func(i): return Game.grindable(i))
	var kept: Array = Game.state["inventory"].filter(func(i): return not Game.grindable(i))
	if not kept.is_empty():
		Game.say("You keep %d untested syringe(s) out of the grinder. Test them on the subject first." % kept.size(), Color("40ffb0"))
	if items.is_empty():
		return
	# feed the most valuable first so a full hopper keeps junk, not treasure, in your bag
	items.sort_custom(func(a, b): return Game.item_value(a) > Game.item_value(b))
	var accepted := add_items(items, player.hand_position())
	Game.state["inventory"] = items.slice(accepted) + kept
	Game.inventory_changed.emit()
	player.play_throw()
	if accepted < items.size():
		Game.say("Hopper full. %d item(s) left in your bag." % (items.size() - accepted), Color("c0a060"))
