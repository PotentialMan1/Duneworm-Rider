extends Node3D
## Procedural desert: dunes, sky, rocks, ruins, canyons, gates. Collision is analytic.

const U = preload("res://scripts/util.gd")
const FINISH_Z := -2300.0
const CHECKPOINT_Z: Array[float] = [-550.0, -1150.0, -1850.0]
const HALF_WIDTH := 220.0
const CANYONS := [Vector2(-700, -940), Vector2(-1400, -1720)] # start z, end z

var rng := RandomNumberGenerator.new()
var circles: Array[Dictionary] = [] # {pos: Vector2, r, top}
var boxes: Array[Dictionary] = []   # {rect: Rect2, top}
var gate_lights: Array[StandardMaterial3D] = []
var _big := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()

func build(seed_value: int) -> void:
	rng.seed = seed_value
	_big.seed = seed_value
	_big.frequency = 0.006
	_ridge.seed = seed_value + 1
	_ridge.frequency = 0.011
	_environment()
	_terrain()
	_canyons()
	_scatter()
	for i in CHECKPOINT_Z.size():
		_gate(CHECKPOINT_Z[i], Color(0.2, 0.8, 1.0))
	_gate(FINISH_Z, Color(0.3, 1.0, 0.4))

func height(x: float, z: float) -> float:
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x * 1.6 + z * 0.4, z * 0.7))
	return _big.get_noise_2d(x, z) * 9.0 + pow(ridge, 3.0) * 6.0

func canyon_center(z: float) -> float:
	return sin(z * 0.011) * 45.0

func in_canyon(z: float) -> bool:
	for c in CANYONS:
		if z <= c.x and z >= c.y:
			return true
	return false

## True when a point is inside rock, ruin or canyon wall.
func is_solid(p: Vector3) -> bool:
	var at := Vector2(p.x, p.z)
	var above := p.y - height(p.x, p.z)
	for c in circles:
		if above < c.top and at.distance_to(c.pos) < c.r * 0.8:
			return true
	for b in boxes:
		if above < b.top and (b.rect as Rect2).has_point(at):
			return true
	return false

## True when a spot is clear of rocks, walls, gates and the start area.
func is_open(p: Vector2, margin: float) -> bool:
	for c in circles:
		if p.distance_to(c.pos) < c.r + margin:
			return false
	for b in boxes:
		if (b.rect as Rect2).grow(margin).has_point(p):
			return false
	return true

