extends "res://scripts/game_base.gd"
## Guitar Tuning Ear - portrait ear training.
## Six strings, each knocked out of tune by a few peg
## steps. Pick a string, hear the reference pitch, hear
## your string, then turn the peg flat or sharp until
## they match. Lock it in with CHECK: within one step
## counts as in tune. Four checks per string, so trust
## your ears and nudge with care.

const STRING_NAMES: Array = ["E", "A", "D", "G", "B", "e"]
const STRING_FULL: Array = ["Low E", "A", "D", "G", "B", "High e"]
const STRING_SEMIS: Array = [0, 5, 10, 15, 19, 24]
const TOLERANCE: int = 1
const MAX_OFFSET: int = 8
const CHECKS_PER_STRING: int = 4

var offsets: Array = []
var locked: Array = []
var selected: int = 0
var checks_left: int = CHECKS_PER_STRING
var adjustments: int = 0
var tuned_count: int = 0
var state: String = "play"
var transition_t: float = -1.0
var strum_t: float = 0.0
var last_heard: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Guitar Tuning Ear", "tagline": "Match each string to its reference pitch by ear!", "howto": ["Tap a string to select it.", "Hear REFERENCE, then hear YOUR STRING.", "Use the - and + pegs to flatten or sharpen it.", "Press CHECK when they sound the same!"], "bg": Color(0.24, 0.14, 0.10), "accent": Color(0.98, 0.72, 0.34), "accent2": Color(0.52, 0.88, 0.72)}

func clamp_offset(value: int) -> int:
    return clampi(value, -MAX_OFFSET, MAX_OFFSET)

func in_tune(offset: int) -> bool:
    return absi(offset) <= TOLERANCE

func direction_of(offset: int) -> String:
    if in_tune(offset):
        return "in tune"
    if offset > 0:
        return "sharp"
    return "flat"

func pitch_ratio(offset: int) -> float:
    return float(pow(2.0, float(offset) / 48.0))

func string_pitch(idx: int, offset: int) -> float:
    var semi: int = int(STRING_SEMIS[idx])
    var base: float = float(pow(2.0, float(semi) / 12.0)) * 0.55
    return base * pitch_ratio(offset)

func string_score(adjusts: int, checks_used: int) -> int:
    return maxi(50, 220 - adjusts * 6 - checks_used * 30)

func start_game() -> void:
    offsets = []
    locked = []
    for i in range(6):
        var off: int = 0
        while absi(off) <= TOLERANCE:
            off = rng.randi_range(-6, 6)
        offsets.append(off)
        locked.append(false)
    selected = 0
    checks_left = CHECKS_PER_STRING
    adjustments = 0
    tuned_count = 0
    state = "play"
    transition_t = -1.0
    strum_t = 0.0
    last_heard = ""
    particles = []
    msg = "String 1: Low E. Hear the reference first!"
    msg_t = 3.2
    _update_hud()

func _string_x(idx: int) -> float:
    return 218.0 + float(idx) * 57.0

func _ref_rect() -> Rect2:
    return Rect2(48.0, top_pad + 660.0, 300.0, 68.0)

func _play_rect() -> Rect2:
    return Rect2(372.0, top_pad + 660.0, 300.0, 68.0)

func _minus_rect() -> Rect2:
    return Rect2(48.0, top_pad + 748.0, 150.0, 76.0)

func _plus_rect() -> Rect2:
    return Rect2(222.0, top_pad + 748.0, 150.0, 76.0)

func _check_rect() -> Rect2:
    return Rect2(396.0, top_pad + 748.0, 276.0, 76.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("STRING %d/6 %s   TUNED %d   CHECKS %d" % [selected + 1, str(STRING_FULL[selected]), tuned_count, checks_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-280.0, -70.0)), "t": 0.0, "col": col})

func _hear_reference() -> void:
    last_heard = "ref"
    strum_t = 0.6
    _sfx("pop", string_pitch(selected, 0))
    _sfx("coin", string_pitch(selected, 0))
    msg = "Reference %s - hold that pitch in your head." % str(STRING_FULL[selected])
    msg_t = 2.4

func _hear_string() -> void:
    last_heard = "string"
    strum_t = 0.6
    var off: int = int(offsets[selected])
    _sfx("pop", string_pitch(selected, off))
    _sfx("tap", string_pitch(selected, off))
    msg = "Your %s string. Higher or lower than reference?" % str(STRING_FULL[selected])
    msg_t = 2.4

