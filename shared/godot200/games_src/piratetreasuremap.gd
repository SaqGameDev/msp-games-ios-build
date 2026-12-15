extends "res://scripts/game_base.gd"
## Pirate Treasure Map - landscape deduction adventure.
## Three islands, an 8x5 grid each. Landmark clues give a
## compass direction and step count to the buried chest.
## Eight digs per island; find the chest on 2 of 3 islands.

const COLS: int = 8
const ROWS: int = 5
const DIGS_PER_ISLAND: int = 8

var islands: Array = []
var island_idx: int = 0
var dug: Array = []
var digs_left: int = DIGS_PER_ISLAND
var prev_dist: int = -1
var found_count: int = 0
var state: String = "play"
var transition_t: float = -1.0
var last_dig: Vector2i = Vector2i(-1, -1)
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Pirate Treasure Map", "tagline": "Follow the clues, dig up the gold!", "howto": ["Read the landmark clues on the right of the map.", "Tap a sand square to dig - you have 8 digs per island.", "Misses tell you warmer or colder, and steps away.", "Find the chest on 2 of 3 islands to win!"], "bg": Color(0.08, 0.30, 0.42), "accent": Color(0.98, 0.80, 0.32), "accent2": Color(0.96, 0.55, 0.35)}

func island_data() -> Array:
    return [
        {"name": "Palm Cove", "treasure": Vector2i(6, 1), "landmarks": [
            {"name": "Palm Tree", "pos": Vector2i(1, 1), "kind": "palm"},
            {"name": "Skull Rock", "pos": Vector2i(6, 4), "kind": "rock"},
            {"name": "Old Wreck", "pos": Vector2i(2, 4), "kind": "wreck"}
        ]},
        {"name": "Volcano Isle", "treasure": Vector2i(2, 3), "landmarks": [
            {"name": "Volcano", "pos": Vector2i(5, 1), "kind": "volcano"},
            {"name": "Palm Tree", "pos": Vector2i(1, 0), "kind": "palm"},
            {"name": "Skull Rock", "pos": Vector2i(6, 4), "kind": "rock"}
        ]},
        {"name": "Turtle Bay", "treasure": Vector2i(5, 4), "landmarks": [
            {"name": "Old Wreck", "pos": Vector2i(1, 2), "kind": "wreck"},
            {"name": "Volcano", "pos": Vector2i(7, 0), "kind": "volcano"},
            {"name": "Palm Tree", "pos": Vector2i(3, 1), "kind": "palm"}
        ]}
    ]

func manhattan(a: Vector2i, b: Vector2i) -> int:
    return absi(a.x - b.x) + absi(a.y - b.y)

func compass_dir(dx: int, dy: int) -> String:
    if dx == 0 and dy == 0:
        return "right here"
    var ns: String = ""
    var ew: String = ""
    if dy < 0:
        ns = "north"
    elif dy > 0:
        ns = "south"
    if dx > 0:
        ew = "east"
    elif dx < 0:
        ew = "west"
    if ns != "" and ew != "":
        return ns + ew
    if ns != "":
        return ns
    return ew

func clue_for(landmark_name: String, from_pos: Vector2i, treasure: Vector2i) -> String:
    var dx: int = treasure.x - from_pos.x
    var dy: int = treasure.y - from_pos.y
    var steps: int = manhattan(from_pos, treasure)
    return "%d steps %s of the %s" % [steps, compass_dir(dx, dy), landmark_name]

func warmth(prev: int, now_dist: int) -> String:
    if prev < 0:
        return "first dig"
    if now_dist < prev:
        return "warmer"
    if now_dist > prev:
        return "colder"
    return "same warmth"

func dig_points(digs_remaining: int) -> int:
    return 200 + maxi(0, digs_remaining) * 50

func cell_index(col: int, row: int) -> int:
    return row * COLS + col

