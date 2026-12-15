extends "res://scripts/game_base.gd"
## Underwater Pearl Diver - landscape diving arcade.
## Drag to swim (or hold the direction pads) and gather pearls,
## shells and golden pearls from the reef. Air drains faster the
## deeper you go, and jellyfish stings cost air and points.
## Surface inside the boat zone to bank your haul (max 6 carried)
## and refill your tank. Bank the quota on all 3 dives to win;
## if your air runs out underwater, the dive is lost.

const SURFACE_Y: float = 216.0
const SEABED_Y: float = 566.0
const BOAT_X0: float = 492.0
const BOAT_X1: float = 788.0
const CARRY_MAX: int = 6
const AIR_MAX: float = 100.0
const JELLY_AIR_PENALTY: float = 12.0
const JELLY_SCORE_PENALTY: int = 30

var dive: int = 1
var air: float = AIR_MAX
var banked: int = 0
var total_banked: int = 0
var carried: Array = []
var diver_pos: Vector2 = Vector2(640.0, 300.0)
var diver_vel: Vector2 = Vector2.ZERO
var facing: float = 1.0
var target_pos: Vector2 = Vector2(640.0, 300.0)
var has_target: bool = false
var hold_dir: Vector2 = Vector2.ZERO
var items: Array = []
var jellies: Array = []
var sting_cooldown: float = 0.0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var bubble_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Underwater Pearl Diver", "tagline": "Grab the pearls. Mind your air!", "howto": ["Drag to swim, or hold the direction pads.", "Collect pearls and shells, dodge jellyfish.", "Surface at the boat to bank loot and refill air.", "Bank 8, then 12, then 16 pearls over 3 dives!"], "bg": Color(0.03, 0.22, 0.42), "accent": Color(0.45, 0.92, 0.95), "accent2": Color(0.99, 0.80, 0.40)}

func quota_for_dive(d: int) -> int:
    if d <= 1:
        return 8
    if d == 2:
        return 12
    return 16

func air_drain(depth01: float) -> float:
    return 1.2 + 3.8 * clampf(depth01, 0.0, 1.0)

func pearl_value(kind: int) -> int:
    if kind == 2:
        return 80
    if kind == 1:
        return 35
    return 20

func depth01_at(y: float) -> float:
    return clampf((y - SURFACE_Y) / (SEABED_Y - SURFACE_Y), 0.0, 1.0)

func jelly_count_for_dive(d: int) -> int:
    return 2 + d

func in_boat_zone(p: Vector2) -> bool:
    return p.x >= BOAT_X0 and p.x <= BOAT_X1 and p.y <= SURFACE_Y + 46.0

func start_game() -> void:
    dive = 1
    total_banked = 0
    particles = []
    state = "play"
    transition_t = -1.0
    _start_dive()
    msg = "Dive 1: bank %d pearls. Drag to swim down!" % quota_for_dive(1)
    msg_t = 3.6
    _update_hud()

func _start_dive() -> void:
    air = AIR_MAX
    banked = 0
    carried = []
    diver_pos = Vector2(W * 0.5, SURFACE_Y + 70.0)
    diver_vel = Vector2.ZERO
    target_pos = diver_pos
    has_target = false
    hold_dir = Vector2.ZERO
    sting_cooldown = 0.0
    items = []
    for i in range(15):
        _spawn_item()
    jellies = []
    for i in range(jelly_count_for_dive(dive)):
        var jx: float = rng.randf_range(150.0, W - 150.0)
        var jy: float = rng.randf_range(SURFACE_Y + 130.0, SEABED_Y - 90.0)
        jellies.append({"pos": Vector2(jx, jy), "phase": rng.randf_range(0.0, TAU), "speed": rng.randf_range(24.0, 42.0) + float(dive) * 7.0, "dir": 1.0 if i % 2 == 0 else -1.0})
    _update_hud()

