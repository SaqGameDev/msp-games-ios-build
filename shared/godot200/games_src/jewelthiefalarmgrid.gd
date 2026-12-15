extends "res://scripts/game_base.gd"
## Jewel Thief Alarm Grid - portrait memory-path game.
## The safe route across the laser floor lights up tile by
## tile, then goes dark. Retrace it from memory, step by
## step, from the entry tile to the jewel. A wrong tile
## trips the alarm and costs a life, and the route flashes
## again to help you. Three vaults with longer routes;
## reach the jewel in all three before your lives run out.
const GRID: int = 5
const START_LIVES: int = 3
var vault: int = 1
var lives: int = START_LIVES
var path: Array = []
var step_i: int = 0
var state: String = "show"
var state_t: float = 0.0
var reveal_count: int = 0
var alarm_flash: float = 0.0
var wrong_tile: int = -1
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Jewel Thief Alarm Grid", "tagline": "Memorise the safe route. Dodge the lasers.", "howto": ["Watch the safe path light up tile by tile.", "Then tap the same tiles in order.", "A wrong tile trips the alarm: lose a life.", "Steal the jewel in all 3 vaults to win!"], "bg": Color(0.06, 0.10, 0.20), "accent": Color(0.98, 0.42, 0.42), "accent2": Color(0.50, 0.95, 0.88)}
func tile_row(tile: int) -> int:
    return int(tile / GRID)
func tile_col(tile: int) -> int:
    return tile % GRID
func are_adjacent(a: int, b: int) -> bool:
    var dr: int = absi(tile_row(a) - tile_row(b))
    var dc: int = absi(tile_col(a) - tile_col(b))
    return dr + dc == 1
func is_valid_path(candidate: Array) -> bool:
    if candidate.size() < 2:
        return false
    for i in range(candidate.size()):
        var tile: int = int(candidate[i])
        if tile < 0 or tile >= GRID * GRID:
            return false
        for j in range(i):
            if int(candidate[j]) == tile:
                return false
        if i > 0 and not are_adjacent(int(candidate[i - 1]), tile):
            return false
    return true
func step_correct(candidate: Array, step_index: int, tile: int) -> bool:
    if step_index < 0 or step_index >= candidate.size():
        return false
    return int(candidate[step_index]) == tile
func path_length_for_vault(vault_number: int) -> int:
    return 4 + clampi(vault_number, 1, 3) * 2
func fallback_path(length: int) -> Array:
    if length <= 6:
        return [22, 17, 18, 13, 8, 3]
    if length == 8:
        return [22, 17, 18, 13, 14, 9, 8, 3]
    return [22, 21, 16, 17, 12, 13, 8, 9, 4, 3]
func generate_path(length: int) -> Array:
    for attempt in range(240):
        var moves: Array = []
        for i in range(4):
            moves.append(0)
        for i in range(length - 5):
            moves.append(1 if rng.randf() < 0.5 else -1)
        for i in range(moves.size() - 1, 0, -1):
            var j: int = rng.randi_range(0, i)
            var tmp: int = int(moves[i])
            moves[i] = moves[j]
            moves[j] = tmp
        var row: int = GRID - 1
        var col: int = rng.randi_range(1, GRID - 2)
        var candidate: Array = [row * GRID + col]
        var ok: bool = true
        for entry in moves:
            var mv: int = int(entry)
            if mv == 0:
                row -= 1
            else:
                col += mv
            if row < 0 or col < 0 or col >= GRID:
                ok = false
                break
            candidate.append(row * GRID + col)
        if ok and candidate.size() == length and tile_row(int(candidate[0])) == GRID - 1 and tile_row(int(candidate[candidate.size() - 1])) == 0 and is_valid_path(candidate):
            return candidate
    return fallback_path(length)
func start_game() -> void:
    vault = 1
    lives = START_LIVES
    particles = []
    _start_vault()
    msg = "Vault 1: memorise the glowing route!"
    msg_t = 3.2
    _update_hud()
