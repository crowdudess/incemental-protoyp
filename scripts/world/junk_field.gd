class_name JunkField
extends Node3D
## The floor of The Pit. There is no ground: the whole cavern is filled with stacked
## medical waste and organs, dozens of layers deep, heaped into mountains.
##
## The floor is a grid of 1 m columns. Each column is a stack of objects (LAYER m each).
## Digging pulls the top object off a column: it pops out as a real item you can grab,
## bag, or throw into the grinder, and the column (and your footing) drops one layer.
## The deeper you dig below the original surface, the better the finds.
##
## Rendering: there is no dirt. The top objects of every column, plus the layers under
## them wherever a slope or a dug hole exposes them, are drawn with chunked MultiMeshes.
## What is left between objects is plain shadow. Collision is one HeightMapShape3D.

const X0 := -62
const Z0 := -50
const W := 125          # columns along x (one per metre, x = X0 + i)
const D := 109          # columns along z (z = Z0 + j)
const LAYER := 0.5      # height of one layer of objects
const BASE := -30.0     # y of the bottom of every stack (you will not reach it)
const CHUNK := 25
const SLOTS := 6        # objects drawn per column: top, two fillers, and 3 layers below
const DEEP_SLOTS := 3   # the layers below the top only show where a slope exposes them
const VIS_RANGE := 75.0

var world: Node
const DEEP_TIER := 6.0   # metres dug below the original surface where the sealed layer starts

var cnt := PackedInt32Array()      # layers per column
var orig := PackedInt32Array()     # layers at the start (depth bonus reference)
var locked := PackedByteArray()    # columns under big solid props: not diggable
var _heights := PackedFloat32Array()
var _shape: HeightMapShape3D
var _body: StaticBody3D
var _slot_kind := PackedInt32Array()
var _slot_idx := PackedInt32Array()
var _chunks: Array = []            # per chunk: {"mm": {kind_i: MultiMesh}, "mass": MeshInstance3D}
var _mass_mat: StandardMaterial3D
var _kind_list: Array = []
var _dirty_chunks := {}
var digs_since_bake := 0
var view_range := VIS_RANGE

func _ready() -> void:
	add_to_group("junk_field")

## Build from a height function: Callable(x: float, z: float) -> float (target surface y).
func build(height_fn: Callable) -> void:
	_kind_list = JunkKit.KINDS.duplicate()
	var n := W * D
	cnt.resize(n)
	orig.resize(n)
	locked.resize(n)
	_heights.resize(n)
	for j in D:
		for i in W:
			var c := j * W + i
			var h: float = height_fn.call(float(X0 + i), float(Z0 + j))
			var k := maxi(2, int(round((h - BASE) / LAYER)))
			cnt[c] = k
			orig[c] = k
			_heights[c] = surface_of(c)
	# collision
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	_shape = HeightMapShape3D.new()
	_shape.map_width = W
	_shape.map_depth = D
	_shape.map_data = _heights
	cs.shape = _shape
	cs.position = Vector3(X0 + (W - 1) / 2.0, 0, Z0 + (D - 1) / 2.0)
	_body.add_child(cs)
	add_child(_body)
	# visuals
	# no dirt: the gaps between objects are just deep shadow
	_mass_mat = StandardMaterial3D.new()
	_mass_mat.albedo_color = Color(0.012, 0.01, 0.009)
	_mass_mat.roughness = 1.0
	_mass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_build_slots()
	for cj in _chunk_rows():
		for ci in _chunk_cols():
			_rebuild_mass(ci, cj)

func _chunk_cols() -> int:
	return int(ceil(float(W) / CHUNK))

func _chunk_rows() -> int:
	return int(ceil(float(D) / CHUNK))

func surface_of(c: int) -> float:
	return BASE + cnt[c] * LAYER

func col_at(x: float, z: float) -> int:
	var i := clampi(int(round(x - X0)), 0, W - 1)
	var j := clampi(int(round(z - Z0)), 0, D - 1)
	return j * W + i

