extends "res://scripts/game_base.gd"
## Horse Stable Care - portrait care simulation. A task card names a
## horse and a care action. Tap that horse's stall first, then tap the
## matching action button (BRUSH / FEED / WATER / TRAIN). Finish 12
## care tasks to win. A wrong tap or an empty patience bar is a
## strike; 3 strikes loses.

const GOAL: int = 12
const MAX_STRIKES: int = 3
const NAMES: Array = ["WILLOW", "COPPER", "MIDNIGHT"]
const COATS: Array = [Color(0.62, 0.42, 0.28), Color(0.78, 0.48, 0.26), Color(0.30, 0.28, 0.36)]
const MANES: Array = [Color(0.36, 0.24, 0.16), Color(0.45, 0.26, 0.14), Color(0.14, 0.13, 0.18)]
const ACTIONS: Array = ["BRUSH", "FEED", "WATER", "TRAIN"]
const ACTION_COLS: Array = [Color(0.94, 0.62, 0.72), Color(0.98, 0.70, 0.34), Color(0.42, 0.70, 0.96), Color(0.55, 0.82, 0.48)]

var done: int = 0
var strikes: int = 0
var task_horse: int = 0
var task_action: int = 0
var stage: int = 0
var patience: float = 12.0
var patience_max: float = 12.0
var happy_t: float = 0.0
var happy_horse: int = -1
var shake_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Horse Stable Care",
        "tagline": "Every horse, cared for with love!",
        "howto": ["Read the task card: a horse and a care action.",
            "Tap that horse's stall first.",
            "Then tap the matching care button below.",
            "Finish 12 tasks to win. 3 strikes loses."],
        "bg": Color(0.48, 0.34, 0.24), "accent": Color(0.98, 0.70, 0.34),
        "accent2": Color(0.94, 0.62, 0.72)}

func start_game() -> void:
    done = 0
    strikes = 0
    stage = 0
    happy_t = 0.0
    happy_horse = -1
    shake_t = 0.0
    state = "play"
    particles = []
    _new_task(true)
    msg = "Read the task card, then tap the right horse!"
    msg_t = 3.6
    _update_hud()

func _new_task(first: bool = false) -> void:
    var old_h: int = task_horse
    var old_a: int = task_action
    task_horse = rng.randi_range(0, 2)
    task_action = rng.randi_range(0, 3)
    var guard: int = 0
    while not first and task_horse == old_h and task_action == old_a and guard < 12:
        task_horse = rng.randi_range(0, 2)
        task_action = rng.randi_range(0, 3)
        guard += 1
    stage = 0
    patience_max = maxf(7.5, 12.0 - float(done) * 0.35)
    patience = patience_max

func _stall_rect(i: int) -> Rect2:
    var y: float = top_pad + 196.0 + float(i) * 196.0
    return Rect2(36.0, y, W - 72.0, 180.0)

func _button_rect(i: int) -> Rect2:
    var bw: float = (W - 72.0 - 36.0) / 4.0
    var x: float = 36.0 + float(i) * (bw + 12.0)
    return Rect2(x, H - 262.0, bw, 118.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CARED %d/%d   STRIKES %d/%d" % [done, GOAL, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170), rng.randf_range(-310, -80)), "t": 0.0, "col": col})

func _strike(why: String) -> void:
    strikes += 1
    shake_t = 0.6
    stage = 0
    _sfx("bad", 0.9)
    msg = why + " Strike %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 3.0
    _update_hud()
    if strikes >= MAX_STRIKES and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "STABLE CLOSED - %d TASKS DONE" % done)

func choose_horse(i: int) -> bool:
    if state != "play" or i < 0 or i > 2:
        return false
    if stage != 0:
        msg = "Horse chosen! Now tap the care button."
        msg_t = 2.0
        _sfx("ui", 0.9)
        return false
    if i != task_horse:
        var want_name: String = str(NAMES[task_horse])
        _burst(_stall_rect(i).get_center(), Color(0.94, 0.52, 0.30), 12)
        _strike("Wrong horse - the card says %s!" % want_name)
        return false
    stage = 1
    var action_name: String = str(ACTIONS[task_action])
    var horse_name: String = str(NAMES[task_horse])
    msg = "Good, that's %s. Now tap %s!" % [horse_name, action_name]
    msg_t = 2.6
    _sfx("tap", 1.2)
    _burst(_stall_rect(i).get_center() + Vector2(0, -40), Color(0.99, 0.88, 0.55), 8)
    return true

