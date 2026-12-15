extends "res://scripts/game_base.gd"
## Medieval Market Trader - portrait trading simulation.
## Three towns price four goods very differently. Buy low,
## load the cart, travel (a day plus toll), and sell high.
## Reach 600 gold within twelve days to win the charter.
const START_GOLD: int = 200
const GOAL_GOLD: int = 600
const MAX_DAYS: int = 12
const CAPACITY: int = 20
const TOLL: int = 8
const TRADE_QTY: int = 5
var towns: Array = []
var goods: Array = []
var factors: Array = []
var town_idx: int = 0
var dest_idx: int = 1
var gold: int = START_GOLD
var day: int = 1
var owned: Array = [0, 0, 0, 0]
var cost_basis: Array = [0, 0, 0, 0]
var state: String = "play"
var cart_bob: float = 0.0
var flash_row: int = -1
var flash_t: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []
func meta() -> Dictionary:
    return {"title": "Medieval Market Trader", "tagline": "Buy low, travel far, sell high!", "howto": ["Each town prices Grain, Cloth, Spice and Gems differently.", "Tap BUY or SELL to trade up to 5 units at a time.", "Pick a destination town, then TRAVEL: one day plus toll.", "Reach 600 gold within 12 days to win the charter!"], "bg": Color(0.16, 0.11, 0.24), "accent": Color(0.98, 0.78, 0.30), "accent2": Color(0.45, 0.85, 0.55)}
func town_data() -> Array:
    return [
        {"name": "Millford", "kind": "Farm Town", "mods": [0.65, 1.15, 1.45, 1.55], "col": Color(0.55, 0.72, 0.32)},
        {"name": "Brineport", "kind": "Harbor Town", "mods": [1.25, 0.70, 1.05, 1.25], "col": Color(0.28, 0.58, 0.82)},
        {"name": "Gemspire", "kind": "Mountain Town", "mods": [1.55, 1.30, 0.70, 0.60], "col": Color(0.72, 0.42, 0.85)}
    ]
func goods_data() -> Array:
    return [
        {"name": "Grain", "base": 8, "col": Color(0.95, 0.78, 0.32)},
        {"name": "Cloth", "base": 18, "col": Color(0.42, 0.62, 0.95)},
        {"name": "Spice", "base": 42, "col": Color(0.92, 0.45, 0.25)},
        {"name": "Gems", "base": 95, "col": Color(0.45, 0.90, 0.82)}
    ]
func price_for(base: int, mod: float, factor: float) -> int:
    return maxi(1, roundi(float(base) * mod * factor))
func load_total(held: Array) -> int:
    var total: int = 0
    for v in held:
        total += int(v)
    return total
func buy_qty(purse: int, price: int, load: int, capacity: int) -> int:
    if price <= 0:
        return 0
    var by_gold: int = purse / price
    var by_space: int = capacity - load
    var qty: int = mini(TRADE_QTY, mini(by_gold, by_space))
    return maxi(0, qty)
func sell_qty(held: int) -> int:
    return maxi(0, mini(TRADE_QTY, held))
func net_worth(purse: int, held: Array, prices: Array) -> int:
    var total: int = purse
    for i in range(held.size()):
        total += int(held[i]) * int(prices[i])
    return total
func cheapest_town(good_idx: int) -> int:
    var best: int = 0
    var best_mod: float = 99.0
    var all_towns: Array = town_data()
    for t in range(all_towns.size()):
        var d: Dictionary = all_towns[t]
        var mods: Array = d["mods"]
        var mod: float = float(mods[good_idx])
        if mod < best_mod:
            best_mod = mod
            best = t
    return best
func start_game() -> void:
    towns = town_data()
    goods = goods_data()
    factors = []
    for t in range(3):
        var row: Array = []
        for g in range(4):
            row.append(rng.randf_range(0.88, 1.14))
        factors.append(row)
    town_idx = 0
    dest_idx = 1
    gold = START_GOLD
    day = 1
    owned = [0, 0, 0, 0]
    cost_basis = [0, 0, 0, 0]
    state = "play"
    flash_row = -1
    flash_t = 0.0
    particles = []
    msg = "Day 1 in Millford. Grain is cheap here - load up!"
    msg_t = 3.6
    _update_hud()