## Interpolated surface height (matches the collision heightmap).
func surface_at(x: float, z: float) -> float:
	var fx := clampf(x - X0, 0.0, W - 1.001)
	var fz := clampf(z - Z0, 0.0, D - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := _heights[j * W + i]
	var b := _heights[j * W + i + 1]
	var c := _heights[(j + 1) * W + i]
	var d := _heights[(j + 1) * W + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

func depth_dug(c: int) -> float:
	return maxf(0.0, (orig[c] - cnt[c]) * LAYER)

func lock_area(x: float, z: float, r: float) -> void:
	for dj in range(-int(ceil(r)), int(ceil(r)) + 1):
		for di in range(-int(ceil(r)), int(ceil(r)) + 1):
			if Vector2(di, dj).length() <= r + 0.5:
				var i := int(round(x - X0)) + di
				var j := int(round(z - Z0)) + dj
				if i >= 0 and i < W and j >= 0 and j < D:
					locked[j * W + i] = 1

# ---------------- visible objects ----------------
## Lowest surface among the 4 neighbours: anything above it on this column is exposed.
func _min_neighbor(c: int) -> float:
	var i := c % W
	var j := c / W
	var m := surface_of(c)
	if i > 0: m = minf(m, surface_of(c - 1))
	if i < W - 1: m = minf(m, surface_of(c + 1))
	if j > 0: m = minf(m, surface_of(c - W))
	if j < D - 1: m = minf(m, surface_of(c + W))
	return m

func _slot_xform(c: int, s: int) -> Transform3D:
	var k := cnt[c]
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c, s, k))
	var i := c % W
	var j := c / W
	var kind: String = _kind_list[_slot_kind[c * SLOTS + s]]
	var sz: Vector2 = JunkKit.SIZE[kind]
	var top := BASE + k * LAYER
	var sc := r.randf_range(1.1, 1.6)
	var basis := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.5, 0.5)) * Basis(Vector3.FORWARD, r.randf_range(-0.5, 0.5))
	if kind in ["cylinder", "drum", "jug"] and r.randf() < 0.75:
		basis = basis * Basis(Vector3.FORWARD, PI / 2)
	var jit := Vector3(r.randf_range(-0.35, 0.35), 0, r.randf_range(-0.35, 0.35))
	var y := top - sz.y * sc * 0.55
	if s == 1 or s == 2:
		# fillers wedged between the top objects so nothing shows through
		y = top - sz.y * sc * 0.45 - r.randf_range(0.0, 0.2)
		jit = Vector3(r.randf_range(-0.55, 0.55), 0, r.randf_range(-0.55, 0.55))
	elif s >= SLOTS - DEEP_SLOTS:
		var layer := s - (SLOTS - DEEP_SLOTS) + 1
		y = top - layer * LAYER - sz.y * sc * 0.5
		jit *= 1.5
		# only visible where a slope or a hole exposes this layer
		if y + sz.y * sc * 0.6 < _min_neighbor(c) - 0.05:
			return Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(X0 + i, y, Z0 + j))
	basis = basis.scaled(Vector3.ONE * sc)
	return Transform3D(basis, Vector3(X0 + i, y, Z0 + j) + jit)

func _slot_color(c: int, s: int) -> Color:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c, s + 7, cnt[c]))
	var shade := r.randf_range(0.55, 1.0)
	if depth_dug(c) >= DEEP_TIER:
		return Color(shade * 0.75, shade, shade * 0.7)
	return Color(shade, shade, shade)

func _build_slots() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1717
	var n := W * D
	_slot_kind.resize(n * SLOTS)
	_slot_idx.resize(n * SLOTS)
	# per chunk, per kind: list of slot ids
	var lists := {}
	for c in n:
		var ci := (c % W) / CHUNK
		var cj := (c / W) / CHUNK
		var key := cj * 100 + ci
		if not lists.has(key):
			lists[key] = {}
		for s in SLOTS:
			var kind := JunkKit.pick_kind(r)
			var ki := _kind_list.find(kind)
			_slot_kind[c * SLOTS + s] = ki
			var per: Dictionary = lists[key]
			if not per.has(ki):
				per[ki] = PackedInt32Array()
			var arr: PackedInt32Array = per[ki]
			_slot_idx[c * SLOTS + s] = arr.size()
			arr.append(c * SLOTS + s)
			per[ki] = arr
	_chunks.resize(_chunk_cols() * _chunk_rows())
	for key in lists:
		var cj: int = key / 100
		var ci: int = key % 100
		var holder := Node3D.new()
		holder.name = "Chunk_%d_%d" % [ci, cj]
		add_child(holder)
		var mms := {}
		var per: Dictionary = lists[key]
		for ki in per:
			var slots: PackedInt32Array = per[ki]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = JunkKit.mesh(_kind_list[ki])
			mm.instance_count = slots.size()
			for t in slots.size():
				var sl: int = slots[t]
				mm.set_instance_transform(t, _slot_xform(sl / SLOTS, sl % SLOTS))
				mm.set_instance_color(t, _slot_color(sl / SLOTS, sl % SLOTS))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = JunkKit.material_for(_kind_list[ki])
			mmi.visibility_range_end = view_range
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mmi)
			mms[ki] = mm
		_chunks[cj * _chunk_cols() + ci] = {"mm": mms, "mass": null}

