extends "res://scripts/game_base.gd"
## Invader Garden Guard — landscape 1280x720. Cute garden pests march down
## in swaying formation toward your flower beds. Drag the gardener along
## the soil, hold to spray foam darts, catch water drops for triple darts,
## and clear 3 waves. A pest that reaches the plants eats one: 3 hearts.

const WAVES: int = 3
const START_HEARTS: int = 3
const GROUND_Y: float = 606.0
const GARDENER_Y: float = 596.0
const KIND_BEETLE: int = 0
const KIND_APHID: int = 1
const KIND_SNAIL: int = 2

var state: String = "play"  # play | waveclear | over
var state_t: float = 0.0
var wave: int = 1
var hearts: int = START_HEARTS
var gardener_x: float = 640.0
var gardener_target: float = 640.0
var firing: bool = false
var fire_t: float = 0.0
var power_t: float = 0.0
var pests: Array = []       # {home, pos, kind, hp, golden, alive, diving, vel, phase}
var pests_total: int = 0
var pests_left: int = 0
var kills: int = 0
var darts: Array = []       # {pos, vel}
var drops: Array = []       # water powerups {pos, t}
var particles: Array = []
var formation_x: float = 640.0
var formation_y: float = 210.0
var dive_t: float = 4.0
var ground_cool: float = 0.0
var eaten: int = 0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Invader Garden Guard",
        "tagline": "Foam the pests, save the flower beds!",
        "howto": ["Drag to move the gardener along the soil.",
            "Hold anywhere to spray foam darts upward.",
            "Catch water drops for triple darts. Snails take 2 hits!",
            "Clear 3 waves. Pests reaching plants cost a heart."],
        "bg": Color(0.45, 0.78, 0.96), "accent": Color(0.42, 0.86, 0.46),
        "accent2": Color(0.99, 0.62, 0.72)}

func start_game() -> void:
    state = "play"
    hearts = START_HEARTS
    gardener_x = W * 0.5
    gardener_target = gardener_x
    firing = false
    fire_t = 0.0
    power_t = 0.0
    kills = 0
    eaten = 0
    darts = []
    drops = []
    particles = []
    ground_cool = 0.0
    shake_t = 0.0
    _build_wave(1)
    msg = "Wave 1: hold to spray foam at the marching pests!"
    msg_t = 3.2
    _update_hud()

func _build_wave(w: int) -> void:
    wave = w
    pests = []
    darts = []
    var cols: int = 7 + w
    var rows: int = 3 if w < 3 else 4
    var spacing_x: float = 104.0
    var spacing_y: float = 76.0
    formation_x = W * 0.5
    formation_y = top_pad + 118.0
    dive_t = maxf(5.0 - float(w) * 0.9, 2.4)
    var golden_i: int = rng.randi_range(0, cols * rows - 1)
    var idx: int = 0
    for r in range(rows):
        for c in range(cols):
            var kind: int = KIND_BEETLE
            if r == 0:
                kind = KIND_SNAIL
            elif r == 1:
                kind = KIND_APHID
            var home: Vector2 = Vector2(
                (float(c) - float(cols - 1) * 0.5) * spacing_x,
                float(r) * spacing_y)
            pests.append({"home": home, "pos": Vector2.ZERO, "kind": kind,
                "hp": 2 if kind == KIND_SNAIL else 1,
                "golden": idx == golden_i, "alive": true, "diving": false,
                "vel": Vector2.ZERO, "phase": rng.randf_range(0.0, 6.28)})
            idx += 1
    pests_total = pests.size()
    pests_left = pests_total
    _sync_formation(0.0)
    _update_hud()

func _sync_formation(sway: float) -> void:
    for p in pests:
        var pd: Dictionary = p
        if bool(pd["alive"]) and not bool(pd["diving"]):
            var home: Vector2 = pd["home"]
            pd["pos"] = Vector2(formation_x + home.x + sway,
                formation_y + home.y)

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("WAVE %d/%d   PESTS %d   HEARTS %d" % [wave, WAVES,
        pests_left, hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-230.0, 230.0),
                rng.randf_range(-300.0, -20.0)),
            "t": 0.0, "col": col})

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        var p: Vector2 = press_pos(event)
        gardener_target = clampf(p.x, 70.0, W - 70.0)
        firing = true
        fire_t = minf(fire_t, 0.02)
    elif event is InputEventScreenDrag:
        var p2: Vector2 = press_pos(event)
        gardener_target = clampf(p2.x, 70.0, W - 70.0)
        firing = true
    elif is_release(event):
        firing = false

