extends "res://scripts/game_base.gd"
## Aquarium Tank Keeper — landscape simulation-lite. Three meters
## (TEMP, FILTER, FOOD) drain at different rates. Tap HEATER, FILTER
## or FEED to raise the matching meter, but do not overdo it: every
## meter must stay inside the green zone (35-85). Fish health falls
## while any meter is outside the zone and slowly recovers when all
## three are safe. Score ticks up while the tank is balanced.
## Survive 75 seconds to win; health reaching zero loses.

const SURVIVE_TIME: float = 75.0
const ZONE_LO: float = 35.0
const ZONE_HI: float = 85.0
const CARE_AMOUNT: float = 24.0
const METER_NAMES: Array = ["TEMP", "FILTER", "FOOD"]
const BUTTON_NAMES: Array = ["HEATER", "FILTER", "FEED"]
const DRAIN_RATES: Array = [1.15, 0.78, 1.50]
const METER_COLS: Array = [ Color(0.98, 0.55, 0.30), Color(0.36, 0.78, 0.92), Color(0.55, 0.90, 0.48), ]
const FISH_COLS: Array = [ Color(0.99, 0.62, 0.28), Color(0.42, 0.72, 0.99),
    Color(0.99, 0.82, 0.32), Color(0.95, 0.48, 0.68),
    Color(0.55, 0.92, 0.72), Color(0.78, 0.58, 0.98),
    Color(0.98, 0.45, 0.40),
]

var meters: Array = [60.0, 60.0, 60.0]
var health: float = 100.0
var elapsed: float = 0.0
var score_tick: float = 0.0
var care_flash: Array = [0.0, 0.0, 0.0]
var fish: Array = []  # {pos, dir, speed, col, size, phase}
var bubbles: Array = []  # {pos, r, speed}
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Aquarium Tank Keeper", "tagline": "Keep the tank balanced and the fish happy!",
        "howto": ["TEMP, FILTER and FOOD drain at different rates.", "Tap HEATER, FILTER or FEED to raise a meter.",
            "Keep every meter in the green zone, 35 to 85.",
            "Survive 75 seconds. Health at zero loses."],
        "bg": Color(0.08, 0.30, 0.48), "accent": Color(0.45, 0.85, 0.98),
        "accent2": Color(0.99, 0.72, 0.35)}

func start_game() -> void:
    meters = [rng.randf_range(55.0, 68.0), rng.randf_range(58.0, 70.0), rng.randf_range(52.0, 66.0)]
    health = 100.0
    elapsed = 0.0
    score_tick = 0.0
    care_flash = [0.0, 0.0, 0.0]
    fish = []
    var tank: Rect2 = _tank_rect()
    for i in range(7):
        var dir: float = 1.0 if i % 2 == 0 else -1.0
        var col: Color = FISH_COLS[i]
        fish.append({ "pos": Vector2(tank.position.x + rng.randf_range(90.0, 680.0),
                tank.position.y + rng.randf_range(80.0, 330.0)),
            "dir": dir, "speed": rng.randf_range(42.0, 86.0),
            "col": col, "size": rng.randf_range(0.75, 1.25),
            "phase": rng.randf_range(0.0, TAU)})
    bubbles = []
    for i in range(26):
        bubbles.append({ "pos": Vector2(tank.position.x + rng.randf_range(30.0, 750.0),
                tank.position.y + rng.randf_range(30.0, 410.0)),
            "r": rng.randf_range(3.0, 9.0),
            "speed": rng.randf_range(26.0, 62.0)})
    state = "play"
    particles = []
    msg = "Keep all three meters inside the green zone!"
    msg_t = 3.4
    _update_hud()

func _tank_rect() -> Rect2:
    return Rect2(40.0, top_pad + 24.0, 780.0, 402.0)

func _panel_rect() -> Rect2:
    return Rect2(848.0, top_pad + 24.0, 392.0, 402.0)

