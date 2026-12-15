extends "res://scripts/game_base.gd"
## Conductor Tempo Trials - landscape rhythm keeping.
## Three movements at 72, 96 and 120 beats per minute.
## The metronome counts you in for four beats, then falls
## silent: tap the baton pad twelve times and hold the
## tempo from memory while the orchestra follows your
## beat. Pass a movement with average error under eight
## percent; pass two of three to take the bow.
const TAPS_PER_MOVEMENT: int = 12
const PASS_ERROR: float = 8.0
var movements: Array = []
var movement_idx: int = 0
var phase: String = "countin"
var count_beat: int = -1
var count_timer: float = 0.0
var phase_t: float = 0.0
var last_tap_t: float = -1.0
var taps_done: int = 0
var intervals_done: int = 0
var error_sum: float = 0.0
var last_bpm: float = 0.0
var last_error: float = -1.0
var verdict: String = ""
var passed_count: int = 0
var baton_flash: float = 0.0
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Conductor Tempo Trials", "tagline": "Hold the tempo after the metronome falls silent!", "howto": ["Listen to the 4-beat count-in for each movement.", "Then tap the baton pad 12 times at that tempo.", "Average error under 8 percent passes a movement.", "Pass 2 of 3 movements to take the bow!"], "bg": Color(0.14, 0.10, 0.26), "accent": Color(0.98, 0.80, 0.36), "accent2": Color(0.98, 0.52, 0.58)}
func movement_data() -> Array:
    return [
        {"name": "I. Allegro Dawn", "bpm": 72},
        {"name": "II. Vivace River", "bpm": 96},
        {"name": "III. Presto Storm", "bpm": 120}
    ]
func interval_for_bpm(bpm: float) -> float:
    if bpm <= 0.0:
        return 1.0
    return 60.0 / bpm
func bpm_from_interval(seconds: float) -> float:
    if seconds <= 0.0:
        return 0.0
    return 60.0 / seconds
func error_pct(bpm: float, target_bpm: float) -> float:
    if target_bpm <= 0.0:
        return 100.0
    return absf(bpm - target_bpm) / target_bpm * 100.0
func tap_points(err: float) -> int:
    if err <= 3.0:
        return 100
    if err <= 6.0:
        return 75
    if err <= 10.0:
        return 50
    if err <= 15.0:
        return 25
    return 0
func verdict_for(err: float) -> String:
    if err <= 3.0:
        return "PERFECT"
    if err <= 6.0:
        return "STEADY"
    if err <= 10.0:
        return "DRIFTING"
    if err <= 15.0:
        return "WOBBLY"
    return "LOST!"
func movement_passed(avg_error: float, intervals: int) -> bool:
    return intervals >= 8 and avg_error <= PASS_ERROR
func avg_error() -> float:
    if intervals_done <= 0:
        return 0.0
    return error_sum / float(intervals_done)
func start_game() -> void:
    movements = movement_data()
    movement_idx = 0
    passed_count = 0
    particles = []
    transition_t = -1.0
    _start_movement()
    msg = "Movement I at 72 BPM. Feel the count-in..."
    msg_t = 3.2
    _update_hud()
func _current() -> Dictionary:
    if movements.is_empty():
        return {"name": "", "bpm": 72}
    var d: Dictionary = movements[movement_idx]
    return d
func _target_bpm() -> float:
    var d: Dictionary = _current()
    return float(int(d["bpm"]))
func _start_movement() -> void:
    phase = "countin"
    count_beat = -1
    count_timer = 0.7
    phase_t = 0.0
    last_tap_t = -1.0
    taps_done = 0
    intervals_done = 0
    error_sum = 0.0
    last_bpm = 0.0
    last_error = -1.0
    verdict = ""
    baton_flash = 0.0
    _update_hud()
func _tap_rect() -> Rect2:
    return Rect2(W * 0.5 - 320.0, top_pad + 428.0, 640.0, 68.0)
func _update_hud() -> void:
    if ctx != null:
        var phase_name: String = "COUNT-IN" if phase == "countin" else "YOUR BEAT"
        if phase == "celebrate":
            phase_name = "MOVEMENT DONE"
        ctx.set_hud("MOVEMENT %d/3   %d BPM   %s   TAPS %d/12" % [movement_idx + 1, int(_target_bpm()), phase_name, taps_done])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-300.0, -80.0)), "t": 0.0, "col": col})
