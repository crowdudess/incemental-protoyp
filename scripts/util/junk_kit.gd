class_name JunkKit
extends RefCounted
## A kit of distinct low-poly junk props. Each kind is ONE merged mesh with vertex colours,
## so piles and the landfill floor can be built from thousands of individual objects
## with a handful of MultiMesh draw calls.

const KINDS := ["box", "bag_red", "bag_black", "sharps", "tub", "crate", "tray", "organ",
	"cylinder", "monitor", "drum", "scrubs", "box_flat", "jug", "guts", "heart", "brain"]
# kinds drawn with the glossy wet flesh material
const ORGANS := ["organ", "guts", "heart", "brain"]
# rough footprint radius and height of each kind (for stacking)
const SIZE := {
	"box": Vector2(0.35, 0.4), "bag_red": Vector2(0.35, 0.4), "bag_black": Vector2(0.4, 0.45),
	"sharps": Vector2(0.25, 0.45), "tub": Vector2(0.35, 0.4), "crate": Vector2(0.35, 0.3),
	"tray": Vector2(0.35, 0.08), "organ": Vector2(0.2, 0.2), "guts": Vector2(0.25, 0.15),
	"heart": Vector2(0.12, 0.2), "brain": Vector2(0.15, 0.15), "cylinder": Vector2(0.15, 0.9),
	"monitor": Vector2(0.3, 0.35), "drum": Vector2(0.3, 0.85), "scrubs": Vector2(0.3, 0.25),
	"box_flat": Vector2(0.4, 0.2), "jug": Vector2(0.15, 0.35),
}
# relative frequency in a medical landfill
const WEIGHT := {
	"box": 18.0, "bag_red": 14.0, "bag_black": 14.0, "sharps": 8.0, "tub": 6.0, "crate": 5.0,
	"tray": 4.0, "organ": 7.0, "guts": 5.0, "heart": 2.5, "brain": 1.5, "cylinder": 3.0, "monitor": 3.0, "drum": 3.0, "scrubs": 6.0,
	"box_flat": 8.0, "jug": 6.0,
}