func start_game() -> void:
    islands = island_data()
    island_idx = 0
    found_count = 0
    state = "play"
    transition_t = -1.0
    particles = []
    shake_t = 0.0
    _start_island()
    msg = "Island 1: Palm Cove. Read the clues, then dig!"
    msg_t = 3.6
    _update_hud()

func _island() -> Dictionary:
    if islands.is_empty():
        return {"name": "", "treasure": Vector2i(0, 0), "landmarks": []}
    var d: Dictionary = islands[island_idx]
    return d

func _treasure() -> Vector2i:
    var d: Dictionary = _island()
    var t: Vector2i = d["treasure"]
    return t

func _start_island() -> void:
    dug = []
    for i in range(COLS * ROWS):
        dug.append(0)
    digs_left = DIGS_PER_ISLAND
    prev_dist = -1
    last_dig = Vector2i(-1, -1)
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ISLAND %d/3   DIGS %d   CHESTS %d/3" % [island_idx + 1, digs_left, found_count])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-320.0, -80.0)), "t": 0.0, "col": col})

func _grid_origin() -> Vector2:
    return Vector2(64.0, top_pad + 118.0)

func _cell_size() -> Vector2:
    return Vector2(84.0, 76.0)

func _cell_rect(col: int, row: int) -> Rect2:
    var o: Vector2 = _grid_origin()
    var s: Vector2 = _cell_size()
    return Rect2(o.x + float(col) * s.x, o.y + float(row) * s.y, s.x, s.y)

func _landmark_at(col: int, row: int) -> Dictionary:
    var d: Dictionary = _island()
    var marks: Array = d["landmarks"]
    for entry in marks:
        var m: Dictionary = entry
        var pos: Vector2i = m["pos"]
        if pos.x == col and pos.y == row:
            return m
    return {}

func _dig(col: int, row: int) -> void:
    var idx: int = cell_index(col, row)
    if int(dug[idx]) != 0:
        msg = "Already dug there, matey. Pick fresh sand!"
        msg_t = 2.0
        _sfx("tap", 0.75)
        return
    var mark: Dictionary = _landmark_at(col, row)
    if not mark.is_empty():
        msg = "No digging under the %s - clues point elsewhere!" % str(mark["name"])
        msg_t = 2.2
        _sfx("tap", 0.8)
        return
    digs_left -= 1
    last_dig = Vector2i(col, row)
    var treasure: Vector2i = _treasure()
    var rect: Rect2 = _cell_rect(col, row)
    if col == treasure.x and row == treasure.y:
        dug[idx] = 2
        found_count += 1
        var points: int = dig_points(digs_left)
        state = "celebrate"
        transition_t = 2.4
        _sfx("coin", 1.2)
        _sfx("good", 1.1)
        _burst(rect.get_center(), Color(0.98, 0.82, 0.35), 40)
        if ctx != null:
            ctx.add_score(points)
        msg = "TREASURE! Chest found with %d digs to spare. +%d" % [digs_left, points]
        msg_t = 3.0
        _update_hud()
        return
    dug[idx] = 1
    var dist: int = manhattan(Vector2i(col, row), treasure)
    var warm: String = warmth(prev_dist, dist)
    prev_dist = dist
    shake_t = 0.30
    _sfx("hit", 0.7)
    _burst(rect.get_center(), Color(0.92, 0.80, 0.55), 10)
    if digs_left <= 0:
        state = "celebrate"
        transition_t = 2.6
        _sfx("bad", 0.8)
        msg = "Out of digs! The chest was %d steps away..." % dist
        msg_t = 3.0
        _update_hud()
        return
    if warm == "first dig":
        msg = "Empty sand. The chest is %d steps from here." % dist
    elif warm == "warmer":
        msg = "WARMER! Only %d steps away now. %d digs left." % [dist, digs_left]
        _sfx("pop", 1.15)
    elif warm == "colder":
        msg = "Colder... %d steps away. %d digs left." % [dist, digs_left]
    else:
        msg = "Same warmth - %d steps away. %d digs left." % [dist, digs_left]
    msg_t = 2.8
    _update_hud()

