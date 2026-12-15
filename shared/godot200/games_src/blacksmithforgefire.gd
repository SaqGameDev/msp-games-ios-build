extends "res://scripts/game_base.gd"
## Blacksmith Forge Fire — portrait timing craft. Every piece has
## two phases. HEAT: a temperature needle sweeps back and forth;
## tap FORGE to lock the heat inside the green zone, or the piece
## is ruined. HAMMER: a beat marker sweeps the bar once, tap
## HAMMER exactly as it crosses each of the 3 target marks; a
## missed or mistimed strike ruins the piece. Forge 6 pieces to
## win; ruin 3 pieces and the forge goes cold.

const QUOTA: int = 6
const MAX_RUINED: int = 3
const STRIKES_NEEDED: int = 3
const MARK_TOL: float = 0.075
const PIECE_NAMES: Array = ["SWORD", "HORSESHOE", "AXE", "DAGGER", "HELMET", "PLOW BLADE", "KEY", "SHIELD BOSS"]
const PIECE_COLS: Array = [ Color(0.80, 0.84, 0.90), Color(0.72, 0.74, 0.80), Color(0.78, 0.80, 0.86), Color(0.84, 0.86, 0.92),
    Color(0.76, 0.78, 0.84), Color(0.70, 0.72, 0.78),
    Color(0.98, 0.80, 0.34), Color(0.82, 0.84, 0.88),
]

var phase: String = "heat"  # "heat" or "hammer"
var temp: float = 0.0  # 0..1 needle position
var temp_dir: float = 1.0
var green_lo: float = 0.58
var green_hi: float = 0.78
var heat_quality: float = 0.0  # 0..1, 1 = dead centre of green
var marker: float = 0.0  # 0..1 hammer beat marker
var marks: Array = [0.25, 0.52, 0.79]
var mark_idx: int = 0
var strikes_landed: int = 0
var pieces_done: int = 0
var ruined: int = 0
var piece_idx: int = 0
var hammer_anim: float = 0.0  # counts down after a strike
var flash_t: float = 0.0
var flash_good: bool = true
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Blacksmith Forge Fire", "tagline": "Heat it right, hammer on the beat!",
        "howto": ["HEAT: tap FORGE when the needle is in the green.", "HAMMER: tap as the marker crosses each target mark.",
            "Bad heat or a missed mark ruins the piece.",
            "Forge 6 pieces to win. Ruin 3 and the forge cools."],
        "bg": Color(0.16, 0.10, 0.08), "accent": Color(0.99, 0.62, 0.24),
        "accent2": Color(0.55, 0.92, 0.55)}

func start_game() -> void:
    pieces_done = 0
    ruined = 0
    piece_idx = 0
    state = "play"
    particles = []
    hammer_anim = 0.0
    flash_t = 0.0
    _next_piece()
    msg = "Heat the metal - lock it in the green!"
    msg_t = 3.4
    _update_hud()

func _next_piece() -> void:
    phase = "heat"
    temp = rng.randf_range(0.0, 0.25)
    temp_dir = 1.0
    var width: float = maxf(0.15, 0.22 - float(pieces_done) * 0.012)
    var centre: float = rng.randf_range(0.55, 0.82)
    green_lo = centre - width * 0.5
    green_hi = centre + width * 0.5
    heat_quality = 0.0
    marker = 0.0
    mark_idx = 0
    strikes_landed = 0
    marks = [rng.randf_range(0.18, 0.30), rng.randf_range(0.44, 0.58), rng.randf_range(0.72, 0.86)]

func _button_rect() -> Rect2:
    return Rect2(70, H - 330, W - 140, 150)

func _heat_bar() -> Rect2:
    return Rect2(60, top_pad + 430, W - 120, 56)

func _hammer_bar() -> Rect2:
    return Rect2(60, top_pad + 580, W - 120, 56)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("FORGED %d/%d   RUINED %d/%d" % [pieces_done, QUOTA, ruined, MAX_RUINED])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-260, 260), rng.randf_range(-380, -60)), "t": 0.0, "col": col})

func _piece_name() -> String:
    return String(PIECE_NAMES[piece_idx % PIECE_NAMES.size()])

