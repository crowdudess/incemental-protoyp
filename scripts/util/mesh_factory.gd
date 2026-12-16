class_name MF
extends RefCounted
## Procedural meshes, materials and textures. The game ships with zero art assets:
## everything is generated at runtime from primitives, noise and images.

static var _mats := {}
static var _texs := {}

# ---------------- materials ----------------
static func mat(color: Color, rough := 0.8, metal := 0.1, emissive := Color.BLACK, emission := 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [color.to_html(), rough, metal, emissive.to_html(), emission]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = emissive
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m

static func glass(color: Color, alpha := 0.6, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.metallic = 0.2
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

static func noise_tex(key: String, seed: int, freq: float, colors: Array, size := 256, fractal := 5) -> NoiseTexture2D:
	if _texs.has(key):
		return _texs[key]
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = fractal
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offs.append(float(i) / maxf(1.0, colors.size() - 1.0))
		cols.append(colors[i])
	g.offsets = offs
	g.colors = cols
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	t.color_ramp = g
	_texs[key] = t
	return t

static func noise_normal(key: String, seed: int, freq: float) -> NoiseTexture2D:
	if _texs.has(key):
		return _texs[key]
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	t.noise = n
	_texs[key] = t
	return t

static func textured(key: String, albedo: Texture2D, uv_scale: float, rough := 0.9, metal := 0.0, normal_key := "") -> StandardMaterial3D:
	var mk := "tm_" + key
	if _mats.has(mk):
		return _mats[mk]
	var m := StandardMaterial3D.new()
	m.albedo_texture = albedo
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	if normal_key != "":
		m.normal_enabled = true
		m.normal_texture = noise_normal(normal_key, key.hash(), 0.05)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[mk] = m
	return m

static func mud() -> StandardMaterial3D:
	return textured("mud", noise_tex("mud", 3, 0.02, [Color("1c1913"), Color("2c261c"), Color("3d3426"), Color("4a3f2e"), Color("2e3322")]), 0.08, 0.95, 0.0, "mudn")

static func rust() -> StandardMaterial3D:
	return textured("rust", noise_tex("rust", 7, 0.03, [Color("2a1a10"), Color("5a3a24"), Color("7a4a28"), Color("4a3a30"), Color("6a6a60")]), 0.5, 0.85, 0.35, "rustn")

static func metal() -> StandardMaterial3D:
	return textured("metal", noise_tex("metal", 11, 0.015, [Color("3a3c3a"), Color("5a5e5c"), Color("4c4a44"), Color("6a5a40")]), 0.4, 0.6, 0.65, "metn")

static func green_metal() -> StandardMaterial3D:
	return textured("gmetal", noise_tex("gmetal", 13, 0.02, [Color("26301f"), Color("3c4a38"), Color("4a5a44"), Color("5a4030")]), 0.4, 0.75, 0.4)

static func concrete() -> StandardMaterial3D:
	return textured("concrete", noise_tex("concrete", 17, 0.05, [Color("3a3a34"), Color("4e4e48"), Color("5a5a54"), Color("44483e")]), 0.3, 0.95, 0.0, "conn")

static func junk() -> StandardMaterial3D:
	return textured("junk", noise_tex("junk", 19, 0.035, [Color("141210"), Color("2a2418"), Color("3a3226"), Color("2e2a20"), Color("4a4232"), Color("22201a"), Color("5a5040"), Color("1c1a14")], 256, 3), 0.35, 0.92, 0.05, "junkn")

static func rock() -> StandardMaterial3D:
	return textured("rock", noise_tex("rock", 41, 0.03, [Color("141310"), Color("24221c"), Color("2e2b24"), Color("1c1a16"), Color("3a362c")]), 0.15, 0.95, 0.0, "rockn")

static func terrain() -> StandardMaterial3D:
	return textured("terrain", noise_tex("terrain", 43, 0.06, [Color("0e0d0a"), Color("1e1a14"), Color("2a241a"), Color("181612"), Color("3a3020"), Color("221e18")], 256, 3), 0.25, 0.95, 0.0, "terrn")

static func bag() -> StandardMaterial3D:
	return textured("bag", noise_tex("bag", 23, 0.06, [Color("121412"), Color("1e211e"), Color("2a2e2a"), Color("161816")]), 1.0, 0.35, 0.1)

static func red_bag() -> StandardMaterial3D:
	return textured("rbag", noise_tex("rbag", 29, 0.06, [Color("4a1010"), Color("6a1a18"), Color("7a2a22"), Color("501414")]), 1.0, 0.4, 0.1)

static func hazard() -> StandardMaterial3D:
	if _mats.has("hazard"):
		return _mats["hazard"]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var stripe := int((x + y) / 16.0) % 2 == 0
			img.set_pixel(x, y, Color("c8a020") if stripe else Color("1a1a14"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.8
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1, 1, 1)
	_mats["hazard"] = m
	return m

static func chainlink() -> StandardMaterial3D:
	if _mats.has("chain"):
		return _mats["chain"]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in 32:
		for o in [0, 1]:
			img.set_pixel(i, (i + o) % 32, Color(0.6, 0.6, 0.55, 1))
			img.set_pixel(i, (31 - i + o) % 32, Color(0.6, 0.6, 0.55, 1))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.metallic = 0.6
	m.roughness = 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mats["chain"] = m
	return m

# ---------------- primitives ----------------
static func box(size: Vector3, m: Material, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func cyl(r_top: float, r_bot: float, h: float, m: Material, pos := Vector3.ZERO, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	return mi

static func sphere(r: float, m: Material, pos := Vector3.ZERO, segs := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = max(4, segs / 2)
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	return mi

static func capsule(r: float, h: float, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 3
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	return mi

## A lumpy rock-like mesh: a low-poly sphere with noise displacement. Used for garbage mounds.
static func lumpy(radius: float, height: float, seed: int, m: Material, rough := 0.35) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 20
	s.rings = 10
	var arrays := s.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = seed
	n.frequency = 0.9 / radius
	for i in verts.size():
		var v := verts[i]
		var k := 1.0 + n.get_noise_3dv(v) * rough
		v *= k
		v.y = v.y * (height / radius)
		if v.y < 0.0:
			v.y *= 0.05
		verts[i] = v
	arrays[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(am, 0)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi

static func label(text: String, size := 64, color := Color("c8b890"), outline := 8) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.modulate = color
	l.outline_size = outline
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.pixel_size = 0.005
	return l

## A warning sign board with text.
static func sign_board(lines: String, w := 1.6, h := 0.9, bg := Color("b08a1c"), fg := Color("141410")) -> Node3D:
	var n := Node3D.new()
	n.add_child(box(Vector3(w, h, 0.04), mat(bg, 0.85, 0.2)))
	var l := label(lines, 48, fg, 0)
	l.position = Vector3(0, 0, 0.03)
	l.width = w / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.double_sided = false
	n.add_child(l)
	var back := label(lines, 48, fg, 0)
	back.position = Vector3(0, 0, -0.03)
	back.rotation.y = PI
	back.width = l.width
	back.autowrap_mode = TextServer.AUTOWRAP_WORD
	back.double_sided = false
	n.add_child(back)
	return n

## Glossy, wet-looking flesh material for organs.
static func wet(c: Color, rough := 0.18) -> StandardMaterial3D:
	var key := "wet|%s|%s" % [c.to_html(), rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	_mats[key] = m
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.1
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	return m

# ---------------- plasma blood ----------------
## Glowing plasma blood: one shared material, so pulsing it pulses every tube.
static func plasma_mat() -> StandardMaterial3D:
	if _mats.has("plasma"):
		return _mats["plasma"]
	var m := mat(Color("5a0408"), 0.15, 0.0, Color("c0101a"), 0.4)
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	_mats["plasma"] = m
	return m

## Ribbed flesh hose: translucent meat stretched over a rusted coil, with rust clamps.
static func flesh_hose_mat() -> StandardMaterial3D:
	if _mats.has("hose"):
		return _mats["hose"]
	var m := wet(Color("8a3a34"), 0.45).duplicate()
	m.clearcoat = 0.4
	m.rim = 0.1
	m.albedo_color = Color.WHITE
	m.albedo_texture = noise_tex("hose", 13, 0.12, [Color("2a0e0c"), Color("5a2a24"), Color("3a1612"), Color("1e0a08")], 64, 3)
	m.uv1_scale = Vector3(1, 8, 1)
	m.emission_enabled = true
	m.emission = Color("a01810")
	m.emission_energy_multiplier = 0.0
	_mats["hose"] = m
	return m

## A tube through the given world points (y-up cylinders between them),
## with flesh joints and rusted clamps. Add the result to a node at the origin.
static func tube(points: Array, r := 0.07, m: Material = null) -> Node3D:
	var root := Node3D.new()
	var hose: Material = m if m != null else flesh_hose_mat()
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := b - a
		var len := d.length()
		if len < 0.01:
			continue
		var y := d / len
		var ref := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var x := ref.cross(y).normalized()
		var z := x.cross(y)
		var seg := Node3D.new()
		seg.transform = Transform3D(Basis(x, y, z), (a + b) / 2.0)
		var c := cyl(r, r, len, hose, Vector3.ZERO, 10)
		seg.add_child(c)
		for k in int(len / 1.3):
			seg.add_child(cyl(r * 1.35, r * 1.35, 0.07, rust(), Vector3(0, -len / 2.0 + 0.65 + k * 1.3, 0), 8))
		root.add_child(seg)
		root.add_child(sphere(r * 1.3, wet(Color("7a2a26"), 0.2), b, 8))
	return root

# ---------------- items ----------------
static func item_mesh(id: String) -> Node3D:
	var d: Dictionary = ItemDB.ITEMS[id]
	var root := Node3D.new()
	var c: Color = d["color"]
	match d["shape"]:
		"bag":
			var m := lumpy(0.16, 0.14, id.hash(), mat(c, 0.95), 0.4)
			m.position.y = 0.0
			root.add_child(m)
		"cylinder":
			var cy := cyl(0.07, 0.07, 0.32, mat(c, 0.5, 0.5))
			cy.rotation.z = PI / 2
			root.add_child(cy)
			var cap := cyl(0.05, 0.06, 0.05, mat(Color("333333")))
			cap.rotation.z = PI / 2
			cap.position.x = 0.18
			root.add_child(cap)
		"flat":
			root.add_child(box(Vector3(0.28, 0.04, 0.2), glass(c, 0.9)))
		"syringe":
			var b := cyl(0.025, 0.025, 0.22, glass(c, 0.8, 0.2))
			b.rotation.z = PI / 2
			root.add_child(b)
			var nd := cyl(0.004, 0.004, 0.12, mat(Color("cccccc"), 0.2, 0.9))
			nd.rotation.z = PI / 2
			nd.position.x = 0.17
			root.add_child(nd)
			root.add_child(box(Vector3(0.02, 0.07, 0.07), mat(Color("eeeeee")), Vector3(-0.12, 0, 0)))
		"box":
			root.add_child(box(Vector3(0.32, 0.2, 0.24), mat(c, 0.6, 0.35)))
			root.add_child(box(Vector3(0.33, 0.03, 0.25), mat(Color("1a1a1a")), Vector3(0, 0.05, 0)))
		"vial":
			for i in 3:
				root.add_child(cyl(0.03, 0.03, 0.14, glass(c, 0.7, 0.4), Vector3((i - 1) * 0.07, 0.07, 0)))
		"jar":
			root.add_child(cyl(0.1, 0.1, 0.24, glass(c, 0.7, 0.3), Vector3(0, 0.12, 0)))
			root.add_child(cyl(0.105, 0.105, 0.03, mat(Color("444444"), 0.4, 0.7), Vector3(0, 0.255, 0)))
			var thing := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.02
			tm.outer_radius = 0.06
			thing.mesh = tm
			thing.material_override = mat(Color("c8b0a0"), 0.6)
			thing.position.y = 0.12
			thing.rotation = Vector3(0.7, 0.3, 1.1)
			root.add_child(thing)
		"paper":
			var p := box(Vector3(0.21, 0.012, 0.28), mat(Color("ff9a9a") if d["rarity"] == "legendary" else c, 0.95))
			root.add_child(p)
			var stamp := box(Vector3(0.12, 0.002, 0.03), mat(Color("a02020")), Vector3(0, 0.008, -0.08))
			root.add_child(stamp)
			for i in 6:
				root.add_child(box(Vector3(0.08 + randf() * 0.08, 0.002, 0.008), mat(Color("2a2a2a")), Vector3(-0.02, 0.008, -0.03 + i * 0.025)))
		"eye":
			root.add_child(sphere(0.06, mat(Color("eee8e0"), 0.15), Vector3.ZERO))
			var iris := cyl(0.028, 0.028, 0.01, mat(Color("4a6a8a"), 0.1), Vector3(0, 0, 0.056), 12)
			iris.rotation.x = PI / 2
			root.add_child(iris)
			var pupil := cyl(0.013, 0.013, 0.012, mat(Color("050505"), 0.05), Vector3(0, 0, 0.06), 10)
			pupil.rotation.x = PI / 2
			root.add_child(pupil)
			var nerve := cyl(0.012, 0.006, 0.09, wet(Color("a04040")), Vector3(0, 0, -0.09), 6)
			nerve.rotation.x = PI / 2
			root.add_child(nerve)
		"kidney":
			var k1 := lumpy(0.07, 0.045, id.hash(), wet(c), 0.15)
			k1.scale = Vector3(1.0, 1.0, 1.6)
			k1.position = Vector3(0.02, 0, 0)
			root.add_child(k1)
			var hil := cyl(0.012, 0.012, 0.08, wet(Color("8a6a9a")), Vector3(-0.06, 0, 0), 6)
			hil.rotation.z = PI / 2
			root.add_child(hil)
		"heart":
			var h := lumpy(0.1, 0.12, id.hash(), wet(c), 0.2)
			h.scale = Vector3(1.0, 1.0, 0.85)
			root.add_child(h)
			var apex := sphere(0.06, wet(c), Vector3(0.02, -0.09, 0.01))
			apex.scale = Vector3(0.8, 1.3, 0.8)
			root.add_child(apex)
			var aorta := cyl(0.03, 0.035, 0.1, wet(Color("c87a6a")), Vector3(-0.02, 0.13, 0), 8)
			aorta.rotation.z = 0.4
			root.add_child(aorta)
			root.add_child(cyl(0.022, 0.025, 0.08, wet(Color("5a5a9a")), Vector3(0.05, 0.12, -0.02), 8))
			for i in 4:
				var v := cyl(0.005, 0.005, 0.14, wet(Color("3a3a7a") if c.g < 0.3 else Color("1a3a10")), Vector3(-0.05 + i * 0.03, 0.0, 0.085), 4)
				v.rotation = Vector3(0.1, 0, 0.3 - i * 0.2)
				root.add_child(v)
		"brain":
			for side in [-1.0, 1.0]:
				var hemi := lumpy(0.09, 0.075, id.hash() + int(side), wet(c, 0.35), 0.35)
				hemi.scale = Vector3(0.75, 1.0, 1.35)
				hemi.position = Vector3(side * 0.05, 0.0, 0.0)
				root.add_child(hemi)
			var stem := cyl(0.025, 0.018, 0.08, wet(c.darkened(0.2)), Vector3(0, -0.08, -0.04), 6)
			stem.rotation.x = 0.4
			root.add_child(stem)
		"lung":
			for side in [-1.0, 1.0]:
				var lobe := lumpy(0.09, 0.14, id.hash() + int(side * 3), wet(c, 0.45), 0.3)
				lobe.scale = Vector3(0.7, 1.0, 0.6)
				lobe.position = Vector3(side * 0.07, 0, 0)
				root.add_child(lobe)
				var spot := lumpy(0.035, 0.03, id.hash() + 7, mat(Color("1a1414"), 0.6), 0.4)
				spot.position = Vector3(side * 0.08, -0.03, 0.04)
				root.add_child(spot)
			root.add_child(cyl(0.018, 0.018, 0.1, wet(Color("e0d0c0")), Vector3(0, 0.12, 0), 8))
		"liver":
			var lv := lumpy(0.13, 0.06, id.hash(), wet(c), 0.15)
			lv.scale = Vector3(1.4, 1.0, 0.9)
			root.add_child(lv)
			var lv2 := lumpy(0.07, 0.04, id.hash() + 1, wet(c), 0.15)
			lv2.position = Vector3(-0.13, 0.01, 0.02)
			root.add_child(lv2)
			root.add_child(sphere(0.025, wet(Color("3a6a2a")), Vector3(0.04, -0.04, 0.06)))
		"stomach":
			var st1 := capsule(0.06, 0.24, wet(c, 0.3))
			st1.rotation.z = PI / 2 - 0.4
			root.add_child(st1)
			var st2 := sphere(0.08, wet(c, 0.3), Vector3(-0.07, 0.03, 0))
			root.add_child(st2)
		"intestine":
			for i in 4:
				var t := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = 0.06 + i * 0.012
				tm.outer_radius = 0.09 + i * 0.012
				tm.rings = 14
				tm.ring_segments = 6
				t.mesh = tm
				t.material_override = wet(c.lerp(Color("a06a70"), i * 0.2), 0.3)
				t.position = Vector3(randf_range(-0.02, 0.02), i * 0.035, randf_range(-0.02, 0.02))
				t.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
				root.add_child(t)
		"tumor":
			root.add_child(lumpy(0.11, 0.1, id.hash(), wet(c, 0.4), 0.55))
			for i in 5:
				var nod := lumpy(0.04, 0.04, id.hash() + i, wet(c.lerp(Color("6a2a2a"), 0.4), 0.4), 0.5)
				var a := TAU * i / 5.0
				nod.position = Vector3(cos(a) * 0.09, randf_range(-0.03, 0.06), sin(a) * 0.09)
				root.add_child(nod)
		"bodybag":
			var bag := lumpy(0.22, 0.13, id.hash(), mat(c, 0.35, 0.1), 0.25)
			bag.scale = Vector3(1.0, 1.0, 3.2)
			root.add_child(bag)
			root.add_child(box(Vector3(0.015, 0.012, 1.1), mat(Color("8a8a80"), 0.3, 0.8), Vector3(0.04, 0.125, 0)))
			root.add_child(box(Vector3(0.03, 0.02, 0.05), mat(Color("b0b0a8"), 0.3, 0.9), Vector3(0.04, 0.13, 0.5)))
			root.add_child(box(Vector3(0.09, 0.005, 0.06), mat(Color("e0d8b8")), Vector3(-0.06, 0.13, -0.6)))
		"sharpsbin":
			root.add_child(cyl(0.12, 0.1, 0.3, mat(c, 0.5), Vector3(0, 0, 0), 12))
			root.add_child(cyl(0.125, 0.125, 0.06, mat(Color("b02018"), 0.5), Vector3(0, 0.17, 0), 12))
			root.add_child(box(Vector3(0.06, 0.02, 0.03), mat(Color("1a1a1a")), Vector3(0.05, 0.2, 0)))
			root.add_child(box(Vector3(0.1, 0.08, 0.005), mat(Color("1a1a1a")), Vector3(0, 0.0, 0.112)))
		"cooler":
			var body := capsule(0.14, 0.42, mat(c, 0.55))
			body.rotation.z = PI / 2
			body.scale = Vector3(1.0, 1.0, 0.9)
			root.add_child(body)
			var lid := capsule(0.145, 0.43, mat(Color("b02020"), 0.5))
			lid.rotation.z = PI / 2
			lid.scale = Vector3(0.35, 1.0, 0.92)
			lid.position.y = 0.1
			root.add_child(lid)
			var handle := cyl(0.015, 0.015, 0.22, mat(Color("2a2a2a")), Vector3(0, 0.2, 0))
			handle.rotation.z = PI / 2
			root.add_child(handle)
			root.add_child(box(Vector3(0.14, 0.08, 0.01), mat(Color("e8c020"), 0.6), Vector3(0, -0.02, 0.13)))
		"piston":
			var corr := rust()
			var barrel := cyl(0.05, 0.05, 0.24, corr)
			barrel.rotation.z = PI / 2
			barrel.position.x = -0.06
			root.add_child(barrel)
			var rod := cyl(0.018, 0.018, 0.2, mat(Color("8a8a86"), 0.3, 0.9))
			rod.rotation.z = PI / 2
			rod.position.x = 0.14
			root.add_child(rod)
			for x in [-0.19, 0.24]:
				var eye := cyl(0.03, 0.03, 0.03, corr)
				eye.position.x = x
				root.add_child(eye)
		"wiring":
			var cols := [Color("2a2622"), Color("8a2a1a"), Color("2a4a7a"), Color("b09a30")]
			for i in 7:
				var w := cyl(0.008, 0.008, 0.3, mat(cols[i % cols.size()], 0.7))
				w.rotation = Vector3(randf_range(-1, 1), randf_range(0, PI), PI / 2 + randf_range(-0.6, 0.6))
				w.position = Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.03), randf_range(-0.04, 0.04))
				root.add_child(w)
			root.add_child(box(Vector3(0.06, 0.03, 0.04), rust(), Vector3(0.14, 0, 0)))
			root.add_child(box(Vector3(0.05, 0.03, 0.04), mat(Color("1a1a1a"), 0.6), Vector3(-0.14, 0.01, 0.02)))
		"servo":
			var corr2 := rust()
			root.add_child(cyl(0.09, 0.09, 0.18, corr2))
			root.add_child(box(Vector3(0.24, 0.04, 0.2), corr2, Vector3(0, -0.1, 0)))
			var shaft := cyl(0.015, 0.015, 0.1, mat(Color("9a9a96"), 0.3, 0.9))
			shaft.position.y = 0.13
			root.add_child(shaft)
			for i in 6:
				var fin := box(Vector3(0.19, 0.012, 0.012), mat(Color("4a3a2c"), 0.8, 0.4), Vector3(0, -0.06 + i * 0.025, 0.09))
				root.add_child(fin)
		"dewar":
			root.add_child(cyl(0.16, 0.16, 0.42, mat(c, 0.25, 0.9), Vector3(0, 0, 0), 16))
			root.add_child(cyl(0.09, 0.12, 0.08, mat(Color("9aa0a6"), 0.3, 0.9), Vector3(0, 0.25, 0), 14))
			root.add_child(cyl(0.06, 0.06, 0.06, mat(Color("2a4a8a"), 0.4, 0.3), Vector3(0, 0.31, 0), 12))
			for side in [-1.0, 1.0]:
				root.add_child(box(Vector3(0.03, 0.14, 0.04), mat(Color("4a4a4e"), 0.3, 0.9), Vector3(side * 0.14, 0.24, 0)))
			root.add_child(box(Vector3(0.2, 0.06, 0.005), glass(Color("a0e0ff"), 0.8, 1.2), Vector3(0, 0.05, 0.161)))
			var frost := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.17
			fm.height = 0.1
			frost.mesh = fm
			frost.material_override = glass(Color(0.85, 0.95, 1.0), 0.35, 0.3)
			frost.position.y = 0.22
			root.add_child(frost)
		"plasmacan":
			# rusted jerrycan with a flesh bladder stitched in behind a glass slot
			var shell := mat(c, 0.75, 0.45)
			root.add_child(box(Vector3(0.34, 0.42, 0.16), shell, Vector3(0, 0.21, 0)))
			root.add_child(box(Vector3(0.36, 0.04, 0.17), rust(), Vector3(0, 0.12, 0)))
			root.add_child(box(Vector3(0.36, 0.04, 0.17), rust(), Vector3(0, 0.32, 0)))
			for x in [-0.1, 0.1]:
				root.add_child(box(Vector3(0.03, 0.1, 0.04), rust(), Vector3(x, 0.47, 0)))
			root.add_child(box(Vector3(0.24, 0.03, 0.05), rust(), Vector3(0, 0.52, 0)))
			var spout := cyl(0.025, 0.035, 0.12, mat(Color("3a3a36"), 0.5, 0.7), Vector3(0.13, 0.47, 0))
			spout.rotation.z = -0.5
			root.add_child(spout)
			root.add_child(box(Vector3(0.07, 0.34, 0.012), glass(Color("302020"), 0.35), Vector3(-0.1, 0.21, 0.082)))
			var lvl := box(Vector3(0.06, 0.32, 0.01), plasma_mat(), Vector3(-0.1, 0.05, 0.08), false)
			lvl.name = "Level"
			root.add_child(lvl)
			var flesh := lumpy(0.08, 0.07, 77, wet(Color("8a3a30"), 0.2), 0.45)
			flesh.position = Vector3(0.08, 0.2, 0.08)
			flesh.scale = Vector3(1, 1.4, 0.5)
			root.add_child(flesh)
			for i in 4:
				root.add_child(box(Vector3(0.05, 0.008, 0.01), mat(Color("1a1210"), 0.9), Vector3(0.08, 0.12 + i * 0.05, 0.12)))
		"cure":
			root.add_child(box(Vector3(0.34, 0.08, 0.12), mat(Color("7a8288"), 0.3, 0.9)))
			root.add_child(box(Vector3(0.06, 0.085, 0.125), mat(Color("20a060"), 0.5, 0.2, Color("20a060"), 1.0), Vector3(-0.12, 0, 0)))
			var g := cyl(0.025, 0.025, 0.2, glass(Color("40ffb0"), 0.9, 3.0), Vector3(0, 0.06, 0))
			g.rotation.z = PI / 2
			root.add_child(g)
			var n2 := cyl(0.004, 0.004, 0.1, mat(Color("dddddd"), 0.2, 1.0), Vector3(0.15, 0.06, 0))
			n2.rotation.z = PI / 2
			root.add_child(n2)
			var light := OmniLight3D.new()
			light.light_color = Color("40ffb0")
			light.light_energy = 1.5
			light.omni_range = 3.0
			light.position.y = 0.15
			root.add_child(light)
	var s := 0.7 + minf(1.3, pow(float(d["weight"]), 1.0 / 3.0) * 0.45)
	root.scale = Vector3.ONE * s
	# rarity glow so rare finds read in the gloom
	var ri := ItemDB.RARITY_ORDER.find(d["rarity"])
	if ri >= 2:
		var glow := OmniLight3D.new()
		glow.light_color = ItemDB.RARITY_COLORS[d["rarity"]]
		glow.light_energy = 0.6 + ri * 0.3
		glow.omni_range = 1.5
		glow.shadow_enabled = false
		glow.position.y = 0.25
		root.add_child(glow)
	return root

# ---------------- workers ----------------
## Hazmat-suited humanoid. Returns pivots for procedural walk animation.
## A helper monster: human flesh grown around rusted machine parts. A lumpy
## mass of stitched meat with corroded plates bolted into it, six rusted piston legs with raw
## flesh at the joints, a corroded motor on its back cabled into the meat, a rusted cage
## for finds, an eyeball in a rusted camera housing and a hydraulic arm with hook fingers.
## Front is +Z. keys: root, body, arm (shoulder pivot), elbow, claw_l, claw_r, head,
## eye (OmniLight3D), legs (hip pivots swung around X), bag (the load in the cage).
static func flesh_thing(tint: Color, eye_color: Color, size := 1.0) -> Dictionary:
	var root := Node3D.new()
	var skin := wet(Color("a85a50").lerp(tint, 0.25), 0.3)
	var raw := wet(Color("7a1c18"), 0.15)
	var pale := wet(Color("c89a88"), 0.35)
	var corroded := rust()
	var steel := mat(Color("4a4844"), 0.55, 0.7)
	var bone := mat(Color("d8cdb0"), 0.6)
	var cable := mat(Color("141210"), 0.7, 0.2)
	var stitch := mat(Color("1a1210"), 0.9)
	var body := Node3D.new()
	body.scale = Vector3.ONE * size
	root.add_child(body)
	# the mass: overlapping lumps of meat, stitched together
	var lumps := [[Vector3(0, 0.5, 0.05), 0.34, 0.3, skin], [Vector3(-0.16, 0.48, -0.22), 0.26, 0.26, pale],
		[Vector3(0.18, 0.5, -0.18), 0.24, 0.24, skin], [Vector3(0.05, 0.6, 0.25), 0.22, 0.22, raw]]
	for i in lumps.size():
		var l: Array = lumps[i]
		var m := lumpy(l[1], l[2], 31 + i, l[3], 0.4)
		m.position = l[0]
		body.add_child(m)
	for i in 5:
		var st := box(Vector3(0.012, 0.012, 0.12), stitch, Vector3(-0.2 + i * 0.1, 0.72, 0.02 + (i % 2) * 0.05))
		st.rotation.y = 0.6 if i % 2 == 0 else -0.6
		body.add_child(st)
	# rusted plates bolted straight into the meat
	for pl in [[Vector3(0.3, 0.035, 0.26), Vector3(0.02, 0.76, 0.1), Vector3(0.15, 0.3, 0.05)],
			[Vector3(0.035, 0.2, 0.3), Vector3(0.31, 0.52, 0.02), Vector3(0, 0, -0.25)],
			[Vector3(0.035, 0.18, 0.26), Vector3(-0.3, 0.5, -0.06), Vector3(0, 0.1, 0.2)],
			[Vector3(0.24, 0.16, 0.035), Vector3(0.0, 0.5, 0.36), Vector3(0.1, 0, 0)]]:
		var plate := box(pl[0], corroded, pl[1])
		plate.rotation = pl[2]
		body.add_child(plate)
		for k in 2:
			var bolt := sphere(0.014, steel, pl[1] + Vector3(-0.06 + k * 0.12, 0.02, 0.0).rotated(Vector3.UP, pl[2].y), 5)
			body.add_child(bolt)
	# organs pushing through the skin between the plates
	var o1 := sphere(0.08, wet(Color("5a1010"), 0.12), Vector3(0.24, 0.62, 0.2), 8)
	o1.scale = Vector3(1.0, 0.7, 1.2)
	body.add_child(o1)
	# a corroded motor on its back, cabled into the flesh, with a little exhaust stack
	body.add_child(box(Vector3(0.22, 0.16, 0.18), corroded, Vector3(0.12, 0.78, -0.42)))
	body.add_child(cyl(0.06, 0.06, 0.2, steel, Vector3(0.12, 0.78, -0.42), 10))
	body.add_child(cyl(0.025, 0.03, 0.22, corroded, Vector3(0.2, 0.95, -0.46), 6))
	for c in [[Vector3(0.04, 0.7, -0.33), 0.5], [Vector3(0.2, 0.68, -0.31), -0.4]]:
		var cb := cyl(0.018, 0.018, 0.22, cable, c[0], 5)
		cb.rotation.x = 1.0
		cb.rotation.z = c[1]
		body.add_child(cb)
	# six legs: rusted piston thigh -> flesh knee -> rusted shin -> steel spike
	var legs: Array = []
	for side in [-1.0, 1.0]:
		for z in [-0.26, 0.0, 0.26]:
			var hip := Node3D.new()
			hip.position = Vector3(side * 0.28, 0.46, z)
			hip.rotation.z = side * 0.9
			hip.add_child(sphere(0.06, raw, Vector3.ZERO, 6))
			hip.add_child(box(Vector3(0.06, 0.34, 0.06), corroded, Vector3(0, -0.17, 0)))
			hip.add_child(cyl(0.018, 0.018, 0.3, steel, Vector3(0.04 * side, -0.16, 0.03), 6))
			var knee := Node3D.new()
			knee.position = Vector3(0, -0.34, 0)
			knee.rotation.z = -side * 1.5
			knee.add_child(sphere(0.055, skin, Vector3.ZERO, 6))
			knee.add_child(box(Vector3(0.045, 0.34, 0.045), corroded, Vector3(0, -0.17, 0)))
			knee.add_child(cyl(0.004, 0.025, 0.12, steel, Vector3(0, -0.4, 0), 5))
			hip.add_child(knee)
			body.add_child(hip)
			legs.append(hip)
	# the cage on its back: rusted bars and a couple of real ribs
	for i in 4:
		var rib := Node3D.new()
		rib.position = Vector3(-0.08, 0.7, -0.38 + i * 0.1)
		for side in [-1.0, 1.0]:
			var r := box(Vector3(0.025, 0.28, 0.025), bone if (i + int(side)) % 3 == 0 else corroded, Vector3(side * 0.14, 0.1, 0))
			r.rotation.z = -side * 0.35
			rib.add_child(r)
		body.add_child(rib)
	body.add_child(box(Vector3(0.03, 0.03, 0.4), corroded, Vector3(-0.08, 0.7, -0.23)))
	var load := lumpy(0.15, 0.16, 7, bag(), 0.4)
	load.position = Vector3(-0.08, 0.78, -0.24)
	load.visible = false
	body.add_child(load)
	# an eyeball in a rusted camera housing, on a stalk of cable and meat
	body.add_child(cyl(0.022, 0.022, 0.34, cable, Vector3(-0.12, 0.84, 0.27), 6))
	body.add_child(capsule(0.03, 0.2, skin, Vector3(-0.12, 0.76, 0.26)))
	var head := Node3D.new()
	head.position = Vector3(-0.12, 1.02, 0.28)
	body.add_child(head)
	var housing := cyl(0.1, 0.1, 0.16, corroded, Vector3(0, 0, -0.03), 10)
	housing.rotation.x = PI / 2
	head.add_child(housing)
	head.add_child(sphere(0.08, wet(Color("e8e2d8"), 0.08), Vector3(0, 0, 0.04), 12))
	var iris := sphere(0.038, mat(Color("200404"), 0.2, 0.0, eye_color, 2.0), Vector3(0, 0, 0.1), 8)
	iris.scale = Vector3(1, 1, 0.5)
	head.add_child(iris)
	head.add_child(sphere(0.017, mat(Color.BLACK, 0.1), Vector3(0, 0, 0.118), 6))
	head.add_child(box(Vector3(0.22, 0.025, 0.06), corroded, Vector3(0, 0.1, 0.05)))
	var eye := OmniLight3D.new()
	eye.light_color = eye_color
	eye.light_energy = 0.35
	eye.omni_range = 1.8
	eye.position = Vector3(0, 0, 0.2)
	head.add_child(eye)
	# a hydraulic arm: rusted beam and piston, a meaty elbow, hook fingers
	var arm := Node3D.new()
	arm.position = Vector3(0.16, 0.62, 0.3)
	body.add_child(arm)
	arm.add_child(sphere(0.07, raw, Vector3.ZERO, 8))
	arm.add_child(box(Vector3(0.07, 0.07, 0.44), corroded, Vector3(0, 0, 0.21)))
	var piston := cyl(0.02, 0.02, 0.36, steel, Vector3(0, -0.06, 0.2), 6)
	piston.rotation.x = PI / 2
	arm.add_child(piston)
	var elbow := Node3D.new()
	elbow.position = Vector3(0, 0, 0.42)
	arm.add_child(elbow)
	elbow.add_child(sphere(0.06, skin, Vector3.ZERO, 8))
	var fore := capsule(0.04, 0.38, pale, Vector3(0, 0, 0.18))
	fore.rotation.x = PI / 2
	elbow.add_child(fore)
	elbow.add_child(box(Vector3(0.09, 0.03, 0.2), corroded, Vector3(0, 0.04, 0.2)))
	var claws: Array = []
	for side in [-1.0, 1.0]:
		var f := Node3D.new()
		f.position = Vector3(side * 0.025, 0, 0.36)
		var c := box(Vector3(0.018, 0.03, 0.15), steel, Vector3(0, -0.01, 0.07))
		f.add_child(c)
		var hook := box(Vector3(0.018, 0.06, 0.02), steel, Vector3(0, -0.04, 0.14))
		f.add_child(hook)
		elbow.add_child(f)
		claws.append(f)
	return {"root": root, "body": body, "arm": arm, "elbow": elbow, "claw_l": claws[0], "claw_r": claws[1],
		"head": head, "eye": eye, "legs": legs, "bag": load}

static func worker(color: Color) -> Dictionary:
	var root := Node3D.new()
	var suit := mat(color, 0.85)
	var dark := mat(Color("1a1a1a"), 0.7)
	root.add_child(capsule(0.22, 0.95, suit, Vector3(0, 1.05, 0)))
	root.add_child(sphere(0.17, suit, Vector3(0, 1.62, 0)))
	root.add_child(box(Vector3(0.22, 0.1, 0.06), mat(Color("203028"), 0.1, 0.6, Color("0a3a1a"), 0.6), Vector3(0, 1.64, 0.15)))
	var mask := cyl(0.05, 0.06, 0.08, dark, Vector3(0, 1.53, 0.17))
	mask.rotation.x = PI / 2
	root.add_child(mask)
	var mk := func(x: float, y: float, r: float, h: float) -> Node3D:
		var p := Node3D.new()
		p.position = Vector3(x, y, 0)
		p.add_child(capsule(r, h, suit, Vector3(0, -h / 2.0, 0)))
		root.add_child(p)
		return p
	var arm_l: Node3D = mk.call(-0.3, 1.4, 0.07, 0.62)
	var arm_r: Node3D = mk.call(0.3, 1.4, 0.07, 0.62)
	var leg_l: Node3D = mk.call(-0.12, 0.8, 0.09, 0.78)
	var leg_r: Node3D = mk.call(0.12, 0.8, 0.09, 0.78)
	for l in [leg_l, leg_r]:
		l.add_child(box(Vector3(0.16, 0.1, 0.26), dark, Vector3(0, -0.76, 0.04)))
	var b := lumpy(0.22, 0.24, 5, bag(), 0.35)
	b.position = Vector3(0, -0.75, 0.12)
	arm_r.add_child(b)
	b.visible = false
	return {"root": root, "arm_l": arm_l, "arm_r": arm_r, "leg_l": leg_l, "leg_r": leg_r, "bag": b}
