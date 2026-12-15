extends Node2D
## Frontline Strike — top-down twin-stick arena shooter (single-scene world).
## Touch: left virtual stick moves, right virtual stick aims/fires.
## Desktop: WASD/arrows move, mouse aims, hold LMB to fire, R reloads, Esc pauses.

signal exit_to_menu
signal request_unlock
signal restart_mission
signal play_mission(mission: int)

const ARENA := Rect2(40, 40, 2320, 1520)
const MAG_SIZE := 30
const PLAYER_SPEED := 330.0
const PLAYER_RADIUS := 22.0

const MISSIONS := {
	1: {"name": "Boot Camp Breach", "objective": "Clear 2 waves. Learn the sticks, soldier.",
		"waves": [{"chaser": 4}, {"chaser": 5, "fast": 2}]},
	2: {"name": "Supply Yard Siege", "objective": "Hold the yard: 3 waves, watch for shooters.",
		"waves": [{"chaser": 5, "shooter": 2}, {"fast": 3, "shooter": 2, "chaser": 4}, {"tank": 1, "chaser": 4}]},
	3: {"name": "Convoy Ambush", "objective": "Ambush the convoy: 3 waves, tanks inbound.",
		"waves": [{"shooter": 3, "fast": 3}, {"tank": 1, "chaser": 6, "shooter": 2}, {"tank": 2, "fast": 4}]},
	4: {"name": "Night Raid", "objective": "Raid the compound: 4 waves, heavy resistance.",
		"waves": [{"fast": 5, "shooter": 3}, {"chaser": 7, "shooter": 3}, {"tank": 2, "fast": 4}, {"tank": 1, "shooter": 4, "chaser": 5}]},
	5: {"name": "Iron Crossfire", "objective": "Survive the crossfire: 4 waves, elites everywhere.",
		"waves": [{"shooter": 4, "fast": 4}, {"tank": 2, "chaser": 6}, {"fast": 6, "shooter": 4}, {"tank": 3, "shooter": 3}]},
	6: {"name": "Frontline Final", "objective": "Destroy the WARLORD boss and its escort.",
		"waves": [{"chaser": 6, "shooter": 3}, {"tank": 2, "fast": 5}, {"boss": 1, "shooter": 2, "fast": 3}]},
}

const ENEMY_STATS := {
	"chaser": {"hp": 50.0, "speed": 150.0, "radius": 20.0, "damage": 12.0, "score": 100, "color": Color(0.95, 0.30, 0.25)},
	"fast": {"hp": 30.0, "speed": 245.0, "radius": 16.0, "damage": 8.0, "score": 120, "color": Color(1.0, 0.45, 0.65)},
	"shooter": {"hp": 60.0, "speed": 120.0, "radius": 20.0, "damage": 8.0, "score": 150, "color": Color(1.0, 0.62, 0.20)},
	"tank": {"hp": 240.0, "speed": 70.0, "radius": 32.0, "damage": 20.0, "score": 300, "color": Color(0.62, 0.16, 0.16)},
	"boss": {"hp": 950.0, "speed": 55.0, "radius": 52.0, "damage": 16.0, "score": 2000, "color": Color(0.62, 0.30, 0.95)},
}

var mission: int = 1
var obstacles: Array[Rect2] = [
	Rect2(400, 300, 220, 120), Rect2(1780, 300, 220, 120),
	Rect2(400, 1180, 220, 120), Rect2(1780, 1180, 220, 120),
	Rect2(1090, 700, 220, 160), Rect2(700, 760, 120, 120), Rect2(1580, 760, 120, 120),
]

# Player state
var player_pos := Vector2(1200, 800)
var player_hp := 100.0
var aim_dir := Vector2.RIGHT
var ammo := MAG_SIZE
var reserve := 150
var reloading := false
var reload_timer := 0.0
var fire_timer := 0.0
var muzzle_timer := 0.0
var hurt_timer := 0.0
var dead := false

# Run state
var score := 0
var wave_index := -1
var enemies: Array = []
var bullets: Array = []
var particles: Array = []
var floaters: Array = []
var pickups: Array = []
var spawn_queue: Array = []
var spawn_timer := 0.0
var wave_banner := ""
var banner_timer := 0.0
var between_waves := 0.0
var finished := false
var shake := 0.0
var elapsed := 0.0
var boss_ref: Dictionary = {}
var boss_minion_timer := 0.0
var boss_minions_spawned := 0
var tutorial_step := 0
var tutorial_timer := 0.0
var trigger_was_down := false

