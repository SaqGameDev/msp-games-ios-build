extends "res://scripts/game_base.gd"
## Mahjong Tile Match — landscape layered tile matching.
## Thirty-six tiles in three stacked layers: eighteen faces,
## each appearing twice, across dots, bamboo and character
## suits. A tile is free when nothing covers it and its left
## or right side is open. Tap two matching free tiles to clear
## the pair. The board is built by reverse removal (faces are
## assigned to pairs of free tiles as they are lifted away),
## so a full solution always exists. Three hints highlight a
## pair; if the board ever deadlocks, the remaining faces are
## reshuffled until a free pair shows. Clear every tile fast
## for the biggest score.

const TILE_W: float = 122.0
const TILE_H: float = 86.0
const STEP_X: float = 127.0
const STEP_Y: float = 91.0
const ORIGIN_X: float = 252.0
const ORIGIN_Y: float = 196.0
const SUIT_NAMES: Array = ["DOTS", "BAMBOO", "CHARS"]
const SUIT_LETTERS: Array = ["D", "B", "C"]

var tiles: Array = []
var selected: int = -1
var hint_a: int = -1
var hint_b: int = -1
var hint_t: float = 0.0
var hints_left: int = 3
var pairs_done: int = 0
var elapsed: float = 0.0
var score: int = 0
var state: String = "play"
var shake_idx: int = -1
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Mahjong Tile Match", "tagline": "Free the pairs, clear the layered board!", "howto": ["Tap a free tile, then its matching twin.", "Free = uncovered, left or right side open.", "Tap HINT for help - you have three.", "Clear all 36 tiles as fast as you can!"], "bg": Color(0.10, 0.34, 0.30), "accent": Color(0.92, 0.42, 0.36), "accent2": Color(0.98, 0.84, 0.42)}

func start_game() -> void:
    tiles = generate_board()
    selected = -1
    hint_a = -1
    hint_b = -1
    hint_t = 0.0
    hints_left = 3
    pairs_done = 0
    elapsed = 0.0
    score = 0
    state = "play"
    shake_idx = -1
    particles = []
    msg = "Tap a free tile, then find its twin!"
    msg_t = 3.6
    _update_hud()

func _slots() -> Array:
    var s: Array = []
    for row in range(4):
        for col in range(6):
            s.append({"x": float(col), "y": float(row), "layer": 0, "face": -1, "alive": true})
    for row in range(2):
        for col in range(4):
            s.append({"x": 1.5 + float(col), "y": 1.5 + float(row), "layer": 1, "face": -1, "alive": true})
    for row in range(2):
        for col in range(2):
            s.append({"x": 2.5 + float(col), "y": 1.5 + float(row), "layer": 2, "face": -1, "alive": true})
    return s

func is_free(ts: Array, idx: int) -> bool:
    var t: Dictionary = ts[idx]
    if not bool(t["alive"]):
        return false
    var tx: float = float(t["x"])
    var ty: float = float(t["y"])
    var layer: int = int(t["layer"])
    var left_blocked: bool = false
    var right_blocked: bool = false
    for j in range(ts.size()):
        if j == idx:
            continue
        var o: Dictionary = ts[j]
        if not bool(o["alive"]):
            continue
        var ox: float = float(o["x"])
        var oy: float = float(o["y"])
        var olayer: int = int(o["layer"])
        if olayer > layer and absf(ox - tx) < 0.99 and absf(oy - ty) < 0.99:
            return false
        if olayer == layer and absf(oy - ty) < 0.99:
            if absf(ox - (tx - 1.0)) < 0.01:
                left_blocked = true
            if absf(ox - (tx + 1.0)) < 0.01:
                right_blocked = true
    return not left_blocked or not right_blocked

func free_pair(ts: Array) -> Array:
    for i in range(ts.size()):
        var ti: Dictionary = ts[i]
        if not bool(ti["alive"]) or not is_free(ts, i):
            continue
        for j in range(i + 1, ts.size()):
            var tj: Dictionary = ts[j]
            if bool(tj["alive"]) and int(tj["face"]) == int(ti["face"]) and is_free(ts, j):
                return [i, j]
    return []

