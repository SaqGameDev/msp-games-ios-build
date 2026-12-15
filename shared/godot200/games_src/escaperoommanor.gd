extends "res://scripts/game_base.gd"
## Escape Room Manor - portrait adventure puzzle.
## Three locked rooms in an old manor. Search the furniture
## for a brass key and a clue note, work out the 3-digit
## door code from the note, then key it in before the
## five-minute clock runs out. Hints cost points.
const TOTAL_TIME: float = 300.0
const HINT_COST: int = 50
var rooms: Array = []
var room_idx: int = 0
var found_key: bool = false
var found_note: bool = false
var searched: Array = []
var entered: String = ""
var time_left: float = TOTAL_TIME
var hints_used: int = 0
var wrong_codes: int = 0
var state: String = "play"
var transition_t: float = -1.0
var door_flash: float = 0.0
var shake_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Escape Room Manor", "tagline": "Three locked rooms, five minutes, one way out!", "howto": ["Tap furniture to search each room.", "Find the brass key and the clue note.", "Work out the 3-digit code and key it in.", "Escape all 3 rooms before time runs out!"], "bg": Color(0.10, 0.12, 0.20), "accent": Color(0.98, 0.80, 0.36), "accent2": Color(0.45, 0.85, 0.70)}
func room_data() -> Array:
    return [
        {"name": "The Library", "code": "283", "key_name": "Brass Key", "wall": Color(0.30, 0.20, 0.34), "floor": Color(0.36, 0.24, 0.16),
        "note_lines": ["Portraits: 1642, 1718, 1893.", "Take each year's last digit."], "hint_key": "Hint: try the desk drawer.", "hint_note": "Hint: check the bookshelf.",
        "hotspots": [
            {"name": "Bookshelf", "x": 18.0, "y": 42.0, "w": 132.0, "h": 210.0, "kind": "note", "text": "A note slips from a hollow book!"},
            {"name": "Portraits", "x": 176.0, "y": 30.0, "w": 210.0, "h": 104.0, "kind": "flavor", "text": "Three portraits: 1642, 1718, 1893."},
            {"name": "Desk", "x": 168.0, "y": 196.0, "w": 196.0, "h": 104.0, "kind": "key", "text": "The desk drawer holds a brass key!"},
            {"name": "Armchair", "x": 392.0, "y": 196.0, "w": 110.0, "h": 104.0, "kind": "flavor", "text": "Dust, coins, and a very old biscuit."},
            {"name": "Fireplace", "x": 18.0, "y": 272.0, "w": 132.0, "h": 104.0, "kind": "flavor", "text": "Cold ashes. Someone left in a hurry."},
            {"name": "Locked Door", "x": 528.0, "y": 66.0, "w": 104.0, "h": 310.0, "kind": "door", "text": "Locked. It wants a key and a code."}]},
        {"name": "The Conservatory", "code": "529", "key_name": "Iron Key", "wall": Color(0.16, 0.34, 0.30), "floor": Color(0.30, 0.36, 0.26),
        "note_lines": ["Count the plants, left to right:", "orchids, ferns, then palms."], "hint_key": "Hint: look inside the fountain.", "hint_note": "Hint: search the potting bench.",
        "hotspots": [
            {"name": "Orchids", "x": 18.0, "y": 66.0, "w": 120.0, "h": 150.0, "kind": "flavor", "text": "Five orchids bloom in a row."},
            {"name": "Ferns", "x": 156.0, "y": 66.0, "w": 120.0, "h": 150.0, "kind": "flavor", "text": "Two big ferns guard the path."},
            {"name": "Palms", "x": 294.0, "y": 40.0, "w": 120.0, "h": 176.0, "kind": "flavor", "text": "Nine palm fronds sway overhead."},
            {"name": "Potting Bench", "x": 18.0, "y": 246.0, "w": 196.0, "h": 104.0, "kind": "note", "text": "A gardener's note under a flowerpot!"},
            {"name": "Fountain", "x": 244.0, "y": 246.0, "w": 180.0, "h": 118.0, "kind": "key", "text": "An iron key glints in the fountain!"},
            {"name": "Glass Door", "x": 528.0, "y": 66.0, "w": 104.0, "h": 310.0, "kind": "door", "text": "Locked glass door. Key plus code."}]},
        {"name": "The Clock Attic", "code": "714", "key_name": "Golden Key", "wall": Color(0.34, 0.24, 0.18), "floor": Color(0.28, 0.20, 0.16),
        "note_lines": ["Three clocks, three hours.", "Read them left to right."], "hint_key": "Hint: open the old trunk.", "hint_note": "Hint: look behind the mirror.",
        "hotspots": [
            {"name": "Clock Seven", "x": 24.0, "y": 36.0, "w": 112.0, "h": 132.0, "kind": "flavor", "text": "This clock stopped at seven."},
            {"name": "Clock One", "x": 162.0, "y": 36.0, "w": 112.0, "h": 132.0, "kind": "flavor", "text": "This clock stopped at one."},
            {"name": "Clock Four", "x": 300.0, "y": 36.0, "w": 112.0, "h": 132.0, "kind": "flavor", "text": "This clock stopped at four."},
            {"name": "Mirror", "x": 438.0, "y": 36.0, "w": 76.0, "h": 132.0, "kind": "note", "text": "A note is taped behind the mirror!"},
            {"name": "Old Trunk", "x": 120.0, "y": 238.0, "w": 230.0, "h": 112.0, "kind": "key", "text": "The trunk holds a golden key!"},
            {"name": "Attic Door", "x": 528.0, "y": 66.0, "w": 104.0, "h": 310.0, "kind": "door", "text": "The last door. Freedom beyond it."}]}
    ]
