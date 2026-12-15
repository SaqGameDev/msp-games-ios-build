extends "res://scripts/game_base.gd"
## Balance Scale Bazaar — portrait deduction. One coin in the pile is
## fake and lighter than the rest. Tap coins to load the left pan,
## right pan or leave them off, then WEIGH. Deduce the fake within
## the weighing limit and accuse it. Three rounds: 9 coins in 3
## weighings, 12 in 3, then 18 in 4. Three hearts for wrong calls.

const ROUNDS: Array = [[9, 3], [12, 3], [18, 4]]

var round_i: int = 0
var coin_count: int = 9
var fake: int = 0
var assign: Array = []      # -1 off, 0 left pan, 1 right pan
var cleared: Array = []     # proven genuine by a wrong accusation
var weighings_left: int = 3
var hearts: int = 3
var accuse_mode: bool = false
var tilt: float = 0.0
var tilt_target: float = 0.0
var last_result: String = ""
var history: Array = []
var time_left: float = 360.0
var state: String = "play"  # play, weighing, pause, over
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Balance Scale Bazaar",
        "tagline": "One coin is fake. The scale never lies!",
        "howto": ["One coin is fake and lighter than the others.",
            "Tap coins to load the left pan, right pan, or off.",
            "WEIGH needs the same number of coins on each pan.",
            "Then ACCUSE the fake. Wrong calls cost a heart!"],
        "bg": Color(0.24, 0.14, 0.10), "accent": Color(1.0, 0.82, 0.38),
        "accent2": Color(0.45, 0.85, 0.75)}

func start_game() -> void:
    round_i = 0
    hearts = 3
    time_left = 360.0
    particles = []
    _load_round()
    msg = "9 coins, one fake. You have 3 weighings!"
    msg_t = 3.2
    _update_hud()

func _load_round() -> void:
    var row: Array = ROUNDS[round_i]
    coin_count = int(row[0])
    weighings_left = int(row[1])
    fake = rng.randi_range(0, coin_count - 1)
    assign = []
    cleared = []
    for i in range(coin_count):
        assign.append(-1)
        cleared.append(false)
    accuse_mode = false
    tilt = 0.0
    tilt_target = 0.0
    last_result = ""
    history = []
    state = "play"
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/3   COINS %d   WEIGHINGS %d   HEARTS %d   %ds" % [
            mini(round_i + 1, 3), coin_count, weighings_left, hearts,
            int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
            rng.randf_range(-340, -60)), "t": 0.0, "col": col})

func _pan_count(side: int) -> int:
    var n: int = 0
    for a in assign:
        if int(a) == side:
            n += 1
    return n

func _pan_list(side: int) -> String:
    var out: String = ""
    for i in range(coin_count):
        if int(assign[i]) == side:
            if out != "":
                out += " "
            out += str(i + 1)
    return out

func cycle_coin(i: int) -> bool:
    if state != "play" or i < 0 or i >= coin_count or bool(cleared[i]):
        return false
    var cur: int = int(assign[i])
    assign[i] = 0 if cur == -1 else (1 if cur == 0 else -1)
    _sfx("tap", 0.95 + float(int(assign[i]) + 1) * 0.07)
    return true

func clear_pans() -> void:
    if state != "play":
        return
    for i in range(coin_count):
        assign[i] = -1
    tilt_target = 0.0
    _sfx("pop", 0.7)
    msg = "Pans cleared."
    msg_t = 1.4

