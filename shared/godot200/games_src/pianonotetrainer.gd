extends "res://scripts/game_base.gd"
## Piano Note Trainer - landscape staff reading.
## A note appears on the treble staff somewhere from
## middle C up to the G above the staff. Tap the matching
## white key on the grand piano below. Twelve notes, one
## of each white key, three hearts, and streak bonuses
## for reading the staff at speed.

const NOTE_NAMES: Array = ["C", "D", "E", "F", "G", "A", "B", "C", "D", "E", "F", "G"]
const NOTE_OCTAVES: Array = [4, 4, 4, 4, 4, 4, 4, 5, 5, 5, 5, 5]
const SEMITONES: Array = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19]
const KEY_COUNT: int = 12
const KEY_X: float = 64.0
const KEY_W: float = 96.0

var deck: Array = []
var question_idx: int = 0
var lives: int = 3
var streak: int = 0
var best_streak: int = 0
var correct_count: int = 0
var state: String = "play"
var reveal_key: int = -1
var reveal_good: bool = false
var pressed_key: int = -1
var press_t: float = 0.0
var transition_t: float = -1.0
var elapsed: float = 0.0
var question_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Piano Note Trainer", "tagline": "Read the staff note and tap its white key!", "howto": ["A note appears on the treble staff.", "Find the matching white key and tap it.", "Middle C sits on a ledger line below the staff.", "Name all 12 notes before your hearts run out!"], "bg": Color(0.10, 0.10, 0.22), "accent": Color(0.98, 0.80, 0.36), "accent2": Color(0.52, 0.88, 0.98)}

func note_label(idx: int) -> String:
    if idx < 0 or idx >= KEY_COUNT:
        return "?"
    return str(NOTE_NAMES[idx]) + str(int(NOTE_OCTAVES[idx]))

func note_pitch(idx: int) -> float:
    if idx < 0 or idx >= KEY_COUNT:
        return 1.0
    var semi: int = int(SEMITONES[idx])
    return float(pow(2.0, float(semi) / 12.0)) * 0.72

func staff_step(idx: int) -> int:
    return idx

func is_correct_answer(note_idx: int, key_idx: int) -> bool:
    return note_idx >= 0 and note_idx < KEY_COUNT and note_idx == key_idx

func streak_bonus(current_streak: int) -> int:
    return mini(100, maxi(0, current_streak - 1) * 20)

func speed_bonus(seconds: float) -> int:
    return clampi(50 - int(seconds * 5.0), 0, 50)

func shuffled_deck() -> Array:
    var out: Array = []
    for i in range(KEY_COUNT):
        out.append(i)
    for i in range(out.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(out[i])
        out[i] = int(out[j])
        out[j] = tmp
    return out

func start_game() -> void:
    deck = shuffled_deck()
    question_idx = 0
    lives = 3
    streak = 0
    best_streak = 0
    correct_count = 0
    state = "play"
    reveal_key = -1
    pressed_key = -1
    press_t = 0.0
    transition_t = -1.0
    elapsed = 0.0
    question_t = 0.0
    particles = []
    msg = "Note 1 of 12: which white key is this?"
    msg_t = 3.0
    _update_hud()

func _note() -> int:
    if deck.is_empty() or question_idx >= deck.size():
        return 0
    return int(deck[question_idx])

func _key_rect(key: int) -> Rect2:
    return Rect2(KEY_X + float(key) * KEY_W + 2.0, top_pad + 302.0, KEY_W - 4.0, 176.0)

func _key_at(p: Vector2) -> int:
    var top_y: float = top_pad + 302.0
    if p.y < top_y or p.y > top_y + 176.0:
        return -1
    var key: int = int(floor((p.x - KEY_X) / KEY_W))
    if key < 0 or key >= KEY_COUNT:
        return -1
    return key

func _note_y(idx: int) -> float:
    return top_pad + 253.0 - float(staff_step(idx)) * 12.0

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("NOTE %d/12   CORRECT %d   STREAK %d   LIVES %d" % [mini(question_idx + 1, 12), correct_count, streak, lives])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-140.0, 140.0), rng.randf_range(-280.0, -70.0)), "t": 0.0, "col": col})

