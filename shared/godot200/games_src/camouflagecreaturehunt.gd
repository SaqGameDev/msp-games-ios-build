extends "res://scripts/game_base.gd"
## Camouflage Creature Hunt — landscape 1280x720. Five animals hide in
## each jungle scene, coloured to melt into the leaves. Tap each one to
## tick the checklist; clear 3 scenes, wrong taps cost 5 seconds.

const SCENES: int = 3
const PER_SCENE: int = 5
const KINDS: Array = ["FROG", "CHAMELEON", "OWL", "SNAKE", "BUTTERFLY", "MONKEY", "TOUCAN", "SLOTH"]
const CAMO_COLS: Array = [Color(0.34, 0.62, 0.30), Color(0.42, 0.68, 0.34),
    Color(0.52, 0.42, 0.28), Color(0.38, 0.60, 0.36),
    Color(0.55, 0.72, 0.38), Color(0.56, 0.44, 0.30),
    Color(0.30, 0.48, 0.34), Color(0.50, 0.52, 0.36)]
const BRIGHT_COLS: Array = [Color(0.40, 0.92, 0.42), Color(0.55, 0.98, 0.45),
    Color(0.85, 0.62, 0.35), Color(0.45, 0.95, 0.55),
    Color(0.99, 0.62, 0.90), Color(0.85, 0.62, 0.42),
    Color(0.30, 0.75, 0.95), Color(0.80, 0.75, 0.55)]

var scene_i: int = 0
var found_total: int = 0
var wrong_taps: int = 0
var time_left: float = 300.0
var state: String = "play"
var state_t: float = 0.0
var targets: Array = []      # {kind, pos, found, pop}
var leaves: Array = []       # {pos, s, rot, col, front}
var vines: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Camouflage Creature Hunt",
        "tagline": "They are hiding in plain sight!",
        "howto": ["Five animals hide in each jungle scene.",
            "Their colours melt into the leaves - look for eyes and shapes.",
            "Tap a creature to reveal it and tick the checklist.",
            "Clear 3 scenes. Wrong taps cost 5 seconds!"],
        "bg": Color(0.08, 0.28, 0.16), "accent": Color(0.99, 0.85, 0.45),
        "accent2": Color(0.55, 0.95, 0.60)}

func start_game() -> void:
    scene_i = 0
    found_total = 0
    wrong_taps = 0
    time_left = 300.0
    state = "play"
    particles = []
    msg = "Scene 1: five creatures are hiding in the leaves!"
    msg_t = 3.2
    _new_scene()
    _update_hud()

func _scene_rect() -> Rect2:
    return Rect2(24.0, top_pad + 14.0, W - 300.0, H - top_pad - 96.0)

func _new_scene() -> void:
    var area: Rect2 = _scene_rect()
    var pool: Array = [0, 1, 2, 3, 4, 5, 6, 7]
    pool.shuffle()
    targets = []
    var tries: int = 0
    while targets.size() < PER_SCENE and tries < 400:
        tries += 1
        var p := Vector2(rng.randf_range(area.position.x + 90, area.position.x + area.size.x - 90),
            rng.randf_range(area.position.y + 84, area.position.y + area.size.y - 84))
        var ok: bool = true
        for t in targets:
            var td: Dictionary = t
            var tp: Vector2 = td["pos"]
            if p.distance_to(tp) < 190.0:
                ok = false
        if ok:
            targets.append({"kind": int(pool[targets.size()]), "pos": p, "found": false, "pop": 0.0})
    while targets.size() < PER_SCENE:
        var slot: int = targets.size()
        var gp := Vector2(area.position.x + area.size.x * (0.18 + 0.16 * float(slot)),
            area.position.y + area.size.y * (0.30 if slot % 2 == 0 else 0.68))
        targets.append({"kind": int(pool[slot]), "pos": gp, "found": false, "pop": 0.0})
    leaves = []
    var greens: Array = [Color(0.16, 0.44, 0.24), Color(0.22, 0.54, 0.28), Color(0.30, 0.62, 0.32), Color(0.12, 0.36, 0.20), Color(0.38, 0.68, 0.36)]
    for i in range(150):
        var lp := Vector2(rng.randf_range(area.position.x, area.position.x + area.size.x),
            rng.randf_range(area.position.y, area.position.y + area.size.y))
        var gc: Color = greens[rng.randi_range(0, greens.size() - 1)]
        leaves.append({"pos": lp, "s": rng.randf_range(26, 62), "rot": rng.randf_range(0.0, TAU), "col": gc, "front": i >= 118})
    vines = []
    for i2 in range(7):
        vines.append({"x": rng.randf_range(area.position.x + 40,
            area.position.x + area.size.x - 40),
            "len": rng.randf_range(120, 300), "ph": rng.randf_range(0.0, TAU)})

