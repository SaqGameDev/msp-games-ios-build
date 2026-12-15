extends "res://scripts/game_base.gd"
## Viking Voyage Row - landscape navigation arcade.
## Steer the longship up and down (tap or drag), dodge the
## icebergs, and ride the glowing currents for speed and
## score. Three voyages, each faster and denser than the last.

var voyages: Array = []
var voyage_idx: int = 0
var ship_y: float = 380.0
var target_y: float = 380.0
var hull: int = 3
var distance: float = 0.0
var bergs: Array = []
var spawn_t: float = 0.0
var invuln_t: float = 0.0
var current_tick: float = 0.0
var milestone: int = 0
var state: String = "play"
var transition_t: float = -1.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Viking Voyage Row", "tagline": "Row the currents, dodge the ice!", "howto": ["Tap or drag up and down to steer the longship.", "Glowing current bands boost speed and score.", "Icebergs cost hull - you have 3 planks of hull.", "Reach the shore on all 3 voyages to win!"], "bg": Color(0.07, 0.22, 0.38), "accent": Color(0.55, 0.90, 1.0), "accent2": Color(0.98, 0.72, 0.32)}

func voyage_data() -> Array:
    return [
        {"name": "Fjord Crossing", "goal": 450, "rate": 30.0, "berg_speed": 250.0, "spawn": 1.20},
        {"name": "Ice Sea Run", "goal": 600, "rate": 36.0, "berg_speed": 310.0, "spawn": 0.98},
        {"name": "Storm Shore Dash", "goal": 780, "rate": 42.0, "berg_speed": 370.0, "spawn": 0.80}
    ]

func circles_collide(a: Vector2, ra: float, b: Vector2, rb: float) -> bool:
    return a.distance_to(b) < ra + rb

func in_current(y: float, center: float, half_height: float) -> bool:
    return absf(y - center) <= half_height

func boost_for(riding: bool) -> float:
    return 1.55 if riding else 1.0

func current_centers(voyage: int, t: float) -> Array:
    var base_a: float = 300.0 + float(voyage) * 26.0
    var base_b: float = 520.0 - float(voyage) * 20.0
    return [base_a + sin(t * 0.55) * 42.0, base_b + cos(t * 0.45) * 42.0]

func riding_current(y: float, voyage: int, t: float) -> bool:
    var centers: Array = current_centers(voyage, t)
    for c in centers:
        if in_current(y, float(c), 44.0):
            return true
    return false

func progress_pct(dist: float, goal: int) -> float:
    if goal <= 0:
        return 1.0
    return clampf(dist / float(goal), 0.0, 1.0)

func start_game() -> void:
    voyages = voyage_data()
    voyage_idx = 0
    hull = 3
    particles = []
    state = "play"
    transition_t = -1.0
    shake_t = 0.0
    _start_voyage()
    msg = "Voyage 1: Fjord Crossing. Ride the glowing currents!"
    msg_t = 3.6
    _update_hud()

func _voyage() -> Dictionary:
    if voyages.is_empty():
        return {"name": "", "goal": 450, "rate": 30.0, "berg_speed": 250.0, "spawn": 1.2}
    var d: Dictionary = voyages[voyage_idx]
    return d

func _sea_top() -> float:
    return top_pad + 112.0

func _sea_bottom() -> float:
    return H - 132.0

func _start_voyage() -> void:
    ship_y = ( _sea_top() + _sea_bottom() ) * 0.5
    target_y = ship_y
    distance = 0.0
    bergs = []
    spawn_t = 0.9
    invuln_t = 0.0
    current_tick = 0.0
    milestone = 0
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        var d: Dictionary = _voyage()
        ctx.set_hud("VOYAGE %d/3   %d / %d m   HULL %d" % [voyage_idx + 1, int(distance), int(d["goal"]), hull])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-260.0, -40.0)), "t": 0.0, "col": col})

func _ship_pos() -> Vector2:
    return Vector2(230.0, ship_y)

func _spawn_berg() -> void:
    var lane_y: float = rng.randf_range(_sea_top() + 44.0, _sea_bottom() - 44.0)
    var radius: float = rng.randf_range(34.0, 58.0)
    bergs.append({"pos": Vector2(W + 80.0, lane_y), "r": radius, "rot": rng.randf_range(0.0, TAU), "drift": rng.randf_range(-16.0, 16.0)})