func _fire_darts() -> void:
    var muzzle: Vector2 = Vector2(gardener_x, GARDENER_Y - 178.0)
    if power_t > 0.0:
        for i in range(3):
            var ang: float = -PI * 0.5 + float(i - 1) * 0.24
            darts.append({"pos": muzzle,
                "vel": Vector2(cos(ang), sin(ang)) * 820.0})
    else:
        darts.append({"pos": muzzle, "vel": Vector2(0.0, -840.0)})
    _sfx("tap", 1.35)
    _burst(muzzle, Color(0.75, 0.93, 0.99), 3)

func _kill_pest(pd: Dictionary) -> void:
    pd["alive"] = false
    pests_left -= 1
    kills += 1
    var pos: Vector2 = pd["pos"]
    var golden: bool = bool(pd["golden"])
    var kind: int = int(pd["kind"])
    if golden:
        _add(250)
        _sfx("coin", 1.3)
        _burst(pos, Color(0.99, 0.84, 0.36), 30)
        msg = "Golden pest foamed! +250 bonus points!"
        msg_t = 2.2
    elif kind == KIND_SNAIL:
        _add(80)
        _sfx("pop", 0.85)
        _burst(pos, Color(0.98, 0.72, 0.52), 18)
    else:
        _add(50)
        _sfx("pop", 1.0 + float(kills % 6) * 0.05)
        _burst(pos, Color(0.62, 0.92, 0.58), 16)
    if kills % 9 == 0 or rng.randf() < 0.07:
        drops.append({"pos": pos, "t": 0.0})
    _update_hud()
    if pests_left <= 0 and state == "play":
        _wave_done()

func _wave_done() -> void:
    _add(300 + wave * 150)
    _burst(Vector2(W * 0.5, 300.0), Color(0.99, 0.84, 0.42), 42)
    if wave >= WAVES:
        state = "over"
        _add(hearts * 200)
        if ctx != null:
            ctx.end_game(true, "GARDEN SAVED - ALL WAVES FOAMED!")
        return
    state = "waveclear"
    state_t = 1.8
    firing = false
    _sfx("win", 1.05)
    msg = "Wave %d cleared! The next swarm is coming..." % wave
    msg_t = 2.4
    _update_hud()

