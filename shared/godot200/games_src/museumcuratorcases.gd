extends "res://scripts/game_base.gd"
## Museum Curator Cases — landscape arrangement. Nine artifacts sit
## on the curator's tray, three each for the GOLDEN, SEA and ANCIENT
## display cases. Tap an artifact to pick it up, then tap the case
## it belongs in. A correct placement locks in with points; a wrong
## case is a strike. Fill all three cases (9 artifacts) to win;
## 3 strikes and the exhibition is cancelled.

const MAX_STRIKES: int = 3
const CASE_NAMES: Array = ["GOLDEN", "SEA", "ANCIENT"]
const CASE_SUBS: Array = ["Treasures of Kings", "From the Deep", "Lost Civilisations"]
const CASE_COLS: Array = [ Color(0.96, 0.76, 0.28), Color(0.30, 0.68, 0.92), Color(0.80, 0.55, 0.34), ]
# name, theme (case) index, icon id
const ARTIFACT_DEFS: Array = [ ["Gold Crown", 0, 0], ["Gold Goblet", 0, 1], ["Gold Mask", 0, 2],
    ["Pearl Shell", 1, 3], ["Coral Fan", 1, 4], ["Ship Wheel", 1, 5],
    ["Bronze Sword", 2, 6], ["Stone Idol", 2, 7], ["Clay Tablet", 2, 8],
]

var artifacts: Array = []  # {name, theme, icon, placed, slot, shake_t}
var selected: int = -1
var placed_count: int = 0
var strikes: int = 0
var flash_case: int = -1
var flash_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Museum Curator Cases", "tagline": "Put every treasure in its display case!",
        "howto": ["Tap an artifact on the tray to pick it up.", "Then tap the case it belongs in.",
            "GOLDEN, SEA or ANCIENT - three pieces each.",
            "Place all 9 artifacts. 3 strikes loses."],
        "bg": Color(0.24, 0.20, 0.34), "accent": Color(0.98, 0.80, 0.42),
        "accent2": Color(0.55, 0.85, 0.95)}

func start_game() -> void:
    var order: Array = [0, 1, 2, 3, 4, 5, 6, 7, 8]
    for i in range(order.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(order[i])
        order[i] = int(order[j])
        order[j] = tmp
    artifacts = []
    for k in range(order.size()):
        var def: Array = ARTIFACT_DEFS[int(order[k])]
        artifacts.append({"name": String(def[0]), "theme": int(def[1]),
            "icon": int(def[2]), "placed": false, "slot": -1, "shake_t": 0.0})
    selected = -1
    placed_count = 0
    strikes = 0
    flash_case = -1
    flash_t = 0.0
    state = "play"
    particles = []
    msg = "Tap an artifact, then tap its display case!"
    msg_t = 3.4
    _update_hud()

func _case_rect(i: int) -> Rect2:
    var cw: float = (W - 80.0 - 40.0) / 3.0
    return Rect2(40.0 + float(i) * (cw + 20.0), top_pad + 22.0, cw, 262.0)

func _tray_rect(i: int) -> Rect2:
    var tw: float = (W - 80.0 - 8.0 * 12.0) / 9.0
    return Rect2(40.0 + float(i) * (tw + 12.0), H - 262.0, tw, 182.0)

func _case_slot_pos(case_i: int, slot: int) -> Vector2:
    var rect: Rect2 = _case_rect(case_i)
    var x: float = rect.position.x + rect.size.x * (0.22 + 0.28 * float(slot))
    return Vector2(x, rect.position.y + 176.0)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("PLACED %d/9   STRIKES %d/%d" % [placed_count, strikes, MAX_STRIKES])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-190, 190),
            rng.randf_range(-320, -80)), "t": 0.0, "col": col})

func _strike(reason: String) -> void:
    strikes += 1
    _sfx("bad", 0.9)
    msg = reason + "  Strikes %d/%d" % [strikes, MAX_STRIKES]
    msg_t = 2.8
    _update_hud()
    if strikes >= MAX_STRIKES and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "EXHIBITION CANCELLED - %d PLACED" % placed_count)

