extends "res://scripts/game_base.gd"
## Shadow Platform Puzzle — landscape 1280x720. Drag the glowing sun
## orb around the dusk wall: every stone slab casts a shadow platform
## on the side away from the light, and those shadows are solid enough
## to stand on. Arrange the shadow steps, climb to the exit gem in
## both levels, and mind the pit. Three hearts.

const LEVELS: int = 2
const START_HEARTS: int = 3
const PLAYER_W: float = 34.0
const PLAYER_H: float = 48.0
const MOVE_SPEED: float = 300.0
const JUMP_VEL: float = 805.0
const GRAV: float = 2150.0
const MAX_FALL: float = 1050.0
const FLOOR_Y: float = 560.0
const SHADOW_DIST: float = 212.0

var level_i: int = 0
var hearts: int = START_HEARTS
var phase: String = "play"  # play | clear | over
var state_t: float = 0.0
var player_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var player_vel: Vector2 = Vector2.ZERO
var start_pos: Vector2 = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
var facing: int = 1
var grounded: bool = true
var grounded_on_shadow: int = -1
var jump_queued: bool = false
var run_phase: float = 0.0
var invuln_t: float = 0.0
var light_pos: Vector2 = Vector2(1050, 470)
var dragging_light: bool = false
var drag_touch: int = -1
var blocks: Array = []        # Rect2 stone slabs (solid, cast shadows)
var shadows: Array = []       # Rect2 shadow platforms, one per block
var shadow_scored: Array = [] # bool per block, first stand pays out
var solids: Array = []        # Rect2 floors and exit ledge
var spikes: Array = []        # Rect2 hazards
var gem_pos: Vector2 = Vector2(1180, 110)
var touches: Dictionary = {}
var moths: Array = []
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Shadow Platform Puzzle",
        "tagline": "Move the light. Stand on shadows!",
        "howto": ["DRAG the glowing sun orb around the wall.",
            "Stone slabs cast shadow platforms away from the light.",
            "Shadows are solid! Hold LEFT / RIGHT, tap JUMP to climb.",
            "Reach the exit gem in both levels. Mind the pit!"],
        "bg": Color(0.14, 0.12, 0.30), "accent": Color(0.99, 0.80, 0.38),
        "accent2": Color(0.62, 0.55, 0.98)}

func start_game() -> void:
    hearts = START_HEARTS
    particles = []
    touches = {}
    dragging_light = false
    drag_touch = -1
    moths = []
    for i in range(9):
        moths.append({"ang": float(i) * TAU / 9.0,
            "rad": 62.0 + float(i % 3) * 22.0, "spd": 0.7 + float(i) * 0.13})
    msg = "Level 1: drag the sun orb up-left to cast shadow steps!"
    msg_t = 3.8
    _build_level(0)
    _update_hud()

func _build_level(i: int) -> void:
    level_i = i
    phase = "play"
    state_t = 0.0
    blocks = []
    solids = []
    spikes = []
    if i == 0:
        start_pos = Vector2(130, FLOOR_Y - PLAYER_H * 0.5)
        light_pos = Vector2(1050, 470)
        solids.append(Rect2(0, FLOOR_Y, 560, 42))
        solids.append(Rect2(1020, FLOOR_Y, 260, 42))
        solids.append(Rect2(1120, 150, 160, 28))
        blocks.append(Rect2(430, 330, 150, 34))
        blocks.append(Rect2(650, 260, 150, 34))
        blocks.append(Rect2(870, 170, 150, 34))
        gem_pos = Vector2(1200, 108)
    else:
        start_pos = Vector2(120, FLOOR_Y - PLAYER_H * 0.5)
        light_pos = Vector2(1080, 300)
        solids.append(Rect2(0, FLOOR_Y, 420, 42))
        solids.append(Rect2(1000, FLOOR_Y, 280, 42))
        solids.append(Rect2(1080, 180, 200, 28))
        blocks.append(Rect2(240, 430, 140, 34))
        blocks.append(Rect2(380, 350, 140, 34))
        blocks.append(Rect2(580, 285, 140, 34))
        blocks.append(Rect2(780, 205, 140, 34))
        spikes.append(Rect2(1104, FLOOR_Y - 24, 108, 24))
        gem_pos = Vector2(1180, 138)
    shadow_scored = []
    for b in blocks:
        shadow_scored.append(false)
    player_pos = start_pos
    player_vel = Vector2.ZERO
    facing = 1
    grounded = true
    grounded_on_shadow = -1
    jump_queued = false
    invuln_t = 0.0
    compute_shadows()