func append_digit(current: String, digit: int) -> String:
    if digit < 0 or digit > 9 or current.length() >= 3:
        return current
    return current + str(digit)
func backspace_code(current: String) -> String:
    return "" if current.length() <= 0 else current.substr(0, current.length() - 1)
func code_matches(entered_code: String, room_code: String) -> bool:
    return entered_code.length() == 3 and entered_code == room_code
func can_unlock(has_key: bool, entered_code: String, room_code: String) -> bool:
    return has_key and code_matches(entered_code, room_code)
func room_has_kind(room: Dictionary, kind: String) -> bool:
    var spots: Array = room["hotspots"]
    for entry in spots:
        var spot: Dictionary = entry
        if str(spot["kind"]) == kind:
            return true
    return false
func room_is_complete(room: Dictionary) -> bool:
    var code: String = str(room["code"])
    if code.length() != 3:
        return false
    for i in range(3):
        var ch: String = code.substr(i, 1)
        if ch < "0" or ch > "9":
            return false
    return room_has_kind(room, "key") and room_has_kind(room, "note") and room_has_kind(room, "door")
func escape_bonus(seconds_left: float, hints: int) -> int:
    return maxi(0, int(seconds_left) * 3 - hints * HINT_COST)
func start_game() -> void:
    rooms = room_data()
    room_idx = 0
    time_left = TOTAL_TIME
    hints_used = 0
    wrong_codes = 0
    particles = []
    state = "play"
    transition_t = -1.0
    _start_room()
    msg = "Locked in the library. Search the furniture!"
    msg_t = 3.6
    _update_hud()
func _current() -> Dictionary:
    if rooms.is_empty():
        var all_rooms: Array = room_data()
        var first: Dictionary = all_rooms[0]
        return first
    var d: Dictionary = rooms[room_idx]
    return d
func _hotspots() -> Array:
    var d: Dictionary = _current()
    var a: Array = d["hotspots"]
    return a
func _start_room() -> void:
    found_key = false
    found_note = false
    entered = ""
    searched = []
    for i in range(_hotspots().size()):
        searched.append(false)
    door_flash = 0.0
    _update_hud()
func _room_rect() -> Rect2:
    return Rect2(36.0, top_pad + 150.0, 648.0, 400.0)
func _spot_rect(spot: Dictionary) -> Rect2:
    var o: Vector2 = _room_rect().position
    return Rect2(o.x + float(spot["x"]), o.y + float(spot["y"]), float(spot["w"]), float(spot["h"]))
func _hint_rect() -> Rect2:
    return Rect2(51.0, top_pad + 818.0, 300.0, 48.0)
func _keypad_origin() -> Vector2:
    return Vector2(392.0, top_pad + 652.0)
func _digit_rect(index: int) -> Rect2:
    var o: Vector2 = _keypad_origin()
    var col: int = index % 3
    var row: int = index / 3
    return Rect2(o.x + float(col) * 94.0, o.y + float(row) * 58.0, 86.0, 52.0)