func _spawn_item() -> void:
    var roll: float = rng.randf()
    var kind: int = 0
    if roll > 0.88:
        kind = 2
    elif roll > 0.58:
        kind = 1
    var px: float = rng.randf_range(90.0, W - 90.0)
    var py: float = rng.randf_range(SEABED_Y - 120.0, SEABED_Y - 24.0)
    if rng.randf() < 0.3:
        py = rng.randf_range(SURFACE_Y + 150.0, SEABED_Y - 150.0)
    items.append({"pos": Vector2(px, py), "kind": kind, "phase": rng.randf_range(0.0, TAU)})

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DIVE %d/3   BANKED %d/%d   CARRYING %d/%d   AIR %d%%" % [dive, banked, quota_for_dive(dive), carried.size(), CARRY_MAX, int(ceil(maxf(air, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-190.0, 30.0)), "t": 0.0, "col": col})

func _pad_rects() -> Array:
    return [Rect2(30.0, H - 158.0, 92.0, 72.0), Rect2(134.0, H - 158.0, 92.0, 72.0), Rect2(W - 226.0, H - 158.0, 92.0, 72.0), Rect2(W - 122.0, H - 158.0, 92.0, 72.0)]

func _bank_loot() -> void:
    if carried.is_empty():
        if air < AIR_MAX - 1.0:
            air = AIR_MAX
            msg = "Tank refilled at the boat. Dive again!"
            msg_t = 2.0
            _sfx("power", 0.9)
        return
    var gained: int = 0
    for k in carried:
        gained += pearl_value(int(k))
    banked += carried.size()
    total_banked += carried.size()
    var count: int = carried.size()
    carried = []
    air = AIR_MAX
    if ctx != null:
        ctx.add_score(gained)
    _sfx("coin", 1.1)
    _burst(Vector2(W * 0.5, SURFACE_Y - 10.0), Color(0.99, 0.86, 0.42), 26)
    if banked >= quota_for_dive(dive):
        state = "celebrate"
        transition_t = 2.0
        msg = "Quota banked! Dive %d complete." % dive
        msg_t = 2.8
        _sfx("win", 1.1)
    else:
        msg = "Banked %d for +%d pts! %d/%d, tank full." % [count, gained, banked, quota_for_dive(dive)]
        msg_t = 2.8
    _update_hud()

func _next_dive() -> void:
    transition_t = -1.0
    if dive >= 3:
        state = "over"
        var bonus: int = 400 + int(air) * 3
        _burst(Vector2(W * 0.5, SURFACE_Y + 120.0), Color(0.45, 0.92, 0.95), 44)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "PEARL MASTER! ALL 3 DIVES BANKED +%d" % bonus)
        _update_hud()
        return
    dive += 1
    state = "play"
    _start_dive()
    msg = "Dive %d: bank %d pearls. More jellyfish below!" % [dive, quota_for_dive(dive)]
    msg_t = 3.4
    _sfx("power", 1.05)
    _update_hud()

