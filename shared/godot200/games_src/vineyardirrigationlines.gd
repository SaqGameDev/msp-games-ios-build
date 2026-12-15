extends "res://scripts/game_base.gd"
## Vineyard Irrigation Lines — landscape coverage puzzle. A
## 5x4 grid of vine cells, some blocked by rocks. Tap a cell to
## place or remove a sprinkler; a sprinkler waters its own cell
## plus the four orthogonal neighbours, and watered vines tint
## blue live so you can plan. Press OPEN VALVES when every vine
## is watered. A failed check tells you how many vines are still
## dry; every 3 failed checks is a strike, 3 strikes loses.
## Clear all 3 levels to win.
##
## Level layouts verified solvable by brute force (python,
## all sprinkler subsets up to the limit) before writing:
##   L1 rocks [0,19]            limit 6 (min 5)
##      solution cells [1, 8, 9, 10, 17]
##   L2 rocks [6,8,11,13]       limit 6 (min 6)
##      solution cells [0, 1, 4, 12, 15, 19]
##   L3 rocks [0,4,7,12,15,19]  limit 5 (min 5)
##      solution cells [1, 3, 10, 14, 17]
## Cells are indexed row-major: cell = row * 5 + col.

const COLS: int = 5
const ROWS: int = 4
const MAX_STRIKES: int = 3
const FAILS_PER_STRIKE: int = 3
# name, rock cells, sprinkler limit
const LEVELS: Array = [ ["SUNNY SLOPE", [0, 19], 6], ["ROCKY TERRACE", [6, 8, 11, 13], 6], ["OLD STONE ROWS", [0, 4, 7, 12, 15, 19], 5],
]
const SOLUTION_L1: Array = [1, 8, 9, 10, 17]

var level_idx: int = 0
var levels_done: int = 0
var sprinklers: Array = []  # bool per cell
var failed_checks: int = 0
var strikes: int = 0
var spray_t: float = 0.0  # celebration spray after a good check
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Vineyard Irrigation Lines", "tagline": "Water every vine, waste no sprinkler!",
        "howto": ["Tap a vine cell to place or remove a sprinkler.", "A sprinkler waters itself + up/down/left/right.",
            "Blue vines are watered. Rocks block placement.",
            "Open the valves with all vines blue. Clear 3 levels!"],
        "bg": Color(0.24, 0.44, 0.28), "accent": Color(0.45, 0.78, 0.98),
        "accent2": Color(0.66, 0.46, 0.86)}

func start_game() -> void:
    level_idx = 0
    levels_done = 0
    failed_checks = 0
    strikes = 0
    spray_t = 0.0
    state = "play"
    particles = []
    _load_level(0)
    msg = "Place sprinklers so every vine turns blue!"
    msg_t = 3.6
    _update_hud()

func _load_level(idx: int) -> void:
    level_idx = idx
    sprinklers = []
    for i in range(COLS * ROWS):
        sprinklers.append(false)

func _rocks() -> Array:
    var def: Array = LEVELS[level_idx]
    var rocks: Array = def[1]
    return rocks

func _limit() -> int:
    var def: Array = LEVELS[level_idx]
    return int(def[2])

func _is_rock(cell: int) -> bool:
    return _rocks().has(cell)

func _placed() -> int:
    var n: int = 0
    for s in sprinklers:
        if bool(s):
            n += 1
    return n

func _is_covered(cell: int) -> bool:
    var row: int = int(cell / COLS)
    var col: int = cell % COLS
    var offsets: Array = [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1]]
    for off in offsets:
        var o: Array = off
        var r: int = row + int(o[0])
        var c: int = col + int(o[1])
        if r >= 0 and r < ROWS and c >= 0 and c < COLS:
            if bool(sprinklers[r * COLS + c]):
                return true
    return false

func _dry_count() -> int:
    var n: int = 0
    for cell in range(COLS * ROWS):
        if not _is_rock(cell) and not _is_covered(cell):
            n += 1
    return n

func _cell_rect(cell: int) -> Rect2:
    var gw: float = 800.0
    var gh: float = H - top_pad - 150.0
    var cw: float = gw / float(COLS)
    var ch: float = gh / float(ROWS)
    var col: int = cell % COLS
    var row: int = int(cell / COLS)
    return Rect2(44.0 + float(col) * cw + 5.0, top_pad + 44.0 + float(row) * ch + 5.0, cw - 10.0, ch - 10.0)

func _valve_rect() -> Rect2:
    return Rect2(W - 372, top_pad + 436, 328, 92)

func _clear_rect() -> Rect2:
    return Rect2(W - 372, top_pad + 356, 328, 68)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("LEVEL %d/3   SPRINKLERS %d/%d   STRIKES %d/%d"
            % [level_idx + 1, _placed(), _limit(), strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220), rng.randf_range(-360, -90)), "t": 0.0, "col": col})

