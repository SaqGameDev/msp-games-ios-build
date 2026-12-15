extends "res://scripts/game_base.gd"
## Sushi Counter Chef — cooking craft. Each roll has two phases:
## slice the fish 3 times by tapping SLICE while the sweeping
## marker is inside the green zone, then tap 4 ingredients in the
## exact order shown on the order ticket. Finish 6 rolls to win.
## A bad slice or a wrong ingredient is a strike; 3 strikes loses.

const QUOTA: int = 6
const MAX_STRIKES: int = 3
const SLICES_NEEDED: int = 3
const ING_NAMES: Array = ["RICE", "NORI", "TUNA", "AVOCADO"]
const ING_COLS: Array = [Color(0.99, 0.97, 0.92), Color(0.16, 0.38, 0.30), Color(0.96, 0.48, 0.52), Color(0.55, 0.82, 0.42)]

var rolls_done: int = 0
var strikes: int = 0
var phase: String = "slice"
var slices_done: int = 0
var marker: float = 0.0
var marker_dir: float = 1.0
var zone_lo: float = 0.42
var zone_hi: float = 0.58
var sequence: Array = []
var seq_idx: int = 0
var added: Array = []
var knife_t: float = 0.0
var flash_t: float = 0.0
var flash_good: bool = true
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Sushi Counter Chef", "tagline": "Slice clean, roll in order!", "howto": ["Tap SLICE when the marker is in the green zone.", "Make 3 clean slices on the fish.", "Then tap the 4 ingredients in ticket order.", "Finish 6 rolls to win. 3 strikes loses."], "bg": Color(0.20, 0.16, 0.22), "accent": Color(0.96, 0.48, 0.52), "accent2": Color(0.55, 0.82, 0.42)}

func start_game() -> void:
    rolls_done = 0
    strikes = 0
    state = "play"
    particles = []
    _new_roll()
    msg = "Roll 1: slice the fish in the green zone!"
    msg_t = 3.6
    _update_hud()

func _new_roll() -> void:
    phase = "slice"
    slices_done = 0
    seq_idx = 0
    added = []
    marker = 0.0
    marker_dir = 1.0
    _new_zone()
    sequence = [0, 1, 2, 3]
    sequence.shuffle()

func _new_zone() -> void:
    var width: float = maxf(0.11, 0.19 - float(rolls_done) * 0.012)
    var center: float = rng.randf_range(0.22, 0.78)
    zone_lo = clampf(center - width * 0.5, 0.03, 0.97 - width)
    zone_hi = zone_lo + width

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROLLS %d/%d   STRIKES %d/%d" % [rolls_done, QUOTA, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-320.0, -80.0)), "t": 0.0, "col": col})

func _bar_rect() -> Rect2:
    return Rect2(70.0, 585.0, W - 140.0, 46.0)

func _slice_btn() -> Rect2:
    return Rect2(170.0, 1022.0, 380.0, 96.0)

func _ing_rect(i: int) -> Rect2:
    return Rect2(36.0 + float(i) * 168.0, 852.0, 152.0, 140.0)

func _strike(why: String) -> void:
    strikes += 1
    flash_t = 0.55
    flash_good = false
    _sfx("bad", 0.9)
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "COUNTER CLOSED - %d ROLLS MADE" % rolls_done)
    else:
        msg = why + " Strike %d/%d" % [strikes, MAX_STRIKES]
        msg_t = 2.8

func slice_action() -> bool:
    if state != "play" or phase != "slice":
        return false
    knife_t = 0.35
    var bar: Rect2 = _bar_rect()
    var knife_x: float = bar.position.x + bar.size.x * marker
    if marker >= zone_lo and marker <= zone_hi:
        slices_done += 1
        flash_t = 0.45
        flash_good = true
        _sfx("tap", 1.15 + float(slices_done) * 0.12)
        _burst(Vector2(knife_x, 470.0), Color(0.99, 0.75, 0.72), 14)
        if ctx != null:
            ctx.add_score(40)
        if slices_done >= SLICES_NEEDED:
            phase = "roll"
            seq_idx = 0
            added = []
            _sfx("good", 1.1)
            msg = "Clean cuts! Now tap ingredients in ticket order."
            msg_t = 3.0
        else:
            msg = "Clean slice! %d/%d" % [slices_done, SLICES_NEEDED]
            msg_t = 1.8
            _new_zone()
        return true
    _burst(Vector2(knife_x, 470.0), Color(0.92, 0.38, 0.34), 12)
    _strike("Ragged cut!")
    if state == "play":
        _new_zone()
    return false

