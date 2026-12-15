extends "res://scripts/game_base.gd"
## Cake Decorating Studio — tracing craft. Each cake shows a
## dotted icing guide on its top: a heart, a star, a flower, then
## a swirl. Press and drag the piping bag through the dots in
## order; each dot you touch pipes a bead of icing and joins the
## line. Finish the design before the timer bar empties or the
## cake is ruined (strike). Decorate 4 cakes to win; 3 ruined
## cakes loses.

const QUOTA: int = 4
const MAX_STRIKES: int = 3
const DOT_RADIUS: float = 58.0
const CAKE_C: Vector2 = Vector2(360.0, 565.0)
const PATTERN_NAMES: Array = ["HEART", "STAR", "FLOWER", "SWIRL"]
const ICING_COLS: Array = [Color(0.96, 0.42, 0.58), Color(0.99, 0.80, 0.30), Color(0.72, 0.50, 0.96), Color(0.40, 0.80, 0.94)]
const SPONGE_COLS: Array = [Color(0.99, 0.88, 0.78), Color(0.62, 0.42, 0.30), Color(0.98, 0.80, 0.86), Color(0.88, 0.76, 0.58)]

var cakes_done: int = 0
var strikes: int = 0
var cake_number: int = 0
var pattern: int = 0
var dots: Array = []
var dot_idx: int = 0
var timer: float = 26.0
var timer_max: float = 26.0
var pointer_pos: Vector2 = Vector2(360.0, 980.0)
var dragging: bool = false
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Cake Decorating Studio", "tagline": "Pipe the icing, beat the clock!", "howto": ["Press and drag through the icing dots in order.", "The glowing dot is always your next target.", "Finish the design before the timer empties.", "Decorate 4 cakes to win. 3 ruined loses."], "bg": Color(0.36, 0.24, 0.34), "accent": Color(0.96, 0.42, 0.58), "accent2": Color(0.99, 0.80, 0.30)}

func start_game() -> void:
    cakes_done = 0
    strikes = 0
    cake_number = 0
    state = "play"
    particles = []
    dragging = false
    pointer_pos = Vector2(W * 0.5, 980.0)
    _new_cake()
    msg = "Cake 1: drag through the heart dots!"
    msg_t = 3.6
    _update_hud()

func _new_cake() -> void:
    pattern = cake_number % 4
    dots = _make_dots(pattern)
    dot_idx = 0
    timer_max = maxf(17.0, 27.0 - float(cake_number) * 2.0)
    timer = timer_max

func _make_dots(kind: int) -> Array:
    var out: Array = []
    if kind == 0:
        for i in range(18):
            var t: float = float(i) * TAU / 18.0
            var sx: float = sin(t)
            var hx: float = 16.0 * sx * sx * sx
            var hy: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
            out.append(CAKE_C + Vector2(hx * 11.5, -hy * 10.5 - 58.0))
    elif kind == 1:
        var verts: Array = []
        for i in range(10):
            var ang: float = -PI * 0.5 + float(i) * PI / 5.0
            var rad: float = 198.0 if i % 2 == 0 else 84.0
            verts.append(CAKE_C + Vector2(cos(ang) * rad, sin(ang) * rad * 0.84))
        for i in range(10):
            var a: Vector2 = verts[i]
            var b: Vector2 = verts[(i + 1) % 10]
            out.append(a)
            out.append(a.lerp(b, 0.5))
    elif kind == 2:
        for i in range(20):
            var t2: float = float(i) * TAU / 20.0
            var rad2: float = 142.0 + 50.0 * cos(5.0 * t2)
            out.append(CAKE_C + Vector2(cos(t2) * rad2, sin(t2) * rad2 * 0.84))
    else:
        for i in range(18):
            var f: float = float(i) / 17.0
            var ang3: float = f * TAU * 2.2 - PI * 0.5
            var rad3: float = 22.0 + 168.0 * f
            out.append(CAKE_C + Vector2(cos(ang3) * rad3, sin(ang3) * rad3 * 0.84))
    return out

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CAKES %d/%d   RUINED %d/%d" % [cakes_done, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func check_pointer(p: Vector2) -> bool:
    if state != "play":
        return false
    var advanced: bool = false
    var guard: int = 0
    while dot_idx < dots.size() and guard < 4:
        var target: Vector2 = dots[dot_idx]
        if p.distance_to(target) > DOT_RADIUS:
            break
        dot_idx += 1
        advanced = true
        guard += 1
        var col: Color = ICING_COLS[pattern]
        _sfx("pop", 1.0 + float(dot_idx) * 0.035)
        _burst(target, col, 7)
        if ctx != null:
            ctx.add_score(15)
    if advanced and dot_idx >= dots.size():
        _cake_finished()
    return advanced