func compute_shadows() -> void:
    shadows = []
    for b in blocks:
        var block: Rect2 = b
        var center: Vector2 = block.get_center()
        var away: Vector2 = center - light_pos
        var dir: Vector2 = Vector2(0, 1)
        if away.length() > 36.0:
            dir = away.normalized()
        var offset: Vector2 = dir * SHADOW_DIST
        var sx: float = clampf(block.position.x + offset.x, 16.0,
            W - 16.0 - block.size.x)
        var sy: float = clampf(block.position.y + offset.y, top_pad + 34.0,
            FLOOR_Y - block.size.y)
        shadows.append(Rect2(sx, sy, block.size.x, block.size.y))

func _update_hud() -> void:
    if ctx == null:
        return
    ctx.set_hud("LEVEL %d/%d   HEARTS %d" % [level_i + 1, LEVELS, hearts])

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

func step_player(delta: float, move_dir: int, want_jump: bool) -> void:
    if want_jump and grounded:
        player_vel.y = -JUMP_VEL
        grounded = false
        grounded_on_shadow = -1
        _sfx("jump", 1.0)
        _burst(player_pos + Vector2(0, PLAYER_H * 0.5),
            Color(0.80, 0.74, 0.92), 6)
    player_vel.x = float(move_dir) * MOVE_SPEED
    if move_dir != 0:
        facing = move_dir
        run_phase += delta * 11.0
    player_vel.y = minf(player_vel.y + GRAV * delta, MAX_FALL)
    var all_solids: Array = solids.duplicate()
    for b in blocks:
        all_solids.append(b)
    # Horizontal move and resolve against solid stone.
    player_pos.x += player_vel.x * delta
    var rect: Rect2 = _player_rect(player_pos)
    for sr in all_solids:
        var solid: Rect2 = sr
        if not rect.intersects(solid):
            continue
        if player_vel.x > 0.0:
            player_pos.x = solid.position.x - PLAYER_W * 0.5 - 0.5
        elif player_vel.x < 0.0:
            player_pos.x = solid.position.x + solid.size.x \
                + PLAYER_W * 0.5 + 0.5
        rect = _player_rect(player_pos)
    # Vertical move: solids resolve both ways, shadow platforms are
    # one-way (land on top, jump up through them).
    var prev_bottom: float = player_pos.y + PLAYER_H * 0.5
    var prev_top: float = player_pos.y - PLAYER_H * 0.5
    player_pos.y += player_vel.y * delta
    grounded = false
    grounded_on_shadow = -1
    rect = _player_rect(player_pos)
    for sr2 in all_solids:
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
    if player_vel.y >= 0.0:
        for si in range(shadows.size()):
            var shadow: Rect2 = shadows[si]
            if rect.intersects(shadow) \
                    and prev_bottom <= shadow.position.y + 16.0:
                player_pos.y = shadow.position.y - PLAYER_H * 0.5
                player_vel.y = 0.0
                grounded = true
                grounded_on_shadow = si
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
            ctx.end_game(false, "LOST IN THE DARK - LEVEL %d" % (level_i + 1))
        return
    msg = "%s %d %s left. The light stays where you left it." % [reason,
        hearts, "heart" if hearts == 1 else "hearts"]
    msg_t = 2.8
    invuln_t = 1.6
    player_pos = start_pos
    player_vel = Vector2.ZERO
    _update_hud()

func _level_done() -> void:
    _add(500 + level_i * 200)
    _burst(gem_pos, Color(0.65, 0.95, 0.98), 44)
    if level_i + 1 >= LEVELS:
        phase = "over"
        _add(hearts * 150)
        _update_hud()
        if ctx != null:
            ctx.end_game(true, "SHADOW CLIMBER - BOTH GEMS FOUND!")
        return
    phase = "clear"
    state_t = 1.8
    _sfx("win", 1.05)
    msg = "Gem found! Level 2 has four slabs and spikes..."
    msg_t = 2.8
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

func _set_light(p: Vector2) -> void:
    light_pos = Vector2(clampf(p.x, 64.0, W - 64.0),
        clampf(p.y, top_pad + 48.0, FLOOR_Y - 30.0))
    compute_shadows()

