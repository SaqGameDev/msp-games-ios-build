extends "res://scripts/game_base.gd"
## Abandoned Mansion Flashlight - landscape exploration.
## Three dark rooms, four lost heirlooms in each. Drag the
## flashlight beam to search: hold the light on an heirloom
## to collect it. A ghost drifts through every room - keep
## it out of your beam or your nerve breaks. Watch the
## battery and grab spare cells when the light finds them.
const ITEMS_PER_ROOM: int = 4
const DWELL_TIME: float = 0.8
const GHOST_LIMIT: float = 1.2
var rooms: Array = []
var room_idx: int = 0
var items: Array = []
var collected: int = 0
var nerve: int = 3
var battery: float = 100.0
var beam_pos: Vector2 = Vector2(640.0, 360.0)
var ghost_pos: Vector2 = Vector2(220.0, 260.0)
var ghost_target: Vector2 = Vector2(1000.0, 300.0)
var ghost_exposure: float = 0.0
var ghost_cooldown: float = 0.0
var battery_cell: Dictionary = {}
var state: String = "play"
var transition_t: float = -1.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Abandoned Mansion Flashlight", "tagline": "Find the heirlooms. Mind the ghost. Save the battery!", "howto": ["Drag to sweep your flashlight beam.", "Hold the light on an heirloom to collect it.", "Keep the ghost out of the beam or lose nerve.", "Find 4 heirlooms in each of the 3 rooms!"], "bg": Color(0.05, 0.06, 0.12), "accent": Color(0.99, 0.86, 0.45), "accent2": Color(0.62, 0.90, 1.0)}
func room_data() -> Array:
    return [
        {"name": "The Dusty Parlour", "wall": Color(0.16, 0.14, 0.26), "items": [
            {"name": "Ruby Brooch", "kind": "gem", "x": 210.0, "y": 300.0},
            {"name": "Silver Goblet", "kind": "goblet", "x": 470.0, "y": 470.0},
            {"name": "Pearl Locket", "kind": "locket", "x": 820.0, "y": 270.0},
            {"name": "Golden Key", "kind": "key", "x": 1080.0, "y": 480.0}],
        "cell": {"x": 650.0, "y": 520.0}, "ghost_speed": 42.0},
        {"name": "The Sunken Library", "wall": Color(0.12, 0.20, 0.24), "items": [
            {"name": "Emerald Ring", "kind": "gem", "x": 170.0, "y": 500.0},
            {"name": "Ivory Chess Queen", "kind": "queen", "x": 520.0, "y": 260.0},
            {"name": "Copper Compass", "kind": "compass", "x": 900.0, "y": 500.0},
            {"name": "Velvet Crown", "kind": "crown", "x": 1120.0, "y": 280.0}],
        "cell": {"x": 680.0, "y": 380.0}, "ghost_speed": 56.0},
        {"name": "The Widow's Bedroom", "wall": Color(0.24, 0.14, 0.24), "items": [
            {"name": "Sapphire Tiara", "kind": "crown", "x": 240.0, "y": 260.0},
            {"name": "Porcelain Vase", "kind": "vase", "x": 430.0, "y": 520.0},
            {"name": "Diamond Earring", "kind": "gem", "x": 760.0, "y": 300.0},
            {"name": "Music Box", "kind": "box", "x": 1090.0, "y": 520.0}],
        "cell": {"x": 620.0, "y": 470.0}, "ghost_speed": 70.0}
    ]
func beam_radius(battery_level: float) -> float:
    var t: float = clampf(battery_level, 0.0, 100.0) / 100.0
    return 84.0 + t * 112.0
func beam_contains(center: Vector2, radius: float, point: Vector2) -> bool:
    return center.distance_to(point) <= radius
func dwell_after(progress: float, delta: float, lit: bool) -> float:
    if lit:
        return progress + delta
    return maxf(0.0, progress - delta * 1.5)
func dwell_ready(progress: float) -> bool:
    return progress >= DWELL_TIME