func _pest_reaches_plants(pd: Dictionary) -> void:
    pd["alive"] = false
    pests_left -= 1
    var pos: Vector2 = pd["pos"]
    _burst(Vector2(pos.x, GROUND_Y), Color(0.55, 0.80, 0.42), 22)
    if ground_cool > 0.0:
        _update_hud()
        if pests_left <= 0 and state == "play":
            _wave_done()
        return
    hearts -= 1
    eaten += 1
    ground_cool = 1.6
    shake_t = 0.45
    _sfx("hurt", 0.85)
    msg = "A pest ate a plant! %d %s left!" % [hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.4
    # Forgiving reset: swarm backs off, divers scatter home.
    formation_y = maxf(formation_y - 84.0, top_pad + 96.0)
    for p in pests:
        var other: Dictionary = p
        if bool(other["alive"]) and bool(other["diving"]):
            other["diving"] = false
    _sync_formation(0.0)
    _update_hud()
    if hearts <= 0:
        state = "over"
        if ctx != null:
            ctx.end_game(false, "FLOWER BEDS EATEN - WAVE %d" % wave)
        return
    if pests_left <= 0 and state == "play":
        _wave_done()

func step_darts(delta: float) -> void:
    var kept: Array = []
    for d in darts:
        var dd: Dictionary = d
        var pos: Vector2 = dd["pos"]
        var vel: Vector2 = dd["vel"]
        var steps: int = clampi(int(ceil(vel.length() * delta / 10.0)), 1, 12)
        var dt: float = delta / float(steps)
        var consumed: bool = false
        for s in range(steps):
            pos += vel * dt
            for p in pests:
                var pd: Dictionary = p
                if not bool(pd["alive"]):
                    continue
                var pp: Vector2 = pd["pos"]
                if pos.distance_to(pp) <= 36.0:
                    consumed = true
                    pd["hp"] = int(pd["hp"]) - 1
                    if int(pd["hp"]) <= 0:
                        _kill_pest(pd)
                    else:
                        _sfx("hit", 0.8)
                        _burst(pos, Color(0.98, 0.80, 0.58), 8)
                        msg = "Snail shell cracked - one more dart!"
                        msg_t = 1.4
                    break
            if consumed:
                break
        dd["pos"] = pos
        if not consumed and pos.y > top_pad + 10.0 and pos.x > 10.0 \
                and pos.x < W - 10.0:
            kept.append(dd)
    darts = kept

func step_pests(delta: float) -> void:
    var sway_amp: float = 58.0 + float(wave) * 16.0
    var sway: float = sin(time * (0.85 + float(wave) * 0.16)) * sway_amp
    formation_y += (6.5 + float(wave) * 3.2) * delta
    _sync_formation(sway)
    dive_t -= delta
    if dive_t <= 0.0:
        dive_t = maxf(4.6 - float(wave) * 0.8, 2.2) * rng.randf_range(0.8, 1.25)
        var divers: Array = []
        for p in pests:
            var pd: Dictionary = p
            if bool(pd["alive"]) and not bool(pd["diving"]):
                divers.append(pd)
        if not divers.is_empty():
            var chosen: Dictionary = divers[rng.randi_range(0, divers.size() - 1)]
            chosen["diving"] = true
            var cp: Vector2 = chosen["pos"]
            var aim_x: float = clampf(gardener_x + rng.randf_range(-170.0, 170.0),
                80.0, W - 80.0)
            var fall_time: float = maxf((GROUND_Y - cp.y) / (185.0 + float(wave) * 34.0), 0.4)
            chosen["vel"] = Vector2((aim_x - cp.x) / fall_time,
                185.0 + float(wave) * 34.0)
            _sfx("jump", 0.7)
            msg = "A pest is diving for the plants!"
            msg_t = 1.5
    var reached: Array = []
    for p2 in pests:
        var pd2: Dictionary = p2
        if not bool(pd2["alive"]):
            continue
        if bool(pd2["diving"]):
            var pos: Vector2 = pd2["pos"]
            var vel: Vector2 = pd2["vel"]
            vel.x += sin(time * 6.0 + float(pd2["phase"])) * 130.0 * delta
            pos += vel * delta
            pd2["pos"] = pos
            pd2["vel"] = vel
        var final_pos: Vector2 = pd2["pos"]
        if final_pos.y >= GROUND_Y - 16.0:
            reached.append(pd2)
    for r in reached:
        var rd: Dictionary = r
        if bool(rd["alive"]) and state == "play":
            _pest_reaches_plants(rd)

func step_drops(delta: float) -> void:
    var kept: Array = []
    for d in drops:
        var dd: Dictionary = d
        dd["t"] = float(dd["t"]) + delta
        var pos: Vector2 = dd["pos"]
        pos.y += 205.0 * delta
        pos.x += sin(float(dd["t"]) * 4.2) * 30.0 * delta
        dd["pos"] = pos
        var caught: bool = pos.y >= GARDENER_Y - 92.0 \
            and pos.y <= GARDENER_Y + 16.0 \
            and absf(pos.x - gardener_x) <= 62.0
        if caught:
            power_t = 10.0
            _add(50)
            _sfx("power", 1.15)
            _burst(pos, Color(0.45, 0.82, 0.98), 20)
            msg = "Water drop! Triple foam darts for 10 seconds!"
            msg_t = 2.2
        elif pos.y < GROUND_Y + 24.0:
            kept.append(dd)
    drops = kept

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.05)
    if msg_t > 0.0:
        msg_t -= delta
    if power_t > 0.0:
        power_t -= delta
    if ground_cool > 0.0:
        ground_cool -= delta
    if shake_t > 0.0:
        shake_t -= delta
    var diff: float = gardener_target - gardener_x
    gardener_x += clampf(diff, -1900.0 * delta, 1900.0 * delta)
    gardener_x = clampf(gardener_x, 70.0, W - 70.0)
    if state == "waveclear":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            _build_wave(wave + 1)
            msg = "Wave %d: faster, thicker, hungrier!" % wave
            msg_t = 2.4
    elif state == "play":
        if firing:
            fire_t -= delta
            if fire_t <= 0.0:
                fire_t = 0.23
                _fire_darts()
        else:
            fire_t = minf(fire_t, 0.05)
        step_darts(delta)
        if state == "play":
            step_pests(delta)
        step_drops(delta)
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 620.0 * delta
        pd["vel"] = vel
        var pos: Vector2 = pd["pos"]
        pd["pos"] = pos + vel * delta
        if float(pd["t"]) < 0.9:
            kept.append(pd)
    particles = kept

