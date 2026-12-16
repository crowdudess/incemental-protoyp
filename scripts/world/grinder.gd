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
	_refresh_chambers()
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
	bs.size = Vector3(3.0, 1.6, 2.5)
	cs.shape = bs
	cs.position = Vector3(0, 1.0, 1.75)
	_mouth.add_child(cs)
	add_child(_mouth)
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
		body.linear_velocity = Vector3(randf_range(-1, 1), 4.5, 4.0)
		return
	if add_items([id], body.global_position) > 0:
		body.remove_from_group("loose_items")
		body.queue_free()

func _check_mouth(delta: float) -> void:
	_reject_t -= delta
	_mouth_t -= delta
	if _mouth_t > 0.0:
		return
	_mouth_t = 0.4
	for b in _mouth.get_overlapping_bodies():
		_swallow(b)

func _build() -> void:
	var rust := MF.rust()
	var metal := MF.metal()
	var dark := MF.mat(Color("141412"), 0.9)
	# concrete pad
	var pad := MF.box(Vector3(16, 0.2, 13), MF.concrete(), Vector3(0, 0.1, 0.5))
	add_child(pad)
	_body_root = Node3D.new()
	add_child(_body_root)
	var b := _body_root
	# intake chute (front, waist height so the player can dump into it)
	b.add_child(MF.box(Vector3(3.2, 1.2, 0.15), rust, Vector3(0, 0.8, 3.0)))            # front lip
	b.add_child(MF.box(Vector3(0.15, 1.5, 2.6), rust, Vector3(-1.6, 0.95, 1.75)))       # side walls
	b.add_child(MF.box(Vector3(0.15, 1.5, 2.6), rust, Vector3(1.6, 0.95, 1.75)))
	b.add_child(MF.box(Vector3(3.2, 0.1, 2.6), dark, Vector3(0, 0.25, 1.75)))           # floor of chute
	var stripe := MF.box(Vector3(3.25, 0.2, 0.18), MF.hazard(), Vector3(0, 1.4, 3.02))
	b.add_child(stripe)
	# rollers inside the chute
	for i in 2:
		var r := MF.cyl(0.35, 0.35, 2.9, metal, Vector3(0, 0.6, 1.4 + i * 0.75), 10)
		r.rotation.z = PI / 2
		for k in 6:
			var tooth := MF.box(Vector3(0.08, 0.85, 0.12), MF.mat(Color("5a5a54"), 0.4, 0.8))
			tooth.position = Vector3(0, -1.2 + k * 0.48, 0)
			tooth.rotation.y = k * 0.9
			r.add_child(tooth)
		b.add_child(r)
		_rollers.append(r)
	# main housing
	b.add_child(MF.box(Vector3(5.2, 4.2, 4.0), rust, Vector3(0, 2.3, -1.4)))
	b.add_child(MF.box(Vector3(5.6, 0.4, 4.4), metal, Vector3(0, 4.5, -1.4)))
	b.add_child(MF.box(Vector3(4.0, 1.8, 0.1), MF.hazard(), Vector3(0, 3.4, 0.62)))
	var title := MF.label("WASTE PROCESSOR  UNIT 01", 90, Color("d8c890"))
	title.position = Vector3(0, 3.4, 0.7)
	b.add_child(title)
	var warn := MF.label("DANGER - DO NOT ENTER INTAKE\nAUTHORIZED PERSONNEL ONLY", 48, Color("c04030"))
	warn.position = Vector3(0, 2.3, 0.7)
	b.add_child(warn)
	# smokestack & pipes
	b.add_child(MF.cyl(0.45, 0.55, 6.0, rust, Vector3(1.8, 7.5, -2.4), 12))
	b.add_child(MF.cyl(0.55, 0.55, 0.3, metal, Vector3(1.8, 10.4, -2.4), 12))
	for i in 4:
		var p := MF.cyl(0.14, 0.14, 4.5, metal, Vector3(-2.75, 2.2, -3.0 + i * 0.6), 8)
		b.add_child(p)
		var p2 := MF.cyl(0.14, 0.14, 2.0, metal, Vector3(-2.0, 4.45, -3.0 + i * 0.6), 8)
		p2.rotation.z = PI / 2
		b.add_child(p2)
	var big_pipe := MF.cyl(0.35, 0.35, 6.0, rust, Vector3(-4.5, 1.2, -1.4), 12)
	big_pipe.rotation.x = PI / 2
	b.add_child(big_pipe)
	# output hatch at the back with shredded sludge
	b.add_child(MF.box(Vector3(1.8, 1.0, 1.4), metal, Vector3(0, 0.7, -4.1)))
	var sludge := MF.lumpy(1.6, 0.5, 9, MF.mat(Color("2a2a1e"), 0.6), 0.3)
	sludge.position = Vector3(0, 0.15, -5.6)
	add_child(sludge)
	# warning lights
	for x in [-2.4, 2.4]:
		var lm := MF.sphere(0.14, MF.mat(Color("ff8a20"), 0.4, 0.0, Color("ff8a20"), 3.0), Vector3(x, 4.85, 0.6))
		b.add_child(lm)
		var ol := OmniLight3D.new()
		ol.light_color = Color("ff8a30")
		ol.light_energy = 1.2
		ol.omni_range = 7.0
		ol.position = Vector3(x, 4.85, 1.0)
		b.add_child(ol)
		_warn_lights.append([lm, ol])
	# rotating beacon on top
	_beacon_pivot = Node3D.new()
	_beacon_pivot.position = Vector3(0, 5.0, -1.4)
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
	# interior light above chute
	var cl := OmniLight3D.new()
	cl.light_color = Color("d0c8a0")
	cl.light_energy = 1.5
	cl.omni_range = 6.0
	cl.position = Vector3(0, 2.0, 2.2)
	add_child(cl)
	# particles
	_sparks = CPUParticles3D.new()
	_sparks.amount = 40
	_sparks.lifetime = 0.6
	_sparks.emitting = false
	_sparks.position = Vector3(0, 0.9, 1.8)
	_sparks.direction = Vector3(0, 1, 0.4)
	_sparks.spread = 50.0
	_sparks.initial_velocity_min = 2.0
	_sparks.initial_velocity_max = 5.0
	_sparks.gravity = Vector3(0, -9.8, 0)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(1.2, 0.1, 0.4)
	var sm := SphereMesh.new()
	sm.radius = 0.02
	sm.height = 0.04
	sm.material = MF.mat(Color("ffb040"), 0.5, 0.0, Color("ffb040"), 4.0)
	_sparks.mesh = sm
	add_child(_sparks)
	_smoke = CPUParticles3D.new()
	_smoke.amount = 30
	_smoke.lifetime = 5.0
	_smoke.position = Vector3(1.8, 10.6, -2.4)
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
	# collision
	var body := StaticBody3D.new()
	add_child(body)
	_add_box_col(body, Vector3(3.4, 1.4, 0.3), Vector3(0, 0.7, 3.0))
	_add_box_col(body, Vector3(0.3, 1.5, 2.8), Vector3(-1.6, 0.75, 1.75))
	_add_box_col(body, Vector3(0.3, 1.5, 2.8), Vector3(1.6, 0.75, 1.75))
	_add_box_col(body, Vector3(3.2, 1.0, 2.6), Vector3(0, 0.5, 1.75))
	_add_box_col(body, Vector3(5.4, 5.0, 4.2), Vector3(0, 2.5, -1.4))
	_add_box_col(body, Vector3(2.0, 1.2, 1.6), Vector3(0, 0.6, -4.1))
	_add_box_col(body, Vector3(1.2, 10, 1.2), Vector3(1.8, 5, -2.4))
	# audio
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = Sfx.streams["grinder"]
	_hum.unit_size = 6.0
	_hum.max_distance = 70.0
	_hum.volume_db = -4.0
	_hum.position = Vector3(0, 2, 0)
	add_child(_hum)
	_hum.play()
	_load_snd = AudioStreamPlayer3D.new()
	_load_snd.stream = Sfx.streams["grind_load"]
	_load_snd.unit_size = 5.0
	_load_snd.max_distance = 60.0
	_load_snd.volume_db = -60.0
	_load_snd.position = Vector3(0, 1, 2)
	add_child(_load_snd)
	_load_snd.play()
	# control panel
	panel = GrinderPanel.new()
	panel.grinder = self
	panel.position = Vector3(3.3, 0, 3.4)
	panel.rotation.y = -0.4
	add_child(panel)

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
		var offset = 3.5 + floor(k / 2.0) * 1.7
		var c := Node3D.new()
		c.position = Vector3(side * offset, 0, -1.4)
		c.add_child(MF.box(Vector3(1.5, 3.2, 3.2), MF.green_metal(), Vector3(0, 1.8, 0)))
		c.add_child(MF.box(Vector3(1.6, 0.25, 3.3), MF.metal(), Vector3(0, 3.5, 0)))
		var win := MF.box(Vector3(0.05, 0.6, 1.2), MF.mat(Color("ff7a20"), 0.3, 0.0, Color("ff6a10"), 2.5), Vector3(side * 0.76, 2.0, 0))
		c.add_child(win)
		var pipe := MF.cyl(0.18, 0.18, offset - 2.5, MF.metal(), Vector3(-side * (offset - 2.5) / 2.0 - side * 0.75, 2.8, 0.8), 8)
		pipe.rotation.z = PI / 2
		c.add_child(pipe)
		var lbl := MF.label("CHAMBER %02d" % (k + 2), 60, Color("c8c090"))
		lbl.position = Vector3(0, 2.9, 1.62)
		c.add_child(lbl)
		var body := StaticBody3D.new()
		c.add_child(body)
		_add_box_col(body, Vector3(1.5, 3.4, 3.2), Vector3(0, 1.7, 0))
		add_child(c)
		_chambers.append(c)
		c.scale = Vector3(1, 0.01, 1)
		create_tween().tween_property(c, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func running() -> bool:
	return Game.power_on and not jammed

func space_left() -> int:
	return maxi(0, int(Game.stats["input_cap"]) - queue.size())

## Accept items into the hopper; returns how many were accepted.
func add_items(ids: Array, from := Vector3.INF) -> int:
	var n := mini(ids.size(), space_left())
	for i in n:
		var id: String = ids[i]
		queue.append(id)
		var m := MF.item_mesh(id)
		add_child(m)
		var target := Vector3(randf_range(-1.1, 1.1), 0.4 + min(_hopper_nodes.size(), 12) * 0.04, randf_range(1.9, 2.6))
		var start := to_local(from) if from != Vector3.INF else _chute_top + Vector3(0, 0.5, 0.5)
		m.position = start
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
			var dur := (0.9 + w * 0.35) / maxf(0.05, Game.stats["grind_speed"])
			slots.append({"id": id, "t": 0.0, "dur": dur, "node": node})
			if node and dur > 0.3:
				var tw := create_tween()
				tw.tween_property(node, "position", Vector3(randf_range(-0.8, 0.8), 0.75, 1.75), 0.25)
	# advance slots
	var done: Array = []
	for s in slots:
		if on:
			s["t"] += delta
		var node: Node3D = s["node"]
		if node and is_instance_valid(node):
			var f: float = clampf(s["t"] / s["dur"], 0.0, 1.0)
			node.scale = Vector3.ONE * lerpf(1.0, 0.1, f) * (1.0 + sin(_time * 50.0) * 0.08)
			node.position.y = lerpf(0.75, 0.35, f)
			node.rotation.x += delta * 12.0
		if s["t"] >= s["dur"]:
			done.append(s)
	for s in done:
		slots.erase(s)
		_finish(s)
	# visuals
	var load := float(slots.size()) / maxf(1.0, chambers)
	var spin = (6.0 + load * 6.0) * Game.stats["grind_speed"] if on else 0.0
	for i in _rollers.size():
		_rollers[i].rotation.x += delta * spin * (1.0 if i == 0 else -1.0)
	_sparks.emitting = on and not slots.is_empty()
	_smoke.emitting = on
	_beacon_pivot.visible = Game.power_on
	_beacon_pivot.rotation.y += delta * (6.0 if jammed else 2.5)
	_beacon.light_color = Color("ff2a20") if jammed else Color("ff9020")
	for wl in _warn_lights:
		var flick := 1.0
		if jammed:
			flick = 1.0 if fmod(_time, 0.5) < 0.25 else 0.0
		elif randf() < 0.03:
			flick = 0.2
		wl[1].light_energy = 1.2 * flick if Game.power_on else 0.0
		wl[1].light_color = Color("ff2020") if jammed else Color("ff8a30")
	_shake = lerpf(_shake, load if on else 0.0, delta * 4.0)
	_body_root.position = Vector3(sin(_time * 37.0), sin(_time * 53.0), 0) * 0.012 * _shake
	_hum.volume_db = lerpf(_hum.volume_db, -4.0 if on else -60.0, delta * 2.0)
	_load_snd.volume_db = lerpf(_load_snd.volume_db, (-14.0 + load * 10.0) if on and not slots.is_empty() else -60.0, delta * 6.0)
	_hum.pitch_scale = 0.9 + 0.15 * load + 0.1 * minf(2.0, Game.stats["grind_speed"] - 1.0) * 0.5

func _finish(s: Dictionary) -> void:
	var id: String = s["id"]
	var node = s["node"]
	if node and is_instance_valid(node):
		node.queue_free()
	var value := Game.item_value(id)
	Game.add_money(value)
	Game.state["processed"] += 1
	processed.emit(id, value)
	_popup("+" + Game.money_str(value), ItemDB.rarity_color(id))
	Sfx.play_at("crunch", global_position + Vector3(0, 1, 2), -6.0, 0.2)
	if ItemDB.rarity_index(id) >= 2:
		Sfx.play_at("cash", global_position + Vector3(0, 1, 2), -2.0, 0.0)
	# small chance of a jam on every processed item
	if randf() < 0.0035 * Game.stats["jam_mult"] * Game.stats["incident_mult"]:
		jam()

func _popup(text: String, color: Color) -> void:
	var l := MF.label(text, 72, color, 10)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(randf_range(-1.0, 1.0), 2.0, 2.4)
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
func interact_prompt(_player) -> String:
	var inv: int = Game.state["inventory"].filter(func(i): return Game.grindable(i)).size()
	var cap: int = Game.stats["input_cap"]
	var status := "[color=#807060](hopper %d/%d)[/color]" % [queue.size(), cap]
	if inv == 0:
		return "Grinder intake %s - carry waste here to process it" % status
	if space_left() == 0:
		return "[color=#c06040]Hopper full[/color] %s" % status
	return "[E] Dump %d item(s) into the grinder %s" % [inv, status]

func interact_hold_time(_player) -> float:
	return 0.0 if Game.state["inventory"].filter(func(i): return Game.grindable(i)).size() > 0 else -1.0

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