func _update_hud() -> void:
    if ctx != null:
        var mins: int = int(time_left) / 60
        var secs: int = int(time_left) % 60
        ctx.set_hud("ROOM %d/3   TIME %d:%02d   HINTS %d" % [room_idx + 1, mins, secs, hints_used])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-260.0, -60.0)), "t": 0.0, "col": col})
func _search_spot(index: int) -> void:
    var spot: Dictionary = _hotspots()[index]
    var kind: String = str(spot["kind"])
    var rect: Rect2 = _spot_rect(spot)
    if kind == "door":
        door_flash = 0.6
        _sfx("hit", 0.7)
        if not found_key:
            msg = "Locked tight. Find the key first."
        elif entered.length() < 3:
            msg = "Key in hand - now enter the 3-digit code."
        else:
            msg = str(spot["text"])
        msg_t = 2.6
        return
    var already: bool = bool(searched[index])
    searched[index] = true
    msg = str(spot["text"])
    msg_t = 3.0
    if kind == "key" and not found_key:
        found_key = true
        _sfx("coin", 1.15)
        _burst(rect.get_center(), Color(0.98, 0.84, 0.40), 22)
        if ctx != null:
            ctx.add_score(100)
    elif kind == "note" and not found_note:
        found_note = true
        _sfx("power", 1.05)
        _burst(rect.get_center(), Color(0.62, 0.90, 1.0), 18)
        if ctx != null:
            ctx.add_score(75)
    elif already:
        _sfx("tap", 0.75)
        msg = "%s - nothing new here." % str(spot["name"])
    else:
        _sfx("pop", 0.9)
        if ctx != null:
            ctx.add_score(15)
    _update_hud()
func _press_digit(digit: int) -> void:
    if entered.length() >= 3:
        return
    entered = append_digit(entered, digit)
    _sfx("tap", 0.9 + float(digit) * 0.04)
    if entered.length() < 3:
        msg = "Code so far: %s" % entered
        msg_t = 1.4
        return
    var d: Dictionary = _current()
    var code: String = str(d["code"])
    if can_unlock(found_key, entered, code):
        _unlock_room()
        return
    var submitted: String = entered
    wrong_codes += 1
    shake_t = 0.5
    entered = ""
    if code_matches(submitted, code) and not found_key:
        _sfx("bad", 0.85)
        msg = "Right code, but the key is missing!"
    else:
        _sfx("bad", 0.8)
        time_left = maxf(1.0, time_left - 10.0)
        msg = "Wrong code! The lock buzzes. -10 seconds."
    msg_t = 2.8
    _update_hud()
func _unlock_room() -> void:
    var points: int = 400
    if ctx != null:
        ctx.add_score(points)
    _sfx("good", 1.1)
    _sfx("coin", 1.25)
    door_flash = 1.0
    var door_rect: Rect2 = Rect2(564.0, top_pad + 216.0, 104.0, 310.0)
    _burst(door_rect.get_center(), Color(0.62, 0.98, 0.72), 36)
    var d: Dictionary = _current()
    msg = "%s unlocked! +%d" % [str(d["name"]), points]
    msg_t = 2.8
    state = "celebrate"
    transition_t = 1.8
    _update_hud()
func _next_room() -> void:
    transition_t = -1.0
    if room_idx >= rooms.size() - 1:
        state = "over"
        var bonus: int = escape_bonus(time_left, hints_used)
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.98, 0.86, 0.42), 46)
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "YOU ESCAPED THE MANOR! TIME BONUS +%d" % bonus)
        _update_hud()
        return
    room_idx += 1
    state = "play"
    _start_room()
    var d: Dictionary = _current()
    msg = "Into %s. Search everything again." % str(d["name"])
    msg_t = 3.2
    _sfx("power", 1.0)
    _update_hud()