func exposure_after(exposure: float, delta: float, ghost_lit: bool) -> float:
    if ghost_lit:
        return exposure + delta
    return maxf(0.0, exposure - delta * 0.8)
func nerve_after_hit(current_nerve: int) -> int:
    return maxi(0, current_nerve - 1)
func battery_after(current: float, delta: float) -> float:
    return maxf(0.0, current - delta * 1.05)
func battery_with_cell(current: float) -> float:
    return minf(100.0, current + 38.0)
func collect_points(room_number: int) -> int:
    return 120 + room_number * 40
func start_game() -> void:
    rooms = room_data()
    room_idx = 0
    nerve = 3
    battery = 100.0
    particles = []
    state = "play"
    transition_t = -1.0
    _start_room()
    msg = "Drag the beam. Hold light on heirlooms to take them."
    msg_t = 3.6
    _update_hud()
func _current() -> Dictionary:
    if rooms.is_empty():
        var all_rooms: Array = room_data()
        var first: Dictionary = all_rooms[0]
        return first
    var d: Dictionary = rooms[room_idx]
    return d
func _start_room() -> void:
    var d: Dictionary = _current()
    items = []
    var source: Array = d["items"]
    for entry in source:
        var item: Dictionary = entry
        items.append({"name": str(item["name"]), "kind": str(item["kind"]), "pos": Vector2(float(item["x"]), float(item["y"])), "taken": false, "dwell": 0.0})
    var cell: Dictionary = d["cell"]
    battery_cell = {"pos": Vector2(float(cell["x"]), float(cell["y"])), "taken": false, "dwell": 0.0}
    collected = 0
    beam_pos = Vector2(W * 0.5, top_pad + 300.0)
    ghost_pos = Vector2(180.0, top_pad + 170.0)
    ghost_target = Vector2(W - 180.0, top_pad + 220.0)
    ghost_exposure = 0.0
    ghost_cooldown = 1.2
    _update_hud()
func _play_rect() -> Rect2:
    return Rect2(40.0, top_pad + 108.0, W - 80.0, 392.0)
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROOM %d/3   HEIRLOOMS %d/%d   NERVE %d   BATTERY %d%%" % [room_idx + 1, collected, ITEMS_PER_ROOM, nerve, int(battery)])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-240.0, -40.0)), "t": 0.0, "col": col})
func _collect_item(index: int) -> void:
    var item: Dictionary = items[index]
    item["taken"] = true
    items[index] = item
    collected += 1
    var points: int = collect_points(room_idx)
    if ctx != null:
        ctx.add_score(points)
    _sfx("coin", 1.15)
    var pos: Vector2 = item["pos"]
    _burst(pos, Color(0.99, 0.86, 0.45), 24)
    msg = "%s recovered! %d of %d. +%d" % [str(item["name"]), collected, ITEMS_PER_ROOM, points]
    msg_t = 2.6
    if collected >= ITEMS_PER_ROOM:
        battery = minf(100.0, battery + 22.0)
        state = "celebrate"
        transition_t = 1.9
        _sfx("good", 1.1)
        msg = "Room cleared! Fresh batteries fitted (+22)."
        msg_t = 2.8
    _update_hud()
func _ghost_strikes() -> void:
    nerve = nerve_after_hit(nerve)
    ghost_exposure = 0.0
    ghost_cooldown = 2.4
    shake_t = 0.55
    _sfx("hurt", 0.75)
    _sfx("hit", 0.7)
    _burst(beam_pos, Color(0.80, 0.90, 1.0), 26)
    ghost_pos = Vector2(140.0 if beam_pos.x > W * 0.5 else W - 140.0, top_pad + 160.0)
    ghost_target = Vector2(W * 0.5, top_pad + 260.0)
    if nerve <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "YOUR NERVE BROKE - YOU FLED THE MANSION")
    else:
        msg = "The ghost lunged through your beam! Nerve %d left." % nerve
        msg_t = 3.0
    _update_hud()
