extends "res://scripts/game_base.gd"
## Reaction Duel Saloon — portrait 720x1280. High noon outside the
## saloon: wait for the DRAW! signal, then tap anywhere faster than
## Deadeye Dan. Tap early and it is a foul. Dan gets quicker every
## round; first to win five rounds takes the town.

const WIN_ROUNDS: int = 5

var player_wins: int = 0
var rival_wins: int = 0
var round_num: int = 1
var state: String = "ready"
var wait_t: float = 2.5
var draw_t: float = 0.0
var result_t: float = 0.0
var rival_ms: int = 420
var last_ms: int = -1
var best_ms: int = -1
var last_result: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var muzzle_t: float = 0.0
var muzzle_side: int = 0

func meta() -> Dictionary:
    return {"title": "Reaction Duel Saloon",
        "tagline": "Wait for it... then DRAW!",
        "howto": ["Stand still and wait for the DRAW! signal.",
            "Tap anywhere the instant it appears.",
            "Tap early and you foul the round to Deadeye Dan.",
            "First to win 5 rounds takes the town!"],
        "bg": Color(0.36, 0.20, 0.14), "accent": Color(0.99, 0.78, 0.35),
        "accent2": Color(0.95, 0.45, 0.28)}

func start_game() -> void:
    player_wins = 0
    rival_wins = 0
    round_num = 1
    last_ms = -1
    best_ms = -1
    last_result = ""
    particles = []
    muzzle_t = 0.0
    _new_round()
    msg = "Round 1. Hands where Dan can see them..."
    msg_t = 3.0
    _update_hud()

func _new_round() -> void:
    state = "ready"
    wait_t = rng.randf_range(1.5, 4.0)
    draw_t = 0.0
    var base: int = 430 - (round_num - 1) * 22 - player_wins * 8
    rival_ms = clampi(base + rng.randi_range(-25, 25), 205, 450)
    _update_hud()

func _update_hud() -> void:
    if ctx == null:
        return
    var best: String = "--"
    if best_ms >= 0:
        best = "%dms" % best_ms
    ctx.set_hud("YOU %d - %d DAN   ROUND %d   BEST %s" % [player_wins,
        rival_wins, round_num, best])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-280, 280),
            rng.randf_range(-360, -30)), "t": 0.0, "col": col})

func _round_over(player_won: bool, headline: String) -> void:
    if player_won:
        player_wins += 1
    else:
        rival_wins += 1
    last_result = headline
    state = "result"
    result_t = 2.3
    _update_hud()

func tap_at(p: Vector2) -> bool:
    if state == "ready":
        last_ms = -1
        muzzle_side = 1
        muzzle_t = 0.25
        _sfx("bad", 0.9)
        _burst(Vector2(W - 190.0, H - 560.0), Color(0.99, 0.85, 0.45), 16)
        msg = "FOUL! You drew before the signal."
        msg_t = 2.6
        _round_over(false, "FOUL!")
        return true
    if state == "draw":
        last_ms = int(round(draw_t * 1000.0))
        muzzle_side = -1
        muzzle_t = 0.25
        if last_ms <= rival_ms:
            if best_ms < 0 or last_ms < best_ms:
                best_ms = last_ms
            var pts: int = 100 + maxi(0, int(float(rival_ms - last_ms) * 0.5))
            _add(pts)
            _sfx("hit", 1.15)
            _sfx("coin", 1.1)
            _burst(Vector2(W - 190.0, H - 560.0), Color(0.99, 0.85, 0.45), 28)
            msg = "%dms - Dan needed %dms. +%d" % [last_ms, rival_ms, pts]
            msg_t = 2.6
            _round_over(true, "YOU WIN THE ROUND!")
        else:
            _sfx("hurt", 0.9)
            _burst(Vector2(190.0, H - 560.0), Color(0.95, 0.50, 0.35), 18)
            msg = "%dms - Dan beat you at %dms." % [last_ms, rival_ms]
            msg_t = 2.6
            _round_over(false, "DAN WAS FASTER!")
        return true
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if muzzle_t > 0.0:
        muzzle_t -= delta
    if state == "ready":
        wait_t -= delta
        if wait_t <= 0.0:
            state = "draw"
            draw_t = 0.0
            _sfx("power", 1.25)
            msg = "DRAW!"
            msg_t = 1.2
    elif state == "draw":
        draw_t += delta
        if draw_t * 1000.0 > float(rival_ms):
            last_ms = -1
            muzzle_side = 1
            muzzle_t = 0.25
            _sfx("hit", 0.85)
            _burst(Vector2(190.0, H - 560.0), Color(0.95, 0.50, 0.35), 18)
            msg = "Dan drew in %dms. You never moved!" % rival_ms
            msg_t = 2.6
            _round_over(false, "DAN DREW FIRST!")
    elif state == "result":
        result_t -= delta
        if result_t <= 0.0:
            if player_wins >= WIN_ROUNDS or rival_wins >= WIN_ROUNDS:
                state = "over"
                _update_hud()
                if ctx != null:
                    if player_wins >= WIN_ROUNDS:
                        ctx.end_game(true, "FASTEST HAND IN TOWN!")
                    else:
                        ctx.end_game(false, "DAN RUNS THIS TOWN NOW")
            else:
                round_num += 1
                _new_round()
                msg = "Round %d. Dan is getting quicker..." % round_num
                msg_t = 2.4
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 600.0 * delta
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
    state = "draw"
    draw_t = 0.15
    rival_ms = 400
    var before: int = player_wins
    tap_at(Vector2(W * 0.5, H * 0.5))
    return {"ok": player_wins == before + 1 and last_ms == 150,
        "player_wins": player_wins, "last_ms": last_ms}

