extends "res://scripts/game_base.gd"
## Calligraphy Stroke Studio - portrait brush tracing.
## Four invented glyphs, each built from ordered brush
## strokes. The current stroke glows as a dashed guide with
## a green start dot and a direction arrow. Drag your finger
## along it: progress advances while you stay within the
## tolerance band, and 90 percent coverage completes the
## stroke. Score rewards a steady, accurate hand.

const TOLERANCE: float = 46.0
const COMPLETE_AT: float = 0.90

var glyphs: Array = []
var glyph_idx: int = 0
var stroke_idx: int = 0
var guide: Array = []
var progress: int = 0
var drawing: bool = false
var awaiting_release: bool = false
var ink: Array = []
var finished_ink: Array = []
var dist_sum: float = 0.0
var dist_count: int = 0
var elapsed: float = 0.0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Calligraphy Stroke Studio", "tagline": "Trace each brush stroke in order and direction!", "howto": ["Start on the green dot of the glowing stroke.", "Drag slowly along the dashed guide line.", "Reach 90 percent coverage to finish a stroke.", "Complete all 4 glyphs for your studio grade."], "bg": Color(0.96, 0.90, 0.78), "accent": Color(0.78, 0.22, 0.20), "accent2": Color(0.16, 0.42, 0.40)}

func _glyph_data() -> Array:
    return [
        {"name": "Dawn Gate", "meaning": "first light", "strokes": [
            [Vector2(0.18, 0.24), Vector2(0.50, 0.20), Vector2(0.82, 0.24)],
            [Vector2(0.50, 0.12), Vector2(0.50, 0.48), Vector2(0.50, 0.86)],
            [Vector2(0.22, 0.66), Vector2(0.50, 0.54), Vector2(0.78, 0.66)]
        ]},
        {"name": "River Bend", "meaning": "flowing water", "strokes": [
            [Vector2(0.20, 0.16), Vector2(0.62, 0.16), Vector2(0.78, 0.30), Vector2(0.40, 0.44), Vector2(0.24, 0.58)],
            [Vector2(0.24, 0.58), Vector2(0.58, 0.66), Vector2(0.80, 0.82)],
            [Vector2(0.30, 0.34), Vector2(0.30, 0.84)],
            [Vector2(0.68, 0.40), Vector2(0.56, 0.58), Vector2(0.70, 0.78)]
        ]},
        {"name": "High Mountain", "meaning": "quiet strength", "strokes": [
            [Vector2(0.14, 0.82), Vector2(0.38, 0.34), Vector2(0.50, 0.16), Vector2(0.64, 0.36), Vector2(0.86, 0.82)],
            [Vector2(0.30, 0.60), Vector2(0.50, 0.52), Vector2(0.70, 0.60)],
            [Vector2(0.50, 0.16), Vector2(0.50, 0.86)],
            [Vector2(0.20, 0.86), Vector2(0.80, 0.86)]
        ]},
        {"name": "Lotus Bloom", "meaning": "calm heart", "strokes": [
            [Vector2(0.50, 0.14), Vector2(0.38, 0.36), Vector2(0.50, 0.56), Vector2(0.62, 0.36), Vector2(0.50, 0.14)],
            [Vector2(0.18, 0.34), Vector2(0.30, 0.56), Vector2(0.48, 0.60)],
            [Vector2(0.82, 0.34), Vector2(0.70, 0.56), Vector2(0.52, 0.60)],
            [Vector2(0.16, 0.74), Vector2(0.38, 0.86), Vector2(0.62, 0.86), Vector2(0.84, 0.74)],
            [Vector2(0.50, 0.62), Vector2(0.50, 0.90)]
        ]}
    ]

func start_game() -> void:
    glyphs = _glyph_data()
    glyph_idx = 0
    elapsed = 0.0
    dist_sum = 0.0
    dist_count = 0
    state = "play"
    transition_t = -1.0
    particles = []
    _start_glyph()
    msg = "Glyph 1: Dawn Gate. Start on the green dot!"
    msg_t = 3.6
    _update_hud()

