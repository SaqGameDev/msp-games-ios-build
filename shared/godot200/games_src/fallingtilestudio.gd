extends "res://scripts/game_base.gd"
## Falling Tile Studio — landscape. A domino-chain stage: tap the
## empty slots to cycle straight and turning tiles, then press DROP.
## A pulse leaves the launcher and knocks tiles along joined grooves;
## light every bell to clear the layout. Three layouts, verified
## connected by construction. Three drops allowed per layout.

const COLS: int = 10
const ROWS: int = 5
# groove masks: N=1 E=2 S=4 W=8. Player tile cycle (0 = empty slot):
const TYPES: Array = [0, 10, 5, 3, 6, 12, 9]
# Each layout: launcher [c,r], cells [c,r,solution mask,fixed 0/1],
# targets [c,r]. Fixed tiles are bolted down; gaps start empty.
const LAYOUTS: Array = [
    {"launch": [0, 2],
     "cells": [[1, 2, 10, 0], [2, 2, 10, 1], [3, 2, 9, 0], [3, 1, 5, 0],
        [3, 0, 6, 0], [4, 0, 10, 0], [5, 0, 10, 1], [6, 0, 12, 0],
        [6, 1, 5, 0], [6, 2, 3, 0], [7, 2, 10, 1], [8, 2, 10, 0]],
     "targets": [[9, 2]]},
    {"launch": [0, 2],
     "cells": [[1, 2, 10, 0], [2, 2, 10, 1], [3, 2, 11, 1], [3, 1, 5, 0],
        [3, 0, 6, 0], [4, 0, 10, 1], [5, 0, 10, 0], [4, 2, 10, 0],
        [5, 2, 14, 1], [6, 2, 10, 0], [7, 2, 10, 1], [8, 2, 10, 0],
        [5, 3, 5, 0], [5, 4, 3, 0], [6, 4, 10, 1], [7, 4, 10, 0]],
     "targets": [[6, 0], [9, 2], [8, 4]]},
    {"launch": [0, 4],
     "cells": [[1, 4, 10, 0], [2, 4, 9, 1], [2, 3, 5, 0], [2, 2, 7, 1],
        [2, 1, 5, 0], [2, 0, 6, 0], [3, 0, 10, 1], [3, 2, 10, 0],
        [4, 2, 12, 1], [4, 3, 5, 0], [4, 4, 3, 0], [5, 4, 10, 1],
        [6, 4, 11, 1], [6, 3, 5, 0], [6, 2, 6, 0], [7, 2, 10, 1],
        [7, 4, 10, 0], [8, 4, 10, 1]],
     "targets": [[4, 0], [8, 2], [9, 4]]},
]

var level: int = 0
var cells: Array = []       # {c, r, mask, sol, fixed, fall}
var targets: Array = []     # {c, r, lit}
var launch_c: int = 0
var launch_r: int = 2
var drops_left: int = 3
var time_left: float = 300.0
var state: String = "play"  # play, dropping, pause, over
var state_t: float = 0.0
var pulse_levels: Array = []
var pulse_step: int = 0
var pulse_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Falling Tile Studio",
        "tagline": "Set the dominoes, drop the pulse, ring the bells!",
        "howto": ["Tap an empty slot to cycle its tile shape.",
            "Grooves must join up from the launcher to each bell.",
            "Press DROP to send the falling pulse along the chain.",
            "Three layouts, three drops each. Make them count!"],
        "bg": Color(0.20, 0.12, 0.28), "accent": Color(1.0, 0.80, 0.42),
        "accent2": Color(0.55, 0.92, 0.85)}

func start_game() -> void:
    level = 0
    time_left = 300.0
    particles = []
    _load_layout()
    msg = "Layout 1 - fill the slots, then press DROP!"
    msg_t = 3.2
    _update_hud()

func _load_layout() -> void:
    var layout: Dictionary = LAYOUTS[level]
    var launch: Array = layout["launch"]
    launch_c = int(launch[0])
    launch_r = int(launch[1])
    cells = []
    var raw_cells: Array = layout["cells"]
    for raw in raw_cells:
        var rc: Array = raw
        var fixed: bool = int(rc[3]) == 1
        cells.append({"c": int(rc[0]), "r": int(rc[1]),
            "mask": int(rc[2]) if fixed else 0, "sol": int(rc[2]),
            "fixed": fixed, "fall": -1.0})
    targets = []
    var raw_targets: Array = layout["targets"]
    for raw2 in raw_targets:
        var rt: Array = raw2
        targets.append({"c": int(rt[0]), "r": int(rt[1]), "lit": false})
    drops_left = 3
    state = "play"
    _update_hud()

