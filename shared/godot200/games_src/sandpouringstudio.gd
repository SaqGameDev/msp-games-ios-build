extends "res://scripts/game_base.gd"
## Sand Pouring Studio — portrait. Bottles of layered coloured sand.
## Tap a bottle, then another, to pour its top colour run across.
## Sort every colour into its own bottle. Three studios: 3, 4 then
## 5 colours, each with one spare empty bottle. Layouts are fixed
## and verified solvable (10 / 13 / 16 pours minimum).

const CAP: int = 4
const LAYOUTS: Array = [
    [[0, 1, 2, 0], [1, 2, 0, 1], [2, 0, 1, 2], []],
    [[0, 1, 2, 3], [1, 2, 3, 0], [2, 3, 0, 1], [3, 0, 1, 2], []],
    [[0, 1, 2, 3], [1, 2, 3, 4], [2, 3, 4, 0], [3, 4, 0, 1],
        [4, 0, 1, 2], []],
]
const PALETTE: Array = [Color(0.96, 0.42, 0.40), Color(0.99, 0.80, 0.32),
    Color(0.36, 0.78, 0.98), Color(0.48, 0.92, 0.58),
    Color(0.82, 0.55, 0.98)]
const COLOR_NAMES: Array = ["red", "gold", "blue", "green", "violet"]

var round_i: int = 0
var bottles: Array = []
var selected: int = -1
var moves: int = 0
var undo_stack: Array = []
var time_left: float = 420.0
var state: String = "play"
var state_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var pour_anim: float = 0.0
var pour_src: int = -1
var pour_dst: int = -1
var pour_col: int = 0

func meta() -> Dictionary:
    return {"title": "Sand Pouring Studio",
        "tagline": "Sort the rainbow, one pour at a time!",
        "howto": ["Tap a bottle, then tap where its sand should go.",
            "Only the top colour pours, onto the same colour or empty.",
            "Sort so each bottle holds one single colour.",
            "Three studios. Undo is free if you get stuck!"],
        "bg": Color(0.16, 0.11, 0.26), "accent": Color(0.99, 0.72, 0.42),
        "accent2": Color(0.55, 0.88, 0.98)}

func start_game() -> void:
    round_i = 0
    time_left = 420.0
    particles = []
    _load_round()
    msg = "Studio 1 - sort red, gold and blue!"
    msg_t = 3.0
    _update_hud()

func _load_round() -> void:
    var layout: Array = LAYOUTS[round_i]
    bottles = layout.duplicate(true)
    selected = -1
    moves = 0
    undo_stack = []
    state = "play"
    _update_hud()

func _sorted_count() -> int:
    var n: int = 0
    for b in bottles:
        var bottle: Array = b
        if bottle.size() == CAP and _is_uniform(bottle):
            n += 1
    return n

func _color_total() -> int:
    return round_i + 3

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("STUDIO %d/3   SORTED %d/%d   POURS %d   %ds" % [
            mini(round_i + 1, 3), _sorted_count(), _color_total(), moves,
            int(ceil(maxf(time_left, 0.0)))])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230, 230),
            rng.randf_range(-340, -60)), "t": 0.0, "col": col})

func _is_uniform(bottle: Array) -> bool:
    if bottle.is_empty():
        return true
    var first: int = int(bottle[0])
    for v in bottle:
        if int(v) != first:
            return false
    return true

func _top_run(bottle: Array) -> int:
    if bottle.is_empty():
        return 0
    var top: int = int(bottle[bottle.size() - 1])
    var run: int = 0
    var i: int = bottle.size() - 1
    while i >= 0 and int(bottle[i]) == top:
        run += 1
        i -= 1
    return run

func can_pour(src: int, dst: int) -> bool:
    if src == dst or src < 0 or dst < 0:
        return false
    if src >= bottles.size() or dst >= bottles.size():
        return false
    var s: Array = bottles[src]
    var d: Array = bottles[dst]
    if s.is_empty() or d.size() >= CAP:
        return false
    if d.is_empty() and _is_uniform(s):
        return false
    if not d.is_empty() and int(d[d.size() - 1]) != int(s[s.size() - 1]):
        return false
    return true

