class_name Player
extends CharacterBody3D
## First-person scavenger. Walk, look, dig, carry, dump. Visible hands, carried gear
## (bag -> cart -> gurney -> hauler), hold-to-interact and an inspection mode for finds.

const WALK := 4.0
const SPRINT := 6.6
const JUMP := 4.2
const GRAVITY := 14.0
const REACH := 3.3

var ui: Node
var camera: Camera3D
var head: Node3D
var hands: Node3D
var hand_l: Node3D
var hand_r: Node3D
var flashlight: SpotLight3D
var mouse_sens := 0.0022
var _invert_y := false
var _head_bob := true
var stamina := 1.0

var _pitch := 0.0
var _bob_t := 0.0
var _step_dist := 0.0
var _sway := Vector2.ZERO
var _target: Node = null
var _hold_t := 0.0
var _hold_need := 0.0
var _holding := false
var _anim := ""        # "", "reach", "throw"
var _anim_t := 0.0
var _magnet_t := 0.0
var _inspect_node: Node3D = null
var _carry_bag: MeshInstance3D
var _carts: Array = []           # index = gear tier (3..5)
var _cart_fill: MeshInstance3D
var _ray_hit_point := Vector3.ZERO
var _block := 0.0
var _held: LooseItem = null      # item carried in your hands (Lost-Bitcoin style)
var _grab_used := false
var _charging := false
var _charge_t := 0.0
var _drop_t := 0.0
var _suck_t := 0.0
var _shoot_t := 0.0
var _suck_snd := 0.0

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.45
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	head = Node3D.new()
	head.position.y = 1.65
	add_child(head)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.near = 0.05
	camera.far = 400.0
	head.add_child(camera)
	camera.current = true
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color("fff0d0")
	flashlight.light_energy = 3.0
	flashlight.spot_range = 22.0
	flashlight.spot_angle = 28.0
	flashlight.spot_attenuation = 1.2
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.25, -0.15, 0)
	camera.add_child(flashlight)
	_build_hands()
	_build_carts()
	Game.inventory_changed.connect(_update_carry_visual)
	Game.stats_changed.connect(_update_carry_visual)
	_update_carry_visual()

# ---------------- hands & gear ----------------
func _build_hands() -> void:
	hands = Node3D.new()
	camera.add_child(hands)
	var sleeve := MF.mat(Color("2e3a28"), 0.95)
	var glove := MF.mat(Color("b89a2a"), 0.6)
	for side in [-1, 1]:
		var h := Node3D.new()
		h.position = Vector3(0.26 * side, -0.28, -0.42)
		var arm := MF.capsule(0.055, 0.45, sleeve, Vector3(0, 0, 0.18))
		arm.rotation.x = PI / 2
		h.add_child(arm)
		var palm := MF.box(Vector3(0.09, 0.04, 0.11), glove, Vector3(0, 0, -0.06))
		h.add_child(palm)
		for f in 4:
			var finger := MF.box(Vector3(0.018, 0.022, 0.06), glove, Vector3(-0.033 + f * 0.022, -0.005, -0.14))
			finger.rotation.x = 0.3
			h.add_child(finger)
		var thumb := MF.box(Vector3(0.02, 0.022, 0.05), glove, Vector3(-0.055 * side, 0.0, -0.08))
		thumb.rotation.y = 0.6 * side
		h.add_child(thumb)
		h.rotation = Vector3(0.15, -0.1 * side, 0)
		for c in h.get_children():
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hands.add_child(h)
		if side < 0:
			hand_l = h
		else:
			hand_r = h
	_carry_bag = MF.lumpy(0.16, 0.2, 3, MF.bag(), 0.4)
	_carry_bag.position = Vector3(0.02, -0.16, -0.05)
	_carry_bag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand_l.add_child(_carry_bag)

