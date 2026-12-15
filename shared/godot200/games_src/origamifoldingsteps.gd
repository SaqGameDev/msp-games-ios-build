extends "res://scripts/game_base.gd"
## Origami Folding Steps - portrait paper folding.
## Three models in order: a paper boat, a jumping frog and
## a paper crane. Each step shows a folding clue over the
## sheet; tap the one fold choice that matches the clue.
## Correct folds crease the paper further toward the final
## model. Six wrong folds crumple the sheet for good.

const MAX_MISTAKES: int = 6

var models: Array = []
var model_idx: int = 0
var step_idx: int = 0
var mistakes: int = 0
var streak: int = 0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Origami Folding Steps", "tagline": "Fold boat, frog and crane - one crease at a time!", "howto": ["Read the folding clue above the paper.", "Tap the fold choice that matches the clue.", "Finish the boat, then the frog, then the crane.", "Six wrong folds crumple your sheet!"], "bg": Color(0.93, 0.88, 0.78), "accent": Color(0.85, 0.32, 0.28), "accent2": Color(0.20, 0.50, 0.55)}

func _model_data() -> Array:
    return [
        {"name": "Paper Boat", "color": Color(0.30, 0.62, 0.90), "steps": [
            ["Fold the sheet in half, top edge down to bottom.", "Top edge DOWN", "Left edge RIGHT", "Flip sheet OVER", 0],
            ["Bring the top corners in to the center line.", "Corners to CENTER", "Corners UP", "Roll into a TUBE", 5],
            ["Fold the bottom flap up over the triangle.", "Bottom flap UP", "Bottom flap DOWN", "Tear the flap OFF", 1],
            ["Open the pocket and squash it into a diamond.", "Squash to DIAMOND", "Squash to CIRCLE", "Fold in QUARTERS", 5],
            ["Pull the two points apart to raise the sail.", "Pull points APART", "Push points TOGETHER", "Fold sail FLAT", 3]
        ]},
        {"name": "Jumping Frog", "color": Color(0.35, 0.75, 0.40), "steps": [
            ["Fold both long edges in to the center line.", "Edges to CENTER", "Edges OUTWARD", "Fold corner to corner", 5],
            ["Fold the top corners down to make a point.", "Top corners DOWN", "Top corners UP", "Cut the corners OFF", 0],
            ["Fold the point down, then fold it back up.", "Point DOWN then UP", "Point LEFT then RIGHT", "Roll the point UP", 0],
            ["Fold the bottom half up behind the body.", "Bottom half UP", "Bottom half DOWN", "Flip whole frog OVER", 1],
            ["Fold the two legs out at an angle.", "Legs angle OUT", "Legs fold UNDER", "Legs fold TOGETHER", 3],
            ["Press the back fold flat so it can spring.", "Press spring FLAT", "Unfold everything", "Fold head UNDER", 0]
        ]},
        {"name": "Paper Crane", "color": Color(0.95, 0.55, 0.65), "steps": [
            ["Fold corner to corner, then unfold the crease.", "Diagonal crease", "Fold in THIRDS", "Roll into a CONE", 5],
            ["Collapse the sheet into a small square base.", "Square BASE", "Round BASE", "Long STRIP", 5],
            ["Fold the side points in to the center line.", "Points to CENTER", "Points OUTWARD", "Points DOWNWARD", 5],
            ["Fold the top point down, then unfold it.", "Top point DOWN", "Top point UP", "Side points UP", 0],
            ["Lift the bottom point up into a long neck.", "Lift neck UP", "Push neck DOWN", "Fold neck SIDEWAYS", 1],
            ["Fold the two side flaps down as wings.", "Wings fold DOWN", "Wings fold UP", "Wings fold INWARD", 0],
            ["Pull the wings apart to puff up the body.", "Pull wings APART", "Press body FLAT", "Fold tail UNDER", 3]
        ]}
    ]

func start_game() -> void:
    models = _model_data()
    model_idx = 0
    mistakes = 0
    streak = 0
    state = "play"
    transition_t = -1.0
    particles = []
    shake_t = 0.0
    _start_model()
    msg = "Model 1: Paper Boat. Follow each fold clue!"
    msg_t = 3.6
    _update_hud()

