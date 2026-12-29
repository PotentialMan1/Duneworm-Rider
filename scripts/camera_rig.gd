extends Camera3D
## Smoothed third-person follow camera with mouse look and drifting dust.

const U = preload("res://scripts/util.gd")
const SENSITIVITY := 0.0028

var worm: Node3D
var world: Node3D
var offset := 0.0
var pitch := -0.24
var follow := Vector3.ZERO
var smooth_yaw := 0.0
var idle := 10.0
var orbit := false
var dust: CPUParticles3D

func setup(w: Node3D, rider_worm: Node3D) -> void:
	world = w
	worm = rider_worm
	fov = 70.0
	far = 1500.0
	dust = CPUParticles3D.new()
	dust.amount = 260
	dust.lifetime = 6.0
	dust.preprocess = 6.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(60, 14, 60)
	dust.direction = Vector3(1, 0, 0.3)
	dust.spread = 10.0
	dust.initial_velocity_min = 3.0
	dust.initial_velocity_max = 8.0
	dust.gravity = Vector3.ZERO
	var mote := QuadMesh.new()
	mote.size = Vector2(0.12, 0.12)
	var m := U.mat(Color(1.0, 0.75, 0.45, 0.6))
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mote.material = m
	dust.mesh = mote
	add_child(dust)
	dust.top_level = true
	snap()

func snap() -> void:
	offset = 0.0
	pitch = -0.24
	follow = worm.head.position
	smooth_yaw = worm.yaw
	_apply(1.0)

func look(relative: Vector2) -> void:
	offset = wrapf(offset - relative.x * SENSITIVITY, -PI, PI)
	pitch = clampf(pitch - relative.y * SENSITIVITY, -0.9, 0.35)
	idle = 0.0

func _process(delta: float) -> void:
	idle += delta
	if orbit:
		offset += delta * 0.12
	elif idle > 2.5:
		offset = lerp_angle(offset, 0.0, 1.0 - exp(-1.5 * delta))
	follow = follow.lerp(worm.head.position, 1.0 - exp(-10.0 * delta))
	smooth_yaw = lerp_angle(smooth_yaw, worm.yaw, 1.0 - exp(-5.0 * delta))
	var wide := 84.0 if worm.boost_time > 0.0 else 70.0
	fov = lerpf(fov, wide, 1.0 - exp(-4.0 * delta))
	_apply(delta)

func _apply(_delta: float) -> void:
	var y := smooth_yaw + offset
	var dir := Vector3(-sin(y) * cos(pitch), sin(pitch), -cos(y) * cos(pitch))
	var target := follow + Vector3.UP * 10.0
	var p := target - dir * 27.0
	p.y = maxf(p.y, world.height(p.x, p.z) + 2.0)
	position = p
	basis = Basis.looking_at(dir)
	dust.position = p + dir * 40.0
