extends "res://scripts/game_base.gd"
## Farm Field Seasons — portrait farming sim. Four fields and a
## year that keeps turning: SPRING, SUMMER, AUTUMN, WINTER, about
## 25 seconds each. Tap an empty field to plant the season's crop,
## tap the sprouts to water them (dry crops do not grow), and tap
## a golden field to harvest. Watered crops ripen in about 10
## seconds. Harvest 10 crops before winter ends to win; if the
## year runs out first, the farm goes hungry.

const QUOTA: int = 10
const SEASON_LEN: float = 25.0
const GROW_TIME: float = 10.0
const SEASON_NAMES: Array = ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const CROP_NAMES: Array = ["CARROTS", "CORN", "PUMPKINS", "CABBAGES"]
const SKY_TOP: Array = [
    Color(0.55, 0.82, 0.95), Color(0.38, 0.74, 0.98),
    Color(0.92, 0.70, 0.48), Color(0.72, 0.80, 0.92),
]
const SKY_BOT: Array = [
    Color(0.82, 0.94, 0.80), Color(0.78, 0.92, 0.70),
    Color(0.96, 0.80, 0.58), Color(0.92, 0.94, 0.98),
]
const CROP_COLS: Array = [
    Color(0.96, 0.55, 0.24), Color(0.99, 0.82, 0.30),
    Color(0.94, 0.52, 0.20), Color(0.52, 0.84, 0.52),
]

var fields: Array = []  # {state, growth, watered, crop, splash_t}
var season_idx: int = 0
var season_t: float = 0.0
var harvested: int = 0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Farm Field Seasons",
        "tagline": "Plant, water, harvest - beat the winter!",
        "howto": ["Tap an empty field to plant the season's crop.",
            "Tap sprouts to water them - dry crops won't grow.",
            "Tap a golden field to harvest it.",
            "Harvest 10 before winter ends to win!"],
        "bg": Color(0.30, 0.55, 0.30), "accent": Color(0.99, 0.82, 0.35),
        "accent2": Color(0.55, 0.92, 0.60)}

func start_game() -> void:
    fields = []
    for i in range(4):
        fields.append({"state": "empty", "growth": 0.0,
            "watered": false, "crop": 0, "splash_t": 0.0})
    season_idx = 0
    season_t = 0.0
    harvested = 0
    state = "play"
    particles = []
    msg = "Spring! Tap a field to plant carrots."
    msg_t = 3.6
    _update_hud()

func _field_rect(i: int) -> Rect2:
    var fw: float = (W - 96.0) * 0.5
    var fh: float = (H - top_pad - 440.0) * 0.5
    var x: float = 36.0 + float(i % 2) * (fw + 24.0)
    var y: float = top_pad + 128.0 + float(i / 2) * (fh + 22.0)
    return Rect2(x, y, fw, fh)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("HARVEST %d/%d   %s" % [harvested, QUOTA,
            String(SEASON_NAMES[mini(season_idx, 3)])])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-200, 200),
            rng.randf_range(-340, -80)), "t": 0.0, "col": col})

