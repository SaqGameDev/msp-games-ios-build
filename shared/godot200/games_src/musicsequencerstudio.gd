extends "res://scripts/game_base.gd"
## Music Sequencer Studio - landscape step sequencer.
## Eight steps, five pitch rows: tap cells to place notes,
## press PLAY and the loop sweeps left to right sounding
## every note it crosses. Three challenges show a target
## melody as ghost rings - rebuild it exactly and press
## CHECK. Between challenges the studio is yours: compose
## freely, change tempo, and enjoy the loop.

const STEPS: int = 8
const ROWS: int = 5
const CELL_W: float = 104.0
const CELL_H: float = 64.0
const PITCHES: Array = [1.6, 1.33, 1.12, 0.95, 0.8]
const ROW_NAMES: Array = ["E", "D", "C", "B", "A"]
const TEMPOS: Array = [0.55, 0.42, 0.32]
const TEMPO_NAMES: Array = ["CHILL", "GROOVE", "TURBO"]

var challenges: Array = []
var challenge_idx: int = 0
var grid: Array = []
var playing: bool = false
var playhead: int = -1
var step_timer: float = 0.0
var tempo_idx: int = 1
var checks: int = 0
var state: String = "play"
var transition_t: float = -1.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Music Sequencer Studio", "tagline": "Place notes, press play, rebuild the ghost melody!", "howto": ["Tap grid cells to place or remove notes.", "Press PLAY to loop your melody aloud.", "Ghost rings show the challenge melody.", "Match it exactly, then press CHECK!"], "bg": Color(0.12, 0.10, 0.30), "accent": Color(0.98, 0.62, 0.30), "accent2": Color(0.42, 0.88, 0.98)}

func _challenge_data() -> Array:
    return [
        {"name": "Rising Sun", "notes": [[0, 4], [2, 3], [4, 2], [6, 1]]},
        {"name": "Bounce Beat", "notes": [[0, 2], [1, 2], [3, 1], [4, 3], [6, 0], [7, 2]]},
        {"name": "Wave Rider", "notes": [[0, 4], [1, 3], [2, 2], [3, 1], [4, 0], [5, 1], [6, 2], [7, 3]]}
    ]

func row_color(row: int) -> Color:
    match row:
        0:
            return Color(0.98, 0.42, 0.48)
        1:
            return Color(0.98, 0.66, 0.30)
        2:
            return Color(0.99, 0.86, 0.36)
        3:
            return Color(0.46, 0.86, 0.55)
        4:
            return Color(0.42, 0.70, 0.98)
    return Color.WHITE

func start_game() -> void:
    challenges = _challenge_data()
    challenge_idx = 0
    tempo_idx = 1
    state = "play"
    transition_t = -1.0
    particles = []
    _start_challenge()
    msg = "Challenge 1: Rising Sun. Fill the 4 ghost rings!"
    msg_t = 3.6
    _update_hud()

func _current() -> Dictionary:
    if challenges.is_empty():
        return {"name": "", "notes": []}
    var d: Dictionary = challenges[challenge_idx]
    return d

func empty_grid() -> Array:
    var out: Array = []
    for i in range(STEPS * ROWS):
        out.append(false)
    return out

func target_grid(notes: Array) -> Array:
    var out: Array = empty_grid()
    for entry in notes:
        var pair: Array = entry
        var step: int = int(pair[0])
        var row: int = int(pair[1])
        if step >= 0 and step < STEPS and row >= 0 and row < ROWS:
            out[row * STEPS + step] = true
    return out

func _target() -> Array:
    var d: Dictionary = _current()
    var notes: Array = d["notes"]
    return target_grid(notes)

func patterns_match(mine: Array, target: Array) -> bool:
    if mine.size() != target.size():
        return false
    for i in range(mine.size()):
        if bool(mine[i]) != bool(target[i]):
            return false
    return true

func match_count(mine: Array, target: Array) -> int:
    var total: int = 0
    var limit: int = mini(mine.size(), target.size())
    for i in range(limit):
        if bool(target[i]) and bool(mine[i]):
            total += 1
    return total

func toggle_cell(cells: Array, idx: int) -> bool:
    if idx < 0 or idx >= cells.size():
        return false
    var now_on: bool = not bool(cells[idx])
    cells[idx] = now_on
    return now_on

func next_step(step: int) -> int:
    return (step + 1) % STEPS

func _start_challenge() -> void:
    grid = empty_grid()
    playing = false
    playhead = -1
    step_timer = 0.0
    checks = 0
    _update_hud()

func _placed_count() -> int:
    var total: int = 0
    for v in grid:
        if bool(v):
            total += 1
    return total

func _grid_origin() -> Vector2:
    return Vector2(118.0, top_pad + 118.0)

