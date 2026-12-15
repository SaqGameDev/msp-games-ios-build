extends "res://scripts/game_base.gd"
## Zombie Garden Defense - landscape lane defense.
## Cartoon, bloodless garden zombies shuffle in from the
## right across four lanes. Spend sun on Pea Shooters, Wall
## Nuts and Sun Flowers, tap falling sun tokens to collect
## them, and let the lawn mowers save each lane once.
## Stop all 12 zombies before one reaches the house.
const LANES: int = 4
const COLS: int = 6
const TOTAL_ZOMBIES: int = 12
const GRID_X: float = 292.0
const CELL_W: float = 118.0
const CELL_H: float = 88.0
const PEA_DAMAGE: int = 25
const PEA_INTERVAL: float = 1.4
var sun: int = 175
var selected_card: String = "pea"
var plants: Dictionary = {}
var zombies: Array = []
var peas: Array = []
var sun_tokens: Array = []
var mowers: Array = []
var cooldowns: Dictionary = {"pea": 0.0, "wall": 0.0, "sun": 0.0}
var spawned: int = 0
var defeated: int = 0
var spawn_t: float = 3.0
var sky_sun_t: float = 5.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Zombie Garden Defense", "tagline": "Plant your garden. Stop the shuffling horde!", "howto": ["Tap a plant card, then tap a lawn square.", "Tap falling sun tokens to collect sun.", "Pea Shooters fire, Wall Nuts block, Sun Flowers feed.", "Stop all 12 zombies - mowers save each lane once!"], "bg": Color(0.16, 0.36, 0.22), "accent": Color(0.62, 0.92, 0.42), "accent2": Color(0.99, 0.84, 0.36)}
func plant_cost(kind: String) -> int:
    var table: Dictionary = {"pea": 50, "wall": 50, "sun": 25}
    return int(table.get(kind, 9999))
func plant_hp(kind: String) -> int:
    var table: Dictionary = {"pea": 120, "wall": 420, "sun": 100}
    return int(table.get(kind, 0))
func plant_cooldown(kind: String) -> float:
    var table: Dictionary = {"pea": 5.0, "wall": 8.0, "sun": 5.0}
    return float(table.get(kind, 0.0))
func plant_name(kind: String) -> String:
    var table: Dictionary = {"pea": "Pea Shooter", "wall": "Wall Nut", "sun": "Sun Flower"}
    return str(table.get(kind, "Plant"))
func can_afford(sun_amount: int, kind: String) -> bool:
    return sun_amount >= plant_cost(kind)
func cooldown_ready(remaining: float) -> bool:
    return remaining <= 0.0
func shots_to_kill(zombie_hp: int) -> int:
    return 0 if zombie_hp <= 0 else int(ceil(float(zombie_hp) / float(PEA_DAMAGE)))
func pea_dps() -> float:
    return float(PEA_DAMAGE) / PEA_INTERVAL
func zombie_hp_for(index: int) -> int:
    return 175 if index >= 9 else (125 if index >= 5 else 100)
func cell_key(lane: int, col: int) -> String:
    return "%d,%d" % [lane, col]
func cell_from_point(point: Vector2, origin: Vector2) -> Vector2i:
    var col: int = int(floor((point.x - origin.x) / CELL_W))
    var lane: int = int(floor((point.y - origin.y) / CELL_H))
    if lane < 0 or lane >= LANES or col < 0 or col >= COLS:
        return Vector2i(-1, -1)
    return Vector2i(col, lane)
func start_game() -> void:
    sun = 175
    selected_card = "pea"
    plants = {}
    zombies = []
    peas = []
    sun_tokens = []
    cooldowns = {"pea": 0.0, "wall": 0.0, "sun": 0.0}
    spawned = 0
    defeated = 0
    spawn_t = 3.5
    sky_sun_t = 4.0
    state = "play"
    particles = []
    mowers = []
    for lane in range(LANES):
        mowers.append({"lane": lane, "x": GRID_X - 52.0, "state": "ready"})
    msg = "Plant a Pea Shooter before the first zombie arrives!"
    msg_t = 3.6
    _update_hud()
