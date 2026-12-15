extends "res://scripts/game_base.gd"
## Time Rewind Temple — landscape 1280x720. Each chamber's gate only
## stays open while its pressure switch is held. RECORD a run onto the
## switch, tap REWIND, and your ghost replays that run in a loop,
## holding the switch while you walk through the gate. Clear both
## chambers before the temple timer runs out.

const CHAMBERS: int = 2
const PLAYER_W: float = 34.0
const PLAYER_H: float = 48.0
const MOVE_SPEED: float = 305.0
const JUMP_VEL: float = 800.0
const GRAV: float = 2150.0
const MAX_FALL: float = 1050.0
const REC_MAX: float = 10.0
const SAMPLE_DT: float = 1.0 / 60.0
const TIME_LIMIT: float = 240.0
const FLOOR_Y: float = 560.0

var chamber_i: int = 0
var phase: String = "record"  # record | replay | clear | over
var state_t: float = 0.0
var time_left: float = TIME_LIMIT
var rewinds_used: int = 0
var player_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var player_vel: Vector2 = Vector2.ZERO
var facing: int = 1
var grounded: bool = true
var jump_queued: bool = false
var run_phase: float = 0.0
var platforms: Array = []     # Rect2 solids (excluding the gate)
var switch_rect: Rect2 = Rect2(380, 452, 96, 18)
var gate_x: float = 820.0
var gate_amount: float = 0.0  # 0 closed, 1 fully raised
var switch_held: bool = false
var ghost_on_switch: bool = false
var exit_pos: Vector2 = Vector2(1120, FLOOR_Y)
var spikes: Array = []        # Rect2 hazards on the floor
var start_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var recording: Array = []     # Vector2 samples of the recorded run
var rec_acc: float = 0.0
var ghost_pos: Vector2 = Vector2(-200, -200)
var ghost_idx: int = 0
var ghost_acc: float = 0.0
var ghost_trail: Array = []
var touches: Dictionary = {}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var switch_scored: bool = false

func meta() -> Dictionary:
    return {"title": "Time Rewind Temple",
        "tagline": "Record yourself. Rewind. Team up with your ghost!",
        "howto": ["Hold LEFT / RIGHT to move, tap JUMP to jump.",
            "RECORD: run onto the glowing switch and stand there.",
            "Tap REWIND: your ghost replays the run and holds it.",
            "Walk through the open gate. Clear both chambers in time!"],
        "bg": Color(0.16, 0.12, 0.24), "accent": Color(0.99, 0.80, 0.38),
        "accent2": Color(0.45, 0.92, 0.98)}

func start_game() -> void:
    time_left = TIME_LIMIT
    rewinds_used = 0
    particles = []
    touches = {}
    msg = "Chamber 1: RECORD - run right and stand on the switch!"
    msg_t = 3.6
    _build_chamber(0)
    _update_hud()

func _build_chamber(i: int) -> void:
    chamber_i = i
    phase = "record"
    state_t = 0.0
    recording = []
    rec_acc = 0.0
    ghost_idx = 0
    ghost_acc = 0.0
    ghost_pos = Vector2(-200, -200)
    ghost_trail = []
    gate_amount = 0.0
    switch_held = false
    ghost_on_switch = false
    switch_scored = false
    platforms = []
    spikes = []
    if i == 0:
        start_pos = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
        platforms.append(Rect2(0, FLOOR_Y, W, 42))
        platforms.append(Rect2(300, 470, 230, 28))
        switch_rect = Rect2(380, 452, 96, 18)
        gate_x = 820.0
        # Solid wall above the gate so it cannot be jumped over.
        platforms.append(Rect2(gate_x, 250, 38, 180))
        exit_pos = Vector2(1120, FLOOR_Y)
    else:
        start_pos = Vector2(110, FLOOR_Y - PLAYER_H * 0.5)
        platforms.append(Rect2(0, FLOOR_Y, W, 42))
        platforms.append(Rect2(210, 472, 200, 28))
        platforms.append(Rect2(470, 384, 210, 28))
        switch_rect = Rect2(528, 366, 96, 18)
        gate_x = 920.0
        platforms.append(Rect2(gate_x, 250, 38, 180))
        exit_pos = Vector2(1160, FLOOR_Y)
        spikes.append(Rect2(712, FLOOR_Y - 24, 96, 24))
    player_pos = start_pos
    player_vel = Vector2.ZERO
    facing = 1
    grounded = true
    jump_queued = false