func _cake_finished() -> void:
    cakes_done += 1
    var time_bonus: int = int(timer) * 6
    _sfx("coin", 1.18)
    var col: Color = ICING_COLS[pattern]
    _burst(CAKE_C, col, 30)
    _burst(CAKE_C + Vector2(-130.0, 40.0), Color(0.99, 0.85, 0.45), 16)
    _burst(CAKE_C + Vector2(130.0, 40.0), Color(0.99, 0.85, 0.45), 16)
    if ctx != null:
        ctx.add_score(200 + time_bonus)
    _update_hud()
    if cakes_done >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "CAKE ARTIST - 4 CAKES DECORATED!")
        return
    msg = "Beautiful %s! +%d. Next cake!" % [str(PATTERN_NAMES[pattern]).to_lower(), 200 + time_bonus]
    msg_t = 2.8
    cake_number += 1
    _new_cake()

func _cake_ruined() -> void:
    strikes += 1
    _sfx("bad", 0.9)
    _burst(CAKE_C, Color(0.60, 0.55, 0.58), 22)
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "STUDIO CLOSED - %d CAKES DECORATED" % cakes_done)
        return
    msg = "Time up - cake ruined! %d/%d. Fresh cake!" % [strikes, MAX_STRIKES]
    msg_t = 3.0
    cake_number += 1
    _new_cake()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        timer -= delta
        if timer <= 0.0:
            timer = 0.0
            _cake_ruined()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if event is InputEventScreenDrag:
        pointer_pos = press_pos(event)
        dragging = true
        check_pointer(pointer_pos)
        return
    if is_press(event):
        pointer_pos = press_pos(event)
        dragging = true
        check_pointer(pointer_pos)
    elif is_release(event):
        dragging = false

func smoke_exercise() -> Dictionary:
    timer = 99.0
    timer_max = 99.0
    var before: int = dot_idx
    var first: Vector2 = dots[0]
    var hit: bool = check_pointer(first)
    var after_first: int = dot_idx
    if dot_idx < dots.size():
        var second: Vector2 = dots[dot_idx]
        check_pointer(second)
    return {"ok": hit and after_first > before and dot_idx > after_first, "dots": dot_idx, "total": dots.size(), "strikes": strikes}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(48):
        var ang: float = float(k) * TAU / 48.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _draw_cake() -> void:
    var sponge: Color = SPONGE_COLS[pattern]
    var icing: Color = ICING_COLS[pattern]
    _ellipse(Vector2(W * 0.5, 902.0), 292.0, 42.0, Color(0, 0, 0, 0.32))
    _ellipse(Vector2(W * 0.5, 890.0), 292.0, 42.0, Color(0.95, 0.94, 0.94))
    _ellipse(Vector2(W * 0.5, 884.0), 262.0, 34.0, Color(0.85, 0.84, 0.88))
    rr(Rect2(102.0, 726.0, W - 204.0, 152.0), Color(sponge.r * 0.92, sponge.g * 0.92, sponge.b * 0.92), 26)
    _ellipse(Vector2(W * 0.5, 726.0), 258.0, 52.0, sponge)
    for k in range(11):
        var dx: float = 132.0 + float(k) * 46.0
        var drip: float = 30.0 + sin(float(k) * 2.2) * 13.0
        circ(Vector2(dx, 742.0 + drip * 0.4), 17.0, icing)
        rr(Rect2(dx - 13.0, 726.0, 26.0, drip), icing, 11)
    rr(Rect2(142.0, 565.0, W - 284.0, 178.0), sponge, 26)
    _ellipse(Vector2(W * 0.5, 743.0), 218.0, 40.0, Color(sponge.r * 0.94, sponge.g * 0.94, sponge.b * 0.94))
    _ellipse(CAKE_C, 218.0, 184.0, Color(0.99, 0.96, 0.92))
    _ellipse(CAKE_C, 204.0, 171.0, Color(1.0, 0.98, 0.95))
    for k in range(14):
        var ang: float = float(k) * TAU / 14.0
        var rp: Vector2 = CAKE_C + Vector2(cos(ang) * 196.0, sin(ang) * 163.0)
        circ(rp, 15.0, icing)
        circ(rp + Vector2(-4.0, -5.0), 6.0, Color(1, 1, 1, 0.55))
    for k in range(26):
        var sang: float = float(k) * 2.399
        var srad: float = 34.0 + float(k % 7) * 24.0
        var sp: Vector2 = CAKE_C + Vector2(cos(sang) * srad, sin(sang) * srad * 0.82)
        var scol: Color = ICING_COLS[k % 4]
        draw_line(sp, sp + Vector2(cos(sang + 1.2) * 13.0, sin(sang + 1.2) * 13.0), Color(scol.r, scol.g, scol.b, 0.55), 5.0)
    for k in range(5):
        var cx: float = 190.0 + float(k) * 85.0
        circ(Vector2(cx, 812.0), 19.0, Color(0.88, 0.24, 0.32))
        circ(Vector2(cx - 6.0, 805.0), 6.0, Color(1, 1, 1, 0.75))
        draw_line(Vector2(cx, 796.0), Vector2(cx + 9.0, 778.0), Color(0.35, 0.55, 0.30), 5.0)