func _current_model() -> Dictionary:
    if models.is_empty():
        return {"name": "", "color": Color.WHITE, "steps": []}
    var d: Dictionary = models[model_idx]
    return d

func _steps() -> Array:
    var d: Dictionary = _current_model()
    var a: Array = d["steps"]
    return a

func _current_step() -> Array:
    var steps: Array = _steps()
    if steps.is_empty() or step_idx >= steps.size():
        return ["", "", "", "", 0]
    var s: Array = steps[step_idx]
    return s

func rotation_for(m_idx: int, s_idx: int) -> int:
    return (m_idx + s_idx) % 3

func correct_index(m_idx: int, s_idx: int) -> int:
    return rotation_for(m_idx, s_idx)

func choice_order(step: Array, rot: int) -> Array:
    var correct: String = str(step[1])
    var wrong_a: String = str(step[2])
    var wrong_b: String = str(step[3])
    var out: Array = [wrong_a, wrong_b, wrong_a]
    out[rot % 3] = correct
    var placed: int = 0
    for i in range(3):
        if i == rot % 3:
            continue
        if placed == 0:
            out[i] = wrong_a
        else:
            out[i] = wrong_b
        placed += 1
    return out

func is_correct_choice(choice: int, m_idx: int, s_idx: int) -> bool:
    return choice == correct_index(m_idx, s_idx)

func total_steps(data: Array) -> int:
    var total: int = 0
    for entry in data:
        var d: Dictionary = entry
        var steps: Array = d["steps"]
        total += steps.size()
    return total

func fold_progress(s_idx: int, count: int) -> float:
    if count <= 0:
        return 0.0
    return clampf(float(s_idx) / float(count), 0.0, 1.0)

func _start_model() -> void:
    step_idx = 0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("MODEL %d/3   FOLD %d/%d   CRUMPLES %d/%d" % [model_idx + 1, mini(step_idx + 1, _steps().size()), _steps().size(), mistakes, MAX_MISTAKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-260.0, -60.0)), "t": 0.0, "col": col})

func _choice_rect(i: int) -> Rect2:
    return Rect2(60.0, top_pad + 700.0 + float(i) * 90.0, W - 120.0, 76.0)

func _pick(choice: int) -> void:
    if is_correct_choice(choice, model_idx, step_idx):
        streak += 1
        var points: int = 80 + mini(streak, 8) * 10
        _sfx("pop", 0.95 + float(step_idx) * 0.06)
        _burst(Vector2(W * 0.5, top_pad + 400.0), Color(0.98, 0.85, 0.40), 12)
        if ctx != null:
            ctx.add_score(points)
        step_idx += 1
        if step_idx >= _steps().size():
            _finish_model()
            return
        msg = "Crisp crease! +%d. Next fold..." % points
        msg_t = 2.2
    else:
        mistakes += 1
        streak = 0
        shake_t = 0.45
        _sfx("bad", 0.85)
        if mistakes >= MAX_MISTAKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE SHEET IS CRUMPLED!")
            _update_hud()
            return
        msg = "Wrong fold! The paper crumples a little. %d left." % (MAX_MISTAKES - mistakes)
        msg_t = 2.6
    _update_hud()

func _finish_model() -> void:
    var d: Dictionary = _current_model()
    var col: Color = d["color"]
    state = "celebrate"
    transition_t = 2.2
    _sfx("good", 1.1)
    _sfx("coin", 1.15)
    _burst(Vector2(W * 0.5, top_pad + 400.0), col, 34)
    if ctx != null:
        ctx.add_score(300)
    msg = "%s complete! Beautiful folding. +300" % str(d["name"])
    msg_t = 2.4
    _update_hud()