func _paper_rect() -> Rect2:
    return Rect2(66.0, top_pad + 196.0, W - 132.0, 606.0)

func _current_glyph() -> Dictionary:
    if glyphs.is_empty():
        return {"name": "", "meaning": "", "strokes": []}
    var d: Dictionary = glyphs[glyph_idx]
    return d

func _strokes() -> Array:
    var d: Dictionary = _current_glyph()
    var a: Array = d["strokes"]
    return a

func _to_paper(n: Vector2) -> Vector2:
    var r: Rect2 = _paper_rect()
    return Vector2(r.position.x + n.x * r.size.x, r.position.y + n.y * r.size.y)

func resample_stroke(points: Array, step: float) -> Array:
    var out: Array = []
    if points.is_empty():
        return out
    var first: Vector2 = points[0]
    out.append(first)
    for i in range(1, points.size()):
        var a: Vector2 = points[i - 1]
        var b: Vector2 = points[i]
        var seg: float = a.distance_to(b)
        var pieces: int = maxi(1, int(ceil(seg / step)))
        for k in range(1, pieces + 1):
            var t: float = float(k) / float(pieces)
            out.append(a.lerp(b, t))
    return out

func advance_progress(guide_points: Array, current: int, p: Vector2, tol: float) -> Dictionary:
    var best: int = current
    var nearest: float = 99999.0
    var last: int = mini(guide_points.size() - 1, current + 14)
    for i in range(current, last + 1):
        var gp: Vector2 = guide_points[i]
        var dist: float = p.distance_to(gp)
        if dist < nearest:
            nearest = dist
        if dist <= tol and i + 1 > best:
            best = i + 1
    return {"progress": best, "dist": nearest}

func coverage_of(done_count: int, total: int) -> float:
    if total <= 0:
        return 0.0
    return clampf(float(done_count) / float(total), 0.0, 1.0)

func stroke_complete(done_count: int, total: int) -> bool:
    return coverage_of(done_count, total) >= COMPLETE_AT

func _load_guide() -> void:
    var strokes: Array = _strokes()
    var raw: Array = strokes[stroke_idx]
    var pixel_points: Array = []
    for entry in raw:
        var n: Vector2 = entry
        pixel_points.append(_to_paper(n))
    guide = resample_stroke(pixel_points, 16.0)
    progress = 0
    ink = []
    drawing = false
    awaiting_release = false

func _start_glyph() -> void:
    stroke_idx = 0
    finished_ink = []
    _load_guide()
    _update_hud()

func _avg_dist() -> float:
    if dist_count <= 0:
        return 0.0
    return dist_sum / float(dist_count)

func _update_hud() -> void:
    if ctx != null:
        var pct: int = int(coverage_of(progress, guide.size()) * 100.0)
        ctx.set_hud("GLYPH %d/4   STROKE %d/%d   %d%%" % [glyph_idx + 1, stroke_idx + 1, _strokes().size(), pct])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-240.0, -50.0)), "t": 0.0, "col": col})

func _trace_point(p: Vector2) -> void:
    if ink.is_empty():
        ink.append(p)
    else:
        var last_point: Vector2 = ink[ink.size() - 1]
        if last_point.distance_to(p) > 7.0:
            ink.append(p)
    var result: Dictionary = advance_progress(guide, progress, p, TOLERANCE)
    var new_progress: int = int(result["progress"])
    var dist: float = float(result["dist"])
    if dist < 140.0:
        dist_sum += dist
        dist_count += 1
    if new_progress > progress:
        progress = new_progress
        if progress % 9 == 0:
            _sfx("tap", 0.9 + coverage_of(progress, guide.size()) * 0.5)
        _update_hud()
    if stroke_complete(progress, guide.size()):
        _finish_stroke()

