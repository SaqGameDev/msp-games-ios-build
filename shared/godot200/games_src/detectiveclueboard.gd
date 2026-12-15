extends "res://scripts/game_base.gd"
## Detective Clue Board - landscape deduction.
## Three cases, four suspects each. Reveal clue cards one
## at a time: every clue either rules one innocent out by
## a trait on their card or points at the culprit. Toggle
## red X marks on suspects you have cleared, then accuse.
## Fewer clues used means a bigger score. Solve 2 of 3.
const CLUES_PER_CASE: int = 6
var cases: Array = []
var case_idx: int = 0
var solved_count: int = 0
var failed_count: int = 0
var clues_revealed: int = 1
var ruled_out: Array = [false, false, false, false]
var accuse_mode: bool = false
var pending_accuse: int = -1
var state: String = "play"
var transition_t: float = -1.0
var last_result: String = ""
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Detective Clue Board", "tagline": "Read the clues, clear the innocent, name the culprit!", "howto": ["Press NEXT CLUE to reveal evidence cards.", "Tap a suspect to toggle a red X when cleared.", "Press ACCUSE, tap a suspect, then confirm.", "Solve 2 of 3 cases - fewer clues, more points!"], "bg": Color(0.16, 0.11, 0.08), "accent": Color(0.98, 0.80, 0.36), "accent2": Color(0.85, 0.30, 0.28)}
func case_data() -> Array:
    return [
        {"name": "Case 1: The Vanished Emerald", "scene": "A locked museum case, emptied at midnight.", "culprit": 2, "suspects": [
            {"name": "Vera Vale", "role": "Singer", "trait1": "Left-handed", "trait2": "Red gloves", "col": Color(0.78, 0.28, 0.42), "hair": Color(0.16, 0.10, 0.10)},
            {"name": "Marco Ruiz", "role": "Chef", "trait1": "Very tall", "trait2": "Flour-dusted shoes", "col": Color(0.92, 0.90, 0.86), "hair": Color(0.30, 0.18, 0.10)},
            {"name": "Ingrid Holm", "role": "Curator", "trait1": "Silver master key", "trait2": "Ink-stained cuff", "col": Color(0.24, 0.42, 0.66), "hair": Color(0.86, 0.72, 0.42)},
            {"name": "Theo Park", "role": "Gardener", "trait1": "Muddy boots", "trait2": "Green cap", "col": Color(0.30, 0.56, 0.34), "hair": Color(0.12, 0.12, 0.14)}],
        "clues": [
            {"text": "Fresh ink is smeared on the case latch.", "out": -1, "point": 2},
            {"text": "Stage camera: the left-handed singer sang all night.", "out": 0, "point": -1},
            {"text": "Kitchen log: the tall chef never left his ovens.", "out": 1, "point": -1},
            {"text": "Only a silver master key opens that case.", "out": -1, "point": 2},
            {"text": "Gate camera: muddy boots stayed in the garden.", "out": 3, "point": -1},
            {"text": "Red gloves were found backstage, untouched.", "out": 0, "point": -1}]},
        {"name": "Case 2: The Missing Violin", "scene": "A priceless violin gone from the concert hall.", "culprit": 0, "suspects": [
            {"name": "Ada Frost", "role": "Tuner", "trait1": "Rosin on fingers", "trait2": "Blue scarf", "col": Color(0.30, 0.62, 0.78), "hair": Color(0.90, 0.90, 0.92)},
            {"name": "Bruno Klein", "role": "Stagehand", "trait1": "Heavy limp", "trait2": "Oil-stained hands", "col": Color(0.48, 0.36, 0.26), "hair": Color(0.20, 0.14, 0.08)},
            {"name": "Cleo Marsh", "role": "Soloist", "trait1": "Gold bracelet", "trait2": "Perfume of lilies", "col": Color(0.66, 0.34, 0.72), "hair": Color(0.42, 0.20, 0.10)},
            {"name": "Dario Venn", "role": "Usher", "trait1": "White gloves", "trait2": "Brass torch", "col": Color(0.72, 0.30, 0.26), "hair": Color(0.10, 0.10, 0.12)}],
        "clues": [
            {"text": "No limping footprints in the stage dust.", "out": 1, "point": -1},
            {"text": "Rosin dust coats the empty violin case.", "out": -1, "point": 0},
            {"text": "The soloist was signing autographs in the lobby.", "out": 2, "point": -1},
            {"text": "A blue scarf thread snagged on the case hinge.", "out": -1, "point": 0},
            {"text": "White gloves left no prints - and never left the door.", "out": 3, "point": -1},
            {"text": "Lily perfume is absent from the storeroom air.", "out": 2, "point": -1}]},
        {"name": "Case 3: The Sunken Ledger", "scene": "A harbour ledger tossed into the bay at dawn.", "culprit": 3, "suspects": [
            {"name": "Mara Quinn", "role": "Harbourmaster", "trait1": "Brass whistle", "trait2": "Dry oilskin coat", "col": Color(0.20, 0.50, 0.56), "hair": Color(0.55, 0.28, 0.14)},
            {"name": "Silas Crowe", "role": "Ferry Captain", "trait1": "Salt-white beard", "trait2": "Peg-leg boot", "col": Color(0.32, 0.34, 0.52), "hair": Color(0.88, 0.88, 0.86)},
            {"name": "June Okafor", "role": "Clerk", "trait1": "Neat green ledger pen", "trait2": "Bicycle bell", "col": Color(0.36, 0.66, 0.40), "hair": Color(0.08, 0.08, 0.10)},
            {"name": "Otto Lind", "role": "Diver", "trait1": "Wet wetsuit", "trait2": "Copper helmet", "col": Color(0.72, 0.48, 0.22), "hair": Color(0.24, 0.16, 0.08)}],
        "clues": [
            {"text": "The harbourmaster's oilskin is bone dry.", "out": 0, "point": -1},
            {"text": "Wet footprints lead from the pier to the dive shed.", "out": -1, "point": 3},
            {"text": "The ferry captain was mid-bay at dawn, witnessed.", "out": 1, "point": -1},
            {"text": "The clerk's bicycle bell rang across town at dawn.", "out": 2, "point": -1},
            {"text": "Bay water drips from a copper helmet by the door.", "out": -1, "point": 3},
            {"text": "No peg-leg marks anywhere on the wet pier.", "out": 1, "point": -1}]}
    ]