func _tap_key(key: int) -> void:
    pressed_key = key
    press_t = 0.45
    _sfx("pop", note_pitch(key))
    var note: int = _note()
    reveal_key = note
    if is_correct_answer(note, key):
        reveal_good = true
        streak += 1
        best_streak = maxi(best_streak, streak)
        correct_count += 1
        var points: int = 100 + streak_bonus(streak) + speed_bonus(question_t)
        if ctx != null:
            ctx.add_score(points)
        _sfx("good", 1.05)
        var r: Rect2 = _key_rect(key)
        _burst(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 30.0), Color(0.98, 0.86, 0.42), 14)
        msg = "Correct - that is %s! +%d points." % [note_label(note), points]
    else:
        reveal_good = false
        streak = 0
        lives -= 1
        _sfx("bad", 0.8)
        msg = "That was %s - the staff note is %s." % [note_label(key), note_label(note)]
    msg_t = 2.4
    state = "reveal"
    transition_t = 1.35
    _update_hud()

func _next_question() -> void:
    transition_t = -1.0
    reveal_key = -1
    if lives <= 0:
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "OUT OF HEARTS - %d NOTES NAMED" % correct_count)
        _update_hud()
        return
    question_idx += 1
    if question_idx >= KEY_COUNT:
        state = "over"
        var bonus: int = lives * 150 + best_streak * 40
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.98, 0.86, 0.42), 42)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "STAFF READER - %d OF 12 NAMED!" % correct_count)
        _update_hud()
        return
    state = "play"
    question_t = 0.0
    msg = "Note %d of 12: which white key is this?" % (question_idx + 1)
    msg_t = 2.4
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if state == "play" or state == "reveal":
        elapsed += delta
    if state == "play":
        question_t += delta
    if msg_t > 0.0:
        msg_t -= delta
    if press_t > 0.0:
        press_t -= delta
        if press_t <= 0.0:
            pressed_key = -1
    if state == "reveal" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_question()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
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
        var key: int = _key_at(press_pos(event))
        if key >= 0:
            _tap_key(key)

func smoke_exercise() -> Dictionary:
    var labels_ok: bool = note_label(0) == "C4" and note_label(7) == "C5"
    labels_ok = labels_ok and note_label(11) == "G5" and note_label(5) == "A4"
    var octave_ok: bool = absf(note_pitch(7) - note_pitch(0) * 2.0) < 0.001
    var rising: bool = note_pitch(0) < note_pitch(4)
    rising = rising and note_pitch(4) < note_pitch(11)
    var answers_ok: bool = is_correct_answer(3, 3) and not is_correct_answer(3, 4)
    answers_ok = answers_ok and not is_correct_answer(-1, -1)
    var bonus_ok: bool = streak_bonus(1) == 0 and streak_bonus(3) == 40
    bonus_ok = bonus_ok and streak_bonus(9) == 100
    var steps_ok: bool = staff_step(0) == 0 and staff_step(11) == 11
    var semis_ok: bool = int(SEMITONES[5]) == 9 and int(SEMITONES[10]) == 17
    var speed_ok: bool = speed_bonus(0.0) == 50 and speed_bonus(4.0) == 30
    speed_ok = speed_ok and speed_bonus(20.0) == 0
    var ok: bool = labels_ok and speed_ok and octave_ok and rising and answers_ok
    ok = ok and bonus_ok and steps_ok and semis_ok
    return {"ok": ok, "labels": labels_ok, "octave": octave_ok, "bonus": streak_bonus(3)}