func _next_model() -> void:
    transition_t = -1.0
    if model_idx >= models.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.98, 0.85, 0.40), 44)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "ORIGAMI MASTER - BOAT, FROG, CRANE!")
        _update_hud()
        return
    model_idx += 1
    state = "play"
    _start_model()
    var d: Dictionary = _current_model()
    msg = "Model %d: %s. Fresh sheet, first clue!" % [model_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_model()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(3):
            if _choice_rect(i).has_point(p):
                _pick(i)
                return

func smoke_exercise() -> Dictionary:
    var data: Array = _model_data()
    var counts: Array = [5, 6, 7]
    var counts_ok: bool = data.size() == 3 and total_steps(data) == 18
    var placement_ok: bool = true
    for m in range(data.size()):
        var d: Dictionary = data[m]
        var steps: Array = d["steps"]
        if steps.size() != int(counts[m]):
            counts_ok = false
        for s in range(steps.size()):
            var step: Array = steps[s]
            var order: Array = choice_order(step, rotation_for(m, s))
            var at: int = correct_index(m, s)
            if str(order[at]) != str(step[1]):
                placement_ok = false
            var seen: int = 0
            for label in order:
                if str(label) == str(step[1]):
                    seen += 1
            if seen != 1:
                placement_ok = false
    var rot_ok: bool = correct_index(0, 0) == 0 and correct_index(0, 1) == 1
    rot_ok = rot_ok and correct_index(0, 2) == 2 and correct_index(1, 2) == 0
    rot_ok = rot_ok and correct_index(2, 6) == 2
    var judge_ok: bool = is_correct_choice(1, 0, 1) and not is_correct_choice(0, 0, 1)
    var prog_ok: bool = fold_progress(0, 5) == 0.0 and fold_progress(5, 5) == 1.0
    var ok: bool = counts_ok and placement_ok and rot_ok and judge_ok and prog_ok
    return {"ok": ok, "models": data.size(), "total_steps": total_steps(data), "placement": placement_ok}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current_model()
    var left: Rect2 = Rect2(40.0, y, 340.0, 88.0)
    var right: Rect2 = Rect2(400.0, y, 280.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.20), 20)
    rr(left, Color(0.55, 0.25, 0.22, 0.97), 20)
    rr_outline(left, Color(1.0, 0.90, 0.70), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 170.0, y + 40.0, 31, Color.WHITE, 320.0)
    txt("MODEL %d OF 3" % (model_idx + 1), left.position.x + 170.0, y + 72.0, 23, Color(1.0, 0.90, 0.72), 320.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.20), 20)
    rr(right, Color(0.20, 0.45, 0.48, 0.97), 20)
    rr_outline(right, Color(0.75, 0.94, 0.92), 20, 3)
    txt("FOLD %d / %d" % [mini(step_idx + 1, _steps().size()), _steps().size()], right.position.x + 140.0, y + 40.0, 30, Color.WHITE, 260.0)
    for i in range(MAX_MISTAKES):
        var cx: float = right.position.x + 140.0 + (float(i) - 2.5) * 34.0
        var col: Color = Color(1, 1, 1, 0.30) if i < mistakes else Color(0.98, 0.85, 0.42)
        circ(Vector2(cx, y + 66.0), 10.0, col)

func _draw_arrow(center: Vector2, kind: int, col: Color) -> void:
    var dir: Vector2 = Vector2(0, 1)
    if kind == 1:
        dir = Vector2(0, -1)
    elif kind == 2:
        dir = Vector2(-1, 0)
    elif kind == 3:
        dir = Vector2(1, 0)
    if kind == 4:
        ring(center, 26.0, col, 6.0)
        return
    if kind == 5:
        _draw_arrow(center + Vector2(-34.0, 0.0), 3, col)
        _draw_arrow(center + Vector2(34.0, 0.0), 2, col)
        return
    var side: Vector2 = Vector2(-dir.y, dir.x)
    draw_line(center - dir * 30.0, center + dir * 18.0, col, 8.0)
    var tri: PackedVector2Array = PackedVector2Array([center + dir * 38.0, center + dir * 10.0 + side * 17.0, center + dir * 10.0 - side * 17.0])
    draw_colored_polygon(tri, col)