func _sting(jelly_pos: Vector2) -> void:
    sting_cooldown = 1.6
    air = maxf(0.0, air - JELLY_AIR_PENALTY)
    if ctx != null:
        ctx.add_score(-JELLY_SCORE_PENALTY)
    if not carried.is_empty():
        carried.pop_back()
    _sfx("hurt", 0.85)
    _burst(jelly_pos, Color(0.92, 0.55, 0.98), 20)
    msg = "Stung! -12 air, dropped a pearl. Get to the boat!"
    msg_t = 2.6
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if sting_cooldown > 0.0:
        sting_cooldown -= delta
    if state == "play":
        var wish: Vector2 = Vector2.ZERO
        if hold_dir != Vector2.ZERO:
            wish = hold_dir
        elif has_target:
            var to_target: Vector2 = target_pos - diver_pos
            if to_target.length() > 18.0:
                wish = to_target.normalized()
        diver_vel = diver_vel.lerp(wish * 315.0, clampf(delta * 5.0, 0.0, 1.0))
        diver_pos += diver_vel * delta
        diver_pos.x = clampf(diver_pos.x, 56.0, W - 56.0)
        diver_pos.y = clampf(diver_pos.y, SURFACE_Y + 26.0, SEABED_Y - 18.0)
        if absf(diver_vel.x) > 24.0:
            facing = 1.0 if diver_vel.x > 0.0 else -1.0
        if in_boat_zone(diver_pos):
            _bank_loot()
        else:
            air -= air_drain(depth01_at(diver_pos.y)) * delta
            if air <= 0.0:
                air = 0.0
                state = "over"
                _sfx("lose")
                _burst(diver_pos, Color(0.85, 0.95, 1.0), 30)
                if ctx != null:
                    ctx.end_game(false, "OUT OF AIR ON DIVE %d - BANKED %d" % [dive, total_banked])
        bubble_t -= delta
        if bubble_t <= 0.0:
            bubble_t = 0.28
            particles.append({"pos": diver_pos + Vector2(facing * 34.0, -14.0), "vel": Vector2(rng.randf_range(-16.0, 16.0), rng.randf_range(-120.0, -80.0)), "t": 0.0, "col": Color(0.85, 0.96, 1.0, 0.8)})
        var kept_items: Array = []
        var respawns: int = 0
        for entry in items:
            var item: Dictionary = entry
            var ipos: Vector2 = item["pos"]
            if diver_pos.distance_to(ipos) < 52.0 and carried.size() < CARRY_MAX:
                carried.append(int(item["kind"]))
                _sfx("coin", 1.0 + float(int(item["kind"])) * 0.18)
                _burst(ipos, Color(0.99, 0.90, 0.62), 12)
                if carried.size() >= CARRY_MAX:
                    msg = "Pouch full! Surface at the boat to bank."
                    msg_t = 2.6
                else:
                    msg = "Got it! Carrying %d/%d." % [carried.size(), CARRY_MAX]
                    msg_t = 1.6
                respawns += 1
                _update_hud()
            else:
                kept_items.append(item)
        items = kept_items
        for r in range(respawns):
            _spawn_item()
        for i in range(jellies.size()):
            var jelly: Dictionary = jellies[i]
            var jpos: Vector2 = jelly["pos"]
            jpos.x += float(jelly["dir"]) * float(jelly["speed"]) * delta
            jpos.y += sin(time * 1.7 + float(jelly["phase"])) * 34.0 * delta
            if jpos.x < 90.0 or jpos.x > W - 90.0:
                jelly["dir"] = -float(jelly["dir"])
                jpos.x = clampf(jpos.x, 90.0, W - 90.0)
            jpos.y = clampf(jpos.y, SURFACE_Y + 110.0, SEABED_Y - 70.0)
            jelly["pos"] = jpos
            jellies[i] = jelly
            if sting_cooldown <= 0.0 and diver_pos.distance_to(jpos) < 54.0 and state == "play":
                _sting(jpos)
        _update_hud()
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_dive()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y -= 130.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var pads: Array = _pad_rects()
        var dirs: Array = [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]
        for i in range(4):
            var rect: Rect2 = pads[i]
            if rect.has_point(p):
                var dir: Vector2 = dirs[i]
                hold_dir = dir
                has_target = false
                _sfx("tap", 0.9)
                return
        target_pos = p
        has_target = true
        hold_dir = Vector2.ZERO
    elif event is InputEventScreenDrag:
        var p2: Vector2 = press_pos(event)
        if hold_dir == Vector2.ZERO:
            target_pos = p2
            has_target = true
    elif is_release(event):
        hold_dir = Vector2.ZERO

func smoke_exercise() -> Dictionary:
    var quota_ok: bool = quota_for_dive(1) == 8 and quota_for_dive(2) == 12 and quota_for_dive(3) == 16
    var drain_ok: bool = absf(air_drain(0.0) - 1.2) < 0.0001
    drain_ok = drain_ok and absf(air_drain(0.5) - 3.1) < 0.0001
    drain_ok = drain_ok and absf(air_drain(1.0) - 5.0) < 0.0001
    drain_ok = drain_ok and absf(air_drain(2.0) - 5.0) < 0.0001
    var value_ok: bool = pearl_value(0) == 20 and pearl_value(1) == 35 and pearl_value(2) == 80
    var depth_ok: bool = absf(depth01_at(SURFACE_Y) - 0.0) < 0.0001
    depth_ok = depth_ok and absf(depth01_at(SEABED_Y) - 1.0) < 0.0001
    depth_ok = depth_ok and absf(depth01_at((SURFACE_Y + SEABED_Y) * 0.5) - 0.5) < 0.0001
    var zone_ok: bool = in_boat_zone(Vector2(640.0, SURFACE_Y + 40.0))
    zone_ok = zone_ok and not in_boat_zone(Vector2(200.0, SURFACE_Y + 40.0))
    zone_ok = zone_ok and not in_boat_zone(Vector2(640.0, SURFACE_Y + 120.0))
    var jelly_ok: bool = jelly_count_for_dive(1) == 3 and jelly_count_for_dive(3) == 5
    jelly_ok = jelly_ok and absf(JELLY_AIR_PENALTY - 12.0) < 0.0001 and JELLY_SCORE_PENALTY == 30
    var ok: bool = quota_ok and drain_ok and value_ok and depth_ok and zone_ok and jelly_ok
    return {"ok": ok, "quota3": quota_for_dive(3), "drain_deep": air_drain(1.0), "golden": pearl_value(2)}