func _next_room() -> void:
    transition_t = -1.0
    if room_idx >= rooms.size() - 1:
        state = "over"
        var bonus: int = nerve * 200 + int(battery) * 4
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.99, 0.86, 0.45), 46)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "ALL 12 HEIRLOOMS RECOVERED! BONUS +%d" % bonus)
        _update_hud()
        return
    room_idx += 1
    state = "play"
    _start_room()
    var d: Dictionary = _current()
    msg = "%s. The dark feels heavier here." % str(d["name"])
    msg_t = 3.2
    _sfx("power", 0.95)
    _update_hud()
func _move_ghost(delta: float) -> void:
    var d: Dictionary = _current()
    var speed: float = float(d["ghost_speed"])
    var to_target: Vector2 = ghost_target - ghost_pos
    if to_target.length() < 26.0:
        var rect: Rect2 = _play_rect()
        ghost_target = Vector2(rng.randf_range(rect.position.x + 90.0, rect.position.x + rect.size.x - 90.0), rng.randf_range(rect.position.y + 60.0, rect.position.y + rect.size.y - 70.0))
        to_target = ghost_target - ghost_pos
    var drift: Vector2 = Vector2.ZERO
    if room_idx >= 1:
        drift = (beam_pos - ghost_pos).normalized() * speed * 0.22
    ghost_pos += to_target.normalized() * speed * delta + drift * delta
    ghost_pos.y += sin(time * 2.6) * 16.0 * delta
    var bounds: Rect2 = _play_rect()
    ghost_pos.x = clampf(ghost_pos.x, bounds.position.x + 50.0, bounds.position.x + bounds.size.x - 50.0)
    ghost_pos.y = clampf(ghost_pos.y, bounds.position.y + 50.0, bounds.position.y + bounds.size.y - 50.0)
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if ghost_cooldown > 0.0:
        ghost_cooldown -= delta
    if state == "play":
        battery = battery_after(battery, delta)
        if battery <= 0.0:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "THE FLASHLIGHT DIED IN THE DARK")
            _update_hud()
        _move_ghost(delta)
        var radius: float = beam_radius(battery)
        for i in range(items.size()):
            var item: Dictionary = items[i]
            if bool(item["taken"]):
                continue
            var pos: Vector2 = item["pos"]
            var lit: bool = beam_contains(beam_pos, radius * 0.82, pos)
            item["dwell"] = dwell_after(float(item["dwell"]), delta, lit)
            items[i] = item
            if dwell_ready(float(item["dwell"])):
                _collect_item(i)
                break
        if state == "play" and not bool(battery_cell["taken"]):
            var cell_pos: Vector2 = battery_cell["pos"]
            var cell_lit: bool = beam_contains(beam_pos, radius * 0.82, cell_pos)
            battery_cell["dwell"] = dwell_after(float(battery_cell["dwell"]), delta, cell_lit)
            if dwell_ready(float(battery_cell["dwell"])):
                battery_cell["taken"] = true
                battery = battery_with_cell(battery)
                _sfx("power", 1.2)
                _burst(cell_pos, Color(0.55, 0.95, 0.62), 20)
                msg = "Spare battery fitted! Charge %d%%." % int(battery)
                msg_t = 2.4
                _update_hud()
        if state == "play" and ghost_cooldown <= 0.0:
            var ghost_lit: bool = beam_contains(beam_pos, radius * 0.62, ghost_pos)
            ghost_exposure = exposure_after(ghost_exposure, delta, ghost_lit)
            if ghost_exposure >= GHOST_LIMIT:
                _ghost_strikes()
        elif ghost_cooldown > 0.0:
            ghost_exposure = 0.0
        if int(time * 2.0) % 2 == 0:
            _update_hud()
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_room()
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 380.0 * delta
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
        var rect: Rect2 = _play_rect()
        beam_pos = Vector2(clampf(p.x, rect.position.x + 30.0, rect.position.x + rect.size.x - 30.0), clampf(p.y, rect.position.y + 30.0, rect.position.y + rect.size.y - 30.0))
        if is_press(event):
            _sfx("tap", 0.85)
