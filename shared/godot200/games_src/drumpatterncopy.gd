extends "res://scripts/game_base.gd"
## Drum Pattern Copy - portrait memory drumming.
## The kit plays a pattern on four pads - kick, snare,
## hi-hat and tom - flashing each drum as it sounds.
## Listen, then tap the pads back in the same order.
## Eight rounds grow from three hits to seven; a wrong
## pad costs a heart and the pattern plays again.

const PAD_NAMES: Array = ["KICK", "SNARE", "HI-HAT", "TOM"]
const PAD_SFX: Array = ["hit", "pop", "tap", "hit"]
const PAD_PITCH: Array = [0.52, 1.05, 1.85, 0.82]
const TOTAL_ROUNDS: int = 8

var rounds: Array = []
var round_idx: int = 0
var phase: String = "listen"
var play_idx: int = -1
var play_timer: float = 0.0
var input_idx: int = 0
var lives: int = 3
var replays: int = 0
var flash: Array = [0.0, 0.0, 0.0, 0.0]
var wrong_pad: int = -1
var wrong_t: float = 0.0
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Drum Pattern Copy", "tagline": "Hear the groove, then play it back pad for pad!", "howto": ["Watch and listen as the kit plays a pattern.", "When it stops, tap the pads in the same order.", "A wrong pad costs a heart and replays the pattern.", "Clear all 8 rounds to headline the show!"], "bg": Color(0.16, 0.08, 0.24), "accent": Color(0.98, 0.55, 0.24), "accent2": Color(0.42, 0.88, 0.98)}

func pattern_data() -> Array:
    return [
        [0, 1, 0],
        [0, 2, 1, 2],
        [3, 0, 1, 1],
        [0, 2, 2, 1, 3],
        [1, 0, 3, 2, 1],
        [0, 0, 2, 1, 3, 2],
        [3, 2, 0, 1, 1, 2],
        [0, 2, 3, 1, 0, 2, 1]
    ]

func pad_color(pad: int) -> Color:
    match pad:
        0:
            return Color(0.92, 0.32, 0.34)
        1:
            return Color(0.98, 0.66, 0.26)
        2:
            return Color(0.98, 0.86, 0.34)
        3:
            return Color(0.38, 0.78, 0.92)
    return Color.WHITE

func interval_for_round(idx: int) -> float:
    return maxf(0.38, 0.66 - float(idx) * 0.035)

func match_state(seq: Array, entered: Array) -> int:
    var limit: int = mini(seq.size(), entered.size())
    for i in range(limit):
        if int(seq[i]) != int(entered[i]):
            return 2
    if entered.size() >= seq.size():
        return 1
    return 0

func expected_pad(seq: Array, pos: int) -> int:
    if pos < 0 or pos >= seq.size():
        return -1
    return int(seq[pos])

func start_game() -> void:
    rounds = pattern_data()
    round_idx = 0
    lives = 3
    replays = 0
    particles = []
    flash = [0.0, 0.0, 0.0, 0.0]
    wrong_pad = -1
    wrong_t = 0.0
    transition_t = -1.0
    _start_round()
    msg = "Round 1: listen to the kit..."
    msg_t = 2.6
    _update_hud()

func _seq() -> Array:
    if rounds.is_empty():
        return []
    var seq: Array = rounds[round_idx]
    return seq

func _start_round() -> void:
    input_idx = 0
    replays = 0
    _begin_listen()

func _begin_listen() -> void:
    phase = "listen"
    play_idx = -1
    play_timer = 0.85
    input_idx = 0
    _update_hud()

func _pad_rect(pad: int) -> Rect2:
    var col: int = pad % 2
    var row: int = pad / 2
    return Rect2(60.0 + float(col) * 320.0, top_pad + 262.0 + float(row) * 272.0, 280.0, 242.0)

func _pad_center(pad: int) -> Vector2:
    var r: Rect2 = _pad_rect(pad)
    return Vector2(r.position.x + r.size.x * 0.5, r.position.y + 104.0)

func _replay_rect() -> Rect2:
    return Rect2(W * 0.5 - 170.0, top_pad + 832.0, 340.0, 66.0)

func _update_hud() -> void:
    if ctx != null:
        var phase_name: String = "LISTEN" if phase == "listen" else "YOUR TURN"
        if phase == "celebrate":
            phase_name = "GROOVE!"
        ctx.set_hud("ROUND %d/8   %s   LIVES %d" % [round_idx + 1, phase_name, lives])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -80.0)), "t": 0.0, "col": col})