# Input state
var using_mouse := true
var move_touch := -1
var aim_touch := -1
var move_origin := Vector2.ZERO
var move_pos := Vector2.ZERO
var aim_origin := Vector2.ZERO
var aim_pos := Vector2.ZERO

# Nodes
var camera: Camera2D
var hud_layer: CanvasLayer
var stick_overlay: Control
var hp_bar: ProgressBar
var hp_label: Label
var ammo_label: Label
var score_label: Label
var wave_label: Label
var banner_label: Label
var tutorial_label: Label
var vignette: ColorRect
var pause_overlay: PanelContainer
var end_overlay: PanelContainer
var end_title: Label
var end_detail: Label
var end_next_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 2400
	camera.limit_bottom = 1600
	add_child(camera)
	camera.make_current()
	_build_hud()
	start_mission()

func setup(m: int) -> void:
	mission = m

# ---------------------------------------------------------------- HUD

func _make_label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _style_button(b: Button, text: String) -> Button:
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(210, 52)
	return b

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)

	vignette = ColorRect.new()
	vignette.color = Color(1, 0, 0, 0)
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(vignette)

	stick_overlay = preload("res://scripts/stick_overlay.gd").new()
	hud_layer.add_child(stick_overlay)

	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.custom_minimum_size = Vector2(260, 22)
	hp_bar.position = Vector2(18, 16)
	hp_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.corner_radius_bottom_left = 6
	bg.corner_radius_bottom_right = 6
	bg.corner_radius_top_left = 6
	bg.corner_radius_top_right = 6
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.35, 0.9, 0.4)
	fill.corner_radius_bottom_left = 6
	fill.corner_radius_bottom_right = 6
	fill.corner_radius_top_left = 6
	fill.corner_radius_top_right = 6
	hp_bar.add_theme_stylebox_override("background", bg)
	hp_bar.add_theme_stylebox_override("fill", fill)
	hud_layer.add_child(hp_bar)

	hp_label = _make_label("HP 100", 18)
	hp_label.position = Vector2(20, 40)
	hud_layer.add_child(hp_label)

	score_label = _make_label("SCORE 0", 20, Color(1, 0.85, 0.3))
	score_label.position = Vector2(20, 68)
	hud_layer.add_child(score_label)

	wave_label = _make_label("", 20)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	wave_label.position = Vector2(-300, 14)
	wave_label.custom_minimum_size = Vector2(600, 30)
	hud_layer.add_child(wave_label)

	banner_label = _make_label("", 40, Color(1, 0.8, 0.25))
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.set_anchors_preset(Control.PRESET_CENTER)
	banner_label.position = Vector2(-400, -160)
	banner_label.custom_minimum_size = Vector2(800, 60)
	hud_layer.add_child(banner_label)

	tutorial_label = _make_label("", 22, Color(0.75, 0.95, 1))
	tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tutorial_label.position = Vector2(-450, -90)
	tutorial_label.custom_minimum_size = Vector2(900, 34)
	hud_layer.add_child(tutorial_label)

	ammo_label = _make_label("30 / 150", 30, Color(1, 0.9, 0.5))
	ammo_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_label.position = Vector2(-190, -70)
	hud_layer.add_child(ammo_label)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.add_theme_font_size_override("font_size", 20)
	pause_btn.custom_minimum_size = Vector2(54, 46)
	pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.position = Vector2(-70, 12)
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_btn.pressed.connect(_toggle_pause)
	hud_layer.add_child(pause_btn)

	var reload_btn := Button.new()
	reload_btn.text = "RELOAD"
	reload_btn.add_theme_font_size_override("font_size", 18)
	reload_btn.custom_minimum_size = Vector2(120, 48)
	reload_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	reload_btn.position = Vector2(-320, -70)
	reload_btn.pressed.connect(start_reload)
	hud_layer.add_child(reload_btn)

	pause_overlay = _make_overlay()
	var pv := pause_overlay.get_node("VBox") as VBoxContainer
	(pv.get_node("Title") as Label).text = "PAUSED"
	var resume_b := _style_button(Button.new(), "Resume")
	resume_b.pressed.connect(_toggle_pause)
	pv.add_child(resume_b)
	var restart_b := _style_button(Button.new(), "Restart Mission")
	restart_b.pressed.connect(func() -> void:
		get_tree().paused = false
		pause_overlay.visible = false
		emit_signal("restart_mission"))
	pv.add_child(restart_b)
	var quit_b := _style_button(Button.new(), "Quit to Menu")
	quit_b.pressed.connect(func() -> void:
		get_tree().paused = false
		exit_to_menu.emit())
	pv.add_child(quit_b)
	hud_layer.add_child(pause_overlay)

	end_overlay = _make_overlay()
	var ev := end_overlay.get_node("VBox") as VBoxContainer
	end_title = ev.get_node("Title") as Label
	end_detail = _make_label("", 20)
	ev.add_child(end_detail)
	end_next_button = _style_button(Button.new(), "Next Mission")
	end_next_button.pressed.connect(_on_next_pressed)
	ev.add_child(end_next_button)
	var retry_b := _style_button(Button.new(), "Retry Mission")
	retry_b.pressed.connect(func() -> void: emit_signal("restart_mission"))
	ev.add_child(retry_b)
	var menu_b := _style_button(Button.new(), "Main Menu")
	menu_b.pressed.connect(func() -> void: exit_to_menu.emit())
	ev.add_child(menu_b)
	end_overlay.visible = false
	hud_layer.add_child(end_overlay)

