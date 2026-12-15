extends "res://scripts/game_base.gd"
## Dance Choreography Memory - portrait stage memory.
## The dancer performs step/spin/jump/clap routines under
## the spotlights; memorise and dance them back.
const MOVE_NAMES: Array = ["STEP LEFT", "SPIN", "JUMP", "CLAP"]
const MOVE_SFX: Array = ["tap", "power", "jump", "pop"]
const MOVE_PITCH: Array = [0.85, 1.1, 1.25, 1.45]
const TOTAL_ROUTINES: int = 6
var routines: Array = []
var routine_idx: int = 0
var phase: String = "watch"
var play_idx: int = -1
var play_timer: float = 0.0
var input_idx: int = 0
var lives: int = 3
var replays: int = 0
var dancer_move: int = -1
var dancer_t: float = 0.0
var button_flash: Array = [0.0, 0.0, 0.0, 0.0]
var wrong_move: int = -1
var wrong_t: float = 0.0
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Dance Choreography Memory", "tagline": "Watch the routine, then dance it back move for move!", "howto": ["Watch the dancer perform the routine.", "Tap STEP, SPIN, JUMP and CLAP in the same order.", "A wrong move costs a heart and replays the routine.", "Clear all 6 routines for the standing ovation!"], "bg": Color(0.22, 0.10, 0.34), "accent": Color(0.98, 0.46, 0.66), "accent2": Color(0.52, 0.88, 0.98)}
func routine_data() -> Array:
    return [
        {"name": "Warm-Up Waltz", "moves": [0, 3, 2]}, {"name": "Twirl Time", "moves": [1, 0, 3, 1]},
        {"name": "Bounce Parade", "moves": [2, 2, 0, 3, 1]},
        {"name": "Spotlight Shuffle", "moves": [0, 1, 2, 3, 0]},
        {"name": "Encore Energy", "moves": [3, 2, 1, 0, 2, 3]},
        {"name": "Grand Finale", "moves": [1, 2, 0, 3, 1, 2, 0, 3]}
    ]
func move_color(move: int) -> Color:
    match move:
        0:
            return Color(0.42, 0.78, 0.98)
        1:
            return Color(0.78, 0.52, 0.98)
        2:
            return Color(0.52, 0.92, 0.62)
        3:
            return Color(0.98, 0.72, 0.34)
    return Color.WHITE
func interval_for_routine(idx: int) -> float:
    return maxf(0.52, 0.82 - float(idx) * 0.06)
func match_state(seq: Array, entered: Array) -> int:
    var limit: int = mini(seq.size(), entered.size())
    for i in range(limit):
        if int(seq[i]) != int(entered[i]):
            return 2
    if entered.size() >= seq.size():
        return 1
    return 0
func pose_offset(move: int, t: float) -> Vector2:
    var arc: float = sin(clampf(t, 0.0, 1.0) * PI)
    match move:
        0:
            return Vector2(-64.0 * arc, 0.0)
        1:
            return Vector2(0.0, -14.0 * arc)
        2:
            return Vector2(0.0, -86.0 * arc)
        3:
            return Vector2(0.0, -8.0 * arc)
    return Vector2.ZERO
func start_game() -> void:
    routines = routine_data()
    routine_idx = 0
    lives = 3
    replays = 0
    particles = []
    button_flash = [0.0, 0.0, 0.0, 0.0]
    wrong_move = -1
    wrong_t = 0.0
    transition_t = -1.0
    _start_routine()
    msg = "Routine 1: Warm-Up Waltz. Watch the dancer!"
    msg_t = 3.0
    _update_hud()
func _current() -> Dictionary:
    if routines.is_empty():
        return {"name": "", "moves": []}
    var d: Dictionary = routines[routine_idx]
    return d
func _moves() -> Array:
    var d: Dictionary = _current()
    var moves: Array = d["moves"]
    return moves
func _start_routine() -> void:
    replays = 0
    _begin_watch()
func _begin_watch() -> void:
    phase = "watch"
    play_idx = -1
    play_timer = 0.9
    input_idx = 0
    dancer_move = -1
    dancer_t = 0.0
    _update_hud()