func _grid_origin() -> Vector2:
    return Vector2(GRID_X, top_pad + 110.0)
func _cell_rect(lane: int, col: int) -> Rect2:
    var o: Vector2 = _grid_origin()
    return Rect2(o.x + float(col) * CELL_W, o.y + float(lane) * CELL_H, CELL_W, CELL_H)
func _card_rect(index: int) -> Rect2:
    return Rect2(36.0, top_pad + 110.0 + float(index) * 118.0, 218.0, 106.0)
func _card_kind(index: int) -> String:
    var kinds: Array = ["pea", "wall", "sun"]
    return str(kinds[index])
func _update_hud() -> void:
    if ctx != null:
        var remaining: int = TOTAL_ZOMBIES - defeated
        ctx.set_hud("SUN %d   ZOMBIES LEFT %d   DEFEATED %d/%d" % [sun, remaining, defeated, TOTAL_ZOMBIES])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-130.0, 130.0), rng.randf_range(-230.0, -40.0)), "t": 0.0, "col": col})
func _plant_at(lane: int, col: int) -> void:
    var key: String = cell_key(lane, col)
    if plants.has(key):
        msg = "That square is already planted."
        msg_t = 1.8
        _sfx("tap", 0.75)
        return
    if not cooldown_ready(float(cooldowns[selected_card])):
        msg = "%s is still regrowing." % plant_name(selected_card)
        msg_t = 1.8
        _sfx("bad", 0.8)
        return
    if not can_afford(sun, selected_card):
        msg = "Not enough sun for %s (needs %d)." % [plant_name(selected_card), plant_cost(selected_card)]
        msg_t = 2.2
        _sfx("bad", 0.8)
        return
    sun -= plant_cost(selected_card)
    cooldowns[selected_card] = plant_cooldown(selected_card)
    plants[key] = {"kind": selected_card, "lane": lane, "col": col, "hp": plant_hp(selected_card), "max_hp": plant_hp(selected_card), "timer": 0.6}
    _sfx("pop", 1.05)
    _burst(_cell_rect(lane, col).get_center(), Color(0.55, 0.95, 0.45), 14)
    msg = "%s planted in lane %d." % [plant_name(selected_card), lane + 1]
    msg_t = 1.8
    _update_hud()
func _spawn_zombie() -> void:
    var lane: int = rng.randi_range(0, LANES - 1)
    var hp: int = zombie_hp_for(spawned)
    var speed: float = 15.0 + float(spawned) * 0.9
    zombies.append({"lane": lane, "x": W + 40.0, "hp": hp, "max_hp": hp, "speed": speed, "wobble": rng.randf_range(0.0, TAU), "flash": 0.0})
    spawned += 1
    _sfx("hurt", 0.55)
    msg = "A garden zombie shuffles into lane %d!" % (lane + 1)
    msg_t = 2.0
    _update_hud()
func _drop_sun(pos: Vector2, from_flower: bool) -> void:
    sun_tokens.append({"pos": pos, "target_y": pos.y + (0.0 if from_flower else rng.randf_range(120.0, 260.0)), "t": 0.0, "value": 25})
func _collect_sun(index: int) -> void:
    var token: Dictionary = sun_tokens[index]
    sun += int(token["value"])
    var pos: Vector2 = token["pos"]
    _burst(pos, Color(0.99, 0.86, 0.40), 12)
    _sfx("coin", 1.2)
    sun_tokens.remove_at(index)
    msg = "+25 sun collected. Total %d." % sun
    msg_t = 1.6
    _update_hud()
func _trigger_mower(lane: int) -> void:
    var mower: Dictionary = mowers[lane]
    if str(mower["state"]) != "ready":
        return
    mower["state"] = "running"
    mowers[lane] = mower
    _sfx("power", 0.8)
    msg = "Lane %d mower roars to the rescue!" % (lane + 1)
    msg_t = 2.4
