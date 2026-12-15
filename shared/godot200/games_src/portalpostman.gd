extends "res://scripts/game_base.gd"
## Portal Postman — landscape 1280x720. Walls block every street, but
## four glowing portal pads dot each level: tap one pad, tap another,
## and the pair links. Step into a linked portal to pop out of its
## partner. Fetch the parcel, deliver it to the mailbox in both
## levels before time runs out. Three hearts for spikes and falls.

const LEVELS: int = 2
const START_HEARTS: int = 3
const PLAYER_W: float = 34.0
const PLAYER_H: float = 48.0
const MOVE_SPEED: float = 305.0
const JUMP_VEL: float = 805.0
const GRAV: float = 2150.0
const MAX_FALL: float = 1050.0
const FLOOR_Y: float = 560.0
const TIME_LIMIT: float = 300.0
const PAD_COLORS: Array = [Color(0.45, 0.92, 0.98), Color(0.98, 0.55, 0.85),
    Color(0.99, 0.80, 0.38), Color(0.55, 0.98, 0.62)]

var level_i: int = 0
var hearts: int = START_HEARTS
var phase: String = "play"  # play | clear | over
var state_t: float = 0.0
var time_left: float = TIME_LIMIT
var player_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var player_vel: Vector2 = Vector2.ZERO
var start_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var facing: int = 1
var grounded: bool = true
var jump_queued: bool = false
var run_phase: float = 0.0
var invuln_t: float = 0.0
var solids: Array = []      # Rect2 floors, walls, ledges
var spikes: Array = []      # Rect2 hazards
var pads: Array = []        # {pos, normal}
var selected_pad: int = -1
var linked_a: int = -1
var linked_b: int = -1
var portal_cd: float = 0.0
var portal_armed: bool = true
var teleports: int = 0
var has_parcel: bool = true
var parcel_pos: Vector2 = Vector2(230, 270)
var mailbox_pos: Vector2 = Vector2(1180, FLOOR_Y)
var touches: Dictionary = {}
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Portal Postman",
        "tagline": "Link the pads, deliver the parcel!",
        "howto": ["TAP a glowing portal pad, then TAP another to link.",
            "Step into a linked portal to pop out of its partner.",
            "Hold LEFT / RIGHT to move, tap JUMP to jump.",
            "Deliver the parcel to the mailbox in both levels!"],
        "bg": Color(0.14, 0.20, 0.38), "accent": Color(0.45, 0.92, 0.98),
        "accent2": Color(0.98, 0.55, 0.85)}

func start_game() -> void:
    hearts = START_HEARTS
    time_left = TIME_LIMIT
    particles = []
    touches = {}
    msg = "Level 1: tap two portal pads to link them, then step in!"
    msg_t = 3.8
    _build_level(0)
    _update_hud()

func _add_pad(p: Vector2, normal: Vector2) -> void:
    pads.append({"pos": p, "normal": normal})

func _build_level(i: int) -> void:
    level_i = i
    phase = "play"
    state_t = 0.0
    solids = []
    spikes = []
    pads = []
    selected_pad = -1
    linked_a = -1
    linked_b = -1
    portal_cd = 0.0
    portal_armed = true
    teleports = 0
    invuln_t = 0.0
    if i == 0:
        start_pos = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
        solids.append(Rect2(0, FLOOR_Y, W, 42))
        solids.append(Rect2(620, 300, 38, 260))
        solids.append(Rect2(60, 330, 200, 28))
        solids.append(Rect2(1020, 330, 220, 28))
        _add_pad(Vector2(220, 532), Vector2(0, -1))
        _add_pad(Vector2(1060, 532), Vector2(0, -1))
        _add_pad(Vector2(160, 302), Vector2(0, -1))
        _add_pad(Vector2(1120, 302), Vector2(0, -1))
        has_parcel = true
        parcel_pos = Vector2(-200, -200)
        mailbox_pos = Vector2(1186, 330)
    else:
        start_pos = Vector2(110, FLOOR_Y - PLAYER_H * 0.5)
        solids.append(Rect2(0, FLOOR_Y, W, 42))
        solids.append(Rect2(430, 280, 38, 280))
        solids.append(Rect2(850, 280, 38, 280))
        solids.append(Rect2(60, 300, 220, 28))
        solids.append(Rect2(560, 340, 200, 28))
        spikes.append(Rect2(592, FLOOR_Y - 24, 112, 24))
        _add_pad(Vector2(180, 532), Vector2(0, -1))
        _add_pad(Vector2(660, 312), Vector2(0, -1))
        _add_pad(Vector2(1080, 532), Vector2(0, -1))
        _add_pad(Vector2(150, 272), Vector2(0, -1))
        has_parcel = false
        parcel_pos = Vector2(232, 272)
        mailbox_pos = Vector2(1186, FLOOR_Y)
    player_pos = start_pos
    player_vel = Vector2.ZERO
    facing = 1
    grounded = true
    jump_queued = false