func _turn_peg(step: int) -> void:
    var off: int = int(offsets[selected])
    var next_off: int = clamp_offset(off + step)
    if next_off == off:
        msg = "The peg will not turn any further that way."
        msg_t = 2.0
        _sfx("bad", 0.7)
        return
    offsets[selected] = next_off
    adjustments += 1
    last_heard = "string"
    strum_t = 0.6
    _sfx("pop", string_pitch(selected, next_off))
    if step > 0:
        msg = "Peg turned sharp (+). Compare with reference."
    else:
        msg = "Peg turned flat (-). Compare with reference."
    msg_t = 2.2
    _update_hud()

func _press_check() -> void:
    var off: int = int(offsets[selected])
    checks_left -= 1
    if in_tune(off):
        locked[selected] = true
        tuned_count += 1
        var checks_used: int = CHECKS_PER_STRING - checks_left
        var points: int = string_score(adjustments, checks_used)
        if ctx != null:
            ctx.add_score(points)
        _sfx("good", 1.1)
        _sfx("coin", 1.2)
        _burst(Vector2(_string_x(selected), top_pad + 430.0), Color(0.52, 0.94, 0.66), 22)
        msg = "%s is in tune! +%d points." % [str(STRING_FULL[selected]), points]
        msg_t = 2.6
        state = "celebrate"
        transition_t = 1.5
        _update_hud()
        return
    _sfx("bad", 0.85)
    if checks_left <= 0:
        msg = "Out of checks - %s stays %s. Moving on." % [str(STRING_FULL[selected]), direction_of(off)]
        msg_t = 2.8
        state = "celebrate"
        transition_t = 1.6
        _update_hud()
        return
    msg = "Still %s! %d check(s) left for this string." % [direction_of(off), checks_left]
    msg_t = 2.8
    _update_hud()

func _next_string() -> void:
    transition_t = -1.0
    if selected >= 5:
        state = "over"
        if tuned_count >= 4:
            _sfx("win")
            _burst(Vector2(W * 0.5, top_pad + 430.0), Color(0.98, 0.86, 0.42), 42)
            if ctx != null:
                ctx.add_score(tuned_count * 80)
                ctx.end_game(true, "IN TUNE - %d OF 6 STRINGS!" % tuned_count)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "ONLY %d OF 6 STRINGS TUNED" % tuned_count)
        _update_hud()
        return
    selected += 1
    checks_left = CHECKS_PER_STRING
    adjustments = 0
    last_heard = ""
    state = "play"
    msg = "String %d: %s. Hear the reference first!" % [selected + 1, str(STRING_FULL[selected])]
    msg_t = 3.0
    _sfx("power", 0.95)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if strum_t > 0.0:
        strum_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_string()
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
    if state != "play":
        return
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if _ref_rect().has_point(p):
        _hear_reference()
        return
    if _play_rect().has_point(p):
        _hear_string()
        return
    if _minus_rect().has_point(p):
        _turn_peg(-1)
        return
    if _plus_rect().has_point(p):
        _turn_peg(1)
        return
    if _check_rect().has_point(p):
        _press_check()
        return
    if p.y > top_pad + 170.0 and p.y < top_pad + 640.0:
        var best: int = -1
        var best_dist: float = 999.0
        for i in range(6):
            var dist: float = absf(p.x - _string_x(i))
            if dist < best_dist:
                best_dist = dist
                best = i
        if best >= 0 and best_dist <= 42.0 and best == selected:
            _hear_string()
        elif best >= 0 and best_dist <= 42.0:
            msg = "Finish the %s string first - one at a time!" % str(STRING_FULL[selected])
            msg_t = 2.2
            _sfx("ui", 0.8)