func _refresh_column(c: int) -> void:
	_refresh_one(c)
	var i := c % W
	var j := c / W
	for n in [c - 1 if i > 0 else -1, c + 1 if i < W - 1 else -1, c - W if j > 0 else -1, c + W if j < D - 1 else -1]:
		if n >= 0:
			_refresh_one(n, true)

func _refresh_one(c: int, deep_only := false) -> void:
	var ci := (c % W) / CHUNK
	var cj := (c / W) / CHUNK
	var ch: Dictionary = _chunks[cj * _chunk_cols() + ci]
	for s in SLOTS:
		if deep_only and s < SLOTS - DEEP_SLOTS:
			continue
		var sl := c * SLOTS + s
		var mm: MultiMesh = ch["mm"][_slot_kind[sl]]
		mm.set_instance_transform(_slot_idx[sl], _slot_xform(c, s))
		mm.set_instance_color(_slot_idx[sl], _slot_color(c, s))
	_heights[c] = surface_of(c)
	_dirty_chunks[cj * _chunk_cols() + ci] = true
	# chunk masses share edge vertices with their neighbours
	var i := c % W
	var j := c / W
	if i % CHUNK == 0 and ci > 0:
		_dirty_chunks[cj * _chunk_cols() + ci - 1] = true
	if j % CHUNK == 0 and cj > 0:
		_dirty_chunks[(cj - 1) * _chunk_cols() + ci] = true