func _draw_cowboy(x: float, ground_y: float, flip: float, coat: Color,
        hat: Color, aiming: bool, slumped: bool) -> void:
    var bob: float = sin(time * 2.0 + x * 0.01) * 3.0
    var hip: Vector2 = Vector2(x, ground_y - 150.0 + bob)
    var shoulder: Vector2 = Vector2(x, ground_y - 262.0 + bob)
    if slumped:
        shoulder.y += 26.0
        shoulder.x += flip * 14.0
    # boots and legs
    draw_line(hip, Vector2(x - 34.0, ground_y), Color(0.24, 0.17, 0.12), 20.0)
    draw_line(hip, Vector2(x + 36.0, ground_y), Color(0.24, 0.17, 0.12), 20.0)
    rr(Rect2(x - 58.0, ground_y - 14.0, 46.0, 16.0), Color(0.16, 0.10, 0.06), 6)
    rr(Rect2(x + 14.0, ground_y - 14.0, 46.0, 16.0), Color(0.16, 0.10, 0.06), 6)
    # coat body
    var body: PackedVector2Array = PackedVector2Array([
        shoulder + Vector2(-42, 0), shoulder + Vector2(42, 0),
        hip + Vector2(50, 46), hip + Vector2(-50, 46)])
    draw_colored_polygon(body, coat)
    draw_line(shoulder + Vector2(0, 6), hip + Vector2(0, 40),
        Color(0.95, 0.90, 0.78), 10.0)
    rr(Rect2(hip.x - 48.0, hip.y + 8.0, 96.0, 18.0), Color(0.30, 0.19, 0.10), 6)
    rr(Rect2(hip.x - 14.0, hip.y + 10.0, 28.0, 14.0), Color(0.99, 0.80, 0.35), 4)
    # gun arm: hangs by the holster, snaps level on the draw
    var hand: Vector2 = hip + Vector2(flip * 58.0, 30.0)
    if aiming:
        hand = shoulder + Vector2(flip * 104.0, 22.0)
    draw_line(shoulder + Vector2(flip * 34.0, 14.0), hand, coat, 20.0)
    circ(hand, 13.0, Color(0.94, 0.72, 0.52))
    var muzzle: Vector2 = hand + Vector2(flip * 52.0, -4.0 if aiming else 22.0)
    draw_line(hand, muzzle, Color(0.20, 0.20, 0.24), 9.0)
    draw_line(shoulder + Vector2(-flip * 34.0, 14.0),
        hip + Vector2(-flip * 56.0, 34.0), coat, 20.0)
    # head and hat
    var head: Vector2 = shoulder + Vector2(flip * (10.0 if slumped else 0.0), -52.0)
    circ(head, 34.0, Color(0.94, 0.72, 0.52))
    circ(head + Vector2(flip * 13.0, -4.0), 4.5, Color(0.12, 0.09, 0.07))
    draw_arc(head + Vector2(flip * 8.0, 12.0), 12.0, 0.15 * PI, 0.85 * PI,
        16, Color(0.35, 0.20, 0.12), 4.0, true)
    rr(Rect2(head.x - 58.0, head.y - 38.0, 116.0, 16.0), hat, 8)
    rr(Rect2(head.x - 34.0, head.y - 78.0, 68.0, 46.0), hat, 12)
    rr(Rect2(head.x - 34.0, head.y - 46.0, 68.0, 12.0),
        Color(0.55, 0.22, 0.16), 5)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.98, 0.62, 0.34), Color(0.55, 0.30, 0.24))
    circ(Vector2(W * 0.5, top_pad + 190.0), 86.0, Color(1.0, 0.86, 0.50, 0.9))
    circ(Vector2(W * 0.5, top_pad + 190.0), 64.0, Color(1.0, 0.92, 0.62))
    # mesas
    var mesa: PackedVector2Array = PackedVector2Array([
        Vector2(0, top_pad + 330), Vector2(150, top_pad + 330),
        Vector2(185, top_pad + 430), Vector2(0, top_pad + 430)])
    draw_colored_polygon(mesa, Color(0.62, 0.34, 0.26, 0.8))
    var mesa2: PackedVector2Array = PackedVector2Array([
        Vector2(W, top_pad + 310), Vector2(W - 170, top_pad + 310),
        Vector2(W - 205, top_pad + 430), Vector2(W, top_pad + 430)])
    draw_colored_polygon(mesa2, Color(0.58, 0.31, 0.25, 0.8))
    # saloon building
    var saloon: Rect2 = Rect2(150.0, top_pad + 300.0, W - 300.0, 300.0)
    rr(saloon, Color(0.48, 0.31, 0.19), 6)
    for i in range(7):
        var px: float = saloon.position.x + 24.0 + float(i) * 56.0
        draw_line(Vector2(px, saloon.position.y + 8.0),
            Vector2(px, saloon.position.y + saloon.size.y - 8.0),
            Color(0, 0, 0, 0.16), 5.0)
    rr(Rect2(saloon.position.x - 26.0, saloon.position.y - 74.0,
        saloon.size.x + 52.0, 82.0), Color(0.38, 0.24, 0.14), 8)
    rr_outline(Rect2(saloon.position.x - 26.0, saloon.position.y - 74.0,
        saloon.size.x + 52.0, 82.0), Color(0.99, 0.80, 0.45), 8, 4)
    txt("SALOON", W * 0.5, saloon.position.y - 18.0, 56,
        Color(0.99, 0.85, 0.50), saloon.size.x)
    rr(Rect2(W * 0.5 - 62.0, saloon.position.y + 120.0, 124.0, 180.0),
        Color(0.24, 0.15, 0.09), 8)
    for i in range(2):
        var wx: float = saloon.position.x + 34.0 + float(i) * (saloon.size.x - 130.0)
        rr(Rect2(wx, saloon.position.y + 56.0, 62.0, 84.0),
            Color(0.99, 0.82, 0.45, 0.9), 8)
        draw_line(Vector2(wx + 31.0, saloon.position.y + 56.0),
            Vector2(wx + 31.0, saloon.position.y + 140.0),
            Color(0.38, 0.24, 0.14), 5.0)
    rr(Rect2(0, H - 430.0, W, 430.0), Color(0.76, 0.55, 0.34), 0)
    rr(Rect2(0, H - 430.0, W, 22.0), Color(0.86, 0.65, 0.42), 0)
    for i in range(9):
        var dx: float = 40.0 + float(i) * 80.0
        circ(Vector2(dx, H - 360.0 + float(i % 3) * 90.0), 7.0,
            Color(0, 0, 0, 0.10))
    # cacti
    for i in range(2):
        var cx: float = 52.0 if i == 0 else W - 52.0
        var cy: float = H - 470.0
        rr(Rect2(cx - 15.0, cy - 110.0, 30.0, 130.0), Color(0.26, 0.52, 0.30), 15)
        rr(Rect2(cx - 44.0, cy - 74.0, 20.0, 52.0), Color(0.26, 0.52, 0.30), 10)
        rr(Rect2(cx + 24.0, cy - 92.0, 20.0, 58.0), Color(0.26, 0.52, 0.30), 10)
    # rolling tumbleweed
    var tw_x: float = fmod(time * 90.0, W + 160.0) - 80.0
    var tw_y: float = H - 452.0 + absf(sin(time * 5.0)) * -16.0
    ring(Vector2(tw_x, tw_y), 26.0, Color(0.62, 0.47, 0.28), 4.0)
    ring(Vector2(tw_x, tw_y), 16.0, Color(0.70, 0.54, 0.32), 3.0)
    draw_line(Vector2(tw_x - 24, tw_y - 10), Vector2(tw_x + 24, tw_y + 12),
        Color(0.62, 0.47, 0.28), 3.0)
    # score stars
    for i in range(WIN_ROUNDS):
        var sp: Vector2 = Vector2(120.0 + float(i) * 52.0, top_pad + 52.0)
        var sc: Color = Color(0.99, 0.82, 0.30) if i < player_wins else Color(1, 1, 1, 0.25)
        star(sp, 21.0, sc, time * 0.4 if i < player_wins else 0.0)
        var dp: Vector2 = Vector2(W - 120.0 - float(i) * 52.0, top_pad + 52.0)
        var dc: Color = Color(0.95, 0.42, 0.30) if i < rival_wins else Color(1, 1, 1, 0.25)
        star(dp, 21.0, dc, 0.0)
    txt("YOU", 120.0, top_pad + 108.0, 28, Color.WHITE, 160.0)
    txt("DEADEYE DAN", W - 150.0, top_pad + 108.0, 28, Color.WHITE, 240.0)
    # duelists
    var ground_y: float = H - 300.0
    var player_aim: bool = state == "result" and last_ms >= 0 and last_ms <= rival_ms
    var dan_aim: bool = state == "result" and not player_aim
    _draw_cowboy(180.0, ground_y, 1.0, Color(0.20, 0.42, 0.62),
        Color(0.55, 0.38, 0.20), player_aim, dan_aim)
    _draw_cowboy(W - 180.0, ground_y, -1.0, Color(0.30, 0.24, 0.30),
        Color(0.14, 0.12, 0.14), dan_aim, player_aim)
    if muzzle_t > 0.0:
        var mx: float = 180.0 + 156.0 if muzzle_side < 0 else W - 180.0 - 156.0
        star(Vector2(mx, ground_y - 244.0), 42.0, Color(1.0, 0.88, 0.40),
            time * 9.0)
        circ(Vector2(mx, ground_y - 244.0), 15.0, Color(1, 1, 1))
    # signal banner
    var banner: Rect2 = Rect2(70.0, H - 262.0, W - 140.0, 108.0)
    var bc: Color = Color(0.16, 0.12, 0.10, 0.92)
    if state == "draw":
        bc = Color(0.82, 0.18, 0.14, 0.96)
    rr(banner, bc, 20)
    rr_outline(banner, Color(0.99, 0.82, 0.45), 20, 4)
    var headline: String = "WAIT FOR IT..."
    var sub: String = "Tap early and you foul the round"
    if state == "draw":
        headline = "DRAW!"
        sub = "TAP ANYWHERE - NOW!"
    elif state == "result":
        headline = last_result
        if last_ms >= 0:
            sub = "You %dms  -  Dan %dms" % [last_ms, rival_ms]
        else:
            sub = "Dan's draw: %dms" % rival_ms
    elif state == "over":
        headline = "DUEL OVER"
        sub = "You %d - %d Dan" % [player_wins, rival_wins]
    var pulse: int = 54
    if state == "draw":
        pulse = 66 + int(sin(time * 18.0) * 5.0)
    txt(headline, W * 0.5, banner.position.y + 58.0, pulse,
        Color(1.0, 0.92, 0.60), banner.size.x - 30.0)
    txt(sub, W * 0.5, banner.position.y + 94.0, 27, Color.WHITE,
        banner.size.x - 30.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 52.0)
    rr(pill, Color(0.14, 0.09, 0.06, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Dan needs about %dms this round." % rival_ms
    txt(line, W * 0.5, H - 84.0, 25, Color.WHITE, W - 130.0)