func _start_vault() -> void:
    path = generate_path(path_length_for_vault(vault))
    step_i = 0
    state = "show"
    state_t = 0.0
    reveal_count = 0
    alarm_flash = 0.0
    wrong_tile = -1
    _update_hud()
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("VAULT %d/3   LIVES %d   STEP %d/%d" % [vault, lives, mini(step_i + 1, path.size()), path.size()])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-230.0, 230.0), rng.randf_range(-340.0, -40.0)), "t": 0.0, "col": col})
func _tile_rect(tile: int) -> Rect2:
    var size: float = 112.0
    var gap: float = 10.0
    var x0: float = W * 0.5 - (size * float(GRID) + gap * float(GRID - 1)) * 0.5
    var y0: float = top_pad + 148.0
    return Rect2(x0 + float(tile_col(tile)) * (size + gap), y0 + float(tile_row(tile)) * (size + gap), size, size)
func _tap_tile(tile: int) -> void:
    if state != "play":
        return
    if step_correct(path, step_i, tile):
        step_i += 1
        _sfx("tap", 0.9 + float(step_i) * 0.05)
        if ctx != null:
            ctx.add_score(25)
        _burst(_tile_rect(tile).get_center(), Color(0.50, 0.95, 0.88), 10)
        if step_i >= path.size():
            _vault_cleared()
        else:
            msg = "Silent step %d of %d..." % [step_i, path.size()]
            msg_t = 1.4
    else:
        lives -= 1
        wrong_tile = tile
        alarm_flash = 1.0
        _sfx("hurt", 0.9)
        _sfx("bad", 1.1)
        _burst(_tile_rect(tile).get_center(), Color(0.98, 0.42, 0.38), 26)
        if lives <= 0:
            state = "over"
            if ctx != null:
                ctx.end_game(false, "ALARM! THE GUARDS GOT YOU")
        else:
            state = "reshow"
            state_t = 1.9
            reveal_count = path.size()
            step_i = 0
            msg = "ALARM! Life lost. Study the route again..."
            msg_t = 2.6
    _update_hud()
func _vault_cleared() -> void:
    var bonus: int = 200 + lives * 50
    if ctx != null:
        ctx.add_score(bonus)
    _burst(_tile_rect(int(path[path.size() - 1])).get_center(), Color(0.55, 0.95, 0.98), 42)
    _burst(_tile_rect(int(path[path.size() - 1])).get_center(), Color(0.99, 0.85, 0.45), 28)
    if vault >= 3:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.end_game(true, "MASTER THIEF! ALL JEWELS STOLEN +%d" % bonus)
    else:
        state = "between"
        state_t = 1.9
        _sfx("coin", 1.2)
        _sfx("power", 1.1)
        msg = "Jewel stolen! Bonus +%d. Deeper into the vault..." % bonus
        msg_t = 2.6
    _update_hud()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if alarm_flash > 0.0:
        alarm_flash = maxf(0.0, alarm_flash - delta * 1.6)
    if state == "show":
        state_t += delta
        reveal_count = mini(path.size(), int(state_t / 0.42) + 1)
        if state_t >= float(path.size()) * 0.42 + 0.9:
            state = "play"
            step_i = 0
            wrong_tile = -1
            msg = "Lights out. Retrace the route from the door!"
            msg_t = 2.6
            _sfx("power", 0.8)
            _update_hud()
    elif state == "reshow":
        state_t -= delta
        if state_t <= 0.0:
            state = "play"
            wrong_tile = -1
            msg = "Try again - %d lives left." % lives
            msg_t = 2.2
            _update_hud()
    elif state == "between":
        state_t -= delta
        if state_t <= 0.0:
            vault += 1
            _start_vault()
            msg = "Vault %d: %d steps this time. Watch closely!" % [vault, path.size()]
            msg_t = 3.0
            _update_hud()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 580.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 1.05:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if not is_press(event) or state != "play":
        return
    var p: Vector2 = press_pos(event)
    for tile in range(GRID * GRID):
        if _tile_rect(tile).has_point(p):
            _tap_tile(tile)
            return
