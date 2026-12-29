extends Control
## North-up radar: the finish direction is always the top of the map.

const SIZE := 190.0
const SCALE := 0.45
var game: Node

func _draw() -> void:
	draw_rect(Rect2(0, 0, SIZE, SIZE), Color(0.12, 0.06, 0.05, 0.8))
	if game == null or game.worm == null:
		return
	var me := Vector2(game.worm.head.position.x, game.worm.head.position.z)
	var c := Vector2.ONE * SIZE * 0.5
	var to_map := func(p: Vector2) -> Vector2: return c + (p - me) * SCALE
	var view := Rect2(0, 0, SIZE, SIZE)
	for b in game.world.boxes:
		var r: Rect2 = b.rect
		var mapped := Rect2(to_map.call(r.position), r.size * SCALE).intersection(view)
		if mapped.has_area():
			draw_rect(mapped, Color(0.55, 0.3, 0.2))
	for o in game.world.circles:
		var p: Vector2 = to_map.call(o.pos)
		if view.has_point(p):
			draw_circle(p, o.r * SCALE, Color(0.55, 0.3, 0.2))
	for u in game.powerups:
		var p: Vector2 = to_map.call(Vector2(u.position.x, u.position.z))
		if not u.taken and view.has_point(p):
			draw_circle(p, 3.5, u.TYPES[u.kind].color)
	for n in game.npcs:
		var p: Vector2 = to_map.call(Vector2(n.position.x, n.position.z))
		if n.alive and view.has_point(p):
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(1, 0.15, 0.1))
	for z in game.world.CHECKPOINT_Z + [game.world.FINISH_Z]:
		var y: float = to_map.call(Vector2(0, z)).y
		if y > 0.0 and y < SIZE:
			draw_line(Vector2(0, y), Vector2(SIZE, y), Color(0.3, 1, 0.5) if z == game.world.FINISH_Z else Color(0.3, 0.8, 1), 2.0)
	var yaw: float = -game.worm.yaw
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9).rotated(yaw), c + Vector2(6, 7).rotated(yaw), c + Vector2(-6, 7).rotated(yaw)]), Color.WHITE)
	draw_rect(view, Color(1, 0.7, 0.35), false, 2.0)