func _environment() -> void:
	var sky_shader := Shader.new()
	sky_shader.code = """
shader_type sky;
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(vec3(1.0, 0.55, 0.25), vec3(0.55, 0.22, 0.28), smoothstep(0.0, 0.25, h));
	col = mix(col, vec3(0.08, 0.07, 0.2), smoothstep(0.2, 0.8, h));
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += vec3(1.0, 0.45, 0.15) * pow(s, 12.0) * 0.5 + vec3(1.0, 0.85, 0.55) * smoothstep(0.9988, 0.9993, s) * 2.0;
	COLOR = col;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.38, 0.45)
	env.ambient_light_energy = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.48, 0.28)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14, 148, 0)
	sun.light_color = Color(1.0, 0.72, 0.42)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)

func _terrain() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float ripple = sin(wp.x * 0.9 + wp.z * 2.1 + sin(wp.x * 0.17) * 4.0);
	float fade = 1.0 - smoothstep(20.0, 110.0, length(VERTEX));
	float crest = smoothstep(-6.0, 12.0, wp.y);
	ALBEDO = mix(vec3(0.55, 0.27, 0.11), vec3(0.93, 0.62, 0.27), crest) * (1.0 + ripple * 0.07 * fade);
	ROUGHNESS = 1.0;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = shader
	var step := 5.0
	var chunk := 40 # cells per chunk side
	var size := step * chunk
	for cx in range(-3, 3):
		for cz in range(-14, 3):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for j in chunk + 1:
				for i in chunk + 1:
					var x := cx * size + i * step
					var z := cz * size + j * step
					st.set_normal(Vector3(height(x - 2, z) - height(x + 2, z), 4.0, height(x, z - 2) - height(x, z + 2)).normalized())
					st.add_vertex(Vector3(x, height(x, z), z))
			for j in chunk:
				for i in chunk:
					var a := j * (chunk + 1) + i
					var b := a + chunk + 1
					for index in [a, a + 1, b, a + 1, b + 1, b]:
						st.add_index(index)
			U.part(self, st.commit(), sm)

func _canyons() -> void:
	var stone := U.mat(Color(0.42, 0.17, 0.1))
	var band := U.mat(Color(0.56, 0.27, 0.14))
	for c in CANYONS:
		var z: float = c.x
		while z > c.y:
			var mid := z - 20.0
			var cx := canyon_center(mid)
			for side in [-1.0, 1.0]:
				var edge: float = cx + side * 30.0
				var outer: float = side * (HALF_WIDTH + 40.0)
				boxes.append({"rect": Rect2(minf(edge, outer), z - 40.0, absf(outer - edge), 40.0), "top": 100.0})
				for k in 3:
					var r := U.part(self, U.rock(rng), stone if k != 1 else band)
					r.scale = Vector3(15.0 + k * 5.0, rng.randf_range(22, 38) - k * 3.0, 25.0)
					r.position = Vector3(edge + side * (15.0 + k * 34.0), height(edge, mid), mid)
				# Low cliff shelf closing the gap out to the map edge.
				var wall_from: float = edge + side * 100.0
				if absf(outer) > absf(wall_from):
					U.part(self, U.box(Vector3(absf(outer - wall_from), 24, 40)), stone, Vector3((outer + wall_from) * 0.5, 6, mid))
			z -= 40.0

func _scatter() -> void:
	var stone := U.mat(Color(0.36, 0.17, 0.11))
	var ruin := U.mat(Color(0.72, 0.55, 0.38))
	var rune := U.mat(Color(0.1, 0.9, 0.8), 2.0)
	var meshes: Array[ArrayMesh] = []
	for i in 6:
		meshes.append(U.rock(rng))
	var placed := 0
	while placed < 170:
		var p := Vector2(rng.randf_range(-HALF_WIDTH, HALF_WIDTH), rng.randf_range(FINISH_Z - 100.0, -60.0))
		if not _clear_spot(p, 6.0):
			continue
		placed += 1
		var r := rng.randf_range(2.5, 7.0)
		var h := rng.randf_range(2.5, 7.0)
		var mi := U.part(self, meshes[placed % 6], stone, Vector3(p.x, height(p.x, p.y), p.y), Vector3(0, rng.randf() * TAU, 0))
		mi.scale = Vector3(r, h, r)
		circles.append({"pos": p, "r": r, "top": h * 0.9})
	placed = 0
	while placed < 22: # ruins: a low broken wall (leapable) between two tall pillars
		var p := Vector2(rng.randf_range(-HALF_WIDTH + 30, HALF_WIDTH - 30), rng.randf_range(FINISH_Z, -100.0))
		if not _clear_spot(p, 22.0):
			continue
		placed += 1
		var y := height(p.x, p.y)
		U.part(self, U.box(Vector3(16, 8, 2.5)), ruin, Vector3(p.x, y, p.y))
		U.part(self, U.box(Vector3(12, 0.3, 2.7)), rune, Vector3(p.x, y + 2.5, p.y))
		boxes.append({"rect": Rect2(p.x - 8, p.y - 1.25, 16, 2.5), "top": 4.0})
		for side in [-1.0, 1.0]:
			var q := Vector2(p.x + side * 12.0, p.y)
			var tall := rng.randf_range(10, 22)
			U.part(self, U.cyl(1.4, 2.0, tall + 6.0, 8), ruin, Vector3(q.x, height(q.x, q.y) + tall * 0.5 - 3.0, q.y), Vector3(0, 0, side * rng.randf() * 0.1))
			circles.append({"pos": q, "r": 2.0, "top": tall})

func _clear_spot(p: Vector2, margin: float) -> bool:
	if in_canyon(p.y - 20.0) or in_canyon(p.y + 20.0) or in_canyon(p.y):
		return false
	for z in CHECKPOINT_Z + [FINISH_Z]:
		if absf(p.y - z) < 35.0:
			return false
	return is_open(p, margin)

func _gate(z: float, color: Color) -> void:
	var lamp := U.mat(color, 2.5)
	gate_lights.append(lamp)
	var stone := U.mat(Color(0.25, 0.16, 0.14))
	for x in [-40.0, 40.0]:
		var y := height(x, z)
		U.part(self, U.cyl(1.5, 3.0, 40, 6), stone, Vector3(x, y + 14, z))
		U.part(self, U.ball(3.0), lamp, Vector3(x, y + 36, z))
		U.part(self, U.cyl(1.2, 1.2, 160, 8, false), U.mat(Color(color, 0.18)), Vector3(x, y + 110, z))
		circles.append({"pos": Vector2(x, z), "r": 3.0, "top": 40.0})
	U.part(self, U.box(Vector3(80, 0.8, 0.8)), lamp, Vector3(0, 32, z))

func activate_gate(index: int) -> void:
	var m := gate_lights[index]
	m.albedo_color = Color(1.0, 0.8, 0.2)
	m.emission = m.albedo_color