func _draw_design() -> void:
    var icing: Color = ICING_COLS[pattern]
    for k in range(dots.size() - 1):
        var a: Vector2 = dots[k]
        var b: Vector2 = dots[k + 1]
        draw_line(a, b, Color(0.62, 0.56, 0.60, 0.55), 5.0)
    if pattern == 0 or pattern == 1 or pattern == 2:
        var last: Vector2 = dots[dots.size() - 1]
        var first: Vector2 = dots[0]
        draw_line(last, first, Color(0.62, 0.56, 0.60, 0.55), 5.0)
    for k in range(maxi(0, dot_idx - 1)):
        var a2: Vector2 = dots[k]
        var b2: Vector2 = dots[k + 1]
        draw_line(a2, b2, icing, 17.0)
        circ(a2, 11.0, icing)
    if dot_idx >= dots.size() and dots.size() > 1:
        var la: Vector2 = dots[dots.size() - 2]
        var lb: Vector2 = dots[dots.size() - 1]
        draw_line(la, lb, icing, 17.0)
    for k in range(dots.size()):
        var dp: Vector2 = dots[k]
        if k < dot_idx:
            circ(dp, 14.0, icing)
            circ(dp + Vector2(-4.0, -5.0), 5.0, Color(1, 1, 1, 0.65))
        elif k == dot_idx:
            var pulse: float = 1.0 + sin(time * 7.0) * 0.22
            circ(dp, 20.0 * pulse, Color(icing.r, icing.g, icing.b, 0.35))
            ring(dp, 21.0 * pulse, icing, 6.0)
            circ(dp, 11.0, Color.WHITE)
            circ(dp, 6.0, icing)
            txt(str(k + 1), dp.x, dp.y - 34.0, 27, icing, 64.0)
        else:
            circ(dp, 9.0, Color(1, 1, 1, 0.92))
            ring(dp, 9.0, Color(0.62, 0.56, 0.60), 3.5)