func _zombie_defeated(zombie: Dictionary) -> void:
    defeated += 1
    if ctx != null:
        ctx.add_score(100)
    var lane: int = int(zombie["lane"])
    var pos: Vector2 = Vector2(float(zombie["x"]), _grid_origin().y + float(lane) * CELL_H + CELL_H * 0.55)
    _burst(pos, Color(0.62, 0.92, 0.42), 18)
    _sfx("good", 0.95)
    _update_hud()
    if defeated >= TOTAL_ZOMBIES and state == "play":
        state = "over"
        var bonus: int = sun + 300
        _sfx("win")
        if ctx != null:
            ctx.add_score(bonus)
            ctx.end_game(true, "THE GARDEN STANDS! SUN BONUS +%d" % bonus)
func _update_plants(delta: float) -> void:
    var dead_keys: Array = []
    for key in plants.keys():
        var plant: Dictionary = plants[key]
        if int(plant["hp"]) <= 0:
            dead_keys.append(key)
            continue
        plant["timer"] = float(plant["timer"]) - delta
        var lane: int = int(plant["lane"])
        var col: int = int(plant["col"])
        var center: Vector2 = _cell_rect(lane, col).get_center()
        if str(plant["kind"]) == "pea" and float(plant["timer"]) <= 0.0:
            var target_ahead: bool = false
            for entry in zombies:
                var zombie: Dictionary = entry
                if int(zombie["lane"]) == lane and float(zombie["x"]) > center.x:
                    target_ahead = true
            if target_ahead:
                peas.append({"lane": lane, "x": center.x + 34.0, "y": center.y - 18.0})
                plant["timer"] = PEA_INTERVAL
                _sfx("pop", 1.25)
            else:
                plant["timer"] = 0.25
        elif str(plant["kind"]) == "sun" and float(plant["timer"]) <= 0.0:
            _drop_sun(center + Vector2(rng.randf_range(-24.0, 24.0), -30.0), true)
            plant["timer"] = 9.0
            _sfx("pop", 1.1)
        plants[key] = plant
    for key in dead_keys:
        plants.erase(key)
func _update_peas(delta: float) -> void:
    var kept: Array = []
    for entry in peas:
        var pea: Dictionary = entry
        pea["x"] = float(pea["x"]) + 430.0 * delta
        var hit: bool = false
        for zi in range(zombies.size()):
            var zombie: Dictionary = zombies[zi]
            if int(zombie["lane"]) != int(pea["lane"]):
                continue
            if absf(float(zombie["x"]) - float(pea["x"])) < 30.0:
                zombie["hp"] = int(zombie["hp"]) - PEA_DAMAGE
                zombie["flash"] = 0.18
                zombies[zi] = zombie
                hit = true
                _sfx("hit", 1.15)
                break
        if not hit and float(pea["x"]) < W + 30.0:
            kept.append(pea)
    peas = kept
func _plant_blocking(zombie: Dictionary) -> String:
    var lane: int = int(zombie["lane"])
    var zx: float = float(zombie["x"])
    for col in range(COLS - 1, -1, -1):
        var key: String = cell_key(lane, col)
        if not plants.has(key):
            continue
        var rect: Rect2 = _cell_rect(lane, col)
        if zx <= rect.position.x + rect.size.x + 16.0 and zx >= rect.position.x + 18.0:
            return key
    return ""