# Returns -1 left pan lighter, 1 right pan lighter, 0 balanced, -99 invalid.
func weigh() -> int:
    if state != "play":
        return -99
    var left_n: int = _pan_count(0)
    var right_n: int = _pan_count(1)
    if left_n == 0 or left_n != right_n:
        _sfx("bad", 0.8)
        msg = "Load the same number of coins on each pan."
        msg_t = 2.0
        return -99
    if weighings_left <= 0:
        _sfx("bad", 0.8)
        msg = "No weighings left - time to accuse!"
        msg_t = 2.0
        return -99
    var left_w: float = 0.0
    var right_w: float = 0.0
    for i in range(coin_count):
        var w: float = 0.8 if i == fake else 1.0
        if int(assign[i]) == 0:
            left_w += w
        elif int(assign[i]) == 1:
            right_w += w
    var result: int = 0
    if left_w < right_w - 0.01:
        result = -1
    elif right_w < left_w - 0.01:
        result = 1
    weighings_left -= 1
    tilt_target = 0.17 if result == -1 else (-0.17 if result == 1 else 0.0)
    if result == -1:
        last_result = "LEFT PAN IS LIGHTER!"
    elif result == 1:
        last_result = "RIGHT PAN IS LIGHTER!"
    else:
        last_result = "PERFECTLY BALANCED!"
    history.append("L:%s  vs  R:%s  ->  %s" % [_pan_list(0), _pan_list(1),
        "LEFT LIGHT" if result == -1 else ("RIGHT LIGHT" if result == 1
        else "BALANCED")])
    if history.size() > 3:
        history.pop_front()
    state = "weighing"
    state_t = 1.5
    _sfx("power", 0.8)
    msg = last_result
    msg_t = 2.6
    _update_hud()
    return result

func accuse(i: int) -> bool:
    if state != "play" or i < 0 or i >= coin_count or bool(cleared[i]):
        return false
    if i == fake:
        var pts: int = 300 + weighings_left * 100
        if ctx != null:
            ctx.add_score(pts)
        _burst(_coin_pos(i), Color(1.0, 0.85, 0.40), 36)
        accuse_mode = false
        round_i += 1
        if round_i >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "EVERY FAKE FOUND - BAZAAR LEGEND!")
        else:
            state = "pause"
            state_t = 1.9
            _sfx("good")
            msg = "Coin %d was the fake! +%d points" % [i + 1, pts]
            msg_t = 2.8
            _update_hud()
        return true
    hearts -= 1
    cleared[i] = true
    assign[i] = -1
    accuse_mode = false
    _sfx("hurt", 0.9)
    if hearts <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE FAKE WAS COIN %d" % (fake + 1))
    else:
        msg = "Coin %d is genuine! %d hearts left." % [i + 1, hearts]
        msg_t = 2.6
    _update_hud()
    return false

func _cols() -> int:
    return 5 if coin_count <= 9 else 6

func _coin_pos(i: int) -> Vector2:
    var cols: int = _cols()
    var rows: int = int(ceil(float(coin_count) / float(cols)))
    var row: int = i / cols
    var col: int = i % cols
    var in_row: int = mini(cols, coin_count - row * cols)
    var spacing_x: float = W * 0.155
    var x: float = W * 0.5 + (float(col) - float(in_row - 1) * 0.5) * spacing_x
    var y: float = H * 0.615 + (float(row) - float(rows - 1) * 0.5) * H * 0.082
    return Vector2(x, y)

func _coin_radius() -> float:
    return 50.0 if coin_count <= 9 else 46.0

func _weigh_rect() -> Rect2:
    return Rect2(36.0, H - 302.0, W * 0.5 - 52.0, 98.0)

func _accuse_rect() -> Rect2:
    return Rect2(W * 0.5 + 16.0, H - 302.0, W * 0.5 - 52.0, 98.0)

