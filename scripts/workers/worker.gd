class_name Worker
extends Node3D
## A helper monster you bought: rusted machine parts and human flesh. There are no other people down
## here. Roles: collector, loader, sorter, mechanic. They only act while the game is
## running (no offline work).

var role := "collector"
var world: Node
var speed := 2.4
var carried: Array = []
var _state := "idle"
var _target_pos := Vector3.ZERO
var _target_node: Node = null
var _timer := 0.0
var _walk_t := 0.0
var _rig: Dictionary
var _anim_work := false
var _label: Label3D

const COLORS := {"collector": Color("b07060"), "loader": Color("8a3a30"), "sorter": Color("c0a090"), "mechanic": Color("6a4a5a")}
const EYES := {"collector": Color("ff3a1a"), "loader": Color("ff3a1a"), "sorter": Color("d0ff60"), "mechanic": Color("ffb030")}
var _servo_t := 0.0
var _scan_t := 0.0

func _ready() -> void:
	_rig = MF.flesh_thing(COLORS[role], EYES[role], 1.25 if role == "loader" else 1.0)
	add_child(_rig["root"])
	_label = MF.label(role.to_upper(), 22, Color(0.85, 0.55, 0.5, 0.35), 4)
	_label.position.y = 1.35
	_scan_t = randf() * 10.0
	_label.visibility_range_end = 7.0
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)
	_timer = randf() * 1.5

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	var spd: float = speed * Game.stats["worker_speed"]
	match role:
		"collector": _collector(delta)
		"loader": _loader(delta)
		"sorter": _sorter(delta)
		"mechanic": _mechanic(delta)
	if _state == "walk":
		_walk(delta, spd)
	_animate(delta)
	_rig["bag"].visible = carried.size() > 0 or (role == "sorter" and _anim_work)

# ---------- movement along the baked navmesh ----------
var _path := PackedVector3Array()
var _path_i := 0
var _stuck_t := 0.0
var _last_pos := Vector3.ZERO
var _repaths := 0
var _ground_t := 0.0
var _ground_y := 0.0

func _go(pos: Vector3, node: Node = null) -> void:
	_target_pos = Vector3(pos.x, world.ground_y(Vector3(pos.x, pos.y + 3.0, pos.z)), pos.z)
	_target_node = node
	_state = "walk"
	_path = PackedVector3Array()
	_path_i = 0
	_stuck_t = 0.0
	_repaths = 0
	if world.nav_ready():
		_path = NavigationServer3D.map_get_path(world.nav_map(), global_position, _target_pos, true)

func _walk(delta: float, spd: float) -> void:
	var goal := _target_pos
	if _path_i < _path.size():
		goal = _path[_path_i]
		var flat := Vector2(goal.x - global_position.x, goal.z - global_position.z)
		if flat.length() < 0.35:
			_path_i += 1
			return
	elif _path.size() > 0 or Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.4:
		_state = "arrived"
		return
	var to := goal - global_position
	var flat_to := Vector3(to.x, 0, to.z)
	var dist := flat_to.length()
	var dir := flat_to.normalized()
	var step := minf(spd * delta, dist)
	global_position += dir * step
	if dist > 0.001:
		global_position.y += to.y * step / dist
	_ground_t -= delta
	if _ground_t <= 0.0:
		_ground_t = 0.2
		_ground_y = world.ground_y(global_position + Vector3(0, 1.0, 0))
	global_position.y = lerpf(global_position.y, _ground_y, minf(1.0, delta * 8.0))
	if dir.length() > 0.1:
		basis = basis.slerp(Basis.looking_at(-dir, Vector3.UP), minf(1.0, delta * 8.0))
	_walk_t += delta * spd * 3.0
	# give up gracefully if blocked (e.g. navmesh re-baking)
	_stuck_t += delta
	if _stuck_t > 1.5:
		if global_position.distance_to(_last_pos) < 0.3:
			_repaths += 1
			if _repaths > 2 or not world.nav_ready():
				_state = "arrived"
			else:
				_path = NavigationServer3D.map_get_path(world.nav_map(), global_position, _target_pos, true)
				_path_i = 0
		_last_pos = global_position
		_stuck_t = 0.0