func smoke_exercise() -> Dictionary:
    var data: Array = room_data()
    var data_ok: bool = data.size() == 3
    for i in range(data.size()):
        var room: Dictionary = data[i]
        var room_items: Array = room["items"]
        if room_items.size() != ITEMS_PER_ROOM:
            data_ok = false
        for entry in room_items:
            var item: Dictionary = entry
            var x: float = float(item["x"])
            var y: float = float(item["y"])
            if x < 90.0 or x > 1190.0 or y < 210.0 or y > 580.0:
                data_ok = false
    var beam_ok: bool = beam_contains(Vector2(100.0, 100.0), 50.0, Vector2(130.0, 140.0))
    beam_ok = beam_ok and not beam_contains(Vector2(100.0, 100.0), 50.0, Vector2(151.0, 100.0))
    beam_ok = beam_ok and absf(beam_radius(100.0) - 196.0) < 0.001
    beam_ok = beam_ok and absf(beam_radius(0.0) - 84.0) < 0.001
    var dwell_ok: bool = absf(dwell_after(0.5, 0.3, true) - 0.8) < 0.001 and dwell_ready(0.8)
    dwell_ok = dwell_ok and absf(dwell_after(0.5, 0.2, false) - 0.2) < 0.001
    var ghost_ok: bool = absf(exposure_after(1.0, 0.2, true) - 1.2) < 0.001
    ghost_ok = ghost_ok and nerve_after_hit(3) == 2 and nerve_after_hit(0) == 0
    var battery_ok: bool = absf(battery_after(50.0, 10.0) - 39.5) < 0.001
    battery_ok = battery_ok and battery_with_cell(80.0) == 100.0 and battery_with_cell(10.0) == 48.0
    var points_ok: bool = collect_points(0) == 120 and collect_points(2) == 200
    var ok: bool = data_ok and beam_ok and dwell_ok and ghost_ok and battery_ok and points_ok
    return {"ok": ok, "rooms": data.size(), "beam_r": beam_radius(100.0), "data_ok": data_ok}
func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var d: Dictionary = _current()
    var cards: Array = [
        [Rect2(40.0, y, 430.0, 44.0), str(d["name"]).to_upper(), Color(0.30, 0.24, 0.48, 0.97)],
        [Rect2(486.0, y, 300.0, 44.0), "HEIRLOOMS %d / %d" % [collected, ITEMS_PER_ROOM], Color(0.48, 0.36, 0.18, 0.97)],
        [Rect2(802.0, y, 438.0, 44.0), "", Color(0.16, 0.34, 0.42, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.45), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.99, 0.86, 0.45, 0.55), 13, 3)
        if str(e[1]) != "":
            txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 18.0)
    for i in range(3):
        var hx: float = 852.0 + float(i) * 42.0
        var heart_col: Color = Color(0.92, 0.36, 0.42) if i < nerve else Color(1, 1, 1, 0.22)
        circ(Vector2(hx - 8.0, y + 19.0), 10.0, heart_col)
        circ(Vector2(hx + 8.0, y + 19.0), 10.0, heart_col)
        var heart: PackedVector2Array = PackedVector2Array([Vector2(hx - 17.0, y + 22.0), Vector2(hx + 17.0, y + 22.0), Vector2(hx, y + 42.0)])
        draw_colored_polygon(heart, heart_col)
    var bar: Rect2 = Rect2(990.0, y + 13.0, 190.0, 20.0)
    rr(bar, Color(1, 1, 1, 0.20), 10)
    var fill_col: Color = Color(0.55, 0.95, 0.62) if battery > 30.0 else Color(0.95, 0.45, 0.35)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * clampf(battery, 0.0, 100.0) / 100.0, bar.size.y), fill_col, 10)
    rr_outline(bar, Color(1, 1, 1, 0.55), 10, 2)
    txt("%d%%" % int(battery), bar.position.x + 95.0, y + 29.0, 19, Color(0.10, 0.12, 0.16), 80.0)