func _draw_cards() -> void:
    var y: float = top_pad + 54.0
    var cards: Array = [
        [Rect2(56.0, y, 300.0, 46.0), "NOTE %d / 12" % mini(question_idx + 1, 12), Color(0.30, 0.22, 0.50, 0.97)],
        [Rect2(372.0, y, 300.0, 46.0), "CORRECT %d" % correct_count, Color(0.16, 0.42, 0.38, 0.97)],
        [Rect2(688.0, y, 260.0, 46.0), "STREAK %d" % streak, Color(0.52, 0.34, 0.18, 0.97)],
        [Rect2(964.0, y, 260.0, 46.0), "HEARTS %d" % lives, Color(0.50, 0.20, 0.28, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 26, Color.WHITE, rect.size.x - 20.0)

func _draw_staff() -> void:
    var card: Rect2 = Rect2(196.0, top_pad + 112.0, 888.0, 176.0)
    rr(Rect2(card.position.x, card.position.y + 7.0, card.size.x, card.size.y), Color(0, 0, 0, 0.42), 22)
    rr(card, Color(0.99, 0.96, 0.88), 22)
    rr_outline(card, Color(0.78, 0.62, 0.42), 22, 4)
    var line_x0: float = card.position.x + 70.0
    var line_x1: float = card.position.x + card.size.x - 56.0
    for line_idx in range(5):
        var note_i: int = 2 + line_idx * 2
        var ly: float = _note_y(note_i)
        draw_line(Vector2(line_x0, ly), Vector2(line_x1, ly), Color(0.24, 0.22, 0.30), 3.0)
    draw_line(Vector2(line_x0, _note_y(10)), Vector2(line_x0, _note_y(2)), Color(0.24, 0.22, 0.30), 5.0)
    draw_line(Vector2(line_x1, _note_y(10)), Vector2(line_x1, _note_y(2)), Color(0.24, 0.22, 0.30), 5.0)
    var clef: Vector2 = Vector2(card.position.x + 118.0, _note_y(4))
    ring(clef, 27.0, Color(0.30, 0.20, 0.42), 6.0)
    ring(clef + Vector2(2.0, -38.0), 17.0, Color(0.30, 0.20, 0.42), 5.0)
    draw_line(clef + Vector2(8.0, -78.0), clef + Vector2(-4.0, 52.0), Color(0.30, 0.20, 0.42), 6.0)
    circ(clef + Vector2(-6.0, 58.0), 9.0, Color(0.30, 0.20, 0.42))
    txt("treble", card.position.x + 118.0, card.position.y + card.size.y - 14.0, 21, Color(0.45, 0.38, 0.30), 130.0)
    for i in range(4):
        var ghost_x: float = card.position.x + 300.0 + float(i) * 74.0
        var ghost_y: float = _note_y(2 + (i * 3) % 8)
        circ(Vector2(ghost_x, ghost_y), 11.0, Color(0.55, 0.48, 0.62, 0.28))
        draw_line(Vector2(ghost_x + 10.0, ghost_y), Vector2(ghost_x + 10.0, ghost_y - 44.0), Color(0.55, 0.48, 0.62, 0.28), 4.0)
    var note: int = _note()
    var nx: float = W * 0.5 + 150.0
    var ny: float = _note_y(note)
    if note == 0:
        draw_line(Vector2(nx - 34.0, ny), Vector2(nx + 34.0, ny), Color(0.24, 0.22, 0.30), 4.0)
    var glow: float = 0.30 + sin(time * 4.5) * 0.12
    circ(Vector2(nx, ny), 34.0, Color(0.98, 0.80, 0.36, glow))
    circ(Vector2(nx, ny), 21.0, Color(0.16, 0.13, 0.26))
    circ(Vector2(nx - 6.0, ny - 6.0), 6.0, Color(1, 1, 1, 0.70))
    if note >= 6:
        draw_line(Vector2(nx - 19.0, ny), Vector2(nx - 19.0, ny + 78.0), Color(0.16, 0.13, 0.26), 6.0)
    else:
        draw_line(Vector2(nx + 19.0, ny), Vector2(nx + 19.0, ny - 78.0), Color(0.16, 0.13, 0.26), 6.0)
        var flag: PackedVector2Array = PackedVector2Array([Vector2(nx + 19.0, ny - 78.0), Vector2(nx + 52.0, ny - 62.0), Vector2(nx + 19.0, ny - 42.0)])
        draw_colored_polygon(flag, Color(0.16, 0.13, 0.26))
    if state == "reveal":
        var label_col: Color = Color(0.18, 0.58, 0.34) if reveal_good else Color(0.80, 0.26, 0.26)
        txt(note_label(note), nx + 118.0, ny + 14.0, 44, label_col, 120.0)
    else:
        txt("?", nx + 118.0, ny + 14.0, 44, Color(0.55, 0.44, 0.30), 120.0)
    for i in range(KEY_COUNT):
        var cx: float = card.position.x + 150.0 + float(i) * 56.0
        var done: bool = i < correct_count
        var dot_col: Color = Color(0.30, 0.72, 0.42) if done else Color(0.55, 0.48, 0.42, 0.35)
        circ(Vector2(cx, card.position.y + 24.0), 8.0, dot_col)

func _draw_speed_bar() -> void:
    var bar: Rect2 = Rect2(316.0, top_pad + 268.0, 648.0, 16.0)
    rr(bar, Color(0.55, 0.48, 0.42, 0.30), 8)
    var frac: float = clampf(1.0 - question_t / 10.0, 0.0, 1.0)
    if state == "play" and frac > 0.01:
        var col: Color = Color(0.30, 0.72, 0.42) if frac > 0.45 else Color(0.98, 0.66, 0.30)
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), col, 8)
    rr_outline(bar, Color(0.55, 0.48, 0.42, 0.65), 8, 2)
    var label: String = "speed bonus +%d" % speed_bonus(question_t)
    if state != "play":
        label = "best streak %d - time %d s" % [best_streak, int(elapsed)]
    txt(label, W * 0.5, bar.position.y - 8.0, 21, Color(0.45, 0.38, 0.30), 420.0)