func _draw_boat() -> void:
    var bx: float = W * 0.5
    var bob: float = sin(time * 1.6) * 4.0
    var hull: PackedVector2Array = PackedVector2Array([Vector2(bx - 150.0, SURFACE_Y - 34.0 + bob), Vector2(bx + 150.0, SURFACE_Y - 34.0 + bob), Vector2(bx + 104.0, SURFACE_Y + 8.0 + bob), Vector2(bx - 104.0, SURFACE_Y + 8.0 + bob)])
    draw_colored_polygon(hull, Color(0.82, 0.36, 0.28))
    rr(Rect2(bx - 150.0, SURFACE_Y - 48.0 + bob, 300.0, 18.0), Color(0.55, 0.34, 0.20), 8)
    draw_line(Vector2(bx - 20.0, SURFACE_Y - 48.0 + bob), Vector2(bx - 20.0, SURFACE_Y - 128.0 + bob), Color(0.45, 0.30, 0.18), 7.0)
    var sail: PackedVector2Array = PackedVector2Array([Vector2(bx - 14.0, SURFACE_Y - 126.0 + bob), Vector2(bx - 14.0, SURFACE_Y - 54.0 + bob), Vector2(bx + 82.0, SURFACE_Y - 56.0 + bob)])
    draw_colored_polygon(sail, Color(0.98, 0.96, 0.90))
    var flag: PackedVector2Array = PackedVector2Array([Vector2(bx - 20.0, SURFACE_Y - 128.0 + bob), Vector2(bx + 26.0, SURFACE_Y - 118.0 + bob), Vector2(bx - 20.0, SURFACE_Y - 108.0 + bob)])
    draw_colored_polygon(flag, Color(0.95, 0.42, 0.38))
    circ(Vector2(bx + 108.0, SURFACE_Y - 62.0 + bob), 17.0, Color(0.97, 0.97, 0.97))
    ring(Vector2(bx + 108.0, SURFACE_Y - 62.0 + bob), 17.0, Color(0.90, 0.36, 0.32), 7.0)
    txt("BANK + AIR", bx, SURFACE_Y - 14.0 + bob, 21, Color.WHITE, 220.0)
    var zone: Rect2 = Rect2(BOAT_X0, SURFACE_Y, BOAT_X1 - BOAT_X0, 48.0)
    rr(zone, Color(0.55, 0.98, 0.80, 0.14 + sin(time * 4.0) * 0.05), 12)
    rr_outline(zone, Color(0.55, 0.98, 0.80, 0.55), 12, 3)

func _draw_item(item: Dictionary) -> void:
    var pos: Vector2 = item["pos"]
    var kind: int = int(item["kind"])
    var bob: float = sin(time * 2.4 + float(item["phase"])) * 4.0
    var p: Vector2 = pos + Vector2(0.0, bob)
    if kind == 1:
        var shell: PackedVector2Array = PackedVector2Array()
        for i in range(9):
            var ang: float = PI + float(i) * PI / 8.0
            shell.append(p + Vector2(cos(ang) * 30.0, sin(ang) * 26.0 + 10.0))
        shell.append(p + Vector2(0.0, 14.0))
        draw_colored_polygon(shell, Color(0.98, 0.72, 0.78))
        for i in range(5):
            var ang2: float = PI + float(i + 1) * PI / 6.0
            draw_line(p + Vector2(0.0, 12.0), p + Vector2(cos(ang2) * 28.0, sin(ang2) * 24.0 + 10.0), Color(0.86, 0.48, 0.58), 3.0)
        circ(p + Vector2(0.0, 2.0), 10.0, Color(0.99, 0.97, 0.94))
        circ(p + Vector2(-3.0, -1.0), 3.5, Color(1, 1, 1))
    else:
        var col: Color = Color(0.99, 0.82, 0.36) if kind == 2 else Color(0.97, 0.95, 0.92)
        var glow: float = 0.30 + sin(time * 5.0 + float(item["phase"])) * 0.16
        circ(p, 26.0, Color(col.r, col.g, col.b, glow))
        circ(p, 15.0, col)
        circ(p + Vector2(-5.0, -5.0), 5.0, Color(1, 1, 1, 0.9))
        if kind == 2:
            star(p + Vector2(16.0, -16.0), 9.0, Color(0.99, 0.90, 0.50), time * 2.0)