func _update_zombies(delta: float) -> void:
    var kept: Array = []
    for entry in zombies:
        var zombie: Dictionary = entry
        if int(zombie["hp"]) <= 0:
            _zombie_defeated(zombie)
            continue
        if float(zombie["flash"]) > 0.0:
            zombie["flash"] = maxf(0.0, float(zombie["flash"]) - delta)
        var lane: int = int(zombie["lane"])
        var block_key: String = _plant_blocking(zombie)
        if block_key != "":
            var plant: Dictionary = plants[block_key]
            plant["hp"] = float(plant["hp"]) - 22.0 * delta
            plants[block_key] = plant
            if int(plant["hp"]) <= 0:
                var rect: Rect2 = _cell_rect(lane, int(plant["col"]))
                _burst(rect.get_center(), Color(0.45, 0.80, 0.38), 16)
                _sfx("bad", 0.85)
                msg = "A %s was munched away in lane %d!" % [plant_name(str(plant["kind"])), lane + 1]
                msg_t = 2.2
        else:
            zombie["x"] = float(zombie["x"]) - float(zombie["speed"]) * delta
        var mower: Dictionary = mowers[lane]
        if float(zombie["x"]) < GRID_X - 18.0 and str(mower["state"]) == "ready":
            _trigger_mower(lane)
        if float(zombie["x"]) < GRID_X - 74.0 and str(mower["state"]) == "done" and state == "play":
            state = "over"
            _sfx("lose")
            if ctx != null:
                ctx.end_game(false, "A ZOMBIE REACHED THE HOUSE!")
            _update_hud()
        kept.append(zombie)
    zombies = kept
func _update_mowers(delta: float) -> void:
    for lane in range(LANES):
        var mower: Dictionary = mowers[lane]
        if str(mower["state"]) != "running":
            continue
        mower["x"] = float(mower["x"]) + 520.0 * delta
        mowers[lane] = mower
        var kept: Array = []
        for entry in zombies:
            var zombie: Dictionary = entry
            if int(zombie["lane"]) == lane and float(zombie["x"]) <= float(mower["x"]) + 44.0:
                _zombie_defeated(zombie)
            else:
                kept.append(zombie)
        zombies = kept
        if float(mower["x"]) > W + 60.0:
            mower["state"] = "done"
            mowers[lane] = mower
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if state == "play":
        for kind in cooldowns.keys():
            cooldowns[kind] = maxf(0.0, float(cooldowns[kind]) - delta)
        if spawned < TOTAL_ZOMBIES:
            spawn_t -= delta
            if spawn_t <= 0.0:
                _spawn_zombie()
                spawn_t = maxf(4.2, 7.5 - float(spawned) * 0.32)
        sky_sun_t -= delta
        if sky_sun_t <= 0.0:
            var o: Vector2 = _grid_origin()
            _drop_sun(Vector2(rng.randf_range(o.x + 60.0, o.x + COLS * CELL_W - 40.0), o.y - 24.0), false)
            sky_sun_t = 8.5
        var kept_tokens: Array = []
        for entry in sun_tokens:
            var token: Dictionary = entry
            token["t"] = float(token["t"]) + delta
            var pos: Vector2 = token["pos"]
            if pos.y < float(token["target_y"]):
                pos.y = minf(float(token["target_y"]), pos.y + 46.0 * delta)
                token["pos"] = pos
            if float(token["t"]) < 11.0:
                kept_tokens.append(token)
        sun_tokens = kept_tokens
        _update_plants(delta)
        _update_peas(delta)
        _update_zombies(delta)
        _update_mowers(delta)
    var kept_particles: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 400.0 * delta
        d["vel"] = vel
        var pos2: Vector2 = d["pos"]
        d["pos"] = pos2 + vel * delta
        if float(d["t"]) < 0.95:
            kept_particles.append(d)
    particles = kept_particles
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if not is_press(event):
        return
    var p: Vector2 = press_pos(event)
    for i in range(sun_tokens.size()):
        var token: Dictionary = sun_tokens[i]
        var pos: Vector2 = token["pos"]
        if p.distance_to(pos) <= 44.0:
            _collect_sun(i)
            return
    for i in range(3):
        if _card_rect(i).has_point(p):
            selected_card = _card_kind(i)
            _sfx("ui", 1.05)
            msg = "%s selected - tap a lawn square." % plant_name(selected_card)
            msg_t = 1.8
            return
    var cell: Vector2i = cell_from_point(p, _grid_origin())
    if cell.x >= 0:
        _plant_at(cell.y, cell.x)