func toggle_sprinkler(cell: int) -> bool:
    if state != "play" or cell < 0 or cell >= COLS * ROWS:
        return false
    if _is_rock(cell):
        msg = "That cell is solid rock - no sprinkler there!"
        msg_t = 2.0
        _sfx("ui", 0.7)
        return false
    if bool(sprinklers[cell]):
        sprinklers[cell] = false
        _sfx("tap", 0.8)
        _update_hud()
        return true
    if _placed() >= _limit():
        msg = "All %d sprinklers placed - tap one to move it." % _limit()
        msg_t = 2.4
        _sfx("bad", 0.75)
        return false
    sprinklers[cell] = true
    _sfx("tap", 1.15)
    _burst(_cell_rect(cell).get_center(), Color(0.50, 0.82, 1.0), 8)
    var dry: int = _dry_count()
    if dry == 0:
        msg = "Every vine is blue - OPEN THE VALVES!"
        msg_t = 2.6
    _update_hud()
    return true

func clear_all() -> bool:
    if state != "play" or _placed() == 0:
        return false
    for i in range(sprinklers.size()):
        sprinklers[i] = false
    _sfx("ui", 0.85)
    msg = "Sprinklers lifted. Plan the lines again!"
    msg_t = 2.0
    _update_hud()
    return true

func check_valves() -> bool:
    if state != "play":
        return false
    var dry: int = _dry_count()
    if dry == 0:
        levels_done += 1
        spray_t = 1.6
        var spare: int = _limit() - _placed()
        var gained: int = 300 + spare * 50
        if ctx != null:
            ctx.add_score(gained)
        _sfx("coin", 1.2)
        for cell in range(COLS * ROWS):
            if bool(sprinklers[cell]):
                _burst(_cell_rect(cell).get_center() + Vector2(0, -26), Color(0.50, 0.85, 1.0), 14)
        if levels_done >= LEVELS.size():
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "WHOLE VINEYARD WATERED!")
            return true
        msg = "Level clear! +%d - next rows are rockier." % gained
        msg_t = 3.0
        _load_level(level_idx + 1)
        _update_hud()
        return true
    failed_checks += 1
    _sfx("bad", 0.9)
    var left: int = FAILS_PER_STRIKE - (failed_checks % FAILS_PER_STRIKE)
    msg = "%d vine%s still dry! %d more bad checks = a strike." % [dry, "s" if dry != 1 else "", left]
    msg_t = 3.0
    if failed_checks % FAILS_PER_STRIKE == 0:
        strikes += 1
        msg = "%d vines dry - that is strike %d/%d!" % [dry, strikes, MAX_STRIKES]
        if strikes >= MAX_STRIKES:
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "VINES PARCHED - %d LEVELS CLEARED"
                    % levels_done)
    _update_hud()
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if spray_t > 0.0:
        spray_t -= delta
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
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
        if _valve_rect().grow(8.0).has_point(p):
            check_valves()
            return
        if _clear_rect().grow(8.0).has_point(p):
            clear_all()
            return
        for cell in range(COLS * ROWS):
            if _cell_rect(cell).grow(3.0).has_point(p):
                toggle_sprinkler(cell)
                return

func smoke_exercise() -> Dictionary:
    var before: int = levels_done
    for cell in SOLUTION_L1:
        toggle_sprinkler(int(cell))
    var checked: bool = check_valves()
    return {"ok": checked and levels_done > before, "level": level_idx + 1, "done": levels_done, "strikes": strikes}

func _draw_vine(center: Vector2, covered: bool, cell: int) -> void:
    # trellis post and wire
    draw_line(center + Vector2(0, 40), center + Vector2(0, -42), Color(0.48, 0.34, 0.20), 9.0)
    draw_line(center + Vector2(-52, -30), center + Vector2(52, -30), Color(0.40, 0.30, 0.20), 5.0)
    var leaf: Color = Color(0.34, 0.72, 0.38) if covered \
        else Color(0.62, 0.72, 0.42)
    var sway: float = sin(time * 2.0 + float(cell) * 1.3) * 3.0
    for k in range(5):
        var ang: float = float(k) * TAU / 5.0
        var lp: Vector2 = center + Vector2(cos(ang) * 34.0 + sway, sin(ang) * 24.0 - 18.0)
        circ(lp, 19, leaf)
    circ(center + Vector2(sway, -20), 21, Color(leaf.r + 0.08, leaf.g + 0.08, leaf.b))
    # grape cluster
    var gp: Vector2 = center + Vector2(26 + sway, 16)
    var grape: Color = Color(0.56, 0.36, 0.82) if covered \
        else Color(0.62, 0.55, 0.66)
    for r in range(3):
        for c in range(3 - r):
            circ(gp + Vector2(float(c) * 15.0 - float(2 - r) * 7.5, float(r) * 14.0), 8.5, grape)
    if not covered:
        # thirsty droop marks
        txt("dry", center.x - 34, center.y + 44, 24, Color(0.72, 0.48, 0.24), 70)

