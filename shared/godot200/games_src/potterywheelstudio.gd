extends "res://scripts/game_base.gd"
## Pottery Wheel Studio - portrait clay shaping.
## Three commissions, each a vase profile of eight clay
## rows. Tap a row to select it, then tap NARROWER or WIDER
## to shape that row toward the golden ghost outline.
## When the silhouette matches, fire it in the kiln - but
## each commission survives only three firings.

const ROWS: int = 8
const MIN_W: int = 1
const MAX_W: int = 7
const START_W: int = 4
const PASS_DIFF: int = 3
const MAX_FIRINGS: int = 3
const UNIT_PX: float = 33.0
const ROW_H: float = 58.0

var commissions: Array = []
var commission_idx: int = 0
var clay: Array = []
var selected: int = 3
var firings: int = 0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var wobble_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Pottery Wheel Studio", "tagline": "Shape the clay to the golden outline, then fire it!", "howto": ["Tap a clay row to select it on the wheel.", "Use NARROWER and WIDER to match the outline.", "Fire in the kiln when the silhouette fits.", "Three firings per commission - make them count!"], "bg": Color(0.94, 0.85, 0.72), "accent": Color(0.80, 0.42, 0.24), "accent2": Color(0.25, 0.55, 0.52)}

func _commission_data() -> Array:
    return [
        {"name": "Classic Vase", "client": "for the flower shop", "glaze": Color(0.30, 0.62, 0.85), "profile": [3, 5, 6, 6, 5, 4, 3, 3]},
        {"name": "Tall Amphora", "client": "for the olive merchant", "glaze": Color(0.35, 0.72, 0.45), "profile": [2, 3, 4, 5, 5, 4, 3, 2]},
        {"name": "Round Jar", "client": "for the honey keeper", "glaze": Color(0.95, 0.62, 0.25), "profile": [4, 6, 7, 7, 6, 5, 3, 4]}
    ]

func start_game() -> void:
    commissions = _commission_data()
    commission_idx = 0
    state = "play"
    transition_t = -1.0
    particles = []
    wobble_t = 0.0
    _start_commission()
    msg = "Commission 1: Classic Vase. Shape rows to the gold!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if commissions.is_empty():
        return {"name": "", "client": "", "glaze": Color.WHITE, "profile": []}
    var d: Dictionary = commissions[commission_idx]
    return d

func _profile() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["profile"]
    return a

func fresh_clay() -> Array:
    var out: Array = []
    for i in range(ROWS):
        out.append(START_W)
    return out

func clamp_width(w: int, delta: int) -> int:
    return clampi(w + delta, MIN_W, MAX_W)

func profile_diff(mine: Array, target: Array) -> int:
    var total: int = 0
    var limit: int = mini(mine.size(), target.size())
    for i in range(limit):
        total += absi(int(mine[i]) - int(target[i]))
    return total

func exact_rows(mine: Array, target: Array) -> int:
    var total: int = 0
    var limit: int = mini(mine.size(), target.size())
    for i in range(limit):
        if int(mine[i]) == int(target[i]):
            total += 1
    return total

func match_percent(mine: Array, target: Array) -> int:
    var worst: int = ROWS * (MAX_W - MIN_W)
    var diff: int = profile_diff(mine, target)
    return clampi(100 - diff * 100 / worst, 0, 100)

func is_pass(diff: int) -> bool:
    return diff <= PASS_DIFF

func score_for_diff(diff: int) -> int:
    return maxi(200, 900 - diff * 100)

func _start_commission() -> void:
    clay = fresh_clay()
    selected = 3
    firings = 0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PIECE %d/3   MATCH %d%%   FIRINGS %d/%d" % [commission_idx + 1, match_percent(clay, _profile()), firings, MAX_FIRINGS])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-240.0, -50.0)), "t": 0.0, "col": col})

func _clay_top() -> float:
    return top_pad + 214.0

func _row_center_y(row: int) -> float:
    var from_top: int = ROWS - 1 - row
    return _clay_top() + float(from_top) * ROW_H + ROW_H * 0.5

func _narrow_rect() -> Rect2:
    return Rect2(46.0, top_pad + 756.0, 196.0, 76.0)

func _wide_rect() -> Rect2:
    return Rect2(262.0, top_pad + 756.0, 196.0, 76.0)