func _button_rect(i: int) -> Rect2:
    var bw: float = (W - 80.0 - 40.0) / 3.0
    return Rect2(40.0 + float(i) * (bw + 20.0), H - 158.0, bw, 92.0)

func _meter_in_zone(i: int) -> bool:
    var v: float = float(meters[i])
    return v >= ZONE_LO and v <= ZONE_HI

func _update_hud() -> void:
    if ctx != null:
        var left: int = maxi(0, int(ceil(SURVIVE_TIME - elapsed)))
        ctx.set_hud("TIME %ds   HEALTH %d%%" % [left, int(round(health))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170, 170),
            rng.randf_range(-300, -70)), "t": 0.0, "col": col})

func care(i: int) -> bool:
    if state != "play" or i < 0 or i > 2:
        return false
    var before: float = float(meters[i])
    meters[i] = clampf(before + CARE_AMOUNT, 0.0, 100.0)
    care_flash[i] = 0.8
    var col: Color = METER_COLS[i]
    var rect: Rect2 = _button_rect(i)
    _burst(Vector2(rect.get_center().x, rect.position.y + 8.0), col, 14)
    if float(meters[i]) > ZONE_HI:
        _sfx("bad", 0.85)
        msg = "Too much! %s is above the green zone!" % String(METER_NAMES[i])
    elif float(meters[i]) >= ZONE_LO:
        _sfx("coin", 1.0 + float(i) * 0.08)
        msg = "%s is back in the green zone." % String(METER_NAMES[i])
    else:
        _sfx("tap", 1.1)
        msg = "%s raised - still a little low." % String(METER_NAMES[i])
    msg_t = 2.2
    _update_hud()
    return float(meters[i]) > before

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    for i in range(3):
        if float(care_flash[i]) > 0.0:
            care_flash[i] = float(care_flash[i]) - delta
    _swim(delta)
    if state == "play":
        elapsed += delta
        var ramp: float = 1.0 + elapsed / SURVIVE_TIME * 0.45
        var outside: int = 0
        for i in range(3):
            meters[i] = clampf(float(meters[i]) - float(DRAIN_RATES[i]) * ramp * delta, 0.0, 100.0)
            if not _meter_in_zone(i):
                outside += 1
        if outside == 0:
            health = clampf(health + 1.6 * delta, 0.0, 100.0)
            score_tick += delta
            if score_tick >= 1.0:
                score_tick -= 1.0
                if ctx != null:
                    ctx.add_score(10)
        else:
            health = clampf(health - 3.4 * float(outside) * delta, 0.0, 100.0)
            score_tick = 0.0
        _update_hud()
        if health <= 0.0:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE FISH ARE UNWELL - TANK FAILED")
        elif elapsed >= SURVIVE_TIME:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300 + int(round(health)) * 2)
                ctx.end_game(true, "TANK THRIVING - FISH HAPPY AND HEALTHY!")
    _update_particles(delta)
    queue_redraw()

func _swim(delta: float) -> void:
    var tank: Rect2 = _tank_rect()
    for i in range(fish.size()):
        var f: Dictionary = fish[i]
        var pos: Vector2 = f["pos"]
        var dir: float = float(f["dir"])
        pos.x += dir * float(f["speed"]) * delta
        pos.y += sin(time * 1.7 + float(f["phase"])) * 14.0 * delta
        if pos.x < tank.position.x + 58.0:
            pos.x = tank.position.x + 58.0
            dir = 1.0
        elif pos.x > tank.position.x + tank.size.x - 58.0:
            pos.x = tank.position.x + tank.size.x - 58.0
            dir = -1.0
        pos.y = clampf(pos.y, tank.position.y + 56.0, tank.position.y + tank.size.y - 92.0)
        f["pos"] = pos
        f["dir"] = dir
        fish[i] = f
    for i in range(bubbles.size()):
        var b: Dictionary = bubbles[i]
        var bpos: Vector2 = b["pos"]
        bpos.y -= float(b["speed"]) * delta
        bpos.x += sin(time * 2.4 + float(i)) * 9.0 * delta
        if bpos.y < tank.position.y + 26.0:
            bpos.y = tank.position.y + tank.size.y - 44.0
            bpos.x = tank.position.x + rng.randf_range(30.0, 750.0)
        b["pos"] = bpos
        bubbles[i] = b