func _button_rect(move: int) -> Rect2:
    var col: int = move % 2
    var row: int = move / 2
    return Rect2(48.0 + float(col) * 324.0, top_pad + 668.0 + float(row) * 128.0, 300.0, 112.0)
func _replay_rect() -> Rect2:
    return Rect2(W * 0.5 - 170.0, top_pad + 938.0, 340.0, 62.0)
func _update_hud() -> void:
    if ctx != null:
        var phase_name: String = "WATCH" if phase == "watch" else "DANCE!"
        if phase == "celebrate":
            phase_name = "BRAVO!"
        ctx.set_hud("ROUTINE %d/6   %s   LIVES %d" % [routine_idx + 1, phase_name, lives])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -90.0)), "t": 0.0, "col": col})
func _perform(move: int) -> void:
    dancer_move = move
    dancer_t = 0.0
    button_flash[move] = 1.0
    _sfx(str(MOVE_SFX[move]), float(MOVE_PITCH[move]))
    _burst(Vector2(W * 0.5, top_pad + 430.0), move_color(move), 8)
func _advance_watch() -> void:
    var moves: Array = _moves()
    play_idx += 1
    if play_idx >= moves.size():
        phase = "dance"
        dancer_move = -1
        msg = "Your turn: dance the %d moves back!" % moves.size()
        msg_t = 2.8
        _sfx("ui", 1.15)
        _update_hud()
        return
    _perform(int(moves[play_idx]))
    play_timer = interval_for_routine(routine_idx)
func _tap_move(move: int) -> void:
    var moves: Array = _moves()
    _perform(move)
    if move == int(moves[input_idx]):
        input_idx += 1
        if ctx != null:
            ctx.add_score(30)
        if input_idx >= moves.size():
            _complete_routine()
            return
        msg = "Yes! %d of %d moves danced." % [input_idx, moves.size()]
        msg_t = 1.6
        _update_hud()
        return
    lives -= 1
    wrong_move = move
    wrong_t = 0.7
    _sfx("bad", 0.8)
    if lives <= 0:
        phase = "over"
        _sfx("lose")
        msg = "The routine fell apart on stage."
        msg_t = 3.0
        if ctx != null:
            ctx.end_game(false, "OUT OF HEARTS - ROUTINE %d" % (routine_idx + 1))
        _update_hud()
        return
    msg = "Wrong move! %d heart(s) left - watch again." % lives
    msg_t = 2.8
    _begin_watch()
func _complete_routine() -> void:
    var bonus: int = maxi(90, 160 + routine_idx * 45 - replays * 30)
    phase = "celebrate"
    transition_t = 1.8
    dancer_move = 1
    dancer_t = 0.0
    _sfx("good", 1.1)
    _sfx("coin", 1.2)
    if ctx != null:
        ctx.add_score(bonus)
    _burst(Vector2(W * 0.5, top_pad + 400.0), Color(0.98, 0.46, 0.66), 30)
    msg = "Routine nailed! Bonus +%d." % bonus
    msg_t = 2.2
    _update_hud()
func _next_routine() -> void:
    transition_t = -1.0
    if routine_idx >= TOTAL_ROUTINES - 1:
        phase = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 400.0), Color(0.98, 0.86, 0.42), 44)
        if ctx != null:
            ctx.add_score(450 + lives * 100)
            ctx.end_game(true, "STANDING OVATION - ALL 6 ROUTINES!")
        _update_hud()
        return
    routine_idx += 1
    _start_routine()
    var d: Dictionary = _current()
    msg = "Routine %d: %s. Watch closely!" % [routine_idx + 1, str(d["name"])]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if wrong_t > 0.0:
        wrong_t -= delta
    if dancer_move >= 0:
        dancer_t += delta / interval_for_routine(routine_idx)
        if dancer_t > 1.15 and phase != "celebrate":
            dancer_move = -1
            dancer_t = 0.0
    for move in range(4):
        button_flash[move] = maxf(0.0, float(button_flash[move]) - delta * 2.4)
    if phase == "watch":
        play_timer -= delta
        if play_timer <= 0.0:
            _advance_watch()
    if phase == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_routine()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 440.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if phase == "dance" and _replay_rect().has_point(p):
        replays += 1
        msg = "The dancer shows the routine once more..."
        msg_t = 2.2
        _sfx("ui", 0.9)
        _begin_watch()
        return
    if phase != "dance":
        return
    for move in range(4):
        if _button_rect(move).has_point(p):
            _tap_move(move)
            return