func _draw_furniture(rect: Rect2, bright: float) -> void:
    var wall: Color = _current()["wall"]
    rr(rect, wall.darkened(0.35), 22)
    var floor_rect: Rect2 = Rect2(rect.position.x, rect.position.y + rect.size.y - 78.0, rect.size.x, 78.0)
    rr(floor_rect, Color(0.13, 0.10, 0.10), 18)
    for i in range(6):
        var wx: float = rect.position.x + 120.0 + float(i) * 190.0
        var win: Rect2 = Rect2(wx, rect.position.y + 36.0, 104.0, 150.0)
        rr(win, Color(0.10, 0.14, 0.28), 10)
        rr_outline(win, Color(0.30, 0.28, 0.36), 10, 4)
        draw_line(Vector2(wx + 52.0, win.position.y), Vector2(wx + 52.0, win.position.y + 150.0), Color(0.30, 0.28, 0.36), 4.0)
        circ(Vector2(wx + 76.0, win.position.y + 34.0), 13.0, Color(0.88, 0.90, 0.96, 0.55))
    var sil: Color = Color(0.07, 0.07, 0.12)
    rr(Rect2(rect.position.x + 70.0, rect.position.y + 250.0, 240.0, 96.0), sil, 16)
    rr(Rect2(rect.position.x + 70.0, rect.position.y + 214.0, 240.0, 52.0), sil, 16)
    rr(Rect2(rect.position.x + 420.0, rect.position.y + 190.0, 150.0, 156.0), sil, 12)
    for shelf in range(3):
        rr(Rect2(rect.position.x + 436.0, rect.position.y + 212.0 + float(shelf) * 46.0, 118.0, 10.0), Color(0.16, 0.14, 0.20), 4)
    rr(Rect2(rect.position.x + 700.0, rect.position.y + 262.0, 300.0, 84.0), sil, 14)
    rr(Rect2(rect.position.x + 1040.0, rect.position.y + 180.0, 110.0, 166.0), sil, 12)
    circ(Vector2(rect.position.x + 1095.0, rect.position.y + 226.0), 34.0, Color(0.14, 0.13, 0.18))
    if bright > 0.0:
        circ(beam_pos, beam_radius(battery), Color(0.99, 0.88, 0.52, 0.10 * bright))
        circ(beam_pos, beam_radius(battery) * 0.72, Color(0.99, 0.90, 0.60, 0.13 * bright))
        circ(beam_pos, beam_radius(battery) * 0.44, Color(1.0, 0.94, 0.72, 0.16 * bright))
        ring(beam_pos, beam_radius(battery), Color(0.99, 0.88, 0.52, 0.35 * bright), 3.0)