func _town() -> Dictionary:
    if towns.is_empty():
        return {"name": "", "kind": "", "mods": [1.0, 1.0, 1.0, 1.0], "col": Color.WHITE}
    var d: Dictionary = towns[town_idx]
    return d
func _price(t: int, g: int) -> int:
    var td: Dictionary = towns[t]
    var mods: Array = td["mods"]
    var gd: Dictionary = goods[g]
    var row: Array = factors[t]
    return price_for(int(gd["base"]), float(mods[g]), float(row[g]))
func _prices_here() -> Array:
    var out: Array = []
    for g in range(4):
        out.append(_price(town_idx, g))
    return out
func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("DAY %d/%d   GOLD %d   CART %d/%d" % [day, MAX_DAYS, gold, load_total(owned), CAPACITY])
func _sfx(n: String, pitch: float = 1.0) -> void:
    if ctx != null:
        ctx.sfx(n, pitch)
func _burst(p: Vector2, col: Color, count: int) -> void:
    for i in range(count):
        particles.append({"pos": p, "vel": Vector2(rng.randf_range(-150.0, 150.0), rng.randf_range(-280.0, -70.0)), "t": 0.0, "col": col})
func _town_tab_rect(i: int) -> Rect2:
    return Rect2(36.0 + float(i) * 222.0, top_pad + 164.0, 206.0, 66.0)
func _row_rect(g: int) -> Rect2:
    return Rect2(36.0, top_pad + 248.0 + float(g) * 122.0, W - 72.0, 108.0)
func _buy_rect(g: int) -> Rect2:
    var r: Rect2 = _row_rect(g)
    return Rect2(r.position.x + 398.0, r.position.y + 26.0, 112.0, 58.0)
func _sell_rect(g: int) -> Rect2:
    var r: Rect2 = _row_rect(g)
    return Rect2(r.position.x + 522.0, r.position.y + 26.0, 112.0, 58.0)
func _travel_rect() -> Rect2:
    return Rect2(120.0, top_pad + 756.0, W - 240.0, 74.0)
func _check_early_win() -> bool:
    if gold >= GOAL_GOLD and state == "play":
        state = "over"
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.98, 0.82, 0.35), 44)
        if ctx != null:
            ctx.add_score(gold - START_GOLD)
            ctx.end_game(true, "CHARTER WON - %d GOLD ON DAY %d!" % [gold, day])
        _update_hud()
        return true
    return false
func _buy(g: int) -> void:
    var price: int = _price(town_idx, g)
    var qty: int = buy_qty(gold, price, load_total(owned), CAPACITY)
    var gd: Dictionary = goods[g]
    if qty <= 0:
        _sfx("bad", 0.8)
        if load_total(owned) >= CAPACITY:
            msg = "Cart is full! Travel and sell before buying more."
        else:
            msg = "Not enough gold for %s at %d each." % [str(gd["name"]), price]
        msg_t = 2.4
        return
    gold -= qty * price
    owned[g] = int(owned[g]) + qty
    cost_basis[g] = int(cost_basis[g]) + qty * price
    flash_row = g
    flash_t = 0.45
    _sfx("coin", 0.95)
    var col: Color = gd["col"]
    _burst(_buy_rect(g).get_center(), col, 12)
    msg = "Bought %d %s for %d gold. Cart %d/%d." % [qty, str(gd["name"]), qty * price, load_total(owned), CAPACITY]
    msg_t = 2.4
    _update_hud()