func _update_particles(delta: float) -> void:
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

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(3):
            if _button_rect(i).grow(8.0).has_point(p):
                care(i)
                return

func smoke_exercise() -> Dictionary:
    var lowest: int = 0
    for i in range(3):
        if float(meters[i]) < float(meters[lowest]):
            lowest = i
    var before: float = float(meters[lowest])
    var ok_care: bool = care(lowest)
    return {"ok": ok_care and float(meters[lowest]) > before, "meter": lowest, "value": float(meters[lowest])}

func _draw_fish(f: Dictionary) -> void:
    var pos: Vector2 = f["pos"]
    var dir: float = float(f["dir"])
    var size: float = float(f["size"])
    var col: Color = f["col"]
    var wag: float = sin(time * 7.0 + float(f["phase"])) * 7.0 * size
    var tail: PackedVector2Array = PackedVector2Array([ pos + Vector2(-30.0 * dir * size, 0),
        pos + Vector2(-56.0 * dir * size, (-22.0 + wag) * size),
        pos + Vector2(-56.0 * dir * size, (22.0 + wag) * size)])
    draw_colored_polygon(tail, Color(col.r * 0.78, col.g * 0.78, col.b * 0.85))
    var body: PackedVector2Array = PackedVector2Array()
    for k in range(18):
        var ang: float = float(k) * TAU / 18.0
        body.append(pos + Vector2(cos(ang) * 40.0 * size, sin(ang) * 23.0 * size))
    draw_colored_polygon(body, col)
    var fin: PackedVector2Array = PackedVector2Array([ pos + Vector2(-6.0 * size, -20.0 * size),
        pos + Vector2(14.0 * size, -34.0 * size),
        pos + Vector2(20.0 * size, -14.0 * size)])
    draw_colored_polygon(fin, Color(col.r * 0.82, col.g * 0.82, col.b * 0.88))
    draw_arc(pos + Vector2(12.0 * dir * size, 0), 15.0 * size, -1.15, 1.15, 18, Color(1, 1, 1, 0.55), 4.0 * size, true)
    circ(pos + Vector2(24.0 * dir * size, -6.0 * size), 5.5 * size, Color(0.10, 0.16, 0.26))
    circ(pos + Vector2(26.0 * dir * size, -8.0 * size), 2.0 * size, Color.WHITE)
    circ(pos + Vector2(16.0 * dir * size, 7.0 * size), 6.0 * size, Color(0.99, 0.66, 0.66, 0.55))
    if health < 35.0:
        txt("!", pos.x, pos.y - 40.0 * size, 30, Color(0.98, 0.42, 0.36), 40)