func smoke_exercise() -> Dictionary:
    var cost_ok: bool = plant_cost("pea") == 50 and plant_cost("wall") == 50 and plant_cost("sun") == 25
    var afford_ok: bool = can_afford(50, "pea") and not can_afford(49, "pea") and can_afford(25, "sun")
    var hp_ok: bool = plant_hp("wall") == 420 and plant_hp("wall") > plant_hp("pea") * 3
    var cd_ok: bool = cooldown_ready(0.0) and not cooldown_ready(0.5)
    cd_ok = cd_ok and plant_cooldown("wall") == 8.0 and plant_cooldown("pea") == 5.0
    var damage_ok: bool = shots_to_kill(100) == 4 and shots_to_kill(125) == 5 and shots_to_kill(175) == 7
    damage_ok = damage_ok and shots_to_kill(0) == 0 and absf(pea_dps() - 17.857142) < 0.001
    var zombie_ok: bool = zombie_hp_for(0) == 100 and zombie_hp_for(5) == 125 and zombie_hp_for(11) == 175
    var origin: Vector2 = Vector2(GRID_X, 202.0)
    var cell_ok: bool = cell_from_point(origin + Vector2(10.0, 10.0), origin) == Vector2i(0, 0)
    cell_ok = cell_ok and cell_from_point(origin + Vector2(CELL_W * 5.5, CELL_H * 3.5), origin) == Vector2i(5, 3)
    cell_ok = cell_ok and cell_from_point(origin + Vector2(-5.0, 10.0), origin) == Vector2i(-1, -1)
    cell_ok = cell_ok and cell_key(2, 4) == "2,4"
    var ok: bool = cost_ok and afford_ok and hp_ok and cd_ok and damage_ok and zombie_ok and cell_ok
    return {"ok": ok, "pea_dps": pea_dps(), "shots_175": shots_to_kill(175), "costs_ok": cost_ok}
func _draw_cards() -> void:
    var y: float = top_pad + 52.0
    var cards: Array = [
        [Rect2(36.0, y, 300.0, 44.0), "SUN %d" % sun, Color(0.62, 0.46, 0.16, 0.97)],
        [Rect2(352.0, y, 430.0, 44.0), "ZOMBIES DEFEATED %d / %d" % [defeated, TOTAL_ZOMBIES], Color(0.24, 0.46, 0.30, 0.97)],
        [Rect2(798.0, y, 446.0, 44.0), "SELECTED: %s" % plant_name(selected_card).to_upper(), Color(0.30, 0.40, 0.58, 0.97)]]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[2]
        rr(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.38), 13)
        rr(rect, col, 13)
        rr_outline(rect, Color(1, 1, 1, 0.50), 13, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 31.0, 25, Color.WHITE, rect.size.x - 18.0)
func _draw_plant_art(kind: String, center: Vector2, scale_f: float) -> void:
    if kind == "sun":
        for i in range(8):
            var ang: float = float(i) * TAU / 8.0 + sin(time * 2.0) * 0.08
            circ(center + Vector2(cos(ang), sin(ang)) * 30.0 * scale_f, 13.0 * scale_f, Color(0.99, 0.78, 0.28))
        circ(center, 24.0 * scale_f, Color(0.72, 0.48, 0.22))
        circ(center + Vector2(-8.0, -4.0) * scale_f, 3.5 * scale_f, Color(0.24, 0.16, 0.10))
        circ(center + Vector2(8.0, -4.0) * scale_f, 3.5 * scale_f, Color(0.24, 0.16, 0.10))
        draw_arc(center + Vector2(0.0, 4.0) * scale_f, 10.0 * scale_f, 0.25, PI - 0.25, 18, Color(0.24, 0.16, 0.10), 3.0, true)
    elif kind == "wall":
        circ(center, 34.0 * scale_f, Color(0.78, 0.58, 0.36))
        circ(center + Vector2(-12.0, -14.0) * scale_f, 15.0 * scale_f, Color(0.88, 0.68, 0.44))
        circ(center + Vector2(-11.0, -4.0) * scale_f, 4.0 * scale_f, Color(0.24, 0.16, 0.10))
        circ(center + Vector2(11.0, -4.0) * scale_f, 4.0 * scale_f, Color(0.24, 0.16, 0.10))
        draw_arc(center + Vector2(0.0, 12.0) * scale_f, 12.0 * scale_f, 0.25, PI - 0.25, 18, Color(0.42, 0.28, 0.16), 3.5, true)
    else:
        draw_line(center + Vector2(0.0, 30.0) * scale_f, center + Vector2(0.0, 2.0) * scale_f, Color(0.24, 0.62, 0.30), 9.0 * scale_f)
        circ(center + Vector2(-18.0, 30.0) * scale_f, 13.0 * scale_f, Color(0.34, 0.76, 0.36))
        circ(center + Vector2(18.0, 30.0) * scale_f, 13.0 * scale_f, Color(0.34, 0.76, 0.36))
        circ(center + Vector2(0.0, -14.0) * scale_f, 25.0 * scale_f, Color(0.42, 0.84, 0.38))
        rr(Rect2(center.x + 16.0 * scale_f, center.y - 26.0 * scale_f, 30.0 * scale_f, 20.0 * scale_f), Color(0.36, 0.76, 0.34), 9)
        circ(center + Vector2(46.0, -16.0) * scale_f, 10.0 * scale_f, Color(0.24, 0.56, 0.26))
        circ(center + Vector2(-8.0, -20.0) * scale_f, 4.0 * scale_f, Color(0.14, 0.24, 0.14))
