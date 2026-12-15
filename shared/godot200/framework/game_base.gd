extends Node2D
## Shared base for every game world. Main (the shell) owns menu/pause/game-over,
## score, save and audio; the world owns the actual game.

var ctx: Node = null
var W: float = 720.0
var H: float = 1280.0
var top_pad: float = 120.0
var rng := RandomNumberGenerator.new()
var time: float = 0.0

func setup(c: Node) -> void:
	ctx = c
	W = ctx.vw
	H = ctx.vh
	top_pad = ctx.top_pad
	rng.randomize()

func meta() -> Dictionary:
	return {"title": "Game", "tagline": "", "howto": [], "bg": Color(0.05, 0.05, 0.12),
		"accent": Color(1.0, 0.8, 0.2), "accent2": Color(0.2, 0.9, 0.6)}

func start_game() -> void:
	pass

func process_game(delta: float) -> void:
	time += delta

func handle_input(_event: InputEvent) -> void:
	pass

func smoke_exercise() -> Dictionary:
	return {"ok": true}

# ---------- drawing helpers ----------
func font() -> Font:
	return ctx.font

func txt(s: String, cx: float, y: float, size: int, color: Color, width: float = 0.0) -> void:
	var w := width if width > 0.0 else W
	draw_string(font(), Vector2(cx - w * 0.5, y), s, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)

func txt_left(s: String, x: float, y: float, size: int, color: Color) -> void:
	draw_string(font(), Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)

func rr(rect: Rect2, color: Color, radius: int = 18) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	draw_style_box(sb, rect)

func rr_outline(rect: Rect2, color: Color, radius: int = 18, width: int = 3) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = color
	sb.set_border_width_all(width)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	draw_style_box(sb, rect)

func circ(p: Vector2, r: float, color: Color) -> void:
	draw_circle(p, r, color)

func ring(p: Vector2, r: float, color: Color, width: float = 4.0) -> void:
	draw_arc(p, r, 0.0, TAU, 48, color, width, true)

func grad_bg(top: Color, bottom: Color) -> void:
	var steps := 24
	for i in range(steps):
		var t := float(i) / float(steps)
		draw_rect(Rect2(0, H * t, W, H / steps + 2.0), top.lerp(bottom, t))

func star(p: Vector2, r: float, color: Color, rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := rot - PI * 0.5 + float(i) * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(p + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, color)

# ---------- input helpers ----------
func is_press(e: InputEvent) -> bool:
	return e is InputEventScreenTouch and e.pressed

func is_release(e: InputEvent) -> bool:
	return e is InputEventScreenTouch and not e.pressed

func press_pos(e: InputEvent) -> Vector2:
	if e is InputEventScreenTouch:
		return e.position
	if e is InputEventScreenDrag:
		return e.position
	return Vector2.ZERO