func _finish_stroke() -> void:
    finished_ink.append(ink.duplicate())
    drawing = false
    awaiting_release = true
    var end_point: Vector2 = guide[guide.size() - 1]
    _burst(end_point, Color(0.78, 0.22, 0.20), 16)
    _sfx("good", 1.05)
    if ctx != null:
        ctx.add_score(120)
    if stroke_idx >= _strokes().size() - 1:
        _finish_glyph()
        return
    stroke_idx += 1
    _load_guide()
    awaiting_release = true
    msg = "Stroke complete! Lift, then start stroke %d." % (stroke_idx + 1)
    msg_t = 2.6
    _update_hud()

func _finish_glyph() -> void:
    var d: Dictionary = _current_glyph()
    var bonus: int = maxi(150, 420 - int(_avg_dist()) * 4)
    _sfx("coin", 1.15)
    _burst(Vector2(W * 0.5, top_pad + 470.0), Color(0.16, 0.42, 0.40), 30)
    if ctx != null:
        ctx.add_score(bonus)
    state = "celebrate"
    transition_t = 2.0
    msg = "%s finished - %s. Bonus +%d!" % [str(d["name"]), str(d["meaning"]), bonus]
    msg_t = 2.4
    _update_hud()

func _next_glyph() -> void:
    transition_t = -1.0
    if glyph_idx >= glyphs.size() - 1:
        state = "over"
        var accuracy_bonus: int = maxi(0, 600 - int(_avg_dist()) * 9)
        var time_bonus: int = maxi(0, 500 - int(elapsed) * 3)
        _sfx("win")
        if ctx != null:
            ctx.add_score(accuracy_bonus + time_bonus)
            ctx.end_game(true, "MASTER CALLIGRAPHER - ALL 4 GLYPHS!")
        _update_hud()
        return
    glyph_idx += 1
    state = "play"
    _start_glyph()
    var d: Dictionary = _current_glyph()
    msg = "Glyph %d: %s (%s). Green dot first!" % [glyph_idx + 1, str(d["name"]), str(d["meaning"])]
    msg_t = 3.0
    _sfx("power", 0.95)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if state == "play" or state == "celebrate":
        elapsed += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_glyph()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 430.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_release(event):
        drawing = false
        awaiting_release = false
        return
    if awaiting_release:
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _paper_rect().grow(30.0).has_point(p):
            drawing = true
            _trace_point(p)
    elif event is InputEventScreenDrag and drawing:
        var drag: InputEventScreenDrag = event
        _trace_point(drag.position)

func smoke_exercise() -> Dictionary:
    var raw: Array = [Vector2(0, 0), Vector2(160, 0), Vector2(160, 160)]
    var dense: Array = resample_stroke(raw, 16.0)
    var on_path: Dictionary = advance_progress(dense, 0, Vector2(48, 4), TOLERANCE)
    var far: Dictionary = advance_progress(dense, 0, Vector2(400, 400), TOLERANCE)
    var data: Array = _glyph_data()
    var glyphs_ok: bool = data.size() == 4
    for entry in data:
        var d: Dictionary = entry
        var strokes: Array = d["strokes"]
        if strokes.size() < 3 or strokes.size() > 5:
            glyphs_ok = false
    var ok: bool = glyphs_ok and int(on_path["progress"]) > 0
    ok = ok and int(far["progress"]) == 0
    ok = ok and stroke_complete(90, 100) and not stroke_complete(80, 100)
    ok = ok and coverage_of(50, 100) == 0.5
    return {"ok": ok, "glyphs": data.size(), "advanced": int(on_path["progress"]), "far": int(far["progress"])}