func _update_hud() -> void:
    if ctx == null:
        return
    var phase_name: String = "RECORD" if phase == "record" else "REPLAY"
    if phase == "clear":
        phase_name = "CLEAR"
    ctx.set_hud("CHAMBER %d/%d   %s   TIME %d" % [chamber_i + 1, CHAMBERS,
        phase_name, maxi(int(ceil(time_left)), 0)])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-240, 240), rng.randf_range(-300, 40)),
            "t": 0.0, "col": col})

func _player_rect(p: Vector2) -> Rect2:
    return Rect2(p.x - PLAYER_W * 0.5, p.y - PLAYER_H * 0.5,
        PLAYER_W, PLAYER_H)

func _gate_rect() -> Rect2:
    # The barred gate slides up into the wall as gate_amount grows.
    return Rect2(gate_x, 430.0 - gate_amount * 132.0, 38, 132)

func _solids() -> Array:
    var solids: Array = platforms.duplicate()
    solids.append(_gate_rect())
    return solids

func step_player(delta: float, move_dir: int, want_jump: bool) -> void:
    if want_jump and grounded:
        player_vel.y = -JUMP_VEL
        grounded = false
        _sfx("jump", 1.0)
        _burst(player_pos + Vector2(0, PLAYER_H * 0.5),
            Color(0.85, 0.78, 0.62), 6)
    player_vel.x = float(move_dir) * MOVE_SPEED
    if move_dir != 0:
        facing = move_dir
        run_phase += delta * 11.0
    player_vel.y = minf(player_vel.y + GRAV * delta, MAX_FALL)
    var solids: Array = _solids()
    # Horizontal move and resolve.
    player_pos.x += player_vel.x * delta
    var rect: Rect2 = _player_rect(player_pos)
    for sr in solids:
        var solid: Rect2 = sr
        if not rect.intersects(solid):
            continue
        if player_vel.x > 0.0:
            player_pos.x = solid.position.x - PLAYER_W * 0.5 - 0.5
        elif player_vel.x < 0.0:
            player_pos.x = solid.position.x + solid.size.x \
                + PLAYER_W * 0.5 + 0.5
        rect = _player_rect(player_pos)
    # Vertical move and resolve (only when approaching from that side,
    # so jumping beside a platform never snaps the player under it).
    var prev_bottom: float = player_pos.y + PLAYER_H * 0.5
    var prev_top: float = player_pos.y - PLAYER_H * 0.5
    player_pos.y += player_vel.y * delta
    grounded = false
    rect = _player_rect(player_pos)
    for sr2 in solids:
        var solid2: Rect2 = sr2
        if not rect.intersects(solid2):
            continue
        if player_vel.y >= 0.0 and prev_bottom <= solid2.position.y + 16.0:
            player_pos.y = solid2.position.y - PLAYER_H * 0.5
            player_vel.y = 0.0
            grounded = true
        elif player_vel.y < 0.0 and prev_top >= solid2.position.y \
                + solid2.size.y - 16.0:
            player_pos.y = solid2.position.y + solid2.size.y \
                + PLAYER_H * 0.5 + 0.5
            player_vel.y = 0.0
        rect = _player_rect(player_pos)
    player_pos.x = clampf(player_pos.x, 30.0, W - 30.0)
    if player_pos.y > H + 80.0:
        player_pos = start_pos
        player_vel = Vector2.ZERO

func _on_switch(p: Vector2) -> bool:
    return _player_rect(p).intersects(switch_rect)

func update_switch_gate(delta: float) -> void:
    ghost_on_switch = phase == "replay" and _on_switch(ghost_pos)
    var player_on: bool = _on_switch(player_pos)
    switch_held = player_on or ghost_on_switch
    if switch_held and not switch_scored:
        switch_scored = true
        _add(50)
        _sfx("good", 1.1)
    var target: float = 1.0 if switch_held else 0.0
    var rate: float = 1.9 * delta
    if gate_amount < target:
        gate_amount = minf(gate_amount + rate, target)
    elif gate_amount > target:
        gate_amount = maxf(gate_amount - rate, target)