func smoke_exercise() -> Dictionary:
    var tune_ok: bool = in_tune(0) and in_tune(1) and in_tune(-1)
    tune_ok = tune_ok and not in_tune(2) and not in_tune(-3)
    var dir_ok: bool = direction_of(4) == "sharp" and direction_of(-4) == "flat"
    dir_ok = dir_ok and direction_of(1) == "in tune"
    var clamp_ok: bool = clamp_offset(99) == 8 and clamp_offset(-99) == -8
    clamp_ok = clamp_ok and clamp_offset(3) == 3
    var ratio_ok: bool = absf(pitch_ratio(0) - 1.0) < 0.001
    ratio_ok = ratio_ok and absf(pitch_ratio(48) - 2.0) < 0.001
    ratio_ok = ratio_ok and pitch_ratio(2) > 1.0 and pitch_ratio(-2) < 1.0
    var octave_ok: bool = absf(string_pitch(5, 0) - string_pitch(0, 0) * 4.0) < 0.001
    var score_ok: bool = string_score(0, 1) == 190 and string_score(10, 4) == 50
    var ok: bool = tune_ok and dir_ok and clamp_ok and ratio_ok
    ok = ok and octave_ok and score_ok
    return {"ok": ok, "tune": tune_ok, "ratio48": pitch_ratio(48), "score": string_score(0, 1)}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var left: Rect2 = Rect2(40.0, y, 330.0, 86.0)
    var right: Rect2 = Rect2(390.0, y, 290.0, 86.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.35), 20)
    rr(left, Color(0.36, 0.22, 0.14, 0.97), 20)
    rr_outline(left, Color(0.98, 0.72, 0.34), 20, 3)
    txt(str(STRING_FULL[selected]).to_upper() + " STRING", left.position.x + 165.0, y + 40.0, 30, Color.WHITE, 310.0)
    txt("string %d of 6" % (selected + 1), left.position.x + 165.0, y + 71.0, 23, Color(0.98, 0.88, 0.70), 310.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.35), 20)
    rr(right, Color(0.16, 0.38, 0.34, 0.97), 20)
    rr_outline(right, Color(0.55, 0.92, 0.78), 20, 3)
    txt("TUNED %d / 6" % tuned_count, right.position.x + 145.0, y + 40.0, 30, Color.WHITE, 270.0)
    txt("checks left: %d" % checks_left, right.position.x + 145.0, y + 71.0, 23, Color(0.86, 0.98, 0.92), 270.0)

func _draw_guitar() -> void:
    var neck_top: float = top_pad + 196.0
    var neck_bottom: float = top_pad + 520.0
    var head: Rect2 = Rect2(176.0, neck_top - 26.0, 368.0, 92.0)
    rr(Rect2(head.position.x, head.position.y + 6.0, head.size.x, head.size.y), Color(0, 0, 0, 0.35), 22)
    rr(head, Color(0.30, 0.18, 0.12), 22)
    rr_outline(head, Color(0.98, 0.72, 0.34, 0.75), 22, 3)
    txt("HEADSTOCK", W * 0.5, head.position.y + 34.0, 22, Color(0.98, 0.86, 0.60), 300.0)
    for i in range(6):
        var peg_side: float = -1.0 if i % 2 == 0 else 1.0
        var peg: Vector2 = Vector2(_string_x(i), head.position.y + 62.0)
        draw_line(peg, peg + Vector2(peg_side * 34.0, -16.0), Color(0.82, 0.84, 0.90), 6.0)
        circ(peg + Vector2(peg_side * 42.0, -19.0), 12.0, Color(0.92, 0.90, 0.84))
        circ(peg, 8.0, Color(0.55, 0.56, 0.62))
    var neck: Rect2 = Rect2(184.0, neck_top + 58.0, 352.0, neck_bottom - neck_top - 58.0)
    rr(Rect2(neck.position.x, neck.position.y + 7.0, neck.size.x, neck.size.y), Color(0, 0, 0, 0.38), 18)
    rr(neck, Color(0.42, 0.26, 0.16), 18)
    rr_outline(neck, Color(0.72, 0.50, 0.30), 18, 3)
    for fret in range(7):
        var fy: float = neck.position.y + 34.0 + float(fret) * 28.0
        draw_line(Vector2(neck.position.x + 12.0, fy), Vector2(neck.position.x + neck.size.x - 12.0, fy), Color(0.82, 0.80, 0.74, 0.80), 4.0)
        if fret % 2 == 1:
            circ(Vector2(W * 0.5, fy + 26.0), 7.0, Color(0.96, 0.92, 0.80, 0.85))
    var body_center: Vector2 = Vector2(W * 0.5, neck_bottom - 6.0)
    circ(body_center + Vector2(0.0, 6.0), 112.0, Color(0, 0, 0, 0.30))
    circ(body_center, 112.0, Color(0.78, 0.46, 0.22))
    circ(body_center, 98.0, Color(0.88, 0.56, 0.28))
    circ(body_center + Vector2(0.0, -34.0), 52.0, Color(0.16, 0.10, 0.08))
    ring(body_center + Vector2(0.0, -34.0), 58.0, Color(0.98, 0.80, 0.44), 6.0)
    var bridge: Rect2 = Rect2(W * 0.5 - 118.0, neck_bottom + 42.0, 236.0, 26.0)
    rr(bridge, Color(0.30, 0.18, 0.12), 10)
    for i in range(6):
        var x: float = _string_x(i)
        var is_sel: bool = i == selected and state != "over"
        var is_locked: bool = bool(locked[i]) if i < locked.size() else false
        var wobble: float = 0.0
        if is_sel and strum_t > 0.0:
            wobble = sin(time * 46.0) * 5.0 * strum_t
        var col: Color = Color(0.88, 0.88, 0.90, 0.85)
        var width: float = 3.5 - float(i) * 0.32
        if is_locked:
            col = Color(0.52, 0.94, 0.66)
            width = 4.5
        elif is_sel:
            col = Color(0.98, 0.86, 0.42)
            width = 5.5
        var top_point: Vector2 = Vector2(x, head.position.y + 62.0)
        var mid_point: Vector2 = Vector2(x + wobble, neck_top + 250.0)
        var bot_point: Vector2 = Vector2(x, bridge.position.y + 13.0)
        draw_line(top_point, mid_point, col, width)
        draw_line(mid_point, bot_point, col, width)
        var tag_col: Color = Color(0.52, 0.94, 0.66) if is_locked else Color(0.30, 0.20, 0.14)
        if is_sel:
            tag_col = Color(0.98, 0.72, 0.34)
        circ(Vector2(x, neck_bottom + 104.0), 24.0, tag_col)
        ring(Vector2(x, neck_bottom + 104.0), 24.0, Color(1, 1, 1, 0.65), 3.0)
        txt(str(STRING_NAMES[i]), x, neck_bottom + 114.0, 27, Color.WHITE, 46.0)
        if is_locked:
            star(Vector2(x, neck_top + 96.0), 13.0, Color(0.52, 0.94, 0.66))
    if last_heard != "" and state == "play":
        var heard_text: String = "REFERENCE" if last_heard == "ref" else "YOUR STRING"
        var heard_col: Color = Color(0.55, 0.92, 0.78) if last_heard == "ref" else Color(0.98, 0.86, 0.42)
        txt("LAST HEARD: " + heard_text, W * 0.5, top_pad + 182.0, 24, heard_col, W - 80.0)

