extends Node3D
## Pickup with a sky beam so it can be spotted from far away.

const U = preload("res://scripts/util.gd")
const TYPES := {
	"speed": {"name": "Speed boost", "color": Color(1.0, 0.85, 0.1)},
	"shield": {"name": "Shield", "color": Color(0.25, 0.5, 1.0)},
	"energy": {"name": "Energy recharge", "color": Color(0.8, 0.25, 1.0)},
	"health": {"name": "Health recovery", "color": Color(0.2, 1.0, 0.35)},
	"range": {"name": "Long range", "color": Color(1.0, 0.3, 0.15)},
}

var kind := "speed"
var taken := false
var gem: MeshInstance3D
var _clock := 0.0

func setup(type: String, at: Vector3) -> void:
	kind = type
	position = at
	var color: Color = TYPES[type].color
	var shapes := {"speed": U.cyl(0.0, 1.4, 3.0, 4), "shield": U.torus(0.9, 1.6), "energy": U.ball(1.4, 4),
		"health": U.box(Vector3(2.4, 0.8, 0.8)), "range": U.cyl(0.4, 0.4, 3.2, 6)}
	var glow := U.mat(color, 2.5)
	gem = U.part(self, shapes[type], glow, Vector3.UP * 3.0)
	if type == "health":
		U.part(gem, U.box(Vector3(0.8, 2.4, 0.8)), glow)
	elif type == "shield":
		gem.rotation.x = PI / 2
	U.part(self, U.ball(2.6), U.mat(Color(color, 0.15)), Vector3.UP * 3.0)
	U.part(self, U.cyl(0.5, 0.9, 90, 8, false), U.mat(Color(color, 0.3)), Vector3.UP * 45.0)

func _process(delta: float) -> void:
	_clock += delta
	gem.rotate_y(delta * 2.0)
	gem.position.y = 3.0 + sin(_clock * 2.5) * 0.5

func apply(worm: Node3D) -> void:
	taken = true
	visible = false
	match kind:
		"speed": worm.boost_time = 6.0
		"shield": worm.shield_time = 8.0
		"energy": worm.energy = 100.0
		"health": worm.health = minf(worm.health + 40.0, 100.0)
		"range": worm.range_time = 15.0