func _draw_seed_cards() -> void:
    for i in range(3):
        var kind: String = _card_kind(i)
        var rect: Rect2 = _card_rect(i)
        var selected: bool = kind == selected_card
        var afford: bool = can_afford(sun, kind)
        var cd: float = float(cooldowns[kind])
        var base: Color = Color(0.94, 0.88, 0.70) if afford else Color(0.66, 0.64, 0.58)
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 16)
        rr(rect, base, 16)
        rr_outline(rect, Color(0.99, 0.84, 0.36) if selected else Color(0.42, 0.34, 0.22), 16, 5 if selected else 3)
        _draw_plant_art(kind, rect.position + Vector2(52.0, 50.0), 0.82)
        txt_left(plant_name(kind), rect.position.x + 96.0, rect.position.y + 42.0, 24, Color(0.24, 0.30, 0.18))
        circ(rect.position + Vector2(112.0, 72.0), 14.0, Color(0.99, 0.84, 0.36))
        txt_left("%d sun" % plant_cost(kind), rect.position.x + 132.0, rect.position.y + 80.0, 23, Color(0.42, 0.32, 0.14))
        if cd > 0.0:
            var frac: float = clampf(cd / plant_cooldown(kind), 0.0, 1.0)
            rr(Rect2(rect.position.x, rect.position.y, rect.size.x, rect.size.y * frac), Color(0.12, 0.14, 0.20, 0.55), 16)
            txt("%.0fs" % ceil(cd), rect.position.x + rect.size.x * 0.5, rect.position.y + 62.0, 30, Color.WHITE, 120.0)