func _next_island() -> void:
    transition_t = -1.0
    if island_idx >= islands.size() - 1:
        state = "over"
        if found_count >= 2:
            _sfx("win")
            _burst(Vector2(W * 0.4, top_pad + 300.0), Color(0.98, 0.82, 0.35), 46)
            if ctx != null:
                ctx.add_score(found_count * 250)
                ctx.end_game(true, "CAPTAIN OF %d CHESTS - RICH!" % found_count)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "ONLY %d OF 3 CHESTS FOUND" % found_count)
        _update_hud()
        return
    island_idx += 1
    state = "play"
    _start_island()
    var d: Dictionary = _island()
    msg = "Island %d: %s. New clues, fresh sand!" % [island_idx + 1, str(d["name"])]
    msg_t = 3.2
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_island()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 460.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        var o: Vector2 = _grid_origin()
        var s: Vector2 = _cell_size()
        var col: int = int(floor((p.x - o.x) / s.x))
        var row: int = int(floor((p.y - o.y) / s.y))
        if col >= 0 and col < COLS and row >= 0 and row < ROWS:
            _dig(col, row)

func smoke_exercise() -> Dictionary:
    var data: Array = island_data()
    var shape_ok: bool = data.size() == 3
    for entry in data:
        var d: Dictionary = entry
        var marks: Array = d["landmarks"]
        var t: Vector2i = d["treasure"]
        if marks.size() != 3:
            shape_ok = false
        if t.x < 0 or t.x >= COLS or t.y < 0 or t.y >= ROWS:
            shape_ok = false
        for m_entry in marks:
            var m: Dictionary = m_entry
            var pos: Vector2i = m["pos"]
            if pos == t:
                shape_ok = false
    var dist_ok: bool = manhattan(Vector2i(1, 1), Vector2i(6, 1)) == 5
    dist_ok = dist_ok and manhattan(Vector2i(2, 3), Vector2i(2, 3)) == 0
    dist_ok = dist_ok and manhattan(Vector2i(0, 4), Vector2i(7, 0)) == 11
    var dir_ok: bool = compass_dir(1, 0) == "east" and compass_dir(-1, 0) == "west"
    dir_ok = dir_ok and compass_dir(0, -1) == "north" and compass_dir(0, 1) == "south"
    dir_ok = dir_ok and compass_dir(2, -1) == "northeast" and compass_dir(-2, -1) == "northwest"
    dir_ok = dir_ok and compass_dir(2, 3) == "southeast" and compass_dir(-2, 3) == "southwest"
    dir_ok = dir_ok and compass_dir(0, 0) == "right here"
    var clue_ok: bool = clue_for("Palm Tree", Vector2i(1, 1), Vector2i(6, 1)) == "5 steps east of the Palm Tree"
    clue_ok = clue_ok and clue_for("Volcano", Vector2i(5, 1), Vector2i(2, 3)) == "5 steps southwest of the Volcano"
    var warm_ok: bool = warmth(-1, 4) == "first dig" and warmth(5, 3) == "warmer"
    warm_ok = warm_ok and warmth(3, 5) == "colder" and warmth(4, 4) == "same warmth"
    var points_ok: bool = dig_points(7) == 550 and dig_points(0) == 200 and dig_points(-2) == 200
    var idx_ok: bool = cell_index(0, 0) == 0 and cell_index(7, 4) == 39 and cell_index(3, 2) == 19
    var ok: bool = shape_ok and dist_ok and dir_ok and clue_ok
    ok = ok and warm_ok and points_ok and idx_ok
    return {"ok": ok, "islands": data.size(), "clue": clue_for("Palm Tree", Vector2i(1, 1), Vector2i(6, 1)), "points": dig_points(7)}