func _fire_rect() -> Rect2:
    return Rect2(478.0, top_pad + 756.0, 196.0, 76.0)

func _adjust(delta: int) -> void:
    var before: int = int(clay[selected])
    var after: int = clamp_width(before, delta)
    if after == before:
        msg = "That row can go no further that way."
        msg_t = 1.8
        _sfx("bad", 0.8)
        return
    clay[selected] = after
    wobble_t = 0.35
    _sfx("pop", 0.8 + float(after) * 0.07)
    var target_w: int = int(_profile()[selected])
    if after == target_w:
        msg = "Row %d is a perfect fit!" % (selected + 1)
        _burst(Vector2(W * 0.5, _row_center_y(selected)), Color(0.98, 0.85, 0.42), 8)
        _sfx("good", 1.15)
    elif absi(after - target_w) < absi(before - target_w):
        msg = "Closer to the outline. Keep shaping."
    else:
        msg = "Hmm, that moved away from the gold line."
    msg_t = 2.0
    _update_hud()

func _fire() -> void:
    firings += 1
    var diff: int = profile_diff(clay, _profile())
    if is_pass(diff):
        var points: int = score_for_diff(diff)
        var d: Dictionary = _current()
        var glaze: Color = d["glaze"]
        state = "celebrate"
        transition_t = 2.2
        _sfx("power", 0.9)
        _sfx("coin", 1.15)
        _burst(Vector2(W * 0.5, top_pad + 430.0), glaze, 34)
        if ctx != null:
            ctx.add_score(points)
        if diff == 0:
            msg = "Flawless silhouette! %s glazed. +%d" % [str(d["name"]), points]
        else:
            msg = "%s fired and glazed! +%d" % [str(d["name"]), points]
        msg_t = 2.6
        _update_hud()
        return
    _sfx("bad", 0.75)
    wobble_t = 0.6
    if firings >= MAX_FIRINGS:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE CLAY CRACKED IN THE KILN!")
        _update_hud()
        return
    msg = "Not yet - %d rows exact, shape is %d off. %d firing(s) left." % [exact_rows(clay, _profile()), diff, MAX_FIRINGS - firings]
    msg_t = 3.0
    _update_hud()

func _next_commission() -> void:
    transition_t = -1.0
    if commission_idx >= commissions.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 430.0), Color(0.98, 0.85, 0.42), 44)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "MASTER POTTER - ALL 3 COMMISSIONS!")
        _update_hud()
        return
    commission_idx += 1
    state = "play"
    _start_commission()
    var d: Dictionary = _current()
    msg = "Commission %d: %s %s." % [commission_idx + 1, str(d["name"]), str(d["client"])]
    msg_t = 3.2
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if wobble_t > 0.0:
        wobble_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_commission()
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
        if _narrow_rect().has_point(p):
            _adjust(-1)
            return
        if _wide_rect().has_point(p):
            _adjust(1)
            return
        if _fire_rect().has_point(p):
            _fire()
            return
        for row in range(ROWS):
            var cy: float = _row_center_y(row)
            var rect: Rect2 = Rect2(70.0, cy - ROW_H * 0.5, W - 140.0, ROW_H)
            if rect.has_point(p):
                selected = row
                _sfx("tap", 0.9 + float(row) * 0.04)
                msg = "Row %d selected (width %d, outline %d)." % [row + 1, int(clay[row]), int(_profile()[row])]
                msg_t = 1.8
                return

func smoke_exercise() -> Dictionary:
    var data: Array = _commission_data()
    var shapes_ok: bool = data.size() == 3
    for entry in data:
        var d: Dictionary = entry
        var profile: Array = d["profile"]
        if profile.size() != ROWS:
            shapes_ok = false
        for w in profile:
            var width: int = int(w)
            if width < MIN_W or width > MAX_W:
                shapes_ok = false
    var first: Dictionary = data[0]
    var target: Array = first["profile"]
    var start: Array = fresh_clay()
    var diff_ok: bool = profile_diff(target, target) == 0
    diff_ok = diff_ok and profile_diff(start, target) == 9
    diff_ok = diff_ok and exact_rows(start, target) == 1
    diff_ok = diff_ok and exact_rows(target, target) == 8
    var clamp_ok: bool = clamp_width(7, 1) == 7 and clamp_width(1, -1) == 1
    clamp_ok = clamp_ok and clamp_width(4, 1) == 5 and clamp_width(4, -1) == 3
    var score_ok: bool = score_for_diff(0) == 900 and score_for_diff(3) == 600
    score_ok = score_ok and is_pass(3) and not is_pass(4)
    var pct_ok: bool = match_percent(target, target) == 100
    var ok: bool = shapes_ok and diff_ok and clamp_ok and score_ok and pct_ok
    return {"ok": ok, "commissions": data.size(), "start_diff": profile_diff(start, target), "exact_start": exact_rows(start, target)}