func tap_ingredient(id: int) -> bool:
    if state != "play" or phase != "roll":
        return false
    if id < 0 or id > 3 or seq_idx >= sequence.size():
        return false
    var want: int = int(sequence[seq_idx])
    var rect: Rect2 = _ing_rect(id)
    if id != want:
        _burst(rect.get_center(), Color(0.92, 0.38, 0.34), 12)
        _strike("Wrong ingredient - ticket wants " + str(ING_NAMES[want]) + "!")
        return false
    added.append(id)
    seq_idx += 1
    var col: Color = ING_COLS[id]
    _sfx("pop", 1.0 + float(seq_idx) * 0.14)
    _burst(rect.get_center(), col, 12)
    if ctx != null:
        ctx.add_score(50)
    if seq_idx >= sequence.size():
        rolls_done += 1
        _sfx("coin", 1.15)
        _burst(Vector2(W * 0.5, 730.0), Color(0.99, 0.85, 0.45), 26)
        if ctx != null:
            ctx.add_score(150)
        _update_hud()
        if rolls_done >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "MASTER CHEF - 6 PERFECT ROLLS!")
            return true
        msg = "Roll %d served! Next order up." % rolls_done
        msg_t = 2.6
        _new_roll()
        return true
    msg = "Good. Next: " + str(ING_NAMES[int(sequence[seq_idx])])
    msg_t = 1.8
    return true

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if knife_t > 0.0:
        knife_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play" and phase == "slice":
        var speed: float = 0.85 + float(rolls_done) * 0.09 + float(slices_done) * 0.07
        marker += marker_dir * speed * delta
        if marker >= 1.0:
            marker = 1.0
            marker_dir = -1.0
        elif marker <= 0.0:
            marker = 0.0
            marker_dir = 1.0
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
        if phase == "slice":
            if _slice_btn().grow(8.0).has_point(p):
                slice_action()
            return
        for i in range(4):
            if _ing_rect(i).grow(6.0).has_point(p):
                tap_ingredient(i)
                return

func smoke_exercise() -> Dictionary:
    phase = "slice"
    slices_done = 0
    marker = (zone_lo + zone_hi) * 0.5
    var sliced: bool = slice_action()
    var after_slice: int = slices_done
    phase = "roll"
    seq_idx = 0
    added = []
    var first_id: int = int(sequence[0])
    var tapped: bool = tap_ingredient(first_id)
    return {"ok": sliced and after_slice == 1 and tapped and seq_idx == 1, "slices": after_slice, "seq": seq_idx, "strikes": strikes}

func _draw_lantern(c: Vector2, col: Color) -> void:
    draw_line(Vector2(c.x, top_pad), Vector2(c.x, c.y - 34.0), Color(0.12, 0.10, 0.12), 4.0)
    circ(c + Vector2(0, -8), 34.0, Color(col.r, col.g, col.b, 0.30))
    circ(c, 30.0, col)
    circ(c + Vector2(0, -16), 24.0, col)
    circ(c + Vector2(0, 16), 24.0, col)
    for k in range(3):
        var yy: float = c.y - 18.0 + float(k) * 18.0
        draw_line(Vector2(c.x - 27.0, yy), Vector2(c.x + 27.0, yy), Color(0, 0, 0, 0.18), 4.0)
    rr(Rect2(c.x - 14.0, c.y - 40.0, 28.0, 12.0), Color(0.25, 0.18, 0.14), 4)
    rr(Rect2(c.x - 14.0, c.y + 28.0, 28.0, 12.0), Color(0.25, 0.18, 0.14), 4)

