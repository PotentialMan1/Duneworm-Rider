extends Node3D
## Game flow: menus, spawning, targeting, pickups, checkpoints and win/lose.

const World = preload("res://scripts/world.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const Hud = preload("res://scripts/hud.gd")
const WormScene = preload("res://scenes/worm.tscn")
const NpcScene = preload("res://scenes/npc.tscn")
const PowerupScene = preload("res://scenes/powerup.tscn")
const BoltScene = preload("res://scenes/projectile.tscn")

static var autostart := false

var world: Node3D
var worm: Node3D
var camera: Camera3D
var hud: CanvasLayer
var npcs: Array = []
var powerups: Array = []
var bolts: Array = []
var target: Node3D
var state := "main"
var checkpoint := -1
var elapsed := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_define_input()
	world = World.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(randi())
	worm = WormScene.instantiate()
	_add_pausable(worm)
	worm.setup(world)
	worm.damaged.connect(func(): hud.flash.color.a = 0.35)
	worm.died.connect(_on_died)
	camera = CameraRig.new()
	_add_pausable(camera)
	camera.setup(world, worm)
	camera.make_current()
	_spawn_npcs()
	_spawn_powerups()
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	hud.action.connect(_on_action)
	if autostart:
		autostart = false
		start_game()
	else:
		camera.orbit = true
		camera.offset = 2.5
		_set_state("main")

func _add_pausable(node: Node) -> void:
	node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(node)

func _define_input() -> void:
	var keys := {"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "boost": KEY_SHIFT, "leap": KEY_SPACE, "pause": KEY_ESCAPE}
	for name in keys:
		if InputMap.has_action(name):
			continue
		InputMap.add_action(name)
		var e := InputEventKey.new()
		e.physical_keycode = keys[name]
		InputMap.action_add_event(name, e)
	if not InputMap.has_action("fire"):
		InputMap.add_action("fire")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event("fire", click)

func _spawn_npcs() -> void:
	for i in 20:
		# Spread evenly along the course, leaving the opening stretch safe.
		var z := lerpf(-250.0, world.FINISH_Z + 120.0, (i + randf() * 0.8) / 20.0)
		var x: float = world.canyon_center(z)
		if not world.in_canyon(z):
			x = randf_range(-90.0, 90.0)
			for attempt in 30: # keep the patrol circle clear of rocks
				if world.is_open(Vector2(x, z), 14.0):
					break
				x = randf_range(-90.0, 90.0)
		var n := NpcScene.instantiate()
		_add_pausable(n)
		n.setup(world, worm, Vector2(x, z))
		n.shot.connect(func(from, dir): _add_bolt(from, dir, false, 90.0))
		npcs.append(n)

func _spawn_powerups() -> void:
	var types: Array = PowerupScene.instantiate().TYPES.keys()
	var tries := 0
	while powerups.size() < 50 and tries < 3000:
		tries += 1
		# Even spacing down the course with random lateral position and type order.
		var z := lerpf(-80.0, world.FINISH_Z + 60.0, powerups.size() / 50.0) + randf_range(-20, 20)
		var x := randf_range(-110.0, 110.0)
		if world.in_canyon(z):
			x = world.canyon_center(z) + randf_range(-15, 15)
		if not world.is_open(Vector2(x, z), 4.0):
			continue
		var u := PowerupScene.instantiate()
		_add_pausable(u)
		u.setup(types[powerups.size() % 5] if powerups.size() < 10 else types.pick_random(), Vector3(x, world.height(x, z), z))
		powerups.append(u)

func _set_state(next: String, detail := "") -> void:
	state = next
	hud.show_screen("" if next == "playing" else next, detail)
	get_tree().paused = next == "pause"
	worm.controllable = next == "playing" or next == "pause"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if next == "playing" else Input.MOUSE_MODE_VISIBLE

func start_game() -> void:
	camera.orbit = false
	camera.snap()
	elapsed = 0.0
	_set_state("playing")
	hud.toast("Reach the green beacon. Ride north!")

func _on_action(id: String) -> void:
	match id:
		"play": start_game()
		"resume": _set_state("playing")
		"continue": _continue()
		"restart", "menu":
			autostart = id == "restart"
			get_tree().paused = false
			get_tree().reload_current_scene()
		"quit": get_tree().quit()

func _continue() -> void:
	var z: float = 20.0 if checkpoint < 0 else world.CHECKPOINT_Z[checkpoint]
	worm.place(Vector3(0, 0, z))
	worm.restore()
	_clear_bolts()
	camera.snap()
	_set_state("playing")

func _on_died() -> void:
	_clear_bolts.call_deferred()
	_set_state("gameover")

func _clear_bolts() -> void:
	for b in bolts:
		b.queue_free()
	bolts.clear()

func _add_bolt(from: Vector3, direction: Vector3, player_shot: bool, reach: float) -> Node3D:
	var b := BoltScene.instantiate()
	_add_pausable(b)
	b.setup(from, direction, player_shot, reach)
	bolts.append(b)
	return b

func fire() -> void:
	if state != "playing" or worm.fire_cooldown > 0.0 or worm.energy < 6.0:
		return
	worm.energy -= 6.0
	worm.fire_cooldown = 0.25
	var from: Vector3 = worm.muzzle()
	var aim: Vector3 = camera.global_position - camera.global_basis.z * (24.0 + worm.weapon_range())
	if target:
		aim = target.aim_point()
	var b := _add_bolt(from, (aim - from).normalized(), true, worm.weapon_range() + 5.0)
	b.homing = target

## Soft lock: the living raider closest to the crosshair and within weapon range.
func _find_target() -> Node3D:
	var best: Node3D = null
	var best_angle := 0.24
	var look := -camera.global_basis.z
	for n in npcs:
		if n.alive and worm.muzzle().distance_to(n.aim_point()) <= worm.weapon_range():
			var angle := look.angle_to(n.aim_point() - camera.global_position)
			if angle < best_angle:
				best = n
				best_angle = angle
	return best

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == "playing":
		camera.look(event.relative)
	elif event.is_action_pressed("pause"):
		if state == "playing":
			_set_state("pause")
		elif state == "pause":
			_set_state("playing")
	elif state == "playing":
		if event.is_action_pressed("boost"):
			worm.try_boost()
		elif event.is_action_pressed("leap"):
			worm.try_leap()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "playing":
		_set_state("pause")

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	for b in bolts.duplicate():
		if bolts.has(b) and b.step(delta, world, worm, npcs):
			bolts.erase(b)
			b.queue_free()
	if state != "playing":
		return
	elapsed += delta
	target = _find_target()
	if Input.is_action_pressed("fire"):
		fire()
	var p: Vector3 = worm.head.position
	for u in powerups:
		if not u.taken and Vector2(p.x - u.position.x, p.z - u.position.z).length() < 5.5 and worm.lift < 8.0:
			u.apply(worm)
			hud.toast(u.TYPES[u.kind].name + "!")
	var next := checkpoint + 1
	if next < world.CHECKPOINT_Z.size() and p.z <= world.CHECKPOINT_Z[next]:
		checkpoint = next
		world.activate_gate(next)
		worm.health = minf(worm.health + 25.0, 100.0)
		hud.toast("Checkpoint %d of %d reached" % [next + 1, world.CHECKPOINT_Z.size()])
	if p.z <= world.FINISH_Z:
		_set_state("victory", "Crossing completed in %d:%02d" % [int(elapsed) / 60, int(elapsed) % 60])

func _process(delta: float) -> void:
	if not get_tree().paused:
		hud.refresh(delta)