func _draw_ink_trail(points: Array, col: Color, width: float) -> void:
    for i in range(points.size()):
        var p: Vector2 = points[i]
        circ(p, width * 0.5, col)
        if i > 0:
            var prev: Vector2 = points[i - 1]
            draw_line(prev, p, col, width)

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current_glyph()
    var left: Rect2 = Rect2(40.0, y, 330.0, 88.0)
    var right: Rect2 = Rect2(390.0, y, 290.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.22), 20)
    rr(left, Color(0.24, 0.18, 0.16, 0.97), 20)
    rr_outline(left, Color(0.98, 0.86, 0.55), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 165.0, y + 40.0, 30, Color.WHITE, 310.0)
    txt("means: " + str(d["meaning"]), left.position.x + 165.0, y + 72.0, 23, Color(0.98, 0.90, 0.72), 310.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.22), 20)
    rr(right, Color(0.16, 0.38, 0.36, 0.97), 20)
    rr_outline(right, Color(0.70, 0.92, 0.86), 20, 3)
    txt("GLYPH %d / 4" % (glyph_idx + 1), right.position.x + 145.0, y + 40.0, 30, Color.WHITE, 270.0)
    var total: int = _strokes().size()
    for i in range(total):
        var cx: float = right.position.x + 145.0 + (float(i) - float(total - 1) * 0.5) * 42.0
        var done: bool = i < stroke_idx or state != "play"
        var col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.35)
        if i == stroke_idx and state == "play":
            col = Color(0.55, 0.95, 0.80)
        circ(Vector2(cx, y + 66.0), 11.0, col)

func _draw_paper() -> void:
    var r: Rect2 = _paper_rect()
    rr(Rect2(r.position.x - 10.0, r.position.y - 2.0, r.size.x + 20.0, r.size.y + 24.0), Color(0.42, 0.28, 0.18), 24)
    rr(r, Color(0.99, 0.96, 0.88), 18)
    rr_outline(r, Color(0.78, 0.62, 0.42), 18, 3)
    for i in range(1, 4):
        var gx: float = r.position.x + r.size.x * float(i) / 4.0
        var gy: float = r.position.y + r.size.y * float(i) / 4.0
        draw_line(Vector2(gx, r.position.y + 16.0), Vector2(gx, r.position.y + r.size.y - 16.0), Color(0.85, 0.72, 0.55, 0.35), 2.0)
        draw_line(Vector2(r.position.x + 16.0, gy), Vector2(r.position.x + r.size.x - 16.0, gy), Color(0.85, 0.72, 0.55, 0.35), 2.0)
    var seal: Rect2 = Rect2(r.position.x + r.size.x - 76.0, r.position.y + r.size.y - 76.0, 52.0, 52.0)
    rr(seal, Color(0.78, 0.22, 0.20, 0.92), 10)
    txt("MSP", seal.position.x + 26.0, seal.position.y + 35.0, 22, Color.WHITE, 50.0)
    var strokes: Array = _strokes()
    for s in range(strokes.size()):
        if s == stroke_idx and state == "play":
            continue
        if s < finished_ink.size():
            continue
        var raw: Array = strokes[s]
        var pts: Array = []
        for entry in raw:
            var n: Vector2 = entry
            pts.append(_to_paper(n))
        var faint: Array = resample_stroke(pts, 18.0)
        _draw_ink_trail(faint, Color(0.55, 0.48, 0.42, 0.20), 13.0)
    for trail in finished_ink:
        var pts2: Array = trail
        _draw_ink_trail(pts2, Color(0.13, 0.11, 0.14, 0.96), 21.0)
    if state == "play" and guide.size() > 1:
        for i in range(1, guide.size()):
            if i % 2 == 0:
                continue
            var a: Vector2 = guide[i - 1]
            var b: Vector2 = guide[i]
            var done_part: bool = i <= progress
            var col: Color = Color(0.20, 0.62, 0.52, 0.95) if done_part else Color(0.78, 0.30, 0.26, 0.80)
            draw_line(a, b, col, 7.0)
        var start_point: Vector2 = guide[0]
        var end_point: Vector2 = guide[guide.size() - 1]
        circ(start_point, 17.0 + sin(time * 5.0) * 2.5, Color(0.20, 0.72, 0.42, 0.35))
        circ(start_point, 12.0, Color(0.20, 0.72, 0.42))
        circ(start_point, 5.0, Color.WHITE)
        ring(end_point, 13.0, Color(0.78, 0.22, 0.20), 4.5)
        var arrow_idx: int = mini(progress + 3, guide.size() - 1)
        var arrow_base: int = maxi(0, arrow_idx - 3)
        var ap: Vector2 = guide[arrow_idx]
        var bp: Vector2 = guide[arrow_base]
        var dir: Vector2 = (ap - bp).normalized()
        if dir.length() > 0.1:
            var side: Vector2 = Vector2(-dir.y, dir.x)
            var tri: PackedVector2Array = PackedVector2Array([ap + dir * 24.0, ap - dir * 10.0 + side * 13.0, ap - dir * 10.0 - side * 13.0])
            draw_colored_polygon(tri, Color(0.78, 0.22, 0.20))
    _draw_ink_trail(ink, Color(0.10, 0.09, 0.13, 0.97), 22.0)
    if drawing and not ink.is_empty():
        var tip: Vector2 = ink[ink.size() - 1]
        circ(tip, 15.0, Color(0.10, 0.09, 0.13, 0.35))
        circ(tip + Vector2(-4.0, -5.0), 4.0, Color(1, 1, 1, 0.55))