func _sound_pad(pad: int) -> void:
    flash[pad] = 1.0
    _sfx(str(PAD_SFX[pad]), float(PAD_PITCH[pad]))
    _burst(_pad_center(pad), pad_color(pad), 7)

func _advance_playback() -> void:
    var seq: Array = _seq()
    play_idx += 1
    if play_idx >= seq.size():
        phase = "repeat"
        msg = "Your turn: tap the %d pads back in order!" % seq.size()
        msg_t = 2.8
        _sfx("ui", 1.15)
        _update_hud()
        return
    _sound_pad(int(seq[play_idx]))
    play_timer = interval_for_round(round_idx)

func _tap_pad(pad: int) -> void:
    var seq: Array = _seq()
    _sound_pad(pad)
    if pad == expected_pad(seq, input_idx):
        input_idx += 1
        if ctx != null:
            ctx.add_score(25)
        if input_idx >= seq.size():
            _complete_round()
            return
        msg = "Yes! %d of %d hits copied." % [input_idx, seq.size()]
        msg_t = 1.6
        _update_hud()
        return
    lives -= 1
    wrong_pad = pad
    wrong_t = 0.7
    _sfx("bad", 0.8)
    if lives <= 0:
        phase = "over"
        _sfx("lose")
        msg = "The groove fell apart in round %d." % (round_idx + 1)
        msg_t = 3.0
        if ctx != null:
            ctx.end_game(false, "OUT OF HEARTS - ROUND %d" % (round_idx + 1))
        _update_hud()
        return
    msg = "Wrong pad! %d heart(s) left - listen again." % lives
    msg_t = 2.8
    _begin_listen()

func _complete_round() -> void:
    var bonus: int = maxi(80, 140 + round_idx * 30 - replays * 25)
    phase = "celebrate"
    transition_t = 1.7
    _sfx("good", 1.1)
    _sfx("coin", 1.2)
    if ctx != null:
        ctx.add_score(bonus)
    for pad in range(4):
        _burst(_pad_center(pad), pad_color(pad), 10)
    msg = "Pattern copied! Round bonus +%d." % bonus
    msg_t = 2.2
    _update_hud()

func _next_round() -> void:
    transition_t = -1.0
    if round_idx >= TOTAL_ROUNDS - 1:
        phase = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.98, 0.86, 0.34), 44)
        if ctx != null:
            ctx.add_score(400 + lives * 100)
            ctx.end_game(true, "HEADLINER - ALL 8 GROOVES COPIED!")
        _update_hud()
        return
    round_idx += 1
    _start_round()
    msg = "Round %d: %d hits. Listen closely..." % [round_idx + 1, _seq().size()]
    msg_t = 2.6
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if wrong_t > 0.0:
        wrong_t -= delta
    for pad in range(4):
        flash[pad] = maxf(0.0, float(flash[pad]) - delta * 2.6)
    if phase == "listen":
        play_timer -= delta
        if play_timer <= 0.0:
            _advance_playback()
    if phase == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_round()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 460.0 * delta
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
    if phase == "repeat" and _replay_rect().has_point(p):
        replays += 1
        msg = "Replaying the pattern - ears open!"
        msg_t = 2.0
        _sfx("ui", 0.9)
        _begin_listen()
        return
    if phase != "repeat":
        return
    for pad in range(4):
        if _pad_rect(pad).has_point(p):
            _tap_pad(pad)
            return

