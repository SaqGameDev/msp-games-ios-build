extends "res://scripts/game_base.gd"
## Tailor Measuring Tape — portrait craft puzzle. Each pattern
## piece needs an exact length in centimetres. Stretch or shrink
## the measuring tape with the -5/-1/+1/+5 buttons (or tap along
## the tape track), then press CUT. Within 1 cm is a perfect cut,
## within 3 cm still fits for fewer points, anything else wastes
## the fabric and is a strike. Cut 8 pieces to finish the outfit;
## 3 strikes and the cloth runs out.

const QUOTA: int = 8
const MAX_STRIKES: int = 3
const MIN_CM: int = 10
const MAX_CM: int = 80
const PIECE_NAMES: Array = ["SLEEVE", "SCARF", "APRON STRAP",
    "DRESS HEM", "CURTAIN", "SHIRT PANEL", "TROUSER LEG",
    "TABLE RUNNER", "WAISTBAND", "VEIL"]
const FABRIC_COLS: Array = [
    Color(0.92, 0.45, 0.52), Color(0.40, 0.72, 0.92),
    Color(0.98, 0.76, 0.34), Color(0.62, 0.50, 0.92),
    Color(0.46, 0.84, 0.58), Color(0.96, 0.60, 0.34),
    Color(0.42, 0.62, 0.86), Color(0.94, 0.52, 0.78),
    Color(0.52, 0.86, 0.82), Color(0.98, 0.88, 0.66),
]
const BTN_DELTAS: Array = [-5, -1, 1, 5]

var target_cm: int = 42
var tape_cm: int = 30
var pieces_done: int = 0
var strikes: int = 0
var piece_idx: int = 0
var perfect_cuts: int = 0
var cut_anim: float = 0.0
var last_result: int = 0  # 0 none, 1 perfect, 2 ok, 3 wasted
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Tailor Measuring Tape",
        "tagline": "Measure twice, cut once!",
        "howto": ["Each pattern piece needs an exact length.",
            "Use -5 -1 +1 +5 to size the tape, then CUT.",
            "Within 1 cm = perfect. Within 3 cm still fits.",
            "Cut 8 pieces to win. 3 wasted cuts ends it."],
        "bg": Color(0.20, 0.16, 0.30), "accent": Color(0.99, 0.78, 0.35),
        "accent2": Color(0.94, 0.52, 0.78)}

func start_game() -> void:
    pieces_done = 0
    strikes = 0
    piece_idx = 0
    perfect_cuts = 0
    cut_anim = 0.0
    last_result = 0
    state = "play"
    particles = []
    _next_piece()
    msg = "Size the tape to the pattern, then CUT!"
    msg_t = 3.4
    _update_hud()

func _next_piece() -> void:
    target_cm = rng.randi_range(18, 68)
    var offset: int = rng.randi_range(6, 16)
    if rng.randf() < 0.5:
        offset = -offset
    tape_cm = clampi(target_cm + offset, MIN_CM, MAX_CM)
    if tape_cm == target_cm:
        tape_cm = clampi(target_cm + 8, MIN_CM, MAX_CM)

func _piece_name() -> String:
    return String(PIECE_NAMES[piece_idx % PIECE_NAMES.size()])

func _fabric_col() -> Color:
    var c: Color = FABRIC_COLS[piece_idx % FABRIC_COLS.size()]
    return c

func _tape_track() -> Rect2:
    return Rect2(56, top_pad + 452, W - 112, 92)

func _adjust_rect(i: int) -> Rect2:
    var bw: float = (W - 72.0 - 54.0) / 4.0
    return Rect2(36.0 + float(i) * (bw + 18.0), H - 452, bw, 128)

func _cut_rect() -> Rect2:
    return Rect2(90, H - 296, W - 180, 140)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CUT %d/%d   STRIKES %d/%d" % [pieces_done, QUOTA,
            strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
            rng.randf_range(-340, -70)), "t": 0.0, "col": col})

func adjust(delta_cm: int) -> bool:
    if state != "play":
        return false
    var before: int = tape_cm
    tape_cm = clampi(tape_cm + delta_cm, MIN_CM, MAX_CM)
    if tape_cm == before:
        _sfx("ui", 0.7)
        msg = "The tape stops at %d cm!" % tape_cm
        msg_t = 1.6
        return false
    _sfx("tap", 0.9 + float(tape_cm) * 0.004)
    return true