func smoke_exercise() -> Dictionary:
    var data: Array = routine_data()
    var expected: Array = [3, 4, 5, 5, 6, 8]
    var lengths_ok: bool = data.size() == TOTAL_ROUTINES
    for i in range(data.size()):
        var d: Dictionary = data[i]
        var moves: Array = d["moves"]
        if moves.size() != int(expected[i]):
            lengths_ok = false
        for entry in moves:
            var move: int = int(entry)
            if move < 0 or move > 3:
                lengths_ok = false
    var partial: bool = match_state([1, 2, 0], [1, 2]) == 0
    var full: bool = match_state([1, 2, 0], [1, 2, 0]) == 1
    var wrong: bool = match_state([1, 2, 0], [1, 3]) == 2
    var jump_peak: Vector2 = pose_offset(2, 0.5)
    var step_peak: Vector2 = pose_offset(0, 0.5)
    var pose_ok: bool = absf(jump_peak.y + 86.0) < 0.01
    pose_ok = pose_ok and absf(step_peak.x + 64.0) < 0.01
    pose_ok = pose_ok and pose_offset(3, 0.0) == Vector2.ZERO
    var tempo_ok: bool = absf(interval_for_routine(0) - 0.82) < 0.001
    tempo_ok = tempo_ok and absf(interval_for_routine(5) - 0.52) < 0.001
    var ok: bool = lengths_ok and partial and full and wrong
    ok = ok and pose_ok and tempo_ok
    return {"ok": ok, "routines": data.size(), "jump_peak": jump_peak.y, "wrong": wrong}
func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var left: Rect2 = Rect2(40.0, y, 360.0, 86.0)
    var right: Rect2 = Rect2(420.0, y, 260.0, 86.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.35), 20)
    rr(left, Color(0.38, 0.18, 0.44, 0.97), 20)
    rr_outline(left, Color(0.98, 0.56, 0.76), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 180.0, y + 40.0, 29, Color.WHITE, 340.0)
    txt("routine %d of 6 - %d moves" % [routine_idx + 1, _moves().size()], left.position.x + 180.0, y + 71.0, 23, Color(0.94, 0.86, 1.0), 340.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.35), 20)
    rr(right, Color(0.16, 0.36, 0.48, 0.97), 20)
    rr_outline(right, Color(0.55, 0.90, 1.0), 20, 3)
    txt("HEARTS", right.position.x + 130.0, y + 34.0, 24, Color(0.86, 0.94, 1.0), 240.0)
    for i in range(3):
        var cx: float = right.position.x + 130.0 + (float(i) - 1.0) * 52.0
        var col: Color = Color(0.98, 0.42, 0.58) if i < lives else Color(1, 1, 1, 0.22)
        circ(Vector2(cx - 9.0, y + 58.0), 10.0, col)
        circ(Vector2(cx + 9.0, y + 58.0), 10.0, col)
        var tri: PackedVector2Array = PackedVector2Array([Vector2(cx - 17.0, y + 62.0), Vector2(cx + 17.0, y + 62.0), Vector2(cx, y + 82.0)])
        draw_colored_polygon(tri, col)