func _draw_item_art(kind: String, pos: Vector2, alpha: float, scale_f: float) -> void:
    var gold: Color = Color(0.99, 0.82, 0.38, alpha)
    var gem_col: Color = Color(0.92, 0.30, 0.42, alpha)
    if kind == "gem":
        var pts: PackedVector2Array = PackedVector2Array([pos + Vector2(0.0, -26.0) * scale_f, pos + Vector2(22.0, -6.0) * scale_f, pos + Vector2(0.0, 28.0) * scale_f, pos + Vector2(-22.0, -6.0) * scale_f])
        draw_colored_polygon(pts, gem_col)
        draw_line(pos + Vector2(-22.0, -6.0) * scale_f, pos + Vector2(22.0, -6.0) * scale_f, Color(1, 1, 1, alpha * 0.8), 3.0)
        circ(pos + Vector2(-7.0, -12.0) * scale_f, 5.0 * scale_f, Color(1, 1, 1, alpha * 0.9))
    elif kind == "goblet":
        var cup: PackedVector2Array = PackedVector2Array([pos + Vector2(-22.0, -26.0) * scale_f, pos + Vector2(22.0, -26.0) * scale_f, pos + Vector2(13.0, 8.0) * scale_f, pos + Vector2(-13.0, 8.0) * scale_f])
        draw_colored_polygon(cup, Color(0.82, 0.86, 0.92, alpha))
        draw_line(pos + Vector2(0.0, 8.0) * scale_f, pos + Vector2(0.0, 24.0) * scale_f, Color(0.82, 0.86, 0.92, alpha), 7.0 * scale_f)
        rr(Rect2(pos.x - 20.0 * scale_f, pos.y + 22.0 * scale_f, 40.0 * scale_f, 8.0 * scale_f), Color(0.82, 0.86, 0.92, alpha), 4)
    elif kind == "locket" or kind == "compass":
        ring(pos, 23.0 * scale_f, gold, 7.0 * scale_f)
        circ(pos, 15.0 * scale_f, Color(0.95, 0.90, 0.80, alpha))
        star(pos, 11.0 * scale_f, gem_col)
    elif kind == "key":
        ring(pos + Vector2(-16.0, 0.0) * scale_f, 15.0 * scale_f, gold, 7.0 * scale_f)
        draw_line(pos + Vector2(-2.0, 0.0) * scale_f, pos + Vector2(30.0, 0.0) * scale_f, gold, 8.0 * scale_f)
        draw_line(pos + Vector2(20.0, 0.0) * scale_f, pos + Vector2(20.0, 15.0) * scale_f, gold, 7.0 * scale_f)
        draw_line(pos + Vector2(30.0, 0.0) * scale_f, pos + Vector2(30.0, 18.0) * scale_f, gold, 7.0 * scale_f)
    elif kind == "crown":
        var crown: PackedVector2Array = PackedVector2Array([pos + Vector2(-28.0, 20.0) * scale_f, pos + Vector2(-28.0, -14.0) * scale_f, pos + Vector2(-12.0, 2.0) * scale_f, pos + Vector2(0.0, -26.0) * scale_f, pos + Vector2(12.0, 2.0) * scale_f, pos + Vector2(28.0, -14.0) * scale_f, pos + Vector2(28.0, 20.0) * scale_f])
        draw_colored_polygon(crown, gold)
        circ(pos + Vector2(0.0, 8.0) * scale_f, 7.0 * scale_f, gem_col)
    elif kind == "vase":
        var vase: PackedVector2Array = PackedVector2Array([pos + Vector2(-12.0, -28.0) * scale_f, pos + Vector2(12.0, -28.0) * scale_f, pos + Vector2(24.0, 4.0) * scale_f, pos + Vector2(14.0, 28.0) * scale_f, pos + Vector2(-14.0, 28.0) * scale_f, pos + Vector2(-24.0, 4.0) * scale_f])
        draw_colored_polygon(vase, Color(0.62, 0.82, 0.96, alpha))
        ring(pos + Vector2(0.0, 2.0) * scale_f, 15.0 * scale_f, Color(0.30, 0.52, 0.82, alpha), 4.0)
    elif kind == "queen":
        circ(pos + Vector2(0.0, -24.0) * scale_f, 11.0 * scale_f, Color(0.95, 0.92, 0.86, alpha))
        var gown: PackedVector2Array = PackedVector2Array([pos + Vector2(-22.0, 28.0) * scale_f, pos + Vector2(22.0, 28.0) * scale_f, pos + Vector2(10.0, -12.0) * scale_f, pos + Vector2(-10.0, -12.0) * scale_f])
        draw_colored_polygon(gown, Color(0.95, 0.92, 0.86, alpha))
        star(pos + Vector2(0.0, -38.0) * scale_f, 9.0 * scale_f, gold)
    else:
        rr(Rect2(pos.x - 28.0 * scale_f, pos.y - 18.0 * scale_f, 56.0 * scale_f, 38.0 * scale_f), Color(0.62, 0.36, 0.24, alpha), 7)
        rr(Rect2(pos.x - 28.0 * scale_f, pos.y - 18.0 * scale_f, 56.0 * scale_f, 12.0 * scale_f), gold, 6)
        circ(pos, 8.0 * scale_f, gem_col)