func score_for_clues(clues_used: int) -> int:
    return maxi(150, 660 - clues_used * 70)
func accusation_correct(case_dict: Dictionary, suspect_idx: int) -> bool:
    return suspect_idx == int(case_dict["culprit"])
func times_eliminated(case_dict: Dictionary, suspect_idx: int) -> int:
    var count: int = 0
    var clues: Array = case_dict["clues"]
    for entry in clues:
        var clue: Dictionary = entry
        if int(clue["out"]) == suspect_idx:
            count += 1
    return count
func times_implicated(case_dict: Dictionary, suspect_idx: int) -> int:
    var count: int = 0
    var clues: Array = case_dict["clues"]
    for entry in clues:
        var clue: Dictionary = entry
        if int(clue["point"]) == suspect_idx:
            count += 1
    return count
func case_is_sound(case_dict: Dictionary) -> bool:
    var suspects: Array = case_dict["suspects"]
    var clues: Array = case_dict["clues"]
    var culprit: int = int(case_dict["culprit"])
    if suspects.size() != 4 or clues.size() != CLUES_PER_CASE:
        return false
    if culprit < 0 or culprit >= suspects.size():
        return false
    if times_eliminated(case_dict, culprit) != 0:
        return false
    if times_implicated(case_dict, culprit) < 1:
        return false
    for i in range(suspects.size()):
        if i != culprit and times_eliminated(case_dict, i) < 1:
            return false
    return true
func start_game() -> void:
    cases = case_data()
    case_idx = 0
    solved_count = 0
    failed_count = 0
    particles = []
    state = "play"
    transition_t = -1.0
    _start_case()
    msg = "Case 1: read the first clue, detective."
    msg_t = 3.4
    _update_hud()
