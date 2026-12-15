extends "res://scripts/game_base.gd"
## Quick Draw Targets — landscape 1280x720. A sunset shooting gallery:
## bullseye targets pop up all over the fairground for a heartbeat or two.
## Tap them fast to build a combo, but never tap the white surrender flags
## or the friendly birds — those cost a heart. Hit 30 targets to win.

const WIN_HITS: int = 30
const START_HEARTS: int = 3
const KIND_TARGET: int = 0
const KIND_FLAG: int = 1
const KIND_BIRD: int = 2

var hits: int = 0
var hearts: int = START_HEARTS
var combo: int = 0
var best_combo: int = 0
var shots: int = 0
var expired: int = 0
var state: String = "play"
var targets: Array = []      # {pos, kind, t, life, r, seed}
var spawn_t: float = 0.4
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var floaters: Array = []     # {pos, text, t, col}
var muzzle_t: float = 0.0
var muzzle_pos: Vector2 = Vector2.ZERO
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Quick Draw Targets",
        "tagline": "Fast fingers, steady aim, spare the birds!",
        "howto": ["Bullseye targets pop up all over the gallery.",
            "Tap them before they duck away to build your combo.",
            "Never tap a white flag or a friendly bird - heart lost!",
            "Hit 30 targets to win. You have 3 hearts."],
        "bg": Color(0.36, 0.20, 0.30), "accent": Color(0.99, 0.78, 0.32),
        "accent2": Color(0.98, 0.52, 0.38)}

func start_game() -> void:
    hits = 0
    hearts = START_HEARTS
    combo = 0
    best_combo = 0
    shots = 0
    expired = 0
    state = "play"
    targets = []
    particles = []
    floaters = []
    spawn_t = 0.35
    muzzle_t = 0.0
    shake_t = 0.0
    msg = "Targets up! Tap the bullseyes, spare the flags and birds!"
    msg_t = 3.0
    _update_hud()

func _progress() -> float:
    return clampf(float(hits) / float(WIN_HITS), 0.0, 1.0)

func _spawn_interval() -> float:
    return lerpf(0.92, 0.46, _progress())

func _target_life() -> float:
    return lerpf(2.0, 1.08, _progress())

func _max_active() -> int:
    return 3 + int(_progress() * 3.99)

func _decoy_chance() -> float:
    return lerpf(0.16, 0.32, _progress())

func _play_rect() -> Rect2:
    return Rect2(76.0, top_pad + 104.0, W - 152.0, H - top_pad - 214.0)

func spawn_target(kind: int, pos: Vector2) -> void:
    targets.append({"pos": pos, "kind": kind, "t": 0.0,
        "life": _target_life() * rng.randf_range(0.92, 1.12),
        "r": rng.randf_range(52.0, 62.0), "seed": rng.randf_range(0.0, TAU)})

func _spawn_random() -> void:
    var area: Rect2 = _play_rect()
    var pos: Vector2 = Vector2(W * 0.5, area.get_center().y)
    for attempt in range(24):
        var cand: Vector2 = Vector2(
            rng.randf_range(area.position.x + 64.0, area.position.x + area.size.x - 64.0),
            rng.randf_range(area.position.y + 58.0, area.position.y + area.size.y - 58.0))
        var clear: bool = true
        for t in targets:
            var td: Dictionary = t
            var tp: Vector2 = td["pos"]
            if cand.distance_to(tp) < 168.0:
                clear = false
        pos = cand
        if clear:
            break
    var kind: int = KIND_TARGET
    if rng.randf() < _decoy_chance():
        kind = KIND_FLAG if rng.randf() < 0.5 else KIND_BIRD
    spawn_target(kind, pos)

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("HITS %d/%d   COMBO x%d" % [hits, WIN_HITS, combo])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-260, 260), rng.randf_range(-360, -40)),
            "t": 0.0, "col": col})

func _floater(p: Vector2, s: String, col: Color) -> void:
    floaters.append({"pos": p, "text": s, "t": 0.0, "col": col})