func process_game(delta: float) -> void:
    time += delta
    delta = minf(delta, 0.033)
    if msg_t > 0.0:
        msg_t -= delta
    if invuln_t > 0.0:
        invuln_t -= delta
    for m in moths:
        var md: Dictionary = m
        md["ang"] = float(md["ang"]) + float(md["spd"]) * delta
    if phase == "clear":
        state_t -= delta
        if state_t <= 0.0:
            _build_level(level_i + 1)
            msg = "Level 2: four slabs. Drag the sun up-left again!"
            msg_t = 3.4
            _update_hud()
    elif phase == "play":
        var want_jump: bool = jump_queued \
            or Input.is_physical_key_pressed(KEY_SPACE) \
            or Input.is_physical_key_pressed(KEY_UP)
        jump_queued = false
        step_player(delta, _move_dir(), want_jump)
        if grounded_on_shadow >= 0 \
                and not bool(shadow_scored[grounded_on_shadow]):
            shadow_scored[grounded_on_shadow] = true
            _add(50)
            _sfx("good", 1.05)
            msg = "Standing on a shadow! +50"
            msg_t = 1.4
        var prect: Rect2 = _player_rect(player_pos)
        for spr in spikes:
            var spike: Rect2 = spr
            var shrunk: Rect2 = Rect2(spike.position.x + 8,
                spike.position.y + 8, spike.size.x - 16, spike.size.y - 8)
            if prect.intersects(shrunk):
                _hurt("Spiked in the dusk!")
                break
        if phase == "play" and player_pos.y > H - 60.0:
            _hurt("Down into the pit!")
        if phase == "play" and player_pos.distance_to(gem_pos) < 58.0:
            _level_done()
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
        elif t.position.distance_to(light_pos) < 104.0:
            dragging_light = true
            drag_touch = t.index
            _set_light(t.position)
            _sfx("tap", 1.1)
    elif is_release(event):
        var t2: InputEventScreenTouch = event as InputEventScreenTouch
        touches.erase(t2.index)
        if t2.index == drag_touch:
            dragging_light = false
            drag_touch = -1
    elif event is InputEventScreenDrag:
        var d: InputEventScreenDrag = event as InputEventScreenDrag
        touches[d.index] = d.position
        if dragging_light and d.index == drag_touch:
            _set_light(d.position)

func smoke_exercise() -> Dictionary:
    # Deterministic: park the sun up-left, compute the real shadows,
    # drop the player onto the first shadow platform and confirm the
    # physics lands and stands on it.
    _build_level(0)
    _set_light(Vector2(170, 150))
    if shadows.is_empty():
        return {"ok": false, "reason": "no shadows"}
    var shadow: Rect2 = shadows[0]
    player_pos = Vector2(shadow.get_center().x, shadow.position.y - 96.0)
    player_vel = Vector2.ZERO
    grounded = false
    grounded_on_shadow = -1
    var stood: bool = false
    for i in range(90):
        step_player(1.0 / 60.0, 0, false)
        if grounded and grounded_on_shadow == 0:
            stood = true
            break
    var feet_gap: float = absf((player_pos.y + PLAYER_H * 0.5)
        - shadow.position.y)
    var ok: bool = stood and feet_gap < 3.0
    # Leave the player safe at the start for the following second.
    player_pos = start_pos
    player_vel = Vector2.ZERO
    return {"ok": ok, "stood_on_shadow": stood, "feet_gap": feet_gap,
        "shadow_top": shadow.position.y}

func _draw_heart(c: Vector2, s: float, col: Color) -> void:
    circ(c + Vector2(-s * 0.34, -s * 0.18), s * 0.38, col)
    circ(c + Vector2(s * 0.34, -s * 0.18), s * 0.38, col)
    var pts: PackedVector2Array = PackedVector2Array([
        c + Vector2(-s * 0.68, -s * 0.05), c + Vector2(s * 0.68, -s * 0.05),
        c + Vector2(0, s * 0.85)])
    draw_colored_polygon(pts, col)