func _current() -> Dictionary:
    if cases.is_empty():
        var all_cases: Array = case_data()
        var first: Dictionary = all_cases[0]
        return first
    var d: Dictionary = cases[case_idx]
    return d
func _suspects() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["suspects"]
    return a
func _clues() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["clues"]
    return a
func _start_case() -> void:
    clues_revealed = 1
    ruled_out = [false, false, false, false]
    accuse_mode = false
    pending_accuse = -1
    last_result = ""
    state = "play"
    _update_hud()
func _suspect_rect(i: int) -> Rect2:
    return Rect2(40.0 + float(i) * 300.0, top_pad + 106.0, 285.0, 170.0)
func _next_rect() -> Rect2:
    return Rect2(120.0, top_pad + 422.0, 320.0, 56.0)
func _accuse_rect() -> Rect2:
    return Rect2(480.0, top_pad + 422.0, 320.0, 56.0)
func _clear_rect() -> Rect2:
    return Rect2(840.0, top_pad + 422.0, 320.0, 56.0)
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("CASE %d/3   CLUES %d/%d   SOLVED %d   FAILED %d" % [case_idx + 1, clues_revealed, CLUES_PER_CASE, solved_count, failed_count])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-170.0, 170.0), rng.randf_range(-300.0, -70.0)), "t": 0.0, "col": col})
func _reveal_clue() -> void:
    if clues_revealed >= CLUES_PER_CASE:
        msg = "Every clue is on the board. Time to accuse."
        msg_t = 2.2
        _sfx("tap", 0.75)
        return
    clues_revealed += 1
    _sfx("pop", 0.9 + float(clues_revealed) * 0.06)
    _burst(Vector2(W * 0.5, top_pad + 340.0), Color(0.98, 0.86, 0.50), 10)
    msg = "Clue %d pinned up. Who does it clear or finger?" % clues_revealed
    msg_t = 2.4
    _update_hud()
func _tap_suspect(i: int) -> void:
    var suspect: Dictionary = _suspects()[i]
    if accuse_mode:
        pending_accuse = i
        _sfx("ui", 0.85)
        msg = "Accuse %s? Confirm below - no second chances." % str(suspect["name"])
        msg_t = 3.0
        return
    var now_out: bool = not bool(ruled_out[i])
    ruled_out[i] = now_out
    _sfx("tap", 1.05 if now_out else 0.8)
    if now_out:
        msg = "%s crossed off your board." % str(suspect["name"])
    else:
        msg = "%s is back under suspicion." % str(suspect["name"])
    msg_t = 1.8
func _confirm_accusation() -> void:
    if pending_accuse < 0:
        return
    var d: Dictionary = _current()
    var suspect: Dictionary = _suspects()[pending_accuse]
    var culprit_suspect: Dictionary = _suspects()[int(d["culprit"])]
    accuse_mode = false
    if accusation_correct(d, pending_accuse):
        solved_count += 1
        var points: int = score_for_clues(clues_revealed)
        if ctx != null:
            ctx.add_score(points)
        _sfx("good", 1.1)
        _sfx("coin", 1.2)
        _burst(_suspect_rect(pending_accuse).get_center(), Color(0.98, 0.86, 0.42), 34)
        last_result = "SOLVED"
        msg = "%s did it! Case solved with %d clues. +%d" % [str(suspect["name"]), clues_revealed, points]
    else:
        failed_count += 1
        ruled_out[pending_accuse] = true
        _sfx("bad", 0.75)
        _sfx("hurt", 0.8)
        last_result = "WRONG"
        msg = "%s is innocent! The culprit was %s." % [str(suspect["name"]), str(culprit_suspect["name"])]
    msg_t = 3.2
    pending_accuse = -1
    state = "celebrate"
    transition_t = 2.4
    _update_hud()