func smoke_exercise() -> Dictionary:
    var good_path: Array = [22, 17, 18, 13, 8, 3]
    var path_ok: bool = is_valid_path(good_path)
    path_ok = path_ok and is_valid_path(fallback_path(8))
    path_ok = path_ok and is_valid_path(fallback_path(10))
    path_ok = path_ok and fallback_path(6).size() == 6
    path_ok = path_ok and fallback_path(8).size() == 8
    path_ok = path_ok and fallback_path(10).size() == 10
    path_ok = path_ok and not is_valid_path([22, 16, 11])
    path_ok = path_ok and not is_valid_path([22, 17, 22])
    path_ok = path_ok and not is_valid_path([22, 27])
    path_ok = path_ok and not is_valid_path([22])
    path_ok = path_ok and not is_valid_path([])
    var adj_ok: bool = are_adjacent(22, 17) and are_adjacent(22, 23)
    adj_ok = adj_ok and not are_adjacent(22, 16)
    adj_ok = adj_ok and not are_adjacent(22, 22)
    adj_ok = adj_ok and tile_row(22) == 4 and tile_col(22) == 2
    adj_ok = adj_ok and tile_row(3) == 0 and tile_col(3) == 3
    var step_ok: bool = step_correct(good_path, 0, 22)
    step_ok = step_ok and step_correct(good_path, 5, 3)
    step_ok = step_ok and not step_correct(good_path, 0, 17)
    step_ok = step_ok and not step_correct(good_path, 6, 3)
    step_ok = step_ok and not step_correct(good_path, -1, 22)
    var len_ok: bool = path_length_for_vault(1) == 6
    len_ok = len_ok and path_length_for_vault(2) == 8
    len_ok = len_ok and path_length_for_vault(3) == 10
    var ok: bool = path_ok and adj_ok and step_ok and len_ok
    return {"ok": ok, "vault3_steps": path_length_for_vault(3), "fallback_valid": is_valid_path(fallback_path(10))}
func _draw_cards_hud() -> void:
    var y: float = top_pad + 52.0
    var hud: Array = [
        [Rect2(36.0, y, 196.0, 46.0), "VAULT %d / 3" % vault, Color(0.18, 0.30, 0.48, 0.97)],
        [Rect2(248.0, y, 224.0, 46.0), "", Color(0.42, 0.20, 0.30, 0.97)],
        [Rect2(488.0, y, 196.0, 46.0), "STEP %d / %d" % [mini(step_i + 1, path.size()), path.size()], Color(0.16, 0.38, 0.40, 0.97)]]
    for entry in hud:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(0.50, 0.95, 0.88, 0.5), 13, 3)
        if str(e[1]) != "":
            txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 16.0)
    txt_left("LIVES", 268.0, y + 32.0, 23, Color.WHITE)
    for i in range(START_LIVES):
        var hx: float = 356.0 + float(i) * 44.0
        var hcol: Color = Color(0.98, 0.45, 0.48) if i < lives else Color(1, 1, 1, 0.20)
        circ(Vector2(hx - 8.0, y + 20.0), 9.0, hcol)
        circ(Vector2(hx + 8.0, y + 20.0), 9.0, hcol)
        var heart: PackedVector2Array = PackedVector2Array([Vector2(hx - 16.0, y + 24.0), Vector2(hx + 16.0, y + 24.0), Vector2(hx, y + 42.0)])
        draw_colored_polygon(heart, hcol)
func _draw_vault_room() -> void:
    rr(Rect2(0.0, H - 268.0, W, 268.0), Color(0.10, 0.13, 0.24), 0)
    rr(Rect2(0.0, H - 268.0, W, 14.0), Color(0.22, 0.28, 0.44), 0)
    for i in range(6):
        var px: float = 36.0 + float(i) * 122.0
        draw_line(Vector2(px, H - 240.0), Vector2(px, H - 140.0), Color(1, 1, 1, 0.06), 6.0)
    for side in range(2):
        var cam_x: float = 58.0 if side == 0 else W - 58.0
        var sweep: float = sin(time * 0.9 + float(side) * 2.2) * 0.5
        rr(Rect2(cam_x - 26.0, top_pad + 118.0, 52.0, 34.0), Color(0.30, 0.34, 0.46), 9)
        var lens: Vector2 = Vector2(cam_x + sweep * 14.0, top_pad + 135.0)
        circ(lens, 11.0, Color(0.12, 0.16, 0.26))
        circ(lens, 5.0, Color(0.98, 0.42, 0.38, 0.55 + sin(time * 5.0) * 0.4))
        var cone: PackedVector2Array = PackedVector2Array([lens, lens + Vector2(sweep * 190.0 - 90.0, 330.0), lens + Vector2(sweep * 190.0 + 90.0, 330.0)])
        draw_colored_polygon(cone, Color(0.99, 0.88, 0.50, 0.05))
