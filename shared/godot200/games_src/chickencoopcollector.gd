extends "res://scripts/game_base.gd"
## Chicken Coop Collector — portrait timing arcade. Six hens lay
## eggs in their nests over time; the count in each nest is shown
## on a badge. A fox patrols the coop, guarding one nest at a
## time (red ring + FOX! label) and hopping to a new nest every
## couple of seconds. Tap a nest to collect its eggs - but tap
## the guarded nest and the fox catches you: strike, and those
## eggs are lost. Collect 12 eggs to win; 3 strikes loses.

const QUOTA: int = 12
const MAX_STRIKES: int = 3
const MAX_EGGS: int = 3
const HEN_COLS: Array = [
    Color(0.97, 0.95, 0.90), Color(0.92, 0.62, 0.36),
    Color(0.98, 0.82, 0.50), Color(0.80, 0.55, 0.38),
    Color(0.95, 0.90, 0.82), Color(0.88, 0.70, 0.48),
]

var eggs: Array = []  # int per nest
var collected: int = 0
var strikes: int = 0
var fox_guard: int = 5
var fox_timer: float = 2.4
var fox_pos: Vector2 = Vector2.ZERO
var egg_timer: float = 1.2
var shake_nest: int = -1
var shake_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Chicken Coop Collector",
        "tagline": "Grab the eggs, dodge the fox!",
        "howto": ["Hens lay eggs in the 6 nests over time.",
            "Tap a nest to collect all its eggs.",
            "Never tap the nest the fox is guarding!",
            "Collect 12 eggs to win. Caught 3 times loses."],
        "bg": Color(0.42, 0.30, 0.20), "accent": Color(0.99, 0.82, 0.40),
        "accent2": Color(0.94, 0.52, 0.30)}

func start_game() -> void:
    eggs = [1, 0, 2, 0, 1, 0]
    collected = 0
    strikes = 0
    fox_guard = rng.randi_range(0, 5)
    fox_timer = 2.4
    egg_timer = 1.2
    shake_nest = -1
    shake_t = 0.0
    state = "play"
    particles = []
    fox_pos = _fox_home(fox_guard)
    msg = "Tap nests to collect eggs - mind the fox!"
    msg_t = 3.6
    _update_hud()

func _nest_rect(i: int) -> Rect2:
    var nw: float = (W - 96.0) * 0.5
    var nh: float = (H - top_pad - 300.0) / 3.0
    var x: float = 36.0 + float(i % 2) * (nw + 24.0)
    var y: float = top_pad + 66.0 + float(i / 2) * (nh + 20.0)
    return Rect2(x, y, nw, nh)

func _fox_home(i: int) -> Vector2:
    var rect: Rect2 = _nest_rect(i)
    return Vector2(rect.position.x + rect.size.x - 52.0,
        rect.position.y + rect.size.y - 44.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("EGGS %d/%d   CAUGHT %d/%d" % [collected, QUOTA,
            strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190),
            rng.randf_range(-320, -80)), "t": 0.0, "col": col})

func _move_fox() -> void:
    var next_guard: int = rng.randi_range(0, 5)
    var guard: int = 0
    while next_guard == fox_guard and guard < 12:
        next_guard = rng.randi_range(0, 5)
        guard += 1
    fox_guard = next_guard
    fox_timer = maxf(1.7, 2.6 - float(collected) * 0.06)