func _sell(g: int) -> void:
    var price: int = _price(town_idx, g)
    var held: int = int(owned[g])
    var qty: int = sell_qty(held)
    var gd: Dictionary = goods[g]
    if qty <= 0:
        _sfx("bad", 0.8)
        msg = "You hold no %s to sell." % str(gd["name"])
        msg_t = 2.2
        return
    var avg_cost: int = 0
    if held > 0:
        avg_cost = int(cost_basis[g]) / held
    var revenue: int = qty * price
    var profit: int = revenue - qty * avg_cost
    gold += revenue
    owned[g] = held - qty
    cost_basis[g] = maxi(0, int(cost_basis[g]) - qty * avg_cost)
    if int(owned[g]) == 0:
        cost_basis[g] = 0
    flash_row = g
    flash_t = 0.45
    if profit > 0:
        _sfx("coin", 1.25)
        if ctx != null:
            ctx.add_score(profit * 2)
    else:
        _sfx("pop", 0.85)
    var col: Color = gd["col"]
    _burst(_sell_rect(g).get_center(), col, 14)
    msg = "Sold %d %s for %d gold (profit %d). Gold %d." % [qty, str(gd["name"]), revenue, profit, gold]
    msg_t = 2.6
    _update_hud()
    _check_early_win()
func _shift_prices() -> void:
    for t in range(3):
        var row: Array = factors[t]
        for g in range(4):
            var f: float = float(row[g]) * rng.randf_range(0.82, 1.22)
            row[g] = clampf(f, 0.72, 1.38)
        factors[t] = row
func _finish_season() -> void:
    var prices: Array = _prices_here()
    var cargo_value: int = net_worth(0, owned, prices)
    gold += cargo_value
    owned = [0, 0, 0, 0]
    cost_basis = [0, 0, 0, 0]
    state = "over"
    if gold >= GOAL_GOLD:
        _sfx("win")
        _burst(Vector2(W * 0.5, top_pad + 420.0), Color(0.98, 0.82, 0.35), 44)
        if ctx != null:
            ctx.add_score(gold - START_GOLD)
            ctx.end_game(true, "CHARTER WON - %d GOLD AFTER 12 DAYS!" % gold)
    else:
        _sfx("lose")
        if ctx != null:
            ctx.add_score(maxi(0, gold - START_GOLD))
            ctx.end_game(false, "ONLY %d GOLD - NEED %d" % [gold, GOAL_GOLD])
    _update_hud()
func _travel() -> void:
    if dest_idx == town_idx:
        dest_idx = (town_idx + 1) % 3
    if gold < TOLL:
        _sfx("bad", 0.75)
        msg = "The road toll is %d gold - sell something first!" % TOLL
        msg_t = 2.6
        return
    gold -= TOLL
    town_idx = dest_idx
    dest_idx = (town_idx + 1) % 3
    day += 1
    _shift_prices()
    cart_bob = 1.0
    _sfx("jump", 0.8)
    var td: Dictionary = _town()
    if day > MAX_DAYS:
        day = MAX_DAYS
        msg = "Season over - remaining cargo sold at market."
        msg_t = 3.0
        _finish_season()
        return
    msg = "Day %d: arrived in %s. Prices have shifted!" % [day, str(td["name"])]
    msg_t = 3.0
    _burst(Vector2(W * 0.5, top_pad + 790.0), Color(0.98, 0.82, 0.35), 18)
    _update_hud()
    _check_early_win()
func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if cart_bob > 0.0:
        cart_bob = maxf(0.0, cart_bob - delta * 1.6)
    var kept: Array = []
    for p in particles:
        var d: Dictionary = p
        d["t"] = float(d["t"]) + delta
        var vel: Vector2 = d["vel"]
        vel.y += 420.0 * delta
        d["vel"] = vel
        var pos: Vector2 = d["pos"]
        d["pos"] = pos + vel * delta
        if float(d["t"]) < 0.95:
            kept.append(d)
    particles = kept
    queue_redraw()
