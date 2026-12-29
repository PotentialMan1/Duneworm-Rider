extends RefCounted
## Small helpers for building procedural meshes and materials.

static func mat(color: Color, glow := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = glow
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
	return m

static func part(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func cyl(top: float, bottom: float, height: float, sides := 12, caps := true) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	c.cap_top = caps
	c.cap_bottom = caps
	return c

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func ball(radius: float, sides := 10) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = sides
	s.rings = sides / 2
	return s

static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	return t

## Faceted, randomly dented sphere used for boulders and cliffs.
static func rock(rng: RandomNumberGenerator, rings := 6, sides := 9) -> ArrayMesh:
	var pts: Array = []
	for i in rings + 1:
		var row: Array = []
		var a := PI * i / rings
		for j in sides:
			var b := TAU * j / sides
			var r := 1.0 if i == 0 or i == rings else rng.randf_range(0.75, 1.2)
			row.append(Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b)) * r)
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in rings:
		for j in sides:
			var k := (j + 1) % sides
			for v in [pts[i][j], pts[i][k], pts[i + 1][j], pts[i][k], pts[i + 1][k], pts[i + 1][j]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()