func _build_carts() -> void:
	_carts.resize(6)
	var root := Node3D.new()
	root.position = Vector3(0, 0, -1.15)
	add_child(root)
	# tier 3: shopping cart
	var cart := Node3D.new()
	var wire := MF.mat(Color("8a8a84"), 0.4, 0.8)
	cart.add_child(MF.box(Vector3(0.6, 0.04, 0.9), wire, Vector3(0, 0.5, 0)))
	for x in [-0.3, 0.3]:
		cart.add_child(MF.box(Vector3(0.03, 0.5, 0.9), MF.chainlink(), Vector3(x, 0.75, 0)))
	cart.add_child(MF.box(Vector3(0.6, 0.5, 0.03), MF.chainlink(), Vector3(0, 0.75, -0.45)))
	cart.add_child(MF.box(Vector3(0.7, 0.04, 0.04), MF.mat(Color("8a1a1a")), Vector3(0, 1.0, 0.52)))
	for x in [-0.25, 0.25]:
		for z in [-0.4, 0.4]:
			cart.add_child(MF.cyl(0.015, 0.015, 0.45, wire, Vector3(x, 0.25, z)))
			cart.add_child(MF.sphere(0.05, MF.mat(Color("111111")), Vector3(x, 0.05, z)))
	_carts[3] = cart
	# tier 4: hospital gurney
	var gur := Node3D.new()
	gur.add_child(MF.box(Vector3(0.7, 0.12, 1.4), MF.mat(Color("8a9a9a"), 0.6), Vector3(0, 0.75, -0.2)))
	gur.add_child(MF.box(Vector3(0.66, 0.06, 1.36), MF.mat(Color("5a6a5a"), 0.9), Vector3(0, 0.84, -0.2)))
	gur.add_child(MF.box(Vector3(0.7, 0.04, 0.04), wire, Vector3(0, 1.0, 0.52)))
	for x in [-0.3, 0.3]:
		for z in [-0.8, 0.4]:
			gur.add_child(MF.cyl(0.02, 0.02, 0.7, wire, Vector3(x, 0.38, z)))
			gur.add_child(MF.sphere(0.06, MF.mat(Color("111111")), Vector3(x, 0.06, z)))
	_carts[4] = gur
	# tier 5: industrial hauler
	var hl := Node3D.new()
	var yel := MF.mat(Color("b08a1c"), 0.7, 0.3)
	hl.add_child(MF.box(Vector3(0.85, 0.42, 1.3), yel, Vector3(0, 0.42, -0.45)))
	hl.add_child(MF.box(Vector3(0.87, 0.06, 1.32), MF.hazard(), Vector3(0, 0.62, -0.45)))
	for xx in [-0.4, 0.4]:
		hl.add_child(MF.box(Vector3(0.04, 0.45, 0.04), MF.mat(Color("1a1a1a")), Vector3(xx, 0.8, 0.3)))
	hl.add_child(MF.box(Vector3(0.84, 0.05, 0.05), MF.mat(Color("1a1a1a")), Vector3(0, 1.02, 0.3)))
	for x in [-0.45, 0.45]:
		for z in [-0.8, 0.2]:
			var w := MF.cyl(0.15, 0.15, 0.12, MF.mat(Color("111111")), Vector3(x, 0.15, z))
			w.rotation.z = PI / 2
			hl.add_child(w)
	_carts[5] = hl
	for t in [3, 4, 5]:
		_carts[t].visible = false
		root.add_child(_carts[t])
	_cart_fill = MF.lumpy(0.4, 0.35, 21, MF.junk(), 0.4)
	_cart_fill.position = Vector3(0, 0.85, -0.2)
	root.add_child(_cart_fill)

func _update_carry_visual() -> void:
	if not Game.stats.has("gear_tier"):
		return
	var tier: int = Game.stats["gear_tier"]
	var f := clampf(Game.inv_weight() / maxf(1.0, Game.stats["carry_cap"]), 0.0, 1.0)
	var has_items: bool = Game.state["inventory"].size() > 0
	for t in [3, 4, 5]:
		_carts[t].visible = tier == t
	_cart_fill.visible = tier >= 3 and has_items
	_cart_fill.scale = Vector3(1.0 + (tier - 3) * 0.3, maxf(0.1, f), 1.0 + (tier - 3) * 0.3)
	_cart_fill.position = Vector3(0, [0.55, 0.85, 0.6][tier - 3] if tier >= 3 else 0.55, -0.3)
	_carry_bag.visible = tier in [1, 2] and has_items
	_carry_bag.scale = Vector3.ONE * (0.6 + f * (0.8 if tier == 1 else 1.3))
	hand_l.visible = true