func generate_board() -> Array:
    for attempt in range(300):
        var ts: Array = _slots()
        var face: int = 0
        var ok: bool = true
        while face < 18:
            var free_list: Array = []
            for i in range(ts.size()):
                if is_free(ts, i):
                    free_list.append(i)
            if free_list.size() < 2:
                ok = false
                break
            var a_pos: int = rng.randi_range(0, free_list.size() - 1)
            var b_pos: int = rng.randi_range(0, free_list.size() - 2)
            if b_pos >= a_pos:
                b_pos += 1
            var a_idx: int = int(free_list[a_pos])
            var b_idx: int = int(free_list[b_pos])
            var ta: Dictionary = ts[a_idx]
            var tb: Dictionary = ts[b_idx]
            ta["face"] = face
            tb["face"] = face
            ta["alive"] = false
            tb["alive"] = false
            ts[a_idx] = ta
            ts[b_idx] = tb
            face += 1
        if ok:
            for i in range(ts.size()):
                var t: Dictionary = ts[i]
                t["alive"] = true
                ts[i] = t
            return ts
    var fallback: Array = _slots()
    for i in range(fallback.size()):
        var t: Dictionary = fallback[i]
        t["face"] = int(i / 2)
        fallback[i] = t
    return fallback

func _remaining() -> int:
    var n: int = 0
    for t in tiles:
        var d: Dictionary = t
        if bool(d["alive"]):
            n += 1
    return n

func _tile_rect(idx: int) -> Rect2:
    var t: Dictionary = tiles[idx]
    var layer: int = int(t["layer"])
    var x: float = ORIGIN_X + float(t["x"]) * STEP_X + float(layer) * 9.0
    var y: float = ORIGIN_Y + float(t["y"]) * STEP_Y - float(layer) * 11.0
    if idx == shake_idx and shake_t > 0.0:
        x += sin(time * 55.0) * 5.0
    return Rect2(x, y, TILE_W, TILE_H)