func smoke_exercise() -> Dictionary:
    # 1) Park a pest above the gardener and foam it with a real dart.
    var target: Dictionary = {}
    for p in pests:
        var pd: Dictionary = p
        if bool(pd["alive"]):
            target = pd
            break
    if target.is_empty():
        return {"ok": false, "reason": "no pests"}
    target["hp"] = 1
    target["golden"] = false
    target["diving"] = true
    target["vel"] = Vector2.ZERO
    target["pos"] = Vector2(gardener_x, 400.0)
    darts = [{"pos": Vector2(gardener_x, 468.0), "vel": Vector2(0.0, -840.0)}]
    var kills_before: int = kills
    for i in range(10):
        step_darts(1.0 / 60.0)
        if kills > kills_before:
            break
    var dart_ok: bool = kills == kills_before + 1 and not bool(target["alive"])
    # 2) A falling water drop must switch on triple darts.
    drops = [{"pos": Vector2(gardener_x, GARDENER_Y - 96.0), "t": 0.0}]
    power_t = 0.0
    step_drops(0.1)
    var drop_ok: bool = power_t > 5.0
    firing = false
    darts = []
    return {"ok": dart_ok and drop_ok, "kills": kills,
        "pests_left": pests_left, "power_t": power_t}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_pest(pd: Dictionary) -> void:
    var pos: Vector2 = pd["pos"]
    var kind: int = int(pd["kind"])
    var golden: bool = bool(pd["golden"])
    var wob: float = sin(time * 7.0 + float(pd["phase"])) * 3.0
    var c: Vector2 = pos + Vector2(0, wob)
    if golden:
        circ(c, 46.0, Color(0.99, 0.84, 0.36, 0.35 + 0.18 * sin(time * 5.0)))
        star(c + Vector2(24, -30), 11.0, Color(0.99, 0.88, 0.48), time * 3.0)
    if kind == KIND_BEETLE:
        var shell: Color = Color(0.99, 0.78, 0.30) if golden else Color(0.72, 0.36, 0.78)
        for i in range(3):
            var ly: float = c.y - 8.0 + float(i) * 13.0
            var kick: float = sin(time * 12.0 + float(i) * 2.0
                + float(pd["phase"])) * 5.0
            draw_line(Vector2(c.x - 20, ly), Vector2(c.x - 38, ly + 8 + kick),
                Color(0.24, 0.16, 0.30), 5.0)
            draw_line(Vector2(c.x + 20, ly), Vector2(c.x + 38, ly + 8 - kick),
                Color(0.24, 0.16, 0.30), 5.0)
        circ(c, 27.0, shell)
        circ(c + Vector2(0, 8), 23.0, shell.lightened(0.14))
        draw_line(c + Vector2(0, -24), c + Vector2(0, 26),
            shell.darkened(0.35), 4.0)
        circ(c + Vector2(-12, -2), 5.5, Color(0.30, 0.18, 0.38))
        circ(c + Vector2(13, 10), 5.5, Color(0.30, 0.18, 0.38))
        circ(c + Vector2(-13, 16), 4.5, Color(0.30, 0.18, 0.38))
        circ(c + Vector2(0, -30), 15.0, Color(0.30, 0.20, 0.36))
        draw_line(c + Vector2(-8, -42), c + Vector2(-20, -58),
            Color(0.24, 0.16, 0.30), 4.0)
        draw_line(c + Vector2(8, -42), c + Vector2(20, -58),
            Color(0.24, 0.16, 0.30), 4.0)
        circ(c + Vector2(-20, -58), 5.0, Color(0.98, 0.62, 0.72))
        circ(c + Vector2(20, -58), 5.0, Color(0.98, 0.62, 0.72))
        circ(c + Vector2(-6, -32), 4.6, Color.WHITE)
        circ(c + Vector2(6, -32), 4.6, Color.WHITE)
        circ(c + Vector2(-6, -30), 2.4, Color(0.10, 0.08, 0.14))
        circ(c + Vector2(6, -30), 2.4, Color(0.10, 0.08, 0.14))
    elif kind == KIND_APHID:
        var body: Color = Color(0.99, 0.80, 0.32) if golden else Color(0.52, 0.86, 0.44)
        for i2 in range(3):
            var ly2: float = c.y + 2.0 + float(i2) * 11.0
            draw_line(Vector2(c.x - 16, ly2), Vector2(c.x - 32, ly2 + 10),
                body.darkened(0.4), 5.0)
            draw_line(Vector2(c.x + 16, ly2), Vector2(c.x + 32, ly2 + 10),
                body.darkened(0.4), 5.0)
        circ(c + Vector2(0, 8), 25.0, body)
        circ(c + Vector2(0, -16), 18.0, body.lightened(0.12))
        circ(c + Vector2(-10, 14), 6.0, body.lightened(0.35))
        circ(c + Vector2(11, 20), 5.0, body.lightened(0.35))
        draw_line(c + Vector2(-7, -30), c + Vector2(-17, -48),
            body.darkened(0.4), 4.0)
        draw_line(c + Vector2(7, -30), c + Vector2(17, -48),
            body.darkened(0.4), 4.0)
        circ(c + Vector2(-7, -19), 5.2, Color.WHITE)
        circ(c + Vector2(7, -19), 5.2, Color.WHITE)
        circ(c + Vector2(-7, -17), 2.6, Color(0.10, 0.14, 0.08))
        circ(c + Vector2(7, -17), 2.6, Color(0.10, 0.14, 0.08))
        circ(c + Vector2(-13, -9), 5.0, Color(0.98, 0.66, 0.66, 0.8))
        circ(c + Vector2(13, -9), 5.0, Color(0.98, 0.66, 0.66, 0.8))
    else:
        var shell2: Color = Color(0.99, 0.80, 0.32) if golden else Color(0.94, 0.56, 0.38)
        var hp: int = int(pd["hp"])
        rr(Rect2(c.x - 34, c.y + 12, 72, 20), Color(0.66, 0.86, 0.58), 10)
        circ(c + Vector2(34, 8), 14.0, Color(0.74, 0.92, 0.64))
        draw_line(c + Vector2(30, -2), c + Vector2(24, -24),
            Color(0.50, 0.74, 0.44), 5.0)
        draw_line(c + Vector2(40, -2), c + Vector2(44, -24),
            Color(0.50, 0.74, 0.44), 5.0)
        circ(c + Vector2(24, -26), 6.0, Color.WHITE)
        circ(c + Vector2(44, -26), 6.0, Color.WHITE)
        circ(c + Vector2(24, -24), 3.0, Color(0.12, 0.16, 0.10))
        circ(c + Vector2(44, -24), 3.0, Color(0.12, 0.16, 0.10))
        circ(c + Vector2(-8, -4), 30.0, shell2)
        ring(c + Vector2(-8, -4), 21.0, shell2.darkened(0.30), 5.0)
        ring(c + Vector2(-8, -4), 12.0, shell2.lightened(0.25), 5.0)
        circ(c + Vector2(-8, -4), 5.5, shell2.darkened(0.35))
        if hp < 2:
            draw_line(c + Vector2(-28, -24), c + Vector2(-12, -8),
                Color(0.30, 0.16, 0.12, 0.8), 3.5)
            draw_line(c + Vector2(-12, -8), c + Vector2(2, -20),
                Color(0.30, 0.16, 0.12, 0.8), 3.5)