func _make_overlay() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-190, -190)
	panel.custom_minimum_size = Vector2(380, 380)
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.95)
	style.border_color = Color(1, 0.7, 0.2)
	style.border_width_bottom = 2
	style.border_width_top = 2
	style.border_width_left = 2
	style.border_width_right = 2
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)
	var title := _make_label("", 34, Color(1, 0.8, 0.25))
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	panel.visible = false
	return panel

# ---------------------------------------------------------------- Game flow

func start_mission() -> void:
	player_pos = Vector2(1200, 800)
	player_hp = 100.0
	ammo = MAG_SIZE
	reserve = 150
	score = 0
	wave_index = -1
	enemies.clear()
	bullets.clear()
	pickups.clear()
	finished = false
	dead = false
	elapsed = 0.0
	tutorial_step = 0
	tutorial_timer = 0.0
	boss_ref = {}
	boss_minions_spawned = 0
	var data: Dictionary = MISSIONS[mission]
	wave_banner = "MISSION %d — %s" % [mission, str(data["name"])]
	banner_timer = 3.0
	tutorial_label.text = str(data["objective"])
	between_waves = 2.2
	_update_hud()

func _start_next_wave() -> void:
	wave_index += 1
	var waves: Array = MISSIONS[mission]["waves"]
	if wave_index >= waves.size():
		_win_mission()
		return
	spawn_queue.clear()
	var comp: Dictionary = waves[wave_index]
	for type_name in comp.keys():
		for i in range(int(comp[type_name])):
			spawn_queue.append(type_name)
	spawn_queue.shuffle()
	spawn_timer = 0.2
	wave_banner = "WAVE %d / %d" % [wave_index + 1, waves.size()]
	banner_timer = 2.0
	SoundManager.play("ui", 0.8)

func _win_mission() -> void:
	if finished:
		return
	finished = true
	SaveManager.complete_mission(mission, score)
	SoundManager.play("win")
	end_title.text = "MISSION COMPLETE!"
	end_detail.text = "Score: %d\nBest: %d" % [score, int(SaveManager.best_scores.get(str(mission), score))]
	end_next_button.visible = mission < 6
	end_overlay.visible = true

func _lose_mission() -> void:
	if finished:
		return
	finished = true
	dead = true
	spawn_explosion(player_pos, Color(1, 0.5, 0.2), 42, 320.0)
	SoundManager.play("lose")
	SoundManager.play("explosion")
	end_title.text = "MISSION FAILED"
	end_detail.text = "Score: %d\nThe frontline needs you. Try again." % score
	end_next_button.visible = false
	end_overlay.visible = true

func _on_next_pressed() -> void:
	var next := mission + 1
	if next > 6:
		exit_to_menu.emit()
		return
	if SaveManager.needs_purchase(next):
		request_unlock.emit()
	else:
		emit_signal("play_mission", next)

func _toggle_pause() -> void:
	if finished:
		return
	get_tree().paused = not get_tree().paused
	pause_overlay.visible = get_tree().paused
	SoundManager.play("ui")

