extends "res://scripts/game_base.gd"
## Recycling Conveyor Rush — landscape sorting arcade. Labelled items
## ride the belt; drag each one to its bin (or tap item, then tap bin):
## GLASS, PAPER, METAL or COMPOST. Wrong bin or an item falling off
## the end costs a heart. Sort 20 items to win; the belt speeds up.

const QUOTA: int = 20
const MAX_HEARTS: int = 3
const BIN_NAMES: Array = ["GLASS", "PAPER", "METAL", "COMPOST"]
const BIN_COLS: Array = [Color(0.30, 0.75, 0.45), Color(0.35, 0.60, 0.95),
    Color(0.98, 0.62, 0.28), Color(0.55, 0.42, 0.28)]
# {name, category} - label always printed on the item
const ITEM_DEFS: Array = [
    ["BOTTLE", 0], ["JAR", 0], ["GLASS CUP", 0],
    ["NEWSPAPER", 1], ["CARDBOARD", 1], ["MAGAZINE", 1],
    ["TIN CAN", 2], ["SODA CAN", 2], ["FOIL TRAY", 2],
    ["APPLE CORE", 3], ["BANANA PEEL", 3], ["LEAVES", 3],
]

var items: Array = []        # {id, name, cat, pos, mode} mode: belt/drag
var next_id: int = 1
var sorted_count: int = 0
var hearts: int = MAX_HEARTS
var streak: int = 0
var spawn_t: float = 0.0
var drag_id: int = -1
var selected_id: int = -1
var drag_moved: float = 0.0
var press_start: Vector2 = Vector2.ZERO
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
var bin_flash: int = -1
var bin_flash_good: bool = true
var flash_t: float = 0.0

func meta() -> Dictionary:
    return {"title": "Recycling Conveyor Rush",
        "tagline": "Sort the belt before it runs away!",
        "howto": ["Items ride the conveyor belt.",
            "Drag each item to its matching bin.",
            "Or tap an item, then tap its bin.",
            "Sort 20 items. 3 mistakes loses!"],
        "bg": Color(0.14, 0.30, 0.26), "accent": Color(0.55, 0.92, 0.60),
        "accent2": Color(0.99, 0.80, 0.35)}

func start_game() -> void:
    items = []
    next_id = 1
    sorted_count = 0
    hearts = MAX_HEARTS
    streak = 0
    spawn_t = 1.6
    drag_id = -1
    selected_id = -1
    state = "play"
    particles = []
    bin_flash = -1
    flash_t = 0.0
    _spawn_item()
    _spawn_item()
    var first: Dictionary = items[1]
    var p: Vector2 = first["pos"]
    p.x += 260.0
    first["pos"] = p
    items[1] = first
    msg = "Drag each item to its bin!"
    msg_t = 3.0
    _update_hud()

func _belt_y() -> float:
    return H * 0.44

func _belt_speed() -> float:
    return clampf(92.0 + float(sorted_count) * 4.5, 92.0, 185.0)

func _bin_rect(i: int) -> Rect2:
    var bw: float = 272.0
    var gap: float = 24.0
    var x0: float = (W - (bw * 4.0 + gap * 3.0)) * 0.5
    return Rect2(x0 + float(i) * (bw + gap), H - 196.0, bw, 168.0)

func _spawn_item() -> void:
    var def: Array = ITEM_DEFS[rng.randi_range(0, ITEM_DEFS.size() - 1)]
    items.append({"id": next_id, "name": String(def[0]), "cat": int(def[1]),
        "pos": Vector2(70.0, _belt_y()), "mode": "belt"})
    next_id += 1

func _item_by_id(iid: int) -> Dictionary:
    for it in items:
        var d: Dictionary = it
        if int(d["id"]) == iid:
            return d
    return {}

func _save_item(item: Dictionary) -> void:
    for i in range(items.size()):
        var d: Dictionary = items[i]
        if int(d["id"]) == int(item["id"]):
            items[i] = item
            return

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SORTED %d/%d   HEARTS %d   STREAK %d" % [sorted_count,
            QUOTA, hearts, streak])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-220, 220),
            rng.randf_range(-340, -70)), "t": 0.0, "col": col})

func _lose_heart(reason: String) -> void:
    hearts -= 1
    streak = 0
    _sfx("bad", 0.85)
    msg = reason + " Hearts %d" % hearts
    msg_t = 2.4
    _update_hud()
    if hearts <= 0 and state == "play":
        state = "over"
        _sfx("lose")
        if ctx != null:
            ctx.end_game(false, "BELT BEAT YOU - %d SORTED" % sorted_count)

