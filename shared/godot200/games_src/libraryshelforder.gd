extends "res://scripts/game_base.gd"
## Library Shelf Order — landscape sorting. A book arrives on the
## returns cart showing its title, genre and author. Tap the shelf
## section that matches its genre: FICTION, SCIENCE, HISTORY or
## POETRY. Shelve 14 books to win. A wrong shelf is a strike, and
## so is letting the cart timer bar run out. 3 strikes and the
## library closes early. The timer gets shorter as you shelve more.

const QUOTA: int = 14
const MAX_STRIKES: int = 3
const GENRES: Array = ["FICTION", "SCIENCE", "HISTORY", "POETRY"]
const GENRE_COLS: Array = [
    Color(0.82, 0.38, 0.46), Color(0.30, 0.62, 0.92),
    Color(0.88, 0.64, 0.28), Color(0.56, 0.48, 0.92),
]
const TITLES: Array = [
    ["The Dragon Gate", "Secret of the Cove", "A Knight in June",
        "The Clockwork Cat", "Mystery Manor", "The Last Lighthouse"],
    ["Rockets and Stars", "How Plants Grow", "The Human Body",
        "Volcanoes Up Close", "Ocean Explorers", "Robots at Work"],
    ["Kings and Castles", "The Roman Roads", "Sailors of Old",
        "Ancient Egypt", "The Great Builders", "Maps of Empires"],
    ["Songs of the Moon", "A Garden of Rhymes", "Winter Verses",
        "The Singing River", "Stars in My Pocket", "Little Lanterns"],
]
const SURNAMES: Array = ["Hart", "Vale", "Brooks", "Nair", "Osei", "Lind",
    "Marsh", "Quill", "Reyes", "Stone", "Wren", "Yusuf"]

var book_genre: int = 0
var book_title: String = ""
var book_author: String = ""
var shelved: int = 0
var strikes: int = 0
var shelf_counts: Array = [0, 0, 0, 0]
var timer: float = 12.0
var timer_max: float = 12.0
var shake_t: float = 0.0
var flash_shelf: int = -1
var flash_t: float = 0.0
var state: String = "play"
var msg: String = ""
var msg_t: float = 0.0
var particles: Array = []

func meta() -> Dictionary:
    return {"title": "Library Shelf Order",
        "tagline": "Every book belongs on its own shelf!",
        "howto": ["Read the book on the returns cart.",
            "Tap the shelf that matches its genre.",
            "FICTION, SCIENCE, HISTORY or POETRY.",
            "Shelve 14 books before the timer runs out. 3 strikes loses."],
        "bg": Color(0.36, 0.24, 0.16), "accent": Color(0.98, 0.80, 0.45),
        "accent2": Color(0.55, 0.85, 0.95)}

func start_game() -> void:
    shelved = 0
    strikes = 0
    shelf_counts = [0, 0, 0, 0]
    shake_t = 0.0
    flash_shelf = -1
    flash_t = 0.0
    state = "play"
    particles = []
    _next_book()
    msg = "Tap the shelf that matches the book's genre!"
    msg_t = 3.4
    _update_hud()

func _next_book() -> void:
    book_genre = rng.randi_range(0, 3)
    var options: Array = TITLES[book_genre]
    book_title = String(options[rng.randi_range(0, options.size() - 1)])
    var initial: String = String.chr(rng.randi_range(65, 90))
    book_author = "by %s. %s" % [initial,
        String(SURNAMES[rng.randi_range(0, SURNAMES.size() - 1)])]
    timer_max = maxf(7.0, 12.0 - float(shelved) * 0.35)
    timer = timer_max

func _card_rect() -> Rect2:
    return Rect2(40.0, top_pad + 26.0, 372.0, 408.0)

func _shelf_rect(i: int) -> Rect2:
    var sw: float = 392.0
    var sh: float = 196.0
    var x: float = 440.0 + float(i % 2) * (sw + 20.0)
    var y: float = top_pad + 26.0 + float(i / 2) * (sh + 16.0)
    return Rect2(x, y, sw, sh)