func _draw_tank() -> void:
    var tank: Rect2 = _tank_rect()
    rr(Rect2(tank.position.x, tank.position.y + 8, tank.size.x, tank.size.y), Color(0, 0, 0, 0.30), 22)
    rr(tank, Color(0.16, 0.55, 0.78), 22)
    rr(Rect2(tank.position.x + 8, tank.position.y + 8, tank.size.x - 16,
        tank.size.y * 0.45), Color(0.30, 0.72, 0.92, 0.75), 18)
    # light rays
    for k in range(4):
        var rx: float = tank.position.x + 110.0 + float(k) * 185.0
        var ray: PackedVector2Array = PackedVector2Array([ Vector2(rx, tank.position.y + 12),
            Vector2(rx + 54, tank.position.y + 12),
            Vector2(rx + 118, tank.position.y + tank.size.y - 60),
            Vector2(rx + 30, tank.position.y + tank.size.y - 60)])
        draw_colored_polygon(ray, Color(1, 1, 1, 0.07))
    # gravel bed
    rr(Rect2(tank.position.x + 10, tank.position.y + tank.size.y - 52,
        tank.size.x - 20, 42), Color(0.92, 0.80, 0.58), 16)
    for k in range(30):
        var gx: float = tank.position.x + 34.0 + float(k) * 25.0
        var gy: float = tank.position.y + tank.size.y - 20.0 - float(k % 3) * 9.0
        circ(Vector2(gx, gy), 6.0, Color(0.78, 0.64, 0.44))
    # castle ornament
    var cx: float = tank.position.x + 640.0
    var base_y: float = tank.position.y + tank.size.y - 48.0
    rr(Rect2(cx - 58, base_y - 74, 116, 74), Color(0.86, 0.62, 0.78), 8)
    rr(Rect2(cx - 76, base_y - 112, 44, 112), Color(0.92, 0.70, 0.84), 8)
    rr(Rect2(cx + 32, base_y - 112, 44, 112), Color(0.92, 0.70, 0.84), 8)
    for k in range(3):
        rr(Rect2(cx - 74 + float(k) * 15.0, base_y - 128, 11, 18), Color(0.92, 0.70, 0.84), 3)
        rr(Rect2(cx + 34 + float(k) * 15.0, base_y - 128, 11, 18), Color(0.92, 0.70, 0.84), 3)
    rr(Rect2(cx - 19, base_y - 48, 38, 48), Color(0.42, 0.28, 0.46), 16)
    circ(Vector2(cx - 54, base_y - 88), 9, Color(0.42, 0.28, 0.46))
    circ(Vector2(cx + 54, base_y - 88), 9, Color(0.42, 0.28, 0.46))
    # seaweed
    for k in range(6):
        var wx: float = tank.position.x + 52.0 + float(k) * 46.0
        if k > 2:
            wx += 330.0
        var sway: float = sin(time * 1.9 + float(k) * 1.4) * 10.0
        for seg in range(4):
            var sy: float = base_y - float(seg) * 30.0
            draw_line(Vector2(wx + sway * float(seg) * 0.25, sy), Vector2(wx + sway * float(seg + 1) * 0.25, sy - 30.0),
                Color(0.24, 0.72, 0.42), 11.0)
        circ(Vector2(wx + sway, base_y - 124.0), 9, Color(0.36, 0.86, 0.50))
    # filter tube (right) and heater (left)
    var filt_col: Color = Color(0.45, 0.92, 0.98) if _meter_in_zone(1) else Color(0.98, 0.50, 0.42)
    rr(Rect2(tank.position.x + tank.size.x - 44, tank.position.y + 18, 26, 150), Color(0.20, 0.34, 0.48), 10)
    rr(Rect2(tank.position.x + tank.size.x - 38, tank.position.y + 30, 14, 96), filt_col, 7)
    var heat_col: Color = Color(0.99, 0.62, 0.30) if float(care_flash[0]) > 0.0 else Color(0.55, 0.42, 0.40)
    rr(Rect2(tank.position.x + 20, tank.position.y + 18, 20, 132), Color(0.24, 0.30, 0.40), 9)
    rr(Rect2(tank.position.x + 25, tank.position.y + 60, 10, 76), heat_col, 5)
    if float(care_flash[2]) > 0.0:
        for k in range(14):
            var fx: float = tank.position.x + 120.0 + float(k) * 42.0
            var fy: float = tank.position.y + 44.0 + float((k * 37) % 70) + sin(time * 5.0 + float(k)) * 4.0
            circ(Vector2(fx, fy), 5.0, Color(0.72, 0.52, 0.30))
    for b in bubbles:
        var bd: Dictionary = b
        var bpos: Vector2 = bd["pos"]
        ring(bpos, float(bd["r"]), Color(1, 1, 1, 0.55), 2.0)
        circ(bpos + Vector2(-2, -2), 1.8, Color(1, 1, 1, 0.8))
    for f in fish:
        var fd: Dictionary = f
        _draw_fish(fd)
    rr_outline(tank, Color(0.75, 0.92, 0.99), 22, 6)
    # health + time strip over the tank top
    var strip: Rect2 = Rect2(tank.position.x + 18, tank.position.y + 14, tank.size.x - 36, 34)
    rr(strip, Color(0.05, 0.20, 0.34, 0.82), 12)
    txt_left("HEALTH", strip.position.x + 16, strip.position.y + 25, 24, Color.WHITE)
    var hbar: Rect2 = Rect2(strip.position.x + 132, strip.position.y + 7, 300, 20)
    rr(hbar, Color(0, 0, 0, 0.45), 9)
    var hcol: Color = Color(0.50, 0.95, 0.55)
    if health < 35.0:
        hcol = Color(0.97, 0.42, 0.36)
    elif health < 65.0:
        hcol = Color(0.98, 0.78, 0.32)
    if health > 0.5:
        rr(Rect2(hbar.position.x, hbar.position.y, hbar.size.x * health / 100.0, hbar.size.y), hcol, 9)
    var left: int = maxi(0, int(ceil(SURVIVE_TIME - elapsed)))
    txt("SURVIVE  %ds" % left, strip.position.x + strip.size.x - 118,
        strip.position.y + 25, 26, Color(0.80, 0.96, 0.99), 230)

