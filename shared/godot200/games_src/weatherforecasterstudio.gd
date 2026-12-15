extends "res://scripts/game_base.gd"
## Weather Forecaster Studio — portrait deduction simulation. Each of
## 10 rounds shows a weather chart (pressure trend, clouds, wind,
## temperature) and four forecast buttons. Cases are generated from
## the rule table, so exactly one forecast is correct by construction:
##   falling pressure + thick clouds          -> RAIN
##   falling + thick clouds + strong wind     -> STORM
##   rising/steady + clear/scattered clouds   -> SUNNY
##   cold (<=1C) + falling + clouds           -> SNOW
## Get at least 7 of 10 right to win the studio shift.

const ROUNDS: int = 10
const PASS_MARK: int = 7
const ANSWERS: Array = ["SUNNY", "RAIN", "STORM", "SNOW"]
const ANSWER_COLS: Array = [
    Color(0.98, 0.74, 0.24), Color(0.34, 0.58, 0.96),
    Color(0.48, 0.40, 0.78), Color(0.55, 0.80, 0.96),
]
const WHY: Array = [
    "Rising/steady pressure and light cloud means SUNNY.",
    "Falling pressure with thick cloud means RAIN.",
    "Falling pressure, thick cloud, strong wind: STORM!",
    "Cold air, falling pressure and cloud means SNOW.",
]

var round_i: int = 0          # 0-based current round
var correct_count: int = 0
var streak: int = 0
var deck: Array = []          # answer index per round, shuffled mix
var correct_idx: int = 0
var pressure_trend: String = "steady"   # rising | falling | steady
var pressure_hpa: int = 1018
var cloud: String = "clear"             # clear | scattered | thick
var wind: String = "calm"               # calm | breezy | strong
var temp_c: int = 20
var state: String = "play"    # play | feedback | over
var feedback_t: float = 0.0
var picked: int = -1
var last_right: bool = false
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Weather Forecaster Studio",
        "tagline": "Read the charts and call the weather!",
        "howto": ["Falling pressure + thick clouds = RAIN.",
            "Add strong wind and it becomes a STORM.",
            "Rising/steady + clear or scattered = SUNNY.",
            "Cold (1C or less) + falling + clouds = SNOW. 7/10 wins!"],
        "bg": Color(0.14, 0.24, 0.44), "accent": Color(0.99, 0.80, 0.35),
        "accent2": Color(0.55, 0.85, 1.0)}

func start_game() -> void:
    round_i = 0
    correct_count = 0
    streak = 0
    state = "play"
    picked = -1
    particles = []
    deck = [0, 1, 2, 3, 0, 1, 2, 3, 0, 1]
    # Fisher-Yates shuffle so every shift mixes all four forecasts
    for i in range(deck.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp: int = int(deck[i])
        deck[i] = deck[j]
        deck[j] = tmp
    _make_case()
    msg = "Read the chart, then tap your forecast!"
    msg_t = 3.2
    _update_hud()

func _make_case() -> void:
    correct_idx = int(deck[round_i])
    picked = -1
    if correct_idx == 0:
        # SUNNY: rising/steady, clear/scattered, never strong wind, mild/warm
        pressure_trend = "rising" if rng.randi_range(0, 1) == 0 else "steady"
        pressure_hpa = rng.randi_range(1018, 1034)
        cloud = "clear" if rng.randi_range(0, 1) == 0 else "scattered"
        wind = "calm" if rng.randi_range(0, 1) == 0 else "breezy"
        temp_c = rng.randi_range(11, 29)
    elif correct_idx == 1:
        # RAIN: falling, thick, calm/breezy (strong would make it a storm)
        pressure_trend = "falling"
        pressure_hpa = rng.randi_range(1002, 1013)
        cloud = "thick"
        wind = "calm" if rng.randi_range(0, 1) == 0 else "breezy"
        temp_c = rng.randi_range(6, 18)
    elif correct_idx == 2:
        # STORM: falling fast, thick, strong wind, above freezing
        pressure_trend = "falling"
        pressure_hpa = rng.randi_range(984, 1000)
        cloud = "thick"
        wind = "strong"
        temp_c = rng.randi_range(8, 23)
    else:
        # SNOW: cold, falling, thick cloud
        pressure_trend = "falling"
        pressure_hpa = rng.randi_range(1000, 1013)
        cloud = "thick"
        wind = "calm" if rng.randi_range(0, 1) == 0 else "breezy"
        temp_c = rng.randi_range(-7, 1)

func _button_rect(i: int) -> Rect2:
    var bw: float = (W - 108.0) * 0.5
    var bh: float = 128.0
    var x: float = 40.0 + float(i % 2) * (bw + 28.0)
    var y: float = H - 470.0 + float(i / 2) * (bh + 26.0)
    return Rect2(x, y, bw, bh)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("ROUND %d/%d   CORRECT %d   STREAK %d" % [
            mini(round_i + 1, ROUNDS), ROUNDS, correct_count, streak])

func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)