func _update_hud() -> void:
    if ctx != null:
        ctx.set_hud("SHELVED %d/%d   STRIKES %d/%d" % [shelved, QUOTA,
            strikes, MAX_STRIKES])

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
            ctx.end_game(false, "LIBRARY CLOSED - %d BOOKS SHELVED" % shelved)

func shelve(i: int) -> bool:
    if state != "play" or i < 0 or i > 3:
        return false
    var rect: Rect2 = _shelf_rect(i)
    if i == book_genre:
        shelved += 1
        shelf_counts[i] = int(shelf_counts[i]) + 1
        flash_shelf = i
        flash_t = 0.7
        var col: Color = GENRE_COLS[i]
        _burst(rect.get_center() + Vector2(0, -40), col, 16)
        _burst(rect.get_center() + Vector2(0, -40), Color(0.99, 0.85, 0.40), 10)
        var bonus: int = 0
        if timer > timer_max * 0.6:
            bonus = 50
        if ctx != null:
            ctx.add_score(100 + bonus)
        _sfx("coin", 1.0 + float(mini(shelved, 8)) * 0.04)
        msg = "\"%s\" shelved under %s! +%d" % [book_title,
            String(GENRES[i]), 100 + bonus]
        msg_t = 2.2
        _update_hud()
        if shelved >= QUOTA:
            state = "over"
            _sfx("win")
            if ctx != null:
                ctx.add_score(300)
                ctx.end_game(true, "ALL BOOKS IN ORDER - LIBRARY TIDY!")
            return true
        _next_book()
        return true
    shake_t = 0.7
    _burst(_card_rect().get_center(), Color(0.96, 0.42, 0.36), 12)
    _strike("That book is %s, not %s!" % [String(GENRES[book_genre]),
        String(GENRES[i])])
    return false

func process_game(delta: float) -> void:
    time += delta
    if msg_t > 0.0:
        msg_t -= delta
    if shake_t > 0.0:
        shake_t -= delta
    if flash_t > 0.0:
        flash_t -= delta
    if state == "play":
        timer -= delta
        if timer <= 0.0:
            shake_t = 0.7
            _strike("The cart timer ran out on \"%s\"!" % book_title)
            if state == "play":
                _next_book()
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
            if _shelf_rect(i).grow(8.0).has_point(p):
                shelve(i)
                return

func smoke_exercise() -> Dictionary:
    var before: int = shelved
    var ok_shelve: bool = shelve(book_genre)
    return {"ok": ok_shelve and shelved > before,
        "shelved": shelved, "strikes": strikes}