func _draw_stage() -> void:
    var stage: Rect2 = Rect2(40.0, top_pad + 182.0, W - 80.0, 440.0)
    rr(Rect2(stage.position.x, stage.position.y + 8.0, stage.size.x, stage.size.y), Color(0, 0, 0, 0.40), 26)
    rr(stage, Color(0.26, 0.14, 0.42), 26)
    rr_outline(stage, Color(0.98, 0.56, 0.76, 0.65), 26, 4)
    for side in range(2):
        var curtain_x: float = stage.position.x + 8.0 if side == 0 else stage.position.x + stage.size.x - 76.0
        for fold in range(4):
            var fx: float = curtain_x + float(fold) * 17.0
            var fold_col: Color = Color(0.62, 0.16, 0.30) if fold % 2 == 0 else Color(0.48, 0.12, 0.24)
            rr(Rect2(fx, stage.position.y + 10.0, 15.0, stage.size.y - 70.0), fold_col, 7)
        rr(Rect2(curtain_x - 4.0, stage.position.y + 6.0, 76.0, 30.0), Color(0.72, 0.22, 0.38), 12)
    var floor_y: float = stage.position.y + stage.size.y - 64.0
    rr(Rect2(stage.position.x + 14.0, floor_y, stage.size.x - 28.0, 50.0), Color(0.52, 0.34, 0.22), 14)
    for plank in range(7):
        var px: float = stage.position.x + 70.0 + float(plank) * 84.0
        draw_line(Vector2(px, floor_y + 6.0), Vector2(px - 18.0, floor_y + 44.0), Color(0.38, 0.24, 0.15, 0.8), 4.0)
    for i in range(3):
        var apex_x: float = 150.0 + float(i) * 210.0
        var sway: float = sin(time * 1.3 + float(i) * 2.0) * 34.0
        var beam: PackedVector2Array = PackedVector2Array([Vector2(apex_x, stage.position.y + 16.0), Vector2(W * 0.5 + sway - 105.0, floor_y + 8.0), Vector2(W * 0.5 + sway + 105.0, floor_y + 8.0)])
        draw_colored_polygon(beam, Color(1.0, 0.88, 0.52, 0.13))
        circ(Vector2(apex_x, stage.position.y + 18.0), 12.0, Color(0.98, 0.86, 0.42))
    var label: String = "WATCH THE DANCER"
    var label_col: Color = Color(0.55, 0.90, 1.0)
    if phase == "dance":
        label = "YOUR TURN - DANCE IT BACK!"
        label_col = Color(0.98, 0.86, 0.42)
    elif phase == "celebrate":
        label = "BRAVO!"
        label_col = Color(0.52, 0.94, 0.66)
    elif phase == "over":
        label = "CURTAIN CALL"
        label_col = Color(0.98, 0.62, 0.62)
    txt(label, W * 0.5, stage.position.y + 52.0, 31, label_col, W - 190.0)
    var moves: Array = _moves()
    for i in range(moves.size()):
        var cx: float = W * 0.5 + (float(i) - float(moves.size() - 1) * 0.5) * 44.0
        var done: bool = false
        if phase == "watch":
            done = i <= play_idx
        elif phase == "dance":
            done = i < input_idx
        elif phase == "celebrate":
            done = true
        var dot_col: Color = move_color(int(moves[i])) if done else Color(1, 1, 1, 0.24)
        circ(Vector2(cx, stage.position.y + 82.0), 12.0, dot_col)
        ring(Vector2(cx, stage.position.y + 82.0), 12.0, Color(1, 1, 1, 0.45), 2.5)
    _draw_dancer(floor_y)
    for i in range(8):
        var hx: float = 66.0 + float(i) * 84.0
        var bounce: float = absf(sin(time * 3.2 + float(i) * 0.9)) * 6.0
        circ(Vector2(hx, stage.position.y + stage.size.y - 16.0 - bounce), 17.0, Color(0.10, 0.07, 0.16))