func _use_hint() -> void:
    hints_used += 1
    if ctx != null:
        ctx.add_score(-HINT_COST)
    var d: Dictionary = _current()
    if not found_key:
        msg = "%s (-%d)" % [str(d["hint_key"]), HINT_COST]
    elif not found_note:
        msg = "%s (-%d)" % [str(d["hint_note"]), HINT_COST]
    else:
        var lines: Array = d["note_lines"]
        msg = "Note: %s %s (-%d)" % [str(lines[0]), str(lines[1]), HINT_COST]
    msg_t = 3.6
    _sfx("ui", 1.1)
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if door_flash > 0.0:
        door_flash = maxf(0.0, door_flash - delta * 1.6)
    if shake_t > 0.0:
        shake_t -= delta
    if state == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "TIME UP - THE MANOR KEEPS YOU")
            _update_hud()
        elif int(time_left) % 5 == 0:
            _update_hud()
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_room()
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
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    if _hint_rect().has_point(p):
        _use_hint()
        return
    var labels: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9, -2, 0, -1]
    for i in range(12):
        if _digit_rect(i).has_point(p):
            var value: int = int(labels[i])
            if value >= 0:
                _press_digit(value)
            elif value == -1:
                entered = backspace_code(entered)
                _sfx("tap", 0.7)
            else:
                entered = ""
                _sfx("ui", 0.75)
            return
    var spots: Array = _hotspots()
    for i in range(spots.size()):
        var spot: Dictionary = spots[i]
        if _spot_rect(spot).has_point(p):
            _search_spot(i)
            return
func smoke_exercise() -> Dictionary:
    var data: Array = room_data()
    var data_ok: bool = data.size() == 3
    var expected_codes: Array = ["283", "529", "714"]
    for i in range(data.size()):
        var room: Dictionary = data[i]
        if str(room["code"]) != str(expected_codes[i]):
            data_ok = false
        if not room_is_complete(room):
            data_ok = false
        var spots: Array = room["hotspots"]
        if spots.size() != 6:
            data_ok = false
    var entry_ok: bool = append_digit("", 2) == "2" and append_digit("28", 3) == "283"
    entry_ok = entry_ok and append_digit("283", 9) == "283" and append_digit("2", 12) == "2"
    entry_ok = entry_ok and backspace_code("283") == "28" and backspace_code("") == ""
    var code_ok: bool = code_matches("283", "283") and not code_matches("284", "283")
    code_ok = code_ok and not code_matches("28", "283")
    var unlock_ok: bool = can_unlock(true, "529", "529") and not can_unlock(false, "529", "529")
    unlock_ok = unlock_ok and not can_unlock(true, "520", "529")
    var bonus_ok: bool = escape_bonus(100.0, 2) == 200 and escape_bonus(10.0, 5) == 0
    var ok: bool = data_ok and entry_ok and code_ok and unlock_ok and bonus_ok
    return {"ok": ok, "rooms": data.size(), "data_ok": data_ok, "bonus": escape_bonus(100.0, 2)}
func _draw_cards() -> void:
    var y: float = top_pad + 58.0
    var d: Dictionary = _current()
    var mins: int = int(time_left) / 60
    var secs: int = int(time_left) % 60
    var time_col: Color = Color(0.62, 0.24, 0.24, 0.97) if time_left < 60.0 else Color(0.20, 0.42, 0.50, 0.97)
    var cards: Array = [
        [Rect2(40.0, y, 320.0, 78.0), str(d["name"]).to_upper(), "ROOM %d OF 3" % (room_idx + 1), Color(0.40, 0.26, 0.48, 0.97)],
        [Rect2(380.0, y, 300.0, 78.0), "%d:%02d" % [mins, secs], "HINTS %d  WRONG %d" % [hints_used, wrong_codes], time_col]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[3]
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 18)
        rr(rect, col, 18)
        rr_outline(rect, Color(0.98, 0.86, 0.55, 0.70), 18, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 38.0, 30, Color.WHITE, rect.size.x - 18.0)
        txt(str(e[2]), rect.position.x + rect.size.x * 0.5, rect.position.y + 66.0, 22, Color(0.94, 0.90, 1.0), rect.size.x - 18.0)
