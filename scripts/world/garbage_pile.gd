class_name GarbagePile
extends Node3D
## A searchable mound of medical waste. Hold E to dig; finds pop out as physical items.
## Contents deplete with each search and refill slowly (only while the game runs).

@export var tier := 0               # 0 = open landfill, 1 = restricted cell
@export var radius := 2.5
@export var luck_bonus := 1.0       # events spawn piles with better loot
@export var temporary := false      # event piles vanish once emptied
@export var label_name := "Medical Waste Pile"

var contents := 0.0
var max_contents := 10.0
var _mound: MeshInstance3D
var _debris: Node3D
var _base_scale := Vector3.ONE
var _body: StaticBody3D

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("piles")
	max_contents = roundf(8.0 + radius * 3.0)
	contents = max_contents
	_build()

func _build() -> void:
	var seed := int(global_position.x * 13.0 + global_position.z * 7.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_mound = MF.lumpy(radius, radius * 0.55, seed, MF.junk(), 0.4)
	add_child(_mound)
	_debris = Node3D.new()
	_mound.add_child(_debris)
	# scatter bags, sharps bins, boxes, barrels over the mound surface
	var count := int(radius * 12.0)
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius * 0.95
		var h := radius * 0.55 * sqrt(maxf(0.0, 1.0 - pow(r / radius, 2.0))) * 0.95
		var pos := Vector3(cos(a) * r, h, sin(a) * r)
		var kind := rng.randi() % 7
		var n: Node3D
		match kind:
			0, 1:
				n = MF.lumpy(rng.randf_range(0.25, 0.45), rng.randf_range(0.2, 0.35), rng.randi(), MF.bag(), 0.35)
			2:
				n = MF.lumpy(rng.randf_range(0.2, 0.35), 0.25, rng.randi(), MF.red_bag(), 0.35)
			3:
				n = MF.box(Vector3(0.35, 0.45, 0.35), MF.mat(Color("a8861c"), 0.7))
			4:
				n = MF.box(Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.4), rng.randf_range(0.3, 0.6)), MF.mat(Color("8a8070"), 0.9))
			5:
				n = MF.cyl(0.28, 0.28, 0.85, MF.rust(), Vector3.ZERO, 10)
			_:
				n = MF.box(Vector3(0.6, 0.06, 0.4), MF.mat(Color("c8c8c0"), 0.4, 0.3))
		n.position = pos
		n.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		_debris.add_child(n)
	if tier == 1:
		# restricted waste glows faintly sickly green
		var l := OmniLight3D.new()
		l.light_color = Color("5aff6a")
		l.light_energy = 0.6
		l.omni_range = radius * 2.0
		l.position.y = radius * 0.6
		add_child(l)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius * 0.75
	shape.height = radius * 0.5
	cs.shape = shape
	cs.position.y = radius * 0.25
	_body.add_child(cs)
	add_child(_body)
	_base_scale = _mound.scale

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	if contents < max_contents and not temporary:
		contents = minf(max_contents, contents + delta * 0.06 * Game.stats["regen"] * (0.5 if tier == 1 else 1.0))
	var f := clampf(contents / max_contents, 0.0, 1.0)
	var s := lerpf(0.45, 1.0, f)
	_mound.scale = _mound.scale.lerp(Vector3(1.0, s, 1.0), delta * 3.0)

func accessible() -> bool:
	return tier == 0 or Game.stats["restricted"]

func interact_prompt(_player) -> String:
	if contents < 1.0:
		return "[color=#807060]%s - picked clean (refilling)[/color]" % label_name
	return "[Hold E] Search %s  [color=#807060](%d left)[/color]" % [label_name, int(contents)]

func interact_hold_time(_player) -> float:
	if contents < 1.0:
		return -1.0
	return 1.5 / Game.stats["search_speed"]

## Called by the player when the hold completes.
func interact(player) -> void:
	if contents < 1.0:
		return
	contents -= 1.0
	Game.state["searches"] += 1
	if tier == 1:
		Game.state["restricted_searches"] += 1
	var n := 1
	var extra: float = Game.stats["extra_find"]
	while extra > 0.0:
		if randf() < minf(extra, 1.0):
			n += 1
		extra -= 1.0
	var origin := global_position + Vector3(0, radius * 0.45, 0)
	var toward: Vector3 = (player.global_position - global_position)
	toward.y = 0
	toward = toward.normalized()
	for i in n:
		var id := Game.roll_loot(tier, Game.stats["luck"] * luck_bonus, true)
		Game.register_find(id)
		var imp := toward * randf_range(2.0, 3.2) + Vector3(randf_range(-0.8, 0.8), randf_range(2.5, 3.5), randf_range(-0.8, 0.8))
		var li := LooseItem.spawn(get_tree().current_scene, id, origin + toward * radius * 0.6 + Vector3(0, 0.3 + i * 0.25, 0), imp)
		var ri := ItemDB.rarity_index(id)
		if ri >= 2:
			Sfx.play("discover%d" % clampi(ri - 1, 1, 3), -6.0, 0.0)
			Game.say("Found: %s" % ItemDB.ITEMS[id]["name"], ItemDB.rarity_color(id))
		if id == "cure":
			li.freeze = false
	Sfx.play_at("rustle", origin, -2.0)
	if temporary and contents < 1.0:
		_vanish()

## Worker search: no cure, returns item ids directly.
func worker_search() -> Array:
	if contents < 1.0:
		return []
	contents -= 1.0
	var out: Array = []
	out.append(Game.roll_loot(tier, Game.stats["luck"] * luck_bonus, false))
	if randf() < Game.stats["extra_find"] * 0.5:
		out.append(Game.roll_loot(tier, Game.stats["luck"] * luck_bonus, false))
	for id in out:
		Game.register_find(id)
	if temporary and contents < 1.0:
		_vanish()
	return out

func refill(fraction: float) -> void:
	contents = minf(max_contents, contents + max_contents * fraction)

func _vanish() -> void:
	remove_from_group("piles")
	remove_from_group("interactable")
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1, 0.01, 1), 2.0)
	tw.tween_callback(queue_free)