func _draw_panel() -> void:
    var panel: Rect2 = _panel_rect()
    rr(Rect2(panel.position.x, panel.position.y + 8, panel.size.x, panel.size.y), Color(0, 0, 0, 0.30), 22)
    rr(panel, Color(0.94, 0.97, 0.99), 22)
    rr_outline(panel, Color(0.55, 0.80, 0.92), 22, 4)
    txt("TANK METERS", panel.get_center().x, panel.position.y + 46, 34, Color(0.10, 0.34, 0.52), panel.size.x - 30.0)
    txt("Green zone: 35 - 85", panel.get_center().x, panel.position.y + 82,
        25, Color(0.30, 0.52, 0.66), panel.size.x - 30.0)
    for i in range(3):
        var y: float = panel.position.y + 112.0 + float(i) * 96.0
        var col: Color = METER_COLS[i]
        var v: float = float(meters[i])
        var ok: bool = _meter_in_zone(i)
        txt_left(String(METER_NAMES[i]), panel.position.x + 28, y + 8, 30, Color(0.12, 0.32, 0.48))
        var status: String = "OK"
        var scol: Color = Color(0.24, 0.72, 0.36)
        if v < ZONE_LO:
            status = "LOW!"
            scol = Color(0.92, 0.40, 0.32)
        elif v > ZONE_HI:
            status = "HIGH!"
            scol = Color(0.92, 0.40, 0.32)
        if not ok and int(time * 3.0) % 2 == 0:
            scol = Color(0.98, 0.62, 0.24)
        txt("%d  %s" % [int(round(v)), status], panel.position.x + panel.size.x - 92, y + 8, 28, scol, 170)
        var bar: Rect2 = Rect2(panel.position.x + 28, y + 20, panel.size.x - 56, 34)
        rr(bar, Color(0.84, 0.90, 0.94), 12)
        var zone_x: float = bar.position.x + bar.size.x * ZONE_LO / 100.0
        var zone_w: float = bar.size.x * (ZONE_HI - ZONE_LO) / 100.0
        rr(Rect2(zone_x, bar.position.y, zone_w, bar.size.y), Color(0.62, 0.94, 0.66), 8)
        if v > 0.5:
            rr(Rect2(bar.position.x, bar.position.y, bar.size.x * v / 100.0, bar.size.y),
                Color(col.r, col.g, col.b, 0.88), 12)
        var needle_x: float = bar.position.x + bar.size.x * v / 100.0
        draw_line(Vector2(needle_x, bar.position.y - 5), Vector2(needle_x, bar.position.y + bar.size.y + 5),
            Color(0.10, 0.24, 0.38), 5.0)
        rr_outline(bar, Color(0.45, 0.62, 0.74), 12, 3)
    txt("Score ticks while all are green.", panel.get_center().x,
        panel.position.y + panel.size.y - 22, 24, Color(0.30, 0.52, 0.66),
        panel.size.x - 24.0)