func _draw_climber() -> void:
    if invuln_t > 0.0 and int(time * 10.0) % 2 == 0 and phase == "play":
        return
    var c: Vector2 = player_pos
    var leg_swing: float = sin(run_phase) * 11.0 if grounded else 6.0
    var hip: Vector2 = c + Vector2(0, 8)
    draw_line(hip, Vector2(c.x + leg_swing, c.y + 24),
        Color(0.22, 0.20, 0.44), 8.0)
    draw_line(hip, Vector2(c.x - leg_swing, c.y + 24),
        Color(0.17, 0.16, 0.36), 8.0)
    rr(Rect2(c.x - 14, c.y - 14, 28, 26), Color(0.36, 0.72, 0.78), 8)
    rr(Rect2(c.x - 14, c.y + 2, 28, 5), Color(0.99, 0.80, 0.38), 2)
    var hand: Vector2 = c + Vector2(float(facing) * 17.0, -2)
    draw_line(c + Vector2(0, -8), hand, Color(0.95, 0.72, 0.52), 7.0)
    # little lantern in hand
    circ(hand + Vector2(float(facing) * 4.0, 8), 12.0,
        Color(1.0, 0.85, 0.45, 0.30))
    rr(Rect2(hand.x + float(facing) * 4.0 - 6, hand.y + 2, 12, 15),
        Color(0.99, 0.78, 0.35), 3)
    var head: Vector2 = c + Vector2(float(facing) * 2.0, -24)
    circ(head, 11.5, Color(0.95, 0.72, 0.52))
    rr(Rect2(head.x - 13, head.y - 14, 26, 9), Color(0.52, 0.36, 0.72), 4)
    circ(head + Vector2(float(facing) * 6.0, 0), 2.4,
        Color(0.12, 0.10, 0.14))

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
    grad_bg(Color(0.16, 0.13, 0.36), Color(0.42, 0.22, 0.38))
    # dusk stars and moon
    for i in range(46):
        var sx: float = fmod(float(i) * 173.0, W)
        var sy: float = top_pad + 26.0 + fmod(float(i) * 97.0, 300.0)
        var tw: float = 0.45 + 0.4 * sin(time * 2.4 + float(i) * 1.9)
        circ(Vector2(sx, sy), 2.4, Color(1, 1, 1, tw))
    circ(Vector2(1168, top_pad + 66), 34.0, Color(0.96, 0.93, 0.82))
    circ(Vector2(1152, top_pad + 56), 30.0, Color(0.18, 0.15, 0.38))
    # distant rooftops
    for i2 in range(6):
        var rx: float = float(i2) * 230.0 - 40.0
        var rh: float = 120.0 + fmod(float(i2) * 67.0, 90.0)
        rr(Rect2(rx, FLOOR_Y - rh, 200, rh), Color(0.20, 0.16, 0.38, 0.75), 4)
        var roof: PackedVector2Array = PackedVector2Array([
            Vector2(rx - 8, FLOOR_Y - rh), Vector2(rx + 100, FLOOR_Y - rh - 52),
            Vector2(rx + 208, FLOOR_Y - rh)])
        draw_colored_polygon(roof, Color(0.16, 0.13, 0.32, 0.85))
        for wy in range(3):
            for wx in range(3):
                if (i2 + wy * 3 + wx) % 3 == 0:
                    rr(Rect2(rx + 26 + float(wx) * 58,
                        FLOOR_Y - rh + 26 + float(wy) * 44, 24, 30),
                        Color(0.99, 0.80, 0.42, 0.75), 3)
    # the great wall the shadows fall on
    rr(Rect2(0, top_pad + 22, W, FLOOR_Y - top_pad - 22),
        Color(0.50, 0.38, 0.58, 0.30), 0)
    for row in range(7):
        var by: float = top_pad + 40.0 + float(row) * 62.0
        draw_line(Vector2(0, by), Vector2(W, by),
            Color(0.30, 0.24, 0.44, 0.35), 3.0)
    # pit darkness
    rr(Rect2(0, FLOOR_Y + 42, W, H - FLOOR_Y - 42), Color(0.08, 0.06, 0.18), 0)
    # light rays to each slab and on to its shadow
    for bi in range(blocks.size()):
        var block: Rect2 = blocks[bi]
        var shadow: Rect2 = shadows[bi]
        var ray: PackedVector2Array = PackedVector2Array([
            light_pos,
            Vector2(block.position.x, block.position.y),
            Vector2(block.position.x + block.size.x,
                block.position.y + block.size.y)])
        draw_colored_polygon(ray, Color(1.0, 0.86, 0.45, 0.10))
        var beam: PackedVector2Array = PackedVector2Array([
            Vector2(block.position.x, block.position.y),
            Vector2(shadow.position.x, shadow.position.y),
            Vector2(shadow.position.x + shadow.size.x,
                shadow.position.y + shadow.size.y),
            Vector2(block.position.x + block.size.x,
                block.position.y + block.size.y)])
        draw_colored_polygon(beam, Color(0.10, 0.08, 0.24, 0.20))
        # dashed hint arrow from slab toward its shadow
        var from_p: Vector2 = block.get_center()
        var to_p: Vector2 = shadow.get_center()
        for k in range(5):
            var f0: float = 0.14 + float(k) * 0.17
            var f1: float = f0 + 0.09
            draw_line(from_p.lerp(to_p, f0), from_p.lerp(to_p, f1),
                Color(0.99, 0.88, 0.55, 0.55), 3.5)
    # shadow platforms: dark body, bright solid top edge
    for si in range(shadows.size()):
        var shadow2: Rect2 = shadows[si]
        var stood: bool = grounded_on_shadow == si
        rr(shadow2, Color(0.10, 0.09, 0.28, 0.82), 8)
        rr(Rect2(shadow2.position.x, shadow2.position.y, shadow2.size.x, 9),
            Color(0.72, 0.95, 1.0) if stood else Color(0.55, 0.80, 0.98), 4)
        rr_outline(shadow2, Color(0.55, 0.80, 0.98, 0.55), 8, 2)
        star(shadow2.get_center() + Vector2(0, 3), 10.0,
            Color(0.75, 0.92, 1.0, 0.65), time * 1.2 + float(si))
    # floors and exit ledge
    for sr in solids:
        var solid: Rect2 = sr
        rr(Rect2(solid.position.x, solid.position.y + 5, solid.size.x,
            solid.size.y), Color(0, 0, 0, 0.35), 6)
        rr(solid, Color(0.46, 0.36, 0.58), 6)
        rr(Rect2(solid.position.x, solid.position.y, solid.size.x, 9),
            Color(0.70, 0.58, 0.82), 4)
    # stone slabs with carved runes
    for bi2 in range(blocks.size()):
        var block2: Rect2 = blocks[bi2]
        rr(Rect2(block2.position.x, block2.position.y + 5, block2.size.x,
            block2.size.y), Color(0, 0, 0, 0.40), 7)
        rr(block2, Color(0.62, 0.54, 0.72), 7)
        rr(Rect2(block2.position.x, block2.position.y, block2.size.x, 9),
            Color(0.84, 0.76, 0.92), 4)
        rr_outline(block2, Color(0.34, 0.27, 0.48), 7, 3)
        ring(block2.get_center(), 11.0, Color(0.99, 0.82, 0.42, 0.9), 3.0)
        star(block2.get_center(), 7.0, Color(0.99, 0.82, 0.42),
            float(bi2) * 0.8)
    # spikes
    for spr in spikes:
        var spike: Rect2 = spr
        rr(Rect2(spike.position.x, FLOOR_Y - 8, spike.size.x, 8),
            Color(0.55, 0.20, 0.18), 3)
        var sx2: float = spike.position.x + 4.0
        while sx2 < spike.position.x + spike.size.x - 8.0:
            var tri: PackedVector2Array = PackedVector2Array([
                Vector2(sx2, FLOOR_Y), Vector2(sx2 + 11, FLOOR_Y - 30),
                Vector2(sx2 + 22, FLOOR_Y)])
            draw_colored_polygon(tri, Color(0.88, 0.90, 0.95))
            sx2 += 24.0
    # exit gem
    var gem_bob: float = sin(time * 3.2) * 6.0
    var gc: Vector2 = gem_pos + Vector2(0, gem_bob)
    circ(gc, 46.0, Color(0.45, 0.95, 0.98, 0.22))
    var gem: PackedVector2Array = PackedVector2Array([
        gc + Vector2(0, -30), gc + Vector2(22, -8), gc + Vector2(13, 28),
        gc + Vector2(-13, 28), gc + Vector2(-22, -8)])
    draw_colored_polygon(gem, Color(0.45, 0.94, 0.97))
    draw_line(gc + Vector2(-22, -8), gc + Vector2(22, -8),
        Color(1, 1, 1, 0.85), 3.0)
    draw_line(gc + Vector2(0, -30), gc + Vector2(0, 28),
        Color(1, 1, 1, 0.55), 2.5)
    txt("EXIT GEM", gem_pos.x, gem_pos.y - 52, 24, Color(0.65, 0.98, 1.0),
        200)
    if phase != "over":
        _draw_climber()
    # the sun orb with moths
    var pulse: float = 1.0 + sin(time * 4.5) * 0.06
    circ(light_pos, 92.0 * pulse, Color(1.0, 0.84, 0.42, 0.16))
    circ(light_pos, 62.0 * pulse, Color(1.0, 0.86, 0.46, 0.24))
    for ri in range(12):
        var ang: float = time * 0.7 + float(ri) * TAU / 12.0
        draw_line(light_pos + Vector2(cos(ang), sin(ang)) * 44.0,
            light_pos + Vector2(cos(ang), sin(ang)) * 60.0,
            Color(0.99, 0.82, 0.40, 0.85), 5.0)
    circ(light_pos, 40.0, Color(0.99, 0.84, 0.40))
    circ(light_pos, 30.0, Color(1.0, 0.92, 0.58))
    circ(light_pos + Vector2(-10, -10), 9.0, Color(1, 1, 1, 0.95))
    ring(light_pos, 48.0, Color(1.0, 0.90, 0.55, 0.8), 3.5)
    txt("DRAG ME", light_pos.x, light_pos.y + 76, 22,
        Color(1.0, 0.90, 0.58), 180)
    for m in moths:
        var md: Dictionary = m
        var mang: float = float(md["ang"])
        var mrad: float = float(md["rad"]) + sin(time * 3.0 + mang * 4.0) * 9.0
        var mp: Vector2 = light_pos + Vector2(cos(mang), sin(mang) * 0.72) \
            * mrad
        var flap: float = sin(time * 18.0 + mang * 6.0) * 5.0
        circ(mp + Vector2(-6, -flap * 0.4), 6.0, Color(0.92, 0.88, 0.98, 0.9))
        circ(mp + Vector2(6, -flap * 0.4), 6.0, Color(0.92, 0.88, 0.98, 0.9))
        circ(mp, 3.4, Color(0.40, 0.34, 0.52))
    # hearts and hint arrow toward the good corner
    for h in range(maxi(hearts, 0)):
        _draw_heart(Vector2(58.0 + float(h) * 46.0, top_pad + 30.0), 26.0,
            Color(0.97, 0.42, 0.46))
    if light_pos.x > 420.0 or light_pos.y > 330.0:
        var hint_from: Vector2 = light_pos + Vector2(-70, -50)
        var hint_to: Vector2 = Vector2(210, top_pad + 110)
        for k2 in range(6):
            var f0: float = float(k2) / 6.0
            var f1: float = f0 + 0.09
            draw_line(hint_from.lerp(hint_to, f0),
                hint_from.lerp(hint_to, f1), Color(1.0, 0.90, 0.55, 0.8),
                4.0)
        txt("try up-left!", 250, top_pad + 92, 26, Color(1.0, 0.90, 0.58),
            260)
    _draw_button(_btn_left(), "<", _touch_in(_btn_left()),
        Color(0.32, 0.30, 0.60))
    _draw_button(_btn_right(), ">", _touch_in(_btn_right()),
        Color(0.32, 0.30, 0.60))
    _draw_button(_btn_jump(), "JUMP", _touch_in(_btn_jump()),
        Color(0.72, 0.46, 0.20))
    if phase == "clear":
        rr(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.14, 0.11, 0.34, 0.97), 20)
        rr_outline(Rect2(W * 0.5 - 320, H * 0.34, 640, 122),
            Color(0.65, 0.95, 0.98), 20, 4)
        txt("GEM FOUND!", W * 0.5, H * 0.34 + 58, 50,
            Color(0.70, 0.98, 1.0), 600)
        txt("The dusk deepens in level 2", W * 0.5, H * 0.34 + 98, 28,
            Color.WHITE, 600)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(320, H - 52, W - 640, 40)
    rr(pill, Color(0.12, 0.10, 0.30, 0.94), 12)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Drag the sun - shadows fall away from the light."
    txt(line, W * 0.5, H - 25, 22, Color.WHITE, W - 680.0)