func _draw_reminder_panel(rect: Rect2, title: String, letters: Array, col: Color) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 6.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 18)
    rr(rect, Color(0.18, 0.16, 0.38, 0.97), 18)
    rr_outline(rect, Color(col.r, col.g, col.b, 0.75), 18, 3)
    txt(title, rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 23, col, rect.size.x - 16.0)
    for i in range(letters.size()):
        var cy: float = rect.position.y + 58.0 + float(i) * 27.0
        circ(Vector2(rect.position.x + 30.0, cy - 8.0), 9.0, col)
        txt(str(letters[i]), rect.position.x + 74.0, cy, 25, Color.WHITE, 70.0)

func _draw_reminders() -> void:
    var y: float = top_pad + 112.0
    _draw_reminder_panel(Rect2(44.0, y, 132.0, 176.0), "LINES", ["F", "D", "B", "G", "E"], Color(0.98, 0.80, 0.36))
    _draw_reminder_panel(Rect2(1104.0, y, 132.0, 176.0), "SPACES", ["G", "E", "C", "A", "F"], Color(0.52, 0.88, 0.98))
func _has_black_after(key: int) -> bool:
    var name: String = str(NOTE_NAMES[key])
    return name != "E" and name != "B" and key < KEY_COUNT - 1

func _draw_piano() -> void:
    var body: Rect2 = Rect2(44.0, top_pad + 286.0, W - 88.0, 204.0)
    rr(Rect2(body.position.x, body.position.y + 8.0, body.size.x, body.size.y), Color(0, 0, 0, 0.45), 24)
    rr(body, Color(0.13, 0.11, 0.18), 24)
    rr_outline(body, Color(0.98, 0.80, 0.36, 0.70), 24, 4)
    txt("GRAND PIANO - WHITE KEYS C TO G", W * 0.5, body.position.y + 24.0, 21, Color(0.98, 0.86, 0.55), 700.0)
    for key in range(KEY_COUNT):
        var r: Rect2 = _key_rect(key)
        var col: Color = Color(0.99, 0.97, 0.92)
        if key == pressed_key:
            col = Color(0.98, 0.86, 0.52)
        if state == "reveal" and key == reveal_key:
            col = Color(0.62, 0.94, 0.68) if reveal_good else Color(0.98, 0.72, 0.52)
        var sink: float = 5.0 if key == pressed_key else 0.0
        var kr: Rect2 = Rect2(r.position.x, r.position.y + sink, r.size.x, r.size.y - sink)
        rr(kr, col, 10)
        rr_outline(kr, Color(0.42, 0.40, 0.48), 10, 2)
        if int(NOTE_OCTAVES[key]) == 5:
            circ(Vector2(kr.position.x + kr.size.x * 0.5, kr.position.y + 128.0), 5.0, Color(0.72, 0.60, 0.34))
        txt(str(NOTE_NAMES[key]), kr.position.x + kr.size.x * 0.5, kr.position.y + kr.size.y - 16.0, 30, Color(0.30, 0.26, 0.36), kr.size.x - 10.0)
    for key in range(KEY_COUNT):
        if _has_black_after(key):
            var bx: float = KEY_X + float(key + 1) * KEY_W - 27.0
            var br: Rect2 = Rect2(bx, top_pad + 302.0, 54.0, 104.0)
            rr(Rect2(br.position.x, br.position.y + 5.0, br.size.x, br.size.y), Color(0, 0, 0, 0.35), 8)
            rr(br, Color(0.08, 0.08, 0.12), 8)
            rr_outline(br, Color(1, 1, 1, 0.22), 8, 2)
            draw_line(Vector2(br.position.x + 10.0, br.position.y + 12.0), Vector2(br.position.x + 10.0, br.position.y + 72.0), Color(1, 1, 1, 0.20), 5.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.16, 0.40), Color(0.07, 0.07, 0.18))
    for i in range(7):
        var px: float = 90.0 + float(i) * 184.0
        var bob: float = sin(time * 2.6 + float(i) * 1.2) * 5.0
        circ(Vector2(px, top_pad - 30.0 + bob), 9.0, Color(0.98, 0.86, 0.42, 0.85))
        draw_line(Vector2(px + 8.0, top_pad - 30.0 + bob), Vector2(px + 8.0, top_pad - 58.0 + bob), Color(1, 1, 1, 0.60), 3.5)
    txt("PIANO NOTE TRAINER", W * 0.5, top_pad + 40.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_staff()
    _draw_speed_bar()
    _draw_reminders()
    _draw_piano()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.12, 0.11, 0.30, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.36, 0.60), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Every Good Boy Does Fine - lines E G B D F."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