func select_artifact(i: int) -> bool:
    if state != "play" or i < 0 or i >= artifacts.size():
        return false
    var a: Dictionary = artifacts[i]
    if bool(a["placed"]):
        return false
    selected = i
    _sfx("tap", 1.05)
    msg = "%s picked up - which case does it belong in?" % String(a["name"])
    msg_t = 2.4
    return true

func place(artifact_i: int, case_i: int) -> bool:
    if state != "play" or artifact_i < 0 or artifact_i >= artifacts.size():
        return false
    if case_i < 0 or case_i > 2:
        return false
    var a: Dictionary = artifacts[artifact_i]
    if bool(a["placed"]):
        return false
    if int(a["theme"]) == case_i:
        var slot: int = 0
        for other in artifacts:
            var od: Dictionary = other
            if bool(od["placed"]) and int(od["theme"]) == case_i:
                slot += 1
        a["placed"] = true
        a["slot"] = slot
        artifacts[artifact_i] = a
        placed_count += 1
        flash_case = case_i
        flash_t = 0.8
        selected = -1
        var col: Color = CASE_COLS[case_i]
        _burst(_case_slot_pos(case_i, slot) + Vector2(0, -30), col, 16)
        _burst(_case_slot_pos(case_i, slot) + Vector2(0, -30), Color(0.99, 0.88, 0.45), 10)
        if ctx != null:
            ctx.add_score(120)
        _sfx("coin", 1.0 + float(mini(placed_count, 8)) * 0.04)
        msg = "%s locked into the %s case! +120" % [String(a["name"]), String(CASE_NAMES[case_i])]
        msg_t = 2.2
        _update_hud()
        if placed_count >= 9:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "EXHIBITION READY - EVERY CASE FULL!")
        return true
    a["shake_t"] = 0.7
    artifacts[artifact_i] = a
    _burst(_tray_rect(artifact_i).get_center(), Color(0.96, 0.42, 0.36), 12)
    _strike("%s does not belong in the %s case!" % [String(a["name"]), String(CASE_NAMES[case_i])])
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    for i in range(artifacts.size()):
        var a: Dictionary = artifacts[i]
        if float(a["shake_t"]) > 0.0:
            a["shake_t"] = float(a["shake_t"]) - delta
            artifacts[i] = a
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
        for i in range(artifacts.size()):
            if _tray_rect(i).grow(5.0).has_point(p):
                select_artifact(i)
                return
        for i in range(3):
            if _case_rect(i).grow(6.0).has_point(p):
                if selected < 0:
                    msg = "Tap an artifact on the tray first!"
                    msg_t = 2.0
                    _sfx("ui", 0.75)
                else:
                    place(selected, i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = placed_count
    var target: int = -1
    for i in range(artifacts.size()):
        var a: Dictionary = artifacts[i]
        if not bool(a["placed"]):
            target = i
            break
    var ok_place: bool = false
    if target >= 0:
        var ta: Dictionary = artifacts[target]
        ok_place = place(target, int(ta["theme"]))
    return {"ok": ok_place and placed_count > before, "placed": placed_count, "strikes": strikes}

func _draw_artifact_icon(icon: int, center: Vector2, scale: float) -> void:
    var gold: Color = Color(0.97, 0.78, 0.30)
    var gold_dark: Color = Color(0.84, 0.60, 0.18)
    if icon == 0:
        # crown
        var crown: PackedVector2Array = PackedVector2Array([
            center + Vector2(-36, 22) * scale, center + Vector2(-40, -20) * scale,
            center + Vector2(-18, 2) * scale, center + Vector2(0, -34) * scale,
            center + Vector2(18, 2) * scale, center + Vector2(40, -20) * scale,
            center + Vector2(36, 22) * scale])
        draw_colored_polygon(crown, gold)
        rr(Rect2(center.x - 36 * scale, center.y + 16 * scale, 72 * scale, 14 * scale), gold_dark, 5)
        circ(center + Vector2(0, 8) * scale, 8 * scale, Color(0.90, 0.32, 0.38))
        circ(center + Vector2(-22, 10) * scale, 6 * scale, Color(0.36, 0.68, 0.96))
        circ(center + Vector2(22, 10) * scale, 6 * scale, Color(0.42, 0.86, 0.52))
        circ(center + Vector2(0, -38) * scale, 7 * scale, gold)
        circ(center + Vector2(-42, -24) * scale, 6 * scale, gold)
        circ(center + Vector2(42, -24) * scale, 6 * scale, gold)
    elif icon == 1:
        # goblet
        var cup: PackedVector2Array = PackedVector2Array([
            center + Vector2(-30, -34) * scale, center + Vector2(30, -34) * scale,
            center + Vector2(20, 6) * scale, center + Vector2(-20, 6) * scale])
        draw_colored_polygon(cup, gold)
        rr(Rect2(center.x - 32 * scale, center.y - 40 * scale, 64 * scale, 12 * scale), gold_dark, 5)
        rr(Rect2(center.x - 6 * scale, center.y + 6 * scale, 12 * scale, 24 * scale), gold_dark, 4)
        rr(Rect2(center.x - 26 * scale, center.y + 28 * scale, 52 * scale, 10 * scale), gold, 5)
        circ(center + Vector2(0, -14) * scale, 8 * scale, Color(0.90, 0.32, 0.38))
        circ(center + Vector2(-16, -22) * scale, 5 * scale, Color(1, 1, 1, 0.75))
    elif icon == 2:
        # mask
        var face: PackedVector2Array = PackedVector2Array()
        for k in range(20):
            var ang: float = float(k) * TAU / 20.0
            face.append(center + Vector2(cos(ang) * 30.0 * scale, sin(ang) * 40.0 * scale))
        draw_colored_polygon(face, gold)
        circ(center + Vector2(-13, -10) * scale, 7 * scale, Color(0.36, 0.24, 0.10))
        circ(center + Vector2(13, -10) * scale, 7 * scale, Color(0.36, 0.24, 0.10))
        draw_line(center + Vector2(0, -4) * scale, center + Vector2(-4, 14) * scale, gold_dark, 5.0 * scale)
        draw_arc(center + Vector2(0, 16) * scale, 13 * scale, 0.15 * PI,
            0.85 * PI, 18, Color(0.36, 0.24, 0.10), 5.0 * scale, true)
        draw_arc(center + Vector2(0, -22) * scale, 20 * scale, 1.15 * PI, 1.85 * PI, 18, gold_dark, 5.0 * scale, true)
    elif icon == 3:
        # pearl in a shell
        for k in range(5):
            var ang2: float = PI * (0.08 + 0.21 * float(k))
            var tip: Vector2 = center + Vector2(cos(ang2) * -44.0, -sin(ang2) * 40.0 + 26.0) * scale
            draw_line(center + Vector2(0, 28) * scale, tip, Color(0.98, 0.76, 0.80), 13.0 * scale)
        var shell_base: PackedVector2Array = PackedVector2Array([
            center + Vector2(-38, 30) * scale, center + Vector2(38, 30) * scale,
            center + Vector2(24, 8) * scale, center + Vector2(-24, 8) * scale])
        draw_colored_polygon(shell_base, Color(0.94, 0.62, 0.70))
        circ(center + Vector2(0, 2) * scale, 17 * scale, Color(0.99, 0.97, 0.94))
        circ(center + Vector2(-6, -4) * scale, 6 * scale, Color(1, 1, 1))
        ring(center + Vector2(0, 2) * scale, 17 * scale, Color(0.86, 0.80, 0.78), 3.0 * scale)
    elif icon == 4:
        # coral fan
        var coral: Color = Color(0.97, 0.52, 0.48)
        draw_line(center + Vector2(0, 38) * scale, center + Vector2(0, 6) * scale, coral, 12.0 * scale)
        for k in range(5):
            var ang3: float = -0.9 + float(k) * 0.45
            var tip2: Vector2 = center + Vector2(sin(ang3) * 42.0, -cos(ang3) * 44.0 + 8.0) * scale
            draw_line(center + Vector2(0, 10) * scale, tip2, coral, 9.0 * scale)
            circ(tip2, 8 * scale, Color(0.99, 0.66, 0.58))
            var mid: Vector2 = center + Vector2(sin(ang3) * 24.0, -cos(ang3) * 24.0 + 9.0) * scale
            circ(mid, 6 * scale, Color(0.99, 0.72, 0.62))
        rr(Rect2(center.x - 28 * scale, center.y + 34 * scale, 56 * scale, 10 * scale), Color(0.62, 0.58, 0.62), 5)
    elif icon == 5:
        # ship wheel
        var wood: Color = Color(0.58, 0.38, 0.22)
        for k in range(8):
            var ang4: float = float(k) * TAU / 8.0
            var dirv: Vector2 = Vector2(cos(ang4), sin(ang4))
            draw_line(center + dirv * 12.0 * scale, center + dirv * 44.0 * scale, wood, 8.0 * scale)
            circ(center + dirv * 46.0 * scale, 6 * scale, wood)
        ring(center, 34.0 * scale, wood, 9.0 * scale)
        circ(center, 13 * scale, Color(0.72, 0.50, 0.30))
        circ(center, 6 * scale, gold)
    elif icon == 6:
        # bronze sword, diagonal
        var bronze: Color = Color(0.82, 0.58, 0.34)
        var blade: PackedVector2Array = PackedVector2Array([
            center + Vector2(-30, 30) * scale, center + Vector2(24, -30) * scale,
            center + Vector2(40, -42) * scale, center + Vector2(34, -16) * scale,
            center + Vector2(-18, 38) * scale])
        draw_colored_polygon(blade, Color(0.88, 0.72, 0.50))
        draw_line(center + Vector2(-38, 18) * scale, center + Vector2(-14, 42) * scale, bronze, 10.0 * scale)
        draw_line(center + Vector2(-24, 30) * scale, center + Vector2(-40, 44) * scale,
            Color(0.45, 0.30, 0.18), 11.0 * scale)
        circ(center + Vector2(-44, 48) * scale, 8 * scale, bronze)
    elif icon == 7:
        # stone idol
        var stone: Color = Color(0.62, 0.64, 0.68)
        rr(Rect2(center.x - 26 * scale, center.y - 40 * scale, 52 * scale, 62 * scale), stone, 12)
        rr(Rect2(center.x - 34 * scale, center.y + 18 * scale, 68 * scale, 24 * scale), Color(0.52, 0.54, 0.58), 8)
        circ(center + Vector2(-13, -18) * scale, 8 * scale, Color(0.28, 0.30, 0.34))
        circ(center + Vector2(13, -18) * scale, 8 * scale, Color(0.28, 0.30, 0.34))
        draw_line(center + Vector2(0, -10) * scale, center + Vector2(0, 4) * scale,
            Color(0.42, 0.44, 0.48), 6.0 * scale)
        rr(Rect2(center.x - 14 * scale, center.y + 8 * scale, 28 * scale, 7 * scale), Color(0.28, 0.30, 0.34), 3)
        draw_arc(center + Vector2(0, -30) * scale, 18 * scale, 1.1 * PI,
            1.9 * PI, 18, Color(0.42, 0.44, 0.48), 6.0 * scale, true)
        circ(center + Vector2(-20, 30) * scale, 5 * scale, Color(0.48, 0.72, 0.44))
        circ(center + Vector2(22, 34) * scale, 4 * scale, Color(0.48, 0.72, 0.44))
    else:
        # clay tablet with carved marks
        rr(Rect2(center.x - 32 * scale, center.y - 42 * scale, 64 * scale, 84 * scale), Color(0.84, 0.62, 0.42), 10)
        rr_outline(Rect2(center.x - 32 * scale, center.y - 42 * scale,
            64 * scale, 84 * scale), Color(0.62, 0.42, 0.26), 10, 4)
        for row in range(4):
            var ry: float = center.y + (-28.0 + float(row) * 19.0) * scale
            for k in range(3):
                var rx: float = center.x + (-20.0 + float(k) * 17.0) * scale
                var wedge: PackedVector2Array = PackedVector2Array([
                    Vector2(rx, ry), Vector2(rx + 11 * scale, ry + 4 * scale),
                    Vector2(rx, ry + 9 * scale)])
                draw_colored_polygon(wedge, Color(0.52, 0.34, 0.20))

func _draw_case(i: int) -> void:
    var rect: Rect2 = _case_rect(i)
    var col: Color = CASE_COLS[i]
    rr(Rect2(rect.position.x, rect.position.y + 8, rect.size.x, rect.size.y), Color(0, 0, 0, 0.35), 20)
    rr(rect, Color(0.16, 0.14, 0.26), 20)
    # glass sheen
    var sheen: PackedVector2Array = PackedVector2Array([
        Vector2(rect.position.x + 40, rect.position.y + rect.size.y - 20),
        Vector2(rect.position.x + 150, rect.position.y + 16),
        Vector2(rect.position.x + 230, rect.position.y + 16),
        Vector2(rect.position.x + 120, rect.position.y + rect.size.y - 20)])
    draw_colored_polygon(sheen, Color(1, 1, 1, 0.06))
    rr(Rect2(rect.position.x + 14, rect.position.y + rect.size.y - 44,
        rect.size.x - 28, 30), Color(0.30, 0.24, 0.40), 10)
    if i == flash_case and flash_t > 0.0:
        var pulse: float = 0.60 + sin(time * 10.0) * 0.35
        rr_outline(rect.grow(4.0), Color(0.65, 0.98, 0.62, pulse), 22, 7)
    elif selected >= 0:
        var pulse2: float = 0.45 + sin(time * 6.0) * 0.25
        rr_outline(rect, Color(col.r, col.g, col.b, pulse2 + 0.4), 20, 5)
    else:
        rr_outline(rect, col, 20, 4)
    # header plaque
    var plaque: Rect2 = Rect2(rect.position.x + 52, rect.position.y + 16, rect.size.x - 104, 62)
    rr(plaque, col, 14)
    rr_outline(plaque, Color(1, 1, 1, 0.9), 14, 3)
    txt(String(CASE_NAMES[i]), plaque.get_center().x,
        plaque.position.y + 32, 34, Color(0.20, 0.14, 0.08), plaque.size.x - 16.0)
    txt(String(CASE_SUBS[i]), plaque.get_center().x, plaque.position.y + 56,
        24, Color(0.30, 0.22, 0.12), plaque.size.x - 16.0)
    # pedestals, empty slots, placed artifacts
    for slot in range(3):
        var pos: Vector2 = _case_slot_pos(i, slot)
        rr(Rect2(pos.x - 42, pos.y + 44, 84, 20), Color(0.42, 0.36, 0.54), 7)
        rr(Rect2(pos.x - 30, pos.y + 30, 60, 16), Color(0.52, 0.46, 0.66), 6)
        var found: bool = false
        for a in artifacts:
            var ad: Dictionary = a
            if bool(ad["placed"]) and int(ad["theme"]) == i and int(ad["slot"]) == slot:
                _draw_artifact_icon(int(ad["icon"]), pos + Vector2(0, sin(time * 2.2 + float(slot)) * 3.0), 0.92)
                star(pos + Vector2(40, -44), 11, Color(0.99, 0.88, 0.45))
                found = true
        if not found:
            ring(pos + Vector2(0, -4), 34, Color(1, 1, 1, 0.28), 4.0)
            txt("?", pos.x, pos.y + 8, 36, Color(1, 1, 1, 0.40), 50)

func _draw_tray() -> void:
    txt("CURATOR'S TRAY - TAP AN ARTIFACT", W * 0.5, H - 276, 28, Color(0.98, 0.88, 0.66), 700)
    for i in range(artifacts.size()):
        var a: Dictionary = artifacts[i]
        var rect: Rect2 = _tray_rect(i)
        if bool(a["placed"]):
            rr(rect, Color(0.20, 0.30, 0.28, 0.85), 16)
            rr_outline(rect, Color(0.50, 0.90, 0.58, 0.8), 16, 3)
            txt("IN CASE", rect.get_center().x, rect.get_center().y - 6, 24,
                Color(0.65, 0.98, 0.70), rect.size.x - 10.0)
            star(rect.get_center() + Vector2(0, 34), 16, Color(0.99, 0.88, 0.45))
            continue
        var shake: float = sin(time * 42.0) * 5.0 if float(a["shake_t"]) > 0.0 else 0.0
        var lift: float = -10.0 if i == selected else 0.0
        var draw_rect: Rect2 = Rect2(rect.position.x + shake, rect.position.y + lift, rect.size.x, rect.size.y)
        rr(Rect2(draw_rect.position.x, draw_rect.position.y + 7,
            draw_rect.size.x, draw_rect.size.y), Color(0, 0, 0, 0.35), 16)
        rr(draw_rect, Color(0.95, 0.91, 0.82), 16)
        if i == selected:
            var pulse: float = 0.65 + sin(time * 6.0) * 0.30
            rr_outline(draw_rect.grow(4.0), Color(0.99, 0.85, 0.35, pulse), 18, 6)
        else:
            rr_outline(draw_rect, Color(0.55, 0.44, 0.30), 16, 3)
        circ(Vector2(draw_rect.get_center().x, draw_rect.position.y + 62), 52, Color(0.30, 0.26, 0.44))
        _draw_artifact_icon(int(a["icon"]), Vector2(draw_rect.get_center().x, draw_rect.position.y + 62), 0.88)
        var words: PackedStringArray = String(a["name"]).split(" ")
        txt(String(words[0]), draw_rect.get_center().x, draw_rect.position.y + 142, 26, Color(0.28, 0.20, 0.14),
            draw_rect.size.x - 8.0)
        txt(String(words[1]), draw_rect.get_center().x, draw_rect.position.y + 170, 26, Color(0.28, 0.20, 0.14),
            draw_rect.size.x - 8.0)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.28, 0.50), Color(0.20, 0.16, 0.34))
    # gallery arches and spotlights
    for k in range(3):
        var rect: Rect2 = _case_rect(k)
        draw_arc(Vector2(rect.get_center().x, rect.position.y + 30),
            rect.size.x * 0.52, PI, TAU, 36, Color(1, 1, 1, 0.12), 5.0, true)
        var beam: PackedVector2Array = PackedVector2Array([ Vector2(rect.get_center().x - 18, top_pad - 26),
            Vector2(rect.get_center().x + 18, top_pad - 26),
            Vector2(rect.position.x + rect.size.x - 30, rect.position.y + 60),
            Vector2(rect.position.x + 30, rect.position.y + 60)])
        draw_colored_polygon(beam, Color(1.0, 0.92, 0.62, 0.10))
        circ(Vector2(rect.get_center().x, top_pad - 20), 13, Color(0.99, 0.90, 0.60))
    for k in range(14):
        var sx: float = 60.0 + float(k) * 92.0
        var sy: float = top_pad + 330.0 + float((k * 41) % 60)
        star(Vector2(sx, sy), 7.0, Color(1, 1, 1, 0.20))
    for i in range(3):
        _draw_case(i)
    _draw_tray()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(40, H - 56, W - 80, 46)
    rr(pill, Color(0.14, 0.11, 0.26, 0.95), 13)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Tap an artifact, then tap the case it belongs in."
    txt(line, W * 0.5, H - 25, 26, Color.WHITE, W - 120.0)