func _burst(p: Vector2, col: Color, n: int) -> void:
    for i in range(n):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-210, 210),
            rng.randf_range(-340, -70)), "t": 0.0, "col": col})

func answer(i: int) -> bool:
    if state != "play" or i < 0 or i > 3:
        return false
    picked = i
    last_right = i == correct_idx
    var rect: Rect2 = _button_rect(i)
    if last_right:
        correct_count += 1
        streak += 1
        var pts: int = 100 + mini(streak - 1, 5) * 20
        if ctx != null:
            ctx.add_score(pts)
        _burst(rect.get_center(), Color(0.55, 0.98, 0.60), 24)
        _sfx("good", 1.0 + float(mini(streak, 6)) * 0.04)
        msg = "Correct! +%d  %s" % [pts, String(WHY[correct_idx])]
    else:
        streak = 0
        _burst(rect.get_center(), Color(0.96, 0.42, 0.36), 14)
        _sfx("bad", 0.9)
        msg = "It was %s. %s" % [String(ANSWERS[correct_idx]),
            String(WHY[correct_idx])]
    msg_t = 3.0
    state = "feedback"
    feedback_t = 2.0
    _update_hud()
    return last_right

func _next_round() -> void:
    round_i += 1
    if round_i >= ROUNDS:
        state = "over"
        if correct_count >= PASS_MARK:
            _sfx("win")
            if ctx != null:
                ctx.add_score(correct_count * 30)
                ctx.end_game(true, "TOP FORECASTER - %d/%d CORRECT!" % [
                    correct_count, ROUNDS])
        else:
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "%d/%d - THE STUDIO NEEDS %d" % [
                    correct_count, ROUNDS, PASS_MARK])
        return
    state = "play"
    _make_case()
    msg = "Round %d - what is tomorrow bringing?" % (round_i + 1)
    msg_t = 2.4
    _update_hud()

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "feedback":
        feedback_t -= delta
        if feedback_t <= 0.0:
            _next_round()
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
        for i in range(4):
            if _button_rect(i).grow(8.0).has_point(p):
                answer(i)
                return

func smoke_exercise() -> Dictionary:
    var before_round: int = round_i
    var before_correct: int = correct_count
    var right: bool = answer(correct_idx)
    var steps: int = 0
    while round_i <= before_round and state != "over" and steps < 60:
        process_game(0.1)
        steps += 1
    return {"ok": right and correct_count > before_correct
        and (round_i > before_round or state == "over"),
        "correct": correct_count, "round": round_i + 1}

func _draw_cloud_icon(center: Vector2, scale: float, col: Color) -> void:
    circ(center + Vector2(-34, 8) * scale, 26.0 * scale, col)
    circ(center + Vector2(0, -10) * scale, 34.0 * scale, col)
    circ(center + Vector2(36, 8) * scale, 27.0 * scale, col)
    rr(Rect2(center.x - 56.0 * scale, center.y + 2.0 * scale,
        112.0 * scale, 30.0 * scale), col, int(14.0 * scale))