func _update_hud() -> void:
    if ctx == null:
        return
    var parcel_text: String = "PARCEL YES" if has_parcel else "GET PARCEL"
    ctx.set_hud("LEVEL %d/%d   %s   HEARTS %d" % [level_i + 1, LEVELS,
        parcel_text, hearts])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _add(n: int) -> void:
    if ctx != null:
        ctx.add_score(n)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p,
            "vel": Vector2(rng.randf_range(-260, 260), rng.randf_range(-300, 60)),
            "t": 0.0, "col": col})

func _player_rect(p: Vector2) -> Rect2:
    return Rect2(p.x - PLAYER_W * 0.5, p.y - PLAYER_H * 0.5,
        PLAYER_W, PLAYER_H)

func link_pads(a: int, b: int) -> void:
    if a == b or a < 0 or b < 0 or a >= pads.size() or b >= pads.size():
        return
    linked_a = a
    linked_b = b
    selected_pad = -1
    portal_armed = true
    _sfx("power", 1.1)
    var pa: Dictionary = pads[a]
    var pb: Dictionary = pads[b]
    var pos_a: Vector2 = pa["pos"]
    var pos_b: Vector2 = pb["pos"]
    _burst(pos_a, Color(0.65, 0.95, 1.0), 16)
    _burst(pos_b, Color(0.98, 0.65, 0.90), 16)
    msg = "Portals linked! Step into either glowing pad."
    msg_t = 2.4

func _clear_link() -> void:
    linked_a = -1
    linked_b = -1
    selected_pad = -1
    _sfx("ui", 0.9)
    msg = "Link cleared. Tap two pads to link a new pair."
    msg_t = 2.2

func _tap_pad(idx: int) -> void:
    if idx == linked_a or idx == linked_b:
        _clear_link()
        return
    if selected_pad == -1:
        selected_pad = idx
        _sfx("tap", 1.15)
        msg = "Pad chosen - now tap a second pad to link."
        msg_t = 2.2
    elif selected_pad == idx:
        selected_pad = -1
        _sfx("ui", 0.9)
        msg = "Pad unchosen."
        msg_t = 1.4
    else:
        link_pads(selected_pad, idx)

func step_portals(delta: float) -> void:
    if portal_cd > 0.0:
        portal_cd -= delta
    if linked_a < 0 or linked_b < 0:
        return
    var pa: Dictionary = pads[linked_a]
    var pb: Dictionary = pads[linked_b]
    var pos_a: Vector2 = pa["pos"]
    var pos_b: Vector2 = pb["pos"]
    var dist_a: float = player_pos.distance_to(pos_a)
    var dist_b: float = player_pos.distance_to(pos_b)
    if not portal_armed:
        # Must step clear of both pads before the pair can fire again.
        if dist_a > 84.0 and dist_b > 84.0:
            portal_armed = true
        return
    if portal_cd > 0.0:
        return
    var dest: Dictionary = {}
    var from_pos: Vector2 = Vector2.ZERO
    if dist_a < 50.0:
        dest = pb
        from_pos = pos_a
    elif dist_b < 50.0:
        dest = pa
        from_pos = pos_b
    else:
        return
    var dest_pos: Vector2 = dest["pos"]
    var dest_normal: Vector2 = dest["normal"]
    _burst(from_pos, Color(0.65, 0.95, 1.0), 22)
    player_pos = dest_pos + dest_normal * 34.0
    player_vel = Vector2(player_vel.x, 0.0)
    portal_cd = 0.9
    portal_armed = false
    teleports += 1
    if teleports <= 8:
        _add(25)
    _sfx("power", 1.3)
    _burst(player_pos, Color(0.98, 0.65, 0.90), 22)
    msg = "Whoosh! Portal delivery service."
    msg_t = 1.4