func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var d: Dictionary = _island()
    var cards: Array = [
        [Rect2(56.0, y, 360.0, 46.0), str(d["name"]).to_upper(), Color(0.16, 0.42, 0.46, 0.97)],
        [Rect2(432.0, y, 250.0, 46.0), "DIGS LEFT %d" % digs_left, Color(0.62, 0.38, 0.18, 0.97)],
        [Rect2(698.0, y, 250.0, 46.0), "CHESTS %d / 3" % found_count, Color(0.55, 0.24, 0.34, 0.97)],
        [Rect2(964.0, y, 260.0, 46.0), "ISLAND %d OF 3" % (island_idx + 1), Color(0.24, 0.34, 0.58, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)

func _draw_landmark(kind: String, c: Vector2) -> void:
    if kind == "palm":
        draw_line(c + Vector2(0.0, 26.0), c + Vector2(6.0, -14.0), Color(0.45, 0.32, 0.20), 9.0)
        for i in range(5):
            var ang: float = -2.7 + float(i) * 0.62 + sin(time * 2.0 + float(i)) * 0.05
            var tip: Vector2 = c + Vector2(6.0, -16.0) + Vector2(cos(ang), sin(ang)) * 34.0
            draw_line(c + Vector2(6.0, -16.0), tip, Color(0.24, 0.66, 0.34), 7.0)
        circ(c + Vector2(0.0, -10.0), 7.0, Color(0.55, 0.38, 0.22))
        circ(c + Vector2(13.0, -8.0), 7.0, Color(0.55, 0.38, 0.22))
    elif kind == "rock":
        var pts: PackedVector2Array = PackedVector2Array([c + Vector2(-30.0, 24.0), c + Vector2(-22.0, -18.0), c + Vector2(4.0, -30.0), c + Vector2(30.0, -8.0), c + Vector2(26.0, 24.0)])
        draw_colored_polygon(pts, Color(0.52, 0.54, 0.60))
        circ(c + Vector2(-8.0, -4.0), 8.0, Color(0.20, 0.20, 0.26))
        circ(c + Vector2(13.0, -4.0), 8.0, Color(0.20, 0.20, 0.26))
        rr(Rect2(c.x - 10.0, c.y + 8.0, 22.0, 8.0), Color(0.20, 0.20, 0.26), 4)
    elif kind == "volcano":
        var pts2: PackedVector2Array = PackedVector2Array([c + Vector2(-36.0, 26.0), c + Vector2(-12.0, -24.0), c + Vector2(12.0, -24.0), c + Vector2(36.0, 26.0)])
        draw_colored_polygon(pts2, Color(0.42, 0.34, 0.36))
        rr(Rect2(c.x - 14.0, c.y - 30.0, 28.0, 12.0), Color(0.92, 0.42, 0.20), 5)
        draw_line(c + Vector2(0.0, -20.0), c + Vector2(-8.0, 16.0), Color(0.96, 0.55, 0.22), 6.0)
        circ(c + Vector2(-6.0, -42.0 + sin(time * 3.0) * 3.0), 8.0, Color(1, 1, 1, 0.55))
        circ(c + Vector2(8.0, -52.0 + cos(time * 2.4) * 3.0), 10.0, Color(1, 1, 1, 0.40))
    else:
        var hull: PackedVector2Array = PackedVector2Array([c + Vector2(-34.0, 8.0), c + Vector2(34.0, 8.0), c + Vector2(22.0, 26.0), c + Vector2(-22.0, 26.0)])
        draw_colored_polygon(hull, Color(0.50, 0.34, 0.22))
        draw_line(c + Vector2(0.0, 8.0), c + Vector2(-4.0, -34.0), Color(0.40, 0.28, 0.18), 7.0)
        var sail: PackedVector2Array = PackedVector2Array([c + Vector2(-4.0, -34.0), c + Vector2(24.0, -10.0), c + Vector2(-2.0, -8.0)])
        draw_colored_polygon(sail, Color(0.94, 0.90, 0.80))
        circ(c + Vector2(8.0, -18.0), 6.0, Color(0.25, 0.22, 0.28))

func _draw_chest(c: Vector2, open_lid: bool) -> void:
    rr(Rect2(c.x - 30.0, c.y - 6.0, 60.0, 34.0), Color(0.52, 0.34, 0.20), 7)
    rr_outline(Rect2(c.x - 30.0, c.y - 6.0, 60.0, 34.0), Color(0.32, 0.20, 0.12), 7, 3)
    if open_lid:
        rr(Rect2(c.x - 30.0, c.y - 34.0, 60.0, 18.0), Color(0.62, 0.40, 0.24), 7)
        for i in range(5):
            circ(c + Vector2(-20.0 + float(i) * 10.0, -10.0), 8.0, Color(0.98, 0.82, 0.35))
        star(c + Vector2(0.0, -30.0), 12.0, Color(1, 1, 1, 0.90), time * 2.0)
    else:
        rr(Rect2(c.x - 30.0, c.y - 22.0, 60.0, 18.0), Color(0.62, 0.40, 0.24), 8)
    rr(Rect2(c.x - 8.0, c.y - 12.0, 16.0, 20.0), Color(0.98, 0.80, 0.32), 4)
    circ(c + Vector2(0.0, -2.0), 4.0, Color(0.40, 0.28, 0.12))

func _draw_grid() -> void:
    var o: Vector2 = _grid_origin()
    var s: Vector2 = _cell_size()
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 4.0 * shake_t
    var frame: Rect2 = Rect2(o.x - 18.0 + shake, o.y - 18.0, s.x * float(COLS) + 36.0, s.y * float(ROWS) + 36.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.40), 26)
    rr(frame, Color(0.94, 0.82, 0.56), 26)
    rr_outline(frame, Color(0.62, 0.44, 0.24), 26, 5)
    var treasure: Vector2i = _treasure()
    for row in range(ROWS):
        for col in range(COLS):
            var rect: Rect2 = _cell_rect(col, row)
            rect.position.x += shake
            var inner: Rect2 = rect.grow(-3.0)
            var sand: Color = Color(0.96, 0.86, 0.62) if (col + row) % 2 == 0 else Color(0.92, 0.79, 0.53)
            rr(inner, sand, 10)
            circ(inner.position + Vector2(16.0, 15.0), 3.5, Color(0.80, 0.64, 0.38, 0.70))
            circ(inner.position + Vector2(inner.size.x - 18.0, inner.size.y - 14.0), 3.0, Color(0.80, 0.64, 0.38, 0.60))
            var idx: int = cell_index(col, row)
            var mark: Dictionary = _landmark_at(col, row)
            if not mark.is_empty():
                _draw_landmark(str(mark["kind"]), inner.get_center())
            if int(dug[idx]) == 1:
                var c: Vector2 = inner.get_center()
                circ(c, 24.0, Color(0.55, 0.40, 0.26))
                circ(c + Vector2(0.0, -4.0), 18.0, Color(0.38, 0.27, 0.18))
                draw_line(c + Vector2(-13.0, -13.0), c + Vector2(13.0, 13.0), Color(0.85, 0.30, 0.26), 5.0)
                draw_line(c + Vector2(13.0, -13.0), c + Vector2(-13.0, 13.0), Color(0.85, 0.30, 0.26), 5.0)
            if int(dug[idx]) == 2:
                _draw_chest(inner.get_center(), true)
            if state == "celebrate" and col == treasure.x and row == treasure.y and int(dug[idx]) == 0:
                _draw_chest(inner.get_center(), false)
                ring(inner.get_center(), 34.0 + sin(time * 5.0) * 4.0, Color(0.85, 0.30, 0.26), 4.0)
            if last_dig.x == col and last_dig.y == row and state == "play":
                rr_outline(inner, Color(0.85, 0.30, 0.26, 0.80), 10, 4)

func _draw_clue_panel() -> void:
    var panel: Rect2 = Rect2(796.0, top_pad + 118.0, 428.0, 398.0)
    rr(Rect2(panel.position.x, panel.position.y + 7.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.40), 24)
    rr(panel, Color(0.96, 0.88, 0.68), 24)
    rr_outline(panel, Color(0.62, 0.44, 0.24), 24, 5)
    txt("CAPTAIN'S CLUES", panel.position.x + panel.size.x * 0.5, panel.position.y + 48.0, 32, Color(0.36, 0.24, 0.14), panel.size.x - 40.0)
    draw_line(Vector2(panel.position.x + 36.0, panel.position.y + 66.0), Vector2(panel.position.x + panel.size.x - 36.0, panel.position.y + 66.0), Color(0.62, 0.44, 0.24, 0.70), 3.0)
    var d: Dictionary = _island()
    var marks: Array = d["landmarks"]
    var treasure: Vector2i = _treasure()
    for i in range(marks.size()):
        var m: Dictionary = marks[i]
        var pos: Vector2i = m["pos"]
        var cy: float = panel.position.y + 118.0 + float(i) * 82.0
        circ(Vector2(panel.position.x + 52.0, cy - 8.0), 24.0, Color(0.62, 0.44, 0.24))
        txt(str(i + 1), panel.position.x + 52.0, cy, 28, Color.WHITE, 44.0)
        txt_left(str(m["name"]), panel.position.x + 92.0, cy - 12.0, 27, Color(0.36, 0.24, 0.14))
        txt_left(clue_for(str(m["name"]), pos, treasure), panel.position.x + 92.0, cy + 22.0, 23, Color(0.48, 0.36, 0.22))
    var compass_c: Vector2 = Vector2(panel.position.x + 72.0, panel.position.y + 352.0)
    circ(compass_c, 34.0, Color(0.98, 0.94, 0.82))
    ring(compass_c, 34.0, Color(0.62, 0.44, 0.24), 4.0)
    var needle_ang: float = sin(time * 1.4) * 0.35 - PI * 0.5
    draw_line(compass_c, compass_c + Vector2(cos(needle_ang), sin(needle_ang)) * 28.0, Color(0.85, 0.30, 0.26), 5.0)
    draw_line(compass_c, compass_c - Vector2(cos(needle_ang), sin(needle_ang)) * 22.0, Color(0.36, 0.24, 0.14), 5.0)
    txt("N", compass_c.x, compass_c.y - 42.0, 22, Color(0.36, 0.24, 0.14), 40.0)
    txt_left("Steps count up, down,", panel.position.x + 128.0, panel.position.y + 338.0, 23, Color(0.48, 0.36, 0.22))
    txt_left("left and right - no diagonals.", panel.position.x + 128.0, panel.position.y + 368.0, 23, Color(0.48, 0.36, 0.22))
    for i in range(DIGS_PER_ISLAND):
        var cx: float = panel.position.x + 150.0 + float(i) * 34.0
        var shovel_col: Color = Color(0.62, 0.44, 0.24) if i < digs_left else Color(0.62, 0.44, 0.24, 0.25)
        circ(Vector2(cx, panel.position.y + 382.0), 9.0, shovel_col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.52, 0.66), Color(0.05, 0.24, 0.40))
    for i in range(9):
        var wx: float = fposmod(float(i) * 170.0 - time * 36.0, W + 160.0) - 80.0
        var wy: float = top_pad - 34.0 + float(i % 3) * 14.0
        draw_arc(Vector2(wx, wy), 26.0, PI * 1.05, PI * 1.95, 20, Color(1, 1, 1, 0.45), 4.0, true)
    txt("PIRATE TREASURE MAP", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_grid()
    _draw_clue_panel()
    for i in range(3):
        var cx: float = 150.0 + float(i) * 64.0
        var done: bool = i < found_count
        var star_col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.28)
        if i == island_idx and state != "over":
            star_col = Color(0.55, 0.90, 1.0)
        star(Vector2(cx, H - 132.0), 16.0, star_col)
    txt("Tap sand to dig", W - 220.0, H - 122.0, 26, Color(0.90, 0.96, 1.0), 300.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.10, 0.30, 0.42, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.35, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "X marks the spot - if the clues agree."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