func _cell_center(step: int, row: int) -> Vector2:
    var o: Vector2 = _grid_origin()
    return Vector2(o.x + float(step) * CELL_W + CELL_W * 0.5, o.y + float(row) * CELL_H + CELL_H * 0.5)

func _panel_x() -> float:
    return 982.0

func _play_rect() -> Rect2:
    return Rect2(_panel_x(), top_pad + 219.0, 242.0, 60.0)

func _check_rect() -> Rect2:
    return Rect2(_panel_x(), top_pad + 291.0, 242.0, 60.0)

func _clear_rect() -> Rect2:
    return Rect2(_panel_x(), top_pad + 363.0, 116.0, 60.0)

func _tempo_rect() -> Rect2:
    return Rect2(_panel_x() + 126.0, top_pad + 363.0, 116.0, 60.0)

func _update_hud() -> void:
    if ctx != null:
        var target: Array = _target()
        var need: int = 0
        for v in target:
            if bool(v):
                need += 1
        ctx.set_hud("CHALLENGE %d/3   NOTES %d/%d   CHECKS %d" % [challenge_idx + 1, _placed_count(), need, checks])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-120.0, 120.0), rng.randf_range(-260.0, -90.0)), "t": 0.0, "col": col})

func _trigger_step(step: int) -> void:
    for row in range(ROWS):
        if bool(grid[row * STEPS + step]):
            var pitch: float = float(PITCHES[row])
            _sfx("pop", pitch)
            if row == 0:
                _sfx("coin", pitch)
            _burst(_cell_center(step, row), row_color(row), 5)

func _toggle_play() -> void:
    playing = not playing
    if playing:
        playhead = 0
        step_timer = float(TEMPOS[tempo_idx])
        _trigger_step(playhead)
        msg = "Playing your loop at %s tempo." % str(TEMPO_NAMES[tempo_idx])
        _sfx("ui", 1.1)
    else:
        playhead = -1
        msg = "Paused. Tweak the notes, then play again."
        _sfx("ui", 0.8)
    msg_t = 2.2

func _press_check() -> void:
    checks += 1
    var target: Array = _target()
    if patterns_match(grid, target):
        _complete_challenge()
        return
    var need: int = 0
    for v in target:
        if bool(v):
            need += 1
    var got: int = match_count(grid, target)
    var extra: int = _placed_count() - got
    if extra > 0 and got >= need:
        msg = "All ghost notes found, but %d extra note(s) to remove!" % extra
    elif extra > 0:
        msg = "%d of %d ghost notes placed, plus %d extra." % [got, need, extra]
    else:
        msg = "%d of %d ghost notes placed. Keep composing!" % [got, need]
    msg_t = 2.8
    _sfx("bad", 0.85)
    _update_hud()

func _complete_challenge() -> void:
    var d: Dictionary = _current()
    var bonus: int = maxi(200, 540 - checks * 70)
    state = "celebrate"
    transition_t = 2.2
    playing = true
    playhead = 0
    step_timer = float(TEMPOS[tempo_idx])
    _trigger_step(playhead)
    _sfx("good", 1.1)
    _sfx("coin", 1.2)
    if ctx != null:
        ctx.add_score(bonus)
    msg = "%s nailed it! Bonus +%d. Enjoy the loop..." % [str(d["name"]), bonus]
    msg_t = 2.6
    _update_hud()

func _next_challenge() -> void:
    transition_t = -1.0
    if challenge_idx >= challenges.size() - 1:
        state = "over"
        playing = false
        playhead = -1
        _sfx("win")
        _burst(Vector2(W * 0.42, H * 0.42), Color(0.98, 0.62, 0.30), 42)
        if ctx != null:
            ctx.add_score(500)
            ctx.end_game(true, "SEQUENCER STAR - ALL 3 MELODIES!")
        _update_hud()
        return
    challenge_idx += 1
    state = "play"
    _start_challenge()
    var d: Dictionary = _current()
    var notes: Array = d["notes"]
    msg = "Challenge %d: %s. Fill %d ghost rings!" % [challenge_idx + 1, str(d["name"]), notes.size()]
    msg_t = 3.0
    _sfx("power", 1.0)
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if playing and playhead >= 0:
        step_timer -= delta
        if step_timer <= 0.0:
            playhead = next_step(playhead)
            step_timer = float(TEMPOS[tempo_idx])
            _trigger_step(playhead)
    if state == "celebrate" and transition_t > 0.0:
        transition_t -= delta
        if transition_t <= 0.0:
            _next_challenge()
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 380.0 * delta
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
        if _play_rect().has_point(p):
            _toggle_play()
            return
        if _check_rect().has_point(p):
            _press_check()
            return
        if _clear_rect().has_point(p):
            grid = empty_grid()
            msg = "Grid cleared. A silent canvas awaits."
            msg_t = 2.0
            _sfx("ui", 0.75)
            _update_hud()
            return
        if _tempo_rect().has_point(p):
            tempo_idx = (tempo_idx + 1) % TEMPOS.size()
            msg = "Tempo: %s." % str(TEMPO_NAMES[tempo_idx])
            msg_t = 1.8
            _sfx("ui", 0.9 + float(tempo_idx) * 0.15)
            return
        var o: Vector2 = _grid_origin()
        var step: int = int(floor((p.x - o.x) / CELL_W))
        var row: int = int(floor((p.y - o.y) / CELL_H))
        if step >= 0 and step < STEPS and row >= 0 and row < ROWS:
            var now_on: bool = toggle_cell(grid, row * STEPS + step)
            if now_on:
                _sfx("pop", float(PITCHES[row]))
                _burst(_cell_center(step, row), row_color(row), 6)
            else:
                _sfx("tap", 0.7)
            _update_hud()