func _found_in_scene() -> int:
    var n: int = 0
    for t in targets:
        var td: Dictionary = t
        if bool(td["found"]):
            n += 1
    return n

func _update_hud() -> void:
    if ctx == null: return
    ctx.set_hud("SCENE %d/%d   FOUND %d/%d   %ds" % [scene_i + 1, SCENES, found_total, SCENES * PER_SCENE, int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null: ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null: ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220), rng.randf_range(-320, -40)), "t": 0.0, "col": col})

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if not _scene_rect().has_point(p):
        _sfx("ui", 0.7)
        return false
    for t in targets:
        var td: Dictionary = t
        if bool(td["found"]):
            continue
        var tp: Vector2 = td["pos"]
        if p.distance_to(tp) <= 82.0:
            td["found"] = true
            td["pop"] = 1.0
            found_total += 1
            _add(80)
            _sfx("coin", 1.0 + float(_found_in_scene()) * 0.06)
            var bc: Color = BRIGHT_COLS[int(td["kind"])]
            _burst(tp, bc, 24)
            msg = "Found the %s! %d of %d in this scene." % [ String(KINDS[int(td["kind"])]), _found_in_scene(), PER_SCENE]
            msg_t = 2.4
            if _found_in_scene() >= PER_SCENE:
                if scene_i + 1 >= SCENES:
                    state = "over"
                    _update_hud()
                    if ctx != null:
                        ctx.end_game(true, "JUNGLE MASTER - ALL FOUND!")
                    return true
                state = "pause"
                state_t = 1.6
                _sfx("win", 1.0 + float(scene_i) * 0.08)
                msg = "Scene %d cleared! Deeper into the jungle..." % (scene_i + 1)
                msg_t = 2.6
            _update_hud()
            return true
    wrong_taps += 1
    time_left = maxf(time_left - 5.0, 0.0)
    _sfx("bad", 0.85)
    _burst(p, Color(0.45, 0.70, 0.40), 8)
    msg = "Just leaves there - minus 5 seconds!"
    msg_t = 2.0
    _update_hud()
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0: msg_t -= delta
    for t in targets:
        var td: Dictionary = t
        if float(td["pop"]) > 0.0:
            td["pop"] = maxf(float(td["pop"]) - delta * 1.6, 0.0)
    if state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            scene_i += 1
            state = "play"
            _new_scene()
            msg = "Scene %d: five more creatures are hiding!" % (scene_i + 1)
            msg_t = 2.6
            _update_hud()
    if state == "play" or state == "pause":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "DUSK FELL - %d FOUND" % found_total)
            return
        _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event): tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var before: int = found_total
    var td: Dictionary = targets[0]
    var tp: Vector2 = td["pos"]
    var tapped: bool = tap_at(tp)
    return {"ok": tapped and found_total == before + 1, "found": found_total, "kind": String(KINDS[int(td["kind"])])}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts := PackedVector2Array()
    for i in range(24):
        var ang: float = float(i) / 24.0 * TAU
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _poly(c: Vector2, s: float, rel: Array, col: Color) -> void:
    var pts := PackedVector2Array()
    for q in rel:
        var qp: Vector2 = q
        pts.append(c + qp * s)
    draw_colored_polygon(pts, col)

func _eyes(c: Vector2, s: float, dx: float, dy: float, bright: bool) -> void:
    var ec: Color = Color.WHITE if bright else Color(0.92, 0.94, 0.80, 0.85)
    circ(c + Vector2(-dx, dy) * s, s * 0.13, ec)
    circ(c + Vector2(dx, dy) * s, s * 0.13, ec)
    circ(c + Vector2(-dx, dy) * s, s * 0.065, Color(0.08, 0.10, 0.08))
    circ(c + Vector2(dx, dy) * s, s * 0.065, Color(0.08, 0.10, 0.08))