func _draw_genre_icon(i: int, center: Vector2, scale: float) -> void:
    if i == 0:
        # dragon-ish swirl with a star (fiction)
        star(center + Vector2(0, -6) * scale, 30.0 * scale, Color(0.99, 0.85, 0.40))
        draw_arc(center + Vector2(0, 16) * scale, 26.0 * scale, 0.1 * PI,
            0.9 * PI, 20, Color.WHITE, 6.0 * scale, true)
    elif i == 1:
        # rocket (science)
        var body: PackedVector2Array = PackedVector2Array([
            center + Vector2(0, -38) * scale, center + Vector2(17, -8) * scale,
            center + Vector2(17, 24) * scale, center + Vector2(-17, 24) * scale,
            center + Vector2(-17, -8) * scale])
        draw_colored_polygon(body, Color(0.96, 0.97, 0.99))
        circ(center + Vector2(0, -6) * scale, 9.0 * scale, Color(0.36, 0.70, 0.96))
        var fin_l: PackedVector2Array = PackedVector2Array([
            center + Vector2(-17, 6) * scale, center + Vector2(-34, 30) * scale,
            center + Vector2(-17, 30) * scale])
        var fin_r: PackedVector2Array = PackedVector2Array([
            center + Vector2(17, 6) * scale, center + Vector2(34, 30) * scale,
            center + Vector2(17, 30) * scale])
        draw_colored_polygon(fin_l, Color(0.92, 0.42, 0.38))
        draw_colored_polygon(fin_r, Color(0.92, 0.42, 0.38))
        var flame: PackedVector2Array = PackedVector2Array([
            center + Vector2(-11, 28) * scale, center + Vector2(11, 28) * scale,
            center + Vector2(0, 46) * scale])
        draw_colored_polygon(flame, Color(0.99, 0.68, 0.28))
    elif i == 2:
        # castle (history)
        rr(Rect2(center.x - 30 * scale, center.y - 6 * scale,
            60 * scale, 40 * scale), Color(0.94, 0.88, 0.78), 4)
        rr(Rect2(center.x - 42 * scale, center.y - 30 * scale,
            24 * scale, 64 * scale), Color(0.98, 0.92, 0.82), 4)
        rr(Rect2(center.x + 18 * scale, center.y - 30 * scale,
            24 * scale, 64 * scale), Color(0.98, 0.92, 0.82), 4)
        for k in range(3):
            rr(Rect2(center.x + (-42.0 + float(k) * 9.0) * scale,
                center.y - 42 * scale, 7 * scale, 14 * scale),
                Color(0.98, 0.92, 0.82), 2)
            rr(Rect2(center.x + (18.0 + float(k) * 9.0) * scale,
                center.y - 42 * scale, 7 * scale, 14 * scale),
                Color(0.98, 0.92, 0.82), 2)
        rr(Rect2(center.x - 10 * scale, center.y + 8 * scale,
            20 * scale, 26 * scale), Color(0.45, 0.30, 0.18), 8)
        var flag: PackedVector2Array = PackedVector2Array([
            center + Vector2(0, -44) * scale, center + Vector2(26, -36) * scale,
            center + Vector2(0, -28) * scale])
        draw_colored_polygon(flag, Color(0.92, 0.42, 0.38))
        draw_line(center + Vector2(0, -44) * scale, center + Vector2(0, -18) * scale,
            Color(0.45, 0.30, 0.18), 4.0 * scale)
    else:
        # crescent moon and stars (poetry)
        circ(center + Vector2(-4, 0) * scale, 30.0 * scale, Color(0.99, 0.90, 0.55))
        circ(center + Vector2(12, -10) * scale, 25.0 * scale,
            Color(0.56, 0.48, 0.92))
        star(center + Vector2(30, 18) * scale, 12.0 * scale, Color.WHITE)
        star(center + Vector2(-32, 26) * scale, 9.0 * scale, Color.WHITE)