func _draw_lawn() -> void:
    var o: Vector2 = _grid_origin()
    var lawn: Rect2 = Rect2(o.x - 64.0, o.y - 8.0, COLS * CELL_W + 238.0, LANES * CELL_H + 16.0)
    rr(Rect2(lawn.position.x, lawn.position.y + 7.0, lawn.size.x, lawn.size.y), Color(0, 0, 0, 0.38), 22)
    rr(lawn, Color(0.34, 0.62, 0.30), 22)
    for lane in range(LANES):
        for col in range(COLS):
            var rect: Rect2 = _cell_rect(lane, col)
            var checker: Color = Color(0.42, 0.72, 0.34) if (lane + col) % 2 == 0 else Color(0.36, 0.66, 0.31)
            rr(rect.grow(-2.0), checker, 10)
    rr(Rect2(o.x + COLS * CELL_W + 8.0, o.y - 2.0, 158.0, LANES * CELL_H + 4.0), Color(0.52, 0.46, 0.40), 14)
    for i in range(9):
        var sx: float = o.x + COLS * CELL_W + 26.0 + float((i * 53) % 124)
        var sy: float = o.y + 24.0 + float((i * 71) % 320)
        circ(Vector2(sx, sy), 7.0, Color(0.42, 0.38, 0.34))
    txt("ZOMBIES", o.x + COLS * CELL_W + 87.0, o.y + 28.0, 21, Color(0.94, 0.90, 0.82), 150.0)
    for lane in range(LANES):
        var mower: Dictionary = mowers[lane]
        if str(mower["state"]) == "done":
            continue
        var mx: float = float(mower["x"])
        var my: float = o.y + float(lane) * CELL_H + CELL_H * 0.62
        rr(Rect2(mx - 30.0, my - 22.0, 62.0, 34.0), Color(0.84, 0.30, 0.26), 10)
        draw_line(Vector2(mx - 24.0, my - 20.0), Vector2(mx - 44.0, my - 44.0), Color(0.30, 0.30, 0.34), 6.0)
        circ(Vector2(mx - 18.0, my + 14.0), 11.0, Color(0.18, 0.18, 0.20))
        circ(Vector2(mx + 20.0, my + 14.0), 11.0, Color(0.18, 0.18, 0.20))
        circ(Vector2(mx - 18.0, my + 14.0), 5.0, Color(0.80, 0.82, 0.86))
        circ(Vector2(mx + 20.0, my + 14.0), 5.0, Color(0.80, 0.82, 0.86))
    for key in plants.keys():
        var plant: Dictionary = plants[key]
        var rect2: Rect2 = _cell_rect(int(plant["lane"]), int(plant["col"]))
        var center: Vector2 = rect2.get_center() + Vector2(-8.0, 2.0)
        circ(center + Vector2(0.0, 34.0), 30.0, Color(0, 0, 0, 0.16))
        _draw_plant_art(str(plant["kind"]), center, 1.0)
        var frac: float = clampf(float(plant["hp"]) / float(plant["max_hp"]), 0.0, 1.0)
        if frac < 0.999:
            var bar: Rect2 = Rect2(rect2.position.x + 18.0, rect2.position.y + rect2.size.y - 15.0, rect2.size.x - 36.0, 9.0)
            rr(bar, Color(0, 0, 0, 0.35), 5)
            rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), Color(0.62, 0.95, 0.45), 5)