func _record_sample() -> void:
    if recording.size() < int(REC_MAX / SAMPLE_DT):
        recording.append(player_pos)

func do_rewind() -> void:
    if phase != "record" or recording.size() < 20:
        return
    # The temple stretches a final stand on the switch into a long hold,
    # so the ghost keeps the gate open while you cross.
    var last: Vector2 = recording[recording.size() - 1]
    if _on_switch(last):
        for i in range(270):
            recording.append(last)
        msg = "Your ghost holds the switch! Run through the gate!"
    else:
        msg = "Rewound! If the gate stays shut, RECORD AGAIN."
    phase = "replay"
    rewinds_used += 1
    player_pos = start_pos
    player_vel = Vector2.ZERO
    facing = 1
    ghost_idx = 0
    ghost_acc = 0.0
    ghost_pos = recording[0]
    ghost_trail = []
    _sfx("power", 0.8)
    _burst(start_pos, Color(0.45, 0.92, 0.98), 26)
    msg_t = 3.2
    _update_hud()

func do_record_again() -> void:
    if phase != "replay":
        return
    phase = "record"
    recording = []
    rec_acc = 0.0
    ghost_pos = Vector2(-200, -200)
    ghost_trail = []
    player_pos = start_pos
    player_vel = Vector2.ZERO
    facing = 1
    switch_scored = false
    _sfx("ui", 1.0)
    msg = "RECORD again: stand on the switch, then REWIND."
    msg_t = 3.0
    _update_hud()

func step_ghost(delta: float) -> void:
    if phase != "replay" or recording.is_empty():
        return
    ghost_acc += delta
    while ghost_acc >= SAMPLE_DT:
        ghost_acc -= SAMPLE_DT
        ghost_idx += 1
        if ghost_idx >= recording.size():
            ghost_idx = 0
            _burst(ghost_pos, Color(0.45, 0.92, 0.98, 0.9), 8)
        ghost_pos = recording[ghost_idx]
    ghost_trail.append({"pos": ghost_pos, "t": 0.0})
    if ghost_trail.size() > 16:
        ghost_trail.remove_at(0)

func _chamber_done() -> void:
    _add(500 + chamber_i * 200)
    _burst(exit_pos + Vector2(0, -80), Color(0.99, 0.85, 0.40), 42)
    if chamber_i + 1 >= CHAMBERS:
        phase = "over"
        _add(int(time_left) * 2)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "TEMPLE SOLVED - TIME MASTER!")
        return
    phase = "clear"
    state_t = 1.8
    _sfx("win", 1.05)
    msg = "Chamber cleared! The next switch is higher..."
    msg_t = 2.6
    _update_hud()

func _btn_left() -> Rect2:
    return Rect2(28, H - 118, 116, 92)

func _btn_right() -> Rect2:
    return Rect2(160, H - 118, 116, 92)

func _btn_jump() -> Rect2:
    return Rect2(W - 156, H - 118, 128, 92)

func _btn_action() -> Rect2:
    return Rect2(W * 0.5 - 150, top_pad + 10, 300, 62)

func _touch_in(rect: Rect2) -> bool:
    for key in touches.keys():
        var p: Vector2 = touches[key]
        if rect.has_point(p):
            return true
    return false