func _draw_button_icon(i: int, center: Vector2) -> void:
    if i == 0:
        # thermometer
        rr(Rect2(center.x - 9, center.y - 34, 18, 52), Color(1, 1, 1, 0.92), 9)
        rr(Rect2(center.x - 5, center.y - 14, 10, 32), Color(0.94, 0.36, 0.30), 5)
        circ(center + Vector2(0, 26), 15, Color(0.94, 0.36, 0.30))
        circ(center + Vector2(-5, 21), 4, Color(1, 1, 1, 0.8))
    elif i == 1:
        # filter waves
        for k in range(3):
            var wy: float = center.y - 22.0 + float(k) * 22.0
            draw_arc(Vector2(center.x - 20, wy), 15.0, PI * 0.05, PI * 0.95, 16, Color.WHITE, 7.0, true)
            draw_arc(Vector2(center.x + 20, wy), 15.0, PI * 1.05, PI * 1.95, 16, Color.WHITE, 7.0, true)
    else:
        # food flakes jar
        rr(Rect2(center.x - 24, center.y - 18, 48, 52), Color(1, 1, 1, 0.92), 9)
        rr(Rect2(center.x - 27, center.y - 32, 54, 16), Color(0.55, 0.36, 0.20), 6)
        for k in range(7):
            var fx: float = center.x - 15.0 + float(k % 3) * 15.0
            var fy: float = center.y - 2.0 + float(k / 3) * 15.0
            circ(Vector2(fx, fy), 5.0, Color(0.72, 0.52, 0.30))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.55, 0.78), Color(0.08, 0.32, 0.54))
    for k in range(10):
        var bx: float = 70.0 + float(k) * 128.0
        var by: float = top_pad + 60.0 + float((k * 53) % 430) + sin(time * 1.3 + float(k) * 2.1) * 8.0
        ring(Vector2(bx, by), 13.0 + float(k % 3) * 6.0, Color(1, 1, 1, 0.16), 3.0)
    _draw_tank()
    _draw_panel()
    for i in range(3):
        var rect: Rect2 = _button_rect(i)
        var col: Color = METER_COLS[i]
        var urgent: bool = not _meter_in_zone(i)
        var body: Color = col
        if urgent and int(time * 4.0) % 2 == 0:
            body = Color(0.97, 0.46, 0.38)
        if float(care_flash[i]) > 0.0:
            body = Color(minf(body.r + 0.18, 1.0), minf(body.g + 0.18, 1.0), minf(body.b + 0.18, 1.0))
        rr(Rect2(rect.position.x, rect.position.y + 6, rect.size.x, rect.size.y), Color(0, 0, 0, 0.30), 20)
        rr(rect, body, 20)
        rr_outline(rect, Color(1, 1, 1, 0.9), 20, 4)
        _draw_button_icon(i, Vector2(rect.position.x + 62, rect.get_center().y))
        txt(String(BUTTON_NAMES[i]), rect.get_center().x + 34,
            rect.get_center().y - 4, 40, Color.WHITE, rect.size.x - 130.0)
        txt("+%d %s" % [int(CARE_AMOUNT), String(METER_NAMES[i])],
            rect.get_center().x + 34, rect.get_center().y + 34, 25,
            Color(1, 1, 1, 0.92), rect.size.x - 130.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(40, H - 56, W - 80, 46)
    rr(pill, Color(0.05, 0.24, 0.40, 0.95), 13)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap HEATER, FILTER or FEED before a meter leaves the green zone."
    txt(line, W * 0.5, H - 25, 26, Color.WHITE, W - 120.0)
