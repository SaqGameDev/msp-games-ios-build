extends "res://scripts/game_base.gd"
## Balloon Number Pop — portrait 720x1280. Numbered balloons drift up
## the sky; pop them in ascending order. A wrong balloon costs a heart,
## and if the balloon you need escapes off the top the wave reshuffles
## and a heart goes with it. Clear five waves to win.

const WAVES: int = 5
const BALLOON_COLS: Array = [Color(0.94, 0.36, 0.42), Color(0.30, 0.60, 0.98),
    Color(0.38, 0.85, 0.48), Color(0.99, 0.80, 0.28),
    Color(0.80, 0.48, 0.98), Color(0.98, 0.58, 0.30),
    Color(0.36, 0.86, 0.86), Color(0.98, 0.55, 0.78)]

var wave: int = 1
var hearts: int = 3
var popped: int = 0
var wave_popped: int = 0
var state: String = "play"
var state_t: float = 0.0
var balloons: Array = []     # {num, pos, speed, phase, col, wobble}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var shake_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Balloon Number Pop",
        "tagline": "Pop them in number order!",
        "howto": ["Balloons with numbers float up the sky.",
            "Pop them in ascending order, smallest first.",
            "A wrong balloon costs a heart - so does an escape!",
            "Clear 5 waves to win the sky."],
        "bg": Color(0.40, 0.72, 0.96), "accent": Color(0.94, 0.36, 0.42),
        "accent2": Color(0.99, 0.82, 0.35)}

func start_game() -> void:
    wave = 1
    hearts = 3
    popped = 0
    state = "play"
    particles = []
    shake_t = 0.0
    _new_wave()
    msg = "Wave 1. Pop the smallest number first!"
    msg_t = 3.0
    _update_hud()

func _new_wave() -> void:
    balloons = []
    wave_popped = 0
    state = "play"
    var count: int = 5 + wave
    var nums: Array = []
    var n: int = rng.randi_range(1, 30)
    for i in range(count):
        nums.append(n)
        n += rng.randi_range(1, 4)
    var lanes: Array = []
    for i in range(count):
        lanes.append(i)
    lanes.shuffle()
    for i in range(count):
        var lane: int = int(lanes[i])
        var x: float = 84.0 + (W - 168.0) * (float(lane) + 0.5) / float(count)
        x += rng.randf_range(-22.0, 22.0)
        var y: float = rng.randf_range(top_pad + 330.0, H - 300.0)
        var col: Color = BALLOON_COLS[rng.randi_range(0, BALLOON_COLS.size() - 1)]
        balloons.append({"num": int(nums[i]), "pos": Vector2(x, y),
            "speed": rng.randf_range(46.0, 66.0) + float(wave) * 9.0,
            "phase": rng.randf_range(0.0, TAU), "col": col, "wobble": 0.0})
    _update_hud()

func _needed() -> int:
    var best: int = -1
    for b in balloons:
        var d: Dictionary = b
        var num: int = int(d["num"])
        if best < 0 or num < best:
            best = num
    return best

func _update_hud() -> void:
    if ctx == null:
        return
    var need: int = _needed()
    var need_s: String = str(need) if need >= 0 else "-"
    ctx.set_hud("WAVE %d/%d   NEXT %s   HEARTS %d" % [wave, WAVES, need_s,
        maxi(hearts, 0)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-300, 300),
            rng.randf_range(-320, 60)), "t": 0.0, "col": col})

func _lose_heart(why: String) -> void:
    hearts -= 1
    shake_t = 0.35
    msg = why
    msg_t = 2.4
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "OUT OF HEARTS ON WAVE %d" % wave)

func _wave_cleared() -> void:
    var bonus: int = 40 + wave * 10
    _add(bonus)
    _sfx("coin", 1.1)
    if wave >= WAVES:
        state = "over"
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "SKY CHAMPION - ALL 5 WAVES!")
        return
    state = "waveclear"
    state_t = 1.8
    msg = "Wave %d cleared! +%d bonus" % [wave, bonus]
    msg_t = 2.2
    _update_hud()

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    var hit: int = -1
    var hit_dist: float = 1e9
    for i in range(balloons.size()):
        var d: Dictionary = balloons[i]
        var pos: Vector2 = d["pos"]
        var dist: float = pos.distance_to(p)
        if dist < 72.0 and dist < hit_dist:
            hit = i
            hit_dist = dist
    if hit < 0:
        _sfx("tap", 0.7)
        return false
    var d: Dictionary = balloons[hit]
    var num: int = int(d["num"])
    var pos: Vector2 = d["pos"]
    var col: Color = d["col"]
    if num == _needed():
        balloons.remove_at(hit)
        popped += 1
        wave_popped += 1
        var pts: int = 15 + wave * 5
        _add(pts)
        _sfx("pop", 1.0 + float(wave_popped) * 0.05)
        _burst(pos, col, 26)
        msg = "Pop! %d gone. +%d" % [num, pts]
        msg_t = 1.6
        _update_hud()
        if balloons.is_empty():
            _wave_cleared()
        return true
    d["wobble"] = 0.55
    balloons[hit] = d
    _sfx("hurt", 0.9)
    _lose_heart("Wrong order! %d is not next - pop %d." % [num, _needed()])
    return true