func _draw_rock(rect: Rect2, cell: int) -> void:
    var c: Vector2 = rect.get_center()
    var rock: PackedVector2Array = PackedVector2Array([ c + Vector2(-52, 34), c + Vector2(-40, -16), c + Vector2(-8, -40),
        c + Vector2(34, -30), c + Vector2(54, 8), c + Vector2(44, 36)])
    draw_colored_polygon(rock, Color(0.55, 0.55, 0.60))
    var facet: PackedVector2Array = PackedVector2Array([ c + Vector2(-40, -16), c + Vector2(-8, -40), c + Vector2(6, 2), c + Vector2(-24, 20)])
    draw_colored_polygon(facet, Color(0.68, 0.68, 0.72))
    draw_line(c + Vector2(6, 2), c + Vector2(34, -30), Color(0.42, 0.42, 0.47), 4.0)
    draw_line(c + Vector2(6, 2), c + Vector2(44, 36), Color(0.42, 0.42, 0.47), 4.0)
    circ(c + Vector2(-28, -28), 7, Color(0.50, 0.72, 0.44))
    if cell % 2 == 0:
        circ(c + Vector2(30, 22), 6, Color(0.50, 0.72, 0.44))

func _draw_sprinkler(center: Vector2) -> void:
    # animated spray arcs
    for k in range(8):
        var ang: float = float(k) * TAU / 8.0 + time * 1.8
        var reach: float = 58.0 + sin(time * 6.0 + float(k) * 2.0) * 9.0
        var tip: Vector2 = center + Vector2(cos(ang), sin(ang) * 0.62) * reach
        draw_line(center + Vector2(0, -12), tip, Color(0.55, 0.85, 1.0, 0.55), 4.0)
        circ(tip, 5, Color(0.65, 0.90, 1.0, 0.9))
    draw_line(center + Vector2(0, 30), center + Vector2(0, -8), Color(0.30, 0.45, 0.62), 11.0)
    circ(center + Vector2(0, -14), 17, Color(0.34, 0.62, 0.94))
    ring(center + Vector2(0, -14), 17, Color.WHITE, 4.0)
    circ(center + Vector2(0, -14), 6, Color(0.85, 0.95, 1.0))
    rr(Rect2(center.x - 24, center.y + 26, 48, 13), Color(0.30, 0.45, 0.62), 6)

