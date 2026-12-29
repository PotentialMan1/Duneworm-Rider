extends Node3D
## Raider skiff: patrols a circle, shoots at the rider, dies and respawns.

signal shot(from: Vector3, direction: Vector3)

const U = preload("res://scripts/util.gd")
const MAX_HEALTH := 60.0
const RESPAWN_TIME := 10.0

var world: Node3D
var worm: Node3D
var home := Vector2.ZERO
var health := MAX_HEALTH
var alive := true
var respawn_left := 0.0
var fire_left := 2.0
var angle := 0.0
var body: Node3D
var bar: MeshInstance3D

func setup(w: Node3D, rider_worm: Node3D, at: Vector2) -> void:
	world = w
	worm = rider_worm
	home = at
	angle = randf() * TAU
	body = Node3D.new()
	add_child(body)
	var hull := U.mat(Color(0.16, 0.1, 0.12))
	var red := U.mat(Color(1.0, 0.15, 0.08), 2.5)
	U.part(body, U.box(Vector3(2.0, 0.7, 4.0)), hull)
	for x in [-1.6, 1.6]:
		U.part(body, U.cyl(0.4, 0.4, 2.8, 8), hull, Vector3(x, -0.2, 0.4), Vector3(PI / 2, 0, 0))
		U.part(body, U.ball(0.35), red, Vector3(x, -0.2, 1.9))
	U.part(body, U.cyl(0.2, 0.7, 1.6, 8), hull, Vector3(0, 1.1, 0.4))
	U.part(body, U.ball(0.45), red, Vector3(0, 2.2, 0.4))
	bar = U.part(self, U.box(Vector3(3.0, 0.25, 0.1)), U.mat(Color(1.0, 0.2, 0.1), 1.5), Vector3(0, 4.0, 0))
	_move(0.0)

func aim_point() -> Vector3:
	return position + Vector3.UP * 0.8

func take_damage(amount: float) -> void:
	if not alive:
		return
	health -= amount
	bar.scale.x = maxf(health / MAX_HEALTH, 0.01)
	if health <= 0.0:
		alive = false
		visible = false
		respawn_left = RESPAWN_TIME

func respawn() -> void:
	alive = true
	visible = true
	health = MAX_HEALTH
	bar.scale.x = 1.0
	fire_left = 2.0

func _physics_process(delta: float) -> void:
	if not alive:
		respawn_left -= delta
		if respawn_left <= 0.0:
			respawn()
		return
	_move(delta)
	var to := worm.muzzle() - aim_point() as Vector3
	if worm.controllable and to.length() < 75.0:
		body.look_at(body.global_position + Vector3(to.x, 0, to.z))
		fire_left -= delta
		if fire_left <= 0.0:
			fire_left = randf_range(2.0, 3.0)
			var lead: Vector3 = worm.forward() * worm.speed * (to.length() / 60.0) * 0.6
			shot.emit(aim_point(), (to + lead).normalized())

func _move(delta: float) -> void:
	angle += delta * 0.6
	var p := home + Vector2(cos(angle), sin(angle)) * 12.0
	position = Vector3(p.x, world.height(p.x, p.y) + 3.0 + sin(angle * 4.0) * 0.4, p.y)
	body.rotation.y = -angle
