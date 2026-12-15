extends "res://scripts/game_base.gd"
## Soup Seasoning Sense — meter puzzle. Each soup has a tasty zone
## somewhere on the 0-100 flavour meter. Four spice jars add the
## exact amounts printed on them (the amounts reshuffle a little
## after every shake, so keep reading the labels). Land the needle
## inside the green zone and tap SERVE. Serving outside the zone,
## or shaking past 100, is a strike and the pot is dumped.
## Serve 6 tasty soups to win; 3 strikes loses.

const QUOTA: int = 6
const MAX_STRIKES: int = 3
const SPICE_NAMES: Array = ["SALT", "PEPPER", "PAPRIKA", "CHILLI"]
const SPICE_BASE: Array = [4, 7, 11, 16]
const SPICE_COLS: Array = [Color(0.97, 0.96, 0.92), Color(0.30, 0.28, 0.30), Color(0.88, 0.42, 0.24), Color(0.85, 0.22, 0.20)]

var soups_done: int = 0
var strikes: int = 0
var meter: int = 0
var zone_lo: int = 55
var zone_hi: int = 70
var amounts: Array = [4, 7, 11, 16]
var shake_t: float = 0.0
var shake_jar: int = -1
var serve_flash_t: float = 0.0
var serve_good: bool = true
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Soup Seasoning Sense", "tagline": "Land the needle in the tasty zone!", "howto": ["Spice jars add the amount printed on them.", "Amounts reshuffle a little after each shake.", "Tap SERVE with the needle in the green zone.", "Serve 6 soups to win. 3 strikes loses."], "bg": Color(0.26, 0.18, 0.14), "accent": Color(0.96, 0.62, 0.28), "accent2": Color(0.85, 0.32, 0.26)}

func start_game() -> void:
    soups_done = 0
    strikes = 0
    state = "play"
    particles = []
    _new_soup()
    msg = "Soup 1: season into the green zone, then SERVE!"
    msg_t = 3.6
    _update_hud()

func _new_soup() -> void:
    meter = 0
    var width: int = maxi(11, 17 - soups_done)
    var center: int = rng.randi_range(34, 86)
    zone_lo = clampi(center - width / 2, 8, 96 - width)
    zone_hi = zone_lo + width
    _roll_amounts()

func _roll_amounts() -> void:
    amounts = []
    for i in range(4):
        amounts.append(int(SPICE_BASE[i]) + rng.randi_range(0, 2))

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SOUPS %d/%d   STRIKES %d/%d" % [soups_done, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-160.0, 160.0), rng.randf_range(-300.0, -60.0)), "t": 0.0, "col": col})

func _jar_rect(i: int) -> Rect2:
    return Rect2(36.0 + float(i) * 168.0, 856.0, 152.0, 150.0)

func _serve_btn() -> Rect2:
    return Rect2(190.0, 1030.0, 340.0, 94.0)

func _in_zone() -> bool:
    return meter >= zone_lo and meter <= zone_hi

func _strike(why: String) -> void:
    strikes += 1
    serve_flash_t = 0.6
    serve_good = false
    _sfx("bad", 0.9)
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "SOUP DUMPED - %d SERVED TASTY" % soups_done)
    else:
        msg = why + " Strike %d/%d - fresh pot!" % [strikes, MAX_STRIKES]
        msg_t = 3.0
        _new_soup()

func add_spice(i: int) -> bool:
    if state != "play" or i < 0 or i > 3:
        return false
    var add: int = int(amounts[i])
    meter += add
    shake_t = 0.45
    shake_jar = i
    var col: Color = SPICE_COLS[i]
    _sfx("pop", 0.95 + float(i) * 0.12)
    _burst(Vector2(W * 0.5, 420.0), col, 16)
    _burst(Vector2(W * 0.5, 420.0), Color(1, 1, 1, 0.8), 8)
    if meter > 100:
        _burst(Vector2(W * 0.5, 460.0), Color(0.85, 0.30, 0.24), 24)
        _strike("OVERSEASONED at %d!" % meter)
        return false
    _roll_amounts()
    if _in_zone():
        msg = "In the tasty zone at %d - SERVE it!" % meter
        msg_t = 2.4
        _sfx("good", 1.1)
    elif meter > zone_hi:
        msg = "Past the zone at %d... serve and risk it?" % meter
        msg_t = 2.4
    else:
        msg = "+%d %s. Meter at %d, zone %d-%d." % [add, str(SPICE_NAMES[i]), meter, zone_lo, zone_hi]
        msg_t = 2.2
    return true

