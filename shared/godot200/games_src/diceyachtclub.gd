extends "res://scripts/game_base.gd"
## Dice Yacht Club - a Yahtzee-style scorecard chase.
## Ten turns, ten categories. Each turn you may roll up to three
## times: tap dice to keep them between rolls, then tap a category
## row to bank its points (the preview shows what you would get).
## Ones to Sixes pay the sum of that face, Three of a Kind pays
## the dice total, Full House 25, Small Straight 30 and a Yacht
## (five of a kind) 50. Reach 180 points to win the club trophy.
## Simulated play only.

const TURNS: int = 10
const TARGET: int = 180
const CAT_NAMES: Array = ["Ones", "Twos", "Threes", "Fours", "Fives", "Sixes", "Three of a Kind", "Full House", "Small Straight", "Yacht!"]

var dice: Array = [1, 2, 3, 4, 5]
var kept: Array = [false, false, false, false, false]
var scores: Array = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
var turn_no: int = 1
var rolls_left: int = 3
var rolled: bool = false
var total: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var roll_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Dice Yacht Club", "tagline": "Roll, keep, and chase the Yacht!", "howto": ["Roll up to 3 times each turn.", "Tap dice to keep them between rolls.", "Bank a category each turn. Score 180+ to win.", "Simulated play only - no real-money gambling."], "bg": Color(0.10, 0.22, 0.38), "accent": Color(0.98, 0.78, 0.34), "accent2": Color(0.40, 0.82, 0.90)}

func start_game() -> void:
    dice = [1, 2, 3, 4, 5]
    kept = [false, false, false, false, false]
    scores = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1]
    turn_no = 1
    rolls_left = 3
    rolled = false
    total = 0
    state = "play"
    particles = []
    roll_t = 0.0
    msg = "Turn 1: tap ROLL to throw the dice!"
    msg_t = 3.6
    _update_hud()

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("TURN %d/%d   TOTAL %d / %d   ROLLS %d" % [mini(turn_no, TURNS), TURNS, total, TARGET, rolls_left])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _say(text: String) -> void:
    msg = text
    msg_t = 3.2

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190.0, 190.0), rng.randf_range(-340.0, -80.0)), "t": 0.0, "col": col})

func score_category(cat: int, dice_values: Array) -> int:
    var counts: Array = [0, 0, 0, 0, 0, 0, 0]
    var sum: int = 0
    for d in dice_values:
        var v: int = int(d)
        if v >= 1 and v <= 6:
            counts[v] += 1
            sum += v
    if cat >= 0 and cat <= 5:
        return int(counts[cat + 1]) * (cat + 1)
    if cat == 6:
        for face in range(1, 7):
            if int(counts[face]) >= 3:
                return sum
        return 0
    if cat == 7:
        var has_three: bool = false
        var has_two: bool = false
        for face in range(1, 7):
            if int(counts[face]) == 3 or int(counts[face]) == 5:
                has_three = true
            if int(counts[face]) == 2 or int(counts[face]) == 5:
                has_two = true
        return 25 if has_three and has_two else 0
    if cat == 8:
        var runs: Array = [[1, 2, 3, 4], [2, 3, 4, 5], [3, 4, 5, 6]]
        for run in runs:
            var run_arr: Array = run
            var all_in: bool = true
            for face in run_arr:
                if int(counts[int(face)]) == 0:
                    all_in = false
            if all_in:
                return 30
        return 0
    if cat == 9:
        for face in range(1, 7):
            if int(counts[face]) == 5:
                return 50
        return 0
    return 0

func roll_dice() -> bool:
    if state != "play" or rolls_left <= 0:
        return false
    for i in range(5):
        if not rolled or not bool(kept[i]):
            dice[i] = rng.randi_range(1, 6)
    rolled = true
    rolls_left -= 1
    roll_t = 0.45
    _sfx("pop", 0.85)
    _sfx("click", 1.2)
    if score_category(9, dice) == 50:
        _say("YACHT! Five of a kind - bank 50!")
        _sfx("coin", 1.3)
        _burst(Vector2(W * 0.5, 330.0), Color(0.98, 0.82, 0.40), 36)
    elif rolls_left > 0:
        _say("Tap dice to keep, roll again, or bank a category.")
    else:
        _say("No rolls left - tap a category to bank it.")
    _update_hud()
    return true