func _hit_berg(berg_pos: Vector2) -> void:
    hull -= 1
    invuln_t = 1.3
    shake_t = 0.45
    _sfx("hurt", 0.85)
    _sfx("hit", 0.8)
    _burst(berg_pos, Color(0.75, 0.92, 1.0), 26)
    if hull <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "THE LONGSHIP SPLINTERED ON VOYAGE %d" % (voyage_idx + 1))
        msg = "Hull breached! The sea claims the longship."
        msg_t = 3.0
    else:
        msg = "Iceberg strike! Hull down to %d - steer clear!" % hull
        msg_t = 2.6
    _update_hud()

func _finish_voyage() -> void:
    var d: Dictionary = _voyage()
    var bonus: int = 250 + hull * 100 + voyage_idx * 100
    state = "celebrate"
    transition_t = 2.3
    _sfx("good", 1.1)
    _sfx("coin", 1.15)
    _burst(_ship_pos() + Vector2(90.0, -60.0), Color(0.98, 0.82, 0.35), 36)
    if ctx != null:
        ctx.add_score(bonus)
    msg = "%s complete! Shore reached. Bonus +%d" % [str(d["name"]), bonus]
    msg_t = 3.0
    _update_hud()

func _next_voyage() -> void:
    transition_t = -1.0
    if voyage_idx >= voyages.size() - 1:
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.98, 0.82, 0.35), 46)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "ALL 3 VOYAGES ROWED - SKALD-WORTHY!")
        _update_hud()
        return
    voyage_idx += 1
    hull = mini(3, hull + 1)
    state = "play"
    _start_voyage()
    var d: Dictionary = _voyage()
    msg = "Voyage %d: %s. Faster ice, hull patched to %d." % [voyage_idx + 1, str(d["name"]), hull]
    msg_t = 3.2
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    if state == "play":
        var d: Dictionary = _voyage()
        ship_y = lerpf(ship_y, target_y, clampf(delta * 7.0, 0.0, 1.0))
        ship_y = clampf(ship_y, _sea_top() + 36.0, _sea_bottom() - 36.0)
        var riding: bool = riding_current(ship_y, voyage_idx, time)
        var boost: float = boost_for(riding)
        distance += float(d["rate"]) * boost * delta
        if riding:
            current_tick += delta
            if current_tick >= 1.0:
                current_tick -= 1.0
                if ctx != null:
                    ctx.add_score(15)
                _burst(_ship_pos() + Vector2(-70.0, 18.0), Color(0.55, 0.95, 1.0), 5)
        else:
            current_tick = 0.0
        var new_milestone: int = int(distance) / 50
        if new_milestone > milestone:
            milestone = new_milestone
            if ctx != null:
                ctx.add_score(10)
            _update_hud()
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = float(d["spawn"]) * rng.randf_range(0.82, 1.18)
            _spawn_berg()
        var kept_bergs: Array = []
        for entry in bergs:
            var b: Dictionary = entry
            var pos: Vector2 = b["pos"]
            pos.x -= float(d["berg_speed"]) * boost * delta
            pos.y += float(b["drift"]) * delta
            pos.y = clampf(pos.y, _sea_top() + 30.0, _sea_bottom() - 30.0)
            b["pos"] = pos
            b["rot"] = float(b["rot"]) + delta * 0.25
            var radius: float = float(b["r"])
            if invuln_t <= 0.0 and circles_collide(_ship_pos(), 44.0, pos, radius * 0.82):
                _hit_berg(pos)
                if state != "play":
                    kept_bergs.append(b)
                    continue
                continue
            if pos.x > -110.0:
                kept_bergs.append(b)
            else:
                if ctx != null:
                    ctx.add_score(5)
        bergs = kept_bergs
        if state == "play" and distance >= float(int(d["goal"])):
            distance = float(int(d["goal"]))
            _finish_voyage()
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_voyage()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 440.0 * delta
        pd["vel"] = vel
        var pos2: Vector2 = pd["pos"]
        pd["pos"] = pos2 + vel * delta
        if float(pd["t"]) < 0.95:
            kept.append(pd)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event) or event is InputEventScreenDrag:
        var p: Vector2 = press_pos(event)
        target_y = clampf(p.y, _sea_top() + 36.0, _sea_bottom() - 36.0)