func cut_fabric() -> bool:
    if state != "play":
        return false
    cut_anim = 0.55
    var diff: int = absi(tape_cm - target_cm)
    var cut_name: String = _piece_name()
    var col: Color = _fabric_col()
    if diff <= 3:
        pieces_done += 1
        piece_idx += 1
        var gained: int = 100
        if diff <= 1:
            perfect_cuts += 1
            gained = 200
            last_result = 1
            msg = "PERFECT %s! %d cm, spot on! +%d" % [cut_name,
                tape_cm, gained]
        else:
            last_result = 2
            msg = "%s fits at %d cm (needed %d). +%d" % [cut_name,
                tape_cm, target_cm, gained]
        msg_t = 2.8
        if ctx != null:
            ctx.add_score(gained)
        _sfx("coin", 1.0 + float(mini(pieces_done, 8)) * 0.04)
        _burst(Vector2(W * 0.5, top_pad + 330), col, 20)
        _burst(Vector2(W * 0.5, top_pad + 330), Color(0.99, 0.85, 0.40), 12)
        _update_hud()
        if pieces_done >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "OUTFIT FINISHED - %d PERFECT CUTS!"
                    % perfect_cuts)
            return true
        _next_piece()
        return true
    last_result = 3
    strikes += 1
    piece_idx += 1
    _sfx("bad", 0.9)
    _burst(Vector2(W * 0.5, top_pad + 330), Color(0.60, 0.58, 0.56), 14)
    var way: String = "too short"
    if tape_cm > target_cm:
        way = "too long"
    msg = "%d cm is %s for %d cm - fabric wasted! %d/%d" % [tape_cm,
        way, target_cm, strikes, MAX_STRIKES]
    msg_t = 3.0
    _update_hud()
    if strikes >= MAX_STRIKES:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF CLOTH - %d PIECES CUT" % pieces_done)
        return false
    _next_piece()
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if cut_anim > 0.0:
        cut_anim -= delta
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
        for i in range(4):
            if _adjust_rect(i).grow(8.0).has_point(p):
                adjust(int(BTN_DELTAS[i]))
                return
        if _cut_rect().grow(10.0).has_point(p):
            cut_fabric()
            return
        var track: Rect2 = _tape_track()
        if track.grow(14.0).has_point(p):
            var frac: float = clampf((p.x - track.position.x)
                / track.size.x, 0.0, 1.0)
            var wanted: int = int(round(float(MIN_CM)
                + frac * float(MAX_CM - MIN_CM)))
            adjust(wanted - tape_cm)

func smoke_exercise() -> Dictionary:
    var before: int = pieces_done
    adjust(target_cm - tape_cm)
    var cut_ok: bool = cut_fabric()
    return {"ok": cut_ok and pieces_done > before,
        "cut": pieces_done, "strikes": strikes, "tape": tape_cm}

func _draw_scissors(center: Vector2, open_amt: float) -> void:
    var steel: Color = Color(0.80, 0.84, 0.90)
    var spread: float = 10.0 + open_amt * 26.0
    var blade1: PackedVector2Array = PackedVector2Array([
        center + Vector2(6, -spread * 0.4), center + Vector2(86, -spread),
        center + Vector2(10, 4)])
    var blade2: PackedVector2Array = PackedVector2Array([
        center + Vector2(6, spread * 0.4), center + Vector2(86, spread),
        center + Vector2(10, -4)])
    draw_colored_polygon(blade1, steel)
    draw_colored_polygon(blade2, Color(0.68, 0.72, 0.80))
    circ(center + Vector2(4, 0), 8, Color(0.35, 0.38, 0.45))
    ring(center + Vector2(-34, -26), 20, Color(0.92, 0.40, 0.44), 10.0)
    ring(center + Vector2(-34, 26), 20, Color(0.92, 0.40, 0.44), 10.0)
    draw_line(center + Vector2(-20, -16), center + Vector2(6, -4),
        steel, 9.0)
    draw_line(center + Vector2(-20, 16), center + Vector2(6, 4),
        steel, 9.0)