func _draw_book_card() -> void:
    var card: Rect2 = _card_rect()
    var shake: float = sin(time * 42.0) * 5.0 if shake_t > 0.0 else 0.0
    var rect: Rect2 = Rect2(card.position.x + shake, card.position.y,
        card.size.x, card.size.y)
    var col: Color = GENRE_COLS[book_genre]
    txt("RETURNS CART", rect.get_center().x, rect.position.y - 12, 28,
        Color(0.98, 0.88, 0.66), rect.size.x)
    rr(Rect2(rect.position.x, rect.position.y + 8, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.32), 22)
    rr(rect, Color(0.97, 0.93, 0.84), 22)
    rr_outline(rect, Color(0.55, 0.38, 0.22), 22, 4)
    # the book itself: cover, spine band, pages
    var book: Rect2 = Rect2(rect.position.x + 56, rect.position.y + 34,
        rect.size.x - 112, 252)
    rr(Rect2(book.position.x + 10, book.position.y + 8, book.size.x, book.size.y),
        Color(0.99, 0.98, 0.94), 10)
    rr(book, col, 12)
    rr(Rect2(book.position.x, book.position.y, 30, book.size.y),
        Color(col.r * 0.72, col.g * 0.72, col.b * 0.78), 12)
    rr(Rect2(book.position.x + 44, book.position.y + 22, book.size.x - 66, 4),
        Color(1, 1, 1, 0.75), 2)
    rr(Rect2(book.position.x + 44, book.position.y + book.size.y - 30,
        book.size.x - 66, 4), Color(1, 1, 1, 0.75), 2)
    circ(Vector2(book.get_center().x + 14, book.position.y + 92), 52,
        Color(1, 1, 1, 0.92))
    _draw_genre_icon(book_genre, Vector2(book.get_center().x + 14,
        book.position.y + 92), 0.95)
    txt(book_title, book.get_center().x + 14, book.position.y + 188, 31,
        Color.WHITE, book.size.x - 52.0)
    txt(book_author, book.get_center().x + 14, book.position.y + 228, 26,
        Color(1, 1, 1, 0.92), book.size.x - 52.0)
    # genre plaque under the book
    var plaque: Rect2 = Rect2(rect.position.x + 66, rect.position.y + 302,
        rect.size.x - 132, 56)
    rr(plaque, col, 14)
    rr_outline(plaque, Color(1, 1, 1, 0.9), 14, 3)
    txt(String(GENRES[book_genre]), plaque.get_center().x,
        plaque.get_center().y + 12, 34, Color.WHITE, plaque.size.x - 16.0)
    # cart wheels
    circ(Vector2(rect.position.x + 62, rect.position.y + rect.size.y + 16), 17,
        Color(0.30, 0.22, 0.16))
    circ(Vector2(rect.position.x + rect.size.x - 62,
        rect.position.y + rect.size.y + 16), 17, Color(0.30, 0.22, 0.16))
    circ(Vector2(rect.position.x + 62, rect.position.y + rect.size.y + 16), 7,
        Color(0.80, 0.70, 0.55))
    circ(Vector2(rect.position.x + rect.size.x - 62,
        rect.position.y + rect.size.y + 16), 7, Color(0.80, 0.70, 0.55))
    # cart timer bar
    var frac: float = clampf(timer / timer_max, 0.0, 1.0)
    var bar: Rect2 = Rect2(rect.position.x + 8, rect.position.y + rect.size.y + 42,
        rect.size.x - 16, 30)
    rr(bar, Color(0, 0, 0, 0.45), 13)
    var tcol: Color = Color(0.55, 0.92, 0.58)
    if frac < 0.28:
        tcol = Color(0.97, 0.42, 0.36) if int(time * 4.0) % 2 == 0 \
            else Color(0.98, 0.62, 0.30)
    elif frac < 0.55:
        tcol = Color(0.98, 0.78, 0.32)
    if frac > 0.01:
        rr(Rect2(bar.position.x, bar.position.y, bar.size.x * frac, bar.size.y),
            tcol, 13)
    rr_outline(bar, Color(1, 1, 1, 0.75), 13, 3)
    txt("CART TIMER  %ds" % maxi(0, int(ceil(timer))), bar.get_center().x,
        bar.get_center().y + 9, 24, Color(0.16, 0.12, 0.08), bar.size.x - 20.0)