func _draw_grid() -> void:
    var frame: Rect2 = Rect2(_tile_rect(0).position.x - 18.0, _tile_rect(0).position.y - 18.0, 636.0, 636.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.45), 24)
    rr(frame, Color(0.13, 0.17, 0.30), 24)
    rr_outline(frame, Color(0.50, 0.95, 0.88, 0.45), 24, 4)
    var shown: Dictionary = {}
    if state == "show" or state == "reshow" or state == "between" or state == "over":
        for i in range(mini(reveal_count, path.size())):
            shown[int(path[i])] = i
    var done: Dictionary = {}
    if state == "play" or state == "reshow":
        for i in range(step_i):
            done[int(path[i])] = i
    for tile in range(GRID * GRID):
        var rect: Rect2 = _tile_rect(tile)
        var checker: bool = (tile_row(tile) + tile_col(tile)) % 2 == 0
        var base_col: Color = Color(0.20, 0.25, 0.42) if checker else Color(0.16, 0.20, 0.36)
        rr(rect, base_col, 16)
        rr_outline(rect, Color(0.55, 0.70, 0.95, 0.28), 16, 2)
        circ(rect.get_center(), 5.0, Color(0.65, 0.78, 1.0, 0.35))
    if state == "play":
        for r in range(GRID - 1):
            var ly: float = _tile_rect(r * GRID).position.y + 117.0
            var laser_a: float = 0.30 + sin(time * 7.0 + float(r) * 1.8) * 0.20
            draw_line(Vector2(frame.position.x + 16.0, ly), Vector2(frame.position.x + frame.size.x - 16.0, ly), Color(0.98, 0.36, 0.34, laser_a), 3.0)
    for tile in range(GRID * GRID):
        var rect2: Rect2 = _tile_rect(tile)
        var c: Vector2 = rect2.get_center()
        if shown.has(tile):
            var order: int = int(shown[tile])
            var is_last: bool = order == path.size() - 1
            var tile_col: Color = Color(0.99, 0.85, 0.42) if is_last else Color(0.30, 0.85, 0.72)
            rr(rect2, Color(tile_col.r, tile_col.g, tile_col.b, 0.88), 16)
            rr_outline(rect2, Color.WHITE, 16, 4)
            if order > 0:
                var prev_c: Vector2 = _tile_rect(int(path[order - 1])).get_center()
                draw_line(prev_c, c, Color(1, 1, 1, 0.75), 7.0)
            circ(c, 27.0, Color(0.08, 0.16, 0.22, 0.9))
            txt(str(order + 1), c.x, c.y + 11.0, 32, Color.WHITE, 56.0)
        elif done.has(tile):
            rr(rect2, Color(0.24, 0.72, 0.52, 0.92), 16)
            rr_outline(rect2, Color(0.65, 1.0, 0.78), 16, 4)
            circ(c + Vector2(-13.0, 8.0), 13.0, Color(0.10, 0.30, 0.22))
            circ(c + Vector2(15.0, -10.0), 13.0, Color(0.10, 0.30, 0.22))
            txt("OK", c.x, c.y + 42.0, 22, Color(0.85, 1.0, 0.90), 70.0)
        if tile == wrong_tile and state == "reshow":
            rr(rect2, Color(0.92, 0.26, 0.24, 0.85), 16)
            txt("X", c.x, c.y + 18.0, 54, Color.WHITE, 80.0)
    if path.size() > 0:
        var start_rect: Rect2 = _tile_rect(int(path[0]))
        if state == "play":
            ring(start_rect.get_center(), 34.0 + sin(time * 5.0) * 4.0, Color(0.99, 0.88, 0.50, 0.9), 5.0)
            txt("DOOR", start_rect.get_center().x, start_rect.position.y + start_rect.size.y - 14.0, 21, Color(0.99, 0.88, 0.50), 90.0)
        var jewel_rect: Rect2 = _tile_rect(int(path[path.size() - 1]))
        var jc: Vector2 = jewel_rect.get_center() + Vector2(0.0, -30.0 + sin(time * 2.6) * 4.0)
        circ(jc, 40.0, Color(0.55, 0.95, 0.98, 0.22 + sin(time * 3.4) * 0.10))
        var gem: PackedVector2Array = PackedVector2Array([jc + Vector2(0.0, -34.0), jc + Vector2(25.0, -8.0), jc + Vector2(14.0, 30.0), jc + Vector2(-14.0, 30.0), jc + Vector2(-25.0, -8.0)])
        draw_colored_polygon(gem, Color(0.45, 0.92, 0.98))
        draw_line(jc + Vector2(-25.0, -8.0), jc + Vector2(25.0, -8.0), Color(1, 1, 1, 0.8), 3.5)
        draw_line(jc + Vector2(0.0, -34.0), jc + Vector2(0.0, 30.0), Color(1, 1, 1, 0.45), 3.0)
        star(jc + Vector2(30.0, -30.0), 11.0, Color(1, 1, 1, 0.9), time * 1.6)