func _draw_model_art(center: Vector2, col: Color) -> void:
    var dark: Color = col.darkened(0.25)
    var light: Color = col.lightened(0.30)
    if model_idx == 0:
        var hull: PackedVector2Array = PackedVector2Array([center + Vector2(-170, 60), center + Vector2(170, 60), center + Vector2(105, 125), center + Vector2(-105, 125)])
        draw_colored_polygon(hull, dark)
        var sail: PackedVector2Array = PackedVector2Array([center + Vector2(0, -150), center + Vector2(0, 55), center + Vector2(105, 55)])
        draw_colored_polygon(sail, light)
        var sail2: PackedVector2Array = PackedVector2Array([center + Vector2(0, -150), center + Vector2(0, 55), center + Vector2(-85, 55)])
        draw_colored_polygon(sail2, col)
        for i in range(4):
            var wx: float = center.x - 150.0 + float(i) * 95.0
            draw_arc(Vector2(wx, center.y + 152.0), 34.0, PI, TAU, 20, Color(0.30, 0.62, 0.90, 0.8), 6.0, true)
    elif model_idx == 1:
        circ(center + Vector2(0, 30), 105.0, col)
        circ(center + Vector2(-62, -62), 42.0, col)
        circ(center + Vector2(62, -62), 42.0, col)
        circ(center + Vector2(-62, -66), 24.0, Color.WHITE)
        circ(center + Vector2(62, -66), 24.0, Color.WHITE)
        circ(center + Vector2(-62, -66), 11.0, Color(0.12, 0.14, 0.12))
        circ(center + Vector2(62, -66), 11.0, Color(0.12, 0.14, 0.12))
        draw_arc(center + Vector2(0, 18), 58.0, 0.25, PI - 0.25, 24, dark, 7.0, true)
        circ(center + Vector2(0, 82), 52.0, light)
        var leg_l: PackedVector2Array = PackedVector2Array([center + Vector2(-85, 95), center + Vector2(-185, 150), center + Vector2(-95, 150)])
        var leg_r: PackedVector2Array = PackedVector2Array([center + Vector2(85, 95), center + Vector2(185, 150), center + Vector2(95, 150)])
        draw_colored_polygon(leg_l, dark)
        draw_colored_polygon(leg_r, dark)
    else:
        var wing_l: PackedVector2Array = PackedVector2Array([center + Vector2(0, 20), center + Vector2(-200, -95), center + Vector2(-60, 70)])
        var wing_r: PackedVector2Array = PackedVector2Array([center + Vector2(0, 20), center + Vector2(200, -95), center + Vector2(60, 70)])
        draw_colored_polygon(wing_l, light)
        draw_colored_polygon(wing_r, col)
        var body: PackedVector2Array = PackedVector2Array([center + Vector2(-42, 95), center + Vector2(0, -30), center + Vector2(42, 95), center + Vector2(0, 130)])
        draw_colored_polygon(body, dark)
        draw_line(center + Vector2(18, -18), center + Vector2(105, -125), dark, 17.0)
        circ(center + Vector2(112, -132), 21.0, col)
        var beak: PackedVector2Array = PackedVector2Array([center + Vector2(126, -140), center + Vector2(178, -122), center + Vector2(124, -116)])
        draw_colored_polygon(beak, Color(0.98, 0.75, 0.30))
        var tail: PackedVector2Array = PackedVector2Array([center + Vector2(-16, 30), center + Vector2(-125, 118), center + Vector2(-30, 105)])
        draw_colored_polygon(tail, light)

func _draw_paper() -> void:
    var panel: Rect2 = Rect2(46.0, top_pad + 182.0, W - 92.0, 408.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.20), 26)
    rr(panel, Color(0.72, 0.56, 0.40), 26)
    rr(Rect2(panel.position.x + 14.0, panel.position.y + 14.0, panel.size.x - 28.0, panel.size.y - 28.0), Color(0.98, 0.94, 0.84), 20)
    var d: Dictionary = _current_model()
    var col: Color = d["color"]
    var center: Vector2 = Vector2(W * 0.5, panel.position.y + 204.0)
    if shake_t > 0.0:
        center.x += sin(time * 70.0) * 7.0 * shake_t
    if state == "celebrate" or state == "over":
        var bob: float = sin(time * 3.2) * 7.0
        _draw_model_art(center + Vector2(0, bob), col)
        return
    var prog: float = fold_progress(step_idx, _steps().size())
    var half: float = lerpf(158.0, 108.0, prog)
    var sheet: Rect2 = Rect2(center.x - half, center.y - half, half * 2.0, half * 2.0)
    rr(Rect2(sheet.position.x + 6.0, sheet.position.y + 9.0, sheet.size.x, sheet.size.y), Color(0, 0, 0, 0.18), 8)
    rr(sheet, Color(1.0, 0.99, 0.95), 8)
    rr_outline(sheet, col.darkened(0.15), 8, 4)
    var fold_in: float = prog * half * 1.15
    var corners: Array = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
    for i in range(4):
        var sgn: Vector2 = corners[i]
        var corner: Vector2 = center + sgn * half
        var tri: PackedVector2Array = PackedVector2Array([corner, corner + Vector2(-sgn.x * fold_in, 0), corner + Vector2(0, -sgn.y * fold_in)])
        draw_colored_polygon(tri, Color(col.r, col.g, col.b, 0.55))
    draw_line(Vector2(center.x, sheet.position.y + 10.0), Vector2(center.x, sheet.position.y + sheet.size.y - 10.0), Color(0.65, 0.58, 0.48, 0.65), 3.0)
    draw_line(Vector2(sheet.position.x + 10.0, center.y), Vector2(sheet.position.x + sheet.size.x - 10.0, center.y), Color(0.65, 0.58, 0.48, 0.65), 3.0)
    draw_line(sheet.position + Vector2(10, 10), sheet.position + sheet.size - Vector2(10, 10), Color(0.65, 0.58, 0.48, 0.40), 3.0)
    draw_line(sheet.position + Vector2(sheet.size.x - 10.0, 10.0), sheet.position + Vector2(10.0, sheet.size.y - 10.0), Color(0.65, 0.58, 0.48, 0.40), 3.0)
    var step: Array = _current_step()
    var kind: int = int(step[4])
    var pulse: float = 1.0 + sin(time * 5.0) * 0.08
    circ(center, 58.0 * pulse, Color(0.85, 0.32, 0.28, 0.16))
    _draw_arrow(center, kind, Color(0.85, 0.32, 0.28))