func _draw_cards() -> void:
    var y: float = top_pad + 74.0
    var d: Dictionary = _current()
    var left: Rect2 = Rect2(40.0, y, 340.0, 88.0)
    var right: Rect2 = Rect2(400.0, y, 280.0, 88.0)
    rr(Rect2(left.position.x, y + 6.0, left.size.x, left.size.y), Color(0, 0, 0, 0.20), 20)
    rr(left, Color(0.58, 0.32, 0.20, 0.97), 20)
    rr_outline(left, Color(1.0, 0.88, 0.68), 20, 3)
    txt(str(d["name"]).to_upper(), left.position.x + 170.0, y + 40.0, 31, Color.WHITE, 320.0)
    txt(str(d["client"]), left.position.x + 170.0, y + 72.0, 23, Color(1.0, 0.88, 0.68), 320.0)
    rr(Rect2(right.position.x, y + 6.0, right.size.x, right.size.y), Color(0, 0, 0, 0.20), 20)
    rr(right, Color(0.22, 0.48, 0.46, 0.97), 20)
    rr_outline(right, Color(0.78, 0.95, 0.90), 20, 3)
    txt("MATCH %d%%" % match_percent(clay, _profile()), right.position.x + 140.0, y + 40.0, 30, Color.WHITE, 260.0)
    for i in range(MAX_FIRINGS):
        var cx: float = right.position.x + 140.0 + (float(i) - 1.0) * 46.0
        var col: Color = Color(1, 1, 1, 0.30) if i < firings else Color(0.98, 0.62, 0.30)
        circ(Vector2(cx, y + 66.0), 12.0, col)
        circ(Vector2(cx, y + 66.0), 5.0, Color(1.0, 0.92, 0.60))

func _draw_wheel_and_clay() -> void:
    var panel: Rect2 = Rect2(36.0, top_pad + 182.0, W - 72.0, 556.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.20), 26)
    rr(panel, Color(0.62, 0.47, 0.34), 26)
    rr(Rect2(panel.position.x + 14.0, panel.position.y + 14.0, panel.size.x - 28.0, panel.size.y - 28.0), Color(0.96, 0.88, 0.74), 20)
    for i in range(3):
        var sx: float = 86.0 + float(i) * 70.0
        var shelf_y: float = top_pad + 262.0 + float(i % 2) * 190.0
        if i == 1:
            sx = W - 86.0
        circ(Vector2(sx, shelf_y), 24.0, Color(0.72, 0.50, 0.36, 0.55))
        rr(Rect2(sx - 13.0, shelf_y - 40.0, 26.0, 22.0), Color(0.72, 0.50, 0.36, 0.55), 7)
    var d: Dictionary = _current()
    var glaze: Color = d["glaze"]
    var profile: Array = _profile()
    var wobble: float = 0.0
    if wobble_t > 0.0:
        wobble = sin(time * 34.0) * 4.0 * wobble_t
    var spin: float = sin(time * 2.6) * 3.0
    for row in range(ROWS):
        var cy: float = _row_center_y(row)
        var target_half: float = float(int(profile[row])) * UNIT_PX
        var ghost: Rect2 = Rect2(W * 0.5 - target_half, cy - ROW_H * 0.5 + 3.0, target_half * 2.0, ROW_H - 6.0)
        rr(ghost, Color(0.98, 0.85, 0.42, 0.20), 16)
        rr_outline(ghost, Color(0.88, 0.68, 0.20, 0.85), 16, 3)
    for row in range(ROWS):
        var cy2: float = _row_center_y(row)
        var half: float = float(int(clay[row])) * UNIT_PX + spin
        var clay_col: Color = Color(0.78, 0.48, 0.34)
        if state == "celebrate" or state == "over":
            clay_col = glaze
        if row % 2 == 1:
            clay_col = clay_col.darkened(0.07)
        var rect: Rect2 = Rect2(W * 0.5 - half + wobble, cy2 - ROW_H * 0.5 + 4.0, half * 2.0, ROW_H - 8.0)
        rr(rect, clay_col, 17)
        rr(Rect2(rect.position.x + 10.0, rect.position.y + 7.0, rect.size.x - 20.0, 12.0), Color(1, 1, 1, 0.22), 6)
        if int(clay[row]) == int(profile[row]):
            circ(Vector2(rect.position.x + rect.size.x - 22.0, cy2), 9.0, Color(0.45, 0.85, 0.50))
        if row == selected and state == "play":
            var sel: Rect2 = Rect2(64.0, cy2 - ROW_H * 0.5 + 1.0, W - 128.0, ROW_H - 2.0)
            rr_outline(sel, Color(0.25, 0.55, 0.52), 16, 4)
            var tri: PackedVector2Array = PackedVector2Array([Vector2(48.0, cy2 - 14.0), Vector2(48.0, cy2 + 14.0), Vector2(70.0, cy2)])
            draw_colored_polygon(tri, Color(0.25, 0.55, 0.52))
    var wheel_y: float = _clay_top() + float(ROWS) * ROW_H + 26.0
    draw_arc(Vector2(W * 0.5, wheel_y), 168.0, 0.0, PI, 40, Color(0.42, 0.32, 0.24), 20.0, true)
    draw_line(Vector2(W * 0.5 - 168.0, wheel_y), Vector2(W * 0.5 + 168.0, wheel_y), Color(0.42, 0.32, 0.24), 14.0)
    for i in range(7):
        var mx: float = W * 0.5 - 132.0 + float(i) * 44.0
        var off: float = fmod(time * 90.0 + float(i) * 44.0, 264.0) - 132.0
        circ(Vector2(W * 0.5 + off, wheel_y + 4.0), 5.0, Color(1, 1, 1, 0.45))
        circ(Vector2(mx, wheel_y + 30.0), 4.0, Color(0.42, 0.32, 0.24, 0.5))