func _draw_gardener() -> void:
    var x: float = gardener_x
    var bob: float = sin(time * 6.0) * 2.0 if firing else sin(time * 2.4) * 2.0
    var base: float = GARDENER_Y + 34.0
    # boots and legs
    rr(Rect2(x - 26, base - 34, 18, 34), Color(0.28, 0.44, 0.72), 7)
    rr(Rect2(x + 8, base - 34, 18, 34), Color(0.28, 0.44, 0.72), 7)
    rr(Rect2(x - 32, base - 8, 28, 12), Color(0.42, 0.28, 0.18), 5)
    rr(Rect2(x + 4, base - 8, 28, 12), Color(0.42, 0.28, 0.18), 5)
    # overalls and shirt
    rr(Rect2(x - 30, base - 92 + bob, 60, 62), Color(0.32, 0.52, 0.82), 14)
    rr(Rect2(x - 30, base - 92 + bob, 60, 24), Color(0.98, 0.72, 0.36), 12)
    circ(Vector2(x - 13, base - 58 + bob), 5.0, Color(0.99, 0.86, 0.44))
    circ(Vector2(x + 13, base - 58 + bob), 5.0, Color(0.99, 0.86, 0.44))
    # head, smile, sun hat
    circ(Vector2(x, base - 116 + bob), 23.0, Color(0.98, 0.80, 0.62))
    circ(Vector2(x - 8, base - 120 + bob), 3.4, Color(0.14, 0.10, 0.10))
    circ(Vector2(x + 8, base - 120 + bob), 3.4, Color(0.14, 0.10, 0.10))
    draw_arc(Vector2(x, base - 110 + bob), 9.0, PI * 0.15, PI * 0.85, 16,
        Color(0.45, 0.26, 0.18), 3.5, true)
    circ(Vector2(x - 16, base - 108 + bob), 5.5, Color(0.98, 0.66, 0.60, 0.8))
    circ(Vector2(x + 16, base - 108 + bob), 5.5, Color(0.98, 0.66, 0.60, 0.8))
    rr(Rect2(x - 40, base - 142 + bob, 80, 13), Color(0.96, 0.80, 0.42), 7)
    rr(Rect2(x - 24, base - 166 + bob, 48, 28), Color(0.99, 0.86, 0.50), 12)
    rr(Rect2(x - 24, base - 146 + bob, 48, 10), Color(0.42, 0.80, 0.46), 5)
    # arms holding the foam blaster up
    draw_line(Vector2(x - 26, base - 78 + bob), Vector2(x - 12, base - 118 + bob),
        Color(0.98, 0.72, 0.36), 15.0)
    draw_line(Vector2(x + 26, base - 78 + bob), Vector2(x + 14, base - 104 + bob),
        Color(0.98, 0.72, 0.36), 15.0)
    # foam blaster: tank, barrel, nozzle
    rr(Rect2(x - 17, base - 132 + bob, 34, 46), Color(0.36, 0.78, 0.92), 12)
    rr(Rect2(x - 9, base - 176 + bob, 18, 52), Color(0.24, 0.56, 0.78), 8)
    rr(Rect2(x - 15, base - 190 + bob, 30, 20), Color(0.99, 0.62, 0.40), 8)
    circ(Vector2(x, base - 108 + bob), 9.0, Color(0.85, 0.96, 0.99))
    if power_t > 0.0:
        ring(Vector2(x, base - 92 + bob), 58.0,
            Color(0.45, 0.85, 0.98, 0.55 + 0.3 * sin(time * 6.0)), 5.0)