func _reshuffle_remaining() -> void:
    for i in range(balloons.size()):
        var d: Dictionary = balloons[i]
        d["pos"] = Vector2(rng.randf_range(90.0, W - 90.0),
            rng.randf_range(H - 560.0, H - 280.0))
        balloons[i] = d

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "waveclear":
        state_t -= delta
        if state_t <= 0.0:
            wave += 1
            _new_wave()
            msg = "Wave %d - faster balloons!" % wave
            msg_t = 2.4
    if state == "play":
        var kept: Array = []
        var needed: int = _needed()
        var escaped_needed: bool = false
        for b in balloons:
            var d: Dictionary = b
            var pos: Vector2 = d["pos"]
            pos.y -= float(d["speed"]) * delta
            pos.x += sin(time * 1.8 + float(d["phase"])) * 26.0 * delta
            pos.x = clampf(pos.x, 64.0, W - 64.0)
            d["pos"] = pos
            if float(d["wobble"]) > 0.0:
                d["wobble"] = float(d["wobble"]) - delta
            if pos.y < top_pad + 66.0:
                if int(d["num"]) == needed:
                    escaped_needed = true
                else:
                    # Not needed yet: it drifts back in from below.
                    d["pos"] = Vector2(rng.randf_range(90.0, W - 90.0),
                        H - 240.0)
                    kept.append(d)
            else:
                kept.append(d)
        balloons = kept
        if escaped_needed and state == "play":
            _sfx("bad", 0.9)
            _reshuffle_remaining()
            _lose_heart("The %d balloon escaped! Wave reshuffled." % needed)
            if state == "play" and balloons.is_empty():
                _wave_cleared()
    var kept_p: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 480.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept_p.append(d)
    particles = kept_p

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    if balloons.is_empty():
        _new_wave()
    state = "play"
    var need: int = _needed()
    for i in range(balloons.size()):
        var d: Dictionary = balloons[i]
        if int(d["num"]) == need:
            d["pos"] = Vector2(W * 0.5, H * 0.5)
            balloons[i] = d
    var before: int = popped
    tap_at(Vector2(W * 0.5, H * 0.5))
    return {"ok": popped == before + 1, "popped": popped, "needed": need}

func _draw_heart(p: Vector2, r: float, col: Color) -> void:
    circ(p + Vector2(-r * 0.48, -r * 0.25), r * 0.55, col)
    circ(p + Vector2(r * 0.48, -r * 0.25), r * 0.55, col)
    var pts: PackedVector2Array = PackedVector2Array([
        p + Vector2(-r * 0.95, -r * 0.05), p + Vector2(r * 0.95, -r * 0.05),
        p + Vector2(0, r * 1.05)])
    draw_colored_polygon(pts, col)