func choose_action(i: int) -> bool:
    if state != "play" or i < 0 or i > 3:
        return false
    if stage != 1:
        msg = "Tap the horse on the card first!"
        msg_t = 2.0
        _sfx("ui", 0.9)
        return false
    if i != task_action:
        var want_action: String = str(ACTIONS[task_action])
        _strike("Wrong care - this horse needs %s!" % want_action)
        return false
    done += 1
    happy_horse = task_horse
    happy_t = 1.4
    var gained: int = 100 + int(patience) * 5
    if ctx != null:
        ctx.add_score(gained)
    _sfx("good", 1.0 + float(mini(done, 11)) * 0.03)
    var center: Vector2 = _stall_rect(task_horse).get_center()
    _burst(center + Vector2(60, -50), Color(0.98, 0.62, 0.72), 16)
    _burst(center + Vector2(60, -50), Color(0.99, 0.88, 0.55), 10)
    var horse_name: String = str(NAMES[task_horse])
    var action_name: String = str(ACTIONS[task_action])
    msg = "%s loved the %s! +%d  (%d/%d)" % [horse_name, action_name, gained, done, GOAL]
    msg_t = 2.8
    _update_hud()
    if done >= GOAL:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(400)
            ctx.end_game(true, "ALL HORSES HAPPY - %d TASKS DONE!" % done)
        return true
    _new_task()
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if happy_t > 0.0:
        happy_t -= delta
    if state == "play":
        patience -= delta
        if patience <= 0.0:
            var horse_name: String = str(NAMES[task_horse])
            _strike("%s waited too long!" % horse_name)
            if state == "play":
                _new_task()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 520.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(3):
            if _stall_rect(i).grow(4.0).has_point(p):
                choose_horse(i)
                return
        for i in range(4):
            if _button_rect(i).grow(4.0).has_point(p):
                choose_action(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = done
    task_horse = 1
    task_action = 2
    stage = 0
    patience = 99.0
    patience_max = 99.0
    var picked: bool = choose_horse(1)
    var acted: bool = choose_action(2)
    return {"ok": picked and acted and done > before, "done": done, "strikes": strikes}

func _draw_heart(p: Vector2, s: float, col: Color) -> void:
    circ(p + Vector2(-s * 0.42, -s * 0.22), s * 0.48, col)
    circ(p + Vector2(s * 0.42, -s * 0.22), s * 0.48, col)
    var tri: PackedVector2Array = PackedVector2Array([p + Vector2(-s * 0.86, -s * 0.05), p + Vector2(s * 0.86, -s * 0.05), p + Vector2(0, s * 0.95)])
    draw_colored_polygon(tri, col)

func _draw_horse(center: Vector2, i: int) -> void:
    var coat: Color = COATS[i]
    var mane: Color = MANES[i]
    var bob: float = sin(time * 2.2 + float(i) * 2.1) * 4.0
    var happy: bool = i == happy_horse and happy_t > 0.0
    if happy:
        bob = -absf(sin(time * 9.0)) * 9.0
    var c: Vector2 = center + Vector2(0, bob)
    var neck: PackedVector2Array = PackedVector2Array([c + Vector2(-70, 78), c + Vector2(-34, -52), c + Vector2(28, -66), c + Vector2(46, 78)])
    draw_colored_polygon(neck, coat)
    circ(c + Vector2(-6, 60), 52, coat)
    for k in range(6):
        var t: float = float(k) / 5.0
        var mp: Vector2 = Vector2(lerpf(c.x - 40.0, c.x + 16.0, t), lerpf(c.y - 58.0, c.y + 62.0, t))
        circ(mp + Vector2(-16, 0), 22.0 - t * 5.0, mane)
        circ(mp + Vector2(-30, 12), 15.0 - t * 3.0, mane)
    var head: Vector2 = c + Vector2(58, -58)
    var ear1: PackedVector2Array = PackedVector2Array([head + Vector2(-26, -22), head + Vector2(-34, -58), head + Vector2(-6, -34)])
    var ear2: PackedVector2Array = PackedVector2Array([head + Vector2(2, -34), head + Vector2(10, -66), head + Vector2(24, -32)])
    draw_colored_polygon(ear1, coat)
    draw_colored_polygon(ear2, coat)
    var inner: PackedVector2Array = PackedVector2Array([head + Vector2(6, -38), head + Vector2(11, -56), head + Vector2(18, -36)])
    draw_colored_polygon(inner, Color(0.98, 0.78, 0.72))
    circ(head + Vector2(-8, -30), 17, mane)
    circ(head + Vector2(10, -34), 15, mane)
    var face: PackedVector2Array = PackedVector2Array([head + Vector2(-30, -26), head + Vector2(26, -30), head + Vector2(74, 26), head + Vector2(66, 52), head + Vector2(18, 44), head + Vector2(-26, 22)])
    draw_colored_polygon(face, coat)
    circ(head, 32, coat)
    var blaze: PackedVector2Array = PackedVector2Array([head + Vector2(8, -28), head + Vector2(24, -24), head + Vector2(58, 30), head + Vector2(42, 40)])
    draw_colored_polygon(blaze, Color(0.98, 0.95, 0.90, 0.9))
    circ(head + Vector2(58, 38), 17, Color(coat.r * 0.88, coat.g * 0.85, coat.b * 0.85))
    circ(head + Vector2(64, 34), 5, Color(0.24, 0.17, 0.14))
    draw_arc(head + Vector2(52, 44), 10.0, 0.1, PI * 0.75, 14, Color(0.30, 0.20, 0.16), 4.0, true)
    if happy:
        draw_arc(head + Vector2(2, -8), 10.0, PI * 1.05, PI * 1.95, 16, Color(0.16, 0.12, 0.10), 5.0, true)
        _draw_heart(head + Vector2(-52, -52 + sin(time * 5.0) * 5.0), 17.0, Color(0.96, 0.45, 0.58))
        _draw_heart(head + Vector2(66, -58 + cos(time * 4.0) * 5.0), 13.0, Color(0.98, 0.62, 0.72))
    else:
        circ(head + Vector2(2, -10), 7, Color(0.16, 0.12, 0.10))
        circ(head + Vector2(4.5, -12.5), 2.6, Color.WHITE)
        draw_line(head + Vector2(-6, -20), head + Vector2(12, -18), mane, 5.0)
    circ(head + Vector2(-16, 14), 10, Color(0.99, 0.70, 0.66, 0.5))
    draw_line(head + Vector2(-24, 6), head + Vector2(50, 30), Color(0.55, 0.36, 0.22), 7.0)
    circ(head + Vector2(8, 17), 6, Color(0.99, 0.82, 0.40))

func _draw_stall(i: int) -> void:
    var rect: Rect2 = _stall_rect(i)
    var shake: float = sin(time * 44.0) * 5.0 if shake_t > 0.0 else 0.0
    var dr: Rect2 = Rect2(rect.position.x + shake, rect.position.y, rect.size.x, rect.size.y)
    rr(Rect2(dr.position.x, dr.position.y + 7, dr.size.x, dr.size.y), Color(0, 0, 0, 0.30), 20)
    rr(dr, Color(0.70, 0.54, 0.38), 20)
    rr(Rect2(dr.position.x + 14, dr.position.y + 14, dr.size.x - 28, dr.size.y - 28), Color(0.96, 0.88, 0.72), 14)
    for k in range(7):
        var lx: float = dr.position.x + 40.0 + float(k) * (dr.size.x - 80.0) / 6.0
        draw_line(Vector2(lx, dr.position.y + 16), Vector2(lx, dr.position.y + dr.size.y - 16), Color(0.62, 0.46, 0.30, 0.35), 5.0)
    circ(Vector2(dr.position.x + 70, dr.position.y + dr.size.y - 34), 30, Color(0.92, 0.78, 0.42))
    circ(Vector2(dr.position.x + 104, dr.position.y + dr.size.y - 26), 24, Color(0.96, 0.84, 0.50))
    circ(Vector2(dr.position.x + dr.size.x - 64, dr.position.y + dr.size.y - 30), 26, Color(0.92, 0.78, 0.42))
    _draw_horse(Vector2(dr.get_center().x + 66, dr.get_center().y + 6), i)
    var plate: Rect2 = Rect2(dr.position.x + 24, dr.position.y + 22, 196, 58)
    var coat: Color = COATS[i]
    rr(plate, coat, 12)
    rr_outline(plate, Color(1, 1, 1, 0.75), 12, 3)
    var horse_name: String = str(NAMES[i])
    txt(horse_name, plate.get_center().x, plate.get_center().y + 13, 34, Color.WHITE, 186)
    var step_col: Color = Color(0.42, 0.80, 0.40) if stage == 1 and i == task_horse else Color(1, 1, 1, 0.55)
    circ(Vector2(dr.position.x + 52, dr.position.y + 116), 24, step_col)
    txt("1", dr.position.x + 52, dr.position.y + 128, 34, Color(0.34, 0.24, 0.16), 44)
    if stage == 1 and i == task_horse:
        var pulse: float = 0.65 + sin(time * 7.0) * 0.35
        rr_outline(dr.grow(6.0), Color(0.55, 0.92, 0.50, pulse), 24, 8)
        txt("CHOSEN!", dr.position.x + 118, dr.position.y + 128, 28, Color(0.30, 0.62, 0.30), 150)

func _draw_action_icon(i: int, c: Vector2) -> void:
    if i == 0:
        rr(Rect2(c.x - 10, c.y - 38, 20, 44), Color(0.55, 0.36, 0.22), 8)
        rr(Rect2(c.x - 30, c.y + 2, 60, 20), Color(0.94, 0.62, 0.72), 7)
        for k in range(6):
            var bx: float = c.x - 24.0 + float(k) * 10.0
            draw_line(Vector2(bx, c.y + 20), Vector2(bx, c.y + 38), Color(0.98, 0.90, 0.72), 6.0)
    elif i == 1:
        var bucket: PackedVector2Array = PackedVector2Array([c + Vector2(-34, -6), c + Vector2(34, -6), c + Vector2(26, 40), c + Vector2(-26, 40)])
        draw_colored_polygon(bucket, Color(0.70, 0.44, 0.26))
        draw_arc(c + Vector2(0, -8), 34.0, PI, TAU, 24, Color(0.45, 0.30, 0.18), 6.0, true)
        circ(c + Vector2(-16, -16), 15, Color(0.92, 0.36, 0.32))
        circ(c + Vector2(14, -20), 16, Color(0.96, 0.50, 0.30))
        circ(c + Vector2(0, -30), 14, Color(0.98, 0.72, 0.30))
        draw_line(c + Vector2(0, -42), c + Vector2(4, -52), Color(0.36, 0.58, 0.30), 5.0)
    elif i == 2:
        var drop: PackedVector2Array = PackedVector2Array([c + Vector2(0, -46), c + Vector2(30, 6), c + Vector2(22, 34), c + Vector2(-22, 34), c + Vector2(-30, 6)])
        draw_colored_polygon(drop, Color(0.42, 0.74, 0.98))
        circ(c + Vector2(0, 18), 24, Color(0.42, 0.74, 0.98))
        circ(c + Vector2(-10, 8), 8, Color(1, 1, 1, 0.85))
        circ(c + Vector2(-34, 36), 6, Color(0.62, 0.84, 1.0))
        circ(c + Vector2(36, 30), 5, Color(0.62, 0.84, 1.0))
    else:
        draw_line(c + Vector2(-44, 38), c + Vector2(44, 38), Color(0.55, 0.38, 0.24), 8.0)
        draw_line(c + Vector2(-34, 38), c + Vector2(-34, -6), Color(0.94, 0.94, 0.94), 10.0)
        draw_line(c + Vector2(34, 38), c + Vector2(34, -6), Color(0.94, 0.94, 0.94), 10.0)
        draw_line(c + Vector2(-40, -12), c + Vector2(40, -12), Color(0.92, 0.40, 0.36), 13.0)
        for k in range(4):
            var sx: float = c.x - 30.0 + float(k) * 20.0
            draw_line(Vector2(sx, c.y - 18), Vector2(sx + 10, c.y - 6), Color.WHITE, 8.0)
        star(c + Vector2(0, -40), 15, Color(0.99, 0.82, 0.40))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.62, 0.46, 0.32), Color(0.46, 0.33, 0.23))
    for k in range(9):
        var lx: float = 36.0 + float(k) * 81.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, H), Color(0, 0, 0, 0.12), 5.0)
    var card: Rect2 = Rect2(36, top_pad + 14, W - 72, 158)
    rr(Rect2(card.position.x, card.position.y + 7, card.size.x, card.size.y), Color(0, 0, 0, 0.30), 20)
    rr(card, Color(0.99, 0.95, 0.86), 20)
    rr_outline(card, Color(0.98, 0.70, 0.34), 20, 5)
    var coat: Color = COATS[task_horse]
    circ(Vector2(card.position.x + 78, card.get_center().y - 8), 46, coat)
    circ(Vector2(card.position.x + 78, card.get_center().y - 8), 46, Color(0, 0, 0, 0))
    ring(Vector2(card.position.x + 78, card.get_center().y - 8), 46, Color(0.70, 0.52, 0.34), 5.0)
    var mane: Color = MANES[task_horse]
    circ(Vector2(card.position.x + 62, card.get_center().y - 44), 18, mane)
    circ(Vector2(card.position.x + 98, card.get_center().y + 4), 18, Color(coat.r * 0.9, coat.g * 0.88, coat.b * 0.88))
    circ(Vector2(card.position.x + 88, card.get_center().y - 18), 6, Color(0.16, 0.12, 0.10))
    circ(Vector2(card.position.x + 108, card.get_center().y + 8), 4, Color(0.24, 0.17, 0.14))
    var horse_name: String = str(NAMES[task_horse])
    var action_name: String = str(ACTIONS[task_action])
    txt("TASK: %s NEEDS %s" % [horse_name, action_name], card.get_center().x + 52, card.position.y + 62, 40, Color(0.42, 0.28, 0.16), 500)
    var step_text: String = "STEP 1: TAP THE HORSE" if stage == 0 else "STEP 2: TAP THE CARE BUTTON"
    txt(step_text, card.get_center().x + 52, card.position.y + 108, 29, Color(0.72, 0.44, 0.24), 500)
    for k in range(GOAL):
        var hx: float = card.position.x + 190.0 + float(k) * 36.0
        var got: bool = k < done
        _draw_heart(Vector2(hx, card.position.y + 138), 13.0, Color(0.96, 0.45, 0.58) if got else Color(0.85, 0.78, 0.68))
    for i in range(3):
        _draw_stall(i)
    var frac: float = clampf(patience / patience_max, 0.0, 1.0)
    var bar: Rect2 = Rect2(120, H - 292, W - 240, 20)
    rr(bar, Color(0, 0, 0, 0.35), 9)
    var bar_col: Color = Color(0.55, 0.88, 0.45) if frac > 0.3 else Color(0.94, 0.42, 0.34)
    if frac > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), bar_col, 9)
    txt("PATIENCE", W * 0.5, H - 300, 24, Color(0.99, 0.90, 0.72), 300)
    for i in range(4):
        var br: Rect2 = _button_rect(i)
        var bcol: Color = ACTION_COLS[i]
        var dim: bool = stage == 0
        var fill: Color = Color(bcol.r * 0.72, bcol.g * 0.72, bcol.b * 0.72) if dim else bcol
        rr(Rect2(br.position.x, br.position.y + 6, br.size.x, br.size.y), Color(0, 0, 0, 0.30), 18)
        rr(br, fill, 18)
        rr_outline(br, Color(1, 1, 1, 0.8), 18, 4)
        circ(Vector2(br.position.x + 26, br.position.y + 26), 17, Color(1, 1, 1, 0.9))
        txt("2", br.position.x + 26, br.position.y + 35, 26, Color(0.34, 0.24, 0.16), 32)
        _draw_action_icon(i, Vector2(br.get_center().x, br.position.y + 52))
        var label: String = str(ACTIONS[i])
        txt(label, br.get_center().x, br.position.y + br.size.y - 14, 28, Color.WHITE, br.size.x - 8)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.30, 0.20, 0.13, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap the horse on the card, then its care button."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)