# ---------------- input ----------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _inspect_node:
			_inspect_node.rotate_y(event.relative.x * 0.01)
			_inspect_node.rotate_x(event.relative.y * 0.01)
			return
		rotate_y(-event.relative.x * mouse_sens)
		_pitch = clampf(_pitch - event.relative.y * mouse_sens * (-1.0 if _invert_y else 1.0), -1.45, 1.45)
		head.rotation.x = _pitch
		_sway += event.relative * 0.0004
	if event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible
		Sfx.play("click", -6.0)

func _apply_settings() -> void:
	mouse_sens = float(Settings.get_v("mouse_sens"))
	_invert_y = Settings.get_v("invert_y")
	_head_bob = Settings.get_v("head_bob")
	camera.fov = float(Settings.get_v("fov"))

func frozen() -> bool:
	return ui != null and ui.is_modal()

func _physics_process(delta: float) -> void:
	if Game.paused_world:
		return
	var input := Vector2.ZERO
	if not frozen() and _inspect_node == null:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var weight_f := clampf(Game.inv_weight() / maxf(1.0, Game.stats["carry_cap"]), 0.0, 1.0)
	var sprinting := Input.is_action_pressed("sprint") and input.length() > 0.1 and stamina > 0.05 and not frozen()
	stamina = clampf(stamina + (-0.18 if sprinting else 0.12) * delta, 0.0, 1.0)
	var speed = (SPRINT if sprinting else WALK) * Game.stats["move_speed"] * (1.0 - weight_f * 0.3)
	if _holding:
		speed *= 0.2
	speed *= held_speed_factor()
	var accel := 10.0 if is_on_floor() else 3.0
	velocity.x = lerpf(velocity.x, dir.x * speed, accel * delta)
	velocity.z = lerpf(velocity.z, dir.z * speed, accel * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump") and not frozen():
		velocity.y = JUMP
	move_and_slide()
	_carry_held(delta)
	# footsteps & head bob
	var hv := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hv > 0.5:
		_bob_t += delta * hv * 1.9
		_step_dist += hv * delta
		if _step_dist > (2.0 if sprinting else 1.6):
			_step_dist = 0.0
			Sfx.play("footstep", -8.0 + (2.0 if sprinting else 0.0), 0.15)
	else:
		_bob_t = lerpf(_bob_t, roundf(_bob_t / PI) * PI, delta * 5.0)
	var bob_amt := minf(1.0, hv / 4.0) * (1.0 if _head_bob else 0.0)
	head.position.y = 1.65 + sin(_bob_t * 2.0) * 0.035 * bob_amt
	head.position.x = cos(_bob_t) * 0.025 * bob_amt
	# keep inside the map
	global_position.x = clampf(global_position.x, -61.0, 61.0)
	global_position.z = clampf(global_position.z, -49.0, 57.0)
	if global_position.y < JunkField.BASE - 6.0:
		global_position = Vector3(0, 0.5, 14)
		velocity = Vector3.ZERO
	# the end of the intro fall
	if not Game.state.get("intro_done", false) and is_on_floor() and get_parent().has_method("intro_landed"):
		get_parent().intro_landed()

## Camera shake (landing, chute impacts). Decays on its own.
var _shake := 0.0
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func _process(delta: float) -> void:
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.5)
		camera.h_offset = randf_range(-1, 1) * _shake * 0.08
		camera.v_offset = randf_range(-1, 1) * _shake * 0.08
	if Game.paused_world:
		return
	_animate_hands(delta)
	if _inspect_node:
		_inspect_node.rotate_y(delta * 0.3)
		return
	if frozen():
		_cancel_hold()
		ui.set_prompt("")
		return
	_update_target()
	_handle_grab()
	if held() == null:
		_update_interaction(delta)
	_suction(delta)
	_drop_input(delta)