func _move_dir() -> int:
    var dir: int = 0
    if _touch_in(_btn_left()) or Input.is_physical_key_pressed(KEY_LEFT) \
            or Input.is_physical_key_pressed(KEY_A):
        dir -= 1
    if _touch_in(_btn_right()) or Input.is_physical_key_pressed(KEY_RIGHT) \
            or Input.is_physical_key_pressed(KEY_D):
        dir += 1
    return dir

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.033)
    if msg_t > 0.0:
        msg_t -= delta
    if phase == "clear":
        state_t -= delta
        if state_t <= 0.0:
            _build_chamber(chamber_i + 1)
            msg = "Chamber 2: climb to the high switch, beware spikes!"
            msg_t = 3.4
            _update_hud()
    elif phase == "record" or phase == "replay":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            phase = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "TIME RAN OUT IN THE TEMPLE")
        else:
            var want_jump: bool = jump_queued \
                or Input.is_physical_key_pressed(KEY_SPACE) \
                or Input.is_physical_key_pressed(KEY_UP)
            jump_queued = false
            step_player(delta, _move_dir(), want_jump)
            if phase == "record":
                rec_acc += delta
                while rec_acc >= SAMPLE_DT:
                    rec_acc -= SAMPLE_DT
                    _record_sample()
                if float(recording.size()) * SAMPLE_DT >= REC_MAX:
                    do_rewind()
            else:
                step_ghost(delta)
            update_switch_gate(delta)
            # Spikes send you back to the chamber start (ghost keeps going).
            var prect: Rect2 = _player_rect(player_pos)
            for spr in spikes:
                var spike: Rect2 = spr
                var shrunk: Rect2 = Rect2(spike.position.x + 8,
                    spike.position.y + 8, spike.size.x - 16, spike.size.y - 8)
                if prect.intersects(shrunk):
                    _sfx("hurt", 0.9)
                    _burst(player_pos, Color(0.97, 0.45, 0.40), 18)
                    player_pos = start_pos
                    player_vel = Vector2.ZERO
                    msg = "Spiked! Back to the start - ghost still loops."
                    msg_t = 2.4
                    break
            # Exit door
            var door: Rect2 = Rect2(exit_pos.x - 34, exit_pos.y - 118, 68, 118)
            if phase != "over" and prect.intersects(door):
                _chamber_done()
            _update_hud()
    var kept_t: Array = []
    for tp in ghost_trail:
        var td: Dictionary = tp
        td["t"] = float(td["t"]) + delta
        if float(td["t"]) < 0.35:
            kept_t.append(td)
    ghost_trail = kept_t
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 620.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func handle_input(event: InputEvent) -> void:
    if is_press(event):
        var t: InputEventScreenTouch = event as InputEventScreenTouch
        touches[t.index] = t.position
        if _btn_jump().has_point(t.position):
            jump_queued = true
        elif _btn_action().has_point(t.position):
            if phase == "record":
                do_rewind()
            elif phase == "replay":
                do_record_again()
    elif is_release(event):
        var t2: InputEventScreenTouch = event as InputEventScreenTouch
        touches.erase(t2.index)
    elif event is InputEventScreenDrag:
        var d: InputEventScreenDrag = event as InputEventScreenDrag
        touches[d.index] = d.position

func smoke_exercise() -> Dictionary:
    # Deterministic: inject a recorded run that ends standing on the
    # switch, rewind for real, then step the ghost replay and confirm it
    # reaches the switch and raises the gate.
    _build_chamber(0)
    time_left = TIME_LIMIT
    var switch_stand: Vector2 = Vector2(
        switch_rect.position.x + switch_rect.size.x * 0.5,
        switch_rect.position.y + switch_rect.size.y - PLAYER_H * 0.5)
    recording = []
    for i in range(150):
        var f: float = float(i) / 149.0
        var p: Vector2 = start_pos.lerp(switch_stand, f)
        p.y -= sin(f * PI) * 70.0
        recording.append(p)
    phase = "record"
    do_rewind()
    var rewound: bool = phase == "replay"
    var gate_opened: bool = false
    var ghost_held: bool = false
    for step in range(700):
        step_ghost(SAMPLE_DT)
        update_switch_gate(SAMPLE_DT)
        if ghost_on_switch:
            ghost_held = true
        if gate_amount > 0.85:
            gate_opened = true
            break
    var ok: bool = rewound and ghost_held and gate_opened
    # Leave the player idle at the start; the ghost keeps looping safely.
    player_pos = start_pos
    player_vel = Vector2.ZERO
    return {"ok": ok, "rewound": rewound, "ghost_on_switch": ghost_held,
        "gate_amount": gate_amount, "samples": recording.size()}