# ---------------------------------------------------------------- Input

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		using_mouse = true
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_ESCAPE or k == KEY_P:
			_toggle_pause()
		elif k == KEY_R:
			start_reload()
	elif event is InputEventScreenTouch:
		using_mouse = false
		var t := event as InputEventScreenTouch
		var vp := get_viewport_rect().size
		if t.pressed:
			if t.position.x < vp.x * 0.45 and move_touch == -1:
				move_touch = t.index
				move_origin = t.position
				move_pos = t.position
			elif t.position.x >= vp.x * 0.55 and aim_touch == -1:
				aim_touch = t.index
				aim_origin = t.position
				aim_pos = t.position
		else:
			if t.index == move_touch:
				move_touch = -1
			if t.index == aim_touch:
				aim_touch = -1
	elif event is InputEventScreenDrag:
		using_mouse = false
		var d := event as InputEventScreenDrag
		if d.index == move_touch:
			move_pos = d.position
		elif d.index == aim_touch:
			aim_pos = d.position
	_sync_stick_overlay()

func _sync_stick_overlay() -> void:
	stick_overlay.set("move_active", move_touch != -1)
	stick_overlay.set("move_origin", move_origin)
	stick_overlay.set("move_pos", move_pos)
	stick_overlay.set("aim_active", aim_touch != -1)
	stick_overlay.set("aim_origin", aim_origin)
	stick_overlay.set("aim_pos", aim_pos)
	stick_overlay.queue_redraw()

func _move_vector() -> Vector2:
	var v := Vector2.ZERO
	if move_touch != -1:
		v = (move_pos - move_origin) / 60.0
		if v.length() > 1.0:
			v = v.normalized()
	else:
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			v.x -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			v.x += 1.0
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			v.y -= 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			v.y += 1.0
		if v.length() > 1.0:
			v = v.normalized()
	return v

func _aim_and_firing() -> bool:
	if aim_touch != -1:
		var d := aim_pos - aim_origin
		if d.length() > 18.0:
			aim_dir = d.normalized()
			return d.length() > 42.0
		return false
	if using_mouse:
		var mp := get_global_mouse_position()
		if mp.distance_to(player_pos) > 8.0:
			aim_dir = (mp - player_pos).normalized()
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	return false

# ---------------------------------------------------------------- Combat

func start_reload() -> void:
	if reloading or dead or finished:
		return
	if ammo >= MAG_SIZE or reserve <= 0:
		return
	reloading = true
	reload_timer = 1.15
	SoundManager.play("reload")

func _player_shoot() -> void:
	if ammo <= 0:
		if not trigger_was_down:
			SoundManager.play("empty")
		start_reload()
		return
	ammo -= 1
	fire_timer = 0.13
	muzzle_timer = 0.05
	var spread := randf_range(-0.035, 0.035)
	var dir := aim_dir.rotated(spread)
	bullets.append({"pos": player_pos + aim_dir * 34.0, "vel": dir * 950.0, "friendly": true, "damage": 25.0, "life": 1.1})
	SoundManager.play("shoot")
	spawn_particle(player_pos + aim_dir * 36.0, aim_dir * 60.0 + Vector2(randf_range(-30, 30), randf_range(-30, 30)), 0.12, Color(1, 0.85, 0.3), 4.0, 0.0)
	# Shell casing eject.
	spawn_particle(player_pos, Vector2(randf_range(-70, -20), randf_range(-90, -40)), 0.45, Color(0.95, 0.75, 0.25), 2.5, 300.0)
	shake = minf(shake + 0.6, 2.2)

func _enemy_shoot(e: Dictionary, damage: float, speed: float = 400.0, spread_count: int = 1) -> void:
	var base := (player_pos - (e["pos"] as Vector2)).normalized()
	for i in range(spread_count):
		var off := 0.0
		if spread_count > 1:
			off = lerpf(-0.22, 0.22, float(i) / float(spread_count - 1))
		var dir := base.rotated(off + randf_range(-0.04, 0.04))
		bullets.append({"pos": (e["pos"] as Vector2) + dir * (float(e["radius"]) + 6.0), "vel": dir * speed, "friendly": false, "damage": damage, "life": 2.2})

func _damage_player(amount: float) -> void:
	if dead or finished:
		return
	player_hp -= amount
	hurt_timer = 0.55
	shake = minf(shake + 4.0, 7.0)
	SoundManager.play("hurt")
	if player_hp <= 0.0:
		player_hp = 0.0
		_lose_mission()
	_update_hud()