func _draw_spot_art(spot: Dictionary, rect: Rect2, index: int) -> void:
    var kind: String = str(spot["kind"])
    var name: String = str(spot["name"])
    var done: bool = bool(searched[index])
    var base: Color = Color(0.52, 0.38, 0.26)
    if kind == "door":
        base = Color(0.42, 0.28, 0.18)
    elif kind == "key":
        base = Color(0.50, 0.40, 0.24)
    elif kind == "note":
        base = Color(0.36, 0.42, 0.52)
    if done and kind != "door":
        base = base.darkened(0.22)
    var glow: float = 0.0
    if kind == "door":
        glow = door_flash
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 14)
    rr(rect, base, 14)
    var edge: Color = Color(0.98, 0.86, 0.50, 0.45 + glow * 0.55)
    rr_outline(rect, edge, 14, 4 if glow > 0.05 else 3)
    var c: Vector2 = rect.get_center()
    if kind == "door":
        rr(rect.grow(-14.0), Color(0.30, 0.19, 0.12), 10)
        draw_line(Vector2(c.x, rect.position.y + 18.0), Vector2(c.x, rect.position.y + rect.size.y - 18.0), Color(0.18, 0.11, 0.07), 5.0)
        circ(Vector2(rect.position.x + 26.0, c.y), 11.0, Color(0.98, 0.82, 0.38))
        ring(Vector2(rect.position.x + 26.0, c.y), 11.0, Color(0.55, 0.40, 0.16), 3.0)
        txt("EXIT", c.x, rect.position.y + 44.0, 27, Color(0.98, 0.86, 0.50), rect.size.x - 12.0)
        if found_key:
            txt("KEY OK", c.x, rect.position.y + rect.size.y - 22.0, 20, Color(0.62, 0.98, 0.72), rect.size.x - 8.0)
    elif name.contains("Clock"):
        circ(c + Vector2(0.0, -16.0), 38.0, Color(0.95, 0.90, 0.78))
        ring(c + Vector2(0.0, -16.0), 38.0, Color(0.40, 0.28, 0.16), 6.0)
        var hour: float = 7.0
        if name.contains("One"):
            hour = 1.0
        elif name.contains("Four"):
            hour = 4.0
        var ang: float = hour / 12.0 * TAU - PI * 0.5
        draw_line(c + Vector2(0.0, -16.0), c + Vector2(cos(ang), sin(ang)) * 26.0 + Vector2(0.0, -16.0), Color(0.22, 0.16, 0.12), 6.0)
        draw_line(c + Vector2(0.0, -16.0), c + Vector2(0.0, -48.0), Color(0.22, 0.16, 0.12), 4.0)
    elif name.contains("Portrait"):
        for i in range(3):
            var px: float = rect.position.x + 38.0 + float(i) * 68.0
            rr(Rect2(px - 28.0, rect.position.y + 12.0, 56.0, 66.0), Color(0.78, 0.62, 0.30), 6)
            rr(Rect2(px - 21.0, rect.position.y + 19.0, 42.0, 52.0), Color(0.24, 0.28, 0.44), 5)
            circ(Vector2(px, rect.position.y + 40.0), 13.0, Color(0.95, 0.80, 0.64))
        txt("1642   1718   1893", c.x, rect.position.y + rect.size.y - 10.0, 20, Color(0.98, 0.90, 0.70), rect.size.x - 8.0)
    elif name.contains("Orchid") or name.contains("Fern") or name.contains("Palm"):
        var count: int = 5
        if name.contains("Fern"):
            count = 2
        elif name.contains("Palm"):
            count = 9
        for i in range(count):
            var px2: float = rect.position.x + 20.0 + float(i) * (rect.size.x - 40.0) / float(maxi(1, count - 1))
            if count == 1:
                px2 = c.x
            var sway: float = sin(time * 2.2 + float(i) * 1.3) * 4.0
            draw_line(Vector2(px2, rect.position.y + rect.size.y - 34.0), Vector2(px2 + sway, rect.position.y + 42.0), Color(0.24, 0.62, 0.34), 6.0)
            circ(Vector2(px2 + sway, rect.position.y + 38.0), 13.0, Color(0.92, 0.52, 0.72) if name.contains("Orchid") else Color(0.36, 0.78, 0.42))
        rr(Rect2(rect.position.x + 14.0, rect.position.y + rect.size.y - 36.0, rect.size.x - 28.0, 24.0), Color(0.62, 0.38, 0.24), 7)
    elif name.contains("Fountain"):
        circ(c + Vector2(0.0, 22.0), 58.0, Color(0.36, 0.66, 0.84))
        ring(c + Vector2(0.0, 22.0), 58.0, Color(0.72, 0.76, 0.80), 8.0)
        draw_line(c + Vector2(0.0, 18.0), c + Vector2(0.0, -38.0), Color(0.72, 0.76, 0.80), 10.0)
        for i in range(5):
            var drop_x: float = c.x + float(i - 2) * 22.0
            var drop_y: float = c.y - 30.0 + fmod(time * 70.0 + float(i) * 17.0, 52.0)
            circ(Vector2(drop_x, drop_y), 5.0, Color(0.72, 0.90, 1.0, 0.85))
    elif name.contains("Bookshelf"):
        var book_cols: Array = [Color(0.78, 0.32, 0.30), Color(0.30, 0.52, 0.82), Color(0.34, 0.72, 0.44), Color(0.92, 0.70, 0.30)]
        for shelf in range(3):
            var sy: float = rect.position.y + 26.0 + float(shelf) * 62.0
            for b in range(5):
                var bx: float = rect.position.x + 16.0 + float(b) * 22.0
                var bc: Color = book_cols[(b + shelf) % 4]
                rr(Rect2(bx, sy, 17.0, 44.0), bc, 3)
            rr(Rect2(rect.position.x + 10.0, sy + 46.0, rect.size.x - 20.0, 8.0), Color(0.30, 0.20, 0.13), 3)
    else:
        rr(Rect2(rect.position.x + 16.0, rect.position.y + 20.0, rect.size.x - 32.0, 16.0), Color(1, 1, 1, 0.20), 7)
        circ(c + Vector2(-rect.size.x * 0.26, 8.0), 15.0, Color(0, 0, 0, 0.18))
        circ(c + Vector2(rect.size.x * 0.26, 8.0), 15.0, Color(0, 0, 0, 0.18))
    txt(name.to_upper(), c.x, rect.position.y + rect.size.y - 12.0, 19, Color.WHITE, rect.size.x - 8.0)
    if done and kind != "door":
        circ(rect.position + Vector2(rect.size.x - 20.0, 20.0), 13.0, Color(0.36, 0.78, 0.46))
        txt("OK", rect.position.x + rect.size.x - 20.0, rect.position.y + 26.0, 15, Color.WHITE, 30.0)