func _lose_heart(reason: String, p: Vector2) -> void:
    hearts -= 1
    combo = 0
    shake_t = 0.35
    _sfx("hurt", 0.9)
    _burst(p, Color(0.96, 0.42, 0.42), 22)
    _floater(p + Vector2(0, -64), "HEART LOST!", Color(1.0, 0.55, 0.50))
    if hearts <= 0:
        state = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "OUT OF HEARTS - %d HITS" % hits)
    else:
        msg = reason + "  %d heart%s left!" % [hearts, "" if hearts == 1 else "s"]
        msg_t = 2.4
        _update_hud()

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    shots += 1
    muzzle_t = 0.16
    muzzle_pos = p
    # Nearest pop-up wins the tap, so overlaps stay fair.
    var best_i: int = -1
    var best_d: float = 100000.0
    for i in range(targets.size()):
        var td: Dictionary = targets[i]
        var tp: Vector2 = td["pos"]
        var d: float = p.distance_to(tp)
        if d <= float(td["r"]) + 26.0 and d < best_d:
            best_d = d
            best_i = i
    if best_i < 0:
        if combo >= 4:
            msg = "Missed! Combo of %d gone." % combo
            msg_t = 1.8
        combo = 0
        _sfx("tap", 0.65)
        _burst(p, Color(0.92, 0.82, 0.62), 6)
        _update_hud()
        return false
    var hit_d: Dictionary = targets[best_i]
    var kind: int = int(hit_d["kind"])
    var hp: Vector2 = hit_d["pos"]
    targets.remove_at(best_i)
    if kind == KIND_FLAG:
        _lose_heart("That was a white flag of surrender!", hp)
        return true
    if kind == KIND_BIRD:
        _lose_heart("That friendly bird was just visiting!", hp)
        return true
    hits += 1
    combo += 1
    best_combo = maxi(best_combo, combo)
    var pts: int = 50 + mini(combo - 1, 12) * 10
    if best_d < 20.0:
        pts += 30
        _floater(hp + Vector2(0, -72), "BULLSEYE +%d" % pts, Color(1.0, 0.88, 0.45))
        _sfx("coin", 1.1 + float(mini(combo, 10)) * 0.03)
    else:
        _floater(hp + Vector2(0, -72), "+%d" % pts, Color.WHITE)
        _sfx("hit", 0.95 + float(mini(combo, 10)) * 0.035)
    _add(pts)
    _burst(hp, Color(0.99, 0.80, 0.35), 20)
    _burst(hp, Color(0.95, 0.45, 0.38), 10)
    if combo > 0 and combo % 8 == 0:
        msg = "Combo x%d - the crowd goes wild!" % combo
        msg_t = 2.0
        _sfx("power", 1.05)
    if hits >= WIN_HITS:
        state = "over"
        _add(hearts * 100)
        _burst(Vector2(W * 0.5, H * 0.42), Color(0.99, 0.85, 0.40), 46)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "SHARPSHOOTER - 30 TARGETS DOWN!")
        return true
    _update_hud()
    return true

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if muzzle_t > 0.0:
        muzzle_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        spawn_t -= delta
        if spawn_t <= 0.0 and targets.size() < _max_active():
            _spawn_random()
            spawn_t = _spawn_interval() * rng.randf_range(0.75, 1.2)
        elif spawn_t <= 0.0:
            spawn_t = 0.12
        var kept: Array = []
        for t in targets:
            var td: Dictionary = t
            td["t"] = float(td["t"]) + delta
            if float(td["t"]) >= float(td["life"]):
                if int(td["kind"]) == KIND_TARGET:
                    expired += 1
                    if combo >= 5:
                        msg = "One ducked away - combo broken!"
                        msg_t = 1.7
                    combo = 0
                    var tp: Vector2 = td["pos"]
                    _burst(tp, Color(0.75, 0.68, 0.58, 0.8), 6)
                    _update_hud()
            else:
                kept.append(td)
        targets = kept
    var kept_p: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept_p.append(d)
    particles = kept_p
    var kept_f: Array = []
    for f in floaters:
        var fd: Dictionary = f
        fd["t"] = float(fd["t"]) + delta
        var fp: Vector2 = fd["pos"]
        fd["pos"] = fp + Vector2(0, -58.0 * delta)
        if float(fd["t"]) < 1.05:
            kept_f.append(fd)
    floaters = kept_f

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    targets = []
    var centre: Vector2 = Vector2(W * 0.5, _play_rect().get_center().y)
    spawn_target(KIND_TARGET, centre)
    var before: int = hits
    var tapped: bool = tap_at(centre)
    return {"ok": tapped and hits == before + 1, "hits": hits, "combo": combo}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_cactus(c: Vector2, s: float) -> void:
    var col: Color = Color(0.22, 0.48, 0.34)
    rr(Rect2(c.x - s * 0.16, c.y - s, s * 0.32, s), col, int(s * 0.16))
    rr(Rect2(c.x - s * 0.52, c.y - s * 0.72, s * 0.24, s * 0.42), col, int(s * 0.12))
    rr(Rect2(c.x - s * 0.52, c.y - s * 0.42, s * 0.40, s * 0.22), col, int(s * 0.11))
    rr(Rect2(c.x + s * 0.28, c.y - s * 0.86, s * 0.24, s * 0.50), col, int(s * 0.12))
    rr(Rect2(c.x + s * 0.12, c.y - s * 0.48, s * 0.40, s * 0.22), col, int(s * 0.11))