func _next_case() -> void:
    transition_t = -1.0
    var impossible: bool = solved_count + (cases.size() - case_idx - 1) < 2
    if case_idx >= cases.size() - 1 or impossible:
        state = "over"
        if solved_count >= 2:
            _sfx("win")
            _burst(Vector2(W * 0.5, top_pad + 300.0), Color(0.98, 0.86, 0.42), 46)
            if ctx != null:
                ctx.add_score(solved_count * 250)
                ctx.end_game(true, "MASTER DETECTIVE - %d OF 3 CASES SOLVED!" % solved_count)
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "ONLY %d OF 3 CASES SOLVED" % solved_count)
        _update_hud()
        return
    case_idx += 1
    _start_case()
    var d: Dictionary = _current()
    msg = "%s. %s" % [str(d["name"]), str(d["scene"])]
    msg_t = 3.4
    _sfx("power", 1.0)
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_case()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 430.0 * delta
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
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if pending_accuse >= 0:
        if _next_rect().has_point(p):
            _confirm_accusation()
            return
        if _accuse_rect().has_point(p):
            pending_accuse = -1
            accuse_mode = false
            msg = "Accusation withdrawn. Keep digging."
            msg_t = 2.0
            _sfx("ui", 0.8)
            return
        return
    if _next_rect().has_point(p):
        _reveal_clue()
        return
    if _accuse_rect().has_point(p):
        accuse_mode = not accuse_mode
        _sfx("ui", 1.15 if accuse_mode else 0.85)
        msg = "ACCUSE mode: tap the culprit." if accuse_mode else "Accuse mode off. Tap suspects to cross them off."
        msg_t = 2.4
        return
    if _clear_rect().has_point(p):
        ruled_out = [false, false, false, false]
        msg = "All red X marks wiped from the board."
        msg_t = 1.8
        _sfx("ui", 0.8)
        return
    for i in range(4):
        if _suspect_rect(i).has_point(p):
            _tap_suspect(i)
            return
func smoke_exercise() -> Dictionary:
    var data: Array = case_data()
    var data_ok: bool = data.size() == 3
    var expected_culprits: Array = [2, 0, 3]
    for i in range(data.size()):
        var d: Dictionary = data[i]
        if int(d["culprit"]) != int(expected_culprits[i]):
            data_ok = false
        if not case_is_sound(d):
            data_ok = false
        var culprit: int = int(d["culprit"])
        if times_eliminated(d, culprit) != 0:
            data_ok = false
        if times_implicated(d, culprit) != 2:
            data_ok = false
        for s in range(4):
            if s != culprit and times_eliminated(d, s) < 1:
                data_ok = false
            if s != culprit and times_implicated(d, s) != 0:
                data_ok = false
            var should_pass: bool = s == culprit
            if accusation_correct(d, s) != should_pass:
                data_ok = false
    var score_ok: bool = score_for_clues(1) == 590 and score_for_clues(3) == 450
    score_ok = score_ok and score_for_clues(6) == 240 and score_for_clues(9) == 150
    var ok: bool = data_ok and score_ok
    return {"ok": ok, "cases": data.size(), "sound": data_ok, "score_3_clues": score_for_clues(3)}