# ---------------- interaction ----------------
func _update_target() -> void:
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	q.exclude = [get_rid()] if held() == null else [get_rid(), held().get_rid()]
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	var t: Node = null
	if hit:
		_ray_hit_point = hit["position"]
		var n: Node = hit["collider"]
		while n and not n.has_method("interact_prompt"):
			n = n.get_parent()
		t = n
	if t != _target:
		_cancel_hold()
		_target = t
	var prompt := ""
	if _target and is_instance_valid(_target):
		prompt = _target.interact_prompt(self)
	ui.set_prompt(prompt)

func _update_interaction(delta: float) -> void:
	if _block > 0.0:
		_block -= delta
		return
	if _target == null or not is_instance_valid(_target):
		_cancel_hold()
		return
	var use_pressed := Input.is_action_just_pressed("interact") or (Input.is_action_just_pressed("grab") and not _grab_used)
	if use_pressed:
		var need: float = _target.interact_hold_time(self)
		if need == 0.0:
			_target.interact(self)
		elif need > 0.0:
			_holding = true
			_hold_need = need
			_hold_t = 0.0
	if _holding:
		if not (Input.is_action_pressed("interact") or (Input.is_action_pressed("grab") and _held == null)):
			_cancel_hold()
			return
		_hold_t += delta
		ui.set_hold(_hold_t / _hold_need)
		if fmod(_hold_t, 0.45) < delta and _target is GarbagePile:
			Sfx.play("rustle", -10.0, 0.3)
		if _hold_t >= _hold_need:
			_target.interact(self)
			# keep holding to keep digging
			var need: float = _target.interact_hold_time(self) if is_instance_valid(_target) else -1.0
			if need > 0.0:
				_hold_t = 0.0
				_hold_need = need
			else:
				_cancel_hold()

func _cancel_hold() -> void:
	_holding = false
	_hold_t = 0.0
	if ui:
		ui.set_hold(-1.0)

# ---------------- hands: grab, carry, throw ----------------
const HOLD_DIST := 1.5

func held() -> LooseItem:
	return _held if _held != null and is_instance_valid(_held) else null

func _handle_grab() -> void:
	_grab_used = false
	var h := held()
	if h:
		var heavy := h.too_heavy()
		var tag := h._weight_tag()
		if h.is_can():
			_handle_can(h)
			if _grab_used:
				return
		elif heavy:
			ui.set_prompt("Dragging  [LMB/RMB] Let go   [color=%s]%s[/color]  %s" % [ItemDB.rarity_color(h.item_id).to_html(false), Game.item_name(h.item_id), tag])
		else:
			ui.set_prompt("[Hold LMB] Throw harder  [E] Bag it  [RMB] Drop   [color=%s]%s[/color]  %s" % [ItemDB.rarity_color(h.item_id).to_html(false), Game.item_name(h.item_id), tag])
		if Input.is_action_just_pressed("grab"):
			_grab_used = true
			if heavy:
				release_held(Vector3.ZERO)
			else:
				_charging = true
				_charge_t = 0.0
		elif _charging:
			_grab_used = true
			_charge_t += get_process_delta_time()
			ui.set_hold(throw_charge())
			if not Input.is_action_pressed("grab"):
				throw_held(throw_charge())
		elif Input.is_action_just_pressed("suck"):
			release_held(Vector3.ZERO)
			_grab_used = true
		elif Input.is_action_just_pressed("interact") and not h.is_can():
			var li := h
			release_held(Vector3.ZERO)
			pick_up(li)
			_block = 0.1
		return
	_charging = false
	if Input.is_action_just_pressed("grab") and _target is LooseItem:
		grab(_target)
		_grab_used = true