func _draw_target(td: Dictionary) -> void:
    var pos: Vector2 = td["pos"]
    var kind: int = int(td["kind"])
    var r: float = float(td["r"])
    var frac: float = clampf(float(td["t"]) / float(td["life"]), 0.0, 1.0)
    var pop: float = sin(clampf(frac, 0.0, 1.0) * PI)
    pop = clampf(pop * 1.6, 0.12, 1.0)
    var bob: float = sin(time * 5.0 + float(td["seed"])) * 4.0
    var c: Vector2 = pos + Vector2(0, bob + (1.0 - pop) * 34.0)
    var rr_now: float = r * pop
    # wooden stand and shadow
    circ(Vector2(pos.x, pos.y + r + 26.0), rr_now * 0.72, Color(0, 0, 0, 0.25))
    draw_line(c + Vector2(0, rr_now * 0.55), Vector2(pos.x, pos.y + r + 30.0),
        Color(0.42, 0.28, 0.16), 10.0)
    if kind == KIND_TARGET:
        circ(c, rr_now, Color(0.97, 0.94, 0.88))
        ring(c, rr_now, Color(0.45, 0.28, 0.16), 5.0)
        circ(c, rr_now * 0.76, Color(0.90, 0.30, 0.28))
        circ(c, rr_now * 0.52, Color(0.97, 0.94, 0.88))
        circ(c, rr_now * 0.30, Color(0.90, 0.30, 0.28))
        star(c, rr_now * 0.20, Color(0.99, 0.82, 0.34), time * 0.6)
        circ(c + Vector2(-rr_now * 0.34, -rr_now * 0.42), rr_now * 0.10,
            Color(1, 1, 1, 0.55))
    elif kind == KIND_FLAG:
        draw_line(c + Vector2(-rr_now * 0.42, rr_now * 0.95),
            c + Vector2(-rr_now * 0.42, -rr_now * 1.0), Color(0.40, 0.27, 0.16), 8.0)
        var wave: float = sin(time * 7.0 + float(td["seed"])) * rr_now * 0.10
        var flag: PackedVector2Array = PackedVector2Array([
            c + Vector2(-rr_now * 0.42, -rr_now * 1.0),
            c + Vector2(rr_now * 0.78, -rr_now * 0.86 + wave),
            c + Vector2(rr_now * 0.78, -rr_now * 0.18 + wave),
            c + Vector2(-rr_now * 0.42, -rr_now * 0.30)])
        draw_colored_polygon(flag, Color(0.98, 0.97, 0.94))
        draw_polyline(PackedVector2Array([flag[0], flag[1], flag[2], flag[3], flag[0]]),
            Color(0.72, 0.70, 0.66), 3.0, true)
        txt("PEACE", c.x + rr_now * 0.18, c.y - rr_now * 0.48, int(rr_now * 0.34),
            Color(0.45, 0.55, 0.68), rr_now * 1.3)
        circ(c + Vector2(-rr_now * 0.42, -rr_now * 1.06), rr_now * 0.12,
            Color(0.99, 0.80, 0.35))
    else:
        var flap: float = sin(time * 11.0 + float(td["seed"])) * rr_now * 0.30
        var wing_l: PackedVector2Array = PackedVector2Array([
            c + Vector2(-rr_now * 0.18, -rr_now * 0.10),
            c + Vector2(-rr_now * 1.05, -rr_now * 0.62 - flap),
            c + Vector2(-rr_now * 0.78, rr_now * 0.18)])
        var wing_r: PackedVector2Array = PackedVector2Array([
            c + Vector2(rr_now * 0.18, -rr_now * 0.10),
            c + Vector2(rr_now * 1.05, -rr_now * 0.62 - flap),
            c + Vector2(rr_now * 0.78, rr_now * 0.18)])
        draw_colored_polygon(wing_l, Color(0.55, 0.80, 0.98))
        draw_colored_polygon(wing_r, Color(0.55, 0.80, 0.98))
        circ(c, rr_now * 0.58, Color(0.72, 0.90, 1.0))
        circ(c + Vector2(0, rr_now * 0.20), rr_now * 0.36, Color(0.97, 0.99, 1.0))
        circ(c + Vector2(rr_now * 0.30, -rr_now * 0.48), rr_now * 0.34,
            Color(0.72, 0.90, 1.0))
        var beak: PackedVector2Array = PackedVector2Array([
            c + Vector2(rr_now * 0.58, -rr_now * 0.52),
            c + Vector2(rr_now * 0.92, -rr_now * 0.40),
            c + Vector2(rr_now * 0.58, -rr_now * 0.30)])
        draw_colored_polygon(beak, Color(0.99, 0.70, 0.28))
        circ(c + Vector2(rr_now * 0.38, -rr_now * 0.56), rr_now * 0.085,
            Color(0.10, 0.14, 0.20))
        circ(c + Vector2(rr_now * 0.41, -rr_now * 0.59), rr_now * 0.032, Color.WHITE)
        draw_line(c + Vector2(-rr_now * 0.14, rr_now * 0.56),
            c + Vector2(-rr_now * 0.14, rr_now * 0.82), Color(0.99, 0.70, 0.28), 5.0)
        draw_line(c + Vector2(rr_now * 0.16, rr_now * 0.56),
            c + Vector2(rr_now * 0.16, rr_now * 0.82), Color(0.99, 0.70, 0.28), 5.0)
    # lifetime arc: green draining to red
    var arc_col: Color = Color(0.55, 0.95, 0.60) if frac < 0.65 else Color(0.97, 0.50, 0.40)
    draw_arc(c, rr_now + 12.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - frac),
        40, arc_col, 5.0, true)