func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var d: Dictionary = _current()
    var cards: Array = [
        [Rect2(40.0, y, 520.0, 44.0), str(d["name"]).to_upper(), Color(0.42, 0.26, 0.16, 0.97)],
        [Rect2(576.0, y, 320.0, 44.0), "CLUES %d / %d" % [clues_revealed, CLUES_PER_CASE], Color(0.22, 0.40, 0.48, 0.97)],
        [Rect2(912.0, y, 328.0, 44.0), "SOLVED %d   FAILED %d" % [solved_count, failed_count], Color(0.50, 0.22, 0.26, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.98, 0.86, 0.55, 0.65), 13, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 18.0)
func _draw_suspect(i: int) -> void:
    var suspect: Dictionary = _suspects()[i]
    var rect: Rect2 = _suspect_rect(i)
    var col: Color = suspect["col"]
    var hair: Color = suspect["hair"]
    var is_out: bool = bool(ruled_out[i])
    var is_pending: bool = i == pending_accuse
    rr(Rect2(rect.position.x, rect.position.y + 6.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 18)
    var paper: Color = Color(0.94, 0.88, 0.74) if not is_out else Color(0.72, 0.68, 0.60)
    rr(rect, paper, 18)
    var edge: Color = Color(0.85, 0.25, 0.22) if is_pending else Color(0.45, 0.30, 0.18)
    if accuse_mode and not is_pending:
        edge = Color(0.85, 0.45, 0.25)
    rr_outline(rect, edge, 18, 5 if is_pending else 3)
    circ(rect.position + Vector2(rect.size.x * 0.5, 14.0), 9.0, Color(0.85, 0.28, 0.26))
    circ(rect.position + Vector2(rect.size.x * 0.5 - 3.0, 11.0), 3.5, Color(1, 1, 1, 0.75))
    var cx: float = rect.position.x + rect.size.x * 0.5
    var head: Vector2 = Vector2(cx, rect.position.y + 62.0)
    var body: PackedVector2Array = PackedVector2Array([head + Vector2(-46.0, 52.0), head + Vector2(46.0, 52.0), head + Vector2(30.0, 20.0), head + Vector2(-30.0, 20.0)])
    draw_colored_polygon(body, col.darkened(0.25) if is_out else col)
    circ(head, 30.0, Color(0.97, 0.80, 0.64) if not is_out else Color(0.78, 0.70, 0.62))
    circ(head + Vector2(0.0, -14.0), 24.0, hair)
    circ(head + Vector2(-22.0, -2.0), 12.0, hair)
    circ(head + Vector2(22.0, -2.0), 12.0, hair)
    circ(head + Vector2(-11.0, 4.0), 4.0, Color(0.14, 0.12, 0.14))
    circ(head + Vector2(11.0, 4.0), 4.0, Color(0.14, 0.12, 0.14))
    draw_arc(head + Vector2(0.0, 12.0), 11.0, 0.25, PI - 0.25, 20, Color(0.45, 0.26, 0.20), 3.5, true)
    txt(str(suspect["name"]), cx, rect.position.y + 128.0, 27, Color(0.20, 0.14, 0.10), rect.size.x - 16.0)
    txt("%s - %s" % [str(suspect["role"]), str(suspect["trait1"])], cx, rect.position.y + 150.0, 20, Color(0.42, 0.30, 0.20), rect.size.x - 14.0)
    txt(str(suspect["trait2"]), cx, rect.position.y + 168.0 - 4.0, 20, Color(0.42, 0.30, 0.20), rect.size.x - 14.0)
    if state == "celebrate":
        var d: Dictionary = _current()
        if i == int(d["culprit"]):
            star(rect.position + Vector2(rect.size.x - 30.0, 32.0), 19.0, Color(0.98, 0.80, 0.30))
            txt("CULPRIT", cx, rect.position.y + 24.0, 21, Color(0.75, 0.20, 0.18), 150.0)
    if is_out:
        var a: Vector2 = rect.position + Vector2(22.0, 22.0)
        var b: Vector2 = rect.position + Vector2(rect.size.x - 22.0, rect.size.y - 22.0)
        draw_line(a, b, Color(0.85, 0.20, 0.18, 0.88), 9.0)
        draw_line(Vector2(b.x, a.y), Vector2(a.x, b.y), Color(0.85, 0.20, 0.18, 0.88), 9.0)
    if is_pending:
        txt("ACCUSED?", cx, rect.position.y + 24.0, 22, Color(0.85, 0.20, 0.18), 160.0)
func _draw_clue_board() -> void:
    var panel: Rect2 = Rect2(40.0, top_pad + 288.0, W - 80.0, 122.0)
    rr(Rect2(panel.position.x, panel.position.y + 6.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.42), 20)
    rr(panel, Color(0.30, 0.20, 0.13), 20)
    rr_outline(panel, Color(0.98, 0.80, 0.36, 0.55), 20, 3)
    for i in range(CLUES_PER_CASE):
        var cx: float = 110.0 + float(i) * 64.0
        var revealed: bool = i < clues_revealed
        var chip_col: Color = Color(0.94, 0.88, 0.72) if revealed else Color(1, 1, 1, 0.16)
        circ(Vector2(cx, panel.position.y + 30.0), 21.0, chip_col)
        ring(Vector2(cx, panel.position.y + 30.0), 21.0, Color(0.98, 0.80, 0.36, 0.75), 3.0)
        var mark: String = str(i + 1) if revealed else "?"
        txt(mark, cx, panel.position.y + 38.0, 23, Color(0.24, 0.16, 0.10) if revealed else Color(1, 1, 1, 0.65), 40.0)
    txt("EVIDENCE", 560.0, panel.position.y + 38.0, 24, Color(0.98, 0.86, 0.55), 220.0)
    var d: Dictionary = _current()
    txt(str(d["scene"]), 940.0, panel.position.y + 38.0, 22, Color(0.92, 0.86, 0.74), 560.0)
    var clue_list: Array = d["clues"]
    var clue: Dictionary = clue_list[clampi(clues_revealed - 1, 0, clue_list.size() - 1)]
    txt("Clue %d: %s" % [clues_revealed, str(clue["text"])], W * 0.5, panel.position.y + 84.0, 29, Color.WHITE, panel.size.x - 70.0)
    var kind_text: String = "This clue points at someone..." if int(clue["point"]) >= 0 else "This clue clears someone..."
    txt(kind_text, W * 0.5, panel.position.y + 110.0, 21, Color(0.98, 0.86, 0.60), 620.0)
func _draw_button(rect: Rect2, label: String, col: Color, enabled: bool) -> void:
    var body_col: Color = col if enabled else col.darkened(0.42)
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 18)
    rr(rect, body_col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.60), 18, 3)
    txt(label, rect.position.x + rect.size.x * 0.5, rect.position.y + 38.0, 28, Color.WHITE, rect.size.x - 22.0)