func _is_solved() -> bool:
    for b in bottles:
        var bottle: Array = b
        if bottle.is_empty():
            continue
        if bottle.size() != CAP or not _is_uniform(bottle):
            return false
    return true

func pour_bottle(src: int, dst: int) -> bool:
    if state != "play" or not can_pour(src, dst):
        if state == "play" and src != dst:
            _sfx("bad", 0.8)
            msg = "That pour will not work - colours must match."
            msg_t = 1.8
        selected = -1
        return false
    undo_stack.append(bottles.duplicate(true))
    var s: Array = bottles[src]
    var d: Array = bottles[dst]
    var col: int = int(s[s.size() - 1])
    var moved: int = mini(_top_run(s), CAP - d.size())
    for i in range(moved):
        s.pop_back()
        d.append(col)
    bottles[src] = s
    bottles[dst] = d
    moves += 1
    selected = -1
    pour_anim = 0.5
    pour_src = src
    pour_dst = dst
    pour_col = col
    _sfx("power", 0.8 + float(moved) * 0.08)
    if d.size() == CAP and _is_uniform(d):
        _sfx("coin", 1.1)
        _burst(_bottle_rect(dst).get_center(), PALETTE[col], 22)
        msg = "%s sand sorted!" % String(COLOR_NAMES[col]).capitalize()
        msg_t = 1.8
    _update_hud()
    if _is_solved():
        var pts: int = maxi(150, 400 - maxi(0, moves - 10) * 10)
        if ctx != null:
            ctx.add_score(pts)
        for i in range(bottles.size()):
            var b: Array = bottles[i]
            if not b.is_empty():
                _burst(_bottle_rect(i).get_center(), PALETTE[int(b[0])], 14)
        round_i += 1
        if round_i >= 3:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "RAINBOW SORTED - %d POURS!" % moves)
        else:
            state = "pause"
            state_t = 1.8
            _sfx("good")
            msg = "Studio sorted in %d pours! +%d points" % [moves, pts]
            msg_t = 2.6
            _update_hud()
    return true

func undo() -> bool:
    if state != "play" or undo_stack.is_empty():
        _sfx("ui", 0.7)
        return false
    var prev: Array = undo_stack.pop_back()
    bottles = prev
    selected = -1
    _sfx("pop", 0.7)
    msg = "Pour undone."
    msg_t = 1.4
    _update_hud()
    return true

func _cols() -> int:
    return 4 if bottles.size() <= 4 else 3

func _bottle_rect(i: int) -> Rect2:
    var cols: int = _cols()
    var rows: int = int(ceil(float(bottles.size()) / float(cols)))
    var bw: float = 128.0 if cols == 4 else 148.0
    var bh: float = 430.0 if rows == 1 else 308.0
    var gap_x: float = (W - bw * float(cols)) / float(cols + 1)
    var row: int = i / cols
    var col: int = i % cols
    var in_row: int = mini(cols, bottles.size() - row * cols)
    var row_w: float = bw * float(in_row) + gap_x * float(in_row - 1)
    var x: float = (W - row_w) * 0.5 + float(col) * (bw + gap_x)
    var y: float = top_pad + 150.0 + float(row) * (bh + 56.0)
    return Rect2(x, y, bw, bh)

func _undo_rect() -> Rect2:
    return Rect2(W * 0.5 - 150.0, H - 252.0, 300.0, 84.0)