func toggle_keep(i: int) -> bool:
    if state != "play" or not rolled or i < 0 or i > 4:
        return false
    kept[i] = not bool(kept[i])
    _sfx("click", 1.25 if bool(kept[i]) else 0.95)
    return true

func bank_category(cat: int) -> bool:
    if state != "play" or not rolled:
        if state == "play" and not rolled:
            _say("Roll the dice first!")
        return false
    if cat < 0 or cat > 9 or int(scores[cat]) >= 0:
        return false
    var points: int = score_category(cat, dice)
    scores[cat] = points
    total += points
    if points >= 30:
        _sfx("coin", 1.2)
        _burst(Vector2(W * 0.5, 700.0), Color(0.98, 0.82, 0.40), 30)
    elif points > 0:
        _sfx("good", 1.05)
    else:
        _sfx("bad", 0.85)
    if ctx != null:
        ctx.add_score(points)
    turn_no += 1
    if turn_no > TURNS:
        state = "over"
        _update_hud()
        if total >= TARGET:
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "YACHT CLUB CHAMPION - %d POINTS!" % total)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "FINISHED ON %d - NEEDED %d" % [total, TARGET])
        return true
    dice = [1, 2, 3, 4, 5]
    kept = [false, false, false, false, false]
    rolls_left = 3
    rolled = false
    _say("%s banked for %d. Turn %d: ROLL!" % [str(CAT_NAMES[cat]), points, turn_no])
    _update_hud()
    return true

func _die_rect(i: int) -> Rect2:
    var lift: float = 18.0 if bool(kept[i]) else 0.0
    return Rect2(52.0 + float(i) * 126.0, top_pad + 118.0 - lift, 112.0, 112.0)

func _roll_rect() -> Rect2:
    return Rect2(190.0, top_pad + 286.0, 340.0, 84.0)

func _cat_rect(cat: int) -> Rect2:
    if cat < 6:
        return Rect2(36.0, 560.0 + float(cat) * 78.0, 324.0, 68.0)
    return Rect2(376.0, 560.0 + float(cat - 6) * 78.0, 308.0, 68.0)

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if roll_t > 0.0:
        roll_t -= delta
    var kept_particles: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 540.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept_particles.append(d)
    particles = kept_particles
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    for i in range(5):
        if _die_rect(i).grow(5.0).has_point(p):
            if rolled:
                toggle_keep(i)
            else:
                _say("Tap ROLL first, then tap dice to keep them.")
            return
    if _roll_rect().grow(8.0).has_point(p):
        if rolls_left > 0:
            roll_dice()
        else:
            _say("No rolls left - bank a category below.")
        return
    for cat in range(10):
        if _cat_rect(cat).grow(4.0).has_point(p):
            if int(scores[cat]) >= 0:
                _say("%s is already banked." % str(CAT_NAMES[cat]))
            else:
                bank_category(cat)
            return

func smoke_exercise() -> Dictionary:
    var yacht: int = score_category(9, [6, 6, 6, 6, 6])
    var full_house: int = score_category(7, [2, 2, 3, 3, 3])
    var ones: int = score_category(0, [1, 1, 3, 4, 6])
    var straight: int = score_category(8, [1, 2, 3, 4, 6])
    var three_kind: int = score_category(6, [4, 4, 4, 2, 6])
    var sixes: int = score_category(5, [6, 6, 6, 1, 2])
    var ok: bool = yacht == 50 and full_house == 25 and ones == 2
    ok = ok and straight == 30 and three_kind == 20 and sixes == 18
    return {"ok": ok, "yacht": yacht, "full_house": full_house, "ones": ones, "straight": straight}

func _draw_pips(rect: Rect2, value: int, col: Color) -> void:
    var c: Vector2 = rect.get_center()
    var o: float = 30.0
    var spots: Array = []
    if value == 1:
        spots = [Vector2(0, 0)]
    elif value == 2:
        spots = [Vector2(-o, -o), Vector2(o, o)]
    elif value == 3:
        spots = [Vector2(-o, -o), Vector2(0, 0), Vector2(o, o)]
    elif value == 4:
        spots = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, o), Vector2(o, o)]
    elif value == 5:
        spots = [Vector2(-o, -o), Vector2(o, -o), Vector2(0, 0), Vector2(-o, o), Vector2(o, o)]
    elif value == 6:
        spots = [Vector2(-o, -o), Vector2(o, -o), Vector2(-o, 0), Vector2(o, 0), Vector2(-o, o), Vector2(o, o)]
    for s in spots:
        var spot: Vector2 = s
        circ(c + spot + Vector2(2.0, 3.0), 13.0, Color(0, 0, 0, 0.18))
        circ(c + spot, 13.0, col)
        circ(c + spot + Vector2(-4.0, -4.0), 4.5, Color(1, 1, 1, 0.55))