func _lit_count() -> int:
    var n: int = 0
    for t in targets:
        var td: Dictionary = t
        if bool(td["lit"]):
            n += 1
    return n

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("LAYOUT %d/3   BELLS %d/%d   DROPS %d   %ds" % [
            mini(level + 1, 3), _lit_count(), targets.size(), drops_left,
            int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-320, -60)), "t": 0.0, "col": col})

func _mask_at(c: int, r: int) -> int:
    if c == launch_c and r == launch_r:
        return 2
    for cell in cells:
        var cd: Dictionary = cell
        if int(cd["c"]) == c and int(cd["r"]) == r:
            return int(cd["mask"])
    for t in targets:
        var td: Dictionary = t
        if int(td["c"]) == c and int(td["r"]) == r:
            return 8
    return 0

func _compute_levels() -> Array:
    # BFS from the launcher; returns rings of Vector2i the pulse reaches.
    var levels: Array = []
    var seen: Dictionary = {}
    var start: Vector2i = Vector2i(launch_c, launch_r)
    seen[start] = true
    var frontier: Array = [start]
    var dirs: Array = [[0, -1, 1, 4], [1, 0, 2, 8], [0, 1, 4, 1], [-1, 0, 8, 2]]
    while not frontier.is_empty():
        var next_frontier: Array = []
        for pos_v in frontier:
            var pos: Vector2i = pos_v
            var mask: int = _mask_at(pos.x, pos.y)
            for d in dirs:
                var dd: Array = d
                if mask & int(dd[2]) == 0:
                    continue
                var np: Vector2i = Vector2i(pos.x + int(dd[0]), pos.y + int(dd[1]))
                if np.x < 0 or np.y < 0 or np.x >= COLS or np.y >= ROWS:
                    continue
                if seen.has(np):
                    continue
                if _mask_at(np.x, np.y) & int(dd[3]) != 0:
                    seen[np] = true
                    next_frontier.append(np)
        if not next_frontier.is_empty():
            levels.append(next_frontier)
        frontier = next_frontier
    return levels

func _targets_reached(levels: Array) -> int:
    var reached: Dictionary = {}
    for ring in levels:
        var ring_arr: Array = ring
        for pos_v in ring_arr:
            var pos: Vector2i = pos_v
            reached[pos] = true
    var n: int = 0
    for t in targets:
        var td: Dictionary = t
        if reached.has(Vector2i(int(td["c"]), int(td["r"]))):
            n += 1
    return n

func cycle_cell(idx: int) -> bool:
    if state != "play" or idx < 0 or idx >= cells.size():
        return false
    var cell: Dictionary = cells[idx]
    if bool(cell["fixed"]):
        _sfx("ui", 0.7)
        msg = "That tile is bolted down."
        msg_t = 1.5
        return false
    var cur: int = TYPES.find(int(cell["mask"]))
    var nxt: int = (cur + 1) % TYPES.size()
    cell["mask"] = int(TYPES[nxt])
    cell["fall"] = -1.0
    cells[idx] = cell
    _sfx("tap", 0.9 + float(nxt) * 0.05)
    return true

func clear_tiles() -> void:
    if state != "play":
        return
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        if not bool(cell["fixed"]):
            cell["mask"] = 0
            cell["fall"] = -1.0
            cells[i] = cell
    _sfx("pop", 0.7)
    msg = "Slots cleared. Start the chain again."
    msg_t = 1.8

func drop_pulse() -> bool:
    if state != "play":
        return false
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        cell["fall"] = -1.0
        cells[i] = cell
    for i in range(targets.size()):
        var td: Dictionary = targets[i]
        td["lit"] = false
        targets[i] = td
    pulse_levels = _compute_levels()
    pulse_step = 0
    pulse_t = 0.0
    state = "dropping"
    _sfx("jump", 0.9)
    msg = "The pulse is falling..."
    msg_t = 2.0
    _update_hud()
    return true

func _finish_drop() -> void:
    var lit: int = _lit_count()
    if lit >= targets.size():
        var pts: int = 300 + drops_left * 50
        if ctx != null:
            ctx.add_score(pts)
        level += 1
        if level >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "EVERY BELL RUNG - CHAIN MASTER!")
        else:
            state = "pause"
            state_t = 1.8
            _sfx("good")
            msg = "Every bell rung! +%d points. Next layout..." % pts
            msg_t = 2.6
            _update_hud()
        return
    drops_left -= 1
    _sfx("bad", 0.85)
    if drops_left <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF DROPS - LAYOUT %d" % (level + 1))
    else:
        state = "play"
        msg = "Chain broke - %d of %d bells. %d drops left." % [
            lit, targets.size(), drops_left]
        msg_t = 2.8
    _update_hud()