func tap_at(p: Vector2) -> bool:
    if state != "play":
        return false
    if _undo_rect().has_point(p):
        return undo()
    for i in range(bottles.size()):
        var r: Rect2 = _bottle_rect(i)
        var hit: Rect2 = Rect2(r.position.x - 14.0, r.position.y - 44.0,
            r.size.x + 28.0, r.size.y + 58.0)
        if hit.has_point(p):
            if selected < 0:
                var b: Array = bottles[i]
                if b.is_empty():
                    _sfx("ui", 0.7)
                    msg = "That bottle is empty - pick a full one first."
                    msg_t = 1.8
                    return false
                selected = i
                _sfx("tap", 1.05)
                var top: int = int(b[b.size() - 1])
                msg = "%s sand picked up. Tap a bottle to pour." % \
                    String(COLOR_NAMES[top]).capitalize()
                msg_t = 2.2
                return true
            if selected == i:
                selected = -1
                _sfx("ui", 0.8)
                return true
            return pour_bottle(selected, i)
    _sfx("ui", 0.7)
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if pour_anim > 0.0:
        pour_anim -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "STUDIO CLOSED - %d/%d SORTED" % [
                    _sorted_count(), _color_total()])
        _update_hud()
    elif state == "pause":
        state_t -= delta
        if state_t <= 0.0:
            _load_round()
            msg = "Studio %d - %d colours to sort!" % [round_i + 1, _color_total()]
            msg_t = 2.8
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.0:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        tap_at(press_pos(event))

func smoke_exercise() -> Dictionary:
    var before: String = str(bottles)
    var poured: bool = false
    for s in range(bottles.size()):
        for d in range(bottles.size()):
            if not poured and can_pour(s, d):
                poured = pour_bottle(s, d)
    var changed: bool = str(bottles) != before
    var undone: bool = undo()
    return {"ok": poured and changed and undone and str(bottles) == before,
        "moves": moves, "bottles": bottles.size()}