# Big solid props you can climb on. Value = collision box size (origin at the base).
# Everything is hospital / lab / morgue equipment.
const BIG := {
	"organ_fridge": Vector3(0.8, 1.8, 0.75), "autoclave": Vector3(0.8, 0.9, 0.7), "ambulance": Vector3(2.0, 2.3, 5.2),
	"bed": Vector3(1.0, 0.7, 2.1), "cabinet": Vector3(0.5, 1.3, 0.65), "pharmacy": Vector3(1.0, 1.9, 0.6),
	"ventilator": Vector3(0.6, 1.5, 0.6), "mattress": Vector3(1.0, 0.18, 2.0), "xray": Vector3(0.9, 0.6, 0.12),
	"biobins": Vector3(1.2, 1.2, 1.2), "wheelchair": Vector3(0.65, 0.9, 0.9), "morgue": Vector3(2.7, 2.2, 1.3),
	"gurney": Vector3(0.7, 0.9, 2.0), "body_bag": Vector3(0.6, 0.3, 1.9), "iv_stand": Vector3(0.5, 1.9, 0.5),
}
const BIG_WEIGHT := {
	"organ_fridge": 8.0, "autoclave": 8.0, "ambulance": 3.0, "bed": 8.0, "cabinet": 10.0, "pharmacy": 4.0,
	"ventilator": 6.0, "mattress": 10.0, "xray": 8.0, "biobins": 12.0, "wheelchair": 6.0, "morgue": 2.0,
	"gurney": 8.0, "body_bag": 9.0, "iv_stand": 5.0,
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
static var _wet: StandardMaterial3D

static func material_for(kind: String) -> StandardMaterial3D:
	if kind in ORGANS:
		if _wet == null:
			_wet = StandardMaterial3D.new()
			_wet.vertex_color_use_as_albedo = true
			_wet.roughness = 0.2
			_wet.clearcoat_enabled = true
			_wet.clearcoat = 1.0
			_wet.clearcoat_roughness = 0.1
		return _wet
	return material()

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
			_add(st, _box(Vector3(0.14, 0.04, 0.01)), Transform3D(Basis(), Vector3(0.12, 0.22, 0.226)), Color("b02a20"))
			_add(st, _box(Vector3(0.04, 0.14, 0.01)), Transform3D(Basis(), Vector3(0.12, 0.22, 0.226)), Color("b02a20"))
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
		"tray":
			_add(st, _box(Vector3(0.6, 0.03, 0.4)), Transform3D(Basis(), Vector3(0, 0.015, 0)), Color("a8acb0"))
			for side in [-1, 1]:
				_add(st, _box(Vector3(0.6, 0.06, 0.02)), Transform3D(Basis(), Vector3(0, 0.04, side * 0.2)), Color("9a9ea2"))
			for i in 4:
				_add(st, _box(Vector3(0.22, 0.012, 0.025)), Transform3D(Basis(Vector3.UP, 0.2 * i), Vector3(-0.15 + i * 0.1, 0.04, 0)), Color("d0d4d8"))
		"organ":
			_add(st, _lump(0.17, 0.11), Transform3D(Basis(), Vector3(0, 0.1, 0)), Color("6a1614"))
			_add(st, _lump(0.09, 0.07), Transform3D(Basis(), Vector3(0.14, 0.08, 0.05)), Color("8a2a22"))
			_add(st, _cyl(0.03, 0.03, 0.14, 6), Transform3D(Basis(Vector3.FORWARD, 1.2), Vector3(-0.15, 0.12, 0)), Color("b87a70"))
		"guts":
			for i in 3:
				var tm := TorusMesh.new()
				tm.inner_radius = 0.1 + i * 0.03
				tm.outer_radius = 0.16 + i * 0.03
				tm.rings = 12
				tm.ring_segments = 5
				_add(st, tm, Transform3D(Basis(Vector3.UP, i * 1.3) * Basis(Vector3.RIGHT, 0.2 * i), Vector3(0, 0.05 + i * 0.05, 0)), Color("b87068") if i % 2 == 0 else Color("a05a5a"))
		"heart":
			_add(st, _lump(0.11, 0.13), Transform3D(Basis(), Vector3(0, 0.13, 0)), Color("7a1818"))
			_add(st, _cyl(0.035, 0.04, 0.1, 6), Transform3D(Basis(Vector3.FORWARD, 0.4), Vector3(-0.02, 0.27, 0)), Color("c07060"))
			_add(st, _cyl(0.025, 0.03, 0.08, 6), Transform3D(Basis(), Vector3(0.05, 0.26, -0.02)), Color("4a4a8a"))
		"brain":
			_add(st, _lump(0.1, 0.08), Transform3D(Basis().scaled(Vector3(0.8, 1, 1.3)), Vector3(-0.05, 0.08, 0)), Color("d0a098"))
			_add(st, _lump(0.1, 0.08), Transform3D(Basis().scaled(Vector3(0.8, 1, 1.3)), Vector3(0.05, 0.08, 0)), Color("c89890"))
		"cylinder":
			var b := Basis(Vector3.FORWARD, PI / 2)
			_add(st, _cyl(0.13, 0.13, 0.9, 10), Transform3D(b, Vector3(0, 0.13, 0)), Color("2e5a3a"))
			_add(st, _cyl(0.07, 0.09, 0.12, 8), Transform3D(b, Vector3(0.5, 0.13, 0)), Color("8a8a84"))
		"monitor":
			_add(st, _box(Vector3(0.5, 0.36, 0.3)), Transform3D(Basis(), Vector3(0, 0.18, 0)), Color("8a8c84"))
			_add(st, _box(Vector3(0.4, 0.26, 0.01)), Transform3D(Basis(), Vector3(0, 0.2, 0.155)), Color("0a1410"))
		"drum":
			_add(st, _cyl(0.3, 0.3, 0.85, 12), Transform3D(Basis(), Vector3(0, 0.425, 0)), Color("c8a020"))
			for y in [0.2, 0.65]:
				_add(st, _cyl(0.31, 0.31, 0.04, 12), Transform3D(Basis(), Vector3(0, y, 0)), Color("1a1a16"))
			_add(st, _cyl(0.305, 0.305, 0.18, 12), Transform3D(Basis(), Vector3(0, 0.43, 0)), Color("b02a20"))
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
	var white := Color("c8c8bc")
	var red := Color("a82820")
	var steel := Color("8a8e90")
	match kind:
		"organ_fridge":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), white)
			_add(st, _box(Vector3(0.6, 1.1, 0.02)), Transform3D(I, Vector3(0, 1.1, 0.38)), Color("3a5058"))
			_add(st, _box(Vector3(0.2, 0.06, 0.01)), Transform3D(I, Vector3(0, 0.4, 0.38)), red)
			_add(st, _box(Vector3(0.06, 0.2, 0.01)), Transform3D(I, Vector3(0, 0.4, 0.38)), red)
		"autoclave":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), steel)
			_add(st, _cyl(0.28, 0.28, 0.04, 14), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.45, 0.36)), Color("6a6e70"))
			_add(st, _box(Vector3(0.12, 0.08, 0.02)), Transform3D(I, Vector3(0.25, 0.8, 0.36)), Color("2a6a3a"))
		"ambulance":
			_add(st, _box(Vector3(2.0, 1.9, 3.4)), Transform3D(I, Vector3(0, 1.3, -0.8)), Color("d8d8cc"))
			_add(st, _box(Vector3(2.0, 1.2, 1.7)), Transform3D(I, Vector3(0, 0.95, 1.7)), Color("d0d0c4"))
			_add(st, _box(Vector3(2.02, 0.25, 5.0)), Transform3D(I, Vector3(0, 1.1, 0)), red)
			_add(st, _box(Vector3(1.8, 0.5, 0.05)), Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0, 1.4, 2.5)), Color("101418"))
			_add(st, _box(Vector3(1.4, 0.15, 0.3)), Transform3D(I, Vector3(0, 2.3, 0.8)), Color("2040a0"))
			for side in [-1.0, 1.0]:
				_add(st, _box(Vector3(0.02, 0.6, 0.18)), Transform3D(I, Vector3(side * 1.01, 1.6, -0.8)), red)
				_add(st, _box(Vector3(0.02, 0.18, 0.6)), Transform3D(I, Vector3(side * 1.01, 1.6, -0.8)), red)
			for x in [-0.9, 0.9]:
				for z in [-1.7, 1.6]:
					_add(st, _cyl(0.38, 0.38, 0.28, 10), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.38, z)), Color("141414"))
		"bed":
			_add(st, _box(Vector3(1.0, 0.1, 2.1)), Transform3D(I, Vector3(0, 0.5, 0)), steel)
			_add(st, _box(Vector3(0.95, 0.15, 2.0)), Transform3D(I, Vector3(0, 0.62, 0)), Color("5a7a8a"))
			_add(st, _box(Vector3(1.0, 0.5, 0.05)), Transform3D(I, Vector3(0, 0.75, -1.03)), steel)
			_add(st, _box(Vector3(0.9, 0.04, 1.2)), Transform3D(I, Vector3(0, 0.71, 0.3)), Color("8a2a22"))
			for x in [-0.45, 0.45]:
				for z in [-0.95, 0.95]:
					_add(st, _box(Vector3(0.05, 0.5, 0.05)), Transform3D(I, Vector3(x, 0.25, z)), Color("6a6e70"))
		"gurney":
			_add(st, _box(Vector3(0.7, 0.06, 2.0)), Transform3D(I, Vector3(0, 0.8, 0)), steel)
			_add(st, _box(Vector3(0.65, 0.08, 1.9)), Transform3D(I, Vector3(0, 0.87, 0)), Color("c8c0b0"))
			for x in [-0.3, 0.3]:
				for z in [-0.9, 0.9]:
					_add(st, _box(Vector3(0.04, 0.8, 0.04)), Transform3D(I, Vector3(x, 0.4, z)), steel)
					_add(st, _cyl(0.06, 0.06, 0.04, 8), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.06, z)), Color("1a1a1a"))
		"body_bag":
			_add(st, _lump(0.35, 0.15), Transform3D(Basis().scaled(Vector3(0.85, 1.0, 2.7)), Vector3(0, 0.14, 0)), Color("1a1c20"))
			_add(st, _box(Vector3(0.02, 0.02, 1.6)), Transform3D(I, Vector3(0.05, 0.29, 0)), Color("8a8a80"))
			_add(st, _box(Vector3(0.12, 0.01, 0.08)), Transform3D(I, Vector3(0.1, 0.29, -0.7)), Color("d8d0b0"))
		"iv_stand":
			_add(st, _cyl(0.02, 0.02, 1.9, 6), Transform3D(I, Vector3(0, 0.95, 0)), steel)
			_add(st, _box(Vector3(0.5, 0.03, 0.05)), Transform3D(I, Vector3(0, 0.05, 0)), steel)
			_add(st, _box(Vector3(0.05, 0.03, 0.5)), Transform3D(I, Vector3(0, 0.05, 0)), steel)
			_add(st, _box(Vector3(0.4, 0.02, 0.02)), Transform3D(I, Vector3(0, 1.85, 0)), steel)
			_add(st, _box(Vector3(0.12, 0.2, 0.04)), Transform3D(I, Vector3(0.15, 1.7, 0)), Color("8a1010"))
		"cabinet":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), white)
			_add(st, _box(Vector3(0.2, 0.06, 0.01)), Transform3D(I, Vector3(0, 1.0, 0.33)), red)
			_add(st, _box(Vector3(0.06, 0.2, 0.01)), Transform3D(I, Vector3(0, 1.0, 0.33)), red)
			for i in 2:
				_add(st, _box(Vector3(0.4, 0.02, 0.02)), Transform3D(I, Vector3(0, 0.3 + i * 0.3, 0.33)), Color("6a6a60"))
		"pharmacy":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("4a6a8a"))
			_add(st, _box(Vector3(0.8, 1.2, 0.02)), Transform3D(I, Vector3(0, 1.15, 0.31)), Color("2a3a44"))
			for i in 4:
				for j in 5:
					_add(st, _box(Vector3(0.1, 0.12, 0.08)), Transform3D(I, Vector3(-0.3 + j * 0.15, 0.7 + i * 0.27, 0.22)), [Color("d0c8b0"), Color("b46a2a"), Color("c8ccc4")][(i + j) % 3])
		"ventilator":
			_add(st, _box(Vector3(0.5, 0.9, 0.5)), Transform3D(I, Vector3(0, 0.6, 0)), Color("d0d4d0"))
			_add(st, _box(Vector3(0.4, 0.3, 0.05)), Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 1.25, 0.15)), Color("1a2a2a"))
			_add(st, _box(Vector3(0.34, 0.22, 0.01)), Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 1.26, 0.18)), Color("1a6a4a"))
			_add(st, _box(Vector3(0.6, 0.06, 0.6)), Transform3D(I, Vector3(0, 0.1, 0)), Color("3a3a3a"))
			var tm := TorusMesh.new()
			tm.inner_radius = 0.12
			tm.outer_radius = 0.16
			tm.rings = 10
			tm.ring_segments = 5
			_add(st, tm, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.2, 0.9, 0.35)), Color("7ab0c8"))
		"mattress":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("3a5a7a"))
			_add(st, _box(Vector3(0.5, 0.01, 0.5)), Transform3D(I, Vector3(0.2, sz.y + 0.002, 0.3)), Color("4a1a14"))
		"xray":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), Color("d8d8d0"))
			_add(st, _box(Vector3(0.36, 0.48, 0.01)), Transform3D(I, Vector3(-0.2, 0.3, 0.065)), Color("6a8aa8"))
			_add(st, _box(Vector3(0.36, 0.48, 0.01)), Transform3D(I, Vector3(0.2, 0.3, 0.065)), Color("5a7a98"))
			for i in 5:
				_add(st, _box(Vector3(0.22, 0.02, 0.005)), Transform3D(I, Vector3(-0.2, 0.18 + i * 0.06, 0.072)), Color("dce8f0"))
		"biobins":
			_add(st, _box(Vector3(1.2, 0.6, 1.2)), Transform3D(I, Vector3(0, 0.3, 0)), Color("c8a020"))
			_add(st, _box(Vector3(1.22, 0.1, 1.22)), Transform3D(I, Vector3(0, 0.62, 0)), red)
			_add(st, _box(Vector3(0.9, 0.55, 0.9)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.05, 0.95, 0)), red)
			_add(st, _box(Vector3(0.3, 0.3, 0.01)), Transform3D(I, Vector3(0, 0.3, 0.61)), Color("1a1a14"))
		"wheelchair":
			_add(st, _box(Vector3(0.5, 0.06, 0.5)), Transform3D(I, Vector3(0, 0.5, 0)), Color("2a2a2a"))
			_add(st, _box(Vector3(0.5, 0.5, 0.05)), Transform3D(I, Vector3(0, 0.75, -0.25)), Color("2a2a2a"))
			for x in [-0.3, 0.3]:
				_add(st, _cyl(0.3, 0.3, 0.04, 12), Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(x, 0.3, 0)), Color("6a6e70"))
		"morgue":
			_add(st, _box(sz), Transform3D(I, Vector3(0, sz.y / 2, 0)), steel)
			for i in 3:
				for j in 3:
					_add(st, _box(Vector3(0.75, 0.6, 0.03)), Transform3D(I, Vector3(-0.88 + j * 0.88, 0.4 + i * 0.7, 0.66)), Color("a8acae"))
					_add(st, _box(Vector3(0.25, 0.05, 0.05)), Transform3D(I, Vector3(-0.88 + j * 0.88, 0.55 + i * 0.7, 0.69)), Color("4a4a48"))
			# one drawer hanging open, a sheet over what is inside
			_add(st, _box(Vector3(0.7, 0.12, 1.6)), Transform3D(I, Vector3(0.88, 0.4, 1.45)), Color("a8acae"))
			_add(st, _lump(0.28, 0.1), Transform3D(Basis().scaled(Vector3(1.0, 1.0, 2.6)), Vector3(0.88, 0.5, 1.45)), Color("d8d8cc"))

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
		mmi.material_override = material_for(kind)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out[kind] = {"node": mmi, "entries": list}
	return out