func smoke_exercise() -> Dictionary:
    var data: Array = _challenge_data()
    var counts_ok: bool = data.size() == 3
    var expected: Array = [4, 6, 8]
    for i in range(data.size()):
        var d: Dictionary = data[i]
        var notes: Array = d["notes"]
        if notes.size() != int(expected[i]):
            counts_ok = false
    var first: Dictionary = data[0]
    var first_notes: Array = first["notes"]
    var target: Array = target_grid(first_notes)
    var exact: bool = patterns_match(target, target)
    var extra: Array = target.duplicate()
    toggle_cell(extra, 0)
    var extra_rejected: bool = not patterns_match(extra, target)
    var toggled: Array = empty_grid()
    var on_state: bool = toggle_cell(toggled, 5)
    var off_state: bool = toggle_cell(toggled, 5)
    var wraps: bool = next_step(7) == 0 and next_step(3) == 4
    var ok: bool = counts_ok and exact and extra_rejected
    ok = ok and on_state and not off_state and wraps
    return {"ok": ok, "challenges": data.size(), "exact": exact, "extra_rejected": extra_rejected, "wraps": wraps}

func _draw_cards() -> void:
    var y: float = top_pad + 54.0
    var d: Dictionary = _current()
    var notes: Array = d["notes"]
    var cards: Array = [
        [Rect2(56.0, y, 380.0, 46.0), str(d["name"]).to_upper(), Color(0.34, 0.22, 0.52, 0.97)],
        [Rect2(452.0, y, 240.0, 46.0), "CHALLENGE %d / 3" % (challenge_idx + 1), Color(0.20, 0.34, 0.58, 0.97)],
        [Rect2(708.0, y, 242.0, 46.0), "NOTES %d / %d" % [_placed_count(), notes.size()], Color(0.52, 0.32, 0.22, 0.97)],
        [Rect2(982.0, y, 242.0, 46.0), "TEMPO " + str(TEMPO_NAMES[tempo_idx]), Color(0.18, 0.44, 0.42, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 14)
        rr(rect, col, 14)
        rr_outline(rect, Color(1, 1, 1, 0.45), 14, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 25, Color.WHITE, rect.size.x - 20.0)

func _draw_grid() -> void:
    var o: Vector2 = _grid_origin()
    var frame: Rect2 = Rect2(o.x - 62.0, o.y - 16.0, CELL_W * float(STEPS) + 84.0, CELL_H * float(ROWS) + 32.0)
    rr(Rect2(frame.position.x, frame.position.y + 8.0, frame.size.x, frame.size.y), Color(0, 0, 0, 0.42), 26)
    rr(frame, Color(0.16, 0.15, 0.38), 26)
    rr_outline(frame, Color(0.58, 0.66, 1.0, 0.70), 26, 4)
    if playing and playhead >= 0:
        var col_rect: Rect2 = Rect2(o.x + float(playhead) * CELL_W + 3.0, o.y - 8.0, CELL_W - 6.0, CELL_H * float(ROWS) + 16.0)
        rr(col_rect, Color(1, 1, 1, 0.14), 14)
        rr_outline(col_rect, Color(0.98, 0.86, 0.42, 0.85), 14, 3)
    var target: Array = _target()
    for row in range(ROWS):
        var label_pos: Vector2 = Vector2(o.x - 34.0, o.y + float(row) * CELL_H + CELL_H * 0.5)
        circ(label_pos, 19.0, row_color(row))
        txt(str(ROW_NAMES[row]), label_pos.x, label_pos.y + 9.0, 24, Color(0.14, 0.12, 0.30), 36.0)
        for step in range(STEPS):
            var idx: int = row * STEPS + step
            var rect: Rect2 = Rect2(o.x + float(step) * CELL_W + 5.0, o.y + float(row) * CELL_H + 5.0, CELL_W - 10.0, CELL_H - 10.0)
            var base: Color = Color(0.24, 0.23, 0.50) if step % 2 == 0 else Color(0.20, 0.19, 0.44)
            if step % 4 == 0:
                base = base.lightened(0.10)
            rr(rect, base, 13)
            rr_outline(rect, Color(1, 1, 1, 0.14), 13, 2)
            var center: Vector2 = _cell_center(step, row)
            var is_target: bool = bool(target[idx])
            var is_on: bool = bool(grid[idx])
            if is_target and not is_on:
                var pulse: float = 0.65 + sin(time * 4.5 + float(step)) * 0.30
                ring(center, 17.0, Color(0.98, 0.86, 0.42, pulse), 4.0)
                circ(center, 5.0, Color(0.98, 0.86, 0.42, pulse))
            if is_on:
                var sounding: bool = playing and playhead == step
                var radius: float = 23.0 if sounding else 19.0
                circ(center, radius + 7.0, Color(row_color(row).r, row_color(row).g, row_color(row).b, 0.30))
                circ(center, radius, row_color(row))
                circ(center + Vector2(-6.0, -7.0), 6.0, Color(1, 1, 1, 0.65))
                if is_target:
                    ring(center, radius + 3.0, Color(0.98, 0.86, 0.42), 4.0)
    for step in range(STEPS):
        var cx: float = o.x + float(step) * CELL_W + CELL_W * 0.5
        var num_col: Color = Color(0.98, 0.86, 0.42) if playing and playhead == step else Color(0.78, 0.84, 1.0, 0.80)
        txt(str(step + 1), cx, o.y + CELL_H * float(ROWS) + 42.0, 24, num_col, 50.0)

func _draw_button(rect: Rect2, label: String, col: Color, size: int) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 18)
    rr(rect, col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.65), 18, 3)
    txt(label, rect.position.x + rect.size.x * 0.5, rect.position.y + 40.0, size, Color.WHITE, rect.size.x - 16.0)

