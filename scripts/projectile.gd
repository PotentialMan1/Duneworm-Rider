extends Node3D
## Glowing energy bolt. Hit tests are done against the path travelled each tick.

const U = preload("res://scripts/util.gd")

var velocity := Vector3.ZERO
var from_player := true
var life := 1.0
var damage := 20.0
var homing: Node3D

func setup(at: Vector3, direction: Vector3, player_shot: bool, reach: float) -> void:
	position = at
	from_player = player_shot
	var speed := 160.0 if player_shot else 60.0
	velocity = direction * speed
	life = reach / speed
	damage = 20.0 if player_shot else 8.0
	var color := Color(0.2, 0.9, 1.0) if player_shot else Color(1.0, 0.25, 0.1)
	var mi := U.part(self, U.ball(0.5), U.mat(color, 4.0))
	mi.scale = Vector3(1, 1, 4)
	U.part(mi, U.ball(1.0), U.mat(Color(color, 0.25)))
	basis = Basis.looking_at(direction)

## Returns true when the bolt is spent.
func step(delta: float, world: Node3D, worm: Node3D, npcs: Array) -> bool:
	if from_player and is_instance_valid(homing) and homing.alive and position.distance_to(homing.aim_point()) > 0.1:
		velocity = (homing.aim_point() - position).normalized() * velocity.length()
		basis = Basis.looking_at(velocity.normalized())
	var start := position
	position += velocity * delta
	life -= delta
	if from_player:
		for n in npcs:
			if n.alive and _near(n.aim_point(), start, 2.8):
				n.take_damage(damage)
				return true
	else:
		for target in [worm.muzzle(), worm.head.position]:
			if _near(target, start, 2.8):
				worm.hurt(damage)
				return true
	return life <= 0.0 or position.y < world.height(position.x, position.z) or world.is_solid(position)

func _near(point: Vector3, start: Vector3, radius: float) -> bool:
	return Geometry3D.get_closest_point_to_segment(point, start, position).distance_to(point) < radius