func handle_input(event: InputEvent) -> void:
    if state != "play":
        return
    if is_press(event):
        var p: Vector2 = press_pos(event)
        for i in range(3):
            if _town_tab_rect(i).has_point(p):
                if i == town_idx:
                    msg = "You are already in %s." % str(_town()["name"])
                    msg_t = 1.8
                    _sfx("tap", 0.8)
                else:
                    dest_idx = i
                    var td: Dictionary = towns[i]
                    msg = "Destination set: %s. Press TRAVEL when ready." % str(td["name"])
                    msg_t = 2.2
                    _sfx("ui", 1.0)
                return
        for g in range(4):
            if _buy_rect(g).has_point(p):
                _buy(g)
                return
            if _sell_rect(g).has_point(p):
                _sell(g)
                return
        if _travel_rect().has_point(p):
            _travel()
func smoke_exercise() -> Dictionary:
    var shape_ok: bool = town_data().size() == 3 and goods_data().size() == 4
    for entry in town_data():
        var d: Dictionary = entry
        var mods: Array = d["mods"]
        if mods.size() != 4:
            shape_ok = false
    var price_ok: bool = price_for(8, 0.65, 1.0) == 5
    price_ok = price_ok and price_for(95, 0.60, 1.0) == 57
    price_ok = price_ok and price_for(42, 1.45, 1.0) == 61
    price_ok = price_ok and price_for(18, 0.70, 1.0) == 13
    price_ok = price_ok and price_for(8, 0.65, 0.72) == 4
    var buy_ok: bool = buy_qty(200, 5, 0, 20) == 5
    buy_ok = buy_ok and buy_qty(12, 5, 0, 20) == 2
    buy_ok = buy_ok and buy_qty(200, 5, 19, 20) == 1
    buy_ok = buy_ok and buy_qty(200, 5, 20, 20) == 0
    buy_ok = buy_ok and buy_qty(4, 5, 0, 20) == 0
    var sell_ok: bool = sell_qty(9) == 5 and sell_qty(3) == 3 and sell_qty(0) == 0
    var load_ok: bool = load_total([5, 5, 3, 2]) == 15 and load_total([0, 0, 0, 0]) == 0
    var worth_ok: bool = net_worth(200, [5, 0, 2, 1], [5, 13, 61, 57]) == 404
    var cheap_ok: bool = cheapest_town(0) == 0 and cheapest_town(1) == 1
    cheap_ok = cheap_ok and cheapest_town(2) == 2 and cheapest_town(3) == 2
    var ok: bool = shape_ok and price_ok and buy_ok and sell_ok
    ok = ok and load_ok and worth_ok and cheap_ok
    return {"ok": ok, "towns": town_data().size(), "grain_millford": price_for(8, 0.65, 1.0), "worth": net_worth(200, [5, 0, 2, 1], [5, 13, 61, 57])}
func _draw_cards() -> void:
    var y: float = top_pad + 58.0
    var td: Dictionary = _town()
    var worth: int = net_worth(gold, owned, _prices_here())
    var cards: Array = [
        [Rect2(36.0, y, 220.0, 88.0), "%d GOLD" % gold, "GOAL %d" % GOAL_GOLD, Color(0.52, 0.38, 0.14, 0.97)],
        [Rect2(272.0, y, 196.0, 88.0), "DAY %d / %d" % [day, MAX_DAYS], str(td["name"]).to_upper(), Color(0.30, 0.22, 0.50, 0.97)],
        [Rect2(484.0, y, 200.0, 88.0), "WORTH %d" % worth, "CART %d / %d" % [load_total(owned), CAPACITY], Color(0.16, 0.42, 0.38, 0.97)]
    ]
    for entry in cards:
        var e: Array = entry
        var rect: Rect2 = e[0]
        var col: Color = e[3]
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 18)
        rr(rect, col, 18)
        rr_outline(rect, Color(1, 1, 1, 0.45), 18, 3)
        txt(str(e[1]), rect.position.x + rect.size.x * 0.5, rect.position.y + 40.0, 30, Color.WHITE, rect.size.x - 16.0)
        txt(str(e[2]), rect.position.x + rect.size.x * 0.5, rect.position.y + 72.0, 22, Color(0.94, 0.92, 1.0), rect.size.x - 16.0)
    var bar: Rect2 = Rect2(484.0, y + 78.0, 200.0, 7.0)
    rr(bar, Color(1, 1, 1, 0.20), 4)
    var fill: float = clampf(float(load_total(owned)) / float(CAPACITY), 0.0, 1.0)
    rr(Rect2(bar.position.x, bar.position.y, bar.size.x * fill, bar.size.y), Color(0.98, 0.80, 0.35), 4)