func _advance_countin() -> void:
    count_beat += 1
    if count_beat >= 4:
        phase = "tap"
        phase_t = 0.0
        last_tap_t = -1.0
        msg = "Metronome off - tap 12 beats at %d BPM!" % int(_target_bpm())
        msg_t = 3.0
        _sfx("ui", 1.2)
        _update_hud()
        return
    baton_flash = 1.0
    var pitch: float = 1.35 if count_beat == 0 else 1.0
    _sfx("tap", pitch)
    count_timer = interval_for_bpm(_target_bpm())
    _update_hud()
func _tap_beat() -> void:
    if last_tap_t >= 0.0 and phase_t - last_tap_t < 0.2:
        return
    baton_flash = 1.0
    taps_done += 1
    if last_tap_t < 0.0:
        last_tap_t = phase_t
        _sfx("pop", 1.0)
        msg = "Beat 1 set. Keep that spacing steady..."
        msg_t = 2.0
        _update_hud()
        return
    var interval: float = phase_t - last_tap_t
    last_tap_t = phase_t
    last_bpm = bpm_from_interval(interval)
    last_error = error_pct(last_bpm, _target_bpm())
    error_sum += last_error
    intervals_done += 1
    verdict = verdict_for(last_error)
    var points: int = tap_points(last_error)
    if ctx != null:
        ctx.add_score(points)
    if points >= 75:
        _sfx("good", 1.05)
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.98, 0.86, 0.42), 12)
    elif points >= 25:
        _sfx("pop", 0.95)
    else:
        _sfx("bad", 0.8)
    msg = "%s - %.0f BPM (target %d), error %.1f%%. +%d" % [verdict, last_bpm, int(_target_bpm()), last_error, points]
    msg_t = 2.2
    if taps_done >= TAPS_PER_MOVEMENT:
        _finish_movement(false)
        return
    _update_hud()
func _finish_movement(timed_out: bool) -> void:
    var avg: float = avg_error()
    var passed: bool = movement_passed(avg, intervals_done)
    if passed:
        passed_count += 1
        var bonus: int = maxi(100, 420 - int(avg * 35.0))
        if ctx != null:
            ctx.add_score(bonus)
        _sfx("coin", 1.2)
        _burst(Vector2(W * 0.5, top_pad + 280.0), Color(0.52, 0.94, 0.66), 30)
        msg = "Movement passed! Average error %.1f%%. Bonus +%d." % [avg, bonus]
    else:
        _sfx("bad", 0.75)
        if timed_out:
            msg = "The orchestra lost the beat - movement failed."
        else:
            msg = "Movement failed: average error %.1f%% (need 8%%)." % avg
    msg_t = 3.0
    phase = "celebrate"
    transition_t = 2.1
    _update_hud()
func _next_movement() -> void:
    transition_t = -1.0
    if movement_idx >= movements.size() - 1:
        phase = "over"
        if passed_count >= 2:
            _sfx("win")
            _burst(Vector2(W * 0.5, top_pad + 280.0), Color(0.98, 0.86, 0.42), 44)
            if ctx != null:
                ctx.add_score(passed_count * 200)
                ctx.end_game(true, "MAESTRO - %d OF 3 MOVEMENTS HELD!" % passed_count)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "ONLY %d OF 3 MOVEMENTS PASSED" % passed_count)
        _update_hud()
        return
    movement_idx += 1
    _start_movement()
    var d: Dictionary = _current()
    msg = "%s at %d BPM. Feel the count-in..." % [str(d["name"]), int(_target_bpm())]
    msg_t = 3.2
    _sfx("power", 1.0)
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if baton_flash > 0.0:
        baton_flash = maxf(0.0, baton_flash - delta * 3.0)
    if phase == "countin":
        count_timer -= delta
        if count_timer <= 0.0:
            _advance_countin()
    elif phase == "tap":
        phase_t += delta
        var idle_limit: float = interval_for_bpm(_target_bpm()) * 2.6
        var idle: float = phase_t - last_tap_t if last_tap_t >= 0.0 else phase_t
        if idle > idle_limit and phase_t > 1.0:
            _finish_movement(true)
    if phase == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_movement()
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
    if phase != "tap":
        return
    if is_press(event) and _tap_rect().has_point(press_pos(event)):
        _tap_beat()
