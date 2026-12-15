class_name JunkKit
extends RefCounted
## A kit of distinct low-poly junk props. Each kind is ONE merged mesh with vertex colours,
## so piles and the landfill floor can be built from thousands of individual objects
## with a handful of MultiMesh draw calls.

const KINDS := ["box", "bag_red", "bag_black", "sharps", "tub", "crate", "pallet", "tire",
	"cylinder", "monitor", "drum", "scrubs", "box_flat", "jug"]
# rough footprint radius and height of each kind (for stacking)
const SIZE := {
	"box": Vector2(0.35, 0.4), "bag_red": Vector2(0.35, 0.4), "bag_black": Vector2(0.4, 0.45),
	"sharps": Vector2(0.25, 0.45), "tub": Vector2(0.35, 0.4), "crate": Vector2(0.35, 0.3),
	"pallet": Vector2(0.6, 0.15), "tire": Vector2(0.4, 0.25), "cylinder": Vector2(0.15, 0.9),
	"monitor": Vector2(0.3, 0.35), "drum": Vector2(0.3, 0.85), "scrubs": Vector2(0.3, 0.25),
	"box_flat": Vector2(0.4, 0.2), "jug": Vector2(0.15, 0.35),
}
# relative frequency in a medical landfill
const WEIGHT := {
	"box": 18.0, "bag_red": 14.0, "bag_black": 14.0, "sharps": 8.0, "tub": 6.0, "crate": 5.0,
	"pallet": 4.0, "tire": 3.0, "cylinder": 3.0, "monitor": 3.0, "drum": 3.0, "scrubs": 6.0,
	"box_flat": 8.0, "jug": 6.0,
}

# Big solid props you can climb on. Value = collision box size (origin at the base).
const BIG := {
	"fridge": Vector3(0.8, 1.8, 0.75), "washer": Vector3(0.7, 0.9, 0.7), "car": Vector3(1.9, 1.3, 4.2),
	"bed": Vector3(1.0, 0.7, 2.1), "cabinet": Vector3(0.5, 1.3, 0.65), "vending": Vector3(1.0, 1.9, 0.85),
	"server": Vector3(0.65, 2.0, 1.0), "mattress": Vector3(1.4, 0.25, 2.0), "tv": Vector3(0.6, 0.5, 0.55),
	"crates": Vector3(1.2, 1.2, 1.2), "wheelchair": Vector3(0.65, 0.9, 0.9), "container": Vector3(2.4, 2.6, 6.0),
}
const BIG_WEIGHT := {
	"fridge": 10.0, "washer": 10.0, "car": 4.0, "bed": 8.0, "cabinet": 10.0, "vending": 4.0,
	"server": 6.0, "mattress": 10.0, "tv": 12.0, "crates": 12.0, "wheelchair": 6.0, "container": 1.5,
}