func _clear_rect() -> Rect2:
    return Rect2(W * 0.5 - 130.0, H - 188.0, 260.0, 64.0)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if _weigh_rect().has_point(p):
        return weigh() != -99
    if _accuse_rect().has_point(p):
        accuse_mode = not accuse_mode
        _sfx("ui", 1.0 if accuse_mode else 0.8)
        msg = "Tap the coin you believe is fake!" if accuse_mode \
            else "Accuse mode off. Load the pans."
        msg_t = 2.2
        return true
    if _clear_rect().has_point(p):
        clear_pans()
        return true
    for i in range(coin_count):
        if p.distance_to(_coin_pos(i)) <= _coin_radius() + 8.0:
            if accuse_mode:
                accuse(i)
                return true
            return cycle_coin(i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    tilt = lerpf(tilt, tilt_target, clampf(delta * 3.5, 0.0, 1.0))
    if state == "play" or state == "weighing":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "BAZAAR CLOSED - FAKE WAS COIN %d" % (fake + 1))
        _update_hud()
    if state == "weighing":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            if weighings_left <= 0:
                msg = "No weighings left. Accuse the fake!"
                msg_t = 2.6
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_round()
            msg = "%d coins, one fake. %d weighings!" % [coin_count, weighings_left]
            msg_t = 3.0
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    # Weigh two known-genuine coins against each other: must balance.
    var genuine: Array = []
    for i in range(coin_count):
        if i != fake:
            genuine.append(i)
    var before: int = weighings_left
    assign[int(genuine[0])] = 0
    assign[int(genuine[1])] = 1
    var result: int = weigh()
    return {"ok": result == 0 and weighings_left == before - 1
        and history.size() == 1, "result": result, "fake": fake + 1}

func _draw_heart(p: Vector2, filled: bool) -> void:
    var col: Color = Color(0.95, 0.38, 0.42) if filled else Color(1, 1, 1, 0.18)
    circ(p + Vector2(-10, -4), 11.0, col)
    circ(p + Vector2(10, -4), 11.0, col)
    var pts := PackedVector2Array([p + Vector2(-20, 0), p + Vector2(20, 0),
        p + Vector2(0, 26)])
    draw_colored_polygon(pts, col)