func sort_item(iid: int, bin_i: int) -> bool:
    if state != "play":
        return false
    var item: Dictionary = _item_by_id(iid)
    if item.is_empty() or bin_i < 0 or bin_i > 3:
        return false
    items.erase(item)
    if drag_id == iid:
        drag_id = -1
    if selected_id == iid:
        selected_id = -1
    bin_flash = bin_i
    flash_t = 0.45
    var rect: Rect2 = _bin_rect(bin_i)
    if int(item["cat"]) == bin_i:
        bin_flash_good = true
        sorted_count += 1
        streak += 1
        var pts: int = 100 + mini(streak - 1, 5) * 10
        if ctx != null:
            ctx.add_score(pts)
        var col: Color = BIN_COLS[bin_i]
        _burst(rect.get_center() + Vector2(0, -50), col, 22)
        _sfx("coin", 1.0 + float(mini(streak, 6)) * 0.04)
        msg = "%s sorted! +%d" % [String(item["name"]), pts]
        msg_t = 1.8
        _update_hud()
        if sorted_count >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.end_game(true, "RECYCLING CHAMPION - %d SORTED!" % sorted_count)
        return true
    bin_flash_good = false
    _burst(rect.get_center() + Vector2(0, -50), Color(0.95, 0.42, 0.38), 14)
    _lose_heart("%s is %s, not %s!" % [String(item["name"]),
        String(BIN_NAMES[int(item["cat"])]), String(BIN_NAMES[bin_i])])
    return false

func _bin_at(p: Vector2) -> int:
    for i in range(4):
        if _bin_rect(i).grow(10.0).has_point(p):
            return i
    return -1

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
        if flash_t <= 0.0:
            bin_flash = -1
    if state == "play":
        spawn_t -= delta
        if spawn_t <= 0.0:
            spawn_t = clampf(2.7 - float(sorted_count) * 0.05, 1.7, 2.7)
            if items.size() < 6:
                _spawn_item()
        var fallen: Array = []
        for it in items:
            var d: Dictionary = it
            if String(d["mode"]) == "belt":
                var pos: Vector2 = d["pos"]
                pos.x += _belt_speed() * delta
                pos.y = _belt_y()
                d["pos"] = pos
                _save_item(d)
                if pos.x > W - 46.0:
                    fallen.append(d)
        for it in fallen:
            var d2: Dictionary = it
            items.erase(d2)
            if selected_id == int(d2["id"]):
                selected_id = -1
            if state == "play":
                _burst(Vector2(W - 50, _belt_y() + 40), Color(0.95, 0.42, 0.38), 14)
                _lose_heart("%s fell off the belt!" % String(d2["name"]))
    var kept: Array = []
    for p in particles:
        var pd: Dictionary = p
        pd["t"] = float(pd["t"]) + delta
        var vel: Vector2 = pd["vel"]
        vel.y += 560.0 * delta
        pd["vel"] = vel
        var pos2: Vector2 = pd["pos"]
        pd["pos"] = pos2 + vel * delta
        if float(pd["t"]) < 0.95:
            kept.append(pd)
    particles = kept
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        press_start = p
        drag_moved = 0.0
        # tap a bin with a selected item?
        var bin_i: int = _bin_at(p)
        if bin_i >= 0 and selected_id >= 0:
            sort_item(selected_id, bin_i)
            return
        # pick up nearest item
        var best_id: int = -1
        var best_d: float = 96.0
        for it in items:
            var d: Dictionary = it
            var pos: Vector2 = d["pos"]
            var dist: float = p.distance_to(pos)
            if dist < best_d:
                best_d = dist
                best_id = int(d["id"])
        if best_id >= 0:
            drag_id = best_id
            var item: Dictionary = _item_by_id(best_id)
            item["mode"] = "drag"
            _save_item(item)
            _sfx("pop", 1.05)
    elif event is InputEventScreenDrag and drag_id >= 0:
        var p2: Vector2 = press_pos(event)
        drag_moved = maxf(drag_moved, p2.distance_to(press_start))
        var item2: Dictionary = _item_by_id(drag_id)
        if not item2.is_empty():
            item2["pos"] = p2
            _save_item(item2)
    elif is_release(event) and drag_id >= 0:
        var p3: Vector2 = press_pos(event)
        var bin_i2: int = _bin_at(p3)
        var iid: int = drag_id
        if bin_i2 >= 0:
            sort_item(iid, bin_i2)
        else:
            var item3: Dictionary = _item_by_id(iid)
            if not item3.is_empty():
                item3["mode"] = "belt"
                var pos3: Vector2 = item3["pos"]
                pos3.y = _belt_y()
                pos3.x = clampf(pos3.x, 70.0, W - 120.0)
                item3["pos"] = pos3
                _save_item(item3)
                if drag_moved < 24.0:
                    # a tap: select it, next tap a bin
                    selected_id = iid
                    msg = "%s selected - tap its bin!" % String(item3["name"])
                    msg_t = 2.0
                    _sfx("tap", 1.0)
                else:
                    _sfx("ui", 0.8)
            drag_id = -1