func serve() -> bool:
    if state != "play":
        return false
    if _in_zone():
        soups_done += 1
        serve_flash_t = 0.6
        serve_good = true
        var center: float = float(zone_lo + zone_hi) * 0.5
        var off: float = absf(float(meter) - center)
        var gained: int = 150 + maxi(0, 100 - int(off) * 12)
        _sfx("coin", 1.15)
        _burst(Vector2(W * 0.5, 440.0), Color(0.99, 0.85, 0.45), 26)
        if ctx != null:
            ctx.add_score(gained)
        _update_hud()
        if soups_done >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "SOUP MASTER - 6 TASTY SOUPS!")
            return true
        msg = "Delicious! +%d. Soup %d/%d done." % [gained, soups_done, QUOTA]
        msg_t = 2.6
        _new_soup()
        return true
    var why: String = "Too bland at %d!" % meter if meter < zone_lo else "Too strong at %d!" % meter
    _strike(why)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if serve_flash_t > 0.0:
        serve_flash_t -= delta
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
        if _serve_btn().grow(8.0).has_point(p):
            serve()
            return
        for i in range(4):
            if _jar_rect(i).grow(6.0).has_point(p):
                add_spice(i)
                return

func smoke_exercise() -> Dictionary:
    meter = zone_lo
    var before: int = soups_done
    var served: bool = serve()
    var after_serve: int = soups_done
    var meter_before: int = meter
    var added: bool = add_spice(0)
    return {"ok": served and after_serve == before + 1 and added and meter > meter_before, "soups": after_serve, "meter": meter, "strikes": strikes}

func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
    var pts: PackedVector2Array = PackedVector2Array()
    for k in range(44):
        var ang: float = float(k) * TAU / 44.0
        pts.append(c + Vector2(cos(ang) * rx, sin(ang) * ry))
    draw_colored_polygon(pts, col)

func _soup_color() -> Color:
    var bland: Color = Color(0.92, 0.82, 0.62)
    var tasty: Color = Color(0.94, 0.58, 0.26)
    var fiery: Color = Color(0.82, 0.26, 0.18)
    var t: float = clampf(float(meter) / 100.0, 0.0, 1.0)
    if t < 0.6:
        return bland.lerp(tasty, t / 0.6)
    return tasty.lerp(fiery, (t - 0.6) / 0.4)

func _draw_pot() -> void:
    var c: Vector2 = Vector2(W * 0.5, 478.0)
    for k in range(3):
        var sx: float = c.x - 110.0 + float(k) * 110.0
        var sway: float = sin(time * 2.6 + float(k) * 2.1) * 16.0
        for j in range(4):
            var sy: float = 392.0 - float(j) * 34.0 - fmod(time * 30.0 + float(k) * 22.0, 34.0)
            var alpha: float = 0.34 - float(j) * 0.07
            circ(Vector2(sx + sway * float(j) * 0.4, sy), 17.0 + float(j) * 5.0, Color(1, 1, 1, alpha))
    _ellipse(c + Vector2(0, 168.0), 236.0, 34.0, Color(0, 0, 0, 0.35))
    rr(Rect2(c.x - 268.0, c.y + 6.0, 52.0, 34.0), Color(0.30, 0.30, 0.34), 14)
    rr(Rect2(c.x + 216.0, c.y + 6.0, 52.0, 34.0), Color(0.30, 0.30, 0.34), 14)
    var body: PackedVector2Array = PackedVector2Array([c + Vector2(-226.0, -34.0), c + Vector2(226.0, -34.0), c + Vector2(196.0, 148.0), c + Vector2(-196.0, 148.0)])
    draw_colored_polygon(body, Color(0.38, 0.40, 0.46))
    var shade: PackedVector2Array = PackedVector2Array([c + Vector2(60.0, -34.0), c + Vector2(226.0, -34.0), c + Vector2(196.0, 148.0), c + Vector2(40.0, 148.0)])
    draw_colored_polygon(shade, Color(0.30, 0.32, 0.38))
    _ellipse(c + Vector2(0, 148.0), 196.0, 30.0, Color(0.28, 0.30, 0.36))
    _ellipse(c + Vector2(0, -34.0), 226.0, 52.0, Color(0.55, 0.57, 0.63))
    _ellipse(c + Vector2(0, -34.0), 206.0, 44.0, _soup_color())
    var soup_col: Color = _soup_color()
    _ellipse(c + Vector2(-56.0, -44.0), 96.0, 20.0, Color(soup_col.r * 1.12, soup_col.g * 1.12, soup_col.b * 1.12, 0.85))
    for k in range(9):
        var ang: float = float(k) * 2.4 + time * 0.35
        var bx: float = c.x + cos(ang) * (60.0 + float(k % 3) * 52.0)
        var by: float = c.y - 34.0 + sin(ang) * 24.0
        var br: float = 7.0 + sin(time * 5.0 + float(k) * 1.9) * 3.0
        circ(Vector2(bx, by), br, Color(1, 1, 1, 0.35))
        circ(Vector2(bx - 3.0, by - 3.0), br * 0.4, Color(1, 1, 1, 0.55))
    for k in range(6):
        var ang2: float = float(k) * 1.13 + 0.6
        var vx: float = c.x + cos(ang2) * 128.0
        var vy: float = c.y - 34.0 + sin(ang2) * 28.0
        circ(Vector2(vx, vy), 13.0, Color(0.95, 0.52, 0.28))
        circ(Vector2(vx + 22.0, vy + 6.0), 10.0, Color(0.52, 0.82, 0.42))
    draw_line(c + Vector2(120.0, -52.0), c + Vector2(216.0, -168.0), Color(0.62, 0.44, 0.28), 16.0)
    _ellipse(c + Vector2(112.0, -46.0), 40.0, 17.0, Color(0.72, 0.54, 0.36))
    _ellipse(c + Vector2(112.0, -50.0), 32.0, 12.0, soup_col)
    txt("SOUP POT", c.x, c.y + 96.0, 30, Color(0.85, 0.87, 0.92), 260.0)
    for k in range(5):
        var fx: float = c.x - 120.0 + float(k) * 60.0
        var fh: float = 30.0 + sin(time * 12.0 + float(k) * 1.8) * 9.0
        var flame: PackedVector2Array = PackedVector2Array([Vector2(fx - 17.0, c.y + 186.0), Vector2(fx, c.y + 186.0 - fh), Vector2(fx + 17.0, c.y + 186.0)])
        draw_colored_polygon(flame, Color(0.98, 0.58, 0.22, 0.80))
        var inner: PackedVector2Array = PackedVector2Array([Vector2(fx - 8.0, c.y + 186.0), Vector2(fx, c.y + 186.0 - fh * 0.55), Vector2(fx + 8.0, c.y + 186.0)])
        draw_colored_polygon(inner, Color(0.99, 0.85, 0.40, 0.90))