func step_player(delta: float, move_dir: int, want_jump: bool) -> void:
    if want_jump and grounded:
        player_vel.y = -JUMP_VEL
        grounded = false
        _sfx("jump", 1.0)
        _burst(player_pos + Vector2(0, PLAYER_H * 0.5),
            Color(0.85, 0.82, 0.75), 6)
    player_vel.x = float(move_dir) * MOVE_SPEED
    if move_dir != 0:
        facing = move_dir
        run_phase += delta * 11.0
    player_vel.y = minf(player_vel.y + GRAV * delta, MAX_FALL)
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
    player_pos.x = clampf(player_pos.x, 28.0, W - 28.0)

func _hurt(reason: String) -> void:
    if invuln_t > 0.0 or phase != "play":
        return
    hearts -= 1
    _sfx("hurt", 0.85)
    _burst(player_pos, Color(0.97, 0.45, 0.40), 22)
    if hearts <= 0:
        phase = "over"
        msg = reason
        msg_t = 3.0
        _update_hud()
        if ctx != null:
            ctx.end_game(false, "ROUTE CANCELLED - LEVEL %d" % (level_i + 1))
        return
    msg = "%s %d %s left. Back to the street start." % [reason, hearts,
        "heart" if hearts == 1 else "hearts"]
    msg_t = 2.8
    invuln_t = 1.6
    player_pos = start_pos
    player_vel = Vector2.ZERO
    _update_hud()

func _level_done() -> void:
    _add(600 + level_i * 200)
    _burst(mailbox_pos + Vector2(0, -70), Color(0.99, 0.85, 0.40), 44)
    if level_i + 1 >= LEVELS:
        phase = "over"
        _add(hearts * 150 + int(time_left))
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "ALL PARCELS DELIVERED - PORTAL PRO!")
        return
    phase = "clear"
    state_t = 1.8
    _sfx("win", 1.05)
    msg = "Delivered! Level 2: fetch the parcel from the high ledge."
    msg_t = 3.0
    _update_hud()

func _btn_left() -> Rect2:
    return Rect2(28, H - 118, 116, 92)

func _btn_right() -> Rect2:
    return Rect2(160, H - 118, 116, 92)

func _btn_jump() -> Rect2:
    return Rect2(W - 156, H - 118, 128, 92)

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
    if invuln_t > 0.0:
        invuln_t -= delta
    if phase == "clear":
        state_t -= delta
        if state_t <= 0.0:
            _build_level(level_i + 1)
            msg = "Level 2: parcel is up high, mailbox far right!"
            msg_t = 3.4
            _update_hud()
    elif phase == "play":
        time_left -= delta
        if time_left <= 0.0:
            time_left = 0.0
            phase = "over"
            _update_hud()
            if ctx != null:
                ctx.end_game(false, "OUT OF TIME ON THE ROUTE")
        else:
            var want_jump: bool = jump_queued \
                or Input.is_physical_key_pressed(KEY_SPACE) \
                or Input.is_physical_key_pressed(KEY_UP)
            jump_queued = false
            step_player(delta, _move_dir(), want_jump)
            step_portals(delta)
            var prect: Rect2 = _player_rect(player_pos)
            for spr in spikes:
                var spike: Rect2 = spr
                var shrunk: Rect2 = Rect2(spike.position.x + 8,
                    spike.position.y + 8, spike.size.x - 16, spike.size.y - 8)
                if prect.intersects(shrunk):
                    _hurt("Spiked on the route!")
                    break
            if phase == "play" and player_pos.y > H - 40.0:
                _hurt("Down a drain!")
            if phase == "play" and not has_parcel \
                    and player_pos.distance_to(parcel_pos) < 56.0:
                has_parcel = true
                _add(200)
                _sfx("coin", 1.15)
                _burst(parcel_pos, Color(0.99, 0.80, 0.42), 18)
                msg = "Parcel collected! Now reach the mailbox."
                msg_t = 2.6
                _update_hud()
            var mail_rect: Rect2 = Rect2(mailbox_pos.x - 34,
                mailbox_pos.y - 104, 68, 104)
            if phase == "play" and has_parcel and prect.intersects(mail_rect):
                _level_done()
            elif phase == "play" and not has_parcel \
                    and prect.intersects(mail_rect) and msg_t <= 0.0:
                msg = "The mailbox needs the parcel first!"
                msg_t = 2.0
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
            return
        if _btn_left().has_point(t.position) \
                or _btn_right().has_point(t.position):
            return
        # Nearest pad within a generous tap radius wins.
        var best_idx: int = -1
        var best_dist: float = 86.0
        for i in range(pads.size()):
            var pd: Dictionary = pads[i]
            var ppos: Vector2 = pd["pos"]
            var d: float = t.position.distance_to(ppos)
            if d < best_dist:
                best_dist = d
                best_idx = i
        if best_idx >= 0 and phase == "play":
            _tap_pad(best_idx)
    elif is_release(event):
        var t2: InputEventScreenTouch = event as InputEventScreenTouch
        touches.erase(t2.index)
    elif event is InputEventScreenDrag:
        var d2: InputEventScreenDrag = event as InputEventScreenDrag
        touches[d2.index] = d2.position