func _draw_die(i: int) -> void:
    var rect: Rect2 = _die_rect(i)
    if roll_t > 0.0 and not bool(kept[i]):
        var shake: float = sin(time * 55.0 + float(i) * 2.3) * roll_t * 22.0
        var bounce: float = absf(sin(time * 18.0 + float(i) * 1.4)) * roll_t * 42.0
        rect.position += Vector2(shake, -bounce)
    rr(Rect2(rect.position.x + 4.0, rect.position.y + 8.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 22)
    if bool(kept[i]):
        var pulse: float = 0.60 + sin(time * 7.0) * 0.28
        rr(rect.grow(7.0), Color(0.98, 0.82, 0.40, pulse), 26)
    var face_col: Color = Color(0.99, 0.97, 0.92) if rolled else Color(0.82, 0.86, 0.92)
    rr(rect, face_col, 22)
    rr_outline(rect, Color(0.85, 0.62, 0.24) if bool(kept[i]) else Color(0.45, 0.50, 0.60), 22, 5 if bool(kept[i]) else 3)
    var pip_col: Color = Color(0.85, 0.24, 0.24) if int(dice[i]) == 1 else Color(0.14, 0.18, 0.30)
    _draw_pips(rect, int(dice[i]), pip_col)
    if bool(kept[i]):
        var badge: Rect2 = Rect2(rect.position.x + 14.0, rect.position.y + rect.size.y + 8.0, rect.size.x - 28.0, 34.0)
        rr(badge, Color(0.85, 0.62, 0.20), 10)
        txt("KEPT", badge.get_center().x, badge.get_center().y + 10.0, 25, Color.WHITE, 90.0)
    elif rolled and rolls_left > 0:
        txt("tap to keep", rect.get_center().x, rect.position.y + rect.size.y + 32.0, 21, Color(0.80, 0.90, 0.98, 0.85), 118.0)

func _draw_boat(c: Vector2, s: float) -> void:
    var hull: PackedVector2Array = PackedVector2Array([c + Vector2(-s, 0), c + Vector2(s, 0), c + Vector2(s * 0.68, s * 0.42), c + Vector2(-s * 0.68, s * 0.42)])
    draw_colored_polygon(hull, Color(0.92, 0.94, 0.97))
    draw_line(c, c + Vector2(0, -s * 1.25), Color(0.55, 0.38, 0.22), 6.0)
    var sail: PackedVector2Array = PackedVector2Array([c + Vector2(5.0, -s * 1.22), c + Vector2(5.0, -s * 0.08), c + Vector2(s * 0.78, -s * 0.08)])
    draw_colored_polygon(sail, Color(0.98, 0.82, 0.44))
    var sail2: PackedVector2Array = PackedVector2Array([c + Vector2(-5.0, -s * 1.05), c + Vector2(-5.0, -s * 0.08), c + Vector2(-s * 0.62, -s * 0.08)])
    draw_colored_polygon(sail2, Color(0.55, 0.85, 0.92))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.16, 0.36, 0.58), Color(0.06, 0.16, 0.32))
    circ(Vector2(86.0, top_pad + 52.0), 30.0, Color(0.99, 0.88, 0.55))
    for k in range(5):
        var cx: float = 150.0 + float(k) * 130.0 + sin(time * 0.5 + float(k)) * 8.0
        circ(Vector2(cx, top_pad + 48.0), 20.0, Color(1, 1, 1, 0.75))
        circ(Vector2(cx + 24.0, top_pad + 54.0), 15.0, Color(1, 1, 1, 0.65))
    txt("DICE YACHT CLUB", W * 0.5, top_pad + 96.0, 40, Color(0.99, 0.95, 0.82), W - 90.0)
    _draw_boat(Vector2(W - 70.0, top_pad + 78.0), 34.0)
    for i in range(5):
        _draw_die(i)
    var rb: Rect2 = _roll_rect()
    var can_roll: bool = state == "play" and rolls_left > 0
    if can_roll and not rolled:
        var pulse: float = 0.55 + sin(time * 7.0) * 0.30
        rr(rb.grow(7.0), Color(0.55, 0.95, 0.65, pulse), 26)
    rr(Rect2(rb.position.x, rb.position.y + 8.0, rb.size.x, rb.size.y), Color(0, 0, 0, 0.40), 24)
    rr(rb, Color(0.30, 0.76, 0.46) if can_roll else Color(0.42, 0.48, 0.56), 24)
    rr_outline(rb, Color.WHITE, 24, 5)
    txt("ROLL  (%d LEFT)" % rolls_left, rb.get_center().x, rb.get_center().y + 16.0, 42, Color.WHITE, 330.0)
    var bar: Rect2 = Rect2(70.0, top_pad + 384.0, W - 140.0, 34.0)
    rr(bar, Color(0, 0, 0, 0.35), 14)
    var fill_w: float = bar.size.x * clampf(float(total) / float(TARGET), 0.0, 1.0)
    if fill_w > 6.0:
        rr(Rect2(bar.position.x, bar.position.y, fill_w, bar.size.y), Color(0.98, 0.78, 0.34), 14)
    rr_outline(bar, Color(1, 1, 1, 0.55), 14, 3)
    txt("%d / %d POINTS" % [total, TARGET], W * 0.5, bar.get_center().y + 11.0, 27, Color.WHITE, 320.0)
    txt("TAP A CATEGORY TO BANK IT", W * 0.5, 552.0, 29, Color(0.88, 0.95, 1.0), W - 90.0)
    for cat in range(10):
        var rect: Rect2 = _cat_rect(cat)
        var banked: bool = int(scores[cat]) >= 0
        var preview: int = score_category(cat, dice) if rolled and not banked else -1
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.32), 16)
        var bg_col: Color = Color(0.16, 0.30, 0.48)
        if banked:
            bg_col = Color(0.20, 0.46, 0.34)
        elif preview >= 25:
            bg_col = Color(0.62, 0.46, 0.16)
        rr(rect, bg_col, 16)
        rr_outline(rect, Color(0.98, 0.82, 0.44) if preview >= 25 else Color(1, 1, 1, 0.45), 16, 4 if preview >= 25 else 3)
        var tcol: Color = Color(0.85, 0.95, 0.88) if banked else Color.WHITE
        txt_left(str(CAT_NAMES[cat]), rect.position.x + 18.0, rect.get_center().y + 11.0, 28, tcol)
        var shown: String = "-"
        if banked:
            shown = str(int(scores[cat]))
        elif rolled:
            shown = str(preview)
        var badge: Vector2 = Vector2(rect.position.x + rect.size.x - 42.0, rect.get_center().y)
        circ(badge, 27.0, Color(0.98, 0.82, 0.44) if not banked else Color(0.38, 0.82, 0.52))
        txt(shown, badge.x, badge.y + 11.0, 30, Color(0.28, 0.20, 0.06), 54.0)
        if banked:
            draw_line(Vector2(rect.position.x + 14.0, rect.get_center().y + 16.0), Vector2(rect.position.x + rect.size.x - 86.0, rect.get_center().y + 16.0), Color(1, 1, 1, 0.35), 3.0)
    var summary: Rect2 = Rect2(376.0, 560.0 + 4.0 * 78.0, 308.0, 146.0)
    rr(Rect2(summary.position.x, summary.position.y + 6.0, summary.size.x, summary.size.y), Color(0, 0, 0, 0.32), 18)
    rr(summary, Color(0.08, 0.22, 0.40, 0.97), 18)
    rr_outline(summary, Color(0.55, 0.85, 0.92, 0.80), 18, 4)
    _draw_boat(Vector2(summary.position.x + 58.0, summary.position.y + 76.0), 36.0)
    txt("TOTAL %d" % total, summary.position.x + 196.0, summary.position.y + 58.0, 36, Color(0.99, 0.93, 0.78), 210.0)
    var need: int = maxi(0, TARGET - total)
    var need_text: String = "need %d more" % need if need > 0 else "target reached!"
    txt(need_text, summary.position.x + 196.0, summary.position.y + 98.0, 27, Color(0.85, 0.94, 1.0), 210.0)
    for k in range(6):
        var wx: float = 60.0 + float(k) * 118.0
        draw_arc(Vector2(wx, 1086.0), 36.0, PI * 0.08, PI * 0.92, 20, Color(0.55, 0.88, 0.95, 0.45), 5.0, true)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.05, 0.14, 0.26, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Simulated play only - no real-money gambling."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 100.0)
