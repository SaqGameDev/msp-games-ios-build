extends Control
## Draws the two virtual joysticks (screen space). Input is handled by the
## game world; this control only visualises stick state. Mouse is ignored so
## it never blocks HUD buttons.

var move_active: bool = false
var move_origin: Vector2 = Vector2.ZERO
var move_pos: Vector2 = Vector2.ZERO
var aim_active: bool = false
var aim_origin: Vector2 = Vector2.ZERO
var aim_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	if move_active:
		draw_circle(move_origin, 62.0, Color(1, 1, 1, 0.10))
		draw_arc(move_origin, 62.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 3.0)
		draw_circle(move_pos, 26.0, Color(1, 1, 1, 0.30))
	if aim_active:
		draw_circle(aim_origin, 62.0, Color(1, 0.7, 0.2, 0.10))
		draw_arc(aim_origin, 62.0, 0.0, TAU, 40, Color(1, 0.7, 0.2, 0.40), 3.0)
		draw_circle(aim_pos, 26.0, Color(1, 0.7, 0.2, 0.35))