## Carrying a plasma can: E fills it at the tanks or pours it into the generator.
func _handle_can(h: LooseItem) -> void:
	var t: Node = _target if _target != null and is_instance_valid(_target) and _target.has_method("can_use") else null
	var what: String = t.can_prompt(self, h) if t else "look at the plasma tanks to fill it, or the generator to pour it"
	ui.set_prompt("%s  %s   [Hold LMB] Throw  [RMB] Drop\n%s" % [Game.item_name(h.item_id), h.can_tag(), what])
	if Input.is_action_just_pressed("interact") and not _charging:
		_grab_used = true
		if t:
			t.can_use(self, h)
		_block = 0.1

## 0.35 for a tap, up to 1.0 after holding the button for 0.8 s.
func throw_charge() -> float:
	return clampf(0.35 + _charge_t / 0.8 * 0.65, 0.35, 1.0)

func grab(li: LooseItem) -> void:
	_cancel_hold()
	_held = li
	_charging = false
	li.set_meta("held", true)
	if li.too_heavy():
		Sfx.play("creak", -10.0, 0.2)
		Game.say("The %s is too heavy to lift (%.0f kg). You drag it. A Lifting Harness would help." % [Game.item_name(li.item_id), li.weight()], Color("c0a060"))
	else:
		li.gravity_scale = 0.0
		li.angular_damp = 6.0
		Sfx.play("pickup", -8.0, 0.2)
	_play("reach")

## How much the thing in your hands slows you down (1 = not at all).
func held_speed_factor() -> float:
	var h := held()
	if h == null:
		return 1.0
	if h.too_heavy():
		return 0.4
	return 1.0 - 0.45 * clampf(h.weight() / float(Game.stats.get("lift_max", 12.0)), 0.0, 1.0)

func _carry_held(delta: float) -> void:
	var h := held()
	if h == null:
		_held = null
		return
	var fwd := -camera.global_transform.basis.z
	if h.too_heavy():
		# dragging: pull it along the ground behind your hand, gravity still on
		var flat := Vector3(fwd.x, 0, fwd.z).normalized()
		var target := global_position + flat * 1.6
		var off := target - h.global_position
		off.y = 0.0
		if off.length() > 4.0:
			release_held(Vector3.ZERO)
			return
		var pull := off * 3.0
		h.linear_velocity = Vector3(pull.x, h.linear_velocity.y + maxf(0.0, (global_position.y - h.global_position.y)) * delta * 4.0, pull.z)
		return
	var target := camera.global_position + fwd * HOLD_DIST + Vector3(0, -0.25, 0)
	var off := target - h.global_position
	if off.length() > 3.5:
		release_held(Vector3.ZERO)
		return
	# heavy things lag behind and sag in your hands
	var load := clampf(h.weight() / float(Game.stats.get("lift_max", 12.0)), 0.0, 1.0)
	var stiff := 14.0 * (1.0 - load * 0.7)
	h.linear_velocity = off * stiff + Vector3(0, -load * 0.6, 0)
	h.angular_velocity = h.angular_velocity.lerp(Vector3.ZERO, minf(1.0, delta * 5.0))

func release_held(vel: Vector3) -> void:
	var h := held()
	_held = null
	_charging = false
	if ui:
		ui.set_hold(-1.0)
	if h == null:
		return
	h.remove_meta("held")
	h.gravity_scale = 1.0
	h.angular_damp = 1.5
	h.linear_velocity = vel

## Throw what you hold. charge 0.35 (tap) .. 1.0 (full wind-up). Light things fly far,
## heavy things barely leave your hands; the Lifting Harness throws harder.
func throw_held(charge := 1.0) -> void:
	var h := held()
	if h == null:
		return
	if h.too_heavy():
		release_held(Vector3.ZERO)
		return
	var fwd := -camera.global_transform.basis.z
	var lift := float(Game.stats.get("lift_max", 12.0))
	var strength := clampf(sqrt(lift * 0.15 / maxf(0.1, h.weight())), 0.3, 1.2)
	var speed := lerpf(4.0, 13.0, charge) * strength
	release_held(fwd * speed + Vector3(0, 1.0 + charge, 0) + velocity * 0.5)
	h.apply_torque_impulse(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.2 * h.mass)
	h.set_meta("thrown", true)
	play_throw()
	Sfx.play("clank", -12.0, 0.3)