## Dark compacted junk under the visible objects, so there are no gaps to see through.
func _rebuild_mass(ci: int, cj: int) -> void:
	var ch: Dictionary = _chunks[cj * _chunk_cols() + ci]
	var i0 := ci * CHUNK
	var j0 := cj * CHUNK
	var i1 := mini(i0 + CHUNK, W - 1)
	var j1 := mini(j0 + CHUNK, D - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(j0, j1):
		for i in range(i0, i1):
			var p00 := Vector3(X0 + i, _heights[j * W + i] - 0.55, Z0 + j)
			var p10 := Vector3(X0 + i + 1, _heights[j * W + i + 1] - 0.55, Z0 + j)
			var p01 := Vector3(X0 + i, _heights[(j + 1) * W + i] - 0.55, Z0 + j + 1)
			var p11 := Vector3(X0 + i + 1, _heights[(j + 1) * W + i + 1] - 0.55, Z0 + j + 1)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mi: MeshInstance3D = ch["mass"]
	if mi == null:
		mi = MeshInstance3D.new()
		mi.material_override = _mass_mat
		mi.visibility_range_end = view_range + 40.0
		add_child(mi)
		ch["mass"] = mi
	mi.mesh = mesh

func _process(_delta: float) -> void:
	if _dirty_chunks.is_empty():
		return
	for key in _dirty_chunks:
		_rebuild_mass(key % _chunk_cols(), key / _chunk_cols())
	_dirty_chunks.clear()
	_shape.map_data = _heights

# ---------------- digging ----------------
## Below DEEP_TIER metres of digging you reach the sealed layer: the good stuff, and the cure.
func tier_of(c: int) -> int:
	return 1 if depth_dug(c) >= DEEP_TIER else 0

func can_dig(c: int) -> String:
	if locked[c] == 1:
		return "Something heavy is sitting on this"
	if cnt[c] <= 2:
		return "Bedrock. Nothing left down here"
	if tier_of(c) == 1 and not Game.stats["restricted"]:
		return "Sealed biohazard layer. You need Deep Clearance to dig further"
	return ""

func _kind_at(c: int) -> String:
	return _kind_list[_slot_kind[c * SLOTS]]

## Roll what the top object of a column actually is. Organ-looking objects are organs.
func _roll(c: int, by_player: bool) -> String:
	var luck: float = Game.stats["luck"] * (1.0 + depth_dug(c) * 0.08)
	var organ := _kind_at(c) in JunkKit.ORGANS
	var id := ""
	for t in 25:
		id = Game.roll_loot(tier_of(c), luck, by_player)
		if id == "cure" or ItemDB.ITEMS[id].get("lore", false):
			break
		var is_organ: bool = ItemDB.ITEMS[id]["cat"] == "Organs"
		if is_organ == organ:
			break
	return id

## How far away the junk floor is drawn (performance setting).
func set_view_range(r: float) -> void:
	view_range = r
	for ch in _chunks:
		if ch == null:
			continue
		if ch["mass"]:
			ch["mass"].visibility_range_end = r + 40.0
	for holder in get_children():
		for n in holder.get_children():
			if n is MultiMeshInstance3D:
				n.visibility_range_end = r

## Remove the top layer of a column. Returns the old surface height.
func _take(c: int) -> float:
	var top := surface_of(c)
	cnt[c] -= 1
	digs_since_bake += 1
	_refresh_column(c)
	return top

func interact_prompt(player) -> String:
	var c := col_at(player._ray_hit_point.x, player._ray_hit_point.z)
	var why := can_dig(c)
	if why != "":
		return "[color=#807060]%s[/color]" % why
	var d := depth_dug(c)
	var extra := ("  [color=#c0a060]%.1f m deep: better finds[/color]" % d) if d >= 1.0 else ""
	if d >= DEEP_TIER:
		extra = "  [color=#80ff90]SEALED LAYER, %.1f m deep: the good stuff[/color]" % d
	return "[Hold E] Dig out the %s%s" % [_kind_label(_kind_at(c)), extra]

func _kind_label(kind: String) -> String:
	match kind:
		"organ", "heart", "brain", "guts": return "organ"
		"bag_red", "bag_black": return "waste bag"
		"sharps": return "sharps bin"
		"tub", "drum": return "biohazard drum"
		"tray": return "instrument tray"
		"monitor": return "monitor"
		"cylinder": return "gas cylinder"
		"scrubs": return "scrubs"
		_: return "medical supplies"

func interact_hold_time(player) -> float:
	var c := col_at(player._ray_hit_point.x, player._ray_hit_point.z)
	if can_dig(c) != "":
		return -1.0
	return 0.9 / Game.stats["search_speed"]

func interact(player) -> void:
	var c := col_at(player._ray_hit_point.x, player._ray_hit_point.z)
	if can_dig(c) != "":
		return
	var n := 1
	var extra: float = Game.stats["extra_find"]
	while extra > 0.0:
		if randf() < minf(extra, 1.0):
			n += 1
		extra -= 1.0
	var ids: Array = []
	for t in n:
		ids.append(_roll(c, true))
	var top := _take(c)
	Game.state["searches"] += 1
	if tier_of(c) == 1:
		Game.state["restricted_searches"] += 1
	var pos := Vector3(X0 + c % W, top + 0.2, Z0 + c / W)
	var toward: Vector3 = player.global_position - pos
	toward.y = 0
	toward = toward.normalized()
	for t in ids.size():
		var id: String = ids[t]
		Game.register_find(id)
		var imp := toward * randf_range(1.5, 2.5) + Vector3(randf_range(-0.6, 0.6), randf_range(2.5, 3.5), randf_range(-0.6, 0.6))
		LooseItem.spawn(get_tree().current_scene, id, pos + Vector3(0, 0.3 + t * 0.25, 0), imp)
		var ri := ItemDB.rarity_index(id)
		if ri >= 2:
			Sfx.play("discover%d" % clampi(ri - 1, 1, 3), -6.0, 0.0)
			Game.say("Found: %s" % Game.item_name(id), ItemDB.rarity_color(id))
	Sfx.play_at("rustle", pos, -2.0, 0.25)

## Workers dig too (no cure). Returns item ids.
func worker_dig(pos: Vector3) -> Array:
	var c := col_at(pos.x, pos.z)
	if can_dig(c) != "" or (tier_of(c) == 1 and not Game.stats["hazmat"]):
		return []
	var out: Array = [_roll(c, false)]
	if randf() < Game.stats["extra_find"] * 0.5:
		out.append(_roll(c, false))
	_take(c)
	for id in out:
		Game.register_find(id)
	return out

## A load came down the chute: heap new layers around a point.
func pile_on(pos: Vector3, radius: float, layers: int) -> void:
	var r := int(ceil(radius))
	for dj in range(-r, r + 1):
		for di in range(-r, r + 1):
			var dist := Vector2(di, dj).length()
			if dist > radius:
				continue
			var c := col_at(pos.x + di, pos.z + dj)
			if locked[c] == 1:
				continue
			var add := int(round(layers * (1.0 - dist / radius)))
			if add > 0:
				cnt[c] += add
				_refresh_column(c)