func _draw_dancer(floor_y: float) -> void:
    var offset: Vector2 = Vector2.ZERO
    if dancer_move >= 0:
        offset = pose_offset(dancer_move, dancer_t)
    var idle_bob: float = sin(time * 3.0) * 4.0 if dancer_move < 0 else 0.0
    var hip: Vector2 = Vector2(W * 0.5, floor_y - 118.0) + offset + Vector2(0.0, idle_bob)
    var shadow_w: float = 86.0 + offset.y * 0.35
    circ(Vector2(W * 0.5 + offset.x, floor_y + 16.0), shadow_w * 0.5, Color(0, 0, 0, 0.30))
    var skin: Color = Color(0.98, 0.80, 0.64)
    var dress: Color = Color(0.98, 0.40, 0.62)
    var spin_flare: float = 1.0
    if dancer_move == 1:
        spin_flare = 1.0 + sin(clampf(dancer_t, 0.0, 1.0) * PI) * 0.65
    var skirt: PackedVector2Array = PackedVector2Array([hip + Vector2(-16.0, -52.0), hip + Vector2(16.0, -52.0), hip + Vector2(58.0 * spin_flare, 26.0), hip + Vector2(-58.0 * spin_flare, 26.0)])
    draw_colored_polygon(skirt, dress)
    var leg_col: Color = Color(0.30, 0.20, 0.42)
    var foot_l: Vector2 = hip + Vector2(-30.0, 112.0)
    var foot_r: Vector2 = hip + Vector2(30.0, 112.0)
    if dancer_move == 0:
        foot_l = hip + Vector2(-78.0, 108.0)
        foot_r = hip + Vector2(18.0, 112.0)
    elif dancer_move == 2:
        foot_l = hip + Vector2(-42.0, 74.0)
        foot_r = hip + Vector2(42.0, 74.0)
    elif dancer_move == 1:
        foot_l = hip + Vector2(-14.0, 112.0)
        foot_r = hip + Vector2(52.0, 84.0)
    draw_line(hip + Vector2(-12.0, 18.0), foot_l, leg_col, 15.0)
    draw_line(hip + Vector2(12.0, 18.0), foot_r, leg_col, 15.0)
    circ(foot_l, 12.0, Color(0.98, 0.86, 0.42))
    circ(foot_r, 12.0, Color(0.98, 0.86, 0.42))
    var chest: Vector2 = hip + Vector2(0.0, -58.0)
    draw_line(hip, chest, dress.darkened(0.12), 30.0)
    var hand_l: Vector2 = chest + Vector2(-66.0, 26.0)
    var hand_r: Vector2 = chest + Vector2(66.0, 26.0)
    if dancer_move == 1 or dancer_move == 2:
        hand_l = chest + Vector2(-58.0, -72.0)
        hand_r = chest + Vector2(58.0, -72.0)
    elif dancer_move == 3:
        var clap_gap: float = 8.0 + absf(sin(dancer_t * PI * 3.0)) * 26.0
        hand_l = chest + Vector2(-clap_gap, -18.0)
        hand_r = chest + Vector2(clap_gap, -18.0)
    elif dancer_move == 0:
        hand_l = chest + Vector2(-76.0, -34.0)
        hand_r = chest + Vector2(52.0, 34.0)
    draw_line(chest, hand_l, skin, 13.0)
    draw_line(chest, hand_r, skin, 13.0)
    circ(hand_l, 11.0, skin)
    circ(hand_r, 11.0, skin)
    if dancer_move == 3:
        ring(chest + Vector2(0.0, -18.0), 30.0 + dancer_t * 22.0, Color(0.98, 0.86, 0.42, 0.75), 4.0)
    var head: Vector2 = chest + Vector2(0.0, -46.0)
    circ(head, 30.0, skin)
    circ(head + Vector2(0.0, -24.0), 17.0, Color(0.24, 0.14, 0.12))
    circ(head + Vector2(-24.0, -8.0), 13.0, Color(0.24, 0.14, 0.12))
    circ(head + Vector2(24.0, -8.0), 13.0, Color(0.24, 0.14, 0.12))
    circ(head + Vector2(-10.0, 2.0), 4.0, Color(0.16, 0.12, 0.14))
    circ(head + Vector2(10.0, 2.0), 4.0, Color(0.16, 0.12, 0.14))
    draw_arc(head + Vector2(0.0, 8.0), 11.0, 0.25, PI - 0.25, 20, Color(0.62, 0.30, 0.30), 4.0, true)
    star(head + Vector2(26.0, -30.0), 11.0, Color(0.98, 0.86, 0.42))
    if dancer_move >= 0:
        var mc: Color = move_color(dancer_move)
        txt(str(MOVE_NAMES[dancer_move]) + "!", 205.0, floor_y - 196.0, 30, mc, 210.0)