func lock_heat() -> bool:
    if state != "play" or phase != "heat":
        return false
    if temp >= green_lo and temp <= green_hi:
        var centre: float = (green_lo + green_hi) * 0.5
        var half: float = (green_hi - green_lo) * 0.5
        heat_quality = 1.0 - absf(temp - centre) / half
        phase = "hammer"
        marker = 0.0
        mark_idx = 0
        strikes_landed = 0
        flash_t = 0.5
        flash_good = true
        _sfx("coin", 0.95 + heat_quality * 0.25)
        _burst(Vector2(W * 0.5, top_pad + 240), Color(0.99, 0.72, 0.30), 16)
        msg = "Perfect heat! Hammer on each mark!"
        if heat_quality < 0.45:
            msg = "Hot enough! Hammer on each mark!"
        msg_t = 2.6
        return true
    flash_t = 0.5
    flash_good = false
    var why: String = "Too cold - the metal cracked!"
    if temp > green_hi:
        why = "Too hot - the metal melted!"
    _ruin(why)
    return false

func hammer_strike() -> bool:
    if state != "play" or phase != "hammer":
        return false
    hammer_anim = 0.35
    if mark_idx >= marks.size():
        return false
    var target: float = float(marks[mark_idx])
    if absf(marker - target) <= MARK_TOL:
        strikes_landed += 1
        mark_idx += 1
        flash_t = 0.4
        flash_good = true
        _sfx("tap", 0.8 + float(strikes_landed) * 0.18)
        var bar: Rect2 = _hammer_bar()
        var sx: float = bar.position.x + bar.size.x * target
        _burst(Vector2(sx, bar.position.y), Color(0.99, 0.85, 0.40), 18)
        _burst(Vector2(W * 0.5, top_pad + 250), Color(0.99, 0.62, 0.24), 10)
        if strikes_landed >= STRIKES_NEEDED:
            _forge_piece()
        else:
            msg = "CLANG! Strike %d of %d!" % [strikes_landed, STRIKES_NEEDED]
            msg_t = 1.8
        return true
    flash_t = 0.5
    flash_good = false
    _ruin("Mistimed strike - the %s is ruined!" % _piece_name().to_lower())
    return false

func _forge_piece() -> void:
    var forged_name: String = _piece_name()
    pieces_done += 1
    piece_idx += 1
    var gained: int = 150 + int(heat_quality * 100.0)
    if ctx != null:
        ctx.add_score(gained)
    _sfx("coin", 1.25)
    _burst(Vector2(W * 0.5, top_pad + 230), Color(0.99, 0.85, 0.40), 26)
    _burst(Vector2(W * 0.5, top_pad + 230), Color(0.55, 0.98, 0.60), 16)
    msg = "%s forged! +%d" % [forged_name, gained]
    msg_t = 2.6
    _update_hud()
    if pieces_done >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "MASTER SMITH - ALL 6 PIECES FORGED!")
        return
    _next_piece()

func _ruin(reason: String) -> void:
    ruined += 1
    piece_idx += 1
    _sfx("bad", 0.85)
    _burst(Vector2(W * 0.5, top_pad + 240), Color(0.55, 0.52, 0.50), 18)
    msg = reason + "  Ruined %d/%d" % [ruined, MAX_RUINED]
    msg_t = 2.8
    _update_hud()
    if ruined >= MAX_RUINED and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "FORGE COLD - %d PIECES FORGED" % pieces_done)
        return
    _next_piece()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if hammer_anim > 0.0:
        hammer_anim -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play":
        if phase == "heat":
            var speed: float = 0.52 + float(pieces_done) * 0.045
            temp += temp_dir * speed * delta
            if temp >= 1.0:
                temp = 1.0
                temp_dir = -1.0
            elif temp <= 0.0:
                temp = 0.0
                temp_dir = 1.0
        else:
            var mspeed: float = 0.34 + float(pieces_done) * 0.028
            marker += mspeed * delta
            if mark_idx < marks.size():
                var target: float = float(marks[mark_idx])
                if marker > target + MARK_TOL:
                    flash_t = 0.5
                    flash_good = false
                    _ruin("You let a hammer mark pass by!")
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 640.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.85:
            kept.append(d)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        if _button_rect().grow(10.0).has_point(p):
            if phase == "heat":
                lock_heat()
            else:
                hammer_strike()

func smoke_exercise() -> Dictionary:
    var before_done: int = pieces_done
    temp = (green_lo + green_hi) * 0.5
    var locked: bool = lock_heat()
    var struck: bool = false
    if locked:
        marker = float(marks[0])
        struck = hammer_strike()
    return {"ok": locked and struck and strikes_landed >= 1, "phase": phase, "strikes": strikes_landed, "forged": pieces_done, "before": before_done}

func _metal_col() -> Color:
    # cold steel -> dull red -> orange -> bright yellow-white
    if phase == "hammer":
        return Color(0.99, 0.66, 0.26)
    if temp < 0.35:
        return Color(0.45, 0.48, 0.55).lerp(Color(0.72, 0.30, 0.22), temp / 0.35)
    if temp < 0.7:
        return Color(0.72, 0.30, 0.22).lerp(Color(0.97, 0.55, 0.20), (temp - 0.35) / 0.35)
    return Color(0.97, 0.55, 0.20).lerp(Color(1.0, 0.92, 0.62), (temp - 0.7) / 0.3)