func _draw_explorer(c: Vector2, ghost: bool) -> void:
    var body_col: Color = Color(0.45, 0.92, 0.98, 0.55) if ghost \
        else Color(0.72, 0.48, 0.26)
    var skin_col: Color = Color(0.75, 0.97, 1.0, 0.65) if ghost \
        else Color(0.95, 0.72, 0.52)
    var leg_swing: float = sin(run_phase) * 11.0 if not ghost else 8.0
    var hip: Vector2 = c + Vector2(0, 8)
    draw_line(hip, Vector2(c.x + leg_swing, c.y + 24),
        Color(0.30, 0.36, 0.52, 0.6) if ghost else Color(0.30, 0.36, 0.52),
        8.0)
    draw_line(hip, Vector2(c.x - leg_swing, c.y + 24),
        Color(0.24, 0.29, 0.44, 0.6) if ghost else Color(0.24, 0.29, 0.44),
        8.0)
    rr(Rect2(c.x - 14, c.y - 14, 28, 26), body_col, 8)
    if not ghost:
        rr(Rect2(c.x - 20, c.y - 10, 10, 20), Color(0.55, 0.34, 0.18), 4)
    var hand: Vector2 = c + Vector2(float(facing) * 16.0, 8)
    draw_line(c + Vector2(0, -8), hand, skin_col, 7.0)
    var head: Vector2 = c + Vector2(float(facing) * 2.0, -24)
    circ(head, 11.5, skin_col)
    # explorer hat
    rr(Rect2(head.x - 17, head.y - 12, 34, 7),
        Color(0.55, 0.92, 0.98, 0.7) if ghost else Color(0.62, 0.46, 0.24), 3)
    rr(Rect2(head.x - 10, head.y - 20, 20, 10),
        Color(0.55, 0.92, 0.98, 0.7) if ghost else Color(0.70, 0.53, 0.28), 4)
    if ghost:
        ring(c, 34.0 + sin(time * 5.0) * 3.0, Color(0.45, 0.92, 0.98, 0.5),
            3.0)
        txt("GHOST", c.x, c.y - 52, 20, Color(0.65, 0.97, 1.0), 140)