func collect_nest(i: int) -> bool:
    if state != "play" or i < 0 or i >= eggs.size():
        return false
    var rect: Rect2 = _nest_rect(i)
    if int(eggs[i]) <= 0:
        msg = "No eggs in that nest yet!"
        msg_t = 1.8
        _sfx("ui", 0.8)
        return false
    if i == fox_guard:
        var lost: int = int(eggs[i])
        eggs[i] = 0
        strikes += 1
        shake_nest = i
        shake_t = 0.7
        _sfx("bad", 0.9)
        _burst(rect.get_center(), Color(0.94, 0.52, 0.30), 18)
        msg = "CAUGHT! The fox took %d egg%s! %d/%d" % [lost,
            "s" if lost != 1 else "", strikes, MAX_STRIKES]
        msg_t = 3.0
        _update_hud()
        if strikes >= MAX_STRIKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "FOX WINS - %d EGGS COLLECTED"
                    % collected)
            return false
        _move_fox()
        return false
    var got: int = int(eggs[i])
    eggs[i] = 0
    collected += got
    var gained: int = got * 50
    if ctx != null:
        ctx.add_score(gained)
    _sfx("coin", 1.0 + float(mini(collected, 11)) * 0.03)
    _burst(rect.get_center() + Vector2(0, 30), Color(0.99, 0.92, 0.72), 16)
    _burst(rect.get_center() + Vector2(0, 30), Color(0.99, 0.82, 0.40), 10)
    msg = "Collected %d egg%s! +%d  (%d/%d)" % [got,
        "s" if got != 1 else "", gained, collected, QUOTA]
    msg_t = 2.4
    _update_hud()
    if collected >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "BASKET FULL - %d EGGS COLLECTED!" % collected)
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        egg_timer -= delta
        if egg_timer <= 0.0:
            egg_timer = rng.randf_range(1.3, 1.9)
            var nest: int = rng.randi_range(0, 5)
            if int(eggs[nest]) < MAX_EGGS:
                eggs[nest] = int(eggs[nest]) + 1
                _sfx("ui", 1.35)
        fox_timer -= delta
        if fox_timer <= 0.0:
            _move_fox()
    # fox trots toward the nest it guards
    var home: Vector2 = _fox_home(fox_guard)
    fox_pos = fox_pos.move_toward(home, 620.0 * delta)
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
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(6):
            if _nest_rect(i).grow(6.0).has_point(p):
                collect_nest(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = collected
    eggs[0] = maxi(int(eggs[0]), 2)
    fox_guard = 5
    fox_timer = 99.0
    fox_pos = _fox_home(5)
    var got: bool = collect_nest(0)
    return {"ok": got and collected > before,
        "eggs": collected, "strikes": strikes}

func _draw_hen(center: Vector2, col: Color, i: int) -> void:
    var bob: float = sin(time * 3.0 + float(i) * 1.7) * 4.0
    var peck: float = 0.0
    if fmod(time + float(i) * 0.9, 3.2) < 0.35:
        peck = 10.0
    var c: Vector2 = center + Vector2(0, bob)
    # tail feathers
    for k in range(3):
        var ang: float = -2.5 + float(k) * 0.45
        var tip: Vector2 = c + Vector2(cos(ang), sin(ang)) * 62.0
        draw_line(c + Vector2(-34, -6), tip,
            Color(col.r * 0.82, col.g * 0.78, col.b * 0.78), 15.0)
        circ(tip, 11, Color(col.r * 0.82, col.g * 0.78, col.b * 0.78))
    # body and wing
    circ(c + Vector2(-16, 10), 46, col)
    circ(c + Vector2(22, 16), 40, col)
    circ(c + Vector2(2, 26), 38, col)
    var wing: PackedVector2Array = PackedVector2Array([
        c + Vector2(-28, -2), c + Vector2(22, 2), c + Vector2(6, 40),
        c + Vector2(-30, 34)])
    draw_colored_polygon(wing,
        Color(col.r * 0.88, col.g * 0.84, col.b * 0.84))
    draw_arc(c + Vector2(-4, 16), 24.0, 0.2, PI * 0.95, 20,
        Color(col.r * 0.72, col.g * 0.68, col.b * 0.68), 5.0, true)
    # head, comb, wattle, beak
    var head: Vector2 = c + Vector2(48, -34 + peck)
    draw_line(c + Vector2(30, -6), head, col, 26.0)
    circ(head, 27, col)
    circ(head + Vector2(-12, -24), 11, Color(0.92, 0.34, 0.34))
    circ(head + Vector2(2, -29), 12, Color(0.92, 0.34, 0.34))
    circ(head + Vector2(15, -23), 10, Color(0.92, 0.34, 0.34))
    circ(head + Vector2(14, 20), 10, Color(0.92, 0.40, 0.38))
    var beak: PackedVector2Array = PackedVector2Array([
        head + Vector2(20, -6), head + Vector2(48, 3),
        head + Vector2(20, 12)])
    draw_colored_polygon(beak, Color(0.98, 0.66, 0.24))
    circ(head + Vector2(8, -8), 6, Color(0.16, 0.12, 0.10))
    circ(head + Vector2(10, -10), 2.2, Color.WHITE)
    circ(head + Vector2(-6, 8), 8, Color(0.99, 0.70, 0.66, 0.6))

func _draw_fox(center: Vector2) -> void:
    var bob: float = absf(sin(time * 7.0)) * 5.0
    var c: Vector2 = center + Vector2(0, -bob)
    var orange: Color = Color(0.94, 0.52, 0.24)
    var dark: Color = Color(0.80, 0.40, 0.18)
    # big bushy tail with white tip
    var tail: PackedVector2Array = PackedVector2Array([
        c + Vector2(30, 18), c + Vector2(86, -16), c + Vector2(92, 26),
        c + Vector2(44, 44)])
    draw_colored_polygon(tail, orange)
    circ(c + Vector2(86, 6), 19, Color(0.98, 0.95, 0.90))
    # legs
    var step: float = sin(time * 10.0) * 8.0
    draw_line(c + Vector2(-24, 34), c + Vector2(-28 + step, 62), dark, 13.0)
    draw_line(c + Vector2(22, 34), c + Vector2(26 - step, 62), dark, 13.0)
    circ(c + Vector2(-28 + step, 64), 9, Color(0.30, 0.22, 0.18))
    circ(c + Vector2(26 - step, 64), 9, Color(0.30, 0.22, 0.18))
    # body and white chest
    circ(c + Vector2(-14, 14), 38, orange)
    circ(c + Vector2(24, 18), 34, orange)
    circ(c + Vector2(-30, 26), 24, Color(0.98, 0.94, 0.88))
    # head with pointy ears and snout, facing left toward the nest
    var head: Vector2 = c + Vector2(-48, -22)
    var ear1: PackedVector2Array = PackedVector2Array([
        head + Vector2(-20, -16), head + Vector2(-26, -52),
        head + Vector2(2, -28)])
    var ear2: PackedVector2Array = PackedVector2Array([
        head + Vector2(8, -26), head + Vector2(22, -54),
        head + Vector2(30, -18)])
    draw_colored_polygon(ear1, orange)
    draw_colored_polygon(ear2, orange)
    var inner1: PackedVector2Array = PackedVector2Array([
        head + Vector2(-17, -24), head + Vector2(-21, -44),
        head + Vector2(-4, -28)])
    draw_colored_polygon(inner1, Color(0.98, 0.80, 0.72))
    circ(head, 32, orange)
    var snout: PackedVector2Array = PackedVector2Array([
        head + Vector2(-24, -2), head + Vector2(-62, 12),
        head + Vector2(-20, 24)])
    draw_colored_polygon(snout, Color(0.98, 0.94, 0.88))
    circ(head + Vector2(-60, 12), 8, Color(0.18, 0.14, 0.12))
    # sly eye and grin
    draw_arc(head + Vector2(-10, -10), 9.0, PI * 1.05, PI * 1.95, 14,
        Color(0.18, 0.14, 0.12), 5.0, true)
    circ(head + Vector2(-10, -6), 4.5, Color(0.18, 0.14, 0.12))
    draw_arc(head + Vector2(-34, 14), 13.0, 0.1, PI * 0.75, 16,
        Color(0.40, 0.24, 0.16), 4.5, true)

func _draw_nest(i: int) -> void:
    var rect: Rect2 = _nest_rect(i)
    var shake: float = 0.0
    if i == shake_nest and shake_t > 0.0:
        shake = sin(time * 44.0) * 6.0
    var dr: Rect2 = Rect2(rect.position.x + shake, rect.position.y,
        rect.size.x, rect.size.y)
    rr(Rect2(dr.position.x, dr.position.y + 7, dr.size.x, dr.size.y),
        Color(0, 0, 0, 0.30), 20)
    rr(dr, Color(0.66, 0.50, 0.34), 20)
    # coop slats
    for k in range(4):
        var sy: float = dr.position.y + 30.0 + float(k) * (dr.size.y - 56.0) / 3.0
        draw_line(Vector2(dr.position.x + 14, sy),
            Vector2(dr.position.x + dr.size.x - 14, sy),
            Color(0, 0, 0, 0.16), 6.0)
    rr_outline(dr, Color(0.44, 0.32, 0.20), 20, 4)
    var guarded: bool = i == fox_guard
    if guarded:
        var pulse: float = 0.65 + sin(time * 7.0) * 0.35
        rr_outline(dr.grow(6.0), Color(0.96, 0.36, 0.30, pulse), 24, 8)
        var tag: Rect2 = Rect2(dr.position.x + 14, dr.position.y + 12,
            118, 46)
        rr(tag, Color(0.92, 0.34, 0.30), 12)
        txt("FOX!", tag.get_center().x, tag.get_center().y + 12, 32,
            Color.WHITE, 110)
    # straw nest bowl
    var nest_c: Vector2 = Vector2(dr.get_center().x - 8,
        dr.position.y + dr.size.y - 58)
    circ(nest_c + Vector2(-56, 8), 34, Color(0.92, 0.76, 0.42))
    circ(nest_c + Vector2(56, 8), 34, Color(0.92, 0.76, 0.42))
    circ(nest_c + Vector2(0, 16), 42, Color(0.96, 0.82, 0.48))
    for k in range(9):
        var ang: float = PI * (0.08 + float(k) * 0.105)
        var p1: Vector2 = nest_c + Vector2(cos(ang), sin(ang)) * 62.0
        var p2: Vector2 = nest_c + Vector2(cos(ang + 0.35),
            sin(ang + 0.35)) * 78.0
        draw_line(p1 + Vector2(0, 6), p2 + Vector2(0, 6),
            Color(0.80, 0.62, 0.30), 6.0)
    var hen_col: Color = HEN_COLS[i]
    _draw_hen(Vector2(dr.get_center().x - 18, dr.position.y + dr.size.y * 0.42), hen_col, i)
    # eggs in front of the hen
    var n: int = int(eggs[i])
    for k in range(n):
        var ep: Vector2 = nest_c + Vector2(float(k - 1) * 44.0, 22)
        circ(ep, 21, Color(0.99, 0.95, 0.86))
        circ(ep + Vector2(0, -12), 15, Color(0.99, 0.96, 0.89))
        circ(ep + Vector2(-7, -8), 6, Color(1, 1, 1, 0.9))
        ring(ep, 21, Color(0.82, 0.72, 0.56), 3.0)
    # egg count badge
    var badge: Vector2 = Vector2(dr.position.x + dr.size.x - 40,
        dr.position.y + 40)
    var bcol: Color = Color(0.99, 0.82, 0.40) if n > 0 \
        else Color(1, 1, 1, 0.55)
    circ(badge, 30, bcol)
    ring(badge, 30, Color(0.55, 0.40, 0.22), 4.0)
    txt(str(n), badge.x, badge.y + 13, 36, Color(0.40, 0.28, 0.14), 56)
    if n > 0 and not guarded:
        txt("TAP!", dr.get_center().x, dr.position.y + 44, 28,
            Color(0.55, 0.98, 0.60), 120)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.58, 0.42, 0.28), Color(0.42, 0.30, 0.20))
    # coop wall planks and a window with morning light
    for k in range(9):
        var lx: float = 36.0 + float(k) * 81.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, H),
            Color(0, 0, 0, 0.14), 5.0)
    txt("MIND THE FOX - IT MOVES!", W * 0.5, top_pad + 44, 30,
        Color(0.99, 0.90, 0.72), W - 80.0)
    for i in range(6):
        _draw_nest(i)
    _draw_fox(fox_pos)
    # fox move timer as paw prints draining
    var frac: float = clampf(fox_timer / 2.6, 0.0, 1.0)
    var bar: Rect2 = Rect2(120, H - 178, W - 240, 20)
    rr(bar, Color(0, 0, 0, 0.35), 9)
    if frac > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac,
            bar.size.y), Color(0.94, 0.52, 0.30), 9)
    txt("FOX MOVES IN...", W * 0.5, H - 192, 25,
        Color(0.99, 0.90, 0.72), 360)
    # basket tally
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 5.5) * 50.0
        var got: bool = k < collected
        circ(Vector2(px, H - 140), 17,
            Color(0.99, 0.95, 0.86) if got else Color(1, 1, 1, 0.25))
        if got:
            circ(Vector2(px - 5, H - 147), 6, Color(1, 1, 1, 0.9))
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.26, 0.18, 0.12, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Collect eggs, never tap the fox's nest."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)