static func pick_big(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in BIG_WEIGHT:
		total += BIG_WEIGHT[k]
	var r := rng.randf() * total
	for k in BIG_WEIGHT:
		r -= BIG_WEIGHT[k]
		if r <= 0.0:
			return k
	return "crates"

static var _meshes := {}
static var _material: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.85
		_material.metallic = 0.05
	return _material

static func pick_kind(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in KINDS:
		total += WEIGHT[k]
	var r := rng.randf() * total
	for k in KINDS:
		r -= WEIGHT[k]
		if r <= 0.0:
			return k
	return "box"

static func mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"box":
			_add(st, _box(Vector3(0.6, 0.4, 0.45)), Transform3D(Basis(), Vector3(0, 0.2, 0)), Color("8a6a3e"))
			_add(st, _box(Vector3(0.61, 0.06, 0.12)), Transform3D(Basis(), Vector3(0, 0.38, 0)), Color("b89a6a"))
			_add(st, _box(Vector3(0.2, 0.1, 0.01)), Transform3D(Basis(), Vector3(0.12, 0.22, 0.226)), Color("a02a20"))
		"box_flat":
			_add(st, _box(Vector3(0.8, 0.12, 0.55)), Transform3D(Basis(), Vector3(0, 0.06, 0)), Color("7a5e36"))
			var flap := Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.16, -0.3))
			_add(st, _box(Vector3(0.78, 0.02, 0.3)), flap, Color("8a6a3e"))
		"bag_red":
			_add(st, _lump(0.36, 0.32), Transform3D(Basis(), Vector3(0, 0.3, 0)), Color("8a1c16"))
			_add(st, _cyl(0.06, 0.04, 0.14), Transform3D(Basis(), Vector3(0, 0.62, 0)), Color("6a1410"))
		"bag_black":
			_add(st, _lump(0.42, 0.36), Transform3D(Basis(), Vector3(0, 0.34, 0)), Color("161816"))
			_add(st, _cyl(0.06, 0.04, 0.16), Transform3D(Basis(), Vector3(0, 0.72, 0)), Color("101210"))
		"sharps":
			_add(st, _box(Vector3(0.36, 0.42, 0.3)), Transform3D(Basis(), Vector3(0, 0.21, 0)), Color("c8a020"))
			_add(st, _box(Vector3(0.38, 0.07, 0.32)), Transform3D(Basis(), Vector3(0, 0.45, 0)), Color("b02a20"))
		"tub":
			_add(st, _cyl(0.32, 0.26, 0.42, 10), Transform3D(Basis(), Vector3(0, 0.21, 0)), Color("a82a22"))
			_add(st, _cyl(0.34, 0.34, 0.05, 10), Transform3D(Basis(), Vector3(0, 0.43, 0)), Color("c8c8c0"))
		"crate":
			_add(st, _box(Vector3(0.6, 0.3, 0.4)), Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("c89a1c"))
			for i in 3:
				for j in 2:
					_add(st, _cyl(0.05, 0.05, 0.3, 6), Transform3D(Basis(), Vector3(-0.18 + i * 0.18, 0.38, -0.09 + j * 0.18)), Color("3a6a3a") if (i + j) % 2 == 0 else Color("6a4a20"))
		"pallet":
			for i in 5:
				_add(st, _box(Vector3(1.0, 0.04, 0.14)), Transform3D(Basis(), Vector3(0, 0.13, -0.4 + i * 0.2)), Color("6a4a2a"))
			for x in [-0.42, 0.0, 0.42]:
				_add(st, _box(Vector3(0.12, 0.1, 0.95)), Transform3D(Basis(), Vector3(x, 0.05, 0)), Color("5a3e22"))
		"tire":
			var tm := TorusMesh.new()
			tm.inner_radius = 0.2
			tm.outer_radius = 0.4
			tm.rings = 12
			tm.ring_segments = 6
			_add(st, tm, Transform3D(Basis(), Vector3(0, 0.12, 0)), Color("141414"))
			_add(st, _cyl(0.2, 0.2, 0.12, 8), Transform3D(Basis(), Vector3(0, 0.12, 0)), Color("6a6a64"))
		"cylinder":
			var b := Basis(Vector3.FORWARD, PI / 2)
			_add(st, _cyl(0.13, 0.13, 0.9, 10), Transform3D(b, Vector3(0, 0.13, 0)), Color("2e5a3a"))
			_add(st, _cyl(0.07, 0.09, 0.12, 8), Transform3D(b, Vector3(0.5, 0.13, 0)), Color("8a8a84"))
		"monitor":
			_add(st, _box(Vector3(0.5, 0.36, 0.3)), Transform3D(Basis(), Vector3(0, 0.18, 0)), Color("8a8c84"))
			_add(st, _box(Vector3(0.4, 0.26, 0.01)), Transform3D(Basis(), Vector3(0, 0.2, 0.155)), Color("0a1410"))
		"drum":
			_add(st, _cyl(0.3, 0.3, 0.85, 12), Transform3D(Basis(), Vector3(0, 0.425, 0)), Color("24446a"))
			for y in [0.2, 0.65]:
				_add(st, _cyl(0.31, 0.31, 0.04, 12), Transform3D(Basis(), Vector3(0, y, 0)), Color("1a3050"))
		"scrubs":
			_add(st, _lump(0.32, 0.2), Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("7a9a8a"))
		"jug":
			_add(st, _cyl(0.13, 0.13, 0.3, 8), Transform3D(Basis(), Vector3(0, 0.15, 0)), Color("c8ccc4"))
			_add(st, _cyl(0.05, 0.07, 0.08, 6), Transform3D(Basis(), Vector3(0, 0.34, 0)), Color("2a6aa0"))
		_:
			_big(st, kind)
	st.generate_normals()
	var m := st.commit()
	_meshes[kind] = m
	return m