func _draw_pattern_card() -> void:
    var card: Rect2 = Rect2(56, top_pad + 26, W - 112, 252)
    rr(Rect2(card.position.x, card.position.y + 7, card.size.x,
        card.size.y), Color(0, 0, 0, 0.30), 22)
    rr(card, Color(0.97, 0.93, 0.82), 22)
    rr_outline(card, Color(0.72, 0.58, 0.38), 22, 4)
    # dashed stitching border
    var inset: Rect2 = card.grow(-18.0)
    var dash: float = 18.0
    var x: float = inset.position.x
    while x < inset.position.x + inset.size.x - dash:
        draw_line(Vector2(x, inset.position.y),
            Vector2(x + dash * 0.6, inset.position.y),
            Color(0.80, 0.55, 0.45), 4.0)
        draw_line(Vector2(x, inset.position.y + inset.size.y),
            Vector2(x + dash * 0.6, inset.position.y + inset.size.y),
            Color(0.80, 0.55, 0.45), 4.0)
        x += dash
    txt("PATTERN PIECE", W * 0.5, card.position.y + 52, 27,
        Color(0.55, 0.42, 0.30), 420)
    txt(_piece_name(), W * 0.5, card.position.y + 116, 54,
        Color(0.30, 0.22, 0.34), card.size.x - 60.0)
    # fabric swatch with polka dots
    var sw: Rect2 = Rect2(W * 0.5 - 150, card.position.y + 136, 300, 62)
    rr(sw, _fabric_col(), 14)
    for r in range(2):
        for c in range(7):
            circ(Vector2(sw.position.x + 28.0 + float(c) * 41.0
                + float(r) * 18.0, sw.position.y + 18.0 + float(r) * 28.0),
                7, Color(1, 1, 1, 0.55))
    txt("NEEDS EXACTLY", W * 0.5 - 118, card.position.y + 238, 26,
        Color(0.55, 0.42, 0.30), 260)
    txt("%d cm" % target_cm, W * 0.5 + 118, card.position.y + 242, 48,
        Color(0.85, 0.30, 0.38), 240)