func _draw_meter() -> void:
    var bar: Rect2 = Rect2(60.0, 724.0, W - 120.0, 52.0)
    txt("FLAVOUR METER - TASTY ZONE %d-%d" % [zone_lo, zone_hi], W * 0.5, 712.0, 29, Color(0.99, 0.90, 0.76), W - 60.0)
    rr(Rect2(bar.position.x, bar.position.y + 7.0, bar.size.x, bar.size.y), Color(0, 0, 0, 0.35), 16)
    rr(bar, Color(0.72, 0.32, 0.28), 16)
    var zx: float = bar.position.x + bar.size.x * float(zone_lo) / 100.0
    var zw: float = bar.size.x * float(zone_hi - zone_lo) / 100.0
    rr(Rect2(zx - 20.0, bar.position.y, zw + 40.0, bar.size.y), Color(0.95, 0.78, 0.32), 14)
    rr(Rect2(zx, bar.position.y, zw, bar.size.y), Color(0.38, 0.85, 0.42), 12)
    var fill_w: float = bar.size.x * clampf(float(meter) / 100.0, 0.0, 1.0)
    if fill_w > 4.0:
        rr(Rect2(bar.position.x, bar.position.y + 12.0, fill_w, bar.size.y - 24.0), Color(1, 1, 1, 0.38), 10)
    rr_outline(bar, Color(0.16, 0.11, 0.09), 16, 4)
    for k in range(11):
        var tx: float = bar.position.x + bar.size.x * float(k) / 10.0
        draw_line(Vector2(tx, bar.position.y + bar.size.y), Vector2(tx, bar.position.y + bar.size.y + 12.0), Color(0.99, 0.90, 0.76), 4.0)
        if k % 2 == 0:
            txt(str(k * 10), tx, bar.position.y + bar.size.y + 40.0, 23, Color(0.99, 0.90, 0.76), 56.0)
    var mx: float = bar.position.x + bar.size.x * clampf(float(meter) / 100.0, 0.0, 1.0)
    var ncol: Color = Color(0.45, 1.0, 0.50) if _in_zone() else Color.WHITE
    draw_line(Vector2(mx, bar.position.y - 20.0), Vector2(mx, bar.position.y + bar.size.y + 16.0), ncol, 9.0)
    var tri: PackedVector2Array = PackedVector2Array([Vector2(mx - 17.0, bar.position.y - 38.0), Vector2(mx + 17.0, bar.position.y - 38.0), Vector2(mx, bar.position.y - 16.0)])
    draw_colored_polygon(tri, ncol)
    circ(Vector2(mx, bar.get_center().y), 21.0, ncol)
    txt(str(meter), mx, bar.get_center().y + 10.0, 27, Color(0.20, 0.14, 0.10), 60.0)
    if _in_zone():
        var pulse: float = 0.65 + sin(time * 8.0) * 0.35
        rr_outline(bar.grow(9.0), Color(0.45, 1.0, 0.50, pulse), 20, 7)
    if serve_flash_t > 0.0:
        var fcol: Color = Color(0.45, 1.0, 0.50, serve_flash_t) if serve_good else Color(1.0, 0.35, 0.30, serve_flash_t)
        rr_outline(bar.grow(16.0), fcol, 24, 8)