func _draw_bottle(i: int) -> void:
    var r: Rect2 = _bottle_rect(i)
    var bottle: Array = bottles[i]
    var lift: float = -18.0 if selected == i else 0.0
    r.position.y += lift
    var neck_w: float = r.size.x * 0.52
    # shelf shadow
    rr(Rect2(r.position.x - 8, r.position.y + r.size.y + 6, r.size.x + 16, 20),
        Color(0, 0, 0, 0.35), 10)
    # sand layers, bottom first
    var layer_h: float = (r.size.y - 34.0) / float(CAP)
    for li in range(bottle.size()):
        var col: int = int(bottle[li])
        var ly: float = r.position.y + r.size.y - 10.0 - layer_h * float(li + 1)
        var sand_col: Color = PALETTE[col]
        rr(Rect2(r.position.x + 9, ly + 3, r.size.x - 18, layer_h - 4),
            sand_col, 10)
        rr(Rect2(r.position.x + 9, ly + 3, r.size.x - 18, 12),
            Color(1, 1, 1, 0.22), 6)
        for g in range(6):
            var gx: float = r.position.x + 20.0 + float((g * 37 + li * 19 + i * 13) % 80) \
                / 80.0 * (r.size.x - 40.0)
            var gy: float = ly + 14.0 + float((g * 23 + li * 7) % 40) / 40.0 \
                * (layer_h - 26.0)
            circ(Vector2(gx, gy), 3.0, Color(0, 0, 0, 0.16))
    # glass body + neck + cork
    rr(r, Color(0.85, 0.93, 1.0, 0.13), 30)
    rr_outline(r, Color(1.0, 0.85, 0.45) if selected == i
        else Color(0.90, 0.94, 1.0, 0.85), 30, 6 if selected == i else 4)
    rr(Rect2(r.get_center().x - neck_w * 0.5, r.position.y - 34, neck_w, 40),
        Color(0.85, 0.93, 1.0, 0.20), 10)
    rr_outline(Rect2(r.get_center().x - neck_w * 0.5, r.position.y - 34, neck_w, 40),
        Color(0.90, 0.94, 1.0, 0.8), 10, 3)
    if bottle.size() == CAP and _is_uniform(bottle):
        rr(Rect2(r.get_center().x - neck_w * 0.42, r.position.y - 52,
            neck_w * 0.84, 26), Color(0.72, 0.50, 0.28), 8)
        star(Vector2(r.get_center().x, r.position.y - 86.0), 22.0,
            Color(1.0, 0.86, 0.42), time * 1.4)
    rr(Rect2(r.position.x + 16, r.position.y + 30, 18, r.size.y - 90),
        Color(1, 1, 1, 0.16), 9)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.15, 0.10, 0.27), Color(0.26, 0.16, 0.38))
    # studio backdrop: shelves, window light, hanging bulbs
    for i in range(4):
        var lx: float = W * (0.14 + float(i) * 0.24)
        draw_line(Vector2(lx, top_pad + 8), Vector2(lx, top_pad + 58),
            Color(0, 0, 0, 0.5), 4.0)
        circ(Vector2(lx, top_pad + 76), 24, Color(1.0, 0.82, 0.45, 0.28))
        circ(Vector2(lx, top_pad + 76), 12, Color(1.0, 0.87, 0.52))
    var rows: int = int(ceil(float(bottles.size()) / float(_cols())))
    for row in range(rows):
        var shelf_y: float = top_pad + 150.0 + float(row) * 364.0 + \
            (430.0 if rows == 1 else 308.0) + 24.0
        rr(Rect2(28, shelf_y, W - 56, 22), Color(0.38, 0.26, 0.17), 8)
        rr(Rect2(28, shelf_y, W - 56, 8), Color(0.55, 0.40, 0.26), 4)
    for i in range(3):
        var pip: Vector2 = Vector2(W * 0.5 - 52.0 + float(i) * 52.0, top_pad + 44)
        var pc: Color = Color(0.50, 0.95, 0.65) if i < round_i else (
            Color(1.0, 0.82, 0.45) if i == round_i else Color(1, 1, 1, 0.25))
        circ(pip, 16, pc)
        txt(str(i + 1), pip.x, pip.y + 9, 26, Color(0.15, 0.10, 0.27), 34)
    var tfrac: float = clampf(time_left / 420.0, 0.0, 1.0)
    rr(Rect2(70, top_pad + 70, W - 140, 14), Color(0, 0, 0, 0.4), 7)
    rr(Rect2(70, top_pad + 70, (W - 140.0) * tfrac, 14),
        Color(0.99, 0.72, 0.42) if time_left > 45.0 else Color(0.95, 0.42, 0.38), 7)
    txt("SORT THE SAND", W * 0.5, top_pad + 126, 38,
        Color(1.0, 0.90, 0.70), 520)
    for i in range(bottles.size()):
        _draw_bottle(i)
    # pour stream of falling grains
    if pour_anim > 0.0 and pour_src >= 0 and pour_dst >= 0:
        var a: Rect2 = _bottle_rect(pour_src)
        var b: Rect2 = _bottle_rect(pour_dst)
        var top_a: Vector2 = Vector2(a.get_center().x, a.position.y - 60.0)
        var top_b: Vector2 = Vector2(b.get_center().x, b.position.y - 30.0)
        var stream_col: Color = PALETTE[pour_col]
        for s in range(15):
            var f: float = float(s) / 14.0
            var p: Vector2 = top_a.lerp(top_b, f)
            p.y -= sin(f * PI) * 56.0
            p.x += sin(time * 22.0 + float(s) * 1.7) * 3.0
            circ(p, 6.0 - f * 2.0, stream_col)
    var ur: Rect2 = _undo_rect()
    var uc: Color = Color(0.36, 0.30, 0.58) if not undo_stack.is_empty() \
        else Color(0.28, 0.26, 0.40)
    if state != "play":
        uc = Color(0.30, 0.28, 0.42)
    rr(Rect2(ur.position.x, ur.position.y + 6, ur.size.x, ur.size.y),
        Color(0, 0, 0, 0.35), 18)
    rr(ur, uc, 18)
    rr_outline(ur, Color(0.85, 0.80, 1.0, 0.8), 18, 3)
    txt("UNDO POUR", ur.get_center().x, ur.get_center().y + 16, 40,
        Color.WHITE, ur.size.x - 14.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var alpha: float = 1.0 - float(pd["t"]) / 1.0
        circ(ppos, 6.0 * alpha + 2.0, Color(pcol.r, pcol.g, pcol.b, alpha))
    var pill: Rect2 = Rect2(40, H - 128, W - 80, 56)
    rr(pill, Color(0.10, 0.07, 0.20, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Top colour only. Match colours or use the spare bottle."
    txt(line, W * 0.5, H - 92, 26, Color.WHITE, W - 110.0)
