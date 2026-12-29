extends Node3D
## The rideable sandworm: steering, boost, leaping, collisions, segmented body and stats.

signal damaged
signal died

const U = preload("res://scripts/util.gd")
const SEGMENTS := 22
const SPACING := 2.2
const CRUISE := 34.0
const BOOST_SPEED := 56.0

var world: Node3D
var health := 100.0
var energy := 100.0
var speed := 0.0
var yaw := 0.0
var lift := 0.0 # height above the sand
var vy := 0.0
var boost_time := 0.0
var shield_time := 0.0
var range_time := 0.0
var fire_cooldown := 0.0
var invulnerable := 0.0
var controllable := false

var head: Node3D
var rider: Node3D
var segments: Array[Node3D] = []
var trail: Array[Vector3] = []
var shield: MeshInstance3D
var spray: CPUParticles3D
var _clock := 0.0

func setup(w: Node3D) -> void:
	world = w
	var skin := U.mat(Color(0.45, 0.24, 0.17))
	var plate := U.mat(Color(0.26, 0.13, 0.11))
	var maw := U.mat(Color(1.0, 0.3, 0.05), 1.8)
	var tooth := U.mat(Color(0.95, 0.88, 0.7))
	head = Node3D.new()
	add_child(head)
	var along := Vector3(PI / 2, 0, 0)
	var face := Node3D.new() # raised and flared so it shows over the body
	face.position = Vector3(0, 1.8, -1.0)
	face.scale = Vector3.ONE * 1.3
	head.add_child(face)
	U.part(face, U.cyl(2.5, 2.9, 4.0, 14, false), skin, Vector3(0, 0, -0.5), along)
	U.part(face, U.torus(2.2, 3.2), plate, Vector3(0, 0, -2.6), along)
	U.part(face, U.ball(2.2), maw, Vector3(0, 0, -0.8)).scale = Vector3(1, 1, 0.4)
	U.part(face, U.ball(2.85, 16), skin, Vector3(0, 0, 0.8)).scale = Vector3(1, 1, 0.5) # back of the skull
	for i in 14:
		var a := TAU * i / 14.0
		var t := U.part(face, U.cyl(0.0, 0.3, 1.8, 6), tooth, Vector3(cos(a) * 2.2, sin(a) * 2.2, -3.2))
		t.basis = Basis(Quaternion(Vector3.UP, Vector3(-cos(a) * 0.5, -sin(a) * 0.5, -1).normalized()))
	for i in SEGMENTS:
		var s := Node3D.new()
		add_child(s)
		var r := lerpf(2.7, 0.5, pow(float(i) / SEGMENTS, 1.6))
		U.part(s, U.cyl(r * 0.92, r, SPACING * 1.25, 14), skin, Vector3.ZERO, along)
		U.part(s, U.torus(r * 0.75, r * 1.13), plate, Vector3(0, 0, -SPACING * 0.45), along)
		segments.append(s)
	rider = Node3D.new()
	add_child(rider)
	rider.scale = Vector3.ONE * 1.3
	var cloak := U.mat(Color(0.08, 0.2, 0.28))
	U.part(rider, U.cyl(0.25, 0.75, 1.7, 8), cloak, Vector3(0, 0.85, 0))
	U.part(rider, U.ball(0.38), cloak, Vector3(0, 1.95, 0))
	U.part(rider, U.box(Vector3(0.45, 0.12, 0.1)), U.mat(Color(0.2, 0.8, 1.0), 3.0), Vector3(0, 1.98, -0.34))
	U.part(rider, U.cyl(0.07, 0.07, 3.0, 6), tooth, Vector3(0.6, 1.3, 0), Vector3(0.2, 0, -0.15))
	shield = U.part(self, U.ball(6.0, 24), U.mat(Color(0.2, 0.6, 1.0, 0.18)))
	shield.visible = false
	spray = CPUParticles3D.new()
	spray.amount = 220
	spray.lifetime = 1.3
	spray.local_coords = false
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = 3.0
	spray.direction = Vector3.UP
	spray.spread = 65.0
	spray.initial_velocity_min = 5.0
	spray.initial_velocity_max = 13.0
	spray.gravity = Vector3(0, -12, 0)
	var grain := QuadMesh.new()
	grain.size = Vector2(0.9, 0.9)
	var gm := U.mat(Color(0.95, 0.65, 0.35))
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.vertex_color_use_as_albedo = true
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.gradient = Gradient.new()
	puff.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	gm.albedo_texture = puff
	grain.material = gm
	spray.mesh = grain
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	spray.color_ramp = ramp
	add_child(spray)
	place(Vector3(0, 0, 20))

func place(p: Vector3) -> void:
	head.position = Vector3(p.x, world.height(p.x, p.z) + 2.0, p.z)
	yaw = 0.0
	speed = 0.0
	lift = 0.0
	vy = 0.0
	trail.clear()
	for i in 90:
		var z := p.z + i * 0.8
		trail.append(Vector3(p.x, world.height(p.x, z) + 1.6, z))
	_update_body()