func smoke_exercise() -> Dictionary:
    # Deterministic: link pads 0 and 1 through the real link function,
    # stand the postman on pad 0, step the portal logic and confirm he
    # pops out beside pad 1.
    _build_level(0)
    time_left = TIME_LIMIT
    link_pads(0, 1)
    var pa: Dictionary = pads[0]
    var pb: Dictionary = pads[1]
    var pos_a: Vector2 = pa["pos"]
    var pos_b: Vector2 = pb["pos"]
    player_pos = pos_a
    player_vel = Vector2.ZERO
    portal_cd = 0.0
    portal_armed = true
    step_portals(1.0 / 60.0)
    var near_partner: bool = player_pos.distance_to(pos_b) < 90.0
    var left_origin: bool = player_pos.distance_to(pos_a) > 300.0
    var ok: bool = linked_a == 0 and linked_b == 1 and near_partner \
        and left_origin
    var end_pos: Vector2 = player_pos
    # Leave the postman safe at the start for the following second.
    player_pos = start_pos
    player_vel = Vector2.ZERO
    portal_cd = 0.0
    portal_armed = false
    return {"ok": ok, "near_partner": near_partner,
        "end_x": end_pos.x, "end_y": end_pos.y}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_parcel(c: Vector2, s: float) -> void:
    rr(Rect2(c.x - s, c.y - s * 0.78, s * 2.0, s * 1.56),
        Color(0.78, 0.58, 0.34), 5)
    rr_outline(Rect2(c.x - s, c.y - s * 0.78, s * 2.0, s * 1.56),
        Color(0.52, 0.36, 0.18), 5, 3)
    draw_line(c + Vector2(-s, 0), c + Vector2(s, 0),
        Color(0.52, 0.36, 0.18), 4.0)
    draw_line(c + Vector2(0, -s * 0.78), c + Vector2(0, s * 0.78),
        Color(0.52, 0.36, 0.18), 4.0)
    rr(Rect2(c.x + s * 0.18, c.y - s * 0.62, s * 0.58, s * 0.44),
        Color(0.96, 0.94, 0.88), 3)