func _kill_enemy(idx: int) -> void:
	var e: Dictionary = enemies[idx]
	var type_name := str(e["type"])
	score += int(ENEMY_STATS[type_name]["score"])
	add_floater(e["pos"], "+%d" % int(ENEMY_STATS[type_name]["score"]), Color(1, 0.9, 0.35))
	spawn_explosion(e["pos"], ENEMY_STATS[type_name]["color"], 20 if type_name != "boss" else 60, 240.0 if type_name != "boss" else 420.0)
	SoundManager.play("explosion", 1.15 if type_name != "boss" else 0.7)
	shake = minf(shake + (3.0 if type_name != "boss" else 10.0), 9.0)
	if type_name == "boss":
		boss_ref = {}
	if randf() < 0.20:
		var kind := "health" if randf() < 0.5 else "ammo"
		pickups.append({"pos": e["pos"], "kind": kind, "life": 14.0})
	enemies.remove_at(idx)
	_update_hud()

# ---------------------------------------------------------------- Effects

func spawn_particle(pos: Vector2, vel: Vector2, life: float, color: Color, size: float, grav: float) -> void:
	particles.append({"pos": pos, "vel": vel, "life": life, "max_life": life, "color": color, "size": size, "grav": grav})

func spawn_explosion(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for i in range(count):
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		spawn_particle(pos, dir * randf_range(speed * 0.25, speed), randf_range(0.3, 0.8), color, randf_range(3.0, 7.0), 0.0)
	# Real GPU/CPU particle burst node as well, for richness.
	var p := CPUParticles2D.new()
	p.amount = 22
	p.lifetime = 0.55
	p.one_shot = true
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 10.0
	p.direction = Vector2(1, 0)
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed * 1.2
	p.scale_amount_min = 2.0
	p.scale_amount_max = 5.0
	p.color = color
	add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(p.queue_free)

func add_floater(pos: Vector2, text: String, color: Color) -> void:
	floaters.append({"pos": pos + Vector2(0, -30), "text": text, "life": 0.9, "color": color})

func _update_hud() -> void:
	if hp_bar == null:
		return
	hp_bar.value = player_hp
	hp_label.text = "HP %d" % int(ceil(player_hp))
	score_label.text = "SCORE %d" % score
	ammo_label.text = "%d / %d" % [ammo, reserve]
	var total_left := enemies.size() + spawn_queue.size()
	wave_label.text = "MISSION %d — WAVE %d/%d — ENEMIES %d" % [mission, maxi(wave_index + 1, 1), (MISSIONS[mission]["waves"] as Array).size(), total_left]

# ---------------------------------------------------------------- Main loop

func _process(delta: float) -> void:
	if finished:
		queue_redraw()
		return
	elapsed += delta

	# Wave management
	if between_waves > 0.0:
		between_waves -= delta
		if between_waves <= 0.0:
			_start_next_wave()
	elif spawn_queue.is_empty() and enemies.is_empty():
		between_waves = 1.6
		_update_hud()
	if not spawn_queue.is_empty():
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			spawn_timer = 0.55
			_spawn_enemy(spawn_queue.pop_back())

	# Tutorial hints (mission 1 only)
	if mission == 1:
		_update_tutorial(delta)

	# Player movement
	var mv := _move_vector()
	if mv.length() > 0.05:
		player_pos += mv * PLAYER_SPEED * SaveManager.touch_sensitivity * delta
		if randf() < 0.25:
			spawn_particle(player_pos + Vector2(0, 16), Vector2(randf_range(-15, 15), randf_range(-8, 8)), 0.35, Color(0.6, 0.55, 0.5, 0.5), 3.0, 0.0)
	player_pos = _collide_world(player_pos, PLAYER_RADIUS)

	# Aiming / firing
	var firing := _aim_and_firing()
	fire_timer -= delta
	if firing and not reloading and fire_timer <= 0.0:
		_player_shoot()
	trigger_was_down = firing
	muzzle_timer = maxf(muzzle_timer - delta, 0.0)

	# Reload
	if reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			reloading = false
			var need := MAG_SIZE - ammo
			var take := mini(need, reserve)
			ammo += take
			reserve -= take
			_update_hud()

	_update_enemies(delta)
	_update_bullets(delta)
	_update_pickups(delta)
	_update_fx(delta)

	# Camera + damage vignette
	camera.global_position = player_pos
	if shake > 0.05:
		camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
		shake = move_toward(shake, 0.0, delta * 26.0)
	else:
		camera.offset = Vector2.ZERO
	hurt_timer = maxf(hurt_timer - delta, 0.0)
	var low_hp := 0.22 + 0.10 * sin(elapsed * 6.0) if player_hp < 30.0 and player_hp > 0.0 else 0.0
	vignette.color = Color(1, 0, 0, maxf(hurt_timer * 0.55, low_hp))

	# Banner
	if banner_timer > 0.0:
		banner_timer -= delta
		banner_label.text = wave_banner
		banner_label.modulate.a = clampf(banner_timer, 0.0, 1.0)
	else:
		banner_label.text = ""

	hp_bar.value = player_hp
	queue_redraw()

func _update_tutorial(delta: float) -> void:
	var hints := [
		"Move: LEFT stick or WASD / arrow keys",
		"Aim & fire: RIGHT stick or mouse — hold to shoot",
		"Low ammo? Press RELOAD or R",
		"Grab + pickups for health and ammo. Clear all waves!",
	]
	tutorial_timer += delta
	if tutorial_timer > 5.0:
		tutorial_timer = 0.0
		tutorial_step += 1
	if wave_index == 0 and tutorial_step < hints.size():
		tutorial_label.text = hints[tutorial_step]
	elif wave_index > 0:
		tutorial_label.text = ""

func _spawn_enemy(type_name: String) -> void:
	var stats: Dictionary = ENEMY_STATS[type_name]
	var pos := Vector2.ZERO
	for attempt in range(12):
		var side := randi() % 4
		match side:
			0: pos = Vector2(randf_range(ARENA.position.x + 30, ARENA.end.x - 30), ARENA.position.y + 40)
			1: pos = Vector2(randf_range(ARENA.position.x + 30, ARENA.end.x - 30), ARENA.end.y - 40)
			2: pos = Vector2(ARENA.position.x + 40, randf_range(ARENA.position.y + 30, ARENA.end.y - 30))
			3: pos = Vector2(ARENA.end.x - 40, randf_range(ARENA.position.y + 30, ARENA.end.y - 30))
		if pos.distance_to(player_pos) > 480.0:
			break
	var e := {
		"pos": pos, "type": type_name,
		"hp": float(stats["hp"]), "max_hp": float(stats["hp"]),
		"speed": float(stats["speed"]), "radius": float(stats["radius"]),
		"damage": float(stats["damage"]), "flash": 0.0, "shoot_cd": randf_range(0.8, 1.8),
		"touch_cd": 0.0, "spawn_in": 0.45, "strafe": randf_range(-1.0, 1.0),
	}
	enemies.append(e)
	if type_name == "boss":
		boss_ref = e
		wave_banner = "⚠ WARLORD BOSS ⚠"
		banner_timer = 2.5
	_update_hud()

func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e: Dictionary = enemies[i]
		var pos: Vector2 = e["pos"]
		e["flash"] = maxf(float(e["flash"]) - delta, 0.0)
		e["touch_cd"] = maxf(float(e["touch_cd"]) - delta, 0.0)
		if float(e["spawn_in"]) > 0.0:
			e["spawn_in"] = float(e["spawn_in"]) - delta
			enemies[i] = e
			continue
		var to_player := player_pos - pos
		var dist := to_player.length()
		var dir := to_player.normalized() if dist > 1.0 else Vector2.RIGHT
		var type_name := str(e["type"])
		match type_name:
			"chaser", "fast", "tank":
				pos += dir * float(e["speed"]) * delta
				if dist < float(e["radius"]) + PLAYER_RADIUS + 2.0 and float(e["touch_cd"]) <= 0.0:
					e["touch_cd"] = 0.8
					_damage_player(float(e["damage"]))
			"shooter":
				if dist > 340.0:
					pos += dir * float(e["speed"]) * delta
				elif dist < 220.0:
					pos -= dir * float(e["speed"]) * 0.8 * delta
				else:
					pos += dir.orthogonal() * float(e["strafe"]) * 40.0 * delta
				e["shoot_cd"] = float(e["shoot_cd"]) - delta
				if float(e["shoot_cd"]) <= 0.0 and dist < 620.0:
					e["shoot_cd"] = randf_range(1.3, 2.1)
					_enemy_shoot(e, 8.0)
			"boss":
				pos += dir * float(e["speed"]) * delta
				e["shoot_cd"] = float(e["shoot_cd"]) - delta
				if float(e["shoot_cd"]) <= 0.0 and dist < 760.0:
					e["shoot_cd"] = 1.5
					_enemy_shoot(e, 13.0, 430.0, 3)
				boss_minion_timer -= delta
				if boss_minion_timer <= 0.0 and boss_minions_spawned < 12 and enemies.size() < 9:
					boss_minion_timer = 6.0
					boss_minions_spawned += 1
					spawn_queue.append("chaser")
				if dist < float(e["radius"]) + PLAYER_RADIUS + 2.0 and float(e["touch_cd"]) <= 0.0:
					e["touch_cd"] = 0.9
					_damage_player(float(e["damage"]))
		e["pos"] = _collide_world(pos, float(e["radius"]))
		enemies[i] = e

func _update_bullets(delta: float) -> void:
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		var pos: Vector2 = b["pos"]
		pos += (b["vel"] as Vector2) * delta
		b["pos"] = pos
		b["life"] = float(b["life"]) - delta
		var remove := float(b["life"]) <= 0.0 or not ARENA.grow(30).has_point(pos)
		if not remove:
			for r in obstacles:
				if r.has_point(pos):
					remove = true
					spawn_particle(pos, Vector2(randf_range(-40, 40), randf_range(-40, 40)), 0.2, Color(1, 0.8, 0.4), 2.5, 0.0)
					break
		if not remove and bool(b["friendly"]):
			for j in range(enemies.size() - 1, -1, -1):
				var e: Dictionary = enemies[j]
				if float(e["spawn_in"]) > 0.0:
					continue
				if pos.distance_to(e["pos"]) < float(e["radius"]) + 4.0:
					remove = true
					e["hp"] = float(e["hp"]) - float(b["damage"])
					e["flash"] = 0.12
					SoundManager.play("hit", randf_range(0.95, 1.1))
					for k in range(4):
						spawn_particle(pos, Vector2(randf_range(-120, 120), randf_range(-120, 120)), 0.25, Color(1, 0.6, 0.3), 3.0, 0.0)
					if float(e["hp"]) <= 0.0:
						_kill_enemy(j)
					else:
						enemies[j] = e
					break
		elif not remove and not bool(b["friendly"]):
			if pos.distance_to(player_pos) < PLAYER_RADIUS + 4.0:
				remove = true
				_damage_player(float(b["damage"]))
		if remove:
			bullets.remove_at(i)
		else:
			bullets[i] = b

func _update_pickups(delta: float) -> void:
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		pk["life"] = float(pk["life"]) - delta
		if float(pk["life"]) <= 0.0:
			pickups.remove_at(i)
			continue
		if (pk["pos"] as Vector2).distance_to(player_pos) < PLAYER_RADIUS + 18.0:
			if str(pk["kind"]) == "health":
				player_hp = minf(player_hp + 30.0, 100.0)
				add_floater(player_pos, "+30 HP", Color(0.4, 1, 0.5))
			else:
				reserve += 40
				add_floater(player_pos, "+40 AMMO", Color(1, 0.9, 0.4))
			SoundManager.play("pickup")
			pickups.remove_at(i)
			_update_hud()
		else:
			pickups[i] = pk

func _update_fx(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			particles.remove_at(i)
			continue
		var v: Vector2 = p["vel"]
		v.y += float(p["grav"]) * delta
		p["vel"] = v
		p["pos"] = (p["pos"] as Vector2) + v * delta
		particles[i] = p
	for i in range(floaters.size() - 1, -1, -1):
		var f: Dictionary = floaters[i]
		f["life"] = float(f["life"]) - delta
		f["pos"] = (f["pos"] as Vector2) + Vector2(0, -55) * delta
		if float(f["life"]) <= 0.0:
			floaters.remove_at(i)
		else:
			floaters[i] = f

func _collide_world(pos: Vector2, radius: float) -> Vector2:
	pos.x = clampf(pos.x, ARENA.position.x + radius, ARENA.end.x - radius)
	pos.y = clampf(pos.y, ARENA.position.y + radius, ARENA.end.y - radius)
	for r in obstacles:
		var closest := Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
		var d := pos - closest
		var dist := d.length()
		if dist < radius and dist > 0.01:
			pos = closest + d.normalized() * radius
		elif dist <= 0.01:
			pos.y = r.position.y - radius
	return pos

# ---------------------------------------------------------------- Drawing

func _draw() -> void:
	# Floor
	draw_rect(Rect2(0, 0, 2400, 1600), Color(0.09, 0.11, 0.17))
	draw_rect(ARENA, Color(0.11, 0.14, 0.21))
	for x in range(200, 2400, 200):
		draw_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), Color(1, 1, 1, 0.045), 2.0)
	for y in range(200, 1600, 200):
		draw_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), Color(1, 1, 1, 0.045), 2.0)
	draw_rect(ARENA, Color(1, 0.62, 0.15), false, 6.0)
	# Obstacles (cover blocks)
	for r in obstacles:
		draw_rect(r, Color(0.20, 0.24, 0.34))
		draw_rect(r, Color(0.45, 0.55, 0.75), false, 3.0)
		draw_line(r.position + Vector2(10, 10), r.position + Vector2(46, 10), Color(1, 0.7, 0.2), 5.0)
	# Pickups
	for pk in pickups:
		var pos: Vector2 = pk["pos"]
		var bob := sin(elapsed * 4.0) * 3.0
		if str(pk["kind"]) == "health":
			draw_rect(Rect2(pos + Vector2(-13, -5 + bob), Vector2(26, 10)), Color(0.3, 0.95, 0.4))
			draw_rect(Rect2(pos + Vector2(-5, -13 + bob), Vector2(10, 26)), Color(0.3, 0.95, 0.4))
		else:
			draw_rect(Rect2(pos + Vector2(-11, -11 + bob), Vector2(22, 22)), Color(0.95, 0.75, 0.2))
			draw_circle(pos + Vector2(0, bob), 4.0, Color(0.2, 0.15, 0.05))
	# Enemies
	for e in enemies:
		_draw_enemy(e)
	# Player
	if not dead:
		_draw_player()
	# Bullets (tracers)
	for b in bullets:
		var pos: Vector2 = b["pos"]
		var tail: Vector2 = pos - (b["vel"] as Vector2).normalized() * 20.0
		var col := Color(1, 0.9, 0.35) if bool(b["friendly"]) else Color(1, 0.35, 0.3)
		draw_line(tail, pos, col, 4.0)
		draw_circle(pos, 3.0, col)
	# Particles
	for p in particles:
		var a := clampf(float(p["life"]) / maxf(float(p["max_life"]), 0.01), 0.0, 1.0)
		var c: Color = p["color"]
		c.a = a
		draw_circle(p["pos"], float(p["size"]) * a + 0.5, c)
	# Floating score text
	for f in floaters:
		draw_string(ThemeDB.fallback_font, f["pos"], str(f["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, 22, f["color"])

func _draw_player() -> void:
	# Muzzle flash
	if muzzle_timer > 0.0:
		var tip := player_pos + aim_dir * 42.0
		draw_circle(tip, 13.0, Color(1, 0.85, 0.3, 0.85))
		draw_circle(tip, 6.0, Color(1, 1, 0.8, 0.95))
	# Gun
	draw_line(player_pos, player_pos + aim_dir * 36.0, Color(0.15, 0.16, 0.2), 9.0)
	# Body + helmet
	draw_circle(player_pos, PLAYER_RADIUS, Color(0.20, 0.45, 0.95))
	draw_circle(player_pos, PLAYER_RADIUS, Color(0.6, 0.8, 1.0))
	draw_arc(player_pos, PLAYER_RADIUS, 0, TAU, 28, Color(0.08, 0.15, 0.35), 3.0)
	draw_circle(player_pos + aim_dir * 5.0, 10.0, Color(0.95, 0.80, 0.62))
	if reloading:
		draw_arc(player_pos, 32.0, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - reload_timer / 1.15), 24, Color(1, 0.85, 0.3), 4.0)

func _draw_enemy(e: Dictionary) -> void:
	var pos: Vector2 = e["pos"]
	var radius := float(e["radius"])
	var base: Color = ENEMY_STATS[str(e["type"])]["color"]
	if float(e["flash"]) > 0.0:
		base = Color(1, 1, 1)
	if float(e["spawn_in"]) > 0.0:
		base.a = 0.45
	draw_circle(pos, radius, base)
	draw_arc(pos, radius, 0, TAU, 28, base.darkened(0.45), 3.0)
	# Eye / core toward player
	var dir := (player_pos - pos).normalized()
	draw_circle(pos + dir * radius * 0.35, radius * 0.28, Color(0.1, 0.05, 0.05))
	# HP bar when damaged (always for tank/boss)
	var frac := clampf(float(e["hp"]) / maxf(float(e["max_hp"]), 1.0), 0.0, 1.0)
	if frac < 1.0 or str(e["type"]) in ["tank", "boss"]:
		var w := radius * 2.0
		draw_rect(Rect2(pos + Vector2(-radius, -radius - 14), Vector2(w, 6)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(pos + Vector2(-radius, -radius - 14), Vector2(w * frac, 6)), Color(0.95, 0.3, 0.25))