func _draw_tape() -> void:
    var track: Rect2 = _tape_track()
    txt("YOUR TAPE", W * 0.5, track.position.y - 20, 28,
        Color(0.95, 0.90, 0.98), 360)
    # fabric roll under the tape
    var roll_y: float = track.position.y + 118.0
    rr(Rect2(track.position.x, roll_y, track.size.x, 54),
        _fabric_col(), 16)
    for c in range(12):
        var dx: float = track.position.x + 30.0 + float(c) * 48.0
        if dx < track.position.x + track.size.x - 16.0:
            circ(Vector2(dx, roll_y + 27), 8, Color(1, 1, 1, 0.45))
    circ(Vector2(track.position.x + 6, roll_y + 27), 30,
        Color(0.88, 0.78, 0.62))
    ring(Vector2(track.position.x + 6, roll_y + 27), 30,
        Color(0.62, 0.50, 0.36), 5.0)
    circ(Vector2(track.position.x + 6, roll_y + 27), 12,
        Color(0.72, 0.60, 0.44))
    # tape body: length grows with tape_cm
    rr(track, Color(0, 0, 0, 0.35), 16)
    var frac: float = float(tape_cm - MIN_CM) / float(MAX_CM - MIN_CM)
    var tape_w: float = 70.0 + frac * (track.size.x - 70.0)
    var tape: Rect2 = Rect2(track.position.x, track.position.y, tape_w,
        track.size.y)
    rr(tape, Color(0.99, 0.86, 0.42), 16)
    rr(Rect2(tape.position.x, tape.position.y, tape.size.x, 26),
        Color(1.0, 0.94, 0.62), 12)
    # centimetre ticks
    var tick_step: float = (track.size.x - 70.0) / float(MAX_CM - MIN_CM)
    for cm in range(MIN_CM, tape_cm + 1):
        var tx: float = track.position.x + 70.0 + float(cm - MIN_CM) * tick_step
        var tall: bool = cm % 5 == 0
        var th: float = 34.0 if tall else 18.0
        draw_line(Vector2(tx, track.position.y + track.size.y),
            Vector2(tx, track.position.y + track.size.y - th),
            Color(0.35, 0.28, 0.14), 3.5 if tall else 2.0)
        if cm % 10 == 0:
            txt(str(cm), tx, track.position.y + 34, 24,
                Color(0.35, 0.28, 0.14), 60)
    # metal end hook + big readout
    var end_x: float = track.position.x + tape_w
    rr(Rect2(end_x - 12, track.position.y - 8, 24, track.size.y + 16),
        Color(0.72, 0.76, 0.84), 8)
    txt("%d cm" % tape_cm, track.position.x + tape_w * 0.5,
        track.position.y + 66, 44, Color(0.30, 0.22, 0.10),
        maxf(150.0, tape_w - 40.0))
    # scissors hover at the cut line, snip on cut
    var open_amt: float = 0.55 + sin(time * 3.2) * 0.18
    if cut_anim > 0.0:
        open_amt = absf(sin(cut_anim * 14.0)) * 0.9
    _draw_scissors(Vector2(end_x - 58, roll_y + 27), open_amt)
    # dashed cut line on the fabric
    var dy: float = roll_y - 6.0
    while dy < roll_y + 62.0:
        draw_line(Vector2(end_x, dy), Vector2(end_x, dy + 9.0),
            Color.WHITE, 4.5)
        dy += 16.0

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.26, 0.48), Color(0.22, 0.17, 0.36))
    # wallpaper pinstripes + hanging spools of thread
    for k in range(9):
        var lx: float = 40.0 + float(k) * 80.0
        draw_line(Vector2(lx, top_pad), Vector2(lx, H),
            Color(1, 1, 1, 0.05), 10.0)
    var spool_cols: Array = [Color(0.92, 0.45, 0.52),
        Color(0.40, 0.72, 0.92), Color(0.98, 0.76, 0.34),
        Color(0.46, 0.84, 0.58)]
    for k in range(4):
        var sx: float = 52.0 + float(k) * 26.0
        if k >= 2:
            sx = W - 52.0 - float(k - 2) * 26.0
        var sc: Color = spool_cols[k]
        rr(Rect2(sx - 11, top_pad + 30, 22, 40), sc, 6)
        rr(Rect2(sx - 14, top_pad + 24, 28, 10),
            Color(0.78, 0.62, 0.42), 4)
        rr(Rect2(sx - 14, top_pad + 66, 28, 10),
            Color(0.78, 0.62, 0.42), 4)
    _draw_pattern_card()
    # progress: finished pieces as little shirts
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 3.5) * 66.0
        var py: float = top_pad + 322.0
        var pc: Color = Color(0.55, 0.92, 0.60) if k < pieces_done \
            else Color(1, 1, 1, 0.28)
        var shirt: PackedVector2Array = PackedVector2Array([
            Vector2(px - 10, py - 16), Vector2(px + 10, py - 16),
            Vector2(px + 24, py - 4), Vector2(px + 14, py + 4),
            Vector2(px + 14, py + 20), Vector2(px - 14, py + 20),
            Vector2(px - 14, py + 4), Vector2(px - 24, py - 4)])
        draw_colored_polygon(shirt, pc)
    for k in range(MAX_STRIKES):
        var rx: float = W - 64.0 - float(k) * 46.0
        var rc: Color = Color(0.92, 0.38, 0.34) if k < strikes \
            else Color(1, 1, 1, 0.28)
        circ(Vector2(rx, top_pad + 322), 15, rc)
        draw_line(Vector2(rx - 7, top_pad + 315),
            Vector2(rx + 7, top_pad + 329), Color.WHITE, 4.5)
        draw_line(Vector2(rx + 7, top_pad + 315),
            Vector2(rx - 7, top_pad + 329), Color.WHITE, 4.5)
    _draw_tape()
    # adjust buttons
    var btn_cols: Array = [Color(0.86, 0.42, 0.46), Color(0.94, 0.58, 0.50),
        Color(0.50, 0.84, 0.58), Color(0.36, 0.72, 0.48)]
    for i in range(4):
        var rect: Rect2 = _adjust_rect(i)
        var col: Color = btn_cols[i]
        rr(Rect2(rect.position.x, rect.position.y + 6, rect.size.x,
            rect.size.y), Color(0, 0, 0, 0.32), 20)
        rr(rect, col, 20)
        rr_outline(rect, Color(1, 1, 1, 0.85), 20, 4)
        var d: int = int(BTN_DELTAS[i])
        var label: String = "+%d" % d if d > 0 else str(d)
        txt(label, rect.get_center().x, rect.get_center().y + 6, 52,
            Color.WHITE, rect.size.x - 10.0)
        txt("cm", rect.get_center().x, rect.get_center().y + 46, 26,
            Color(1, 1, 1, 0.85), rect.size.x - 10.0)
    # CUT button
    var cut: Rect2 = _cut_rect()
    var pulse: float = 0.5 + sin(time * 5.0) * 0.5
    rr(Rect2(cut.position.x, cut.position.y + 8, cut.size.x, cut.size.y),
        Color(0, 0, 0, 0.38), 28)
    rr(cut, Color(0.92, 0.34, 0.42), 28)
    rr_outline(cut, Color(1.0, 0.90, 0.55, 0.55 + pulse * 0.45), 28, 6)
    txt("CUT!", cut.get_center().x, cut.get_center().y + 24, 62,
        Color.WHITE, cut.size.x - 40.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.16, 0.12, 0.28, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Within 1 cm is perfect, within 3 cm still fits."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)