func _draw_zombie(zombie: Dictionary) -> void:
    var o: Vector2 = _grid_origin()
    var lane: int = int(zombie["lane"])
    var x: float = float(zombie["x"])
    var base_y: float = o.y + float(lane) * CELL_H + CELL_H * 0.80
    var wobble: float = sin(time * 5.2 + float(zombie["wobble"])) * 4.0
    var flash: bool = float(zombie["flash"]) > 0.0
    var skin: Color = Color(0.98, 0.92, 0.72) if flash else Color(0.62, 0.78, 0.56)
    var coat: Color = Color(0.42, 0.36, 0.52) if not flash else Color(0.92, 0.88, 0.78)
    circ(Vector2(x, base_y + 4.0), 30.0, Color(0, 0, 0, 0.18))
    draw_line(Vector2(x - 4.0, base_y - 34.0), Vector2(x - 18.0 + wobble, base_y), Color(0.30, 0.30, 0.42), 13.0)
    draw_line(Vector2(x + 8.0, base_y - 34.0), Vector2(x + 20.0 - wobble, base_y), Color(0.30, 0.30, 0.42), 13.0)
    var torso: PackedVector2Array = PackedVector2Array([Vector2(x - 24.0, base_y - 30.0), Vector2(x + 24.0, base_y - 30.0), Vector2(x + 17.0, base_y - 78.0), Vector2(x - 17.0, base_y - 78.0)])
    draw_colored_polygon(torso, coat)
    draw_line(Vector2(x - 14.0, base_y - 68.0), Vector2(x - 52.0, base_y - 58.0 + wobble), skin, 12.0)
    draw_line(Vector2(x + 14.0, base_y - 68.0), Vector2(x - 40.0, base_y - 44.0 - wobble), skin, 12.0)
    circ(Vector2(x - 54.0, base_y - 58.0 + wobble), 9.0, skin)
    circ(Vector2(x - 42.0, base_y - 44.0 - wobble), 9.0, skin)
    circ(Vector2(x, base_y - 98.0), 25.0, skin)
    circ(Vector2(x - 9.0, base_y - 102.0), 4.5, Color(0.16, 0.20, 0.16))
    circ(Vector2(x + 9.0, base_y - 102.0), 4.5, Color(0.16, 0.20, 0.16))
    draw_arc(Vector2(x, base_y - 84.0), 10.0, 0.2, PI - 0.2, 16, Color(0.30, 0.36, 0.26), 3.5, true)
    rr(Rect2(x - 20.0, base_y - 128.0, 40.0, 10.0), Color(0.36, 0.30, 0.24), 4)
    var frac: float = clampf(float(zombie["hp"]) / float(zombie["max_hp"]), 0.0, 1.0)
    var bar: Rect2 = Rect2(x - 32.0, base_y - 146.0, 64.0, 9.0)
    rr(bar, Color(0, 0, 0, 0.38), 5)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y), Color(0.92, 0.48, 0.38), 5)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.46, 0.76, 0.88), Color(0.22, 0.50, 0.30))
    circ(Vector2(112.0, top_pad - 30.0), 30.0, Color(0.99, 0.86, 0.40))
    for i in range(8):
        var ang: float = float(i) * TAU / 8.0 + time * 0.25
        draw_line(Vector2(112.0, top_pad - 30.0) + Vector2(cos(ang), sin(ang)) * 38.0, Vector2(112.0, top_pad - 30.0) + Vector2(cos(ang), sin(ang)) * 50.0, Color(0.99, 0.86, 0.40), 6.0)
    for i in range(4):
        var cloud_x: float = fmod(220.0 + float(i) * 330.0 + time * 14.0, W + 180.0) - 90.0
        circ(Vector2(cloud_x, top_pad - 38.0 + float(i % 2) * 18.0), 24.0, Color(1, 1, 1, 0.82))
        circ(Vector2(cloud_x + 30.0, top_pad - 30.0 + float(i % 2) * 18.0), 19.0, Color(1, 1, 1, 0.82))
    txt("ZOMBIE GARDEN DEFENSE", W * 0.5, top_pad + 38.0, 38, Color.WHITE, W - 80.0)
    _draw_cards()
    _draw_seed_cards()
    _draw_lawn()
    for entry in peas:
        var pea: Dictionary = entry
        circ(Vector2(float(pea["x"]), float(pea["y"])), 11.0, Color(0.48, 0.90, 0.36))
        circ(Vector2(float(pea["x"]) - 4.0, float(pea["y"]) - 4.0), 4.0, Color(1, 1, 1, 0.65))
    for entry in zombies:
        var zombie: Dictionary = entry
        _draw_zombie(zombie)
    for entry in sun_tokens:
        var token: Dictionary = entry
        var pos: Vector2 = token["pos"]
        var pulse: float = 1.0 + sin(time * 5.0) * 0.10
        for i in range(8):
            var ang2: float = float(i) * TAU / 8.0 + time * 1.6
            circ(pos + Vector2(cos(ang2), sin(ang2)) * 27.0 * pulse, 8.0, Color(0.99, 0.80, 0.32, 0.9))
        circ(pos, 23.0 * pulse, Color(0.99, 0.86, 0.38))
        circ(pos + Vector2(-7.0, -7.0), 7.0, Color(1, 1, 1, 0.65))
        txt("25", pos.x, pos.y + 8.0, 21, Color(0.52, 0.38, 0.10), 44.0)
    txt("tap sun tokens - mowers are one-use per lane", W * 0.5 + 120.0, H - 122.0, 23, Color.WHITE, 760.0)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.16, 0.34, 0.22, 0.97), 14)
    rr_outline(pill, Color(0.99, 0.84, 0.36, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Sun Flowers early, Pea Shooters behind Wall Nuts."
    txt(line, W * 0.5, H - 70.0, 26, Color.WHITE, W - 110.0)