func _draw_thief() -> void:
    var base: Vector2 = Vector2(112.0, H - 216.0)
    var crouch: float = sin(time * 3.0) * 3.0
    draw_line(base + Vector2(-12.0, 44.0), base + Vector2(-30.0, 88.0), Color(0.16, 0.17, 0.26), 16.0)
    draw_line(base + Vector2(14.0, 44.0), base + Vector2(34.0, 84.0), Color(0.16, 0.17, 0.26), 16.0)
    rr(Rect2(base.x - 30.0, base.y - 8.0 + crouch, 62.0, 60.0), Color(0.20, 0.21, 0.32), 18)
    for i in range(3):
        rr(Rect2(base.x - 30.0, base.y + 4.0 + crouch + float(i) * 18.0, 62.0, 8.0), Color(0.42, 0.45, 0.58), 4)
    circ(base + Vector2(4.0, -34.0 + crouch), 25.0, Color(0.96, 0.76, 0.58))
    draw_arc(base + Vector2(4.0, -40.0 + crouch), 25.0, PI, TAU, 22, Color(0.14, 0.15, 0.24), 15.0, true)
    rr(Rect2(base.x - 20.0, base.y - 42.0 + crouch, 50.0, 16.0), Color(0.14, 0.15, 0.24), 8)
    circ(base + Vector2(-4.0, -34.0 + crouch), 3.6, Color.WHITE)
    circ(base + Vector2(13.0, -34.0 + crouch), 3.6, Color.WHITE)
    var sack: Vector2 = base + Vector2(-58.0, 34.0 + crouch)
    circ(sack, 30.0, Color(0.52, 0.42, 0.30))
    circ(sack + Vector2(0.0, -30.0), 12.0, Color(0.44, 0.35, 0.25))
    txt("$", sack.x, sack.y + 11.0, 32, Color(0.99, 0.88, 0.50), 50.0)
    draw_line(base + Vector2(28.0, 8.0 + crouch), base + Vector2(66.0, 30.0 + crouch), Color(0.20, 0.21, 0.32), 15.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.10, 0.15, 0.30), Color(0.05, 0.07, 0.16))
    _draw_vault_room()
    txt("JEWEL THIEF ALARM GRID", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 60.0)
    _draw_cards_hud()
    _draw_grid()
    if alarm_flash > 0.03:
        draw_rect(Rect2(0.0, 0.0, W, H), Color(0.92, 0.20, 0.18, alarm_flash * 0.26))
        txt("ALARM!", W * 0.5, H * 0.47, 64, Color(1.0, 0.60, 0.55, alarm_flash), 460.0)
    _draw_thief()
    for i in range(3):
        var cx: float = W * 0.5 + (float(i) - 1.0) * 56.0
        var col: Color = Color(0.55, 0.95, 0.98) if i < vault - 1 or state == "over" else Color(1, 1, 1, 0.26)
        if i == vault - 1 and state != "over":
            col = Color(0.99, 0.85, 0.45)
        star(Vector2(cx, H - 228.0), 15.0, col)
    var status: String = "WATCH THE ROUTE..."
    if state == "play":
        status = "YOUR MOVE, THIEF"
    elif state == "reshow":
        status = "ROUTE SHOWN AGAIN"
    elif state == "between":
        status = "JEWEL STOLEN!"
    elif state == "over":
        status = "VAULT CLOSED"
    txt(status, W * 0.5 + 60.0, H - 168.0, 30, Color(0.85, 0.96, 1.0), 460.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 1.05
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(50.0, H - 118.0, W - 100.0, 54.0)
    rr(pill, Color(0.07, 0.11, 0.26, 0.96), 15)
    rr_outline(pill, Color(0.98, 0.42, 0.42, 0.6), 15, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Start at the DOOR ring. End at the jewel."
    txt(line, W * 0.5, H - 82.0, 25, Color.WHITE, pill.size.x - 32.0)
