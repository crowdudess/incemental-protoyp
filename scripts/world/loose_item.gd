class_name LooseItem
extends RigidBody3D
## A physical item lying in the world. Look at it and press E to pick it up.

var item_id := ""
var _age := 0.0

static func spawn(parent: Node, id: String, pos: Vector3, impulse := Vector3.ZERO) -> LooseItem:
	var li := LooseItem.new()
	li.item_id = id
	parent.add_child(li)
	li.global_position = pos
	if impulse != Vector3.ZERO:
		li.apply_central_impulse(impulse * li.mass)
		li.apply_torque_impulse(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.05)
	return li

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("loose_items")
	collision_layer = 4
	collision_mask = 1 | 4
	var d: Dictionary = ItemDB.ITEMS[item_id]
	mass = maxf(0.2, float(d["weight"]))
	linear_damp = 0.4
	angular_damp = 1.5
	var m := MF.item_mesh(item_id)
	add_child(m)
	# collision follows the mesh, so big things are big to bump into and stack on
	var ab := _mesh_aabb(m)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = (ab.size * 0.9).max(Vector3(0.06, 0.05, 0.06))
	cs.shape = bs
	cs.position = ab.get_center()
	add_child(cs)
	if mass > 8.0:
		linear_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.15
	pm.friction = 0.9
	physics_material_override = pm

func _physics_process(delta: float) -> void:
	_age += delta
	if not freeze and global_position.y < -40.0:
		queue_free()
	if global_position.y < -36.0:
		global_position.y = 2.0
		linear_velocity = Vector3.ZERO

## Bounding box of an item mesh in the item's own space (scale included).
static func _mesh_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[root, root.transform]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		var t: Transform3D = e[1]
		if n is MeshInstance3D and n.mesh:
			var a: AABB = t * n.mesh.get_aabb()
			out = a if first else out.merge(a)
			first = false
		for c in n.get_children():
			if c is Node3D:
				stack.append([c, t * c.transform])
	return out if not first else AABB(Vector3(-0.15, -0.08, -0.12), Vector3(0.3, 0.16, 0.24))

func weight() -> float:
	return float(ItemDB.ITEMS[item_id]["weight"])

## Too heavy to lift: you can still grab it and drag it along the ground.
func too_heavy() -> bool:
	return weight() > float(Game.stats.get("lift_max", 12.0)) + 0.001

func _weight_tag() -> String:
	var w := weight()
	var lift := float(Game.stats.get("lift_max", 12.0))
	if w > lift:
		return "[color=#c06040]%.1f kg - too heavy to lift (max %d kg), drag it[/color]" % [w, int(lift)]
	if w > lift * 0.6:
		return "[color=#c0a060]%.1f kg - heavy[/color]" % w
	return "%.1f kg" % w

# ---------------- portable plasma can ----------------
func is_can() -> bool:
	return item_id == "plasmacan"

func can_liters() -> float:
	var i := int(get_meta("can_index", -1))
	var cans: Array = Game.state["cans"]
	return float(cans[i]) if i >= 0 and i < cans.size() else float(get_meta("liters", 0.0))

func set_can_liters(l: float) -> void:
	l = clampf(l, 0.0, Game.can_cap())
	var i := int(get_meta("can_index", -1))
	var cans: Array = Game.state["cans"]
	if i >= 0 and i < cans.size():
		cans[i] = l
	else:
		set_meta("liters", l)
	refresh_can()

## The red strip behind the can's glass shows how full it is.
func refresh_can() -> void:
	if not is_can():
		return
	var lvl := find_child("Level", true, false) as Node3D
	if lvl:
		var f := clampf(can_liters() / Game.can_cap(), 0.0, 1.0)
		lvl.visible = f > 0.01
		lvl.scale.y = maxf(0.02, f)
		lvl.position.y = 0.05 + 0.32 * f / 2.0

func can_tag() -> String:
	return "[color=#ff6060]%.1f / %d L plasma[/color]" % [can_liters(), int(Game.can_cap())]

func is_locked() -> bool:
	return ItemDB.ITEMS[item_id].has("locked")

func interact_prompt(_player) -> String:
	var d: Dictionary = ItemDB.ITEMS[item_id]
	var grab := "[LMB] Drag" if too_heavy() else "[LMB] Grab"
	if is_can():
		return "[LMB/E] Carry  %s  %s" % [Game.item_name(item_id), can_tag()]
	if is_locked():
		return "[Hold E] %s the [color=%s]%s[/color]  %s  %s" % [d["locked"].get("verb", "Open"), ItemDB.rarity_color(item_id).to_html(false), Game.item_name(item_id), grab, _weight_tag()]
	if not Game.can_carry(item_id):
		return "%s  [color=#c06040](too heavy for your bag)[/color]  %s  %s" % [grab, Game.item_name(item_id), _weight_tag()]
	return "%s  [E] Bag  [color=%s]%s[/color]  %s" % [grab, ItemDB.rarity_color(item_id).to_html(false), Game.item_name(item_id), _weight_tag()]

func interact_hold_time(_player) -> float:
	if is_locked():
		return float(ItemDB.ITEMS[item_id]["locked"]["time"]) / Game.stats["search_speed"]
	return 0.0

func interact(player) -> void:
	if _age < 0.15:
		return
	if is_locked():
		crack_open()
		return
	if is_can():
		player.grab(self)  # cans go in your hands, never in the bag
		return
	player.pick_up(self)

## Open a sealed medical container: its contents spill out as real items.
func crack_open() -> Array:
	var lk: Dictionary = ItemDB.ITEMS[item_id]["locked"]
	var tier := int(ItemDB.ITEMS[item_id]["tier"])
	var out: Array = []
	for i in int(lk["rolls"]):
		var id := ""
		for t in 25:
			id = Game.roll_loot(tier, Game.stats["luck"] * float(lk["luck"]), false)
			if ItemDB.ITEMS[id].has("locked"):
				continue
			if id == "cure":
				continue
			if not lk.has("cats") or ItemDB.ITEMS[id]["cat"] in lk["cats"]:
				break
		if id == "cure" or ItemDB.ITEMS[id].has("locked"):
			id = "gauze"
		out.append(id)
		Game.register_find(id)
		var imp := Vector3(randf_range(-1.5, 1.5), randf_range(2.5, 4.0), randf_range(-1.5, 1.5))
		LooseItem.spawn(get_parent(), id, global_position + Vector3(0, 0.4 + i * 0.15, 0), imp)
		if ItemDB.rarity_index(id) >= 2:
			Game.say("Inside: %s" % Game.item_name(id), ItemDB.rarity_color(id))
	Game.state["cracked"] = int(Game.state.get("cracked", 0)) + 1
	Sfx.play_at("gate", global_position, -4.0, 0.2)
	Sfx.play_at("clank", global_position, -2.0, 0.2)
	remove_from_group("loose_items")
	remove_from_group("interactable")
	queue_free()
	return out