func _draw_move_icon(move: int, center: Vector2, col: Color) -> void:
    if move == 0:
        draw_line(center + Vector2(30.0, 0.0), center + Vector2(-26.0, 0.0), col, 10.0)
        var tri: PackedVector2Array = PackedVector2Array([center + Vector2(-44.0, 0.0), center + Vector2(-18.0, -18.0), center + Vector2(-18.0, 18.0)])
        draw_colored_polygon(tri, col)
    elif move == 1:
        draw_arc(center, 27.0, -0.4, PI * 1.45, 36, col, 9.0, true)
        var tip: Vector2 = center + Vector2(cos(PI * 1.45 - 0.4), sin(PI * 1.45 - 0.4)) * 27.0
        var tri2: PackedVector2Array = PackedVector2Array([tip + Vector2(16.0, 4.0), tip + Vector2(-8.0, -14.0), tip + Vector2(-10.0, 14.0)])
        draw_colored_polygon(tri2, col)
    elif move == 2:
        draw_line(center + Vector2(0.0, 32.0), center + Vector2(0.0, -24.0), col, 10.0)
        var tri3: PackedVector2Array = PackedVector2Array([center + Vector2(0.0, -44.0), center + Vector2(-19.0, -16.0), center + Vector2(19.0, -16.0)])
        draw_colored_polygon(tri3, col)
        draw_line(center + Vector2(-30.0, 38.0), center + Vector2(30.0, 38.0), col, 7.0)
    else:
        circ(center + Vector2(-17.0, 0.0), 17.0, col)
        circ(center + Vector2(17.0, 0.0), 17.0, col.lightened(0.25))
        for i in range(3):
            var ang: float = -0.7 + float(i) * 0.7
            draw_line(center + Vector2(0.0, -30.0), center + Vector2(sin(ang) * 38.0, -30.0 - cos(ang) * 16.0), col, 6.0)
func _draw_buttons() -> void:
    for move in range(4):
        var r: Rect2 = _button_rect(move)
        var col: Color = move_color(move)
        var f: float = float(button_flash[move])
        var lift: float = f * 5.0
        var body: Rect2 = Rect2(r.position.x, r.position.y - lift, r.size.x, r.size.y)
        rr(Rect2(r.position.x, r.position.y + 7.0, r.size.x, r.size.y), Color(0, 0, 0, 0.40), 24)
        rr(body, col.darkened(0.38 - f * 0.25), 24)
        rr_outline(body, Color(1, 1, 1, 0.40 + f * 0.55), 24, 4)
        _draw_move_icon(move, Vector2(body.position.x + 62.0, body.position.y + 56.0), Color.WHITE)
        txt(str(MOVE_NAMES[move]), body.position.x + 188.0, body.position.y + 68.0, 31, Color.WHITE, 205.0)
        if wrong_move == move and wrong_t > 0.0:
            rr_outline(body, Color(0.98, 0.25, 0.25), 24, 7)
    var rr2: Rect2 = _replay_rect()
    var active: bool = phase == "dance"
    var replay_col: Color = Color(0.24, 0.56, 0.66) if active else Color(0.32, 0.30, 0.44)
    rr(Rect2(rr2.position.x, rr2.position.y + 5.0, rr2.size.x, rr2.size.y), Color(0, 0, 0, 0.40), 20)
    rr(rr2, replay_col, 20)
    rr_outline(rr2, Color(1, 1, 1, 0.60 if active else 0.25), 20, 3)
    txt("SHOW ME AGAIN", rr2.position.x + rr2.size.x * 0.5, rr2.position.y + 41.0, 28, Color.WHITE, rr2.size.x - 24.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.36, 0.16, 0.50), Color(0.14, 0.07, 0.26))
    for i in range(9):
        var bx: float = 44.0 + float(i) * 79.0
        var glow: float = 0.55 + 0.45 * sin(time * 4.0 + float(i) * 1.3)
        circ(Vector2(bx, top_pad - 30.0), 7.0, Color(0.98, 0.72, 0.42, glow))
    txt("DANCE MEMORY", W * 0.5, top_pad + 48.0, 44, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_stage()
    _draw_buttons()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.18, 0.10, 0.32, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.56, 0.76, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Step, spin, jump, clap - in the dancer's order."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)