func _draw_shelf(i: int) -> void:
    var rect: Rect2 = _shelf_rect(i)
    var col: Color = GENRE_COLS[i]
    rr(Rect2(rect.position.x, rect.position.y + 7, rect.size.x, rect.size.y),
        Color(0, 0, 0, 0.32), 18)
    rr(rect, Color(0.46, 0.32, 0.20), 18)
    rr(Rect2(rect.position.x + 12, rect.position.y + 12, rect.size.x - 24,
        rect.size.y - 24), Color(0.60, 0.43, 0.27), 14)
    if i == flash_shelf and flash_t > 0.0:
        var pulse: float = 0.55 + sin(time * 10.0) * 0.35
        rr_outline(rect.grow(4.0), Color(0.65, 0.98, 0.62, pulse), 20, 7)
    else:
        rr_outline(rect, Color(0.34, 0.22, 0.13), 18, 4)
    # decorative book spines on the shelf board
    var board_y: float = rect.position.y + rect.size.y - 40.0
    var spine_cols: Array = [Color(0.85, 0.45, 0.42), Color(0.42, 0.68, 0.90),
        Color(0.52, 0.85, 0.55), Color(0.95, 0.78, 0.38),
        Color(0.72, 0.55, 0.92), Color(0.95, 0.60, 0.75)]
    for k in range(11):
        var sw2: float = 24.0 + float((k * 7 + i * 3) % 3) * 5.0
        var sh2: float = 78.0 + float((k * 11 + i * 5) % 4) * 9.0
        var sx: float = rect.position.x + 26.0 + float(k) * 31.0
        var scol: Color = spine_cols[(k + i * 2) % spine_cols.size()]
        rr(Rect2(sx, board_y - sh2, sw2, sh2), scol, 4)
        rr(Rect2(sx + 4, board_y - sh2 + 10, sw2 - 8, 4),
            Color(1, 1, 1, 0.65), 2)
        rr(Rect2(sx + 4, board_y - 18, sw2 - 8, 4), Color(1, 1, 1, 0.45), 2)
    rr(Rect2(rect.position.x + 16, board_y, rect.size.x - 32, 16),
        Color(0.38, 0.26, 0.16), 6)
    # genre plaque with icon and count of books shelved here
    var plaque: Rect2 = Rect2(rect.position.x + 62, rect.position.y + 16,
        rect.size.x - 124, 58)
    rr(plaque, col, 14)
    rr_outline(plaque, Color(1, 1, 1, 0.9), 14, 3)
    circ(Vector2(plaque.position.x + 36, plaque.get_center().y), 24,
        Color(1, 1, 1, 0.94))
    _draw_genre_icon(i, Vector2(plaque.position.x + 36, plaque.get_center().y), 0.48)
    txt(String(GENRES[i]), plaque.get_center().x + 26,
        plaque.get_center().y + 12, 34, Color.WHITE, plaque.size.x - 96.0)
    var count: int = int(shelf_counts[i])
    if count > 0:
        circ(Vector2(rect.position.x + rect.size.x - 34, rect.position.y + 34),
            24, Color(0.99, 0.85, 0.40))
        ring(Vector2(rect.position.x + rect.size.x - 34, rect.position.y + 34),
            24, Color(0.55, 0.38, 0.14), 3.0)
        txt(str(count), rect.position.x + rect.size.x - 34,
            rect.position.y + 44, 28, Color(0.40, 0.26, 0.08), 44)

func _draw() -> void:
    if ctx == null:
        return
    grad_bg(Color(0.55, 0.40, 0.27), Color(0.38, 0.26, 0.17))
    # wall panelling and hanging lamps
    for k in range(6):
        var px: float = 30.0 + float(k) * 212.0
        rr_outline(Rect2(px, top_pad + 6, 186, H - top_pad - 96),
            Color(1, 1, 1, 0.10), 14, 3)
    for k in range(3):
        var lx: float = 300.0 + float(k) * 340.0
        draw_line(Vector2(lx, top_pad - 30), Vector2(lx, top_pad + 8),
            Color(0.30, 0.20, 0.12), 5.0)
        var shade: PackedVector2Array = PackedVector2Array([
            Vector2(lx - 16, top_pad + 6), Vector2(lx + 16, top_pad + 6),
            Vector2(lx + 34, top_pad + 34), Vector2(lx - 34, top_pad + 34)])
        draw_colored_polygon(shade, Color(0.30, 0.62, 0.52))
        circ(Vector2(lx, top_pad + 40), 11, Color(1.0, 0.90, 0.60, 0.95))
        circ(Vector2(lx, top_pad + 52), 34, Color(1.0, 0.88, 0.55, 0.14))
    _draw_book_card()
    for i in range(4):
        _draw_shelf(i)
    for p in particles:
        var pd: Dictionary = p
        var ppos: Vector2 = pd["pos"]
        var pcol: Color = pd["col"]
        var a2: float = 1.0 - float(pd["t"]) / 0.9
        circ(ppos, 6.0 * a2 + 2.0, Color(pcol.r, pcol.g, pcol.b, a2))
    var pill: Rect2 = Rect2(40, H - 56, W - 80, 46)
    rr(pill, Color(0.24, 0.15, 0.09, 0.95), 13)
    var line: String = msg if msg_t > 0.0 and msg != "" else \
        "Tap the shelf section that matches the book's genre."
    txt(line, W * 0.5, H - 25, 26, Color.WHITE, W - 120.0)