func _draw_jelly(jelly: Dictionary) -> void:
    var pos: Vector2 = jelly["pos"]
    var pulse: float = 1.0 + sin(time * 4.2 + float(jelly["phase"])) * 0.10
    var warn: bool = diver_pos.distance_to(pos) < 130.0 and state == "play"
    var col: Color = Color(0.96, 0.48, 0.92) if warn else Color(0.78, 0.55, 0.97)
    var dome: PackedVector2Array = PackedVector2Array()
    for i in range(13):
        var ang: float = PI + float(i) * PI / 12.0
        dome.append(pos + Vector2(cos(ang) * 34.0 * pulse, sin(ang) * 30.0))
    dome.append(pos + Vector2(34.0 * pulse, 8.0))
    dome.append(pos + Vector2(-34.0 * pulse, 8.0))
    draw_colored_polygon(dome, Color(col.r, col.g, col.b, 0.82))
    circ(pos + Vector2(-11.0, -10.0), 5.0, Color(0.20, 0.10, 0.28))
    circ(pos + Vector2(11.0, -10.0), 5.0, Color(0.20, 0.10, 0.28))
    for i in range(5):
        var tx: float = pos.x + float(i - 2) * 13.0
        var sway: float = sin(time * 5.0 + float(i) * 1.2 + float(jelly["phase"])) * 8.0
        draw_line(Vector2(tx, pos.y + 8.0), Vector2(tx + sway, pos.y + 34.0), Color(col.r, col.g, col.b, 0.75), 5.0)
        draw_line(Vector2(tx + sway, pos.y + 34.0), Vector2(tx - sway, pos.y + 56.0), Color(col.r, col.g, col.b, 0.55), 4.0)
    if warn:
        txt("!", pos.x, pos.y - 44.0, 30, Color(0.99, 0.55, 0.50), 40.0)

func _draw_diver() -> void:
    var p: Vector2 = diver_pos
    var kick: float = sin(time * 9.0) * 10.0
    var blink: float = 0.55 + sin(time * 6.0) * 0.35
    if sting_cooldown > 0.0:
        ring(p, 56.0, Color(0.96, 0.55, 0.92, blink), 4.0)
    draw_line(p + Vector2(-facing * 18.0, 12.0), p + Vector2(-facing * 52.0, 24.0 + kick), Color(0.16, 0.30, 0.52), 15.0)
    draw_line(p + Vector2(-facing * 18.0, 16.0), p + Vector2(-facing * 52.0, 34.0 - kick), Color(0.13, 0.25, 0.46), 15.0)
    var fin1: PackedVector2Array = PackedVector2Array([p + Vector2(-facing * 50.0, 18.0 + kick), p + Vector2(-facing * 84.0, 12.0 + kick), p + Vector2(-facing * 80.0, 34.0 + kick), p + Vector2(-facing * 48.0, 34.0 + kick)])
    draw_colored_polygon(fin1, Color(0.99, 0.78, 0.30))
    var fin2: PackedVector2Array = PackedVector2Array([p + Vector2(-facing * 50.0, 28.0 - kick), p + Vector2(-facing * 84.0, 24.0 - kick), p + Vector2(-facing * 80.0, 46.0 - kick), p + Vector2(-facing * 48.0, 44.0 - kick)])
    draw_colored_polygon(fin2, Color(0.95, 0.66, 0.24))
    rr(Rect2(p.x - 34.0, p.y - 30.0, 68.0, 30.0), Color(0.72, 0.78, 0.84), 14)
    rr(Rect2(p.x - 34.0, p.y - 30.0, 68.0, 10.0), Color(0.88, 0.92, 0.96), 5)
    draw_line(p + Vector2(-facing * 24.0, 6.0), p + Vector2(facing * 26.0, 2.0), Color(0.14, 0.42, 0.62), 30.0)
    draw_line(p + Vector2(facing * 16.0, 8.0), p + Vector2(facing * 48.0, 24.0 + kick * 0.5), Color(0.14, 0.42, 0.62), 13.0)
    circ(p + Vector2(facing * 50.0, 25.0 + kick * 0.5), 8.0, Color(0.96, 0.76, 0.60))
    circ(p + Vector2(facing * 38.0, -8.0), 21.0, Color(0.96, 0.76, 0.60))
    rr(Rect2(p.x + facing * 38.0 - 20.0, p.y - 20.0, 40.0, 20.0), Color(0.20, 0.24, 0.34), 9)
    rr(Rect2(p.x + facing * 38.0 - 15.0, p.y - 17.0, 30.0, 13.0), Color(0.55, 0.88, 0.97), 6)
    draw_line(p + Vector2(facing * 30.0, 4.0), p + Vector2(facing * 12.0, -22.0), Color(0.25, 0.28, 0.34), 6.0)
    circ(p + Vector2(facing * 12.0, -24.0), 6.0, Color(0.99, 0.55, 0.40))
    var pouch: Vector2 = p + Vector2(-facing * 6.0, 30.0)
    circ(pouch, 17.0, Color(0.62, 0.44, 0.24))
    txt(str(carried.size()), pouch.x, pouch.y + 7.0, 21, Color.WHITE, 36.0)