func _draw_ghost() -> void:
    var dist: float = beam_pos.distance_to(ghost_pos)
    var radius: float = beam_radius(battery)
    var alpha: float = 0.16
    if dist < radius:
        alpha = clampf(0.95 - dist / radius * 0.55, 0.35, 0.95)
    if ghost_cooldown > 0.0:
        alpha *= 0.45
    var bob: float = sin(time * 3.4) * 6.0
    var c: Vector2 = ghost_pos + Vector2(0.0, bob)
    var body_col: Color = Color(0.86, 0.92, 1.0, alpha)
    circ(c + Vector2(0.0, -22.0), 34.0, body_col)
    rr(Rect2(c.x - 34.0, c.y - 24.0, 68.0, 62.0), body_col, 16)
    for i in range(4):
        var wx: float = c.x - 25.0 + float(i) * 17.0
        circ(Vector2(wx, c.y + 40.0 + sin(time * 6.0 + float(i) * 1.6) * 4.0), 10.0, body_col)
    circ(c + Vector2(-13.0, -26.0), 6.0, Color(0.10, 0.12, 0.24, alpha))
    circ(c + Vector2(13.0, -26.0), 6.0, Color(0.10, 0.12, 0.24, alpha))
    circ(c + Vector2(0.0, -6.0), 8.0, Color(0.10, 0.12, 0.24, alpha * 0.85))
    circ(c + Vector2(-42.0, 2.0), 13.0, body_col)
    circ(c + Vector2(42.0, 2.0), 13.0, body_col)
    if ghost_exposure > 0.05 and ghost_cooldown <= 0.0:
        var frac: float = clampf(ghost_exposure / GHOST_LIMIT, 0.0, 1.0)
        ring(c + Vector2(0.0, -14.0), 52.0, Color(1, 1, 1, 0.25), 6.0)
        draw_arc(c + Vector2(0.0, -14.0), 52.0, -PI * 0.5, -PI * 0.5 + frac * TAU, 40, Color(0.95, 0.40, 0.38), 7.0, true)
        txt("MOVE THE BEAM!", c.x, c.y - 84.0, 24, Color(0.99, 0.62, 0.55), 260.0)