func smoke_exercise() -> Dictionary:
    var data: Array = movement_data()
    var bpms_ok: bool = data.size() == 3
    var expected: Array = [72, 96, 120]
    for i in range(data.size()):
        var d: Dictionary = data[i]
        if int(d["bpm"]) != int(expected[i]):
            bpms_ok = false
    var bpm_ok: bool = absf(bpm_from_interval(0.625) - 96.0) < 0.001
    bpm_ok = bpm_ok and absf(interval_for_bpm(120.0) - 0.5) < 0.001
    var err_ok: bool = absf(error_pct(105.6, 96.0) - 10.0) < 0.01
    err_ok = err_ok and absf(error_pct(72.0, 72.0)) < 0.001
    var points_ok: bool = tap_points(3.0) == 100 and tap_points(3.1) == 75
    points_ok = points_ok and tap_points(10.0) == 50 and tap_points(15.0) == 25
    points_ok = points_ok and tap_points(15.1) == 0
    var pass_ok: bool = movement_passed(8.0, 11) and not movement_passed(8.1, 11)
    pass_ok = pass_ok and not movement_passed(5.0, 4)
    var verdict_ok: bool = verdict_for(2.0) == "PERFECT" and verdict_for(20.0) == "LOST!"
    var ok: bool = bpms_ok and bpm_ok and err_ok and points_ok
    ok = ok and pass_ok and verdict_ok
    return {"ok": ok, "movements": data.size(), "bpm": bpm_from_interval(0.625), "err": error_pct(105.6, 96.0)}