func _draw_room() -> void:
    var room: Rect2 = _room_rect()
    var d: Dictionary = _current()
    var wall: Color = d["wall"]
    var floor_col: Color = d["floor"]
    var shake: float = 0.0
    if shake_t > 0.0:
        shake = sin(time * 70.0) * 4.0 * shake_t
    var shifted: Rect2 = Rect2(room.position.x + shake, room.position.y, room.size.x, room.size.y)
    rr(Rect2(shifted.position.x, shifted.position.y + 7.0, shifted.size.x, shifted.size.y), Color(0, 0, 0, 0.45), 24)
    rr(shifted, wall, 24)
    rr(Rect2(shifted.position.x, shifted.position.y + 318.0, shifted.size.x, 82.0), floor_col, 20)
    for i in range(7):
        var px: float = shifted.position.x + 52.0 + float(i) * 92.0
        draw_line(Vector2(px, shifted.position.y + 322.0), Vector2(px - 24.0, shifted.position.y + 396.0), Color(0, 0, 0, 0.20), 4.0)
    rr_outline(shifted, Color(0.98, 0.86, 0.55, 0.55), 24, 3)
    var spots: Array = _hotspots()
    for i in range(spots.size()):
        var spot: Dictionary = spots[i]
        var rect: Rect2 = _spot_rect(spot)
        rect.position.x += shake
        _draw_spot_art(spot, rect, i)