func _animate(delta: float) -> void:
	var walking := _state == "walk"
	# six legs scuttle in two alternating sets; the mass heaves as it breathes
	var legs: Array = _rig["legs"]
	for i in legs.size():
		var phase := 0.0 if i % 2 == 0 else PI
		legs[i].rotation.x = sin(_walk_t * 2.2 + phase) * 0.55 if walking else lerpf(legs[i].rotation.x, 0.0, minf(1.0, delta * 4.0))
	var body: Node3D = _rig["body"]
	var breath := sin(Time.get_ticks_msec() * 0.0025 + _scan_t) * 0.03
	body.position.y = (absf(sin(_walk_t * 2.2)) * 0.05) if walking else 0.0
	body.rotation.z = sin(_walk_t * 1.1) * 0.05 if walking else 0.0
	var sc: float = 1.25 if role == "loader" else 1.0
	body.scale = Vector3(sc * (1.0 + breath), sc * (1.0 - breath * 0.5), sc * (1.0 + breath))
	var t := Time.get_ticks_msec() * 0.001
	var arm: Node3D = _rig["arm"]
	var elbow: Node3D = _rig["elbow"]
	var grip := 0.0
	if _anim_work:
		# dig / sort / weld: the claw dips into the junk and closes
		var c := t * 5.5
		arm.rotation.x = lerpf(arm.rotation.x, 0.55 + sin(c) * 0.35, minf(1.0, delta * 10.0))
		elbow.rotation.x = 0.6 + sin(c + 1.2) * 0.4
		grip = 0.5 + 0.5 * sin(c - 0.6)
	elif not carried.is_empty():
		# folded back over the basket
		arm.rotation.x = lerpf(arm.rotation.x, -1.1, minf(1.0, delta * 5.0))
		elbow.rotation.x = lerpf(elbow.rotation.x, 1.9, minf(1.0, delta * 5.0))
		grip = 1.0
	else:
		arm.rotation.x = lerpf(arm.rotation.x, -0.2 + sin(t * 0.7) * 0.05, minf(1.0, delta * 3.0))
		elbow.rotation.x = lerpf(elbow.rotation.x, 0.9, minf(1.0, delta * 3.0))
	_rig["claw_l"].rotation.y = 0.35 - grip * 0.35
	_rig["claw_r"].rotation.y = -0.35 + grip * 0.35
	# the camera head: looks where it drives, and slowly scans the dark when idle
	var head: Node3D = _rig["head"]
	_scan_t += delta
	var look := 0.0 if walking else sin(_scan_t * 0.6) * 1.1 + sin(_scan_t * 1.7) * 0.2
	head.rotation.y = lerpf(head.rotation.y, look, minf(1.0, delta * 2.0))
	var eye: OmniLight3D = _rig["eye"]
	eye.light_energy = 0.0 if randf() < 0.02 else 0.35
	# wet noises now and then
	_servo_t -= delta
	if (walking or _anim_work) and _servo_t <= 0.0:
		_servo_t = randf_range(2.5, 6.0)
		Sfx.play_at("squelch", global_position, -16.0, 0.3, 14.0)

# ---------- roles ----------
func _collector(delta: float) -> void:
	match _state:
		"idle":
			_timer -= delta
			if _timer > 0.0:
				return
			var pile: GarbagePile = world.pick_pile_for_worker(global_position) if randf() < 0.35 else null
			if pile == null:
				# dig straight into the junk floor somewhere out in the pit
				var spot: Vector3 = world.random_open_point()
				set_meta("dig_pos", spot)
				_go(spot, world.field)
			else:
				var edge := pile.global_position + (global_position - pile.global_position).normalized() * (pile.radius * 0.8 + 0.6)
				_go(edge, pile)
			_state = "walk"
			set_meta("job", "pile")
		"arrived":
			if get_meta("job", "") == "pile":
				_state = "work"
				_anim_work = true
				_timer = 2.2
			elif get_meta("job", "") == "store":
				_deposit()
		"work":
			_timer -= delta * Game.stats["worker_speed"]
			if _timer > 0.0:
				return
			var pile = _target_node
			var digging: bool = pile is JunkField
			if digging:
				var got: Array = pile.worker_dig(global_position)
				if got.is_empty():
					pile = null
				for id in got:
					carried.append(id)
				Sfx.play_at("rustle", global_position, -10.0)
			elif pile and is_instance_valid(pile) and pile.contents >= 1.0:
				for id in pile.worker_search():
					carried.append(id)
				Sfx.play_at("rustle", global_position, -10.0)
			var w := 0.0
			for id in carried:
				w += float(ItemDB.ITEMS[id]["weight"])
			if w < Game.stats["worker_carry"] and pile and is_instance_valid(pile) and (digging or pile.contents >= 1.0):
				_timer = 2.2
				return
			_anim_work = false
			if carried.is_empty():
				_state = "idle"
				_timer = 1.0
				return
			set_meta("job", "store")
			_go(world.storage.global_position + Vector3(randf_range(-1, 1), 0, 1.8))
		"wait":
			_timer -= delta
			if _timer <= 0.0:
				_deposit()