func _draw_cards() -> void:
    var y: float = top_pad + 54.0
    var d: Dictionary = _current()
    var avg_text: String = "AVG ERR --"
    if intervals_done > 0:
        avg_text = "AVG ERR %.1f%%" % avg_error()
    var cards: Array = [
        [Rect2(56.0, y, 380.0, 46.0), str(d["name"]).to_upper(), Color(0.34, 0.22, 0.52, 0.97)],
        [Rect2(452.0, y, 240.0, 46.0), "TARGET %d BPM" % int(_target_bpm()), Color(0.52, 0.32, 0.20, 0.97)],
        [Rect2(708.0, y, 242.0, 46.0), avg_text, Color(0.18, 0.44, 0.42, 0.97)],
        [Rect2(966.0, y, 258.0, 46.0), "PASSED %d / 3" % passed_count, Color(0.50, 0.20, 0.32, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)
func _draw_musician(center: Vector2, scale_f: float, col: Color, bob: float) -> void:
    var c: Vector2 = center + Vector2(0.0, bob)
    circ(c, 17.0 * scale_f, Color(0.98, 0.82, 0.66))
    circ(c + Vector2(0.0, -11.0 * scale_f), 12.0 * scale_f, Color(0.24, 0.16, 0.14))
    var body: PackedVector2Array = PackedVector2Array([c + Vector2(-20.0 * scale_f, 52.0 * scale_f), c + Vector2(20.0 * scale_f, 52.0 * scale_f), c + Vector2(13.0 * scale_f, 14.0 * scale_f), c + Vector2(-13.0 * scale_f, 14.0 * scale_f)])
    draw_colored_polygon(body, col)
    circ(c + Vector2(24.0 * scale_f, 26.0 * scale_f), 15.0 * scale_f, Color(0.66, 0.40, 0.20))
    circ(c + Vector2(36.0 * scale_f, 34.0 * scale_f), 11.0 * scale_f, Color(0.56, 0.33, 0.16))
    draw_line(c + Vector2(38.0 * scale_f, 30.0 * scale_f), c + Vector2(58.0 * scale_f, 14.0 * scale_f), Color(0.40, 0.24, 0.12), 5.0 * scale_f)
    var bow_sway: float = sin(time * 5.0 + center.x * 0.05) * 8.0 * scale_f
    draw_line(c + Vector2(-6.0 * scale_f, 34.0 * scale_f), c + Vector2(46.0 * scale_f, 8.0 * scale_f + bow_sway), Color(0.92, 0.88, 0.80), 3.5 * scale_f)
    var stand: Rect2 = Rect2(c.x - 26.0 * scale_f, c.y + 56.0 * scale_f, 52.0 * scale_f, 36.0 * scale_f)
    rr(stand, Color(0.97, 0.94, 0.86), 5)
    for line_i in range(3):
        var ly: float = stand.position.y + (10.0 + float(line_i) * 9.0) * scale_f
        draw_line(Vector2(stand.position.x + 7.0, ly), Vector2(stand.position.x + stand.size.x - 7.0, ly), Color(0.45, 0.42, 0.48), 2.0)
func _draw_stage() -> void:
    var stage: Rect2 = Rect2(56.0, top_pad + 112.0, W - 112.0, 300.0)
    rr(Rect2(stage.position.x, stage.position.y + 8.0, stage.size.x, stage.size.y), Color(0, 0, 0, 0.42), 26)
    rr(stage, Color(0.24, 0.16, 0.42), 26)
    rr_outline(stage, Color(0.98, 0.80, 0.36, 0.60), 26, 4)
    for side in range(2):
        var curtain_x: float = stage.position.x + 10.0 if side == 0 else stage.position.x + stage.size.x - 82.0
        for fold in range(4):
            var fx: float = curtain_x + float(fold) * 18.0
            var fold_col: Color = Color(0.60, 0.16, 0.30) if fold % 2 == 0 else Color(0.46, 0.12, 0.24)
            rr(Rect2(fx, stage.position.y + 12.0, 16.0, stage.size.y - 44.0), fold_col, 8)
    var floor_y: float = stage.position.y + stage.size.y - 38.0
    rr(Rect2(stage.position.x + 16.0, floor_y, stage.size.x - 32.0, 26.0), Color(0.52, 0.34, 0.22), 10)
    var beat_rate: float = _target_bpm() / 60.0
    if phase == "tap" and last_bpm > 0.0:
        beat_rate = last_bpm / 60.0
    for row in range(2):
        var row_y: float = stage.position.y + 78.0 + float(row) * 108.0
        var scale_f: float = 0.82 + float(row) * 0.22
        for i in range(4):
            var left_x: float = 215.0 + float(i) * 92.0 + float(row) * 30.0
            var bob_l: float = sin(time * beat_rate * TAU + float(i) * 0.7) * 4.0
            _draw_musician(Vector2(left_x, row_y), scale_f, Color(0.20, 0.30, 0.52), bob_l)
            var right_x: float = W - 215.0 - float(i) * 92.0 - float(row) * 30.0
            var bob_r: float = sin(time * beat_rate * TAU + float(i) * 0.7 + 0.4) * 4.0
            _draw_musician(Vector2(right_x, row_y), scale_f, Color(0.42, 0.20, 0.40), bob_r)
    _draw_metronome(Vector2(150.0, stage.position.y + 218.0))
    _draw_accuracy(Vector2(W - 150.0, stage.position.y + 218.0))
    _draw_conductor(floor_y)
    if phase == "countin":
        for i in range(4):
            var cx: float = W * 0.5 + (float(i) - 1.5) * 58.0
            var done: bool = i <= count_beat
            var dot_col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.25)
            circ(Vector2(cx, stage.position.y + 34.0), 16.0, dot_col)
            txt(str(i + 1), cx, stage.position.y + 41.0, 22, Color(0.20, 0.14, 0.30), 34.0)
    else:
        for i in range(TAPS_PER_MOVEMENT):
            var cx2: float = W * 0.5 + (float(i) - 5.5) * 40.0
            var done2: bool = i < taps_done
            var dot_col2: Color = Color(0.52, 0.94, 0.66) if done2 else Color(1, 1, 1, 0.25)
            circ(Vector2(cx2, stage.position.y + 34.0), 12.0, dot_col2)
            ring(Vector2(cx2, stage.position.y + 34.0), 12.0, Color(1, 1, 1, 0.45), 2.5)
func _draw_metronome(base: Vector2) -> void:
    var tri: PackedVector2Array = PackedVector2Array([base + Vector2(0.0, -104.0), base + Vector2(-52.0, 34.0), base + Vector2(52.0, 34.0)])
    draw_colored_polygon(tri, Color(0.42, 0.26, 0.16))
    var inner: PackedVector2Array = PackedVector2Array([base + Vector2(0.0, -88.0), base + Vector2(-38.0, 26.0), base + Vector2(38.0, 26.0)])
    draw_colored_polygon(inner, Color(0.56, 0.36, 0.22))
    var swing: float = 0.0
    if phase == "countin":
        swing = sin(time * _target_bpm() / 60.0 * PI) * 0.55
    var pivot: Vector2 = base + Vector2(0.0, 22.0)
    var tip: Vector2 = pivot + Vector2(sin(swing), -cos(swing)) * 96.0
    draw_line(pivot, tip, Color(0.92, 0.90, 0.84), 6.0)
    circ(pivot + Vector2(sin(swing), -cos(swing)) * 66.0, 13.0, Color(0.98, 0.80, 0.36))
    circ(pivot, 8.0, Color(0.20, 0.14, 0.12))
    var label: String = "%d BPM" % int(_target_bpm()) if phase == "countin" else "SILENT"
    txt(label, base.x, base.y + 62.0, 24, Color(0.98, 0.86, 0.55), 150.0)
func _draw_accuracy(center: Vector2) -> void:
    txt("LAST BEAT", center.x, center.y - 84.0, 23, Color(0.86, 0.90, 1.0), 170.0)
    if last_error < 0.0:
        txt("--", center.x, center.y - 34.0, 40, Color(1, 1, 1, 0.55), 150.0)
    else:
        var col: Color = Color(0.52, 0.94, 0.66) if last_error <= 6.0 else Color(0.98, 0.72, 0.34)
        if last_error > 15.0:
            col = Color(0.98, 0.45, 0.45)
        txt("%.0f BPM" % last_bpm, center.x, center.y - 34.0, 38, col, 180.0)
        txt(verdict, center.x, center.y + 4.0, 27, col, 180.0)
    var bar: Rect2 = Rect2(center.x - 72.0, center.y + 22.0, 144.0, 22.0)
    rr(bar, Color(1, 1, 1, 0.18), 11)
    if last_error >= 0.0:
        var fill: float = clampf(1.0 - last_error / 24.0, 0.0, 1.0)
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * fill, bar.size.y), Color(0.52, 0.94, 0.66), 11)
    rr_outline(bar, Color(1, 1, 1, 0.45), 11, 2)
    txt("pass: avg err <= 8%", center.x, center.y + 68.0, 21, Color(0.86, 0.90, 1.0), 190.0)