func tap_field(i: int) -> bool:
    if state != "play" or i < 0 or i >= fields.size():
        return false
    var f: Dictionary = fields[i]
    var rect: Rect2 = _field_rect(i)
    var fstate: String = String(f["state"])
    if fstate == "empty":
        f["state"] = "growing"
        f["growth"] = 0.0
        f["watered"] = false
        f["crop"] = season_idx
        fields[i] = f
        _sfx("tap", 0.85)
        _burst(rect.get_center(), Color(0.62, 0.44, 0.28), 10)
        msg = "%s planted - tap again to water!" \
            % String(CROP_NAMES[season_idx])
        msg_t = 2.4
        return true
    if fstate == "growing":
        if bool(f["watered"]):
            msg = "Already watered - let it grow!"
            msg_t = 1.8
            _sfx("ui", 0.8)
            return false
        f["watered"] = true
        f["splash_t"] = 0.8
        fields[i] = f
        _sfx("tap", 1.3)
        _burst(rect.get_center() + Vector2(0, -40),
            Color(0.45, 0.75, 0.98), 18)
        msg = "Watered! Golden means ready to harvest."
        msg_t = 2.2
        return true
    # ready: harvest
    f["state"] = "empty"
    f["growth"] = 0.0
    f["watered"] = false
    fields[i] = f
    harvested += 1
    var gained: int = 100
    if ctx != null:
        ctx.add_score(gained)
    var ccol: Color = CROP_COLS[int(f["crop"])]
    _burst(rect.get_center(), ccol, 20)
    _burst(rect.get_center(), Color(0.99, 0.85, 0.40), 12)
    _sfx("coin", 1.0 + float(mini(harvested, 9)) * 0.04)
    msg = "%s harvested! +%d  (%d/%d)" % [String(CROP_NAMES[int(f["crop"])]),
        gained, harvested, QUOTA]
    msg_t = 2.6
    _update_hud()
    if harvested >= QUOTA:
        state = "over"
        _sfx("win")
        if ctx != null:
            ctx.add_score(300)
            ctx.end_game(true, "BUMPER YEAR - 10 CROPS HARVESTED!")
    return true

func _advance_season() -> void:
    season_idx += 1
    season_t = 0.0
    if season_idx > 3:
        if state == "play":
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false,
                    "WINTER ENDED - ONLY %d OF %d HARVESTED"
                    % [harvested, QUOTA])
        return
    _sfx("ui", 1.15)
    msg = "%s is here - now planting %s!" % [String(SEASON_NAMES[season_idx]),
        String(CROP_NAMES[season_idx]).to_lower()]
    msg_t = 3.0
    _update_hud()

func _step(dt: float) -> void:
    if msg_t > 0.0:
        msg_t -= dt
    if state == "play":
        season_t += dt
        if season_t >= SEASON_LEN:
            _advance_season()
        for i in range(fields.size()):
            var f: Dictionary = fields[i]
            if float(f["splash_t"]) > 0.0:
                f["splash_t"] = float(f["splash_t"]) - dt
            if String(f["state"]) == "growing" and bool(f["watered"]):
                f["growth"] = float(f["growth"]) + dt / GROW_TIME
                if float(f["growth"]) >= 1.0:
                    f["growth"] = 1.0
                    f["state"] = "ready"
                    _sfx("coin", 1.45)
                    msg = "%s are golden - tap to harvest!" \
                        % String(CROP_NAMES[int(f["crop"])])
                    msg_t = 2.4
            fields[i] = f
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + dt
        var vel: Vector2 = d["vel"]
        vel.y += 520.0 * dt
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * dt
        if float(d["t"]) < 0.9:
            kept.append(d)
    particles = kept

func process_game(delta: float) -> void:
    time += delta
    # split big deltas so seasons and growth stay exact even when
    # a caller steps a whole second (or more) at once
    var remaining: float = delta
    while remaining > 0.0:
        var dt: float = minf(remaining, 0.25)
        _step(dt)
        remaining -= dt
    queue_redraw()