func _draw_answer_icon(i: int, center: Vector2) -> void:
    if i == 0:
        circ(center, 24, Color(0.99, 0.88, 0.40))
        for k in range(8):
            var ang: float = float(k) * TAU / 8.0 + time * 0.4
            draw_line(center + Vector2(cos(ang), sin(ang)) * 32.0,
                center + Vector2(cos(ang), sin(ang)) * 44.0,
                Color(0.99, 0.80, 0.30), 6.0)
    elif i == 1:
        _draw_cloud_icon(center + Vector2(0, -14), 0.72, Color.WHITE)
        for k in range(3):
            var rx: float = center.x - 26.0 + float(k) * 26.0
            draw_line(Vector2(rx, center.y + 18), Vector2(rx - 8, center.y + 40),
                Color(0.65, 0.85, 1.0), 6.0)
    elif i == 2:
        _draw_cloud_icon(center + Vector2(0, -16), 0.72, Color(0.82, 0.80, 0.92))
        var bolt: PackedVector2Array = PackedVector2Array([
            center + Vector2(6, 6), center + Vector2(-14, 34),
            center + Vector2(0, 34), center + Vector2(-8, 56),
            center + Vector2(18, 26), center + Vector2(3, 26)])
        draw_colored_polygon(bolt, Color(0.99, 0.85, 0.30))
    else:
        _draw_cloud_icon(center + Vector2(0, -16), 0.72, Color.WHITE)
        for k in range(3):
            var sx: float = center.x - 28.0 + float(k) * 28.0
            star(Vector2(sx, center.y + 30), 13, Color(0.85, 0.94, 1.0))

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.20, 0.34, 0.58), Color(0.38, 0.56, 0.80))
    # studio backdrop: window with sky, desk line
    rr(Rect2(36, top_pad + 18, W - 72, 150), Color(0.62, 0.82, 0.96), 18)
    rr_outline(Rect2(36, top_pad + 18, W - 72, 150), Color(0.24, 0.38, 0.58), 18, 5)
    circ(Vector2(W - 150, top_pad + 70), 32, Color(0.99, 0.88, 0.42))
    _draw_cloud_icon(Vector2(160, top_pad + 84), 0.8, Color(1, 1, 1, 0.92))
    _draw_cloud_icon(Vector2(W * 0.52, top_pad + 118), 0.62, Color(1, 1, 1, 0.80))
    txt("TOMORROW'S CHART", W * 0.5, top_pad + 52, 30, Color(0.16, 0.28, 0.48),
        W - 140.0)
    # chart panel: four readings
    var panel: Rect2 = Rect2(40, top_pad + 192, W - 80, 452)
    rr(Rect2(panel.position.x, panel.position.y + 8, panel.size.x, panel.size.y),
        Color(0, 0, 0, 0.28), 22)
    rr(panel, Color(0.97, 0.97, 0.95), 22)
    rr_outline(panel, Color(0.30, 0.46, 0.68), 22, 4)
    var row_h: float = panel.size.y / 4.0
    for i in range(1, 4):
        draw_line(Vector2(panel.position.x + 24, panel.position.y + row_h * float(i)),
            Vector2(panel.position.x + panel.size.x - 24,
                panel.position.y + row_h * float(i)),
            Color(0.82, 0.86, 0.92), 3.0)
    var label_x: float = panel.position.x + 34.0
    var value_x: float = panel.position.x + panel.size.x - 210.0
    # pressure row with sparkline
    var y0: float = panel.position.y + row_h * 0.5
    txt_left("PRESSURE", label_x, y0 - 8, 30, Color(0.30, 0.40, 0.56))
    txt_left("%d hPa" % pressure_hpa, label_x, y0 + 36, 34, Color(0.16, 0.24, 0.40))
    var spark: PackedVector2Array = PackedVector2Array()
    for k in range(7):
        var sx: float = value_x - 60.0 + float(k) * 30.0
        var base_y: float = y0 + 26.0
        var off: float = 0.0
        if pressure_trend == "rising":
            off = -float(k) * 9.0
        elif pressure_trend == "falling":
            off = float(k) * 9.0 - 54.0
        else:
            off = -27.0 + sin(float(k) * 1.8) * 5.0
        spark.append(Vector2(sx, base_y + off))
    draw_polyline(spark, Color(0.34, 0.58, 0.96), 6.0, true)
    var trend_col: Color = Color(0.30, 0.72, 0.40)
    var trend_txt: String = "RISING ^"
    if pressure_trend == "falling":
        trend_col = Color(0.90, 0.42, 0.36)
        trend_txt = "FALLING v"
    elif pressure_trend == "steady":
        trend_col = Color(0.55, 0.58, 0.66)
        trend_txt = "STEADY -"
    txt(trend_txt, value_x + 62, y0 - 26, 32, trend_col, 240)
    # cloud row
    var y1: float = panel.position.y + row_h * 1.5
    txt_left("CLOUDS", label_x, y1 - 8, 30, Color(0.30, 0.40, 0.56))
    var cloud_txt: String = "CLEAR"
    if cloud == "scattered":
        cloud_txt = "SCATTERED"
    elif cloud == "thick":
        cloud_txt = "THICK STORM CLOUDS"
    txt_left(cloud_txt, label_x, y1 + 36, 32, Color(0.16, 0.24, 0.40))
    if cloud == "clear":
        circ(Vector2(value_x + 62, y1), 30, Color(0.99, 0.85, 0.35))
        for k in range(8):
            var ang: float = float(k) * TAU / 8.0 + time * 0.3
            draw_line(Vector2(value_x + 62, y1) + Vector2(cos(ang), sin(ang)) * 40.0,
                Vector2(value_x + 62, y1) + Vector2(cos(ang), sin(ang)) * 54.0,
                Color(0.98, 0.74, 0.24), 6.0)
    elif cloud == "scattered":
        _draw_cloud_icon(Vector2(value_x + 10, y1 - 8), 0.62, Color(0.92, 0.95, 1.0))
        _draw_cloud_icon(Vector2(value_x + 118, y1 + 16), 0.5, Color(0.88, 0.92, 0.98))
    else:
        _draw_cloud_icon(Vector2(value_x + 62, y1 - 6), 1.05, Color(0.42, 0.46, 0.58))
        _draw_cloud_icon(Vector2(value_x + 62, y1 + 22), 0.85, Color(0.34, 0.38, 0.50))
    # wind row
    var y2: float = panel.position.y + row_h * 2.5
    txt_left("WIND", label_x, y2 - 8, 30, Color(0.30, 0.40, 0.56))
    var wind_txt: String = "CALM"
    if wind == "breezy":
        wind_txt = "BREEZY"
    elif wind == "strong":
        wind_txt = "STRONG"
    txt_left(wind_txt, label_x, y2 + 36, 34, Color(0.16, 0.24, 0.40))
    var lines: int = 1
    if wind == "breezy":
        lines = 2
    elif wind == "strong":
        lines = 4
    for k in range(lines):
        var wy: float = y2 - 28.0 + float(k) * 22.0
        var wob: float = sin(time * 6.0 + float(k) * 1.4) * (4.0 + float(lines) * 3.0)
        draw_line(Vector2(value_x - 40, wy + wob), Vector2(value_x + 130, wy - wob),
            Color(0.45, 0.68, 0.92), 7.0)
        draw_arc(Vector2(value_x + 142, wy - wob), 12.0, -PI * 0.5, PI * 0.9, 20,
            Color(0.45, 0.68, 0.92), 6.0, true)
    # temperature row with thermometer
    var y3: float = panel.position.y + row_h * 3.5
    txt_left("TEMPERATURE", label_x, y3 - 8, 30, Color(0.30, 0.40, 0.56))
    var temp_col: Color = Color(0.90, 0.45, 0.30) if temp_c > 1 else Color(0.30, 0.55, 0.96)
    txt_left("%d C" % temp_c, label_x, y3 + 38, 40, temp_col)
    if temp_c <= 1:
        txt_left("(freezing!)", label_x + 130, y3 + 38, 28, Color(0.30, 0.55, 0.96))
    var therm_x: float = value_x + 62.0
    rr(Rect2(therm_x - 13, y3 - 44, 26, 78), Color(0.90, 0.92, 0.96), 12)
    rr_outline(Rect2(therm_x - 13, y3 - 44, 26, 78), Color(0.55, 0.60, 0.70), 12, 3)
    var fill_frac: float = clampf((float(temp_c) + 10.0) / 42.0, 0.06, 1.0)
    rr(Rect2(therm_x - 7, y3 + 30.0 - 68.0 * fill_frac, 14, 68.0 * fill_frac),
        temp_col, 7)
    circ(Vector2(therm_x, y3 + 40), 20, temp_col)
    ring(Vector2(therm_x, y3 + 40), 20, Color(0.55, 0.60, 0.70), 3.0)
    # forecast buttons
    for i in range(4):
        var rect: Rect2 = _button_rect(i)
        var col: Color = ANSWER_COLS[i]
        var body: Color = col
        if state == "feedback":
            if i == correct_idx:
                body = Color(0.40, 0.88, 0.48)
            elif i == picked:
                body = Color(0.92, 0.40, 0.36)
            else:
                body = Color(col.r, col.g, col.b, 0.45)
        rr(Rect2(rect.position.x, rect.position.y + 6, rect.size.x, rect.size.y),
            Color(0, 0, 0, 0.28), 20)
        rr(rect, body, 20)
        rr_outline(rect, Color(1, 1, 1, 0.80), 20, 4)
        _draw_answer_icon(i, Vector2(rect.position.x + 64, rect.get_center().y - 6))
        txt(String(ANSWERS[i]), rect.get_center().x + 34, rect.get_center().y + 16,
            42, Color.WHITE, rect.size.x - 110.0)
        if state == "feedback" and i == correct_idx:
            txt("OK", rect.position.x + rect.size.x - 44, rect.position.y + 40,
                30, Color.WHITE, 70)
    # progress pips
    for i in range(ROUNDS):
        var pip: Vector2 = Vector2(W * 0.5 - 225.0 + float(i) * 50.0, H - 140.0)
        var pc: Color = Color(1, 1, 1, 0.30)
        if i < round_i or state == "over":
            pc = Color(0.55, 0.95, 0.65)
        elif i == round_i:
            pc = Color(0.99, 0.85, 0.40)
        circ(pip, 16, pc)
        txt(str(i + 1), pip.x, pip.y + 8, 22, Color(0.14, 0.24, 0.44), 34)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a + 2.0, Color(pcol.r, pcol.g, pcol.b, a))
    var pill: Rect2 = Rect2(36, H - 108, W - 72, 62)
    rr(pill, Color(0.10, 0.20, 0.40, 0.95), 14)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Falling+thick=RAIN, +strong wind=STORM, cold=SNOW."
    txt(line, W * 0.5, H - 68, 25, Color.WHITE, W - 100.0)