func _deposit() -> void:
	# notable finds are set aside on the ground for the boss to inspect
	var keep: Array = []
	for id in carried:
		if ItemDB.rarity_index(id) >= 2 or ItemDB.ITEMS[id].get("lore", false) or not Game.grindable(id):
			var p: Vector3 = world.storage.global_position + Vector3(randf_range(-1.5, 1.5), 1.0, 2.2)
			LooseItem.spawn(get_tree().current_scene, id, p, Vector3(0, 1, 0.5))
			if ItemDB.rarity_index(id) >= 3 or ItemDB.ITEMS[id].get("lore", false):
				Game.say("A collector set aside: %s (by storage)" % Game.item_name(id), ItemDB.rarity_color(id))
		else:
			keep.append(id)
	var n: int = world.storage.deposit(keep)
	carried = keep.slice(n)
	if carried.is_empty():
		_state = "idle"
		_timer = 0.5
	else:
		_state = "wait"
		_timer = 2.0

func _loader(delta: float) -> void:
	var g: Grinder = world.grinder
	match _state:
		"idle":
			_timer -= delta
			if _timer > 0.0:
				return
			if carried.size() > 0:
				_go(g.global_position + Vector3(randf_range(-1, 1), 0, 4.0))
				set_meta("job", "feed")
			elif Game.state["storage"].size() > 0 and g.space_left() > 0:
				_go(world.storage.global_position + Vector3(0, 0, 1.8))
				set_meta("job", "take")
			else:
				_timer = 1.0
		"arrived":
			if get_meta("job", "") == "take":
				carried = world.storage.take(mini(6, g.space_left()))
				Sfx.play_at("rustle", global_position, -10.0)
				_state = "idle"
				_timer = 0.3
			else:
				var n := g.add_items(carried, global_position + Vector3(0, 1.4, 0))
				carried = carried.slice(n)
				_state = "idle"
				_timer = 0.8

func _sorter(_delta: float) -> void:
	if _state == "idle":
		var slot: int = world.get_node("Workers").workers["sorter"].find(self)
		var side := 1.0 if slot % 2 == 0 else -1.0
		_go(world.sorting_table_pos + Vector3(-0.8 + (slot / 2) * 0.8, 0, 0.95 * side))
	elif _state == "arrived":
		_state = "work"
		_anim_work = Game.power_on
		look_at(Vector3(world.sorting_table_pos.x, 0, world.sorting_table_pos.z), Vector3.UP)
		rotate_y(PI)
	elif _state == "work":
		_anim_work = Game.power_on

func _mechanic(delta: float) -> void:
	var g: Grinder = world.grinder
	if _state == "walk" and get_meta("job", "") == "patrol" and (g.jammed or not Game.power_on):
		_state = "idle"  # drop the patrol for an emergency
	match _state:
		"idle":
			if g.jammed:
				_go(g.panel.global_position + Vector3(0, 0, 1.0))
				set_meta("job", "jam")
			elif not Game.power_on:
				_go(world.generator.global_position + Vector3(2.2, 0, 2.6))
				set_meta("job", "power")
			else:
				_timer -= delta
				if _timer <= 0.0:
					_timer = 6.0
					_go(world.generator.global_position + Vector3(randf_range(-2, 2), 0, 3.5))
					set_meta("job", "patrol")
		"arrived":
			if get_meta("job", "") in ["jam", "power"]:
				_state = "work"
				_anim_work = true
				_timer = 5.0
			else:
				_state = "idle"
		"work":
			_timer -= delta * Game.stats["worker_speed"]
			if _timer <= 0.0:
				_anim_work = false
				if get_meta("job", "") == "jam":
					g.unjam()
				else:
					world.generator.restore_power()
				_state = "idle"
				_timer = 3.0