func restore() -> void:
	health = 100.0
	energy = 100.0
	boost_time = 0.0
	shield_time = 0.0
	range_time = 0.0
	invulnerable = 3.0

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func weapon_range() -> float:
	return 180.0 if range_time > 0.0 else 100.0

func muzzle() -> Vector3:
	return rider.position + Vector3.UP * 2.4

func try_boost() -> void:
	if controllable and boost_time <= 0.0 and energy >= 25.0:
		energy -= 25.0
		boost_time = 2.5

func try_leap() -> void:
	if controllable and lift <= 0.01:
		vy = 27.0

func hurt(amount: float) -> void:
	if not controllable or invulnerable > 0.0 or shield_time > 0.0 or health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	damaged.emit()
	if health <= 0.0:
		died.emit()

func _physics_process(delta: float) -> void:
	_clock += delta
	boost_time = maxf(boost_time - delta, 0.0)
	shield_time = maxf(shield_time - delta, 0.0)
	range_time = maxf(range_time - delta, 0.0)
	invulnerable = maxf(invulnerable - delta, 0.0)
	fire_cooldown = maxf(fire_cooldown - delta, 0.0)
	var throttle := 0.0
	var steer := 0.0
	if controllable:
		energy = minf(energy + 6.0 * delta, 100.0)
		throttle = Input.get_axis("back", "forward")
		steer = Input.get_axis("right", "left")
	var target := 0.0
	if controllable:
		target = BOOST_SPEED if boost_time > 0.0 else (CRUISE if throttle > 0.0 else (0.0 if throttle < 0.0 else 12.0))
	speed = move_toward(speed, target, (45.0 if boost_time > 0.0 or throttle < 0.0 else 18.0) * delta)
	yaw += steer * 1.5 * delta
	var p := head.position + forward() * speed * delta
	vy -= 38.0 * delta
	lift = maxf(lift + vy * delta, 0.0)
	if lift <= 0.0:
		vy = 0.0
	p.x = clampf(p.x, -world.HALF_WIDTH, world.HALF_WIDTH)
	p.z = minf(p.z, 60.0)
	p = _collide(p)
	p.y = world.height(p.x, p.z) + 2.0 + lift
	head.position = p
	if trail[0].distance_to(p) > 0.8:
		trail.push_front(p - Vector3(0, 0.4, 0))
		if trail.size() > 90:
			trail.pop_back()
	_update_body()
	shield.visible = shield_time > 0.0
	shield.position = rider.position
	spray.position = Vector3(p.x, world.height(p.x, p.z), p.z)
	spray.emitting = speed > 3.0 and lift < 2.0

func _collide(p: Vector3) -> Vector3:
	var at := Vector2(p.x, p.z)
	var hit := false
	for c in world.circles:
		var reach: float = c.r + 2.6
		if lift < c.top and at.distance_squared_to(c.pos) < reach * reach:
			at = c.pos + (at - c.pos).normalized() * reach
			hit = true
	for b in world.boxes:
		var r: Rect2 = (b.rect as Rect2).grow(2.6)
		if lift < b.top and r.has_point(at):
			# Push out through the nearest face.
			var d := [at.x - r.position.x, r.end.x - at.x, at.y - r.position.y, r.end.y - at.y]
			match d.find(d.min()):
				0: at.x = r.position.x
				1: at.x = r.end.x
				2: at.y = r.position.y
				3: at.y = r.end.y
			hit = true
	if hit:
		if speed > 20.0 and invulnerable <= 0.0:
			hurt(10.0)
			invulnerable = maxf(invulnerable, 0.8)
		speed = minf(speed, 16.0)
	return Vector3(at.x, p.y, at.y)

## Places each segment at a fixed distance along the path the head has travelled.
func _update_body() -> void:
	var previous := head.position
	var index := 0
	var walked := 0.0
	var last := head.position
	for i in segments.size():
		var want := (i + 1) * SPACING + 0.6
		while index < trail.size() - 1 and walked + last.distance_to(trail[index]) < want:
			walked += last.distance_to(trail[index])
			last = trail[index]
			index += 1
		var pos := last.move_toward(trail[index], want - walked)
		pos.y += sin(_clock * 6.0 - i * 0.6) * 0.45 * clampf(speed / 20.0, 0.2, 1.0)
		var s := segments[i]
		s.position = pos
		if pos.distance_squared_to(previous) > 0.01:
			s.basis = Basis.looking_at(previous - pos)
		previous = pos
	head.basis = Basis.from_euler(Vector3(clampf(vy * 0.02, -0.45, 0.45), yaw, 0))
	var seat := segments[2]
	rider.position = seat.position + Vector3.UP * 2.4
	rider.rotation.y = yaw