func _draw_cards() -> void:
    var y: float = top_pad + 50.0
    var cards: Array = [[Rect2(40.0, y, 280.0, 44.0), "DIVE %d / 3" % dive, Color(0.08, 0.34, 0.52, 0.97)], [Rect2(336.0, y, 330.0, 44.0), "BANKED %d / %d" % [banked, quota_for_dive(dive)], Color(0.10, 0.44, 0.44, 0.97)], [Rect2(682.0, y, 558.0, 44.0), "", Color(0.12, 0.30, 0.54, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.55, 0.94, 0.97, 0.60), 13, 3)
        if str(e[1]) != "":
            txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 18.0)
    txt_left("AIR", 706.0, y + 30.0, 23, Color.WHITE)
    var bar: Rect2 = Rect2(766.0, y + 12.0, 380.0, 21.0)
    rr(bar, Color(1, 1, 1, 0.20), 10)
    var fill_col: Color = Color(0.52, 0.95, 0.92) if air > 30.0 else Color(0.96, 0.46, 0.40)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * clampf(air / AIR_MAX, 0.0, 1.0), bar.size.y), fill_col, 10)
    rr_outline(bar, Color(1, 1, 1, 0.55), 10, 2)
    txt("%d%%" % int(ceil(maxf(air, 0.0))), bar.position.x + 190.0, y + 29.0, 19, Color(0.05, 0.16, 0.26), 90.0)