func _draw_panel() -> void:
    var info: Rect2 = Rect2(_panel_x(), top_pad + 118.0, 242.0, 89.0)
    rr(Rect2(info.position.x, info.position.y + 5.0, info.size.x, info.size.y), Color(0, 0, 0, 0.38), 18)
    rr(info, Color(0.20, 0.18, 0.46, 0.97), 18)
    rr_outline(info, Color(0.62, 0.72, 1.0, 0.60), 18, 3)
    for i in range(7):
        var bx: float = info.position.x + 28.0 + float(i) * 29.0
        var level: float = 10.0
        if playing:
            level = 14.0 + absf(sin(time * 7.0 + float(i) * 1.4)) * 34.0
        var bar: Rect2 = Rect2(bx, info.position.y + 66.0 - level, 17.0, level)
        rr(bar, row_color(i % ROWS), 6)
    txt("STUDIO MIXER", info.position.x + 121.0, info.position.y + 28.0, 22, Color(0.86, 0.90, 1.0), 230.0)
    var play_label: String = "STOP" if playing else "PLAY"
    var play_col: Color = Color(0.88, 0.36, 0.34) if playing else Color(0.30, 0.72, 0.42)
    _draw_button(_play_rect(), play_label, play_col, 32)
    _draw_button(_check_rect(), "CHECK", Color(0.98, 0.62, 0.30), 32)
    _draw_button(_clear_rect(), "CLEAR", Color(0.52, 0.36, 0.62), 25)
    _draw_button(_tempo_rect(), "TEMPO", Color(0.24, 0.56, 0.66), 25)
    for i in range(3):
        var cx: float = _panel_x() + 121.0 + (float(i) - 1.0) * 52.0
        var done: bool = i < challenge_idx or state == "over"
        var col: Color = Color(0.98, 0.86, 0.42) if done else Color(1, 1, 1, 0.30)
        if i == challenge_idx and state != "over":
            col = Color(0.55, 0.90, 1.0)
        star(Vector2(cx, top_pad + 452.0), 15.0, col)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.22, 0.18, 0.52), Color(0.08, 0.07, 0.24))
    for i in range(9):
        var px: float = 70.0 + float(i) * 142.0
        var bob: float = sin(time * 3.0 + float(i) * 1.1) * 4.0
        circ(Vector2(px, top_pad - 30.0 + bob), 9.0, row_color(i % ROWS))
        draw_line(Vector2(px + 8.0, top_pad - 30.0 + bob), Vector2(px + 8.0, top_pad - 58.0 + bob), Color(1, 1, 1, 0.65), 3.5)
    txt("MUSIC SEQUENCER STUDIO", W * 0.5, top_pad + 40.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_grid()
    _draw_panel()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.12, 0.11, 0.34, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.72, 0.42, 0.60), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Fill the ghost rings, then press CHECK."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