func _draw_piece(center: Vector2) -> void:
    var col: Color = PIECE_COLS[piece_idx % PIECE_COLS.size()]
    var glow: Color = _metal_col()
    var kind: int = piece_idx % 4
    # glowing workpiece on the anvil
    rr(Rect2(center.x - 120, center.y - 16, 240, 32), glow, 14)
    rr(Rect2(center.x - 120, center.y - 16, 240, 12), Color(1, 1, 1, 0.35), 6)
    # small icon of what it will become, floating above
    var ic: Vector2 = center + Vector2(190, -96)
    circ(ic, 44, Color(0.10, 0.08, 0.07, 0.85))
    ring(ic, 44, Color(0.99, 0.72, 0.34), 4.0)
    if kind == 0:
        # sword
        var blade: PackedVector2Array = PackedVector2Array([ ic + Vector2(-8, -30), ic + Vector2(8, -30), ic + Vector2(4, 14), ic + Vector2(-4, 14)])
        draw_colored_polygon(blade, col)
        rr(Rect2(ic.x - 22, ic.y + 14, 44, 9), Color(0.98, 0.80, 0.34), 4)
        rr(Rect2(ic.x - 5, ic.y + 23, 10, 16), Color(0.50, 0.34, 0.20), 4)
    elif kind == 1:
        # horseshoe
        draw_arc(ic + Vector2(0, 4), 26.0, PI * 0.95, PI * 2.05, 32, col, 15.0, true)
        for k in range(5):
            var ang: float = PI * (1.05 + float(k) * 0.225)
            circ(ic + Vector2(cos(ang), sin(ang)) * 26.0 + Vector2(0, 4), 3.5, Color(0.25, 0.25, 0.30))
    elif kind == 2:
        # axe
        draw_line(ic + Vector2(-14, 32), ic + Vector2(10, -28), Color(0.55, 0.38, 0.22), 11.0)
        var head: PackedVector2Array = PackedVector2Array([ ic + Vector2(2, -30), ic + Vector2(34, -20), ic + Vector2(32, 6), ic + Vector2(0, -2)])
        draw_colored_polygon(head, col)
    else:
        # key
        ring(ic + Vector2(-14, -12), 15, col, 8.0)
        draw_line(ic + Vector2(-4, -2), ic + Vector2(24, 26), col, 9.0)
        draw_line(ic + Vector2(14, 16), ic + Vector2(26, 12), col, 8.0)
        draw_line(ic + Vector2(22, 24), ic + Vector2(34, 20), col, 8.0)

func _draw_forge() -> void:
    # brick forge mouth with animated flames, behind the anvil
    var mouth: Rect2 = Rect2(70, top_pad + 58, W - 140, 300)
    rr(mouth, Color(0.30, 0.18, 0.14), 26)
    for row in range(4):
        for col_i in range(6):
            var bx: float = mouth.position.x + 16.0 + float(col_i) * 94.0
            var by: float = mouth.position.y + 14.0 + float(row) * 56.0
            var off: float = 46.0 if row % 2 == 1 else 0.0
            rr(Rect2(bx + off - 40.0, by, 84, 44), Color(0.42, 0.25, 0.19), 8)
    var inner: Rect2 = Rect2(mouth.position.x + 70, mouth.position.y + 52, mouth.size.x - 140, 232)
    rr(inner, Color(0.12, 0.06, 0.05), 60)
    # coals
    for k in range(9):
        var cx: float = inner.position.x + 40.0 + float(k) * 46.0
        var flick: float = 0.75 + sin(time * 7.0 + float(k) * 1.7) * 0.25
        circ(Vector2(cx, inner.position.y + inner.size.y - 26), 21, Color(0.95 * flick, 0.42 * flick, 0.14))
        circ(Vector2(cx - 6, inner.position.y + inner.size.y - 34), 10, Color(1.0, 0.72 * flick, 0.28))
    # flames
    for k in range(7):
        var fx: float = inner.position.x + 56.0 + float(k) * 54.0
        var fh: float = 74.0 + sin(time * 9.0 + float(k) * 2.3) * 22.0
        var base_y: float = inner.position.y + inner.size.y - 30.0
        var flame: PackedVector2Array = PackedVector2Array([ Vector2(fx - 24, base_y), Vector2(fx + sin(time * 6.0 +
                float(k)) * 8.0, base_y - fh), Vector2(fx + 24, base_y)])
        draw_colored_polygon(flame, Color(0.98, 0.55, 0.18, 0.9))
        circ(Vector2(fx, base_y - fh * 0.32), 13, Color(1.0, 0.85, 0.38, 0.95))