func _draw_inventory() -> void:
    var panel: Rect2 = Rect2(36.0, top_pad + 566.0, 330.0, 316.0)
    rr(Rect2(panel.position.x, panel.position.y + 5.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.42), 20)
    rr(panel, Color(0.18, 0.20, 0.36, 0.97), 20)
    rr_outline(panel, Color(0.72, 0.88, 1.0, 0.55), 20, 3)
    txt("INVENTORY", panel.position.x + 165.0, panel.position.y + 38.0, 27, Color.WHITE, 300.0)
    var d: Dictionary = _current()
    var key_y: float = panel.position.y + 86.0
    ring(Vector2(panel.position.x + 58.0, key_y), 20.0, Color(0.98, 0.82, 0.38) if found_key else Color(1, 1, 1, 0.28), 7.0)
    draw_line(Vector2(panel.position.x + 74.0, key_y), Vector2(panel.position.x + 128.0, key_y), Color(0.98, 0.82, 0.38) if found_key else Color(1, 1, 1, 0.28), 8.0)
    draw_line(Vector2(panel.position.x + 112.0, key_y), Vector2(panel.position.x + 112.0, key_y + 18.0), Color(0.98, 0.82, 0.38) if found_key else Color(1, 1, 1, 0.28), 7.0)
    var key_text: String = str(d["key_name"]) if found_key else "Key: not found"
    txt_left(key_text, panel.position.x + 146.0, key_y + 9.0, 24, Color.WHITE if found_key else Color(1, 1, 1, 0.60))
    var note_rect: Rect2 = Rect2(panel.position.x + 26.0, panel.position.y + 126.0, 278.0, 104.0)
    rr(note_rect, Color(0.95, 0.90, 0.76) if found_note else Color(1, 1, 1, 0.14), 12)
    if found_note:
        var lines: Array = d["note_lines"]
        txt("CLUE NOTE", note_rect.position.x + 139.0, note_rect.position.y + 32.0, 22, Color(0.42, 0.30, 0.16), 260.0)
        txt(str(lines[0]), note_rect.position.x + 139.0, note_rect.position.y + 64.0, 21, Color(0.24, 0.18, 0.12), 266.0)
        txt(str(lines[1]), note_rect.position.x + 139.0, note_rect.position.y + 90.0, 21, Color(0.24, 0.18, 0.12), 266.0)
    else:
        txt("Clue note: not found", note_rect.position.x + 139.0, note_rect.position.y + 60.0, 23, Color(1, 1, 1, 0.60), 266.0)
    var hint_local: Rect2 = Rect2(panel.position.x + 15.0, panel.position.y + 252.0, 300.0, 48.0)
    rr(hint_local, Color(0.62, 0.42, 0.22), 14)
    rr_outline(hint_local, Color(1, 1, 1, 0.60), 14, 3)
    txt("HINT (-%d PTS)" % HINT_COST, hint_local.position.x + 150.0, hint_local.position.y + 32.0, 25, Color.WHITE, 290.0)
func _draw_keypad() -> void:
    var panel: Rect2 = Rect2(382.0, top_pad + 566.0, 302.0, 316.0)
    rr(Rect2(panel.position.x, panel.position.y + 5.0, panel.size.x, panel.size.y), Color(0, 0, 0, 0.42), 20)
    rr(panel, Color(0.14, 0.16, 0.28, 0.97), 20)
    rr_outline(panel, Color(0.98, 0.86, 0.55, 0.60), 20, 3)
    txt("DOOR CODE", panel.position.x + 151.0, panel.position.y + 36.0, 27, Color.WHITE, 280.0)
    for i in range(3):
        var cx: float = panel.position.x + 151.0 + (float(i) - 1.0) * 62.0
        var filled: bool = i < entered.length()
        circ(Vector2(cx, panel.position.y + 62.0), 22.0, Color(0.98, 0.86, 0.50) if filled else Color(1, 1, 1, 0.18))
        ring(Vector2(cx, panel.position.y + 62.0), 22.0, Color(1, 1, 1, 0.55), 3.0)
        if filled:
            txt(entered.substr(i, 1), cx, panel.position.y + 71.0, 27, Color(0.24, 0.18, 0.10), 40.0)
    var labels: Array = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "DEL"]
    for i in range(12):
        var rect: Rect2 = _digit_rect(i)
        var col: Color = Color(0.30, 0.42, 0.62)
        if i == 9 or i == 11:
            col = Color(0.52, 0.34, 0.40)
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.50), 14, 2)
        txt(str(labels[i]), rect.position.x + rect.size.x * 0.5, rect.position.y + 39.0, 28, Color.WHITE, rect.size.x - 8.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.22, 0.42), Color(0.07, 0.08, 0.18))
    for i in range(9):
        var px: float = 52.0 + float(i) * 80.0
        var flicker: float = 0.75 + sin(time * 7.0 + float(i) * 1.7) * 0.20
        circ(Vector2(px, top_pad - 34.0), 9.0, Color(0.99, 0.78, 0.36, flicker))
        rr(Rect2(px - 4.0, top_pad - 24.0, 8.0, 20.0), Color(0.92, 0.88, 0.80), 3)
    txt("ESCAPE ROOM MANOR", W * 0.5, top_pad + 42.0, 40, Color.WHITE, W - 56.0)
    _draw_cards()
    _draw_room()
    _draw_inventory()
    _draw_keypad()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var done: bool = i < room_idx or state == "over"
        var col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.30)
        if i == room_idx and state != "over":
            col = Color(0.45, 0.85, 0.70)
        star(Vector2(cx, H - 140.0), 15.0, col)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.14, 0.15, 0.32, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.36, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Find the key and note, then enter the code."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 104.0)