func _draw_town_tabs() -> void:
    for i in range(3):
        var rect: Rect2 = _town_tab_rect(i)
        var td: Dictionary = towns[i]
        var base_col: Color = td["col"]
        var col: Color = base_col.darkened(0.45)
        if i == town_idx:
            col = base_col
        elif i == dest_idx:
            col = base_col.darkened(0.18)
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.40), 16)
        rr(rect, col, 16)
        var edge: Color = Color(1, 1, 1, 0.35)
        if i == town_idx:
            edge = Color(0.98, 0.85, 0.40)
        elif i == dest_idx:
            edge = Color(1, 1, 1, 0.85)
        rr_outline(rect, edge, 16, 4)
        txt(str(td["name"]).to_upper(), rect.position.x + rect.size.x * 0.5, rect.position.y + 32.0, 26, Color.WHITE, rect.size.x - 12.0)
        var sub: String = str(td["kind"])
        if i == town_idx:
            sub = "YOU ARE HERE"
        elif i == dest_idx:
            sub = "DESTINATION"
        txt(sub, rect.position.x + rect.size.x * 0.5, rect.position.y + 56.0, 19, Color(1, 1, 1, 0.85), rect.size.x - 12.0)
func _draw_good_icon(g: int, c: Vector2) -> void:
    var gd: Dictionary = goods[g]
    var col: Color = gd["col"]
    circ(c, 34.0, Color(0, 0, 0, 0.30))
    circ(c, 32.0, col.darkened(0.25))
    ring(c, 32.0, Color(1, 1, 1, 0.55), 3.0)
    if g == 0:
        for i in range(5):
            var sx: float = c.x - 16.0 + float(i) * 8.0
            draw_line(Vector2(sx, c.y + 18.0), Vector2(sx, c.y - 16.0), Color(0.98, 0.85, 0.40), 4.0)
            circ(Vector2(sx, c.y - 19.0), 6.0, Color(0.98, 0.78, 0.30))
    elif g == 1:
        rr(Rect2(c.x - 20.0, c.y - 18.0, 40.0, 36.0), Color(0.62, 0.76, 1.0), 6)
        for i in range(3):
            var ly: float = c.y - 8.0 + float(i) * 10.0
            draw_line(Vector2(c.x - 20.0, ly), Vector2(c.x + 20.0, ly), Color(0.30, 0.45, 0.85), 4.0)
    elif g == 2:
        rr(Rect2(c.x - 15.0, c.y - 8.0, 30.0, 30.0), Color(0.85, 0.42, 0.22), 7)
        rr(Rect2(c.x - 10.0, c.y - 20.0, 20.0, 12.0), Color(0.55, 0.34, 0.20), 4)
        circ(c + Vector2(0.0, 6.0), 8.0, Color(0.98, 0.65, 0.30))
    else:
        var pts: PackedVector2Array = PackedVector2Array([c + Vector2(0.0, -24.0), c + Vector2(19.0, -6.0), c + Vector2(0.0, 24.0), c + Vector2(-19.0, -6.0)])
        draw_colored_polygon(pts, Color(0.55, 0.95, 0.90))
        draw_line(c + Vector2(-19.0, -6.0), c + Vector2(19.0, -6.0), Color(1, 1, 1, 0.80), 3.5)
        star(c + Vector2(12.0, -18.0), 8.0, Color(1, 1, 1, 0.90), time)