func smoke_exercise() -> Dictionary:
    var data: Array = voyage_data()
    var shape_ok: bool = data.size() == 3
    var prev_goal: int = 0
    var prev_rate: float = 0.0
    var prev_spawn: float = 99.0
    for entry in data:
        var d: Dictionary = entry
        if int(d["goal"]) <= prev_goal:
            shape_ok = false
        if float(d["rate"]) <= prev_rate:
            shape_ok = false
        if float(d["spawn"]) >= prev_spawn:
            shape_ok = false
        prev_goal = int(d["goal"])
        prev_rate = float(d["rate"])
        prev_spawn = float(d["spawn"])
    var collide_ok: bool = circles_collide(Vector2(0, 0), 44.0, Vector2(80, 0), 40.0)
    collide_ok = collide_ok and not circles_collide(Vector2(0, 0), 44.0, Vector2(84, 0), 40.0)
    collide_ok = collide_ok and not circles_collide(Vector2(0, 0), 10.0, Vector2(100, 100), 10.0)
    var current_ok: bool = in_current(300.0, 300.0, 44.0) and in_current(344.0, 300.0, 44.0)
    current_ok = current_ok and not in_current(345.0, 300.0, 44.0)
    current_ok = current_ok and riding_current(300.0, 0, 0.0)
    current_ok = current_ok and not riding_current(410.0, 0, 0.0)
    var boost_ok: bool = absf(boost_for(true) - 1.55) < 0.001 and absf(boost_for(false) - 1.0) < 0.001
    var pct_ok: bool = absf(progress_pct(225.0, 450) - 0.5) < 0.001
    pct_ok = pct_ok and absf(progress_pct(900.0, 450) - 1.0) < 0.001
    pct_ok = pct_ok and absf(progress_pct(0.0, 450)) < 0.001
    var ok: bool = shape_ok and collide_ok and current_ok and boost_ok and pct_ok
    return {"ok": ok, "voyages": data.size(), "boost": boost_for(true), "pct": progress_pct(225.0, 450)}

func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var d: Dictionary = _voyage()
    var riding: bool = riding_current(ship_y, voyage_idx, time)
    var current_text: String = "CURRENT x1.55!" if riding else "FIND A CURRENT"
    var cards: Array = [
        [Rect2(56.0, y, 380.0, 46.0), str(d["name"]).to_upper(), Color(0.14, 0.34, 0.52, 0.97)],
        [Rect2(452.0, y, 270.0, 46.0), "%d / %d m" % [int(distance), int(d["goal"])], Color(0.16, 0.44, 0.42, 0.97)],
        [Rect2(738.0, y, 240.0, 46.0), current_text, Color(0.18, 0.50, 0.62, 0.97) if riding else Color(0.30, 0.34, 0.52, 0.97)],
        [Rect2(994.0, y, 230.0, 46.0), "HULL %d / 3" % hull, Color(0.56, 0.28, 0.30, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)

func _draw_sea() -> void:
    var top: float = _sea_top()
    var bottom: float = _sea_bottom()
    var sea: Rect2 = Rect2(40.0, top, W - 80.0, bottom - top)
    rr(Rect2(sea.position.x, sea.position.y + 7.0, sea.size.x, sea.size.y), Color(0, 0, 0, 0.40), 24)
    rr(sea, Color(0.10, 0.38, 0.58), 24)
    rr_outline(sea, Color(0.55, 0.90, 1.0, 0.55), 24, 4)
    var centers: Array = current_centers(voyage_idx, time)
    for c_entry in centers:
        var cy: float = float(c_entry)
        var band: Rect2 = Rect2(sea.position.x + 14.0, cy - 44.0, sea.size.x - 28.0, 88.0)
        rr(band, Color(0.35, 0.85, 0.95, 0.30), 40)
        rr_outline(band, Color(0.65, 0.97, 1.0, 0.55), 40, 3)
        for i in range(7):
            var ax: float = fposmod(float(i) * 190.0 - time * 260.0, sea.size.x - 60.0) + sea.position.x + 40.0
            var chev: PackedVector2Array = PackedVector2Array([Vector2(ax, cy - 16.0), Vector2(ax + 26.0, cy), Vector2(ax, cy + 16.0)])
            draw_polyline(chev, Color(0.85, 1.0, 1.0, 0.75), 6.0, true)
    for i in range(14):
        var wx: float = fposmod(float(i) * 137.0 - time * 150.0, W - 60.0) + 30.0
        var wy: float = top + 34.0 + float(i % 5) * ((bottom - top - 68.0) / 4.0)
        draw_arc(Vector2(wx, wy), 24.0, PI * 1.08, PI * 1.92, 18, Color(1, 1, 1, 0.35), 4.0, true)
    var d: Dictionary = _voyage()
    var pct: float = progress_pct(distance, int(d["goal"]))
    var bar: Rect2 = Rect2(140.0, bottom + 18.0, W - 280.0, 24.0)
    rr(bar, Color(1, 1, 1, 0.18), 12)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * pct, bar.size.y), Color(0.55, 0.90, 1.0), 12)
    rr_outline(bar, Color(1, 1, 1, 0.50), 12, 3)
    var shore_x: float = bar.position.x + bar.size.x
    var shore: PackedVector2Array = PackedVector2Array([Vector2(shore_x - 4.0, bar.position.y + 24.0), Vector2(shore_x + 34.0, bar.position.y + 24.0), Vector2(shore_x + 14.0, bar.position.y - 22.0)])
    draw_colored_polygon(shore, Color(0.45, 0.72, 0.40))
    txt("SHORE", shore_x + 8.0, bar.position.y - 30.0, 20, Color(0.85, 1.0, 0.85), 90.0)
    circ(Vector2(bar.position.x + bar.size.x * pct, bar.position.y + 12.0), 11.0, Color(0.98, 0.82, 0.35))