func _apply_pulse_step() -> void:
    if pulse_step >= pulse_levels.size():
        return
    var ring: Array = pulse_levels[pulse_step]
    for pos_v in ring:
        var pos: Vector2i = pos_v
        for i in range(cells.size()):
            var cell: Dictionary = cells[i]
            if int(cell["c"]) == pos.x and int(cell["r"]) == pos.y:
                cell["fall"] = 0.0
                cells[i] = cell
        for i in range(targets.size()):
            var td: Dictionary = targets[i]
            if int(td["c"]) == pos.x and int(td["r"]) == pos.y \
                    and not bool(td["lit"]):
                td["lit"] = true
                targets[i] = td
                _sfx("coin", 1.05 + float(i) * 0.08)
                _burst(_cell_rect(pos.x, pos.y).get_center(),
                    Color(1.0, 0.85, 0.42), 24)
    _sfx("hit", 0.85 + float(pulse_step) * 0.04)
    _update_hud()

func _cell_size() -> float:
    return minf((W - 330.0) / float(COLS), (H - top_pad - 128.0) / float(ROWS))

func _board_origin() -> Vector2:
    return Vector2(34.0, top_pad + 56.0)

func _cell_rect(c: int, r: int) -> Rect2:
    var cs: float = _cell_size()
    var o: Vector2 = _board_origin()
    return Rect2(o.x + float(c) * cs, o.y + float(r) * cs, cs, cs)

func _drop_rect() -> Rect2:
    return Rect2(W - 252.0, top_pad + 190.0, 216.0, 104.0)