func _draw_postman() -> void:
    if invuln_t > 0.0 and int(time * 10.0) % 2 == 0 and phase == "play":
        return
    var c: Vector2 = player_pos
    var leg_swing: float = sin(run_phase) * 11.0 if grounded else 6.0
    var hip: Vector2 = c + Vector2(0, 8)
    draw_line(hip, Vector2(c.x + leg_swing, c.y + 24),
        Color(0.18, 0.24, 0.48), 8.0)
    draw_line(hip, Vector2(c.x - leg_swing, c.y + 24),
        Color(0.14, 0.19, 0.40), 8.0)
    circ(Vector2(c.x + leg_swing + 3, c.y + 25), 5.5, Color(0.16, 0.12, 0.10))
    circ(Vector2(c.x - leg_swing + 3, c.y + 25), 5.5, Color(0.16, 0.12, 0.10))
    rr(Rect2(c.x - 14, c.y - 14, 28, 26), Color(0.22, 0.42, 0.86), 8)
    rr(Rect2(c.x - 14, c.y + 4, 28, 5), Color(0.99, 0.80, 0.38), 2)
    # satchel strap
    draw_line(c + Vector2(-12, -12), c + Vector2(12, 10),
        Color(0.55, 0.36, 0.18), 5.0)
    var hand: Vector2 = c + Vector2(float(facing) * 18.0, 4)
    draw_line(c + Vector2(0, -8), hand, Color(0.95, 0.72, 0.52), 7.0)
    if has_parcel:
        _draw_parcel(hand + Vector2(float(facing) * 12.0, -4), 17.0)
    var head: Vector2 = c + Vector2(float(facing) * 2.0, -24)
    circ(head, 11.5, Color(0.95, 0.72, 0.52))
    # post cap
    rr(Rect2(head.x - 12, head.y - 15, 24, 10), Color(0.20, 0.36, 0.80), 4)
    rr(Rect2(head.x + float(facing) * 8.0 - 8, head.y - 7, 18, 5),
        Color(0.16, 0.28, 0.64), 2)
    circ(head + Vector2(float(facing) * 6.0, 1), 2.4, Color(0.12, 0.10, 0.14))

func _draw_button(rect: Rect2, label: String, active: bool,
        col: Color) -> void:
    rr(Rect2(rect.position.x, rect.position.y + 5, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.4), 18)
    rr(rect, col.lightened(0.25) if active else col, 18)
    rr_outline(rect, Color(1, 1, 1, 0.65), 18, 3)
    txt(label, rect.get_center().x, rect.get_center().y + 13, 34,
        Color.WHITE, rect.size.x - 8)