func smoke_exercise() -> Dictionary:
    if items.is_empty():
        _spawn_item()
    var item: Dictionary = items[0]
    var before: int = sorted_count
    var ok_sort: bool = sort_item(int(item["id"]), int(item["cat"]))
    return {"ok": ok_sort and sorted_count > before, "sorted": sorted_count,
        "name": String(item["name"])}

func _draw_item_shape(item: Dictionary) -> void:
    var pos: Vector2 = item["pos"]
    var cat: int = int(item["cat"])
    var col: Color = BIN_COLS[cat]
    var is_sel: bool = int(item["id"]) == selected_id or int(item["id"]) == drag_id
    if is_sel:
        ring(pos, 62.0 + sin(time * 6.0) * 4.0, Color(1.0, 0.90, 0.45), 5.0)
    circ(pos + Vector2(0, 46), 40, Color(0, 0, 0, 0.20))
    if cat == 0:
        # bottle / jar
        rr(Rect2(pos.x - 20, pos.y - 46, 40, 84), Color(0.55, 0.88, 0.62, 0.92), 12)
        rr(Rect2(pos.x - 10, pos.y - 66, 20, 24), Color(0.40, 0.78, 0.50), 6)
        rr(Rect2(pos.x - 14, pos.y - 74, 28, 12), Color(0.85, 0.40, 0.32), 4)
        rr(Rect2(pos.x - 13, pos.y - 34, 10, 58), Color(1, 1, 1, 0.55), 5)
    elif cat == 1:
        # paper sheet / box
        rr(Rect2(pos.x - 38, pos.y - 52, 76, 92), Color(0.97, 0.96, 0.92), 6)
        rr_outline(Rect2(pos.x - 38, pos.y - 52, 76, 92), Color(0.55, 0.62, 0.72), 6, 3)
        for i in range(4):
            draw_line(pos + Vector2(-26, -32 + float(i) * 18.0),
                pos + Vector2(26, -32 + float(i) * 18.0),
                Color(0.45, 0.58, 0.78), 5.0)
        var fold: PackedVector2Array = PackedVector2Array([
            pos + Vector2(38, -52), pos + Vector2(38, -28), pos + Vector2(14, -52)])
        draw_colored_polygon(fold, Color(0.80, 0.86, 0.95))
    elif cat == 2:
        # metal can
        rr(Rect2(pos.x - 30, pos.y - 48, 60, 88), Color(0.78, 0.82, 0.88), 10)
        circ(pos + Vector2(0, -48), 30, Color(0.88, 0.91, 0.95))
        ring(pos + Vector2(0, -48), 19, Color(0.60, 0.65, 0.72), 4.0)
        rr(Rect2(pos.x - 30, pos.y - 18, 60, 34), Color(0.98, 0.62, 0.28), 4)
        rr(Rect2(pos.x - 22, pos.y - 40, 10, 72), Color(1, 1, 1, 0.55), 5)
    else:
        # compost: apple core / leaves
        circ(pos + Vector2(-17, -16), 27, Color(0.92, 0.38, 0.34))
        circ(pos + Vector2(17, -16), 27, Color(0.92, 0.38, 0.34))
        circ(pos + Vector2(0, 16), 28, Color(0.88, 0.34, 0.30))
        draw_line(pos + Vector2(0, -38), pos + Vector2(6, -60),
            Color(0.45, 0.32, 0.18), 7.0)
        var leaf: PackedVector2Array = PackedVector2Array([
            pos + Vector2(6, -58), pos + Vector2(38, -70), pos + Vector2(30, -42)])
        draw_colored_polygon(leaf, Color(0.42, 0.80, 0.42))
    # name tag - category is never a guess
    var tag: Rect2 = Rect2(pos.x - 72, pos.y + 44, 144, 34)
    rr(tag, Color(0.10, 0.18, 0.16, 0.94), 10)
    rr_outline(tag, col, 10, 3)
    txt(String(item["name"]), pos.x, pos.y + 68, 21, Color.WHITE, 140)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.62, 0.84, 0.92), Color(0.82, 0.92, 0.90))
    # factory backdrop: windows, pipes, hanging lamps
    for i in range(5):
        var wx: float = 90.0 + float(i) * 262.0
        rr(Rect2(wx, top_pad + 34, 190, 130), Color(0.85, 0.93, 0.98, 0.75), 12)
        rr_outline(Rect2(wx, top_pad + 34, 190, 130), Color(0.45, 0.62, 0.72), 12, 4)
        draw_line(Vector2(wx + 95, top_pad + 34), Vector2(wx + 95, top_pad + 164),
            Color(0.45, 0.62, 0.72), 4.0)
    rr(Rect2(0, H - 220, W, 220), Color(0.55, 0.62, 0.60), 0)
    rr(Rect2(0, H - 220, W, 10), Color(0.65, 0.72, 0.70), 0)
    # conveyor belt
    var belt_y: float = _belt_y()
    rr(Rect2(24, belt_y + 34, W - 48, 64), Color(0.28, 0.30, 0.36), 16)
    rr(Rect2(24, belt_y + 34, W - 48, 16), Color(0.40, 0.44, 0.52), 8)
    var roller_x: float = 64.0 + fmod(time * _belt_speed(), 84.0)
    while roller_x < W - 50.0:
        circ(Vector2(roller_x, belt_y + 74), 15, Color(0.62, 0.67, 0.74))
        circ(Vector2(roller_x, belt_y + 74), 6, Color(0.32, 0.35, 0.42))
        roller_x += 84.0
    # danger zone at belt end
    rr(Rect2(W - 104, belt_y + 30, 58, 72), Color(0.95, 0.45, 0.35, 0.35), 10)
    txt("!", W - 75, belt_y + 80, 44, Color(0.92, 0.35, 0.28), 50)
    txt_left("IN >>", 36, belt_y - 86, 26, Color(0.18, 0.38, 0.32))
    # bins
    for i in range(4):
        var rect: Rect2 = _bin_rect(i)
        var col: Color = BIN_COLS[i]
        rr(Rect2(rect.position.x, rect.position.y + 6, rect.size.x, rect.size.y),
            Color(0, 0, 0, 0.25), 18)
        var body_col: Color = col
        if bin_flash == i:
            body_col = Color(0.55, 0.98, 0.60) if bin_flash_good else Color(0.95, 0.42, 0.38)
        rr(rect, body_col, 18)
        rr(Rect2(rect.position.x + 16, rect.position.y + 14, rect.size.x - 32, 34),
            Color(0.12, 0.16, 0.18, 0.85), 12)
        rr_outline(rect, Color(1, 1, 1, 0.75), 18, 4)
        txt(String(BIN_NAMES[i]), rect.get_center().x, rect.position.y + 104,
            42, Color.WHITE, rect.size.x - 16.0)
        var icon: Vector2 = Vector2(rect.get_center().x, rect.position.y + 138)
        if i == 0:
            rr(Rect2(icon.x - 11, icon.y - 20, 22, 38), Color(1, 1, 1, 0.9), 7)
            rr(Rect2(icon.x - 6, icon.y - 30, 12, 12), Color(1, 1, 1, 0.9), 3)
        elif i == 1:
            rr(Rect2(icon.x - 20, icon.y - 24, 40, 44), Color(1, 1, 1, 0.92), 4)
            draw_line(icon + Vector2(-12, -10), icon + Vector2(12, -10), col, 4.0)
            draw_line(icon + Vector2(-12, 2), icon + Vector2(12, 2), col, 4.0)
        elif i == 2:
            rr(Rect2(icon.x - 16, icon.y - 22, 32, 42), Color(1, 1, 1, 0.92), 7)
            circ(icon + Vector2(0, -22), 16, Color(1, 1, 1, 0.92))
        else:
            circ(icon + Vector2(-9, -4), 15, Color(1, 1, 1, 0.92))
            circ(icon + Vector2(9, -4), 15, Color(1, 1, 1, 0.92))
            circ(icon + Vector2(0, 10), 15, Color(1, 1, 1, 0.92))
    # items (dragged one on top)
    for it in items:
        var d: Dictionary = it
        if String(d["mode"]) != "drag":
            _draw_item_shape(d)
    for it in items:
        var d2: Dictionary = it
        if String(d2["mode"]) == "drag":
            _draw_item_shape(d2)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(W * 0.5 - 370, top_pad - 64, 740, 48)
    rr(pill, Color(0.10, 0.28, 0.22, 0.94), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Drag items to bins - or tap item, then tap bin."
    txt(line, W * 0.5, top_pad - 33, 26, Color.WHITE, 720)