func _draw_buttons() -> void:
    if pending_accuse >= 0:
        _draw_button(_next_rect(), "CONFIRM ACCUSATION", Color(0.78, 0.24, 0.22), true)
        _draw_button(_accuse_rect(), "CANCEL", Color(0.40, 0.38, 0.52), true)
        _draw_button(_clear_rect(), "THINK AGAIN...", Color(0.34, 0.32, 0.40), false)
        return
    var next_label: String = "NEXT CLUE (%d LEFT)" % (CLUES_PER_CASE - clues_revealed)
    if clues_revealed >= CLUES_PER_CASE:
        next_label = "ALL CLUES REVEALED"
    _draw_button(_next_rect(), next_label, Color(0.24, 0.52, 0.58), clues_revealed < CLUES_PER_CASE)
    var accuse_label: String = "TAP THE CULPRIT!" if accuse_mode else "ACCUSE"
    _draw_button(_accuse_rect(), accuse_label, Color(0.82, 0.28, 0.24) if accuse_mode else Color(0.62, 0.30, 0.24), true)
    _draw_button(_clear_rect(), "CLEAR X MARKS", Color(0.44, 0.38, 0.56), true)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.23, 0.14), Color(0.13, 0.09, 0.06))
    for row in range(9):
        for col_i in range(16):
            var px: float = 44.0 + float(col_i) * 80.0 + float(row % 2) * 34.0
            var py: float = top_pad + 30.0 + float(row) * 62.0
            circ(Vector2(px, py), 3.5, Color(0, 0, 0, 0.20))
    var sway: float = sin(time * 1.6) * 6.0
    circ(Vector2(96.0, top_pad + 286.0), 30.0, Color(0, 0, 0, 0.25))
    ring(Vector2(96.0 + sway, top_pad + 286.0), 28.0, Color(0.80, 0.82, 0.86), 7.0)
    draw_line(Vector2(116.0 + sway, top_pad + 306.0), Vector2(148.0 + sway, top_pad + 338.0), Color(0.55, 0.36, 0.20), 11.0)
    txt("DETECTIVE CLUE BOARD", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    for i in range(4):
        _draw_suspect(i)
    _draw_clue_board()
    _draw_buttons()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 54.0
        var done: bool = i < solved_count
        var col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.28)
        if i == case_idx and state != "over":
            col = Color(0.55, 0.85, 1.0)
        star(Vector2(cx, H - 126.0), 14.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.20, 0.13, 0.08, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.36, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Every innocent is cleared by at least one clue."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