func _draw() -> void:
    if ctx == null:
        return
    var shake: Vector2 = Vector2.ZERO
    if shake_t > 0.0:
        shake = Vector2(rng.randf_range(-7, 7), rng.randf_range(-5, 5)) * (shake_t / 0.35)
    grad_bg(Color(0.30, 0.18, 0.38), Color(0.85, 0.45, 0.32))
    # setting sun and mesas
    circ(Vector2(W * 0.80, top_pad + 128.0) + shake, 62, Color(0.99, 0.78, 0.42, 0.95))
    circ(Vector2(W * 0.80, top_pad + 128.0) + shake, 86, Color(0.99, 0.70, 0.38, 0.28))
    var mesa_col: Color = Color(0.52, 0.30, 0.30)
    var mesa1: PackedVector2Array = PackedVector2Array([
        Vector2(0, H - 190), Vector2(0, top_pad + 150), Vector2(210, top_pad + 150),
        Vector2(280, H - 190)])
    var mesa2: PackedVector2Array = PackedVector2Array([
        Vector2(W - 330, H - 190), Vector2(W - 260, top_pad + 185),
        Vector2(W, top_pad + 185), Vector2(W, H - 190)])
    draw_colored_polygon(mesa1, mesa_col)
    draw_colored_polygon(mesa2, mesa_col.darkened(0.12))
    # fairground ground with plank rows
    rr(Rect2(0, H - 190, W, 190), Color(0.62, 0.42, 0.26), 0)
    rr(Rect2(0, H - 190, W, 18), Color(0.78, 0.56, 0.34), 0)
    for i in range(9):
        var gy: float = H - 150.0 + float(i) * 17.0
        draw_line(Vector2(0, gy), Vector2(W, gy), Color(0, 0, 0, 0.13), 3.0)
    _draw_cactus(Vector2(58, H - 92) + shake, 118.0)
    _draw_cactus(Vector2(W - 52, H - 84) + shake, 96.0)
    # bunting across the gallery
    for i2 in range(17):
        var bx: float = 40.0 + float(i2) * ((W - 80.0) / 16.0)
        var by: float = top_pad + 52.0 + sin(float(i2) / 16.0 * PI) * 26.0
        var bcols: Array = [Color(0.95, 0.42, 0.38), Color(0.99, 0.80, 0.35),
            Color(0.45, 0.85, 0.80), Color(0.98, 0.94, 0.86)]
        var bc: Color = bcols[i2 % 4]
        var tri: PackedVector2Array = PackedVector2Array([
            Vector2(bx - 24, by), Vector2(bx + 24, by), Vector2(bx, by + 42)])
        draw_colored_polygon(tri, bc)
    # barrels at the sides
    for side in range(2):
        var bxx: float = 66.0 if side == 0 else W - 66.0
        rr(Rect2(bxx - 40, H - 176, 80, 104), Color(0.52, 0.34, 0.20), 14)
        rr(Rect2(bxx - 40, H - 150, 80, 12), Color(0.36, 0.36, 0.40), 4)
        rr(Rect2(bxx - 40, H - 104, 80, 12), Color(0.36, 0.36, 0.40), 4)
        star(Vector2(bxx, H - 126), 16, Color(0.99, 0.82, 0.38))
    # info row: hearts left, progress centre, combo right
    for h in range(START_HEARTS):
        var hc: Color = Color(0.97, 0.36, 0.42) if h < hearts else Color(0.35, 0.28, 0.34, 0.7)
        _draw_heart(Vector2(52.0 + float(h) * 52.0, top_pad + 34.0), 30.0, hc)
    var bar: Rect2 = Rect2(W * 0.5 - 270.0, top_pad + 18.0, 540.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.42), 13)
    if hits > 0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * _progress(), 26.0),
            Color(0.99, 0.78, 0.32), 13)
    rr_outline(bar, Color(1, 1, 1, 0.55), 13, 2)
    txt("HITS %d / %d" % [hits, WIN_HITS], W * 0.5, top_pad + 39.0, 24,
        Color(0.24, 0.14, 0.10), 300)
    if combo >= 2:
        txt("COMBO x%d" % combo, W - 128.0, top_pad + 42.0, 34,
            Color(1.0, 0.88, 0.45), 240)
    for t in targets:
        var td: Dictionary = t
        _draw_target(td)
    if muzzle_t > 0.0:
        star(muzzle_pos, 30.0 * (muzzle_t / 0.16) + 8.0,
            Color(1.0, 0.90, 0.50, clampf(muzzle_t / 0.16, 0.0, 1.0)), time * 9.0)
        ring(muzzle_pos, 40.0 - muzzle_t * 90.0, Color(1, 1, 1, 0.7), 3.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    for f in floaters:
        var fd: Dictionary = f
        var fp: Vector2 = fd["pos"]
        var fc: Color = fd["col"]
        var fa: float = 1.0 - float(fd["t"]) / 1.05
        txt(String(fd["text"]), fp.x, fp.y, 34, Color(fc.r, fc.g, fc.b, fa), 320)
    var pill: Rect2 = Rect2(150, H - 68, W - 300, 50)
    rr(pill, Color(0.20, 0.10, 0.16, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Bullseyes good. White flags and birds: hands off!"
    txt(line, W * 0.5, H - 36, 25, Color.WHITE, W - 340.0)