func smoke_exercise() -> Dictionary:
    var data: Array = pattern_data()
    var expected: Array = [3, 4, 4, 5, 5, 6, 6, 7]
    var lengths_ok: bool = data.size() == TOTAL_ROUNDS
    for i in range(data.size()):
        var seq: Array = data[i]
        if seq.size() != int(expected[i]):
            lengths_ok = false
        for entry in seq:
            var pad: int = int(entry)
            if pad < 0 or pad > 3:
                lengths_ok = false
    var partial: bool = match_state([0, 1, 2], [0, 1]) == 0
    var full: bool = match_state([0, 1, 2], [0, 1, 2]) == 1
    var wrong: bool = match_state([0, 1, 2], [0, 2]) == 2
    var empty_ok: bool = match_state([3, 3], []) == 0
    var tempo_ok: bool = absf(interval_for_round(0) - 0.66) < 0.001
    tempo_ok = tempo_ok and absf(interval_for_round(7) - 0.415) < 0.001
    var next_ok: bool = expected_pad([2, 0, 1], 1) == 0 and expected_pad([2], 4) == -1
    var ok: bool = lengths_ok and partial and full and wrong
    ok = ok and empty_ok and tempo_ok and next_ok
    return {"ok": ok, "rounds": data.size(), "partial": partial, "full": full, "wrong": wrong}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var left: Rect2 = Rect2(40.0, y, 330.0, 86.0)
    var right: Rect2 = Rect2(390.0, y, 290.0, 86.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.35), 20)
    rr(left, Color(0.30, 0.16, 0.42, 0.97), 20)
    rr_outline(left, Color(0.98, 0.66, 0.34), 20, 3)
    txt("ROUND %d / 8" % (round_idx + 1), left.position.x + 165.0, y + 40.0, 31, Color.WHITE, 310.0)
    txt("%d hits in this groove" % _seq().size(), left.position.x + 165.0, y + 71.0, 23, Color(0.92, 0.84, 1.0), 310.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.35), 20)
    rr(right, Color(0.14, 0.34, 0.46, 0.97), 20)
    rr_outline(right, Color(0.55, 0.90, 1.0), 20, 3)
    txt("HEARTS", right.position.x + 145.0, y + 34.0, 24, Color(0.86, 0.94, 1.0), 270.0)
    for i in range(3):
        var cx: float = right.position.x + 145.0 + (float(i) - 1.0) * 52.0
        var col: Color = Color(0.96, 0.38, 0.44) if i < lives else Color(1, 1, 1, 0.22)
        circ(Vector2(cx - 9.0, y + 58.0), 10.0, col)
        circ(Vector2(cx + 9.0, y + 58.0), 10.0, col)
        var tri: PackedVector2Array = PackedVector2Array([Vector2(cx - 17.0, y + 62.0), Vector2(cx + 17.0, y + 62.0), Vector2(cx, y + 82.0)])
        draw_colored_polygon(tri, col)

func _draw_phase_banner() -> void:
    var y: float = top_pad + 196.0
    var label: String = "LISTEN..."
    var col: Color = Color(0.55, 0.90, 1.0)
    if phase == "repeat":
        label = "YOUR TURN - PLAY IT BACK!"
        col = Color(0.98, 0.86, 0.34)
    elif phase == "celebrate":
        label = "GROOVE COPIED!"
        col = Color(0.52, 0.94, 0.62)
    elif phase == "over":
        label = "SHOW OVER"
        col = Color(0.96, 0.50, 0.50)
    var pulse: float = 0.85 + sin(time * 5.0) * 0.15
    txt(label, W * 0.5, y + 6.0, 34, Color(col.r, col.g, col.b, pulse), W - 70.0)
    var seq: Array = _seq()
    for i in range(seq.size()):
        var cx: float = W * 0.5 + (float(i) - float(seq.size() - 1) * 0.5) * 46.0
        var done: bool = false
        if phase == "listen":
            done = i <= play_idx
        elif phase == "repeat":
            done = i < input_idx
        elif phase == "celebrate":
            done = true
        var dot_col: Color = pad_color(int(seq[i])) if done else Color(1, 1, 1, 0.24)
        circ(Vector2(cx, y + 42.0), 13.0, dot_col)
        ring(Vector2(cx, y + 42.0), 13.0, Color(1, 1, 1, 0.45), 2.5)