func _draw_rows() -> void:
    for g in range(4):
        var rect: Rect2 = _row_rect(g)
        var gd: Dictionary = goods[g]
        var col: Color = gd["col"]
        var panel: Color = Color(0.22, 0.17, 0.36, 0.97)
        if g == flash_row and flash_t > 0.0:
            panel = panel.lerp(col, flash_t * 0.8)
        rr(Rect2(rect.position.x, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0, 0, 0, 0.42), 20)
        rr(rect, panel, 20)
        rr_outline(rect, Color(col.r, col.g, col.b, 0.75), 20, 3)
        _draw_good_icon(g, Vector2(rect.position.x + 52.0, rect.position.y + 54.0))
        txt_left(str(gd["name"]).to_upper(), rect.position.x + 100.0, rect.position.y + 44.0, 32, Color.WHITE)
        var price: int = _price(town_idx, g)
        var base: int = int(gd["base"])
        var tag: String = "FAIR PRICE"
        var tag_col: Color = Color(0.88, 0.90, 1.0)
        if float(price) <= float(base) * 0.85:
            tag = "BARGAIN!"
            tag_col = Color(0.52, 0.95, 0.60)
        elif float(price) >= float(base) * 1.25:
            tag = "DEAR HERE"
            tag_col = Color(0.98, 0.58, 0.48)
        txt_left("%d gold  -  %s" % [price, tag], rect.position.x + 100.0, rect.position.y + 80.0, 24, tag_col)
        txt("OWNED %d" % int(owned[g]), rect.position.x + 330.0, rect.position.y + 48.0, 25, Color(0.95, 0.92, 1.0), 130.0)
        var cheap: int = cheapest_town(g)
        var ctd: Dictionary = towns[cheap]
        txt("cheap: %s" % str(ctd["name"]), rect.position.x + 330.0, rect.position.y + 78.0, 20, Color(1, 1, 1, 0.65), 140.0)
        var buy_r: Rect2 = _buy_rect(g)
        var sell_r: Rect2 = _sell_rect(g)
        var can_buy: bool = buy_qty(gold, price, load_total(owned), CAPACITY) > 0
        var can_sell: bool = int(owned[g]) > 0
        var buy_col: Color = Color(0.24, 0.66, 0.38) if can_buy else Color(0.34, 0.36, 0.44)
        var sell_col: Color = Color(0.78, 0.42, 0.22) if can_sell else Color(0.34, 0.36, 0.44)
        rr(buy_r, buy_col, 14)
        rr_outline(buy_r, Color(1, 1, 1, 0.60), 14, 3)
        txt("BUY x%d" % buy_qty(gold, price, load_total(owned), CAPACITY), buy_r.position.x + 56.0, buy_r.position.y + 39.0, 26, Color.WHITE, 104.0)
        rr(sell_r, sell_col, 14)
        rr_outline(sell_r, Color(1, 1, 1, 0.60), 14, 3)
        txt("SELL x%d" % sell_qty(int(owned[g])), sell_r.position.x + 56.0, sell_r.position.y + 39.0, 26, Color.WHITE, 104.0)
