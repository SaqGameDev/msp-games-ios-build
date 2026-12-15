extends "res://scripts/game_base.gd"
## Whack a Sprout — portrait 720x1280. Sprouts pop out of twelve garden
## plots; tap to water them into flowers before they wilt. Spiky purple
## weeds must never be tapped, and golden sprouts are worth a bonus.
## Water thirty to win, three hearts, and the garden speeds up.

const WIN_WATERED: int = 30
const COLS: int = 3
const ROWS: int = 4
const FLOWER_COLS: Array = [Color(0.98, 0.55, 0.70), Color(0.99, 0.82, 0.35),
    Color(0.85, 0.60, 0.98), Color(0.98, 0.62, 0.42), Color(0.95, 0.95, 0.98)]

var watered: int = 0
var hearts: int = 3
var weeds_hit: int = 0
var golden_got: int = 0
var state: String = "play"
var plants: Array = []       # {cell, kind, t, life, col}
var spawn_t: float = 0.4
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Whack a Sprout",
        "tagline": "Water the sprouts, dodge the weeds!",
        "howto": ["Sprouts pop up in the garden plots.",
            "Tap a sprout to water it into a flower.",
            "Never tap the spiky purple weeds!",
            "Water 30 sprouts to win. Golden ones bonus!"],
        "bg": Color(0.35, 0.68, 0.88), "accent": Color(0.45, 0.85, 0.40),
        "accent2": Color(0.99, 0.82, 0.35)}

func start_game() -> void:
    watered = 0
    hearts = 3
    weeds_hit = 0
    golden_got = 0
    state = "play"
    plants = []
    spawn_t = 0.35
    shake_t = 0.0
    particles = []
    msg = "Tap the green sprouts to water them!"
    msg_t = 3.0
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("WATERED %d/%d   HEARTS %d" % [watered, WIN_WATERED,
        maxi(hearts, 0)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-340, -40)), "t": 0.0, "col": col})

func _cell_rect(cell: int) -> Rect2:
    var col: int = cell % COLS
    var row: int = cell / COLS
    var cw: float = 196.0
    var ch: float = 168.0
    var x0: float = W * 0.5 - (cw * 3.0 + 36.0) * 0.5
    return Rect2(x0 + float(col) * (cw + 18.0),
        top_pad + 168.0 + float(row) * (ch + 16.0), cw, ch)

func _cell_center(cell: int) -> Vector2:
    var r: Rect2 = _cell_rect(cell)
    return Vector2(r.get_center().x, r.position.y + r.size.y * 0.42)

func _occupied(cell: int) -> bool:
    for p in plants:
        var d: Dictionary = p
        if int(d["cell"]) == cell:
            return true
    return false