func _draw_berg(pos: Vector2, radius: float, rot: float) -> void:
    circ(pos + Vector2(0.0, radius * 0.55), radius * 0.95, Color(1, 1, 1, 0.28))
    var pts: PackedVector2Array = PackedVector2Array()
    var spikes: Array = [1.0, 0.72, 0.95, 0.66, 1.0, 0.78, 0.90, 0.70]
    for i in range(8):
        var ang: float = rot + float(i) * TAU / 8.0
        var rad: float = radius * float(spikes[i])
        pts.append(pos + Vector2(cos(ang), sin(ang)) * rad)
    draw_colored_polygon(pts, Color(0.82, 0.93, 1.0))
    var inner: PackedVector2Array = PackedVector2Array()
    for i in range(8):
        var ang2: float = rot + 0.4 + float(i) * TAU / 8.0
        inner.append(pos + Vector2(cos(ang2), sin(ang2)) * radius * 0.55)
    draw_colored_polygon(inner, Color(0.62, 0.83, 0.98))
    circ(pos + Vector2(-radius * 0.25, -radius * 0.30), radius * 0.18, Color(1, 1, 1, 0.90))

func _draw_ship() -> void:
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 65.0) * 6.0 * shake_t
    var c: Vector2 = _ship_pos() + Vector2(shake, sin(time * 3.2) * 4.0)
    var blink: bool = invuln_t > 0.0 and int(time * 12.0) % 2 == 0
    var alpha: float = 0.45 if blink else 1.0
    circ(c + Vector2(-6.0, 34.0), 62.0, Color(1, 1, 1, 0.22 * alpha))
    for i in range(4):
        var ox: float = c.x - 52.0 + float(i) * 34.0
        var row_swing: float = sin(time * 6.0 + float(i) * 0.5) * 14.0
        draw_line(Vector2(ox, c.y + 18.0), Vector2(ox - 26.0, c.y + 52.0 + row_swing * 0.4), Color(0.55, 0.38, 0.24, alpha), 7.0)
    var hull_pts: PackedVector2Array = PackedVector2Array([c + Vector2(-96.0, -6.0), c + Vector2(84.0, -6.0), c + Vector2(58.0, 30.0), c + Vector2(-62.0, 30.0)])
    draw_colored_polygon(hull_pts, Color(0.52, 0.34, 0.22, alpha))
    rr(Rect2(c.x - 96.0, c.y - 16.0, 180.0, 14.0), Color(0.66, 0.44, 0.28, alpha), 6)
    draw_line(c + Vector2(80.0, -8.0), c + Vector2(112.0, -52.0), Color(0.52, 0.34, 0.22, alpha), 13.0)
    circ(c + Vector2(116.0, -56.0), 17.0, Color(0.62, 0.40, 0.26, alpha))
    var snout: PackedVector2Array = PackedVector2Array([c + Vector2(124.0, -62.0), c + Vector2(150.0, -50.0), c + Vector2(124.0, -42.0)])
    draw_colored_polygon(snout, Color(0.62, 0.40, 0.26, alpha))
    circ(c + Vector2(120.0, -60.0), 4.5, Color(0.15, 0.12, 0.10, alpha))
    var horn: PackedVector2Array = PackedVector2Array([c + Vector2(106.0, -68.0), c + Vector2(92.0, -92.0), c + Vector2(118.0, -76.0)])
    draw_colored_polygon(horn, Color(0.92, 0.88, 0.78, alpha))
    draw_line(c + Vector2(-88.0, -8.0), c + Vector2(-110.0, -44.0), Color(0.52, 0.34, 0.22, alpha), 11.0)
    circ(c + Vector2(-112.0, -48.0), 11.0, Color(0.62, 0.40, 0.26, alpha))
    draw_line(c + Vector2(-6.0, -12.0), c + Vector2(-6.0, -118.0), Color(0.45, 0.30, 0.20, alpha), 9.0)
    var billow: float = sin(time * 4.0) * 7.0
    var sail: PackedVector2Array = PackedVector2Array([c + Vector2(-52.0, -112.0), c + Vector2(42.0 + billow, -112.0), c + Vector2(38.0 + billow, -34.0), c + Vector2(-48.0, -34.0)])
    draw_colored_polygon(sail, Color(0.94, 0.90, 0.82, alpha))
    for i in range(3):
        var sx: float = c.x - 34.0 + float(i) * 30.0
        rr(Rect2(sx, c.y - 112.0, 15.0, 78.0), Color(0.82, 0.30, 0.28, alpha), 4)
    var flag: PackedVector2Array = PackedVector2Array([c + Vector2(-6.0, -118.0), c + Vector2(34.0, -108.0), c + Vector2(-6.0, -98.0)])
    draw_colored_polygon(flag, Color(0.30, 0.55, 0.85, alpha))
    for i in range(5):
        var shield_c: Vector2 = c + Vector2(-68.0 + float(i) * 34.0, 8.0)
        var shield_col: Color = Color(0.82, 0.30, 0.28, alpha) if i % 2 == 0 else Color(0.98, 0.80, 0.35, alpha)
        circ(shield_c, 14.0, shield_col)
        ring(shield_c, 14.0, Color(0.40, 0.28, 0.18, alpha), 3.5)
        circ(shield_c, 5.0, Color(0.85, 0.87, 0.90, alpha))
    for i in range(3):
        var rower: Vector2 = c + Vector2(-44.0 + float(i) * 40.0, -30.0)
        circ(rower, 12.0, Color(0.98, 0.82, 0.66, alpha))
        rr(Rect2(rower.x - 13.0, rower.y - 16.0, 26.0, 10.0), Color(0.70, 0.72, 0.76, alpha), 5)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.42, 0.66), Color(0.06, 0.18, 0.34))
    for i in range(6):
        var px: float = 110.0 + float(i) * 212.0
        var bob: float = sin(time * 2.2 + float(i) * 1.3) * 4.0
        circ(Vector2(px, top_pad - 36.0 + bob), 15.0, Color(1, 1, 1, 0.75))
        circ(Vector2(px + 22.0, top_pad - 30.0 + bob), 11.0, Color(1, 1, 1, 0.60))
    txt("VIKING VOYAGE ROW", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_sea()
    for entry in bergs:
        var b: Dictionary = entry
        var pos: Vector2 = b["pos"]
        _draw_berg(pos, float(b["r"]), float(b["rot"]))
    _draw_ship()
    for i in range(3):
        var cx: float = 150.0 + float(i) * 64.0
        var filled: bool = i < hull
        var shield_col: Color = Color(0.98, 0.82, 0.35) if filled else Color(1, 1, 1, 0.25)
        circ(Vector2(cx, H - 132.0), 16.0, shield_col)
        ring(Vector2(cx, H - 132.0), 16.0, Color(1, 1, 1, 0.55), 3.5)
    txt("Tap or drag to steer", W - 230.0, H - 122.0, 26, Color(0.90, 0.96, 1.0), 320.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.10, 0.26, 0.44, 0.97), 14)
    rr_outline(pill, Color(0.55, 0.90, 1.0, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Currents are fast water - ice is not your friend."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