func _clear_rect() -> Rect2:
    return Rect2(W - 252.0, top_pad + 314.0, 216.0, 78.0)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if _drop_rect().has_point(p):
        return drop_pulse()
    if _clear_rect().has_point(p):
        clear_tiles()
        return true
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        if _cell_rect(int(cell["c"]), int(cell["r"])).has_point(p):
            return cycle_cell(i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play" or state == "dropping":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "STUDIO LIGHTS OUT - LAYOUT %d" % (level + 1))
        _update_hud()
    if state == "dropping":
        pulse_t -= delta
        if pulse_t <= 0.0:
            if pulse_step < pulse_levels.size():
                _apply_pulse_step()
                pulse_step += 1
                pulse_t = 0.17
            else:
                _finish_drop()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_layout()
            msg = "Layout %d - %d bells to ring!" % [level + 1, targets.size()]
            msg_t = 2.8
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        var fall: float = float(cell["fall"])
        if fall >= 0.0 and fall < 1.0:
            cell["fall"] = minf(1.0, fall + delta * 3.2)
            cells[i] = cell
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 560.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var saved: Array = []
    for i in range(cells.size()):
        var cell: Dictionary = cells[i]
        saved.append(int(cell["mask"]))
        cell["mask"] = int(cell["sol"])
        cells[i] = cell
    var levels: Array = _compute_levels()
    var reached: int = _targets_reached(levels)
    for i in range(cells.size()):
        var cell2: Dictionary = cells[i]
        cell2["mask"] = int(saved[i])
        cells[i] = cell2
    return {"ok": targets.size() > 0 and reached == targets.size(),
        "bells": reached, "total": targets.size()}

func _draw_tile(cell: Dictionary) -> void:
    var rect: Rect2 = _cell_rect(int(cell["c"]), int(cell["r"]))
    var center: Vector2 = rect.get_center()
    var mask: int = int(cell["mask"])
    var fixed: bool = bool(cell["fixed"])
    var fall: float = float(cell["fall"])
    # slot
    rr(Rect2(rect.position.x + 3, rect.position.y + 3,
        rect.size.x - 6, rect.size.y - 6), Color(0, 0, 0, 0.28), 14)
    rr_outline(Rect2(rect.position.x + 3, rect.position.y + 3,
        rect.size.x - 6, rect.size.y - 6),
        Color(1, 1, 1, 0.35) if not fixed else Color(1.0, 0.80, 0.42, 0.55),
        14, 3)
    if mask == 0:
        txt("?", center.x, center.y + 16, 44, Color(1, 1, 1, 0.45), 60)
        return
    # domino plank, tipping over as the pulse knocks it
    var pw: float = rect.size.x * 0.62
    var ph: float = rect.size.y * 0.80
    var base: Vector2 = Vector2(center.x, center.y + ph * 0.5)
    var ang: float = 0.0
    if fall >= 0.0:
        ang = fall * 1.05
    var corners: Array = [Vector2(-pw * 0.5, 0), Vector2(pw * 0.5, 0),
        Vector2(pw * 0.5, -ph), Vector2(-pw * 0.5, -ph)]
    var pts := PackedVector2Array()
    for cv in corners:
        var v: Vector2 = cv
        var rot: Vector2 = Vector2(v.x * cos(ang) - v.y * sin(ang),
            v.x * sin(ang) + v.y * cos(ang))
        pts.append(base + rot)
    var plank_col: Color = Color(0.96, 0.88, 0.72)
    if fixed:
        plank_col = Color(0.78, 0.84, 0.92)
    if fall >= 0.0:
        plank_col = Color(1.0, 0.86, 0.48)
    draw_colored_polygon(pts, plank_col)
    # grooves from centre to each joined edge
    var groove_col: Color = Color(0.45, 0.28, 0.55) if fall < 0.0 \
        else Color(0.85, 0.45, 0.18)
    var dirs: Array = [[0, -1, 1], [1, 0, 2], [0, 1, 4], [-1, 0, 8]]
    for d in dirs:
        var dd: Array = d
        if mask & int(dd[2]) != 0:
            var endp: Vector2 = center + Vector2(float(dd[0]), float(dd[1])) \
                * rect.size.x * 0.5
            draw_line(center, endp, groove_col, 13.0)
            circ(endp, 8.0, groove_col)
    circ(center, 12.0, groove_col)
    if fixed:
        circ(rect.position + Vector2(16, 16), 6.0, Color(0.35, 0.38, 0.45))
        circ(rect.position + Vector2(rect.size.x - 16, 16), 6.0,
            Color(0.35, 0.38, 0.45))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.18, 0.11, 0.27), Color(0.30, 0.18, 0.38))
    # stage: curtains, spotlights, floor boards
    for side in range(2):
        var cx: float = 0.0 if side == 0 else W
        for i in range(5):
            var off: float = float(i) * 16.0
            var x0: float = cx + off if side == 0 else cx - off - 16.0
            draw_rect(Rect2(x0, 0, 16, H), Color(0.45, 0.14, 0.24, 0.55))
    for i in range(3):
        var sx: float = W * (0.25 + float(i) * 0.25)
        var cone := PackedVector2Array([Vector2(sx - 14, top_pad - 30),
            Vector2(sx + 14, top_pad - 30), Vector2(sx + 150, H - 60),
            Vector2(sx - 150, H - 60)])
        draw_colored_polygon(cone, Color(1.0, 0.92, 0.65, 0.07))
    var cs: float = _cell_size()
    var o: Vector2 = _board_origin()
    rr(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32),
        Color(0.34, 0.23, 0.16), 20)
    rr_outline(Rect2(o.x - 16, o.y - 16, cs * COLS + 32, cs * ROWS + 32),
        Color(0.95, 0.78, 0.50, 0.7), 20, 4)
    for r in range(ROWS):
        draw_line(Vector2(o.x - 16, o.y + float(r) * cs),
            Vector2(o.x + cs * COLS + 16, o.y + float(r) * cs),
            Color(0, 0, 0, 0.16), 3.0)
    # faint empty grid dots where no slot sits
    for r in range(ROWS):
        for c in range(COLS):
            if _mask_at(c, r) == 0:
                var has_slot: bool = false
                for cell in cells:
                    var cd: Dictionary = cell
                    if int(cd["c"]) == c and int(cd["r"]) == r:
                        has_slot = true
                if not has_slot:
                    circ(_cell_rect(c, r).get_center(), 5.0,
                        Color(1, 1, 1, 0.14))
    for cell in cells:
        var cd2: Dictionary = cell
        _draw_tile(cd2)
    # launcher: ramp and ball
    var lrect: Rect2 = _cell_rect(launch_c, launch_r)
    var lc: Vector2 = lrect.get_center()
    var ramp := PackedVector2Array([Vector2(lrect.position.x + 8, lc.y + 26),
        Vector2(lrect.position.x + lrect.size.x - 6, lc.y + 26),
        Vector2(lrect.position.x + 8, lc.y - 30)])
    draw_colored_polygon(ramp, Color(0.85, 0.55, 0.30))
    var ball_x: float = lc.x - 12.0
    if state == "dropping":
        ball_x = lc.x + 22.0
    circ(Vector2(ball_x, lc.y - 8.0 + sin(time * 3.0) * 2.0), 20.0,
        Color(0.96, 0.45, 0.42))
    circ(Vector2(ball_x - 7.0, lc.y - 15.0), 6.0, Color(1, 1, 1, 0.7))
    txt("START", lc.x, lrect.position.y + lrect.size.y - 8.0, 22,
        Color(1, 1, 1, 0.85), 92)
    # bells
    for t in targets:
        var td: Dictionary = t
        var trect: Rect2 = _cell_rect(int(td["c"]), int(td["r"]))
        var tc: Vector2 = trect.get_center()
        var lit: bool = bool(td["lit"])
        draw_line(Vector2(tc.x - trect.size.x * 0.5, tc.y),
            Vector2(tc.x - 24, tc.y),
            Color(1.0, 0.85, 0.42) if lit else Color(0.75, 0.72, 0.80), 10.0)
        if lit:
            circ(tc, 46.0 + sin(time * 7.0) * 5.0, Color(1.0, 0.88, 0.45, 0.35))
        var bell := PackedVector2Array([tc + Vector2(-26, 22), tc + Vector2(26, 22),
            tc + Vector2(16, -18), tc + Vector2(-16, -18)])
        draw_colored_polygon(bell, Color(1.0, 0.82, 0.35) if lit
            else Color(0.72, 0.70, 0.78))
        circ(tc + Vector2(0, -26), 9.0, Color(0.55, 0.40, 0.20))
        circ(tc + Vector2(0, 30), 8.0, Color(0.55, 0.40, 0.20))
        star(tc + Vector2(0, 2), 12.0, Color(0.80, 0.55, 0.15) if lit
            else Color(0.55, 0.53, 0.60))
    # side panel
    var panel: Rect2 = Rect2(W - 272.0, top_pad + 40.0, 240.0, cs * ROWS + 16.0)
    rr(panel, Color(0.12, 0.08, 0.20, 0.92), 18)
    rr_outline(panel, Color(1.0, 0.80, 0.42, 0.65), 18, 3)
    txt("BELLS %d/%d" % [_lit_count(), targets.size()], panel.get_center().x,
        top_pad + 92.0, 34, Color(1.0, 0.88, 0.55), 220)
    txt("DROPS LEFT", panel.get_center().x, top_pad + 138.0, 26,
        Color(1, 1, 1, 0.85), 220)
    for i in range(3):
        var pip: Vector2 = Vector2(panel.get_center().x - 48.0 + float(i) * 48.0,
            top_pad + 166.0)
        circ(pip, 17.0, Color(0.96, 0.45, 0.42) if i < drops_left
            else Color(1, 1, 1, 0.18))
    var dr: Rect2 = _drop_rect()
    var dc: Color = Color(0.22, 0.72, 0.42) if state == "play" \
        else Color(0.35, 0.45, 0.42)
    rr(Rect2(dr.position.x, dr.position.y + 6, dr.size.x, dr.size.y),
        Color(0, 0, 0, 0.35), 20)
    rr(dr, dc, 20)
    rr_outline(dr, Color(0.75, 1.0, 0.82, 0.9), 20, 3)
    txt("DROP!", dr.get_center().x, dr.get_center().y + 20, 52,
        Color.WHITE, dr.size.x - 14.0)
    var cr: Rect2 = _clear_rect()
    rr(cr, Color(0.38, 0.30, 0.55) if state == "play"
        else Color(0.30, 0.28, 0.42), 18)
    rr_outline(cr, Color(0.85, 0.80, 1.0, 0.8), 18, 3)
    txt("CLEAR", cr.get_center().x, cr.get_center().y + 15, 38,
        Color.WHITE, cr.size.x - 14.0)
    var tfrac: float = clampf(time_left / 300.0, 0.0, 1.0)
    rr(Rect2(o.x, H - 66, cs * COLS, 14), Color(0, 0, 0, 0.4), 7)
    rr(Rect2(o.x, H - 66, cs * COLS * tfrac, 14),
        Color(0.55, 0.92, 0.85) if time_left > 40.0 else Color(0.95, 0.42, 0.38), 7)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill: Rect2 = Rect2(W * 0.5 - 360, top_pad - 64, 720, 48)
    rr(pill, Color(0.10, 0.06, 0.18, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap slots to cycle tiles. Grooves must join launcher to bells."
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 700)