func draw_animal(kind: int, c: Vector2, s: float, col: Color, bright: bool) -> void:
    var dark: Color = col.darkened(0.30)
    var light: Color = col.lightened(0.32)
    if kind == 0:  # frog
        _ellipse(c + Vector2(-0.62, 0.42) * s, s * 0.34, s * 0.20, dark)
        _ellipse(c + Vector2(0.62, 0.42) * s, s * 0.34, s * 0.20, dark)
        _ellipse(c, s * 0.72, s * 0.58, col)
        _ellipse(c + Vector2(0, 0.28) * s, s * 0.44, s * 0.32, light)
        circ(c + Vector2(-0.36, -0.52) * s, s * 0.20, col)
        circ(c + Vector2(0.36, -0.52) * s, s * 0.20, col)
        _eyes(c, s, 0.36, -0.54, bright)
    elif kind == 1:  # chameleon: curled tail, crest, side eye
        var tail := PackedVector2Array()
        for i in range(17):
            var t: float = float(i) / 16.0
            var ang: float = t * TAU * 1.4
            tail.append(c + Vector2(0.78 + cos(ang) * 0.30 * (1.0 - t * 0.6), 0.42 + sin(ang) * 0.30 * (1.0 - t * 0.6)) * s)
        draw_polyline(tail, dark, s * 0.16, true)
        _ellipse(c, s * 0.78, s * 0.48, col)
        _poly(c, s, [Vector2(-0.55, -0.30), Vector2(-0.95, -0.72), Vector2(-0.95, 0.05), Vector2(-0.55, 0.30)], col)
        for i2 in range(4):
            var bx: float = -0.35 + float(i2) * 0.28
            _poly(c, s, [Vector2(bx, -0.42), Vector2(bx + 0.14, -0.72), Vector2(bx + 0.28, -0.42)], dark)
        circ(c + Vector2(-0.72, -0.28) * s, s * 0.17, light)
        circ(c + Vector2(-0.72, -0.28) * s, s * 0.08, Color(0.08, 0.10, 0.08))
        for lx in [-0.42, 0.42]:
            rr(Rect2(c.x + (lx - 0.08) * s, c.y + 0.38 * s, s * 0.16, s * 0.40), dark, 5)
    elif kind == 2:  # owl
        _poly(c, s, [Vector2(-0.52, -0.52), Vector2(-0.28, -0.95), Vector2(-0.04, -0.58)], col)
        _poly(c, s, [Vector2(0.52, -0.52), Vector2(0.28, -0.95), Vector2(0.04, -0.58)], col)
        _ellipse(c, s * 0.64, s * 0.80, col)
        _ellipse(c + Vector2(0, 0.36) * s, s * 0.40, s * 0.38, light)
        _eyes(c, s, 0.26, -0.30, bright)
        if bright:
            _poly(c, s, [Vector2(-0.11, -0.04), Vector2(0.11, -0.04), Vector2(0, 0.14)], Color(0.99, 0.72, 0.30))
    elif kind == 3:  # snake: S-curve body, head, tongue
        var body := PackedVector2Array()
        for i3 in range(25):
            var t3: float = float(i3) / 24.0
            body.append(c + Vector2(-0.95 + t3 * 1.75, sin(t3 * TAU * 1.25) * 0.42) * s)
        draw_polyline(body, col, s * 0.34, true)
        draw_polyline(body, light, s * 0.14, true)
        var head: Vector2 = c + Vector2(0.88, -0.30) * s
        _ellipse(head, s * 0.30, s * 0.22, col)
        circ(head + Vector2(0.10, -0.08) * s, s * 0.07, Color(0.08, 0.10, 0.08))
        if bright:
            draw_line(head + Vector2(0.28, 0.02) * s, head + Vector2(0.52, 0.02) * s, Color(0.92, 0.30, 0.36), s * 0.06)
    elif kind == 4:  # butterfly
        _ellipse(c + Vector2(-0.55, -0.36) * s, s * 0.54, s * 0.40, col)
        _ellipse(c + Vector2(0.55, -0.36) * s, s * 0.54, s * 0.40, col)
        _ellipse(c + Vector2(-0.46, 0.42) * s, s * 0.42, s * 0.33, dark)
        _ellipse(c + Vector2(0.46, 0.42) * s, s * 0.42, s * 0.33, dark)
        circ(c + Vector2(-0.56, -0.40) * s, s * 0.15, light)
        circ(c + Vector2(0.56, -0.40) * s, s * 0.15, light)
        _ellipse(c, s * 0.14, s * 0.60, dark)
        circ(c + Vector2(0, -0.66) * s, s * 0.17, dark)
    elif kind == 5:  # monkey: round ears, face, curled tail
        var tail2 := PackedVector2Array()
        for i4 in range(15):
            var t4: float = float(i4) / 14.0
            tail2.append(c + Vector2(0.62 + sin(t4 * 2.6) * 0.34, 0.55 - t4 * 1.05) * s)
        draw_polyline(tail2, dark, s * 0.15, true)
        circ(c + Vector2(-0.58, -0.42) * s, s * 0.24, col)
        circ(c + Vector2(0.58, -0.42) * s, s * 0.24, col)
        _ellipse(c + Vector2(0, 0.42) * s, s * 0.52, s * 0.48, col)
        circ(c + Vector2(0, -0.38) * s, s * 0.50, col)
        _ellipse(c + Vector2(0, -0.28) * s, s * 0.36, s * 0.32, light)
        _eyes(c, s, 0.17, -0.42, bright)
    elif kind == 6:  # toucan: huge beak, tail feathers
        _poly(c, s, [Vector2(0.30, 0.35), Vector2(0.62, 1.05), Vector2(0.30, 1.08), Vector2(0.05, 0.45)], dark)
        _ellipse(c, s * 0.52, s * 0.68, col)
        _ellipse(c + Vector2(-0.16, 0.22) * s, s * 0.32, s * 0.42, light)
        circ(c + Vector2(-0.22, -0.58) * s, s * 0.34, col)
        var beak_col: Color = Color(0.99, 0.72, 0.30) if bright else light
        _poly(c, s, [Vector2(-0.48, -0.72), Vector2(-1.22, -0.52), Vector2(-1.14, -0.30), Vector2(-0.46, -0.38)], beak_col)
        circ(c + Vector2(-0.30, -0.64) * s, s * 0.08, Color(0.08, 0.10, 0.08))
    else:  # sloth: hanging body, pale face mask, long arms
        draw_line(c + Vector2(-0.95, -0.85) * s, c + Vector2(0.95, -0.85) * s, Color(0.40, 0.28, 0.17), s * 0.16)
        draw_line(c + Vector2(-0.42, -0.85) * s, c + Vector2(-0.42, -0.20) * s, col, s * 0.22)
        draw_line(c + Vector2(0.42, -0.85) * s, c + Vector2(0.42, -0.20) * s, col, s * 0.22)
        _ellipse(c + Vector2(0, 0.30) * s, s * 0.56, s * 0.62, col)
        circ(c + Vector2(0, -0.34) * s, s * 0.40, light)
        _ellipse(c + Vector2(-0.17, -0.38) * s, s * 0.13, s * 0.18, dark)
        _ellipse(c + Vector2(0.17, -0.38) * s, s * 0.13, s * 0.18, dark)
        _eyes(c, s, 0.17, -0.38, bright)