func _draw_button(rect: Rect2, label: String, col: Color, size: int) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 20)
    rr(rect, col, 20)
    rr_outline(rect, Color(1, 1, 1, 0.62), 20, 3)
    txt(label, rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.5 + 12.0, size, Color.WHITE, rect.size.x - 18.0)

func _draw_controls() -> void:
    _draw_button(_ref_rect(), "REFERENCE", Color(0.18, 0.50, 0.44), 30)
    _draw_button(_play_rect(), "YOUR STRING", Color(0.62, 0.40, 0.20), 30)
    _draw_button(_minus_rect(), "-  FLAT", Color(0.30, 0.44, 0.68), 29)
    _draw_button(_plus_rect(), "+  SHARP", Color(0.68, 0.34, 0.30), 29)
    _draw_button(_check_rect(), "CHECK TUNE", Color(0.30, 0.68, 0.40), 31)
    txt("peg turns this string: %d" % adjustments, W * 0.5, top_pad + 862.0, 24, Color(0.94, 0.86, 0.74), W - 90.0)
    for i in range(6):
        var cx: float = W * 0.5 + (float(i) - 2.5) * 54.0
        var done: bool = bool(locked[i]) if i < locked.size() else false
        var col: Color = Color(0.52, 0.94, 0.66) if done else Color(1, 1, 1, 0.28)
        if i == selected and state != "over":
            col = Color(0.98, 0.86, 0.42)
        star(Vector2(cx, top_pad + 906.0), 15.0, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.24, 0.16), Color(0.16, 0.09, 0.07))
    for i in range(8):
        var px: float = 52.0 + float(i) * 88.0
        var bob: float = sin(time * 2.4 + float(i) * 1.1) * 4.0
        circ(Vector2(px, top_pad - 30.0 + bob), 8.0, Color(0.98, 0.80, 0.44, 0.80))
        draw_line(Vector2(px + 7.0, top_pad - 30.0 + bob), Vector2(px + 7.0, top_pad - 56.0 + bob), Color(1, 1, 1, 0.55), 3.0)
    txt("GUITAR TUNING EAR", W * 0.5, top_pad + 48.0, 42, Color.WHITE, W - 60.0)
    _draw_cards()
    _draw_guitar()
    _draw_controls()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.20, 0.12, 0.09, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.72, 0.34, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Reference, string, nudge, check. Trust your ears."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)