func _draw_pad(idx: int) -> void:
    var pd: Dictionary = pads[idx]
    var p: Vector2 = pd["pos"]
    var col: Color = PAD_COLORS[idx % PAD_COLORS.size()]
    var is_linked: bool = idx == linked_a or idx == linked_b
    var is_selected: bool = idx == selected_pad
    var pulse: float = 1.0 + sin(time * 4.2 + float(idx) * 1.6) * 0.07
    if is_linked or is_selected:
        circ(p, 58.0 * pulse, Color(col.r, col.g, col.b, 0.22))
    circ(p, 40.0 * pulse, Color(0.10, 0.12, 0.30, 0.92))
    # swirling portal arcs
    for k in range(3):
        var start_ang: float = time * (2.6 if is_linked else 1.2) \
            + float(k) * TAU / 3.0 + float(idx)
        draw_arc(p, 30.0 - float(k) * 8.0, start_ang, start_ang + 3.6, 32,
            Color(col.r, col.g, col.b, 0.95 - float(k) * 0.22), 6.0, true)
    ring(p, 42.0 * pulse, col, 4.5 if is_linked or is_selected else 3.0)
    circ(p, 6.0, Color(1, 1, 1, 0.95))
    txt(str(idx + 1), p.x, p.y - 54, 26, col, 70)
    if is_selected:
        txt("TAP ANOTHER", p.x, p.y + 72, 22, Color.WHITE, 220)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.24, 0.36, 0.62), Color(0.55, 0.48, 0.62))
    # sun and clouds
    circ(Vector2(150, top_pad + 58), 36.0, Color(0.99, 0.86, 0.45))
    circ(Vector2(150, top_pad + 58), 54.0, Color(0.99, 0.86, 0.45, 0.22))
    for i in range(5):
        var cx: float = fmod(float(i) * 320.0 + time * 14.0, W + 260.0) - 130.0
        var cy: float = top_pad + 52.0 + fmod(float(i) * 53.0, 90.0)
        circ(Vector2(cx, cy), 30.0, Color(1, 1, 1, 0.80))
        circ(Vector2(cx + 34, cy + 6), 24.0, Color(1, 1, 1, 0.80))
        circ(Vector2(cx - 34, cy + 8), 22.0, Color(1, 1, 1, 0.80))
    # houses along the street
    var house_cols: Array = [Color(0.92, 0.62, 0.48), Color(0.62, 0.78, 0.92),
        Color(0.95, 0.82, 0.55), Color(0.70, 0.88, 0.66),
        Color(0.88, 0.66, 0.86), Color(0.92, 0.74, 0.58)]
    for hi in range(6):
        var hx: float = float(hi) * 218.0 - 16.0
        var hh: float = 210.0 + fmod(float(hi) * 61.0, 80.0)
        var hcol: Color = house_cols[hi % house_cols.size()]
        rr(Rect2(hx, FLOOR_Y - hh, 190, hh), hcol, 6)
        var roof: PackedVector2Array = PackedVector2Array([
            Vector2(hx - 10, FLOOR_Y - hh), Vector2(hx + 95, FLOOR_Y - hh - 58),
            Vector2(hx + 200, FLOOR_Y - hh)])
        draw_colored_polygon(roof, Color(0.48, 0.28, 0.30))
        for wy in range(2):
            for wx in range(2):
                rr(Rect2(hx + 28 + float(wx) * 88,
                    FLOOR_Y - hh + 34 + float(wy) * 78, 42, 52),
                    Color(0.75, 0.90, 0.98), 5)
                rr_outline(Rect2(hx + 28 + float(wx) * 88,
                    FLOOR_Y - hh + 34 + float(wy) * 78, 42, 52),
                    Color(0.36, 0.30, 0.36), 5, 3)
        rr(Rect2(hx + 74, FLOOR_Y - 84, 44, 84), Color(0.46, 0.30, 0.20), 6)
        circ(Vector2(hx + 108, FLOOR_Y - 42), 4.5, Color(0.99, 0.85, 0.45))
    # road below the pavement
    rr(Rect2(0, FLOOR_Y + 42, W, H - FLOOR_Y - 42), Color(0.24, 0.24, 0.32), 0)
    for i2 in range(9):
        rr(Rect2(40.0 + float(i2) * 150.0, FLOOR_Y + 92, 78, 10),
            Color(0.95, 0.90, 0.70, 0.8), 5)
    # street lamps
    for lx in [330.0, 700.0, 1010.0]:
        var lamp_x: float = float(lx)
        draw_line(Vector2(lamp_x, FLOOR_Y), Vector2(lamp_x, FLOOR_Y - 150),
            Color(0.22, 0.24, 0.34), 7.0)
        circ(Vector2(lamp_x, FLOOR_Y - 162), 15.0, Color(1.0, 0.90, 0.58))
        circ(Vector2(lamp_x, FLOOR_Y - 162), 30.0,
            Color(1.0, 0.88, 0.50, 0.20))
    # solids: pavement, walls, ledges
    for sr in solids:
        var solid: Rect2 = sr
        var is_wall: bool = solid.size.y > 100.0 and solid.size.x < 60.0
        rr(Rect2(solid.position.x, solid.position.y + 5, solid.size.x,
            solid.size.y), Color(0, 0, 0, 0.32), 6)
        if is_wall:
            rr(solid, Color(0.72, 0.42, 0.38), 5)
            var by: float = solid.position.y + 26.0
            while by < solid.position.y + solid.size.y - 8.0:
                draw_line(Vector2(solid.position.x + 3, by),
                    Vector2(solid.position.x + solid.size.x - 3, by),
                    Color(0.50, 0.28, 0.26, 0.85), 3.5)
                by += 26.0
            rr(Rect2(solid.position.x - 5, solid.position.y - 12,
                solid.size.x + 10, 16), Color(0.56, 0.34, 0.32), 5)
            txt("WALL", solid.get_center().x, solid.position.y - 24, 22,
                Color(1.0, 0.85, 0.70), 140)
        else:
            rr(solid, Color(0.58, 0.58, 0.66), 6)
            rr(Rect2(solid.position.x, solid.position.y, solid.size.x, 9),
                Color(0.80, 0.80, 0.86), 4)
            var seam: float = solid.position.x + 84.0
            while seam < solid.position.x + solid.size.x - 10.0:
                draw_line(Vector2(seam, solid.position.y + 12),
                    Vector2(seam, solid.position.y + solid.size.y - 4),
                    Color(0.40, 0.40, 0.48, 0.8), 3.0)
                seam += 84.0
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
    # link beam between the paired pads
    if linked_a >= 0 and linked_b >= 0:
        var pa: Dictionary = pads[linked_a]
        var pb: Dictionary = pads[linked_b]
        var pos_a: Vector2 = pa["pos"]
        var pos_b: Vector2 = pb["pos"]
        for k in range(14):
            var f0: float = fmod(float(k) / 14.0 + time * 0.55, 1.0)
            var f1: float = f0 + 0.035
            if f1 <= 1.0:
                draw_line(pos_a.lerp(pos_b, f0), pos_a.lerp(pos_b, f1),
                    Color(0.75, 0.96, 1.0, 0.85), 5.0)
    for pi in range(pads.size()):
        _draw_pad(pi)
    # waiting parcel
    if not has_parcel and phase != "over":
        var bob: float = sin(time * 3.4) * 5.0
        circ(parcel_pos + Vector2(0, bob), 42.0,
            Color(0.99, 0.80, 0.42, 0.22))
        _draw_parcel(parcel_pos + Vector2(0, bob), 24.0)
        txt("PARCEL", parcel_pos.x, parcel_pos.y - 52, 24,
            Color(1.0, 0.88, 0.55), 180)
    # mailbox
    var mb: Vector2 = mailbox_pos
    rr(Rect2(mb.x - 7, mb.y - 52, 14, 52), Color(0.36, 0.30, 0.34), 4)
    rr(Rect2(mb.x - 36, mb.y - 108, 72, 62), Color(0.86, 0.26, 0.28), 16)
    rr_outline(Rect2(mb.x - 36, mb.y - 108, 72, 62),
        Color(0.55, 0.14, 0.16), 16, 4)
    rr(Rect2(mb.x - 24, mb.y - 92, 48, 10), Color(0.30, 0.12, 0.14), 5)
    txt("POST", mb.x, mb.y - 58, 24, Color.WHITE, 120)
    var flag_up: bool = has_parcel
    draw_line(Vector2(mb.x + 36, mb.y - 96),
        Vector2(mb.x + 36, mb.y - 128 if flag_up else mb.y - 104),
        Color(0.99, 0.80, 0.38), 5.0)
    if flag_up:
        var flag: PackedVector2Array = PackedVector2Array([
            Vector2(mb.x + 36, mb.y - 128), Vector2(mb.x + 62, mb.y - 120),
            Vector2(mb.x + 36, mb.y - 110)])
        draw_colored_polygon(flag, Color(0.99, 0.80, 0.38))
    txt("MAILBOX", mb.x, mb.y - 142, 24, Color(1.0, 0.82, 0.62), 200)
    if phase != "over":
        _draw_postman()
    # hearts and timer
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 46.0, top_pad + 30.0), 26.0,
            Color(0.97, 0.42, 0.46))
    if time_left < 45.0 and phase != "over":
        txt("TIME %d!" % int(ceil(time_left)), W - 170.0, top_pad + 52.0, 34,
            Color(0.97, 0.45, 0.42), 240)
    if linked_a >= 0:
        txt("LINKED %d-%d" % [linked_a + 1, linked_b + 1], W * 0.5,
            top_pad + 40.0, 28, Color(0.75, 0.97, 1.0), 340)
    else:
        txt("TAP TWO PADS TO LINK", W * 0.5, top_pad + 40.0, 28,
            Color(1.0, 0.92, 0.70), 460)
    _draw_button(_btn_left(), "<", _touch_in(_btn_left()),
        Color(0.26, 0.38, 0.66))
    _draw_button(_btn_right(), ">", _touch_in(_btn_right()),
        Color(0.26, 0.38, 0.66))
    _draw_button(_btn_jump(), "JUMP", _touch_in(_btn_jump()),
        Color(0.78, 0.48, 0.20))
    if phase == "clear":
        rr(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.12, 0.18, 0.38, 0.97), 20)
        rr_outline(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.45, 0.92, 0.98), 20, 4)
        txt("DELIVERED!", W * 0.5, H * 0.34 + 58, 52,
            Color(0.70, 0.98, 1.0), 600)
        txt("Next street, trickier route", W * 0.5, H * 0.34 + 98, 28,
            Color.WHITE, 600)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(320, H - 52, W - 640, 40)
    rr(pill, Color(0.10, 0.16, 0.34, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap a linked pad again to clear the link."
    txt(line, W * 0.5, H - 25, 22, Color.WHITE, W - 680.0)