func _hint_rect() -> Rect2:
    return Rect2(W - 244.0, top_pad + 54.0, 188.0, 54.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PAIRS %d/18   TILES LEFT %d   TIME %ds   HINTS %d" % [pairs_done, _remaining(), int(elapsed), hints_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-180.0, 180.0), rng.randf_range(-320.0, -70.0)), "t": 0.0, "col": col})

func _reshuffle_until_pair() -> void:
    for attempt in range(200):
        var faces: Array = []
        for t in tiles:
            var d: Dictionary = t
            if bool(d["alive"]):
                faces.append(int(d["face"]))
        for i in range(faces.size() - 1, 0, -1):
            var j: int = rng.randi_range(0, i)
            var tmp: int = int(faces[i])
            faces[i] = int(faces[j])
            faces[j] = tmp
        var k: int = 0
        for i in range(tiles.size()):
            var d: Dictionary = tiles[i]
            if bool(d["alive"]):
                d["face"] = int(faces[k])
                k += 1
                tiles[i] = d
        if free_pair(tiles).size() == 2:
            return

func _remove_pair(a: int, b: int) -> void:
    for idx in [a, b]:
        var t: Dictionary = tiles[idx]
        t["alive"] = false
        tiles[idx] = t
        var r: Rect2 = _tile_rect(idx)
        _burst(r.position + r.size * 0.5, Color(0.98, 0.84, 0.42), 14)
    selected = -1
    hint_a = -1
    hint_b = -1
    pairs_done += 1
    var bonus: int = maxi(10, 60 - int(elapsed) / 4)
    score += 100 + bonus
    if ctx != null:
        ctx.add_score(100 + bonus)
    _sfx("coin", 1.05 + float(pairs_done) * 0.02)
    if _remaining() == 0:
        state = "over"
        _sfx("win")
        var speed_bonus: int = maxi(0, 900 - int(elapsed) * 4)
        if ctx != null:
            ctx.add_score(speed_bonus)
            ctx.end_game(true, "BOARD CLEARED IN %ds - TILE MASTER!" % int(elapsed))
        msg = "Every tile cleared!"
        msg_t = 3.0
    elif free_pair(tiles).size() < 2:
        _reshuffle_until_pair()
        msg = "No moves left - remaining faces reshuffled!"
        msg_t = 3.0
        _sfx("power", 0.95)
    else:
        msg = "Pair cleared! %d pairs to go." % (18 - pairs_done)
        msg_t = 2.0
    _update_hud()

func _use_hint() -> void:
    if hints_left <= 0:
        msg = "No hints left - trust your eyes!"
        msg_t = 2.0
        _sfx("bad", 0.8)
        return
    var pair: Array = free_pair(tiles)
    if pair.size() < 2:
        _reshuffle_until_pair()
        pair = free_pair(tiles)
    if pair.size() == 2:
        hints_left -= 1
        hint_a = int(pair[0])
        hint_b = int(pair[1])
        hint_t = 2.6
        msg = "The glowing pair matches!"
        msg_t = 2.6
        _sfx("power", 1.1)
        _update_hud()

func _tap_tile(idx: int) -> void:
    if not is_free(tiles, idx):
        shake_idx = idx
        shake_t = 0.4
        msg = "That tile is blocked - free its side first."
        msg_t = 2.0
        _sfx("bad", 0.8)
        return
    if selected == idx:
        selected = -1
        _sfx("tap", 0.9)
        return
    if selected < 0:
        selected = idx
        _sfx("tap", 1.1)
        return
    var a: Dictionary = tiles[selected]
    var b: Dictionary = tiles[idx]
    if int(a["face"]) == int(b["face"]):
        _remove_pair(selected, idx)
    else:
        shake_idx = idx
        shake_t = 0.4
        selected = idx
        msg = "Those faces differ - selection moved."
        msg_t = 2.0
        _sfx("bad", 0.9)

func process_game(delta: float) -> void:
    time += delta
    if state == "play":
        elapsed += delta
    if msg_t > 0.0:
        msg_t -= delta
    if hint_t > 0.0:
        hint_t -= delta
        if hint_t <= 0.0:
            hint_a = -1
            hint_b = -1
    if shake_t > 0.0:
        shake_t -= delta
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
        if _hint_rect().has_point(p):
            _use_hint()
            return
        for layer in range(2, -1, -1):
            for i in range(tiles.size()):
                var t: Dictionary = tiles[i]
                if int(t["layer"]) != layer or not bool(t["alive"]):
                    continue
                if _tile_rect(i).has_point(p):
                    _tap_tile(i)
                    return

func smoke_exercise() -> Dictionary:
    var ts: Array = generate_board()
    var counts: Array = []
    for i in range(18):
        counts.append(0)
    for t in ts:
        var d: Dictionary = t
        var f: int = int(d["face"])
        counts[f] = int(counts[f]) + 1
    var pairs_ok: bool = ts.size() == 36
    for c in counts:
        if int(c) != 2:
            pairs_ok = false
    var has_pair: bool = free_pair(ts).size() == 2
    var craft: Array = [
        {"x": 0.0, "y": 0.0, "layer": 0, "face": 0, "alive": true},
        {"x": 1.0, "y": 0.0, "layer": 0, "face": 1, "alive": true},
        {"x": 2.0, "y": 0.0, "layer": 0, "face": 2, "alive": true},
        {"x": 0.0, "y": 2.0, "layer": 0, "face": 3, "alive": true},
        {"x": 0.5, "y": 2.0, "layer": 1, "face": 4, "alive": true}]
    var boxed: bool = not is_free(craft, 1)
    var covered: bool = not is_free(craft, 3)
    var edge_free: bool = is_free(craft, 0) and is_free(craft, 4)
    return {"ok": pairs_ok and has_pair and boxed and covered and edge_free, "tiles": ts.size(), "pairs_ok": pairs_ok, "free_pair": has_pair, "boxed": boxed, "covered": covered}

func _draw_face(center: Vector2, face: int) -> void:
    var suit: int = int(face / 6)
    var rank: int = face % 6 + 1
    var cols: Array = [Color(0.16, 0.42, 0.78), Color(0.18, 0.58, 0.34), Color(0.82, 0.26, 0.24)]
    var c: Color = cols[suit]
    txt(str(rank) + str(SUIT_LETTERS[suit]), center.x, center.y - 22.0, 26, c, 80.0)
    if suit == 0:
        var offs: Array = [Vector2(-26, 2), Vector2(0, -4), Vector2(26, 2), Vector2(-26, 24), Vector2(0, 18), Vector2(26, 24)]
        for i in range(rank):
            var off: Vector2 = offs[i]
            ring(center + off, 9.0, c, 4.0)
            circ(center + off, 3.0, c)
    elif suit == 1:
        for i in range(rank):
            var x: float = center.x + (float(i) - float(rank - 1) * 0.5) * 17.0
            rr(Rect2(x - 5.0, center.y - 8.0, 10.0, 36.0), c, 5)
            draw_line(Vector2(x - 5.0, center.y + 10.0), Vector2(x + 5.0, center.y + 10.0), Color.WHITE, 3.0)
    else:
        txt("WAN", center.x, center.y + 16.0, 30, c, 90.0)
        draw_line(center + Vector2(-30.0, 26.0), center + Vector2(30.0, 26.0), c, 4.0)

func _draw_tile(idx: int) -> void:
    var t: Dictionary = tiles[idx]
    var r: Rect2 = _tile_rect(idx)
    var layer: int = int(t["layer"])
    var free_now: bool = is_free(tiles, idx)
    rr(Rect2(r.position.x + 5.0, r.position.y + 8.0, r.size.x, r.size.y), Color(0, 0, 0, 0.42), 14)
    rr(Rect2(r.position.x, r.position.y + 5.0, r.size.x, r.size.y), Color(0.36, 0.62, 0.52), 14)
    var face_col: Color = Color(0.98, 0.95, 0.86) if free_now else Color(0.82, 0.80, 0.72)
    if idx == selected:
        face_col = Color(1.0, 0.90, 0.62)
    rr(r, face_col, 14)
    var edge: Color = Color(0.98, 0.84, 0.42) if idx == selected else Color(0.45, 0.36, 0.24)
    rr_outline(r, edge, 14, 5 if idx == selected else 3)
    if (idx == hint_a or idx == hint_b) and hint_t > 0.0:
        var pulse: float = 0.55 + sin(time * 9.0) * 0.4
        rr_outline(Rect2(r.position.x - 5.0, r.position.y - 5.0, r.size.x + 10.0, r.size.y + 10.0), Color(0.45, 0.95, 0.70, pulse), 18, 6)
    _draw_face(r.position + r.size * 0.5, int(t["face"]))
    if layer > 0:
        circ(Vector2(r.position.x + r.size.x - 14.0, r.position.y + 14.0), 9.0, Color(0.92, 0.42, 0.36))
        txt(str(layer + 1), r.position.x + r.size.x - 14.0, r.position.y + 20.0, 15, Color.WHITE, 24.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.14, 0.46, 0.40), Color(0.07, 0.26, 0.24))
    for k in range(9):
        var lx: float = 80.0 + float(k) * 140.0
        circ(Vector2(lx, top_pad - 30.0), 10.0, Color(0.98, 0.84, 0.48, 0.70))
        circ(Vector2(lx, top_pad - 30.0), 20.0, Color(0.98, 0.84, 0.48, 0.18))
    txt("MATCH THE FREE PAIRS", W * 0.5 - 90.0, top_pad + 48.0, 38, Color.WHITE, 760.0)
    var hint_r: Rect2 = _hint_rect()
    rr(Rect2(hint_r.position.x, hint_r.position.y + 5.0, hint_r.size.x, hint_r.size.y), Color(0, 0, 0, 0.35), 16)
    rr(hint_r, Color(0.92, 0.42, 0.36) if hints_left > 0 else Color(0.45, 0.45, 0.45), 16)
    rr_outline(hint_r, Color(1, 1, 1, 0.65), 16, 3)
    txt("HINT x%d" % hints_left, hint_r.position.x + hint_r.size.x * 0.5, hint_r.position.y + 37.0, 28, Color.WHITE, 180.0)
    var mat: Rect2 = Rect2(ORIGIN_X - 34.0, ORIGIN_Y - 40.0, STEP_X * 6.0 + 56.0, STEP_Y * 4.0 + 62.0)
    rr(Rect2(mat.position.x, mat.position.y + 9.0, mat.size.x, mat.size.y), Color(0, 0, 0, 0.40), 28)
    rr(mat, Color(0.10, 0.36, 0.30), 28)
    rr_outline(mat, Color(0.98, 0.84, 0.42, 0.55), 28, 4)
    for layer in range(3):
        for i in range(tiles.size()):
            var t: Dictionary = tiles[i]
            if int(t["layer"]) == layer and bool(t["alive"]):
                _draw_tile(i)
    var side: Rect2 = Rect2(56.0, ORIGIN_Y + 30.0, 158.0, 250.0)
    rr(side, Color(0.06, 0.24, 0.22, 0.95), 20)
    rr_outline(side, Color(1, 1, 1, 0.40), 20, 3)
    txt("PAIRS", 135.0, ORIGIN_Y + 76.0, 24, Color(1, 1, 1, 0.80), 140.0)
    txt("%d/18" % pairs_done, 135.0, ORIGIN_Y + 126.0, 44, Color.WHITE, 140.0)
    txt("TIME", 135.0, ORIGIN_Y + 182.0, 24, Color(1, 1, 1, 0.80), 140.0)
    txt("%ds" % int(elapsed), 135.0, ORIGIN_Y + 228.0, 40, Color(0.99, 0.90, 0.60), 140.0)
    star(Vector2(135.0, ORIGIN_Y + 262.0), 16.0, Color(0.98, 0.84, 0.42), time * 0.8)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(180.0, H - 104.0, W - 360.0, 56.0)
    rr(pill, Color(0.05, 0.20, 0.18, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Free tiles glow bright. Clear all 18 pairs!"
    txt(line, W * 0.5, H - 67.0, 26, Color.WHITE, W - 400.0)