func _spawn() -> void:
    var free: Array = []
    for cell in range(COLS * ROWS):
        if not _occupied(cell):
            free.append(cell)
    if free.is_empty():
        return
    var cell: int = int(free[rng.randi_range(0, free.size() - 1)])
    var roll: float = rng.randf()
    var weed_chance: float = minf(0.34, 0.20 + float(watered) * 0.005)
    var kind: String = "sprout"
    if roll < 0.08:
        kind = "golden"
    elif roll < 0.08 + weed_chance:
        kind = "weed"
    var life: float = maxf(0.95, 2.0 - float(watered) * 0.032)
    if kind == "golden":
        life *= 0.75
    var fc: Color = FLOWER_COLS[rng.randi_range(0, FLOWER_COLS.size() - 1)]
    plants.append({"cell": cell, "kind": kind, "t": 0.0, "life": life,
        "col": fc})

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    for i in range(plants.size()):
        var d: Dictionary = plants[i]
        var cell: int = int(d["cell"])
        if not _cell_rect(cell).has_point(p):
            continue
        var kind: String = d["kind"]
        if kind == "flower":
            continue
        var center: Vector2 = _cell_center(cell)
        if kind == "weed":
            plants.remove_at(i)
            hearts -= 1
            weeds_hit += 1
            shake_t = 0.35
            _sfx("hurt", 0.9)
            _burst(center, Color(0.66, 0.34, 0.96), 20)
            msg = "Ouch! That was a weed. Hearts left: %d" % maxi(hearts, 0)
            msg_t = 2.2
            _update_hud()
            if hearts <= 0:
                state = "over"
                if ctx != null:
                    ctx.end_game(false, "THE WEEDS WIN - %d WATERED" % watered)
            return true
        # sprout or golden: water it into a flower
        d["kind"] = "flower"
        d["t"] = 0.0
        d["life"] = 0.85
        plants[i] = d
        watered += 1
        var pts: int = 10
        if kind == "golden":
            pts = 50
            golden_got += 1
            _sfx("coin", 1.2)
            _burst(center, Color(0.99, 0.85, 0.35), 30)
            msg = "Golden sprout! +%d bonus points" % pts
        else:
            _sfx("pop", 1.05 + float(watered % 8) * 0.03)
            _burst(center, Color(0.45, 0.80, 0.98), 16)
            msg = "Watered! %d of %d sprouts blooming." % [watered, WIN_WATERED]
        _add(pts)
        msg_t = 1.8
        _update_hud()
        if watered >= WIN_WATERED:
            state = "over"
            if ctx != null:
                ctx.end_game(true, "GARDEN IN FULL BLOOM!")
        return true
    _sfx("tap", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        spawn_t -= delta
        var active: int = 0
        for p in plants:
            var d0: Dictionary = p
            if String(d0["kind"]) != "flower":
                active += 1
        var max_active: int = 3 + mini(3, watered / 8)
        if spawn_t <= 0.0 and active < max_active:
            _spawn()
            spawn_t = maxf(0.42, 1.05 - float(watered) * 0.02)
        elif spawn_t <= 0.0:
            spawn_t = 0.18
    var kept: Array = []
    for p in plants:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        if float(d["t"]) < float(d["life"]):
            kept.append(d)
        elif String(d["kind"]) == "sprout" and state == "play":
            msg = "A sprout wilted... keep watering!"
            msg_t = 1.4
    plants = kept
    var kept_p: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept_p.append(d)
    particles = kept_p

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    plants = [{"cell": 5, "kind": "sprout", "t": 0.0, "life": 2.0,
        "col": Color(0.98, 0.55, 0.70)}]
    state = "play"
    var before: int = watered
    tap_at(_cell_center(5))
    return {"ok": watered == before + 1, "watered": watered}

func _draw_heart(p: Vector2, r: float, col: Color) -> void:
    circ(p + Vector2(-r * 0.48, -r * 0.25), r * 0.55, col)
    circ(p + Vector2(r * 0.48, -r * 0.25), r * 0.55, col)
    var pts: PackedVector2Array = PackedVector2Array([
        p + Vector2(-r * 0.95, -r * 0.05), p + Vector2(r * 0.95, -r * 0.05),
        p + Vector2(0, r * 1.05)])
    draw_colored_polygon(pts, col)

func _draw_plant(d: Dictionary) -> void:
    var cell: int = int(d["cell"])
    var kind: String = d["kind"]
    var t: float = float(d["t"])
    var life: float = float(d["life"])
    var base: Vector2 = _cell_center(cell) + Vector2(0, 52.0)
    var grow: float = clampf(t / 0.22, 0.0, 1.0)
    var wilt: float = 1.0
    if kind != "flower" and life - t < 0.35:
        wilt = clampf((life - t) / 0.35, 0.25, 1.0)
    var sway: float = sin(time * 3.0 + float(cell) * 1.7) * 5.0
    var top: Vector2 = base + Vector2(sway, -92.0 * grow * wilt)
    if kind == "weed":
        var stem: Color = Color(0.36, 0.20, 0.52)
        draw_line(base, top, stem, 11.0)
        for i in range(7):
            var ang: float = -PI * 0.5 + (float(i) - 3.0) * 0.42
            var tip: Vector2 = top + Vector2(cos(ang), sin(ang)) * 52.0 * grow
            draw_line(top, tip, Color(0.55, 0.28, 0.82), 8.0)
            circ(tip, 8.0, Color(0.72, 0.40, 0.98))
        circ(top, 17.0 * grow, Color(0.45, 0.22, 0.70))
        circ(top + Vector2(-6, -3), 4.0, Color(0.98, 0.85, 0.35))
        circ(top + Vector2(6, -3), 4.0, Color(0.98, 0.85, 0.35))
        draw_arc(top + Vector2(0, 8), 8.0, 1.15 * PI, 1.85 * PI, 12,
            Color(0.98, 0.85, 0.35), 3.5, true)
        return
    var golden: bool = kind == "golden"
    var stem_col: Color = Color(0.85, 0.62, 0.18) if golden else Color(0.26, 0.62, 0.30)
    var leaf_col: Color = Color(0.99, 0.82, 0.30) if golden else Color(0.38, 0.85, 0.40)
    if golden:
        circ(top, 58.0 + sin(time * 6.0) * 6.0, Color(0.99, 0.85, 0.35, 0.30))
    draw_line(base, top, stem_col, 11.0)
    for side in range(2):
        var sgn: float = -1.0 if side == 0 else 1.0
        var leaf_c: Vector2 = base.lerp(top, 0.55) + Vector2(sgn * 30.0, -8.0)
        var leaf: PackedVector2Array = PackedVector2Array([
            leaf_c + Vector2(-sgn * 30.0, 14.0) * grow,
            leaf_c + Vector2(sgn * 6.0, -26.0) * grow,
            leaf_c + Vector2(sgn * 38.0, 10.0) * grow])
        draw_colored_polygon(leaf, leaf_col)
    if kind == "flower":
        var fc: Color = d["col"]
        for i in range(6):
            var ang: float = float(i) * TAU / 6.0 + time * 0.6
            circ(top + Vector2(cos(ang), sin(ang)) * 27.0 * grow,
                21.0 * grow, fc)
        circ(top, 17.0 * grow, Color(0.99, 0.85, 0.40))
        circ(top + Vector2(-5, -2), 3.5, Color(0.30, 0.20, 0.10))
        circ(top + Vector2(5, -2), 3.5, Color(0.30, 0.20, 0.10))
    else:
        circ(top + Vector2(-17, -8) * grow, 20.0 * grow, leaf_col)
        circ(top + Vector2(17, -8) * grow, 20.0 * grow, leaf_col)
        circ(top + Vector2(0, -24) * grow, 17.0 * grow,
            leaf_col.lightened(0.18))
        circ(top + Vector2(-6, -4), 3.5, Color(0.14, 0.30, 0.16))
        circ(top + Vector2(6, -4), 3.5, Color(0.14, 0.30, 0.16))
        if golden:
            star(top + Vector2(34, -44), 15.0, Color(1.0, 0.92, 0.50),
                time * 3.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.74, 0.96), Color(0.72, 0.90, 0.98))
    circ(Vector2(620, top_pad + 66), 42.0, Color(0.99, 0.88, 0.50))
    ring(Vector2(620, top_pad + 66), 56.0, Color(0.99, 0.88, 0.50, 0.45), 6.0)
    for i in range(3):
        var cx: float = fmod(float(i) * 280.0 + time * 18.0, W + 220.0) - 110.0
        var cy: float = top_pad + 52.0 + float(i % 2) * 44.0
        circ(Vector2(cx, cy), 30.0, Color(1, 1, 1, 0.9))
        circ(Vector2(cx + 38, cy + 6), 24.0, Color(1, 1, 1, 0.9))
        circ(Vector2(cx - 38, cy + 8), 22.0, Color(1, 1, 1, 0.9))
    # hearts and progress
    for i in range(3):
        var hp: Vector2 = Vector2(58.0 + float(i) * 54.0, top_pad + 52.0)
        var hc: Color = Color(0.95, 0.30, 0.42) if i < hearts else Color(1, 1, 1, 0.35)
        _draw_heart(hp, 20.0, hc)
    var bar: Rect2 = Rect2(230.0, top_pad + 36.0, W - 380.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.30), 13)
    var frac: float = clampf(float(watered) / float(WIN_WATERED), 0.0, 1.0)
    if frac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac,
            bar.size.y), Color(0.42, 0.88, 0.42), 13)
    txt("%d/%d" % [watered, WIN_WATERED], bar.get_center().x,
        bar.get_center().y + 9.0, 26, Color.WHITE, 160.0)
    txt("GOLDEN x%d" % golden_got, W - 96.0, top_pad + 112.0, 26,
        Color(0.72, 0.52, 0.10), 180.0)
    # fence behind the plots
    var fence_y: float = top_pad + 128.0
    rr(Rect2(0, fence_y + 26.0, W, 14.0), Color(0.72, 0.52, 0.32), 0)
    for i in range(12):
        var fx: float = 18.0 + float(i) * 60.0
        rr(Rect2(fx, fence_y, 34.0, 64.0), Color(0.80, 0.60, 0.38), 8)
        var tip: PackedVector2Array = PackedVector2Array([
            Vector2(fx, fence_y + 6), Vector2(fx + 17, fence_y - 14),
            Vector2(fx + 34, fence_y + 6)])
        draw_colored_polygon(tip, Color(0.80, 0.60, 0.38))
    # lawn
    rr(Rect2(0, top_pad + 150.0, W, H - top_pad - 150.0),
        Color(0.42, 0.78, 0.42), 0)
    for i in range(16):
        var gx: float = 26.0 + float(i) * 44.0
        var gy: float = H - 210.0 + float(i % 4) * 36.0
        draw_line(Vector2(gx, gy), Vector2(gx - 6, gy - 22),
            Color(0.32, 0.68, 0.34), 4.0)
        draw_line(Vector2(gx + 8, gy), Vector2(gx + 14, gy - 20),
            Color(0.32, 0.68, 0.34), 4.0)
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 65.0) * 9.0 * shake_t / 0.35
    # soil plots
    for cell in range(COLS * ROWS):
        var r: Rect2 = _cell_rect(cell)
        r.position.x += shake
        rr(Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y),
            Color(0, 0, 0, 0.18), 24)
        rr(r, Color(0.45, 0.30, 0.18), 24)
        rr(Rect2(r.position.x + 12.0, r.position.y + 12.0, r.size.x - 24.0,
            r.size.y - 24.0), Color(0.54, 0.37, 0.23), 18)
        for k in range(3):
            var fy: float = r.position.y + 44.0 + float(k) * 42.0
            draw_line(Vector2(r.position.x + 26.0, fy),
                Vector2(r.position.x + r.size.x - 26.0, fy),
                Color(0, 0, 0, 0.14), 6.0)
        circ(Vector2(r.get_center().x, r.position.y + r.size.y * 0.42 + 56.0),
            30.0, Color(0.38, 0.25, 0.15))
    for p in plants:
        var d: Dictionary = p
        _draw_plant(d)
    # watering can mascot in the corner
    var can: Vector2 = Vector2(84.0, H - 196.0 + sin(time * 2.4) * 5.0)
    rr(Rect2(can.x - 46.0, can.y - 34.0, 92.0, 72.0), Color(0.30, 0.62, 0.88), 14)
    draw_line(can + Vector2(40, -16), can + Vector2(88, -44),
        Color(0.30, 0.62, 0.88), 16.0)
    circ(can + Vector2(94, -48), 15.0, Color(0.22, 0.50, 0.76))
    draw_arc(can + Vector2(-8, -36), 34.0, PI, TAU, 20,
        Color(0.22, 0.50, 0.76), 9.0, true)
    circ(can + Vector2(-16, -4), 5.0, Color(0.10, 0.20, 0.34))
    circ(can + Vector2(16, -4), 5.0, Color(0.10, 0.20, 0.34))
    draw_arc(can + Vector2(0, 8), 15.0, 0.15 * PI, 0.85 * PI, 16,
        Color(0.10, 0.20, 0.34), 4.5, true)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 52.0)
    rr(pill, Color(0.10, 0.30, 0.14, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Green good, purple bad, gold great!"
    txt(line, W * 0.5, H - 84.0, 25, Color.WHITE, W - 130.0)