func _draw_button(rect: Rect2, label: String, active: bool,
        col: Color) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.4), 18)
    rr(rect, col.lightened(0.25) if active else col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.65), 18, 3)
    txt(label, rect.get_center().x, rect.get_center().y + 13, 34,
        Color.WHITE, rect.size.x - 8)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.15, 0.32), Color(0.32, 0.20, 0.30))
    # stone brick wall
    for row in range(9):
        var by: float = top_pad + 30.0 + float(row) * 58.0
        var offset: float = 60.0 if row % 2 == 0 else 0.0
        for col_i in range(11):
            var bx: float = float(col_i) * 124.0 + offset - 60.0
            rr(Rect2(bx + 3, by, 118, 52), Color(0.42, 0.34, 0.48, 0.55), 6)
    # carved glyphs
    for i in range(8):
        var gx: float = 110.0 + float(i) * 152.0
        var gy: float = top_pad + 120.0 + sin(float(i) * 2.1) * 26.0
        ring(Vector2(gx, gy), 17.0, Color(0.99, 0.80, 0.38, 0.45), 3.5)
        star(Vector2(gx, gy), 9.0, Color(0.99, 0.80, 0.38, 0.5),
            float(i) * 0.7)
    # pillars
    for px in [36.0, W - 92.0]:
        var pillar_x: float = float(px)
        rr(Rect2(pillar_x, top_pad + 44, 56, FLOOR_Y - top_pad - 44),
            Color(0.48, 0.38, 0.54), 8)
        rr(Rect2(pillar_x - 8, top_pad + 44, 72, 30),
            Color(0.60, 0.48, 0.64), 6)
        rr(Rect2(pillar_x - 8, FLOOR_Y - 34, 72, 34),
            Color(0.60, 0.48, 0.64), 6)
    # torches with flickering flames
    for tx in [150.0, 640.0, 1130.0]:
        var torch_x: float = float(tx)
        var ty: float = 300.0
        draw_line(Vector2(torch_x, ty + 44), Vector2(torch_x, ty),
            Color(0.42, 0.28, 0.16), 8.0)
        var flick: float = sin(time * 11.0 + torch_x) * 4.0
        circ(Vector2(torch_x, ty - 14), 34.0, Color(0.99, 0.62, 0.25, 0.20))
        var flame: PackedVector2Array = PackedVector2Array([
            Vector2(torch_x - 11, ty), Vector2(torch_x + flick, ty - 38),
            Vector2(torch_x + 11, ty)])
        draw_colored_polygon(flame, Color(0.99, 0.62, 0.22))
        var inner: PackedVector2Array = PackedVector2Array([
            Vector2(torch_x - 6, ty), Vector2(torch_x + flick * 0.6, ty - 24),
            Vector2(torch_x + 6, ty)])
        draw_colored_polygon(inner, Color(1.0, 0.88, 0.45))
    # hourglass showing the phase, top-left
    var hg: Vector2 = Vector2(150, top_pad + 58)
    circ(hg, 44.0, Color(0.12, 0.10, 0.24, 0.85))
    ring(hg, 44.0, Color(0.99, 0.80, 0.38), 4.0)
    var top_tri: PackedVector2Array = PackedVector2Array([
        hg + Vector2(-18, -26), hg + Vector2(18, -26), hg + Vector2(0, 0)])
    var bot_tri: PackedVector2Array = PackedVector2Array([
        hg + Vector2(-18, 26), hg + Vector2(18, 26), hg + Vector2(0, 0)])
    var sand_col: Color = Color(0.97, 0.45, 0.42) if phase == "record" \
        else Color(0.45, 0.92, 0.98)
    draw_colored_polygon(top_tri, Color(sand_col.r, sand_col.g, sand_col.b,
        0.85))
    draw_colored_polygon(bot_tri, Color(sand_col.r, sand_col.g, sand_col.b,
        0.45))
    txt("REC" if phase == "record" else "GHOST", hg.x, hg.y + 66, 22,
        sand_col, 140)
    # platforms
    for pr in platforms:
        var plat: Rect2 = pr
        rr(Rect2(plat.position.x, plat.position.y + 5, plat.size.x,
            plat.size.y), Color(0, 0, 0, 0.35), 6)
        rr(plat, Color(0.55, 0.44, 0.60), 6)
        rr(Rect2(plat.position.x, plat.position.y, plat.size.x, 9),
            Color(0.78, 0.66, 0.80), 4)
        var seam: float = plat.position.x + 62.0
        while seam < plat.position.x + plat.size.x - 10.0:
            draw_line(Vector2(seam, plat.position.y + 12),
                Vector2(seam, plat.position.y + plat.size.y - 4),
                Color(0.36, 0.28, 0.42, 0.8), 3.0)
            seam += 62.0
    # spikes
    for spr in spikes:
        var spike: Rect2 = spr
        rr(Rect2(spike.position.x, FLOOR_Y - 8, spike.size.x, 8),
            Color(0.55, 0.20, 0.18), 3)
        var sx: float = spike.position.x + 4.0
        while sx < spike.position.x + spike.size.x - 8.0:
            var tri: PackedVector2Array = PackedVector2Array([
                Vector2(sx, FLOOR_Y), Vector2(sx + 11, FLOOR_Y - 30),
                Vector2(sx + 22, FLOOR_Y)])
            draw_colored_polygon(tri, Color(0.88, 0.90, 0.95))
            sx += 24.0
    # pressure switch
    var sw_col: Color = Color(0.45, 0.98, 0.60) if switch_held \
        else Color(0.99, 0.72, 0.28)
    var press_sink: float = 6.0 if switch_held else 0.0
    rr(Rect2(switch_rect.position.x - 8, switch_rect.position.y + 12,
        switch_rect.size.x + 16, 10), Color(0.30, 0.24, 0.38), 4)
    rr(Rect2(switch_rect.position.x, switch_rect.position.y + press_sink,
        switch_rect.size.x, 14), sw_col, 6)
    circ(Vector2(switch_rect.get_center().x,
        switch_rect.position.y + press_sink - 6.0),
        30.0 + sin(time * 4.0) * 5.0,
        Color(sw_col.r, sw_col.g, sw_col.b, 0.20))
    txt("SWITCH", switch_rect.get_center().x, switch_rect.position.y - 34,
        24, sw_col, 180)
    # gate bars
    var gate: Rect2 = _gate_rect()
    rr(gate, Color(0.24, 0.22, 0.34, 0.92), 4)
    for bi in range(4):
        var bx2: float = gate.position.x + 6.0 + float(bi) * 9.0
        draw_line(Vector2(bx2, gate.position.y + 4),
            Vector2(bx2, gate.position.y + gate.size.y - 4),
            Color(0.78, 0.80, 0.88), 5.0)
    for bj in range(3):
        var by2: float = gate.position.y + 22.0 + float(bj) * 44.0
        draw_line(Vector2(gate.position.x + 2, by2),
            Vector2(gate.position.x + gate.size.x - 2, by2),
            Color(0.60, 0.62, 0.72), 6.0)
    txt("GATE", gate_x + 19, 238, 24,
        Color(0.45, 0.98, 0.60) if gate_amount > 0.85 \
        else Color(0.95, 0.80, 0.55), 140)
    # exit door
    var door: Rect2 = Rect2(exit_pos.x - 38, exit_pos.y - 128, 76, 128)
    rr(door, Color(0.18, 0.44, 0.34), 34)
    rr_outline(door, Color(0.50, 0.98, 0.68), 34, 5)
    rr(Rect2(door.position.x + 12, door.position.y + 16, 52, 112),
        Color(0.70, 0.99, 0.78, 0.50), 24)
    txt("EXIT", exit_pos.x, exit_pos.y - 142, 30, Color(0.60, 1.0, 0.72),
        160)
    star(Vector2(exit_pos.x, exit_pos.y - 70),
        17.0 + sin(time * 4.0) * 3.0, Color(0.99, 0.90, 0.45), time * 1.5)
    # ghost trail and ghost
    for tp in ghost_trail:
        var td: Dictionary = tp
        var tpos: Vector2 = td["pos"]
        var ta: float = 1.0 - float(td["t"]) / 0.35
        circ(tpos, 16.0 * ta, Color(0.45, 0.92, 0.98, 0.22 * ta))
    if phase == "replay":
        _draw_explorer(ghost_pos, true)
    if phase != "over":
        _draw_explorer(player_pos, false)
    # recording bar / replay loop bar
    var bar: Rect2 = Rect2(W * 0.5 - 230.0, top_pad + 84.0, 460.0, 22.0)
    rr(bar, Color(0, 0, 0, 0.45), 11)
    var frac: float = 0.0
    var bar_col: Color = Color(0.97, 0.45, 0.42)
    if phase == "record":
        frac = clampf(float(recording.size()) * SAMPLE_DT / REC_MAX, 0.0, 1.0)
    elif phase == "replay" and recording.size() > 0:
        frac = float(ghost_idx) / float(recording.size())
        bar_col = Color(0.45, 0.92, 0.98)
    if frac > 0.0:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, 22.0),
            bar_col, 11)
    rr_outline(bar, Color(1, 1, 1, 0.55), 11, 2)
    var bar_label: String = "RECORDING %.1fs / %.0fs" % [
        float(recording.size()) * SAMPLE_DT, REC_MAX] \
        if phase == "record" else "GHOST LOOP"
    txt(bar_label, W * 0.5, top_pad + 100.0, 20, Color(0.10, 0.10, 0.18),
        440)
    # timer warning
    if time_left < 30.0 and phase != "over":
        txt("TIME %d!" % int(ceil(time_left)), W - 170.0, top_pad + 52.0, 34,
            Color(0.97, 0.45, 0.42), 240)
    # action button (REWIND / RECORD AGAIN)
    var action_label: String = "REWIND" if phase == "record" \
        else "RECORD AGAIN"
    var action_col: Color = Color(0.62, 0.30, 0.78) if phase == "record" \
        else Color(0.24, 0.52, 0.78)
    if phase == "record" or phase == "replay":
        _draw_button(_btn_action(), action_label, false, action_col)
    # movement buttons
    _draw_button(_btn_left(), "<", _touch_in(_btn_left()),
        Color(0.30, 0.34, 0.58))
    _draw_button(_btn_right(), ">", _touch_in(_btn_right()),
        Color(0.30, 0.34, 0.58))
    _draw_button(_btn_jump(), "JUMP", _touch_in(_btn_jump()),
        Color(0.78, 0.48, 0.20))
    if phase == "clear":
        rr(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.14, 0.10, 0.30, 0.97), 20)
        rr_outline(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.99, 0.80, 0.38), 20, 4)
        txt("CHAMBER CLEARED!", W * 0.5, H * 0.34 + 58, 48,
            Color(0.99, 0.88, 0.50), 600)
        txt("Your ghost bows and fades", W * 0.5, H * 0.34 + 98, 28,
            Color.WHITE, 600)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(320, H - 52, W - 640, 40)
    rr(pill, Color(0.12, 0.09, 0.26, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Ghost holds the switch - you take the gate."
    txt(line, W * 0.5, H - 25, 22, Color.WHITE, W - 680.0)