func _draw_scene() -> void:
    var rect: Rect2 = _play_rect()
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 72.0) * 6.0 * shake_t
    var shifted: Rect2 = Rect2(rect.position.x + shake, rect.position.y, rect.size.x, rect.size.y)
    rr(Rect2(shifted.position.x, shifted.position.y + 7.0, shifted.size.x, shifted.size.y), Color(0, 0, 0, 0.55), 24)
    _draw_furniture(shifted, 1.0)
    rr_outline(shifted, Color(0.99, 0.86, 0.45, 0.40), 24, 3)
    var radius: float = beam_radius(battery)
    for i in range(items.size()):
        var item: Dictionary = items[i]
        if bool(item["taken"]):
            continue
        var pos: Vector2 = item["pos"]
        pos.x += shake
        var dist: float = beam_pos.distance_to(pos)
        var alpha: float = 0.10
        if dist < radius:
            alpha = clampf(1.05 - dist / radius * 0.75, 0.30, 1.0)
        var sparkle: float = 0.5 + sin(time * 4.0 + float(i) * 1.9) * 0.5
        if dist < radius:
            star(pos + Vector2(24.0, -28.0), 9.0 + sparkle * 5.0, Color(0.99, 0.90, 0.55, alpha))
        _draw_item_art(str(item["kind"]), pos, alpha, 1.0)
        var dwell: float = float(item["dwell"])
        if dwell > 0.03:
            ring(pos, 42.0, Color(1, 1, 1, 0.30), 6.0)
            draw_arc(pos, 42.0, -PI * 0.5, -PI * 0.5 + clampf(dwell / DWELL_TIME, 0.0, 1.0) * TAU, 40, Color(0.62, 0.98, 0.72), 7.0, true)
            txt(str(item["name"]), pos.x, pos.y + 62.0, 22, Color.WHITE, 240.0)
    if not bool(battery_cell["taken"]):
        var cell_pos: Vector2 = battery_cell["pos"]
        cell_pos.x += shake
        var cell_dist: float = beam_pos.distance_to(cell_pos)
        var cell_alpha: float = 0.12
        if cell_dist < radius:
            cell_alpha = clampf(1.05 - cell_dist / radius * 0.75, 0.30, 1.0)
        rr(Rect2(cell_pos.x - 16.0, cell_pos.y - 26.0, 32.0, 52.0), Color(0.30, 0.78, 0.42, cell_alpha), 8)
        rr(Rect2(cell_pos.x - 8.0, cell_pos.y - 34.0, 16.0, 9.0), Color(0.80, 0.84, 0.88, cell_alpha), 3)
        txt("+", cell_pos.x, cell_pos.y + 10.0, 32, Color(1, 1, 1, cell_alpha), 40.0)
        var cell_dwell: float = float(battery_cell["dwell"])
        if cell_dwell > 0.03:
            draw_arc(cell_pos, 42.0, -PI * 0.5, -PI * 0.5 + clampf(cell_dwell / DWELL_TIME, 0.0, 1.0) * TAU, 40, Color(0.55, 0.95, 0.62), 7.0, true)
            txt("BATTERY", cell_pos.x, cell_pos.y + 62.0, 21, Color(0.72, 0.98, 0.78), 180.0)
    _draw_ghost()
    var torch: Vector2 = Vector2(W * 0.5, H - 132.0)
    draw_line(torch + Vector2(0.0, -18.0), beam_pos, Color(0.99, 0.90, 0.58, 0.14), 26.0)
    rr(Rect2(torch.x - 17.0, torch.y - 30.0, 34.0, 58.0), Color(0.30, 0.32, 0.40), 10)
    rr(Rect2(torch.x - 23.0, torch.y - 44.0, 46.0, 20.0), Color(0.99, 0.86, 0.45), 8)
    circ(beam_pos, 7.0, Color(1.0, 0.96, 0.80, 0.9))
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.11, 0.24), Color(0.03, 0.03, 0.08))
    for i in range(22):
        var px: float = 40.0 + float((i * 173) % 1200)
        var py: float = top_pad - 58.0 + float((i * 37) % 44)
        var twinkle: float = 0.35 + sin(time * 2.4 + float(i) * 1.4) * 0.30
        circ(Vector2(px, py), 3.0, Color(1, 1, 1, twinkle))
    circ(Vector2(W - 92.0, top_pad - 34.0), 24.0, Color(0.92, 0.93, 0.98, 0.9))
    circ(Vector2(W - 102.0, top_pad - 42.0), 20.0, Color(0.10, 0.11, 0.24))
    txt("ABANDONED MANSION FLASHLIGHT", W * 0.5, top_pad + 38.0, 37, Color.WHITE, W - 180.0)
    _draw_cards()
    _draw_scene()
    for i in range(3):
        var cx: float = 120.0 + float(i) * 54.0
        var done: bool = i < room_idx or state == "over"
        var col: Color = Color(0.99, 0.86, 0.45) if done else Color(1, 1, 1, 0.28)
        if i == room_idx and state != "over":
            col = Color(0.62, 0.90, 1.0)
        star(Vector2(cx, H - 132.0), 15.0, col)
    txt("drag the beam - hold light to collect", W - 250.0, H - 122.0, 23, Color(0.86, 0.90, 1.0), 460.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.10, 0.11, 0.26, 0.97), 14)
    rr_outline(pill, Color(0.99, 0.86, 0.45, 0.60), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Heirlooms glint when the beam finds them."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