func _draw_leaf(p: Vector2, s: float, rot: float, col: Color) -> void:
    var pts := PackedVector2Array()
    for i in range(13):
        var t: float = float(i) / 12.0
        var w: float = sin(t * PI) * s * 0.42
        pts.append(p + Vector2(cos(rot), sin(rot)) * (t - 0.5) * s * 1.7 + Vector2(-sin(rot), cos(rot)) * w)
    for i2 in range(12, -1, -1):
        var t2: float = float(i2) / 12.0
        var w2: float = sin(t2 * PI) * s * 0.42
        pts.append(p + Vector2(cos(rot), sin(rot)) * (t2 - 0.5) * s * 1.7 - Vector2(-sin(rot), cos(rot)) * w2)
    draw_colored_polygon(pts, col)

func _draw() -> void:
    if ctx == null: return
    grad_bg(Color(0.10, 0.32, 0.18), Color(0.06, 0.22, 0.13))
    var area: Rect2 = _scene_rect()
    rr(Rect2(area.position.x - 6, area.position.y - 6, area.size.x + 12, area.size.y + 12), Color(0.05, 0.18, 0.10), 18)
    rr(area, Color(0.14, 0.40, 0.22), 14)
    for i in range(4):
        var sx: float = area.position.x + 130.0 + float(i) * 240.0
        var shaft := PackedVector2Array([Vector2(sx, area.position.y),
            Vector2(sx + 90, area.position.y),
            Vector2(sx + 190, area.position.y + area.size.y),
            Vector2(sx + 40, area.position.y + area.size.y)])
        draw_colored_polygon(shaft, Color(1.0, 0.96, 0.70, 0.07))
    for lf in leaves:
        var ld: Dictionary = lf
        if not bool(ld["front"]):
            var lp: Vector2 = ld["pos"]
            var lc: Color = ld["col"]
            _draw_leaf(lp, float(ld["s"]), float(ld["rot"]), lc)
    for v in vines:
        var vd: Dictionary = v
        var pts := PackedVector2Array()
        for k in range(13):
            var t: float = float(k) / 12.0
            pts.append(Vector2(float(vd["x"]) + sin(time * 0.9 + float(vd["ph"]) + t * 3.0) * 14.0 * t, area.position.y + t * float(vd["len"])))
        draw_polyline(pts, Color(0.20, 0.48, 0.26), 6.0, true)
    for t2 in targets:
        var td: Dictionary = t2
        var tp: Vector2 = td["pos"]
        var kind: int = int(td["kind"])
        var is_found: bool = bool(td["found"])
        var col: Color = BRIGHT_COLS[kind] if is_found else CAMO_COLS[kind]
        var scale: float = 58.0 + float(td["pop"]) * 16.0
        draw_animal(kind, tp, scale, col, is_found)
        if is_found:
            ring(tp, 76.0, Color(0.99, 0.88, 0.50, 0.9), 4.0)
            txt(String(KINDS[kind]), tp.x, tp.y + 104, 26, Color(0.99, 0.92, 0.65), 220)
    for lf2 in leaves:
        var ld2: Dictionary = lf2
        if bool(ld2["front"]):
            var lp2: Vector2 = ld2["pos"]
            var lc2: Color = ld2["col"]
            _draw_leaf(lp2, float(ld2["s"]) * 0.8, float(ld2["rot"]), Color(lc2.r, lc2.g, lc2.b, 0.88))
    var panel := Rect2(W - 252, top_pad + 14, 228, H - top_pad - 96)
    rr(panel, Color(0.97, 0.94, 0.84), 16)
    rr_outline(panel, Color(0.55, 0.40, 0.24), 16, 3)
    txt("FIND THEM!", panel.get_center().x, panel.position.y + 44, 30, Color(0.26, 0.20, 0.14), 210)
    txt("Scene %d of %d" % [scene_i + 1, SCENES], panel.get_center().x, panel.position.y + 80, 24, Color(0.45, 0.38, 0.28), 210)
    for i2 in range(targets.size()):
        var td2: Dictionary = targets[i2]
        var ry: float = panel.position.y + 126.0 + float(i2) * 66.0
        var done: bool = bool(td2["found"])
        rr(Rect2(panel.position.x + 18, ry - 26, 192, 52), Color(0.80, 0.94, 0.78) if done else Color(1, 1, 1, 0.65), 12)
        draw_animal(int(td2["kind"]), Vector2(panel.position.x + 52, ry), 21.0, BRIGHT_COLS[int(td2["kind"])], true)
        txt_left(String(KINDS[int(td2["kind"])]), panel.position.x + 86, ry + 9, 25, Color(0.26, 0.20, 0.14))
        if done:
            draw_line(Vector2(panel.position.x + 168, ry), Vector2(panel.position.x + 180, ry + 13), Color(0.22, 0.68, 0.34), 6.0)
            draw_line(Vector2(panel.position.x + 180, ry + 13), Vector2(panel.position.x + 202, ry - 16), Color(0.22, 0.68, 0.34), 6.0)
    var tfrac: float = clampf(time_left / 300.0, 0.0, 1.0)
    rr(Rect2(panel.position.x + 18, panel.position.y + panel.size.y - 42, 192, 16), Color(0, 0, 0, 0.18), 8)
    rr(Rect2(panel.position.x + 18, panel.position.y + panel.size.y - 42,
        192.0 * tfrac, 16),
        Color(0.35, 0.75, 0.45) if time_left > 40.0 else Color(0.92, 0.40, 0.36), 8)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    if state == "pause":
        rr(Rect2(W * 0.5 - 320, H * 0.36, 460, 120), Color(0.07, 0.26, 0.15, 0.95), 20)
        rr_outline(Rect2(W * 0.5 - 320, H * 0.36, 460, 120), Color(0.99, 0.85, 0.45), 20, 4)
        txt("SCENE %d CLEARED!" % (scene_i + 1), W * 0.5 - 90, H * 0.36 + 58, 44, Color(0.99, 0.90, 0.55), 440)
        txt("All five creatures found", W * 0.5 - 90, H * 0.36 + 98, 28, Color.WHITE, 440)
    var pill := Rect2(90, H - 72, W - 420, 50)
    rr(pill, Color(0.06, 0.20, 0.12, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Look for eyes, ears and outlines among the leaves."
    txt(line, pill.get_center().x, H - 40, 25, Color.WHITE, pill.size.x - 40.0)