func _draw_button(rect: Rect2, label: String, col: Color, size: int) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.30), 18)
    rr(rect, col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.70), 18, 3)
    txt(label, rect.position.x + rect.size.x * 0.5, rect.position.y + 50.0, size, Color.WHITE, rect.size.x - 14.0)

func _draw_controls() -> void:
    var dim: float = 0.35 if state != "play" else 0.0
    _draw_button(_narrow_rect(), "- NARROWER", Color(0.30, 0.55, 0.80).darkened(dim), 27)
    _draw_button(_wide_rect(), "WIDER +", Color(0.35, 0.72, 0.45).darkened(dim), 29)
    _draw_button(_fire_rect(), "FIRE KILN", Color(0.88, 0.40, 0.22).darkened(dim), 29)
    var info: String = "Row %d selected - width %d of %d" % [selected + 1, int(clay[selected]), int(_profile()[selected])]
    if state != "play":
        info = "Glaze shining in the studio light!"
    txt(info, W * 0.5, top_pad + 884.0, 26, Color(0.42, 0.30, 0.22), W - 90.0)
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < commission_idx or state == "over"
        var col: Color = Color(0.80, 0.42, 0.24) if done else Color(0.55, 0.46, 0.38, 0.45)
        if i == commission_idx and state != "over":
            col = Color(0.25, 0.55, 0.52)
        star(Vector2(cx, top_pad + 934.0), 15.0, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.96, 0.88, 0.75), Color(0.86, 0.70, 0.52))
    for i in range(6):
        var px: float = 62.0 + float(i) * 122.0
        var bob: float = sin(time * 2.0 + float(i) * 1.2) * 3.0
        circ(Vector2(px, top_pad - 34.0 + bob), 13.0, Color(0.80, 0.48, 0.32, 0.75))
        rr(Rect2(px - 8.0, top_pad - 56.0 + bob, 16.0, 14.0), Color(0.80, 0.48, 0.32, 0.75), 5)
    txt("POTTERY WHEEL STUDIO", W * 0.5, top_pad + 48.0, 39, Color(0.40, 0.26, 0.18), W - 60.0)
    _draw_cards()
    _draw_wheel_and_clay()
    _draw_controls()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.34, 0.24, 0.18, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.50, 0.70), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Match every row to the golden outline."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