func _draw_conductor(floor_y: float) -> void:
    var cx: float = W * 0.5
    var podium: Rect2 = Rect2(cx - 74.0, floor_y - 26.0, 148.0, 30.0)
    rr(podium, Color(0.36, 0.22, 0.14), 8)
    rr_outline(podium, Color(0.98, 0.80, 0.36, 0.70), 8, 3)
    var hip: Vector2 = Vector2(cx, floor_y - 92.0)
    var coat: PackedVector2Array = PackedVector2Array([hip + Vector2(-42.0, 66.0), hip + Vector2(42.0, 66.0), hip + Vector2(30.0, -64.0), hip + Vector2(-30.0, -64.0)])
    draw_colored_polygon(coat, Color(0.12, 0.11, 0.20))
    draw_line(hip + Vector2(0.0, -58.0), hip + Vector2(0.0, 60.0), Color(0.98, 0.80, 0.36, 0.65), 4.0)
    var head: Vector2 = hip + Vector2(0.0, -92.0)
    circ(head, 30.0, Color(0.98, 0.82, 0.66))
    circ(head + Vector2(0.0, -16.0), 24.0, Color(0.88, 0.88, 0.90))
    circ(head + Vector2(-24.0, -2.0), 13.0, Color(0.88, 0.88, 0.90))
    circ(head + Vector2(24.0, -2.0), 13.0, Color(0.88, 0.88, 0.90))
    var shoulder_l: Vector2 = hip + Vector2(-30.0, -52.0)
    var shoulder_r: Vector2 = hip + Vector2(30.0, -52.0)
    var sway: float = sin(time * _target_bpm() / 60.0 * TAU) * 12.0
    var hand_l: Vector2 = shoulder_l + Vector2(-62.0, -34.0 + sway * 0.5)
    var lift: float = baton_flash * 34.0
    var hand_r: Vector2 = shoulder_r + Vector2(66.0, -58.0 + sway - lift)
    draw_line(shoulder_l, hand_l, Color(0.12, 0.11, 0.20), 17.0)
    draw_line(shoulder_r, hand_r, Color(0.12, 0.11, 0.20), 17.0)
    circ(hand_l, 11.0, Color(0.98, 0.82, 0.66))
    circ(hand_r, 11.0, Color(0.98, 0.82, 0.66))
    var baton_tip: Vector2 = hand_r + Vector2(58.0, -66.0 - lift * 0.6)
    draw_line(hand_r, baton_tip, Color(0.96, 0.94, 0.88), 6.0)
    circ(baton_tip, 8.0 + baton_flash * 7.0, Color(0.98, 0.86, 0.42, 0.55 + baton_flash * 0.45))
    var stand: Rect2 = Rect2(cx - 58.0, floor_y - 96.0, 116.0, 62.0)
    rr(Rect2(stand.position.x, stand.position.y + 4.0, stand.size.x, stand.size.y), Color(0, 0, 0, 0.30), 8)
    rr(stand, Color(0.97, 0.94, 0.86), 8)
    for line_i in range(4):
        var ly: float = stand.position.y + 14.0 + float(line_i) * 12.0
        draw_line(Vector2(stand.position.x + 12.0, ly), Vector2(stand.position.x + stand.size.x - 12.0, ly), Color(0.45, 0.42, 0.48), 2.5)
    draw_line(Vector2(cx, stand.position.y + stand.size.y), Vector2(cx, floor_y - 24.0), Color(0.30, 0.28, 0.34), 7.0)