static func _big(st: SurfaceTool, kind: String) -> void:
	var sz: Vector3 = BIG[kind]
	var I := Basis()
	match kind:
		"fridge":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("b8b8a8"))
			_add(st, _box(Vector3(0.02, 0.6, 0.04)), Transform3D(I, Vector3(0.3, 1.2, 0.39)), Color("5a5a54"))
			_add(st, _box(Vector3(0.78, 0.02, 0.02)), Transform3D(I, Vector3(0, 1.25, 0.38)), Color("6a6a60"))
		"washer":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("c8c8c0"))
			_add(st, _cyl(0.24, 0.24, 0.03, 12), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.45, 0.36)), Color("2a3a44"))
		"car":
			_add(st, _box(Vector3(1.9, 0.7, 4.2)), Transform3D(I, Vector3(0, 0.55, 0)), Color("5a2a22"))
			_add(st, _box(Vector3(1.7, 0.55, 2.0)), Transform3D(I, Vector3(0, 1.1, -0.3)), Color("4a2420"))
			_add(st, _box(Vector3(1.6, 0.4, 0.05)), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.1, 0.75)), Color("101418"))
			for x in [-0.9, 0.9]:
				for z in [-1.3, 1.3]:
					_add(st, _cyl(0.33, 0.33, 0.25, 10), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.33, z)), Color("141414"))
		"bed":
			_add(st, _box(Vector3(1.0, 0.1, 2.1)), Transform3D(I, Vector3(0, 0.5, 0)), Color("8a9a9a"))
			_add(st, _box(Vector3(0.95, 0.15, 2.0)), Transform3D(I, Vector3(0, 0.62, 0)), Color("7a6a5a"))
			_add(st, _box(Vector3(1.0, 0.5, 0.05)), Transform3D(I, Vector3(0, 0.75, -1.03)), Color("8a9a9a"))
			for x in [-0.45, 0.45]:
				for z in [-0.95, 0.95]:
					_add(st, _box(Vector3(0.05, 0.5, 0.05)), Transform3D(I, Vector3(x, 0.25, z)), Color("6a6e70"))
		"cabinet":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("4a5a4a"))
			for i in 3:
				_add(st, _box(Vector3(0.4, 0.02, 0.02)), Transform3D(I, Vector3(0, 0.3 + i * 0.4, 0.33)), Color("2a2a26"))
		"vending":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("8a1a1a"))
			_add(st, _box(Vector3(0.6, 1.2, 0.02)), Transform3D(I, Vector3(-0.12, 1.15, 0.43)), Color("2a3a44"))
		"server":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("1a1c1e"))
			for i in 8:
				_add(st, _box(Vector3(0.55, 0.05, 0.02)), Transform3D(I, Vector3(0, 0.3 + i * 0.2, 0.51)), Color("2a6a3a") if i % 3 == 0 else Color("3a3c3e"))
		"mattress":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("9a8a6a"))
			_add(st, _box(Vector3(0.6, 0.01, 0.5)), Transform3D(I, Vector3(0.2, 0.255, 0.3)), Color("5a3a24"))
		"tv":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("3a3630"))
			_add(st, _box(Vector3(0.48, 0.36, 0.02)), Transform3D(I, Vector3(0, 0.26, 0.28)), Color("0e1410"))
		"crates":
			_add(st, _box(Vector3(1.2, 0.6, 1.2)), Transform3D(I, Vector3(0, 0.3, 0)), Color("6a5030"))
			_add(st, _box(Vector3(0.9, 0.6, 0.9)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.05, 0.9, 0)), Color("7a5e36"))
		"wheelchair":
			_add(st, _box(Vector3(0.5, 0.06, 0.5)), Transform3D(I, Vector3(0, 0.5, 0)), Color("2a2a2a"))
			_add(st, _box(Vector3(0.5, 0.5, 0.05)), Transform3D(I, Vector3(0, 0.75, -0.25)), Color("2a2a2a"))
			for x in [-0.3, 0.3]:
				_add(st, _cyl(0.3, 0.3, 0.04, 12), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.3, 0)), Color("6a6e70"))
		"container":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("5a2a1a"))
			for i in 10:
				_add(st, _box(Vector3(2.45, 2.4, 0.06)), Transform3D(I, Vector3(0, 1.3, -2.8 + i * 0.62)), Color("4a2214"))

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _cyl(rt: float, rb: float, h: float, segs := 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

static func _lump(r: float, h: float) -> ArrayMesh:
	# low-poly squashed sphere with noise: a stuffed bag
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 5
	var arrays := s.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.frequency = 3.0
	for i in v.size():
		var p := v[i] * (1.0 + n.get_noise_3dv(v[i]) * 0.25)
		p.y *= h / r
		v[i] = p
	arrays[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am

## Append a mesh's triangles into the SurfaceTool with a transform and a flat colour.
static func _add(st: SurfaceTool, m: Mesh, xf: Transform3D, col: Color) -> void:
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var order: PackedInt32Array
	if idx == null or (idx as PackedInt32Array).is_empty():
		order = PackedInt32Array(range(verts.size()))
	else:
		order = idx
	# flat-shaded look: no shared normals, slight per-face shade variance
	for i in range(0, order.size(), 3):
		var shade := 0.9 + 0.2 * fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		for k in 3:
			st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
			st.add_vertex(xf * verts[order[i + k]])

## Builds MultiMeshInstance3D nodes for a list of [kind, Transform3D, Color] entries.
## Entries are kept in the given order so callers can hide the "last" ones with
## visible_instance_count (piles sort by height so searching removes from the top).
static func build(entries: Array, shadows := true) -> Dictionary:
	var by_kind := {}
	for e in entries:
		if not by_kind.has(e[0]):
			by_kind[e[0]] = []
		by_kind[e[0]].append(e)
	var out := {}
	for kind in by_kind:
		var list: Array = by_kind[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][1])
			mm.set_instance_color(i, list[i][2])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out[kind] = {"node": mmi, "entries": list}
	return out