func _draw_panel() -> void:
    var panel: Rect2 = Rect2(W - 396, top_pad + 20, 356, H - top_pad - 80)
    rr(Rect2(panel.position.x, panel.position.y + 7, panel.size.x, panel.size.y), Color(0, 0, 0, 0.28), 22)
    rr(panel, Color(0.16, 0.30, 0.20, 0.96), 22)
    rr_outline(panel, Color(0.99, 0.85, 0.45), 22, 4)
    var def: Array = LEVELS[level_idx]
    txt("LEVEL %d/3" % (level_idx + 1), panel.get_center().x, panel.position.y + 42, 30, Color(0.99, 0.85, 0.45), panel.size.x - 40.0)
    txt(String(def[0]), panel.get_center().x, panel.position.y + 84, 34, Color.WHITE, panel.size.x - 32.0)
    # sprinkler pips
    txt("SPRINKLERS", panel.get_center().x, panel.position.y + 122, 26, Color(0.80, 0.92, 0.82), 280)
    for k in range(_limit()):
        var px: float = panel.get_center().x + (float(k) - float(_limit() - 1) * 0.5) * 52.0
        var used: bool = k < _placed()
        circ(Vector2(px, panel.position.y + 156), 19, Color(0.34, 0.62, 0.94) if used else Color(1, 1, 1, 0.22))
        ring(Vector2(px, panel.position.y + 156), 19, Color.WHITE, 3.5)
        if used:
            circ(Vector2(px, panel.position.y + 156), 7, Color(0.85, 0.95, 1.0))
    var dry: int = _dry_count()
    var dry_col: Color = Color(0.55, 0.98, 0.60) if dry == 0 \
        else Color(0.99, 0.80, 0.45)
    txt("DRY VINES: %d" % dry, panel.get_center().x, panel.position.y + 204, 34, dry_col, panel.size.x - 40.0)
    txt("Bad checks %d - strike every %d" % [failed_checks, FAILS_PER_STRIKE], panel.get_center().x, panel.position.y + 238,
        24, Color(0.85, 0.92, 0.86), panel.size.x - 32.0)
    for k in range(MAX_STRIKES):
        var rx: float = panel.get_center().x + (float(k) - 1.0) * 54.0
        var rc: Color = Color(0.92, 0.38, 0.34) if k < strikes \
            else Color(1, 1, 1, 0.25)
        circ(Vector2(rx, panel.position.y + 272), 16, rc)
        draw_line(Vector2(rx - 8, panel.position.y + 264), Vector2(rx + 8, panel.position.y + 280), Color.WHITE, 4.5)
        draw_line(Vector2(rx + 8, panel.position.y + 264), Vector2(rx - 8, panel.position.y + 280), Color.WHITE, 4.5)
    # legend
    var ly: float = panel.position.y + 312.0
    rr(Rect2(panel.position.x + 34, ly - 22, 40, 30), Color(0.45, 0.78, 0.98, 0.75), 8)
    txt_left("= watered", panel.position.x + 88, ly + 2, 25, Color.WHITE)
    rr(Rect2(panel.position.x + 196, ly - 22, 40, 30), Color(0.80, 0.78, 0.55), 8)
    txt_left("= dry", panel.position.x + 250, ly + 2, 25, Color.WHITE)
    # CLEAR button
    var clear: Rect2 = _clear_rect()
    rr(clear, Color(0.42, 0.48, 0.44), 20)
    rr_outline(clear, Color(1, 1, 1, 0.8), 20, 4)
    txt("LIFT ALL", clear.get_center().x, clear.get_center().y + 13, 36, Color.WHITE, clear.size.x - 30.0)
    # OPEN VALVES button
    var valve: Rect2 = _valve_rect()
    var ready: bool = dry == 0
    var vcol: Color = Color(0.30, 0.68, 0.96) if ready \
        else Color(0.36, 0.56, 0.72)
    rr(Rect2(valve.position.x, valve.position.y + 7, valve.size.x, valve.size.y), Color(0, 0, 0, 0.35), 24)
    rr(valve, vcol, 24)
    var pulse: float = 0.55 + sin(time * 5.0) * 0.4 if ready else 0.7
    rr_outline(valve, Color(1.0, 0.90, 0.55, pulse), 24, 6)
    txt("OPEN VALVES", valve.get_center().x, valve.get_center().y + 4, 42, Color.WHITE, valve.size.x - 28.0)
    txt("check the lines", valve.get_center().x, valve.get_center().y + 42, 25, Color(1, 1, 1, 0.9), valve.size.x - 28.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.52, 0.78, 0.88), Color(0.42, 0.68, 0.42))
    # rolling hills and sun
    circ(Vector2(W - 120, top_pad + 54), 40, Color(0.99, 0.88, 0.45))
    circ(Vector2(420, H + 60), 420, Color(0.36, 0.62, 0.37))
    txt("TAP CELLS TO PLACE SPRINKLERS", 444, top_pad + 34, 30, Color(0.14, 0.34, 0.20), 820)
    # grid cells
    for cell in range(COLS * ROWS):
        var rect: Rect2 = _cell_rect(cell)
        rr(Rect2(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y), Color(0, 0, 0, 0.24), 16)
        if _is_rock(cell):
            rr(rect, Color(0.62, 0.58, 0.50), 16)
            rr_outline(rect, Color(0.44, 0.42, 0.38), 16, 3)
            _draw_rock(rect, cell)
        else:
            var covered: bool = _is_covered(cell)
            var base: Color = Color(0.66, 0.84, 0.58) if covered \
                else Color(0.84, 0.80, 0.56)
            rr(rect, base, 16)
            # soil rows
            for r in range(3):
                var fy: float = rect.position.y + 34.0 + float(r) * 34.0
                draw_line(Vector2(rect.position.x + 14, fy), Vector2(rect.position.x + rect.size.x - 14, fy), Color(0.55, 0.42, 0.28, 0.55), 7.0)
            if covered:
                rr(rect, Color(0.42, 0.76, 0.98, 0.34), 16)
            rr_outline(rect, Color(0.30, 0.52, 0.34) if covered
                else Color(0.62, 0.55, 0.34), 16, 4)
            _draw_vine(rect.get_center() + Vector2(-16, 2), covered, cell)
            if covered:
                circ(rect.position + Vector2(rect.size.x - 26, 26), 13, Color(0.42, 0.76, 0.98))
        if bool(sprinklers[cell]):
            _draw_sprinkler(rect.get_center() + Vector2(34, 6))
    if spray_t > 0.0:
        rr(Rect2(36, top_pad + 40, 816, H - top_pad - 150), Color(0.55, 0.85, 1.0, clampf(spray_t, 0.0, 0.30)), 20)
    _draw_panel()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 64, W - 472, 50)
    rr(pill, Color(0.14, 0.30, 0.18, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Blue vines are watered - get them all blue!"
    txt(line, pill.get_center().x, H - 30, 25, Color.WHITE, pill.size.x - 36.0)
