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

var _heap := {}          # kind -> {node, entries(sorted by height), heights}
var _heap_h := 1.0
var _shown_f := -1.0

func _build() -> void:
	var seed := int(global_position.x * 13.0 + global_position.z * 7.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# dark low core so no ground shows through the gaps
	_mound = MF.lumpy(radius * 0.92, radius * 0.55, seed, MF.mat(Color("15130e"), 0.95), 0.15)
	add_child(_mound)
	# the heap itself: hundreds of individual objects stacked into a dome
	_heap_h = radius * 0.7
	var entries: Array = []
	var count := int(radius * radius * 24.0)
	for i in count:
		var kind := JunkKit.pick_kind(rng)
		var sz: Vector2 = JunkKit.SIZE[kind]
		var d := sqrt(rng.randf()) * radius
		var a := rng.randf() * TAU
		var surface := _heap_h * sqrt(maxf(0.0, 1.0 - pow(d / radius, 2.0)))
		var y := maxf(0.0, surface - pow(rng.randf(), 2.0) * 0.6 - sz.y * 0.35)
		var basis := Basis(Vector3.UP, rng.randf() * TAU)
		basis = basis * Basis(Vector3.RIGHT, rng.randf_range(-0.7, 0.7)) * Basis(Vector3.FORWARD, rng.randf_range(-0.7, 0.7))
		if kind in ["cylinder", "drum", "jug"] and rng.randf() < 0.6:
			basis = basis * Basis(Vector3.FORWARD, PI / 2)  # tipped over
		basis = basis.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2))
		var shade := rng.randf_range(0.6, 1.0)
		if tier == 1:
			shade *= 0.8
		entries.append([kind, Transform3D(basis, Vector3(cos(a) * d, y, sin(a) * d)), Color(shade, shade, shade * (1.1 if tier == 1 else 1.0))])
	entries.sort_custom(func(x, z): return x[1].origin.y < z[1].origin.y)
	_heap = JunkKit.build(entries)
	for kind in _heap:
		var h: Dictionary = _heap[kind]
		add_child(h["node"])
		var heights := PackedFloat32Array()
		for e in h["entries"]:
			heights.append(e[1].origin.y)
		h["heights"] = heights
	if tier == 1:
		# restricted waste glows faintly sickly green
		var l := OmniLight3D.new()
		l.light_color = Color("5aff6a")
		l.light_energy = 0.6
		l.omni_range = radius * 2.0
		l.position.y = radius * 0.8
		add_child(l)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	# a walkable dome you can climb over (parabolic, a bit under the visible junk)
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	var dome_h := _heap_h * 0.75
	for ring in 5:
		var rr := radius * 0.92 * (1.0 - ring / 5.0)
		var yy := dome_h * (1.0 - pow(rr / (radius * 0.92), 2.0))
		for k in 12:
			var ang := TAU * k / 12.0
			pts.append(Vector3(cos(ang) * rr, yy, sin(ang) * rr))
	pts.append(Vector3(0, dome_h, 0))
	for k in 12:
		var ang := TAU * k / 12.0
		pts.append(Vector3(cos(ang) * radius * 0.92, -0.6, sin(ang) * radius * 0.92))
	shape.points = pts
	cs.shape = shape
	_body.add_child(cs)
	add_child(_body)
	_base_scale = _mound.scale

## Searching takes objects off the top; refilling piles them back on.
func _update_heap() -> void:
	var f := clampf(contents / max_contents, 0.0, 1.0)
	if absf(f - _shown_f) < 0.01:
		return
	_shown_f = f
	var limit := lerpf(_heap_h * 0.3, _heap_h + 1.0, f)
	for kind in _heap:
		var h: Dictionary = _heap[kind]
		var heights: PackedFloat32Array = h["heights"]
		var n := heights.bsearch(limit)
		(h["node"] as MultiMeshInstance3D).multimesh.visible_instance_count = n

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	if contents < max_contents and not temporary:
		contents = minf(max_contents, contents + delta * 0.06 * Game.stats["regen"] * (0.5 if tier == 1 else 1.0))
	_update_heap()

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
			Game.say("Found: %s" % Game.item_name(id), ItemDB.rarity_color(id))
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
