extends SceneTree

func _initialize() -> void:
    var packed: PackedScene = load("res://scenes/main.tscn")
    var main = packed.instantiate()
    root.add_child(main)
    await create_timer(2.2).timeout
    main._start_game(1)
    await create_timer(1.0).timeout
    var w = main._world
    w.finished = false
    w._start_level()
    var steps := 0
    while not w.finished and steps < 900:
        steps += 1
        var target: Vector2 = w.pad_a.get_center()
        var wp := target
        if w.hero_a.y > 470.0:
            wp = Vector2(340, 380)
        elif w.hero_a.y > 260.0 and absf(w.hero_a.x - 548.0) > 60.0:
            wp = Vector2(548, 260)
        var d: Vector2 = wp - w.hero_a
        var mv := Vector2.ZERO
        if d.length() > 8.0:
            mv = d.normalized() * 265.0 * 0.03
        w._step(0.03, mv)
        if steps % 25 == 0 and steps <= 300:
            print("step ", steps, " A=", w.hero_a, " B=", w.hero_b)
    print("END finished=", w.finished, " A=", w.hero_a, " B=", w.hero_b, " lives=", w.lives)
    quit()