func _draw_market_scene() -> void:
    var y: float = top_pad + 856.0
    var panel: Rect2 = Rect2(36.0, y, W - 72.0, 196.0)
    rr(panel, Color(0.20, 0.15, 0.34, 0.92), 22)
    rr_outline(panel, Color(0.98, 0.80, 0.35, 0.45), 22, 3)
    for i in range(3):
        var hx: float = 110.0 + float(i) * 250.0
        var td: Dictionary = towns[i]
        var col: Color = td["col"]
        rr(Rect2(hx - 62.0, y + 66.0, 124.0, 78.0), Color(0.42, 0.30, 0.22), 8)
        var roof: PackedVector2Array = PackedVector2Array([Vector2(hx - 76.0, y + 70.0), Vector2(hx + 76.0, y + 70.0), Vector2(hx, y + 22.0)])
        draw_colored_polygon(roof, col)
        rr(Rect2(hx - 18.0, y + 96.0, 36.0, 48.0), Color(0.26, 0.18, 0.14), 6)
        circ(Vector2(hx + 38.0, y + 92.0), 11.0, Color(0.98, 0.85, 0.45, 0.95))
        txt(str(td["name"]), hx, y + 168.0, 23, Color.WHITE, 170.0)
        if i == town_idx:
            var bounce: float = sin(time * 4.0) * 5.0 - cart_bob * 16.0
            var cart: Vector2 = Vector2(hx, y + 52.0 + bounce)
            rr(Rect2(cart.x - 34.0, cart.y - 16.0, 68.0, 30.0), Color(0.60, 0.40, 0.24), 7)
            circ(cart + Vector2(-22.0, 20.0), 11.0, Color(0.30, 0.20, 0.14))
            circ(cart + Vector2(22.0, 20.0), 11.0, Color(0.30, 0.20, 0.14))
            circ(cart + Vector2(-14.0, -22.0), 12.0, Color(0.95, 0.78, 0.32))
            circ(cart + Vector2(12.0, -24.0), 12.0, Color(0.45, 0.90, 0.82))
    for i in range(MAX_DAYS):
        var cx: float = W * 0.5 + (float(i) - 5.5) * 44.0
        var dot_col: Color = Color(0.98, 0.82, 0.35) if i < day else Color(1, 1, 1, 0.25)
        circ(Vector2(cx, y + 190.0 - 8.0), 8.0, dot_col)
func _draw_travel_button() -> void:
    var r: Rect2 = _travel_rect()
    var dest: Dictionary = towns[dest_idx]
    var col: Color = Color(0.72, 0.36, 0.24) if state == "play" else Color(0.36, 0.34, 0.46)
    rr(Rect2(r.position.x, r.position.y + 6.0, r.size.x, r.size.y), Color(0, 0, 0, 0.42), 20)
    rr(r, col, 20)
    rr_outline(r, Color(1, 1, 1, 0.65), 20, 4)
    txt("TRAVEL TO %s" % str(dest["name"]).to_upper(), r.position.x + r.size.x * 0.5, r.position.y + 36.0, 30, Color.WHITE, r.size.x - 24.0)
    txt("1 day + %d gold toll" % TOLL, r.position.x + r.size.x * 0.5, r.position.y + 64.0, 21, Color(1, 1, 1, 0.85), r.size.x - 24.0)
func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.34, 0.22, 0.48), Color(0.12, 0.09, 0.24))
    for i in range(6):
        var px: float = 66.0 + float(i) * 118.0
        var bob: float = sin(time * 2.4 + float(i) * 1.1) * 4.0
        var flag_col: Color = Color(0.92, 0.42, 0.36) if i % 2 == 0 else Color(0.98, 0.80, 0.35)
        var flag: PackedVector2Array = PackedVector2Array([Vector2(px, top_pad - 44.0 + bob), Vector2(px + 44.0, top_pad - 44.0 + bob), Vector2(px + 22.0, top_pad - 12.0 + bob)])
        draw_colored_polygon(flag, flag_col)
    txt("MEDIEVAL MARKET TRADER", W * 0.5, top_pad + 42.0, 38, Color.WHITE, W - 56.0)
    _draw_cards()
    _draw_town_tabs()
    _draw_rows()
    _draw_travel_button()
    _draw_market_scene()
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.95
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(36.0, H - 108.0, W - 72.0, 58.0)
    rr(pill, Color(0.18, 0.13, 0.34, 0.97), 14)
    rr_outline(pill, Color(0.98, 0.80, 0.35, 0.65), 14, 3)
    var line: String = msg if msg_t > 0.0 and msg != "" else "Buy where it is cheap, sell where it is dear."
    txt(line, W * 0.5, H - 70.0, 25, Color.WHITE, W - 110.0)