func _draw_balloon(d: Dictionary, is_needed: bool) -> void:
    var pos: Vector2 = d["pos"]
    var col: Color = d["col"]
    var num: int = int(d["num"])
    var wobble: float = float(d["wobble"])
    var tilt: float = sin(time * 2.0 + float(d["phase"])) * 0.06
    if wobble > 0.0:
        tilt += sin(time * 42.0) * 0.22 * wobble / 0.55
        pos.x += sin(time * 42.0) * 7.0 * wobble / 0.55
    if is_needed:
        ring(pos, 76.0 + sin(time * 5.0) * 5.0, Color(1, 1, 1, 0.85), 4.0)
        star(pos + Vector2(56, -62), 17.0, Color(0.99, 0.88, 0.40),
            time * 2.5)
    # string
    var prev: Vector2 = pos + Vector2(0, 66.0)
    for k in range(4):
        var nxt: Vector2 = prev + Vector2(sin(time * 3.0 + float(k) * 1.4 +
            float(d["phase"])) * 9.0, 26.0)
        draw_line(prev, nxt, Color(0.30, 0.34, 0.44, 0.8), 3.0)
        prev = nxt
    # balloon body as a tilted ellipse
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(28):
        var ang: float = float(k) * TAU / 28.0
        var local: Vector2 = Vector2(cos(ang) * 56.0, sin(ang) * 66.0)
        var rot: Vector2 = Vector2(local.x * cos(tilt) - local.y * sin(tilt),
            local.x * sin(tilt) + local.y * cos(tilt))
        pts.append(pos + rot)
    draw_colored_polygon(pts, col)
    var shade: PackedVector2Array = PackedVector2Array()
    for k in range(28):
        var ang: float = float(k) * TAU / 28.0
        var local: Vector2 = Vector2(cos(ang) * 56.0, sin(ang) * 66.0)
        if local.x > 6.0:
            shade.append(pos + local)
    if shade.size() > 2:
        draw_colored_polygon(shade, Color(0, 0, 0, 0.10))
    var knot: PackedVector2Array = PackedVector2Array([
        pos + Vector2(-11, 60), pos + Vector2(11, 60), pos + Vector2(0, 78)])
    draw_colored_polygon(knot, col.darkened(0.18))
    circ(pos + Vector2(-20, -28), 15.0, Color(1, 1, 1, 0.45))
    circ(pos + Vector2(-26, -38), 7.0, Color(1, 1, 1, 0.65))
    txt(str(num), pos.x, pos.y + 20.0, 54, Color.WHITE, 110.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.36, 0.68, 0.97), Color(0.78, 0.92, 0.99))
    circ(Vector2(96, top_pad + 70), 40.0, Color(0.99, 0.88, 0.50))
    ring(Vector2(96, top_pad + 70), 54.0, Color(0.99, 0.88, 0.50, 0.45), 6.0)
    for i in range(4):
        var cx: float = fmod(float(i) * 230.0 + time * (14.0 + float(i) * 4.0),
            W + 260.0) - 130.0
        var cy: float = top_pad + 90.0 + float(i % 3) * 150.0
        circ(Vector2(cx, cy), 32.0, Color(1, 1, 1, 0.92))
        circ(Vector2(cx + 42, cy + 7), 25.0, Color(1, 1, 1, 0.92))
        circ(Vector2(cx - 42, cy + 9), 23.0, Color(1, 1, 1, 0.92))
        rr(Rect2(cx - 58.0, cy + 4.0, 116.0, 24.0), Color(1, 1, 1, 0.92), 12)
    # distant hills and meadow
    circ(Vector2(60, H - 60), 240.0, Color(0.52, 0.82, 0.52))
    circ(Vector2(W - 40, H - 40), 280.0, Color(0.46, 0.78, 0.48))
    rr(Rect2(0, H - 128.0, W, 128.0), Color(0.40, 0.74, 0.44), 0)
    for i in range(10):
        var fx: float = 40.0 + float(i) * 70.0
        var fy: float = H - 156.0 + float(i % 3) * 18.0
        var fc: Color = BALLOON_COLS[i % BALLOON_COLS.size()]
        circ(Vector2(fx, fy), 7.0, fc)
        circ(Vector2(fx, fy), 3.0, Color(1, 1, 1))
    # hearts and wave pips
    for i in range(3):
        var hp: Vector2 = Vector2(W - 58.0 - float(i) * 54.0, top_pad + 52.0)
        var hc: Color = Color(0.95, 0.30, 0.42) if i < hearts else Color(1, 1, 1, 0.40)
        _draw_heart(hp, 20.0, hc)
    for i in range(WAVES):
        var pip: Vector2 = Vector2(W * 0.5 - 88.0 + float(i) * 44.0,
            top_pad + 52.0)
        var pc: Color = Color(1, 1, 1, 0.35)
        if i < wave - 1 or state == "over":
            pc = Color(0.45, 0.95, 0.60)
        elif i == wave - 1:
            pc = Color(0.99, 0.85, 0.45)
        circ(pip, 15.0, pc)
        txt(str(i + 1), pip.x, pip.y + 8.0, 24, Color(0.14, 0.30, 0.52), 32.0)
    # next-number banner
    var banner: Rect2 = Rect2(W * 0.5 - 190.0, top_pad + 88.0, 380.0, 86.0)
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 65.0) * 8.0 * shake_t / 0.35
    banner.position.x += shake
    rr(Rect2(banner.position.x, banner.position.y + 6.0, banner.size.x,
        banner.size.y), Color(0, 0, 0, 0.22), 20)
    rr(banner, Color(0.12, 0.28, 0.52, 0.94), 20)
    rr_outline(banner, Color(0.99, 0.85, 0.45), 20, 4)
    var need: int = _needed()
    if state == "waveclear":
        txt("WAVE %d CLEAR!" % wave, W * 0.5, banner.position.y + 58.0, 42,
            Color(0.55, 1.0, 0.70), banner.size.x - 24.0)
    elif need >= 0:
        txt("POP NEXT:  %d" % need, W * 0.5, banner.position.y + 58.0, 46,
            Color(0.99, 0.90, 0.55), banner.size.x - 24.0)
    else:
        txt("POPPED %d" % popped, W * 0.5, banner.position.y + 58.0, 42,
            Color.WHITE, banner.size.x - 24.0)
    txt("left in wave: %d" % balloons.size(), W * 0.5, top_pad + 208.0, 27,
        Color(0.14, 0.32, 0.56), 320.0)
    var needed: int = _needed()
    for b in balloons:
        var d: Dictionary = b
        _draw_balloon(d, int(d["num"]) == needed and state == "play")
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 7.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
        star(ppos + Vector2(10, -8), 7.0 * a + 2.0,
            Color(1, 1, 1, a * 0.8), float(pd["t"]) * 6.0)
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 52.0)
    rr(pill, Color(0.08, 0.22, 0.44, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Smallest first - watch the escape line!"
    txt(line, W * 0.5, H - 84.0, 25, Color.WHITE, W - 130.0)