## Drop one thing out of your bag in front of you (G). Hold to keep dropping: stand at the
## shredder pit and empty your bag into it.
func drop_from_bag() -> bool:
	var inv: Array = Game.state["inventory"]
	if inv.is_empty():
		return false
	var id: String = inv.pop_back()
	Game.inventory_changed.emit()
	var fwd := -camera.global_transform.basis.z
	var li := LooseItem.spawn(get_tree().current_scene, id, camera.global_position + fwd * 0.8 + Vector3(0, -0.35, 0))
	li.linear_velocity = fwd * 2.5 + Vector3(0, 0.5, 0) + velocity
	li.set_meta("thrown", true)
	Sfx.play("rustle", -10.0, 0.3)
	return true

func _drop_input(delta: float) -> void:
	_drop_t -= delta
	if Input.is_action_pressed("drop") and _drop_t <= 0.0:
		_drop_t = 0.0 if Input.is_action_just_pressed("drop") else 0.18
		if drop_from_bag():
			_drop_t = 0.18
			play_throw()

# ---------------- suction pack: suck items into the tank, fire them out ----------------
func _suction(delta: float) -> void:
	var r: float = Game.stats["magnet"] * 2.5
	if r <= 0.0 or held() != null:
		return
	_shoot_t -= delta
	if Input.is_action_pressed("shoot") and _shoot_t <= 0.0:
		_shoot_t = 0.14
		fire_from_tank()
	if not Input.is_action_pressed("suck"):
		return
	_suck_snd -= delta
	if _suck_snd <= 0.0:
		_suck_snd = 0.35
		Sfx.play("grind_load", -18.0, 0.1)
	var nozzle := camera.global_position - camera.global_transform.basis.z * 0.6 + Vector3(0, -0.3, 0)
	var fwd := -camera.global_transform.basis.z
	for li in get_tree().get_nodes_in_group("loose_items"):
		if not is_instance_valid(li) or li.has_meta("held") or li.is_can():
			continue
		var to: Vector3 = li.global_position - nozzle
		var d := to.length()
		if d > r or to.normalized().dot(fwd) < 0.8:
			continue
		if not Game.can_carry(li.item_id) or li.weight() > float(Game.stats.get("suck_max", 3.0)):
			continue
		if d < 0.9:
			pick_up(li, true)
			continue
		li.linear_velocity = -to.normalized() * (4.0 + (r - d) * 1.5)

## Shoot the cheapest grindable item out of the bag/tank as a physical object.
func fire_from_tank() -> void:
	var inv: Array = Game.state["inventory"]
	var best := -1
	for i in inv.size():
		if Game.grindable(inv[i]) and (best < 0 or Game.item_value(inv[i]) < Game.item_value(inv[best])):
			best = i
	if best < 0:
		return
	var id: String = inv[best]
	inv.remove_at(best)
	Game.inventory_changed.emit()
	var fwd := -camera.global_transform.basis.z
	var li := LooseItem.spawn(get_tree().current_scene, id, camera.global_position + fwd * 0.9 + Vector3(0, -0.2, 0))
	li.linear_velocity = fwd * 15.0 + velocity
	li.set_meta("thrown", true)
	Sfx.play("drop", -12.0, 0.3)