func _draw_clue_and_choices() -> void:
    var clue_rect: Rect2 = Rect2(46.0, top_pad + 606.0, W - 92.0, 78.0)
    rr(clue_rect, Color(0.30, 0.24, 0.20, 0.97), 18)
    rr_outline(clue_rect, Color(0.98, 0.85, 0.42, 0.75), 18, 3)
    var step: Array = _current_step()
    var clue: String = str(step[0])
    if state != "play":
        clue = "Look at that finished model!"
    txt(clue, W * 0.5, clue_rect.position.y + 50.0, 27, Color.WHITE, W - 130.0)
    var order: Array = choice_order(step, rotation_for(model_idx, step_idx))
    var cols: Array = [Color(0.30, 0.62, 0.90), Color(0.35, 0.72, 0.45), Color(0.92, 0.55, 0.30)]
    for i in range(3):
        var rect: Rect2 = _choice_rect(i)
        var col: Color = cols[i]
        if state != "play":
            col = col.darkened(0.35)
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.28), 18)
        rr(rect, col, 18)
        rr_outline(rect, Color(1, 1, 1, 0.70), 18, 3)
        circ(Vector2(rect.position.x + 46.0, rect.position.y + 38.0), 24.0, Color(1, 1, 1, 0.92))
        txt(str(i + 1), rect.position.x + 46.0, rect.position.y + 49.0, 30, col.darkened(0.25), 48.0)
        txt(str(order[i]), rect.position.x + rect.size.x * 0.5 + 26.0, rect.position.y + 50.0, 31, Color.WHITE, rect.size.x - 130.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.96, 0.91, 0.80), Color(0.86, 0.74, 0.58))
    for i in range(7):
        var px: float = 52.0 + float(i) * 104.0
        var sway: float = sin(time * 1.8 + float(i) * 1.3) * 4.0
        var tri: PackedVector2Array = PackedVector2Array([Vector2(px + sway, top_pad - 58.0), Vector2(px - 15.0 + sway, top_pad - 26.0), Vector2(px + 15.0 + sway, top_pad - 26.0)])
        draw_colored_polygon(tri, Color(0.85, 0.32, 0.28, 0.65))
    txt("ORIGAMI FOLDING STEPS", W * 0.5, top_pad + 48.0, 39, Color(0.36, 0.24, 0.18), W - 60.0)
    _draw_cards()
    _draw_paper()
    _draw_clue_and_choices()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < model_idx or state == "over"
        var col: Color = Color(0.85, 0.32, 0.28) if done else Color(0.55, 0.46, 0.38, 0.45)
        if i == model_idx and state != "over":
            col = Color(0.20, 0.50, 0.55)
        star(Vector2(cx, H - 140.0), 15.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.30, 0.24, 0.20, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.85, 0.42, 0.70), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Match the clue to the right fold."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