func _draw_pad(pad: int) -> void:
    var r: Rect2 = _pad_rect(pad)
    var col: Color = pad_color(pad)
    var f: float = float(flash[pad])
    var lift: float = f * 6.0
    var body: Rect2 = Rect2(r.position.x, r.position.y - lift, r.size.x, r.size.y)
    rr(Rect2(r.position.x, r.position.y + 9.0, r.size.x, r.size.y), Color(0, 0, 0, 0.42), 30)
    rr(body, col.darkened(0.42), 30)
    rr_outline(body, Color(1, 1, 1, 0.35 + f * 0.6), 30, 4)
    var center: Vector2 = _pad_center(pad) + Vector2(0.0, -lift)
    var radius: float = 80.0 + f * 7.0
    circ(center, radius + 13.0, Color(0.12, 0.10, 0.20))
    circ(center, radius + 6.0, Color(0.82, 0.84, 0.90))
    circ(center, radius, Color(0.97, 0.94, 0.88).lerp(col, 0.25 + f * 0.55))
    ring(center, radius - 16.0, Color(col.r, col.g, col.b, 0.55), 5.0)
    for i in range(8):
        var ang: float = float(i) * TAU / 8.0 + 0.39
        circ(center + Vector2(cos(ang), sin(ang)) * (radius + 6.0), 6.0, Color(0.35, 0.36, 0.44))
    if pad == 0:
        circ(center, 34.0, col.darkened(0.15))
        circ(center, 15.0, Color(0.16, 0.12, 0.24))
    elif pad == 1:
        for i in range(-2, 3):
            draw_line(center + Vector2(-44.0, float(i) * 15.0), center + Vector2(44.0, float(i) * 15.0), Color(0.45, 0.48, 0.58, 0.75), 4.0)
    elif pad == 2:
        circ(center, 52.0, Color(0.98, 0.80, 0.30))
        circ(center, 36.0, Color(0.94, 0.68, 0.22))
        circ(center, 14.0, Color(0.80, 0.54, 0.16))
    else:
        ring(center, 44.0, col.darkened(0.2), 9.0)
        ring(center, 24.0, col, 7.0)
        circ(center, 8.0, Color(0.16, 0.12, 0.24))
    if f > 0.05:
        var stick_end: Vector2 = center + Vector2(-96.0, -118.0)
        draw_line(stick_end, center + Vector2(-10.0, -8.0), Color(0.88, 0.68, 0.42), 11.0)
        circ(stick_end, 13.0, Color(0.96, 0.80, 0.54))
        var stick2: Vector2 = center + Vector2(96.0, -118.0)
        draw_line(stick2, center + Vector2(10.0, -8.0), Color(0.88, 0.68, 0.42), 11.0)
        circ(stick2, 13.0, Color(0.96, 0.80, 0.54))
    if wrong_pad == pad and wrong_t > 0.0:
        rr_outline(body, Color(0.98, 0.25, 0.25), 30, 7)
        draw_line(body.position + Vector2(26.0, 26.0), body.position + Vector2(body.size.x - 26.0, body.size.y - 26.0), Color(0.98, 0.25, 0.25, 0.8), 9.0)
        draw_line(body.position + Vector2(body.size.x - 26.0, 26.0), body.position + Vector2(26.0, body.size.y - 26.0), Color(0.98, 0.25, 0.25, 0.8), 9.0)
    txt(str(PAD_NAMES[pad]), r.position.x + r.size.x * 0.5, body.position.y + body.size.y - 24.0, 32, Color.WHITE, r.size.x - 24.0)

func _draw_replay() -> void:
    var r: Rect2 = _replay_rect()
    var active: bool = phase == "repeat"
    var col: Color = Color(0.24, 0.56, 0.66) if active else Color(0.30, 0.30, 0.42)
    rr(Rect2(r.position.x, r.position.y + 5.0, r.size.x, r.size.y), Color(0, 0, 0, 0.40), 20)
    rr(r, col, 20)
    rr_outline(r, Color(1, 1, 1, 0.60 if active else 0.25), 20, 3)
    txt("REPLAY PATTERN", r.position.x + r.size.x * 0.5, r.position.y + 43.0, 29, Color.WHITE, r.size.x - 24.0)
    for i in range(TOTAL_ROUNDS):
        var cx: float = W * 0.5 + (float(i) - 3.5) * 52.0
        var done: bool = i < round_idx or phase == "over" and lives > 0
        var star_col: Color = Color(0.98, 0.86, 0.34) if done else Color(1, 1, 1, 0.28)
        if i == round_idx and phase != "over":
            star_col = Color(0.55, 0.90, 1.0)
        star(Vector2(cx, r.position.y + 112.0), 15.0, star_col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.30, 0.14, 0.44), Color(0.10, 0.06, 0.20))
    for i in range(3):
        var apex_x: float = 120.0 + float(i) * 240.0
        var sway: float = sin(time * 1.4 + float(i) * 2.1) * 46.0
        var beam: PackedVector2Array = PackedVector2Array([Vector2(apex_x, top_pad - 34.0), Vector2(apex_x + sway - 130.0, top_pad + 330.0), Vector2(apex_x + sway + 130.0, top_pad + 330.0)])
        draw_colored_polygon(beam, Color(1.0, 0.86, 0.45, 0.10))
        circ(Vector2(apex_x, top_pad - 34.0), 15.0, Color(0.98, 0.86, 0.42))
        circ(Vector2(apex_x, top_pad - 34.0), 8.0, Color.WHITE)
    for i in range(9):
        var bx: float = 44.0 + float(i) * 79.0
        var glow: float = 0.55 + 0.45 * sin(time * 4.0 + float(i) * 1.3)
        circ(Vector2(bx, H - 150.0), 7.0, Color(0.98, 0.72, 0.34, glow))
    txt("DRUM PATTERN COPY", W * 0.5, top_pad + 48.0, 42, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_phase_banner()
    for pad in range(4):
        _draw_pad(pad)
    _draw_replay()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.10, 0.30, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.66, 0.34, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Ears first, sticks second. Copy the groove!"
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)