func _draw_progress() -> void:
    var r: Rect2 = _paper_rect()
    var y: float = r.position.y + r.size.y + 44.0
    var pct: float = coverage_of(progress, guide.size())
    txt("STROKE %d OF %d" % [stroke_idx + 1, _strokes().size()], 150.0, y + 8.0, 26, Color(0.30, 0.22, 0.18), 240.0)
    var bar: Rect2 = Rect2(272.0, y - 18.0, 300.0, 30.0)
    rr(bar, Color(0.30, 0.24, 0.20, 0.35), 15)
    if pct > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * pct, bar.size.y), Color(0.20, 0.62, 0.52), 15)
    rr_outline(bar, Color(0.42, 0.32, 0.24), 15, 3)
    txt("%d%%" % int(pct * 100.0), 632.0, y + 8.0, 30, Color(0.30, 0.22, 0.18), 90.0)
    var acc: String = "Steady hand: --"
    if dist_count > 0:
        acc = "Steady hand: %d px avg" % int(_avg_dist())
    txt(acc + "    Time %d s" % int(elapsed), W * 0.5, y + 58.0, 25, Color(0.42, 0.34, 0.28), W - 100.0)
    for i in range(4):
        var cx: float = W * 0.5 + (float(i) - 1.5) * 56.0
        var done: bool = i < glyph_idx or state == "over"
        var col: Color = Color(0.78, 0.22, 0.20) if done else Color(0.55, 0.46, 0.38, 0.45)
        if i == glyph_idx and state != "over":
            col = Color(0.16, 0.42, 0.40)
        star(Vector2(cx, y + 104.0), 15.0, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.97, 0.92, 0.80), Color(0.88, 0.76, 0.60))
    for i in range(6):
        var bx: float = 36.0 + float(i) * 132.0
        var sway: float = sin(time * 1.6 + float(i) * 1.2) * 5.0
        circ(Vector2(bx + sway, top_pad - 30.0), 11.0, Color(0.78, 0.22, 0.20, 0.75))
        draw_line(Vector2(bx + sway, top_pad - 52.0), Vector2(bx + sway, top_pad - 41.0), Color(0.42, 0.32, 0.24), 3.0)
    txt("CALLIGRAPHY STUDIO", W * 0.5, top_pad + 48.0, 40, Color(0.30, 0.20, 0.16), W - 60.0)
    _draw_cards()
    _draw_paper()
    _draw_progress()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"])
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.24, 0.18, 0.16, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.86, 0.55, 0.7), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Slow and smooth wins the studio grade."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 100.0)