func _draw_pan(side: int, hang: Vector2) -> void:
    var pan_y: float = hang.y + 118.0
    var center: Vector2 = Vector2(hang.x, pan_y)
    draw_line(hang, center + Vector2(-78, 0), Color(0.85, 0.78, 0.60), 4.0)
    draw_line(hang, center + Vector2(78, 0), Color(0.85, 0.78, 0.60), 4.0)
    draw_line(hang, center + Vector2(0, -6), Color(0.85, 0.78, 0.60), 4.0)
    var bowl := PackedVector2Array()
    for s in range(13):
        var f: float = float(s) / 12.0
        bowl.append(center + Vector2(-92.0 + f * 184.0, sin(f * PI) * 34.0))
    bowl.append(center + Vector2(92, -4))
    bowl.append(center + Vector2(-92, -4))
    draw_colored_polygon(bowl, Color(0.72, 0.52, 0.24))
    draw_line(center + Vector2(-92, -2), center + Vector2(92, -2),
        Color(0.95, 0.78, 0.42), 7.0)
    txt("LEFT" if side == 0 else "RIGHT", center.x, center.y + 68.0, 28,
        Color(0.55, 0.85, 1.0) if side == 0 else Color(1.0, 0.62, 0.55), 160)
    # loaded coins resting in the bowl
    var idx: int = 0
    for i in range(coin_count):
        if int(assign[i]) == side:
            var col: int = idx % 4
            var row: int = idx / 4
            var cp: Vector2 = center + Vector2(-54.0 + float(col) * 36.0,
                -22.0 - float(row) * 34.0)
            circ(cp, 17.0, Color(1.0, 0.84, 0.38))
            ring(cp, 17.0, Color(0.80, 0.58, 0.18), 3.0)
            txt(str(i + 1), cp.x, cp.y + 8, 24, Color(0.45, 0.30, 0.08), 34)
            idx += 1

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.23, 0.13, 0.10), Color(0.36, 0.20, 0.13))
    # bazaar backdrop: striped awning, lanterns, rug
    for i in range(9):
        var ax: float = float(i) * W / 9.0
        var stripe: Color = Color(0.72, 0.30, 0.28, 0.85) if i % 2 == 0 \
            else Color(0.92, 0.78, 0.55, 0.85)
        draw_rect(Rect2(ax, top_pad - 6, W / 9.0, 54), stripe)
        circ(Vector2(ax + W / 18.0, top_pad + 48), W / 18.0, stripe)
    for i in range(4):
        var lx: float = W * (0.14 + float(i) * 0.24)
        var sway: float = sin(time * 1.6 + float(i) * 1.3) * 6.0
        draw_line(Vector2(lx, top_pad + 52), Vector2(lx + sway, top_pad + 96),
            Color(0, 0, 0, 0.5), 3.0)
        circ(Vector2(lx + sway, top_pad + 114), 22, Color(1.0, 0.80, 0.42, 0.30))
        circ(Vector2(lx + sway, top_pad + 114), 11, Color(1.0, 0.86, 0.50))
    rr(Rect2(24, H * 0.50, W - 48, H * 0.255), Color(0.45, 0.20, 0.24, 0.55), 24)
    rr_outline(Rect2(24, H * 0.50, W - 48, H * 0.255),
        Color(0.95, 0.78, 0.45, 0.5), 24, 3)
    # hearts + round pips
    for i in range(3):
        _draw_heart(Vector2(66.0 + float(i) * 54.0, top_pad + 92.0), i < hearts)
        var pip: Vector2 = Vector2(W - 66.0 - float(2 - i) * 54.0, top_pad + 92.0)
        var pc: Color = Color(0.50, 0.95, 0.65) if i < round_i else (
            Color(1.0, 0.82, 0.45) if i == round_i else Color(1, 1, 1, 0.25))
        circ(pip, 16, pc)
        txt(str(i + 1), pip.x, pip.y + 9, 26, Color(0.23, 0.13, 0.10), 34)
    var tfrac: float = clampf(time_left / 360.0, 0.0, 1.0)
    rr(Rect2(70, top_pad + 122, W - 140, 12), Color(0, 0, 0, 0.4), 6)
    rr(Rect2(70, top_pad + 122, (W - 140.0) * tfrac, 12),
        Color(0.45, 0.85, 0.75) if time_left > 40.0 else Color(0.95, 0.42, 0.38), 6)
    # the scale: pillar, tilting beam, pans
    var pivot: Vector2 = Vector2(W * 0.5, top_pad + 196.0)
    var base_y: float = top_pad + 392.0
    rr(Rect2(pivot.x - 16, pivot.y, 32, base_y - pivot.y), Color(0.55, 0.40, 0.20), 10)
    rr(Rect2(pivot.x - 92, base_y, 184, 30), Color(0.45, 0.32, 0.16), 12)
    rr(Rect2(pivot.x - 64, base_y - 26, 128, 28), Color(0.62, 0.46, 0.24), 10)
    var half: float = W * 0.31
    var beam_dir: Vector2 = Vector2(cos(tilt), sin(tilt))
    var left_end: Vector2 = pivot - beam_dir * half
    var right_end: Vector2 = pivot + beam_dir * half
    draw_line(left_end, right_end, Color(0.85, 0.64, 0.30), 14.0)
    draw_line(left_end, right_end, Color(1.0, 0.85, 0.48), 6.0)
    circ(pivot, 20.0, Color(0.95, 0.76, 0.38))
    ring(pivot, 20.0, Color(0.60, 0.44, 0.18), 4.0)
    star(pivot + Vector2(0, -42), 16.0, Color(1.0, 0.85, 0.42), time * 0.8)
    _draw_pan(0, left_end)
    _draw_pan(1, right_end)
    if last_result != "":
        txt(last_result, W * 0.5, H * 0.428, 36, Color(1.0, 0.90, 0.60), 620)
    for i in range(history.size()):
        txt(String(history[i]), W * 0.5, H * 0.452 + float(i) * 28.0, 25,
            Color(1, 1, 1, 0.75), W - 90.0)
    # coin pile
    var radius: float = _coin_radius()
    for i in range(coin_count):
        var p: Vector2 = _coin_pos(i)
        var is_cleared: bool = bool(cleared[i])
        var side: int = int(assign[i])
        circ(p + Vector2(0, 6), radius, Color(0, 0, 0, 0.35))
        var body: Color = Color(0.62, 0.62, 0.64) if is_cleared \
            else Color(1.0, 0.84, 0.38)
        circ(p, radius, body)
        ring(p, radius * 0.78, Color(0.80, 0.58, 0.18) if not is_cleared
            else Color(0.45, 0.45, 0.47), 4.0)
        if side == 0:
            ring(p, radius + 5.0, Color(0.45, 0.80, 1.0), 6.0)
        elif side == 1:
            ring(p, radius + 5.0, Color(1.0, 0.52, 0.48), 6.0)
        txt(str(i + 1), p.x, p.y + 16, 44,
            Color(0.45, 0.30, 0.08) if not is_cleared else Color(0.35, 0.35, 0.37),
            radius * 2.0)
        if side >= 0:
            var badge: Vector2 = p + Vector2(radius * 0.72, -radius * 0.72)
            circ(badge, 19.0, Color(0.30, 0.62, 0.95) if side == 0
                else Color(0.92, 0.40, 0.38))
            txt("L" if side == 0 else "R", badge.x, badge.y + 10, 28,
                Color.WHITE, 38)
        if is_cleared:
            draw_line(p + Vector2(-radius * 0.6, -radius * 0.6),
                p + Vector2(radius * 0.6, radius * 0.6),
                Color(0.85, 0.30, 0.30), 8.0)
            draw_line(p + Vector2(radius * 0.6, -radius * 0.6),
                p + Vector2(-radius * 0.6, radius * 0.6),
                Color(0.85, 0.30, 0.30), 8.0)
    # buttons
    var wr: Rect2 = _weigh_rect()
    var wc: Color = Color(0.20, 0.62, 0.55) if state == "play" and weighings_left > 0 \
        else Color(0.32, 0.42, 0.40)
    rr(Rect2(wr.position.x, wr.position.y + 6, wr.size.x, wr.size.y),
        Color(0, 0, 0, 0.35), 20)
    rr(wr, wc, 20)
    rr_outline(wr, Color(0.70, 1.0, 0.90, 0.85), 20, 3)
    txt("WEIGH (%d)" % weighings_left, wr.get_center().x,
        wr.get_center().y + 17, 42, Color.WHITE, wr.size.x - 12.0)
    var ar: Rect2 = _accuse_rect()
    var ac: Color = Color(0.85, 0.32, 0.30) if accuse_mode else Color(0.58, 0.34, 0.30)
    if state != "play":
        ac = Color(0.40, 0.34, 0.32)
    rr(Rect2(ar.position.x, ar.position.y + 6, ar.size.x, ar.size.y),
        Color(0, 0, 0, 0.35), 20)
    rr(ar, ac, 20)
    rr_outline(ar, Color(1.0, 0.80, 0.70, 0.9), 20, 3)
    txt("ACCUSE!" if not accuse_mode else "TAP THE FAKE", ar.get_center().x,
        ar.get_center().y + 17, 40, Color.WHITE, ar.size.x - 12.0)
    var cr: Rect2 = _clear_rect()
    rr(cr, Color(0.36, 0.28, 0.22), 16)
    rr_outline(cr, Color(1.0, 0.85, 0.60, 0.7), 16, 3)
    txt("CLEAR PANS", cr.get_center().x, cr.get_center().y + 13, 32,
        Color(1.0, 0.92, 0.78), cr.size.x - 12.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill: Rect2 = Rect2(40, H - 104, W - 80, 56)
    rr(pill, Color(0.14, 0.08, 0.06, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap coins: off, left pan, right pan. Then WEIGH."
    txt(line, W * 0.5, H - 68, 26, Color.WHITE, W - 110.0)