func _draw_jar(i: int) -> void:
    var rect: Rect2 = _jar_rect(i)
    var shake: float = 0.0
    if i == shake_jar and shake_t > 0.0:
        shake = sin(time * 46.0) * 6.0
    var c: Vector2 = rect.get_center() + Vector2(shake, 0)
    rr(Rect2(rect.position.x + shake, rect.position.y + 7.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
    rr(Rect2(rect.position.x + shake, rect.position.y, rect.size.x, rect.size.y), Color(0.97, 0.94, 0.86), 20)
    rr_outline(Rect2(rect.position.x + shake, rect.position.y, rect.size.x, rect.size.y), Color(0.35, 0.26, 0.20), 20, 4)
    var jar: Rect2 = Rect2(c.x - 42.0, rect.position.y + 30.0, 84.0, 76.0)
    rr(jar, Color(0.88, 0.92, 0.94, 0.75), 14)
    var col: Color = SPICE_COLS[i]
    var fill_h: float = 34.0 + float(i) * 7.0
    rr(Rect2(jar.position.x + 6.0, jar.position.y + jar.size.y - fill_h, jar.size.x - 12.0, fill_h - 6.0), col, 10)
    rr(Rect2(c.x - 34.0, rect.position.y + 12.0, 68.0, 24.0), Color(0.55, 0.38, 0.24), 8)
    for k in range(4):
        var hx: float = c.x - 24.0 + float(k) * 16.0
        circ(Vector2(hx, rect.position.y + 24.0), 4.0, Color(0.30, 0.20, 0.12))
    draw_line(Vector2(jar.position.x + 14.0, jar.position.y + 10.0), Vector2(jar.position.x + 14.0, jar.position.y + 58.0), Color(1, 1, 1, 0.65), 7.0)
    txt(str(SPICE_NAMES[i]), c.x, rect.position.y + rect.size.y - 34.0, 25, Color(0.25, 0.20, 0.16), 146.0)
    var badge: Vector2 = Vector2(rect.position.x + rect.size.x - 30.0 + shake, rect.position.y + 30.0)
    circ(badge, 29.0, Color(0.96, 0.62, 0.28))
    ring(badge, 29.0, Color(0.55, 0.32, 0.14), 4.0)
    txt("+" + str(int(amounts[i])), badge.x, badge.y + 11.0, 29, Color.WHITE, 56.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.44, 0.30, 0.22), Color(0.25, 0.17, 0.13))
    for k in range(6):
        var lx: float = 30.0 + float(k) * 132.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, H), Color(0, 0, 0, 0.14), 5.0)
    txt("SEASON INTO THE GREEN ZONE", W * 0.5, top_pad + 52.0, 34, Color(0.99, 0.90, 0.76), W - 60.0)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 2.5) * 76.0
        var done: bool = k < soups_done
        var bc: Vector2 = Vector2(px, top_pad + 102.0)
        var bowl: PackedVector2Array = PackedVector2Array([bc + Vector2(-30.0, -10.0), bc + Vector2(30.0, -10.0), bc + Vector2(18.0, 18.0), bc + Vector2(-18.0, 18.0)])
        draw_colored_polygon(bowl, Color(0.72, 0.36, 0.34) if done else Color(1, 1, 1, 0.25))
        _ellipse(bc + Vector2(0, -10.0), 30.0, 9.0, Color(0.94, 0.58, 0.26) if done else Color(1, 1, 1, 0.20))
    _draw_pot()
    _draw_meter()
    for i in range(4):
        _draw_jar(i)
    var btn: Rect2 = _serve_btn()
    var ready: bool = _in_zone() and state == "play"
    var bcol: Color = Color(0.38, 0.85, 0.42) if ready else Color(0.92, 0.55, 0.28)
    if ready:
        var pulse: float = 0.55 + sin(time * 7.0) * 0.30
        rr(btn.grow(7.0), Color(0.55, 0.98, 0.60, pulse), 26)
    rr(Rect2(btn.position.x, btn.position.y + 8.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.40), 24)
    rr(btn, bcol, 24)
    rr_outline(btn, Color.WHITE, 24, 5)
    txt("SERVE!", btn.get_center().x, btn.get_center().y + 16.0, 48, Color.WHITE, 320.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.15, 0.10, 0.08, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Read the jar labels, land in the green, SERVE."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)