func _draw_anvil(center: Vector2) -> void:
    var steel: Color = Color(0.36, 0.40, 0.48)
    var dark: Color = Color(0.24, 0.27, 0.34)
    # stump
    rr(Rect2(center.x - 86, center.y + 78, 172, 66), Color(0.48, 0.33, 0.20), 12)
    for k in range(4):
        var lx: float = center.x - 60.0 + float(k) * 40.0
        draw_line(Vector2(lx, center.y + 86), Vector2(lx, center.y + 136), Color(0.38, 0.25, 0.15), 6.0)
    # anvil body, horn and waist
    var horn: PackedVector2Array = PackedVector2Array([ center + Vector2(96, 18), center + Vector2(196, 44), center + Vector2(96, 58)])
    draw_colored_polygon(horn, steel)
    rr(Rect2(center.x - 150, center.y + 14, 250, 46), steel, 12)
    rr(Rect2(center.x - 150, center.y + 14, 250, 14), Color(0.58, 0.63, 0.72), 7)
    rr(Rect2(center.x - 52, center.y + 58, 104, 26), dark, 8)
    rr(Rect2(center.x - 84, center.y + 80, 168, 20), dark, 8)
    # hammer, swings down briefly after a strike
    var swing: float = 0.0
    if hammer_anim > 0.0:
        swing = sin((0.35 - hammer_anim) / 0.35 * PI) * 46.0
    var grip: Vector2 = center + Vector2(150, -128 + swing)
    var head_p: Vector2 = center + Vector2(36, -52 + swing * 1.5)
    draw_line(grip, head_p, Color(0.55, 0.38, 0.22), 17.0)
    var hrect: Rect2 = Rect2(head_p.x - 52, head_p.y - 30, 104, 56)
    rr(hrect, Color(0.42, 0.46, 0.55), 12)
    rr(Rect2(hrect.position.x, hrect.position.y, hrect.size.x, 16), Color(0.62, 0.67, 0.76), 8)
    circ(grip, 17, Color(0.92, 0.68, 0.50))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.15, 0.12), Color(0.12, 0.08, 0.07))
    txt("NOW FORGING: " + _piece_name(), W * 0.5, top_pad + 42, 34, Color(0.99, 0.82, 0.52), W - 80.0)
    _draw_forge()
    var anvil_c: Vector2 = Vector2(W * 0.5 - 30, top_pad + 310)
    _draw_anvil(anvil_c)
    _draw_piece(anvil_c + Vector2(0, -2))
    # progress pips: forged green, ruined red, remaining grey
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 2.5) * 62.0
        var pc: Color = Color(0.45, 0.42, 0.40)
        if k < pieces_done:
            pc = Color(0.50, 0.92, 0.55)
        circ(Vector2(px, top_pad + 396), 17, pc)
        if k < pieces_done:
            draw_line(Vector2(px - 8, top_pad + 396), Vector2(px - 2, top_pad + 403), Color.WHITE, 5.0)
            draw_line(Vector2(px - 2, top_pad + 403), Vector2(px + 9, top_pad + 387), Color.WHITE, 5.0)
    for k in range(MAX_RUINED):
        var rx: float = W - 70.0 - float(k) * 46.0
        var rc: Color = Color(0.92, 0.38, 0.34) if k < ruined \
            else Color(0.45, 0.42, 0.40)
        circ(Vector2(rx, top_pad + 42), 15, rc)
        draw_line(Vector2(rx - 7, top_pad + 35), Vector2(rx + 7, top_pad + 49), Color.WHITE, 4.5)
        draw_line(Vector2(rx + 7, top_pad + 35), Vector2(rx - 7, top_pad + 49), Color.WHITE, 4.5)
    # HEAT bar
    var hb: Rect2 = _heat_bar()
    var heat_active: bool = phase == "heat"
    txt("1. HEAT - LOCK IN THE GREEN", W * 0.5, hb.position.y - 16, 28, Color(0.99, 0.85, 0.55) if heat_active else Color(0.62, 0.56, 0.50), W - 80.0)
    rr(Rect2(hb.position.x, hb.position.y + 6, hb.size.x, hb.size.y), Color(0, 0, 0, 0.4), 16)
    rr(hb, Color(0.30, 0.34, 0.44), 16)
    rr(Rect2(hb.position.x + hb.size.x * 0.35, hb.position.y, hb.size.x * 0.35, hb.size.y), Color(0.85, 0.45, 0.22), 4)
    rr(Rect2(hb.position.x + hb.size.x * 0.7, hb.position.y, hb.size.x * 0.3, hb.size.y), Color(0.95, 0.72, 0.26), 4)
    var gz: Rect2 = Rect2(hb.position.x + hb.size.x * green_lo, hb.position.y - 6, hb.size.x * (green_hi - green_lo), hb.size.y + 12)
    rr(gz, Color(0.42, 0.92, 0.50, 0.92 if heat_active else 0.45), 12)
    rr_outline(gz, Color.WHITE, 12, 4)
    var nx: float = hb.position.x + hb.size.x * temp
    draw_line(Vector2(nx, hb.position.y - 18), Vector2(nx, hb.position.y + hb.size.y + 18), Color.WHITE, 7.0)
    var needle: PackedVector2Array = PackedVector2Array([ Vector2(nx - 14, hb.position.y - 34), Vector2(nx + 14, hb.position.y - 34),
        Vector2(nx, hb.position.y - 14)])
    draw_colored_polygon(needle, Color.WHITE)
    txt("COLD", hb.position.x + 52, hb.position.y + 40, 24, Color.WHITE, 110)
    txt("MELTING", hb.position.x + hb.size.x - 66, hb.position.y + 40, 24, Color(0.35, 0.18, 0.08), 140)
    # HAMMER bar
    var mb: Rect2 = _hammer_bar()
    var hammer_active: bool = phase == "hammer"
    txt("2. HAMMER - TAP ON EACH MARK  (%d/%d)" % [strikes_landed, STRIKES_NEEDED], W * 0.5, mb.position.y - 16, 28,
        Color(0.99, 0.85, 0.55) if hammer_active else Color(0.62, 0.56, 0.50),
        W - 80.0)
    rr(Rect2(mb.position.x, mb.position.y + 6, mb.size.x, mb.size.y), Color(0, 0, 0, 0.4), 16)
    rr(mb, Color(0.34, 0.28, 0.24) if hammer_active else Color(0.26, 0.23, 0.21), 16)
    rr_outline(mb, Color(0.99, 0.72, 0.34) if hammer_active
        else Color(0.50, 0.44, 0.38), 16, 4)
    for k in range(marks.size()):
        var mx: float = mb.position.x + mb.size.x * float(marks[k])
        var done_mark: bool = k < mark_idx
        var is_next: bool = hammer_active and k == mark_idx
        var mc: Color = Color(0.50, 0.92, 0.55) if done_mark \
            else Color(0.99, 0.85, 0.40)
        if is_next:
            var pulse: float = 0.5 + sin(time * 8.0) * 0.3
            rr(Rect2(mx - mb.size.x * MARK_TOL, mb.position.y + 4, mb.size.x * MARK_TOL * 2.0, mb.size.y - 8), Color(0.55, 0.98, 0.60, pulse), 10)
        star(Vector2(mx, mb.get_center().y), 24 if is_next else 19, mc)
        txt(str(k + 1), mx, mb.position.y + mb.size.y + 34, 26, mc, 60)
    if hammer_active:
        var mx2: float = mb.position.x + mb.size.x * clampf(marker, 0.0, 1.0)
        draw_line(Vector2(mx2, mb.position.y - 14), Vector2(mx2, mb.position.y + mb.size.y + 14), Color.WHITE, 7.0)
        circ(Vector2(mx2, mb.position.y - 22), 11, Color.WHITE)
    # flash feedback
    if flash_t > 0.0:
        var fa: float = clampf(flash_t, 0.0, 0.45)
        var fc: Color = Color(0.55, 0.98, 0.60, fa) if flash_good \
            else Color(0.96, 0.36, 0.30, fa)
        rr(Rect2(24, top_pad + 8, W - 48, 780), fc, 24)
    # big action button
    var btn: Rect2 = _button_rect()
    var btn_col: Color = Color(0.92, 0.48, 0.18) if phase == "heat" \
        else Color(0.98, 0.68, 0.22)
    rr(Rect2(btn.position.x, btn.position.y + 8, btn.size.x, btn.size.y), Color(0, 0, 0, 0.45), 28)
    rr(btn, btn_col, 28)
    rr_outline(btn, Color(1, 1, 1, 0.9), 28, 5)
    var label: String = "FORGE!  LOCK HEAT" if phase == "heat" else "HAMMER!"
    txt(label, btn.get_center().x, btn.get_center().y + 22, 52, Color.WHITE, btn.size.x - 30.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.85
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.14, 0.09, 0.07, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Lock the heat in green, then hammer on the marks."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)