func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(fields.size()):
            if _field_rect(i).grow(6.0).has_point(p):
                tap_field(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = harvested
    var planted: bool = tap_field(0)
    var watered: bool = tap_field(0)
    var guard: int = 0
    while String(fields[0]["state"]) != "ready" and guard < 40:
        process_game(1.0)
        guard += 1
    var picked: bool = tap_field(0)
    return {"ok": planted and watered and picked and harvested > before,
        "harvested": harvested, "season": season_idx}

func _draw_crop(crop: int, center: Vector2, growth: float,
        ready: bool) -> void:
    var s: float = 0.45 + growth * 0.75
    if ready:
        s = 1.25 + sin(time * 5.0 + center.x) * 0.06
    # stem and leaves for every crop
    draw_line(center + Vector2(0, 26) * s, center + Vector2(0, -14) * s,
        Color(0.30, 0.66, 0.32), 7.0 * s)
    for side_i in range(2):
        var side: float = -1.0 if side_i == 0 else 1.0
        var leaf: PackedVector2Array = PackedVector2Array([
            center + Vector2(0, 2) * s,
            center + Vector2(side * 30, -16) * s,
            center + Vector2(side * 34, 8) * s])
        draw_colored_polygon(leaf, Color(0.40, 0.80, 0.40))
    if growth < 0.35:
        return
    if crop == 0:
        # carrot shoulders poking out of the soil
        var body: PackedVector2Array = PackedVector2Array([
            center + Vector2(-17, 12) * s, center + Vector2(17, 12) * s,
            center + Vector2(0, 52) * s])
        draw_colored_polygon(body, Color(0.96, 0.55, 0.24))
        draw_line(center + Vector2(-10, 26) * s,
            center + Vector2(8, 26) * s, Color(0.80, 0.40, 0.16), 4.0 * s)
    elif crop == 1:
        # corn cob
        rr(Rect2(center.x - 14 * s, center.y - 52 * s, 28 * s, 58 * s),
            Color(0.99, 0.82, 0.30), int(13.0 * s))
        for r in range(4):
            for c in range(3):
                circ(center + Vector2(float(c - 1) * 9.0,
                    -40.0 + float(r) * 13.0) * s, 3.6 * s,
                    Color(0.92, 0.66, 0.18))
        var husk: PackedVector2Array = PackedVector2Array([
            center + Vector2(-14, 4) * s, center + Vector2(-32, -30) * s,
            center + Vector2(-6, -18) * s])
        draw_colored_polygon(husk, Color(0.42, 0.78, 0.42))
    elif crop == 2:
        # pumpkin
        circ(center + Vector2(0, 22) * s, 30 * s, Color(0.94, 0.52, 0.20))
        circ(center + Vector2(-18, 22) * s, 21 * s, Color(0.90, 0.46, 0.17))
        circ(center + Vector2(18, 22) * s, 21 * s, Color(0.90, 0.46, 0.17))
        draw_line(center + Vector2(0, -4) * s, center + Vector2(4, -20) * s,
            Color(0.34, 0.58, 0.28), 8.0 * s)
    else:
        # cabbage
        circ(center + Vector2(0, 20) * s, 29 * s, Color(0.52, 0.84, 0.52))
        circ(center + Vector2(-16, 26) * s, 19 * s, Color(0.42, 0.74, 0.44))
        circ(center + Vector2(16, 26) * s, 19 * s, Color(0.42, 0.74, 0.44))
        draw_arc(center + Vector2(0, 20) * s, 17.0 * s, PI, TAU, 20,
            Color(0.70, 0.94, 0.66), 5.0 * s, true)

func _draw_field(i: int) -> void:
    var f: Dictionary = fields[i]
    var rect: Rect2 = _field_rect(i)
    var fstate: String = String(f["state"])
    var growth: float = float(f["growth"])
    var watered: bool = bool(f["watered"])
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x,
        rect.size.y), Color(0, 0, 0, 0.28), 20)
    var soil: Color = Color(0.55, 0.40, 0.26)
    if fstate != "empty" and watered:
        soil = Color(0.42, 0.30, 0.20)
    if fstate == "ready":
        var glow: float = 0.82 + sin(time * 5.0 + float(i)) * 0.18
        soil = Color(0.98 * glow, 0.78 * glow, 0.30)
    rr(rect, soil, 20)
    # furrows
    for r in range(4):
        var fy: float = rect.position.y + 52.0 + float(r) * (rect.size.y - 110.0) / 3.0
        draw_line(Vector2(rect.position.x + 24, fy),
            Vector2(rect.position.x + rect.size.x - 24, fy),
            Color(0, 0, 0, 0.22), 9.0)
    rr_outline(rect, Color(0.36, 0.26, 0.16), 20, 4)
    if fstate == "ready":
        rr_outline(rect.grow(5.0), Color(0.99, 0.88, 0.40), 22, 6)
    # dry cracks on unwatered crops
    if fstate == "growing" and not watered:
        for k in range(5):
            var cx: float = rect.position.x + 50.0 + float(k) * 52.0
            var cy: float = rect.position.y + rect.size.y - 74.0 + float(k % 2) * 26.0
            draw_line(Vector2(cx, cy), Vector2(cx + 22, cy + 12),
                Color(0.30, 0.20, 0.12), 4.0)
            draw_line(Vector2(cx + 22, cy + 12), Vector2(cx + 14, cy + 30),
                Color(0.30, 0.20, 0.12), 4.0)
            draw_line(Vector2(cx + 22, cy + 12), Vector2(cx + 40, cy + 8),
                Color(0.30, 0.20, 0.12), 4.0)
    # crop rows
    if fstate != "empty":
        for r in range(2):
            for c in range(3):
                var cp: Vector2 = Vector2(
                    rect.position.x + rect.size.x * (0.24 + float(c) * 0.26),
                    rect.position.y + rect.size.y * (0.36 + float(r) * 0.30))
                _draw_crop(int(f["crop"]), cp, growth, fstate == "ready")
        if fstate == "ready":
            star(rect.position + Vector2(44, 48), 17, Color(0.99, 0.90, 0.45))
            star(rect.position + Vector2(rect.size.x - 44, 60), 13,
                Color(1, 1, 1, 0.9))
    # watering splash
    if float(f["splash_t"]) > 0.0:
        for k in range(9):
            var dx: float = rect.position.x + 36.0 + float(k) * (rect.size.x - 72.0) / 8.0
            var dy: float = rect.position.y + 30.0 + fmod(time * 260.0 + float(k) * 37.0, 90.0)
            circ(Vector2(dx, dy), 6, Color(0.50, 0.80, 1.0, 0.9))
    # label + progress
    var label: String = "TAP: PLANT " + String(CROP_NAMES[season_idx])
    var lcol: Color = Color(1, 1, 1)
    if fstate == "growing" and not watered:
        label = "DRY! TAP: WATER"
        lcol = Color(0.72, 0.88, 1.0)
    elif fstate == "growing":
        label = "GROWING %d%%" % int(growth * 100.0)
    elif fstate == "ready":
        label = "GOLDEN! TAP: HARVEST"
        lcol = Color(0.45, 0.30, 0.05)
    txt(label, rect.get_center().x, rect.position.y + 40, 27, lcol,
        rect.size.x - 24.0)
    if fstate != "empty":
        var bar: Rect2 = Rect2(rect.position.x + 26,
            rect.position.y + rect.size.y - 40, rect.size.x - 52, 18)
        rr(bar, Color(0, 0, 0, 0.38), 8)
        if growth > 0.01:
            var bcol: Color = Color(0.55, 0.92, 0.55)
            if fstate == "ready":
                bcol = Color(0.99, 0.85, 0.35)
            elif not watered:
                bcol = Color(0.92, 0.55, 0.40)
            rr(Rect2(bar.position.x, bar.position.y, bar.size.x * growth,
                bar.size.y), bcol, 8)