func _draw_piping_bag() -> void:
    var tip: Vector2 = pointer_pos
    var icing: Color = ICING_COLS[pattern]
    var bag: PackedVector2Array = PackedVector2Array([tip + Vector2(6.0, -16.0), tip + Vector2(96.0, -138.0), tip + Vector2(146.0, -104.0), tip + Vector2(44.0, 6.0)])
    draw_colored_polygon(bag, Color(0.97, 0.94, 0.90))
    var band: PackedVector2Array = PackedVector2Array([tip + Vector2(66.0, -96.0), tip + Vector2(96.0, -138.0), tip + Vector2(146.0, -104.0), tip + Vector2(104.0, -66.0)])
    draw_colored_polygon(band, icing)
    draw_line(tip + Vector2(30.0, -44.0), tip + Vector2(112.0, -122.0), Color(0, 0, 0, 0.14), 6.0)
    var nozzle: PackedVector2Array = PackedVector2Array([tip + Vector2(-4.0, -22.0), tip + Vector2(30.0, -2.0), tip + Vector2(2.0, 8.0)])
    draw_colored_polygon(nozzle, Color(0.72, 0.74, 0.80))
    if dragging:
        circ(tip + Vector2(0, 8.0), 13.0, icing)
        circ(tip + Vector2(-4.0, 3.0), 5.0, Color(1, 1, 1, 0.65))
    else:
        ring(tip, 17.0, Color(1, 1, 1, 0.75), 4.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.56, 0.38, 0.50), Color(0.34, 0.22, 0.33))
    for k in range(5):
        var lx: float = 72.0 + float(k) * 144.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, 330.0), Color(0, 0, 0, 0.13), 5.0)
        circ(Vector2(lx, top_pad + 128.0), 9.0, Color(0.99, 0.85, 0.50, 0.8))
    txt("PIPE THE " + str(PATTERN_NAMES[pattern]) + " - FOLLOW THE DOTS", W * 0.5, top_pad + 52.0, 33, Color.WHITE, W - 50.0)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 1.5) * 82.0
        var done: bool = k < cakes_done
        var cc: Vector2 = Vector2(px, top_pad + 104.0)
        rr(Rect2(cc.x - 27.0, cc.y - 4.0, 54.0, 30.0), Color(0.99, 0.88, 0.78) if done else Color(1, 1, 1, 0.25), 8)
        _ellipse(cc + Vector2(0, -6.0), 27.0, 11.0, Color(ICING_COLS[k].r, ICING_COLS[k].g, ICING_COLS[k].b) if done else Color(1, 1, 1, 0.30))
        circ(cc + Vector2(0, -18.0), 8.0, Color(0.88, 0.24, 0.32) if done else Color(1, 1, 1, 0.30))
    var tbar: Rect2 = Rect2(80.0, 292.0, W - 160.0, 34.0)
    var tfrac: float = clampf(timer / timer_max, 0.0, 1.0)
    rr(Rect2(tbar.position.x, tbar.position.y + 6.0, tbar.size.x, tbar.size.y), Color(0, 0, 0, 0.32), 14)
    rr(tbar, Color(0.30, 0.20, 0.28), 14)
    var tcol: Color = Color(0.45, 0.90, 0.52) if tfrac > 0.35 else Color(0.96, 0.42, 0.38)
    if tfrac > 0.01:
        rr(Rect2(tbar.position.x, tbar.position.y, tbar.size.x * tfrac, tbar.size.y), tcol, 14)
    rr_outline(tbar, Color.WHITE, 14, 4)
    txt("TIME %d   DOTS %d/%d" % [int(ceil(timer)), dot_idx, dots.size()], W * 0.5, tbar.get_center().y + 11.0, 28, Color.WHITE, 420.0)
    rr(Rect2(0.0, 928.0, W, 112.0), Color(0.42, 0.28, 0.22), 0)
    draw_line(Vector2(0.0, 928.0), Vector2(W, 928.0), Color(0.60, 0.42, 0.32), 7.0)
    for k in range(4):
        var jx: float = 96.0 + float(k) * 176.0
        var jc: Color = ICING_COLS[k]
        rr(Rect2(jx - 34.0, 962.0, 68.0, 58.0), Color(0.94, 0.92, 0.90), 12)
        rr(Rect2(jx - 34.0, 986.0, 68.0, 34.0), jc, 10)
        rr(Rect2(jx - 26.0, 948.0, 52.0, 18.0), Color(0.45, 0.32, 0.24), 7)
        if k == pattern:
            rr_outline(Rect2(jx - 40.0, 942.0, 80.0, 84.0), Color(0.99, 0.85, 0.45), 14, 5)
    _draw_cake()
    _draw_design()
    _draw_piping_bag()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.22, 0.13, 0.21, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Drag the piping bag through the glowing dot."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)