func _draw_plant(px: float, idx: int) -> void:
    var wilted: bool = idx < eaten
    var stem: Color = Color(0.55, 0.44, 0.30) if wilted else Color(0.30, 0.68, 0.36)
    var sway: float = sin(time * 2.0 + float(idx) * 1.3) * 4.0
    var top: Vector2 = Vector2(px + sway, GROUND_Y - 44.0)
    if wilted:
        top = Vector2(px + 16.0, GROUND_Y - 18.0)
    draw_line(Vector2(px, GROUND_Y + 6), top, stem, 6.0)
    for i in range(3):
        var leaf_y: float = GROUND_Y - 12.0 - float(i) * 13.0
        var dir: float = -1.0 if i % 2 == 0 else 1.0
        var leaf: PackedVector2Array = PackedVector2Array([
            Vector2(px, leaf_y), Vector2(px + dir * 24.0, leaf_y - 12.0),
            Vector2(px + dir * 6.0, leaf_y + 4.0)])
        draw_colored_polygon(leaf,
            Color(0.60, 0.50, 0.32) if wilted else Color(0.42, 0.84, 0.46))
    if not wilted:
        var petal_cols: Array = [Color(0.98, 0.55, 0.68), Color(0.99, 0.78, 0.36),
            Color(0.78, 0.58, 0.98), Color(0.98, 0.62, 0.42)]
        var pc: Color = petal_cols[idx % 4]
        for i2 in range(5):
            var ang: float = TAU * float(i2) / 5.0 + time * 0.4
            circ(top + Vector2(cos(ang), sin(ang)) * 11.0, 8.5, pc)
        circ(top, 7.5, Color(0.99, 0.90, 0.52))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.42, 0.76, 0.97), Color(0.78, 0.92, 0.99))
    var shake: Vector2 = Vector2.ZERO
    if shake_t > 0.0:
        shake = Vector2(sin(time * 66.0), 0.0) * shake_t * 14.0
    # sun and drifting clouds
    var sun: Vector2 = Vector2(118, top_pad + 78.0)
    circ(sun, 58.0, Color(0.99, 0.88, 0.48, 0.35))
    circ(sun, 42.0, Color(0.99, 0.86, 0.42))
    for i in range(8):
        var ang: float = TAU * float(i) / 8.0 + time * 0.15
        draw_line(sun + Vector2(cos(ang), sin(ang)) * 50.0,
            sun + Vector2(cos(ang), sin(ang)) * 66.0,
            Color(0.99, 0.82, 0.40), 6.0)
    for i2 in range(5):
        var cx: float = fmod(float(i2) * 320.0 + time * (14.0 + float(i2) * 4.0),
            W + 260.0) - 130.0
        var cy: float = top_pad + 52.0 + float(i2 % 3) * 44.0
        var cloud_col: Color = Color(1, 1, 1, 0.92)
        circ(Vector2(cx, cy), 30.0, cloud_col)
        circ(Vector2(cx + 34, cy + 6), 24.0, cloud_col)
        circ(Vector2(cx - 34, cy + 8), 22.0, cloud_col)
        rr(Rect2(cx - 52, cy, 104, 24), cloud_col, 12)
    # distant hills and picket fence
    circ(Vector2(190, GROUND_Y + 30) + shake, 300.0, Color(0.55, 0.84, 0.52, 0.65))
    circ(Vector2(1090, GROUND_Y + 40) + shake, 330.0, Color(0.48, 0.80, 0.50, 0.65))
    for i3 in range(22):
        var fx: float = 26.0 + float(i3) * 59.0 + shake.x
        rr(Rect2(fx, GROUND_Y - 118, 26, 118), Color(0.96, 0.92, 0.84), 8)
        var tip: PackedVector2Array = PackedVector2Array([
            Vector2(fx, GROUND_Y - 112), Vector2(fx + 13, GROUND_Y - 136),
            Vector2(fx + 26, GROUND_Y - 112)])
        draw_colored_polygon(tip, Color(0.96, 0.92, 0.84))
    rr(Rect2(0, GROUND_Y - 92, W, 14), Color(0.88, 0.82, 0.70), 0)
    rr(Rect2(0, GROUND_Y - 40, W, 14), Color(0.88, 0.82, 0.70), 0)
    # soil beds with rows
    rr(Rect2(0, GROUND_Y, W, H - GROUND_Y), Color(0.46, 0.32, 0.22), 0)
    rr(Rect2(0, GROUND_Y, W, 16), Color(0.36, 0.72, 0.38), 0)
    for i4 in range(4):
        var ry: float = GROUND_Y + 34.0 + float(i4) * 22.0
        draw_line(Vector2(0, ry), Vector2(W, ry), Color(0.36, 0.24, 0.16), 7.0)
    for i5 in range(26):
        var gx: float = 30.0 + float(i5) * 50.0
        draw_line(Vector2(gx, GROUND_Y + 4), Vector2(gx - 6, GROUND_Y - 14),
            Color(0.36, 0.76, 0.40), 4.0)
        draw_line(Vector2(gx + 8, GROUND_Y + 4), Vector2(gx + 14, GROUND_Y - 12),
            Color(0.42, 0.82, 0.44), 4.0)
    for i6 in range(10):
        _draw_plant(84.0 + float(i6) * 124.0, i6)
    # danger line the pests must not cross
    var dash_x: float = 16.0
    while dash_x < W - 40.0:
        rr(Rect2(dash_x, GROUND_Y - 24, 34, 7),
            Color(0.98, 0.46, 0.40, 0.55 + 0.3 * sin(time * 4.0)), 4)
        dash_x += 58.0
    for p in pests:
        var pd: Dictionary = p
        if bool(pd["alive"]):
            _draw_pest(pd)
    for d in darts:
        var dd: Dictionary = d
        var dp: Vector2 = dd["pos"]
        var dv: Vector2 = dd["vel"]
        var dir: Vector2 = dv.normalized()
        circ(dp, 15.0, Color(0.65, 0.90, 0.98, 0.35))
        draw_line(dp - dir * 17.0, dp + dir * 13.0, Color(0.92, 0.98, 1.0), 13.0)
        circ(dp + dir * 13.0, 8.0, Color(0.45, 0.82, 0.98))
    for d2 in drops:
        var dd2: Dictionary = d2
        var dp2: Vector2 = dd2["pos"]
        circ(dp2, 30.0, Color(0.45, 0.85, 0.98, 0.30))
        var drop_pts: PackedVector2Array = PackedVector2Array([
            dp2 + Vector2(0, -26), dp2 + Vector2(16, 8), dp2 + Vector2(9, 20),
            dp2 + Vector2(-9, 20), dp2 + Vector2(-16, 8)])
        draw_colored_polygon(drop_pts, Color(0.36, 0.76, 0.98))
        circ(dp2 + Vector2(-6, 6), 5.5, Color(1, 1, 1, 0.85))
        txt("x3", dp2.x, dp2.y + 46.0, 22, Color(0.16, 0.48, 0.78), 80)
    _draw_gardener()
    for p2 in particles:
        var pd2: Dictionary = p2
        var ppos: Vector2 = pd2["pos"]
        var pcol: Color = pd2["col"]
        var a: float = 1.0 - float(pd2["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    # hearts, wave progress, power timer
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 48.0, top_pad + 36.0), 28.0,
            Color(0.97, 0.40, 0.46))
    var bar: Rect2 = Rect2(W * 0.5 - 230.0, top_pad + 18.0, 460.0, 26.0)
    rr(bar, Color(0, 0, 0, 0.38), 13)
    var cleared: float = 0.0
    if pests_total > 0:
        cleared = 1.0 - float(pests_left) / float(pests_total)
    if cleared > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * cleared, 26.0),
            Color(0.42, 0.86, 0.46), 13)
    rr_outline(bar, Color(1, 1, 1, 0.7), 13, 2)
    txt("WAVE %d - %d PESTS LEFT" % [wave, pests_left], W * 0.5,
        top_pad + 38.0, 22, Color(0.12, 0.30, 0.16), 440)
    if power_t > 0.0:
        txt("TRIPLE %.0fs" % ceil(power_t), W - 150.0, top_pad + 44.0, 30,
            Color(0.16, 0.52, 0.86), 220)
    if state == "waveclear":
        rr(Rect2(W * 0.5 - 300, H * 0.34, 600, 122),
            Color(0.14, 0.36, 0.22, 0.96), 20)
        rr_outline(Rect2(W * 0.5 - 300, H * 0.34, 600, 122),
            Color(0.62, 0.95, 0.58), 20, 4)
        txt("WAVE %d CLEARED!" % wave, W * 0.5, H * 0.34 + 58, 46,
            Color(0.86, 0.99, 0.78), 560)
        txt("The flower beds breathe again", W * 0.5, H * 0.34 + 98, 28,
            Color.WHITE, 560)
    var pill: Rect2 = Rect2(250, H - 44, W - 500, 38)
    rr(pill, Color(0.12, 0.32, 0.20, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Hold to spray foam. Do not let pests reach the red line!"
    txt(line, W * 0.5, H - 18, 23, Color.WHITE, W - 540.0)