func _draw_pads() -> void:
    var pads: Array = _pad_rects()
    var labels: Array = ["<", ">", "UP", "DOWN"]
    var dirs: Array = [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]
    for i in range(4):
        var rect: Rect2 = pads[i]
        var dir: Vector2 = dirs[i]
        var active: bool = hold_dir == dir
        var col: Color = Color(0.16, 0.62, 0.66, 0.95) if active else Color(0.08, 0.30, 0.50, 0.88)
        rr(rect, col, 18)
        rr_outline(rect, Color(0.55, 0.94, 0.97, 0.70), 18, 3)
        txt(str(labels[i]), rect.position.x + rect.size.x * 0.5, rect.position.y + 47.0, 30, Color.WHITE, rect.size.x - 12.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.48, 0.72), Color(0.02, 0.16, 0.38))
    draw_rect(Rect2(0.0, 0.0, W, SURFACE_Y), Color(0.62, 0.86, 0.98))
    circ(Vector2(112.0, top_pad + 6.0), 34.0, Color(0.99, 0.88, 0.48))
    circ(Vector2(112.0, top_pad + 6.0), 46.0, Color(0.99, 0.88, 0.48, 0.22))
    for i in range(4):
        var cloud_x: float = 210.0 + float(i) * 300.0 + sin(time * 0.3 + float(i)) * 12.0
        circ(Vector2(cloud_x, top_pad - 18.0), 24.0, Color(1, 1, 1, 0.85))
        circ(Vector2(cloud_x + 30.0, top_pad - 12.0), 19.0, Color(1, 1, 1, 0.85))
        circ(Vector2(cloud_x - 30.0, top_pad - 10.0), 17.0, Color(1, 1, 1, 0.85))
    txt("UNDERWATER PEARL DIVER", W * 0.5, top_pad + 38.0, 38, Color(0.06, 0.26, 0.44), W - 80.0)
    _draw_cards()
    for i in range(5):
        var ray_x: float = 140.0 + float(i) * 250.0
        var ray: PackedVector2Array = PackedVector2Array([Vector2(ray_x, SURFACE_Y), Vector2(ray_x + 70.0, SURFACE_Y), Vector2(ray_x + 170.0, SEABED_Y), Vector2(ray_x + 40.0, SEABED_Y)])
        draw_colored_polygon(ray, Color(0.75, 0.95, 1.0, 0.07))
    for i in range(26):
        var px: float = 36.0 + float((i * 173) % 1200)
        var py: float = SURFACE_Y + 60.0 + float((i * 97) % 300)
        circ(Vector2(px, py + sin(time * 1.4 + float(i)) * 6.0), 3.2, Color(0.85, 0.96, 1.0, 0.35))
    draw_rect(Rect2(0.0, SEABED_Y, W, H - SEABED_Y), Color(0.86, 0.74, 0.50))
    draw_rect(Rect2(0.0, SEABED_Y, W, 14.0), Color(0.94, 0.84, 0.60))
    for i in range(9):
        var weed_x: float = 70.0 + float(i) * 142.0
        var sway2: float = sin(time * 1.8 + float(i) * 1.1) * 12.0
        draw_line(Vector2(weed_x, SEABED_Y + 8.0), Vector2(weed_x + sway2, SEABED_Y - 62.0), Color(0.20, 0.68, 0.42), 9.0)
        draw_line(Vector2(weed_x + 16.0, SEABED_Y + 8.0), Vector2(weed_x + 16.0 - sway2, SEABED_Y - 44.0), Color(0.28, 0.78, 0.50), 7.0)
        circ(Vector2(weed_x + 62.0, SEABED_Y + 16.0), 15.0, Color(0.96, 0.55, 0.52))
        circ(Vector2(weed_x + 82.0, SEABED_Y + 22.0), 11.0, Color(0.98, 0.68, 0.50))
        star(Vector2(weed_x + 104.0, SEABED_Y + 30.0), 14.0, Color(0.98, 0.62, 0.38), float(i) * 0.4)
    for entry in items:
        var item: Dictionary = entry
        _draw_item(item)
    for entry2 in jellies:
        var jelly: Dictionary = entry2
        _draw_jelly(jelly)
    _draw_boat()
    for i in range(32):
        var wx: float = float(i) * 42.0
        var wy: float = SURFACE_Y + sin(time * 3.2 + float(i) * 0.7) * 4.0
        draw_arc(Vector2(wx + 20.0, wy), 20.0, PI, TAU, 16, Color(0.85, 0.97, 1.0, 0.75), 4.0, true)
    _draw_diver()
    if has_target and state == "play":
        ring(target_pos, 20.0 + sin(time * 6.0) * 3.0, Color(1, 1, 1, 0.65), 3.5)
    _draw_pads()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 54.0
        var col2: Color = Color(1, 1, 1, 0.30)
        if i < dive - 1 or state == "over":
            col2 = Color(0.99, 0.86, 0.42)
        elif i == dive - 1:
            col2 = Color(0.55, 0.98, 0.92)
        star(Vector2(cx, H - 118.0), 14.0, col2)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2 * 0.85))
    var pill: Rect2 = Rect2(246.0, H - 98.0, W - 492.0, 56.0)
    rr(pill, Color(0.04, 0.20, 0.38, 0.97), 14)
    rr_outline(pill, Color(0.55, 0.94, 0.97, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Deeper water drains air faster. Bank at the boat!"
    txt(line, W * 0.5, H - 62.0, 24, Color.WHITE, pill.size.x - 36.0)