func _draw_fish() -> void:
    var board: Rect2 = Rect2(90.0, 330.0, W - 180.0, 190.0)
    rr(Rect2(board.position.x, board.position.y + 8.0, board.size.x, board.size.y), Color(0, 0, 0, 0.35), 22)
    rr(board, Color(0.82, 0.66, 0.44), 22)
    for k in range(4):
        var yy: float = board.position.y + 36.0 + float(k) * 42.0
        draw_line(Vector2(board.position.x + 18.0, yy), Vector2(board.position.x + board.size.x - 18.0, yy), Color(0.62, 0.46, 0.28, 0.55), 5.0)
    rr_outline(board, Color(0.55, 0.40, 0.24), 22, 4)
    var fillet: Rect2 = Rect2(150.0, 372.0, W - 300.0, 108.0)
    rr(fillet, Color(0.96, 0.52, 0.50), 42)
    rr(Rect2(fillet.position.x + 14.0, fillet.position.y + 12.0, fillet.size.x - 28.0, 34.0), Color(0.99, 0.68, 0.62), 20)
    for k in range(7):
        var xx: float = fillet.position.x + 42.0 + float(k) * 58.0
        draw_line(Vector2(xx, fillet.position.y + 14.0), Vector2(xx - 22.0, fillet.position.y + fillet.size.y - 14.0), Color(1, 1, 1, 0.45), 7.0)
    for k in range(slices_done):
        var cut_x: float = fillet.position.x + fillet.size.x * (0.28 + float(k) * 0.24)
        draw_line(Vector2(cut_x, fillet.position.y - 6.0), Vector2(cut_x - 16.0, fillet.position.y + fillet.size.y + 6.0), Color(0.45, 0.18, 0.18), 8.0)
        rr(Rect2(cut_x + 8.0, fillet.position.y + 18.0, 34.0, 72.0), Color(0.98, 0.62, 0.58), 12)
    txt("FRESH TUNA", W * 0.5, 362.0, 27, Color(0.45, 0.30, 0.16), 320.0)

func _draw_knife() -> void:
    var bar: Rect2 = _bar_rect()
    var kx: float = bar.position.x + bar.size.x * marker
    var dip: float = 34.0 if knife_t > 0.0 else sin(time * 5.0) * 5.0
    var blade: PackedVector2Array = PackedVector2Array([Vector2(kx - 8.0, 300.0 + dip), Vector2(kx + 86.0, 318.0 + dip), Vector2(kx + 92.0, 344.0 + dip), Vector2(kx - 8.0, 344.0 + dip)])
    draw_colored_polygon(blade, Color(0.86, 0.90, 0.94))
    draw_line(Vector2(kx - 8.0, 344.0 + dip), Vector2(kx + 92.0, 344.0 + dip), Color(0.55, 0.62, 0.70), 5.0)
    rr(Rect2(kx - 78.0, 306.0 + dip, 74.0, 30.0), Color(0.30, 0.20, 0.14), 12)
    circ(Vector2(kx - 58.0, 321.0 + dip), 5.0, Color(0.85, 0.78, 0.60))
    circ(Vector2(kx - 32.0, 321.0 + dip), 5.0, Color(0.85, 0.78, 0.60))

func _draw_slice_bar() -> void:
    var bar: Rect2 = _bar_rect()
    txt("SLICE %d/%d - TAP IN THE GREEN" % [mini(slices_done + 1, SLICES_NEEDED), SLICES_NEEDED], W * 0.5, 572.0, 29, Color(0.99, 0.90, 0.76), W - 80.0)
    rr(Rect2(bar.position.x, bar.position.y + 6.0, bar.size.x, bar.size.y), Color(0, 0, 0, 0.35), 16)
    rr(bar, Color(0.72, 0.30, 0.28), 16)
    var zx: float = bar.position.x + bar.size.x * zone_lo
    var zw: float = bar.size.x * (zone_hi - zone_lo)
    rr(Rect2(zx - 26.0, bar.position.y, zw + 52.0, bar.size.y), Color(0.95, 0.78, 0.32), 14)
    rr(Rect2(zx, bar.position.y, zw, bar.size.y), Color(0.38, 0.85, 0.42), 12)
    rr_outline(bar, Color(0.16, 0.12, 0.14), 16, 4)
    var mx: float = bar.position.x + bar.size.x * marker
    var in_zone: bool = marker >= zone_lo and marker <= zone_hi
    var mcol: Color = Color(0.45, 1.0, 0.50) if in_zone else Color.WHITE
    draw_line(Vector2(mx, bar.position.y - 18.0), Vector2(mx, bar.position.y + bar.size.y + 18.0), mcol, 9.0)
    var tri: PackedVector2Array = PackedVector2Array([Vector2(mx - 16.0, bar.position.y - 34.0), Vector2(mx + 16.0, bar.position.y - 34.0), Vector2(mx, bar.position.y - 14.0)])
    draw_colored_polygon(tri, mcol)
    if flash_t > 0.0:
        var fcol: Color = Color(0.45, 1.0, 0.50, flash_t) if flash_good else Color(1.0, 0.35, 0.30, flash_t)
        rr_outline(bar.grow(10.0), fcol, 20, 8)