func pick_up(li: LooseItem, quiet := false) -> void:
	var id := li.item_id
	if not Game.add_to_inventory(id):
		Sfx.play("deny", -8.0, 0.0)
		Game.say("No room in your bag for the %s (%.1f kg, bag %.1f / %.1f kg). Carry it by hand, or drop things with G." % [Game.item_name(id), float(ItemDB.ITEMS[id]["weight"]), Game.inv_weight(), float(Game.stats["carry_cap"])], Color("c06040"))
		return
	li.remove_from_group("loose_items")
	li.queue_free()
	Sfx.play("pickup", -4.0 if not quiet else -10.0)
	if not quiet:
		_play("reach")
	var d: Dictionary = ItemDB.ITEMS[id]
	var note := -1
	if d.get("lore", false):
		note = Game.reveal_next_note()
	if (ItemDB.rarity_index(id) >= 2 and not quiet) or note >= 0:
		inspect(id, note)
	elif quiet and ItemDB.rarity_index(id) >= 2:
		Game.say("Sucked up: %s" % Game.item_name(id), ItemDB.rarity_color(id))
	if d.get("serum", false) and not Game.is_known(id) and Game.state["tests"] == 0:
		Game.say("Untested syringe. Take it to the test subject in the observation cell (by the site office).", Color("40ffb0"))

func inspect(id: String, note := -1) -> void:
	_cancel_hold()
	_inspect_node = MF.item_mesh(id)
	camera.add_child(_inspect_node)
	_inspect_node.position = Vector3(0, 0.06, -0.62)
	_inspect_node.scale = Vector3.ONE * 0.85
	_inspect_node.rotation = Vector3(0.4, 0.6, 0)
	var key := OmniLight3D.new()
	key.light_color = Color("e8e0c8")
	key.light_energy = 1.2
	key.omni_range = 1.5
	key.position = Vector3(0.3, 0.3, 0.4)
	_inspect_node.add_child(key)
	hands.visible = false
	if ItemDB.rarity_index(id) >= 3:
		Sfx.play("heartbeat", -4.0, 0.0)
	ui.show_inspect(id, note, _end_inspect)

func _end_inspect() -> void:
	if _inspect_node:
		_inspect_node.queue_free()
	_inspect_node = null
	hands.visible = true
	_block = 0.3

func open_terminal() -> void:
	ui.open_terminal()

func hand_position() -> Vector3:
	return camera.global_position - camera.global_transform.basis.z * 0.8 - Vector3(0, 0.3, 0)

func play_throw() -> void:
	_play("throw")

func _play(a: String) -> void:
	_anim = a
	_anim_t = 0.0

func _animate_hands(delta: float) -> void:
	_sway = _sway.lerp(Vector2.ZERO, delta * 6.0)
	var hv := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3(cos(_bob_t) * 0.012, absf(sin(_bob_t)) * 0.015, 0) * minf(1.0, hv / 4.0)
	var idle := Vector3(0, sin(Time.get_ticks_msec() * 0.0015) * 0.004, 0)
	hands.position = Vector3(-_sway.x, _sway.y, 0) + bob + idle
	var tier: int = Game.stats["gear_tier"]
	var pushing := tier >= 3
	var base_l := Vector3(-0.26, -0.28, -0.42)
	var base_r := Vector3(0.26, -0.28, -0.42)
	if pushing:
		# hands grip the cart handle, which sits low in front
		base_l = Vector3(-0.22, -0.42, -0.5)
		base_r = Vector3(0.22, -0.42, -0.5)
	var off_l := Vector3.ZERO
	var off_r := Vector3.ZERO
	if _holding:
		# digging: alternating clawing motion
		var t := _hold_t * 9.0
		off_r = Vector3(0, -0.1 + sin(t) * 0.08, -0.15 + cos(t) * 0.08)
		off_l = Vector3(0, -0.1 + sin(t + PI) * 0.08, -0.15 + cos(t + PI) * 0.08)
	if _anim != "":
		_anim_t += delta
		var k := sin(clampf(_anim_t / 0.35, 0.0, 1.0) * PI)
		if _anim == "reach":
			off_r += Vector3(-0.05, -0.12, -0.3) * k
		elif _anim == "throw":
			off_r += Vector3(-0.08, 0.12, -0.35) * k
			off_l += Vector3(0.08, 0.12, -0.35) * k
		if _anim_t >= 0.35:
			_anim = ""
	hand_l.position = hand_l.position.lerp(base_l + off_l, delta * 14.0)
	hand_r.position = hand_r.position.lerp(base_r + off_r, delta * 14.0)