func _draw_tap_button() -> void:
    var r: Rect2 = _tap_rect()
    var active: bool = phase == "tap"
    var col: Color = Color(0.72, 0.30, 0.38) if active else Color(0.34, 0.32, 0.48)
    var lift: float = baton_flash * 4.0 if active else 0.0
    var body: Rect2 = Rect2(r.position.x, r.position.y - lift, r.size.x, r.size.y)
    rr(Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y), Color(0, 0, 0, 0.42), 22)
    rr(body, col, 22)
    rr_outline(body, Color(1, 1, 1, 0.45 + baton_flash * 0.5), 22, 4)
    var label: String = "TAP THE BEAT"
    if phase == "countin":
        label = "LISTEN TO THE COUNT-IN..."
    elif phase == "celebrate":
        label = "MOVEMENT COMPLETE"
    elif phase == "over":
        label = "TAKE A BOW"
    txt(label, r.position.x + r.size.x * 0.5, body.position.y + 45.0, 34, Color.WHITE, r.size.x - 40.0)
    for i in range(3):
        var cx: float = 150.0 + float(i) * 64.0
        var done: bool = i < passed_count
        var star_col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.28)
        if i == movement_idx and phase != "over":
            star_col = Color(0.55, 0.90, 1.0)
        star(Vector2(cx, r.position.y + 34.0), 17.0, star_col)
    txt("taps %d / 12" % taps_done, W - 170.0, r.position.y + 44.0, 28, Color(0.92, 0.90, 1.0), 220.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.28, 0.18, 0.48), Color(0.09, 0.07, 0.20))
    for i in range(7):
        var px: float = 90.0 + float(i) * 184.0
        var bob: float = sin(time * 2.6 + float(i) * 1.2) * 5.0
        circ(Vector2(px, top_pad - 30.0 + bob), 9.0, Color(0.98, 0.86, 0.42, 0.85))
        draw_line(Vector2(px + 8.0, top_pad - 30.0 + bob), Vector2(px + 8.0, top_pad - 58.0 + bob), Color(1, 1, 1, 0.60), 3.5)
    txt("CONDUCTOR TEMPO TRIALS", W * 0.5, top_pad + 40.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_stage()
    _draw_tap_button()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.11, 0.32, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.36, 0.60), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Steady as a heartbeat - the orchestra trusts you."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