func _draw_banner() -> void:
    var idx: int = mini(season_idx, 3)
    var banner: Rect2 = Rect2(36, top_pad + 14, W - 72, 96)
    var cols: Array = [Color(0.42, 0.78, 0.48), Color(0.98, 0.72, 0.26),
        Color(0.90, 0.52, 0.26), Color(0.62, 0.76, 0.94)]
    var bcol: Color = cols[idx]
    rr(Rect2(banner.position.x, banner.position.y + 6, banner.size.x,
        banner.size.y), Color(0, 0, 0, 0.28), 20)
    rr(banner, bcol, 20)
    rr_outline(banner, Color(1, 1, 1, 0.9), 20, 4)
    txt(String(SEASON_NAMES[idx]), W * 0.5 - 90, banner.position.y + 62,
        46, Color.WHITE, 340)
    txt("planting " + String(CROP_NAMES[idx]).to_lower(), W * 0.5 + 150,
        banner.position.y + 58, 27, Color(1, 1, 1, 0.95), 300)
    # season progress: 4 segments, current one filling
    for k in range(4):
        var seg: Rect2 = Rect2(banner.position.x + 26.0 + float(k) * (banner.size.x - 52.0) / 4.0, banner.position.y + 74,
            (banner.size.x - 52.0) / 4.0 - 10.0, 12)
        rr(seg, Color(0, 0, 0, 0.28), 6)
        var fill: float = 0.0
        if k < season_idx:
            fill = 1.0
        elif k == season_idx:
            fill = clampf(season_t / SEASON_LEN, 0.0, 1.0)
        if fill > 0.01:
            rr(Rect2(seg.position.x, seg.position.y, seg.size.x * fill,
                seg.size.y), Color.WHITE, 6)