func _draw_roll() -> void:
    var c: Vector2 = Vector2(W * 0.5, 742.0)
    circ(c + Vector2(0, 10.0), 96.0, Color(0, 0, 0, 0.30))
    circ(c, 96.0, Color(0.92, 0.90, 0.86))
    circ(c, 82.0, Color(0.98, 0.96, 0.92))
    var has_nori: bool = added.has(1)
    var has_rice: bool = added.has(0)
    if has_nori:
        circ(c, 66.0, Color(0.14, 0.34, 0.27))
    if has_rice:
        circ(c, 56.0, Color(0.99, 0.97, 0.92))
        for k in range(14):
            var ang: float = float(k) * TAU / 14.0
            circ(c + Vector2(cos(ang), sin(ang)) * 46.0, 6.0, Color(0.90, 0.87, 0.80))
    if added.has(2):
        circ(c + Vector2(-16.0, -6.0), 24.0, Color(0.96, 0.48, 0.52))
        circ(c + Vector2(-22.0, -13.0), 8.0, Color(0.99, 0.68, 0.64))
    if added.has(3):
        circ(c + Vector2(20.0, 12.0), 20.0, Color(0.55, 0.82, 0.42))
        circ(c + Vector2(20.0, 12.0), 10.0, Color(0.78, 0.93, 0.60))
    if added.is_empty():
        txt("YOUR ROLL", c.x, c.y + 10.0, 28, Color(0.55, 0.50, 0.45), 220.0)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 2.5) * 62.0
        var done: bool = k < rolls_done
        circ(Vector2(px, 232.0), 24.0, Color(0.16, 0.38, 0.30) if done else Color(1, 1, 1, 0.22))
        circ(Vector2(px, 232.0), 15.0, Color(0.99, 0.97, 0.92) if done else Color(1, 1, 1, 0.14))
        if done:
            circ(Vector2(px, 232.0), 7.0, Color(0.96, 0.48, 0.52))

func _draw_ticket() -> void:
    txt("ORDER TICKET - TAP IN THIS ORDER", W * 0.5, 562.0, 27, Color(0.99, 0.90, 0.76), W - 80.0)
    for k in range(sequence.size()):
        var id: int = int(sequence[k])
        var chip: Rect2 = Rect2(96.0 + float(k) * 136.0, 578.0, 124.0, 54.0)
        var done: bool = k < seq_idx
        var current: bool = k == seq_idx and phase == "roll"
        var bg: Color = Color(0.38, 0.85, 0.42) if done else Color(0.97, 0.94, 0.86)
        if current:
            var pulse: float = 0.75 + sin(time * 7.0) * 0.25
            rr(chip.grow(6.0), Color(0.99, 0.82, 0.40, pulse), 16)
        rr(chip, bg, 14)
        var col: Color = ING_COLS[id]
        circ(Vector2(chip.position.x + 26.0, chip.get_center().y), 16.0, col)
        ring(Vector2(chip.position.x + 26.0, chip.get_center().y), 16.0, Color(0, 0, 0, 0.25), 3.0)
        txt(str(ING_NAMES[id]), chip.get_center().x + 16.0, chip.get_center().y + 9.0, 23, Color(0.25, 0.20, 0.16), 92.0)

