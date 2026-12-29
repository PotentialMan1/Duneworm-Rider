extends SceneTree
## Headless gameplay test: godot --headless --fixed-fps 60 -s tests/smoke_test.gd

var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(7)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await ticks(5)
	check(game.state == "main", "main menu shown")
	check(game.powerups.size() == 50 and game.npcs.size() == 20, "spawned pickups and raiders")
	game._on_action("play")
	var w = game.worm
	w.invulnerable = 9999.0
	var z0: float = w.head.position.z
	Input.action_press("forward")
	await ticks(90)
	check(w.head.position.z < z0 - 20.0, "W drives forward")
	Input.action_press("left")
	await ticks(30)
	Input.action_release("left")
	check(w.yaw > 0.3, "A steers left")
	w.try_boost()
	await ticks(60)
	check(w.speed > 40.0, "boost raises speed")
	w.try_leap()
	await ticks(30)
	check(w.lift > 3.0, "leap leaves the ground")
	await ticks(90)
	check(w.lift == 0.0, "worm lands")
	var n = game.npcs[0]
	for i in 3:
		w.fire_cooldown = 0.0
		game.target = n
		game.fire()
		game.bolts.back().position = n.aim_point()
		await ticks(1)
	check(not n.alive, "bolts defeat a raider")
	n.respawn_left = 0.01
	await ticks(2)
	check(n.alive and n.health == 60.0, "raider respawns")
	for u in game.powerups.slice(0, 5):
		w.health = 50.0
		w.energy = 10.0
		u.apply(w)
		var ok: bool = {"speed": w.boost_time > 5.0, "shield": w.shield_time > 7.0, "energy": w.energy == 100.0, "health": w.health == 90.0, "range": w.weapon_range() > 100.0}[u.kind]
		check(ok, "power-up " + u.kind)
	game._set_state("pause")
	var held: Vector3 = w.head.position
	await ticks(20)
	check(w.head.position == held, "pause freezes the worm")
	game._on_action("resume")
	# Autopilot: steer at waypoints down the course, leaping often.
	w.place(Vector3(0, 0, 20))
	var frames := 0
	while game.state == "playing" and frames < 60 * 240:
		var p: Vector3 = w.head.position
		var z := p.z - 30.0
		var goal: float = game.world.canyon_center(z) if (game.world.in_canyon(z) or game.world.in_canyon(z - 90.0)) else 0.0
		w.yaw = clampf(atan2(p.x - goal, 30.0), -1.0, 1.0)
		w.invulnerable = 9999.0
		if frames % 50 == 0:
			w.try_leap()
		await ticks(1)
		frames += 1
	check(game.checkpoint == 2, "all checkpoints crossed")
	check(game.state == "victory", "finish line wins (%d s, z=%d x=%d)" % [frames / 60, w.head.position.z, w.head.position.x])
	game._set_state("playing")
	w.invulnerable = 0.0
	w.shield_time = 5.0
	w.health = 100.0
	w.hurt(50.0)
	check(w.health == 100.0, "shield blocks damage")
	w.shield_time = 0.0
	w.hurt(500.0)
	check(game.state == "gameover", "death shows game over")
	game._on_action("continue")
	check(game.state == "playing" and w.health == 100.0 and absf(w.head.position.z - game.world.CHECKPOINT_Z[2]) < 2.0, "continue from checkpoint")
	Input.action_release("forward")
	game._on_action("restart")
	await ticks(5)
	check(current_scene != null and current_scene.state == "playing", "restart reloads into play")
	print("Failures: %d" % failures)
	quit(1 if failures > 0 else 0)