func _draw() -> void:
    if ctx == null:
        return
    var idx: int = mini(season_idx, 3)
    var top: Color = SKY_TOP[idx]
    var bot: Color = SKY_BOT[idx]
    grad_bg(top, bot)
    # sun (pale in winter), drifting clouds
    var sun_col: Color = Color(0.99, 0.88, 0.45)
    if idx == 3:
        sun_col = Color(0.94, 0.94, 0.90)
    circ(Vector2(W - 84, top_pad + 158), 34, sun_col)
    for k in range(3):
        var cx: float = fmod(90.0 + float(k) * 260.0 + time * 14.0,
            W + 160.0) - 80.0
        var cy: float = top_pad + 140.0 + float(k % 2) * 26.0
        circ(Vector2(cx, cy), 24, Color(1, 1, 1, 0.85))
        circ(Vector2(cx + 30, cy + 6), 18, Color(1, 1, 1, 0.85))
        circ(Vector2(cx - 30, cy + 7), 17, Color(1, 1, 1, 0.85))
    # falling leaves in autumn, snow in winter, petals in spring
    if idx != 1:
        for k in range(16):
            var fx: float = fmod(float(k) * 97.0 + time * 30.0, W)
            var fy: float = top_pad + fmod(float(k) * 149.0 + time * (46.0 + float(k % 4) * 12.0), H - top_pad - 140.0)
            var fcol: Color = Color(0.98, 0.80, 0.86, 0.85)
            if idx == 2:
                fcol = Color(0.94, 0.58, 0.26, 0.9)
            elif idx == 3:
                fcol = Color(1, 1, 1, 0.95)
            circ(Vector2(fx, fy), 5.0 if idx == 3 else 7.0, fcol)
    _draw_banner()
    for i in range(fields.size()):
        _draw_field(i)
    # harvest tally baskets
    var tally_y: float = H - 232.0
    txt("HARVESTED", W * 0.5, tally_y, 28, Color(0.24, 0.42, 0.22), 320)
    for k in range(QUOTA):
        var px: float = W * 0.5 + (float(k) - 4.5) * 58.0
        var got: bool = k < harvested
        var bcol2: Color = Color(0.72, 0.50, 0.30) if got \
            else Color(1, 1, 1, 0.35)
        var basket: PackedVector2Array = PackedVector2Array([
            Vector2(px - 20, tally_y + 14), Vector2(px + 20, tally_y + 14),
            Vector2(px + 14, tally_y + 42), Vector2(px - 14, tally_y + 42)])
        draw_colored_polygon(basket, bcol2)
        if got:
            circ(Vector2(px - 9, tally_y + 10), 10, Color(0.96, 0.55, 0.24))
            circ(Vector2(px + 9, tally_y + 10), 10, Color(0.99, 0.82, 0.30))
            circ(Vector2(px, tally_y + 2), 10, Color(0.52, 0.84, 0.52))
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 58)
    rr(pill, Color(0.16, 0.36, 0.18, 0.96), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Plant, water, then harvest the golden fields."
    txt(line, W * 0.5, H - 70, 26, Color.WHITE, W - 100.0)