func _draw_ingredient_icon(id: int, c: Vector2) -> void:
    if id == 0:
        var bowl: PackedVector2Array = PackedVector2Array([c + Vector2(-44.0, -6.0), c + Vector2(44.0, -6.0), c + Vector2(28.0, 34.0), c + Vector2(-28.0, 34.0)])
        draw_colored_polygon(bowl, Color(0.30, 0.45, 0.75))
        circ(c + Vector2(-22.0, -14.0), 20.0, Color(0.99, 0.97, 0.92))
        circ(c + Vector2(4.0, -22.0), 24.0, Color(0.99, 0.97, 0.92))
        circ(c + Vector2(28.0, -13.0), 18.0, Color(0.99, 0.97, 0.92))
    elif id == 1:
        rr(Rect2(c.x - 40.0, c.y - 34.0, 80.0, 68.0), Color(0.14, 0.36, 0.28), 8)
        for k in range(3):
            var yy: float = c.y - 18.0 + float(k) * 18.0
            draw_line(Vector2(c.x - 34.0, yy), Vector2(c.x + 34.0, yy), Color(0.30, 0.58, 0.44), 5.0)
    elif id == 2:
        rr(Rect2(c.x - 44.0, c.y - 26.0, 88.0, 52.0), Color(0.96, 0.48, 0.52), 20)
        draw_line(Vector2(c.x - 28.0, c.y - 18.0), Vector2(c.x - 40.0, c.y + 18.0), Color(1, 1, 1, 0.55), 7.0)
        draw_line(Vector2(c.x + 2.0, c.y - 18.0), Vector2(c.x - 10.0, c.y + 18.0), Color(1, 1, 1, 0.55), 7.0)
        draw_line(Vector2(c.x + 32.0, c.y - 18.0), Vector2(c.x + 20.0, c.y + 18.0), Color(1, 1, 1, 0.55), 7.0)
    else:
        circ(c + Vector2(0, 4.0), 36.0, Color(0.30, 0.55, 0.28))
        circ(c + Vector2(0, -8.0), 28.0, Color(0.30, 0.55, 0.28))
        circ(c + Vector2(0, 2.0), 27.0, Color(0.72, 0.92, 0.52))
        circ(c + Vector2(0, 10.0), 13.0, Color(0.55, 0.38, 0.22))
        circ(c + Vector2(-4.0, 5.0), 5.0, Color(0.75, 0.58, 0.38))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.32, 0.22, 0.30), Color(0.18, 0.13, 0.20))
    for k in range(6):
        var lx: float = 30.0 + float(k) * 132.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, H), Color(0, 0, 0, 0.16), 5.0)
    _draw_lantern(Vector2(92.0, top_pad + 92.0), Color(0.94, 0.42, 0.38))
    _draw_lantern(Vector2(W - 92.0, top_pad + 92.0), Color(0.98, 0.72, 0.34))
    var phase_line: String = "PHASE 1 - SLICE THE FISH" if phase == "slice" else "PHASE 2 - BUILD THE ROLL"
    txt(phase_line, W * 0.5, top_pad + 52.0, 34, Color(0.99, 0.90, 0.76), W - 60.0)
    rr(Rect2(0.0, 300.0, W, 240.0), Color(0.45, 0.32, 0.22), 0)
    draw_line(Vector2(0.0, 300.0), Vector2(W, 300.0), Color(0.62, 0.45, 0.30), 8.0)
    _draw_fish()
    _draw_knife()
    if phase == "slice":
        _draw_slice_bar()
        _draw_roll()
    else:
        _draw_ticket()
        _draw_roll()
    for i in range(4):
        var rect: Rect2 = _ing_rect(i)
        var active: bool = phase == "roll"
        var used: bool = added.has(i)
        rr(Rect2(rect.position.x, rect.position.y + 7.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
        var bg: Color = Color(0.97, 0.94, 0.86) if active else Color(0.72, 0.68, 0.64)
        if used:
            bg = Color(0.62, 0.88, 0.62)
        rr(rect, bg, 20)
        rr_outline(rect, Color(0.35, 0.26, 0.20), 20, 4)
        _draw_ingredient_icon(i, rect.get_center() + Vector2(0, -18.0))
        txt(str(ING_NAMES[i]), rect.get_center().x, rect.position.y + rect.size.y - 18.0, 26, Color(0.25, 0.20, 0.16), 144.0)
        if used:
            txt("IN!", rect.position.x + rect.size.x - 30.0, rect.position.y + 34.0, 24, Color(0.20, 0.55, 0.25), 56.0)
    var btn: Rect2 = _slice_btn()
    if phase == "slice":
        var in_zone: bool = marker >= zone_lo and marker <= zone_hi
        var bcol: Color = Color(0.38, 0.85, 0.42) if in_zone else Color(0.92, 0.42, 0.38)
        rr(Rect2(btn.position.x, btn.position.y + 8.0, btn.size.x, btn.size.y), Color(0, 0, 0, 0.40), 24)
        rr(btn, bcol, 24)
        rr_outline(btn, Color.WHITE, 24, 5)
        txt("SLICE!", btn.get_center().x, btn.get_center().y + 17.0, 52, Color.WHITE, 340.0)
    else:
        rr(btn, Color(0.30, 0.24, 0.30, 0.85), 24)
        txt("TAP INGREDIENTS ABOVE", btn.get_center().x, btn.get_center().y + 13.0, 34, Color(0.99, 0.90, 0.76), 360.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.10, 0.16, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Slice in the green, then follow the ticket."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)
