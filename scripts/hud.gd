extends CanvasLayer
## HUD, crosshair, lock marker and every menu screen.

signal action(id: String)

const Minimap = preload("res://scripts/minimap.gd")

var game: Node
var hud: Control
var overlay: ColorRect
var menu: VBoxContainer
var health_bar: ProgressBar
var energy_bar: ProgressBar
var speed_label: Label
var distance_label: Label
var effects_label: Label
var toast_label: Label
var crosshair: Label
var lock: Label
var flash: ColorRect
var minimap: Control
var screen := ""
var toast_left := 0.0

func setup(g: Node) -> void:
	game = g
	hud = _full(Control.new(), self)
	flash = _full(ColorRect.new(), hud)
	flash.color = Color(1, 0.1, 0.05, 0.0)
	var stats := VBoxContainer.new()
	stats.position = Vector2(24, 20)
	hud.add_child(stats)
	health_bar = _bar(stats, "Health", Color(0.85, 0.2, 0.15))
	energy_bar = _bar(stats, "Energy", Color(0.15, 0.65, 0.95))
	effects_label = _label(stats, 18)
	speed_label = _label(hud, 34)
	speed_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	speed_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	distance_label = _label(hud, 28)
	_row(distance_label, 0.0, 20)
	toast_label = _label(hud, 26)
	_row(toast_label, 0.0, 66)
	crosshair = _label(hud, 28)
	crosshair.text = "+"
	lock = _label(hud, 22)
	minimap = Minimap.new()
	minimap.game = g
	minimap.size = Vector2.ONE * Minimap.SIZE
	hud.add_child(minimap)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -Minimap.SIZE - 20
	minimap.offset_right = -20
	minimap.offset_top = 20
	minimap.offset_bottom = 20 + Minimap.SIZE
	overlay = _full(ColorRect.new(), self)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var center: CenterContainer = _full(CenterContainer.new(), overlay)
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 12)
	center.add_child(menu)

func _full(c: Control, parent: Node) -> Control:
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func _row(l: Label, anchor: float, top: float) -> void:
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = anchor
	l.anchor_bottom = anchor
	l.offset_top = top
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _bar(parent: Node, title: String, color: Color) -> ProgressBar:
	_label(parent, 16).text = title
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(280, 20)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.05, 0.05, 0.75)
	b.add_theme_stylebox_override("fill", fill)
	b.add_theme_stylebox_override("background", back)
	parent.add_child(b)
	return b

func toast(text: String) -> void:
	toast_label.text = text
	toast_left = 2.5

## Shows one of: main, pause, gameover, victory, or "" for gameplay.
func show_screen(id: String, detail := "") -> void:
	screen = id
	overlay.visible = id != ""
	hud.visible = id != "main"
	for child in menu.get_children():
		menu.remove_child(child)
		child.queue_free()
	if id == "":
		return
	var pages := {
		"main": ["SANDSTRIDER", "Ride the great worm across the wastes of Vhar", [["Play", "play"], ["Quit", "quit"]]],
		"pause": ["PAUSED", "", [["Resume", "resume"], ["Restart", "restart"], ["Main menu", "menu"], ["Quit", "quit"]]],
		"gameover": ["GAME OVER", "Your strider has fallen", [["Continue from checkpoint", "continue"], ["Restart", "restart"], ["Main menu", "menu"]]],
		"victory": ["VICTORY", "You crossed the wastes", [["Play again", "restart"], ["Main menu", "menu"], ["Quit", "quit"]]],
	}
	var page: Array = pages[id]
	overlay.color = Color(0.08, 0.02, 0.04, 0.35 if id == "main" else 0.65)
	for spec in [[page[0], 64], [page[1] if detail == "" else detail, 22]]:
		var l := _label(menu, spec[1])
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for entry in page[2]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(320, 46)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func(): action.emit(entry[1]))
		menu.add_child(b)
	if id == "main":
		var help := _label(menu, 16)
		help.text = "WASD ride · Mouse look · Left click fire · Shift boost · Space leap · Esc pause"
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(menu.get_child(2) as Button).grab_focus()

func refresh(delta: float) -> void:
	var w: Node3D = game.worm
	var view := get_viewport().get_visible_rect().size
	health_bar.value = w.health
	energy_bar.value = w.energy
	speed_label.text = "%d km/h" % roundi(w.speed * 3.6)
	distance_label.text = "Finish: %d m" % maxi(ceili(w.head.position.z - game.world.FINISH_Z), 0)
	var effects: Array[String] = []
	for e in [["Boost", w.boost_time], ["Shield", w.shield_time], ["Long range", w.range_time]]:
		if e[1] > 0.0:
			effects.append("%s %.0fs" % [e[0], ceilf(e[1])])
	effects_label.text = "   ".join(effects)
	toast_left -= delta
	toast_label.visible = toast_left > 0.0
	flash.color.a = move_toward(flash.color.a, 0.0, delta)
	crosshair.position = view * 0.5 - crosshair.size * 0.5
	var t: Node3D = game.target
	lock.visible = is_instance_valid(t) and not game.camera.is_position_behind(t.aim_point())
	if lock.visible:
		lock.text = "[ %d m ]" % roundi(w.muzzle().distance_to(t.aim_point()))
		lock.modulate = Color(1, 0.35, 0.25)
		lock.position = game.camera.unproject_position(t.aim_point()) - lock.size * 0.5
	minimap.queue_redraw()
