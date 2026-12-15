extends SceneTree
## Headless smoke test: loads the game, opens level 1, exercises the core mechanic.

func _initialize() -> void:
    var packed: PackedScene = load("res://scenes/main.tscn")
    var main = packed.instantiate()
    root.add_child(main)
    await create_timer(2.2).timeout # splash -> menu
    var sm = root.get_node("SaveManager")
    print("SMOKE menu reached, owned=", sm.full_game_owned, " can_play1=", sm.can_play(1), " can_play_locked=", sm.can_play(3), " needs_purchase_locked=", sm.needs_purchase(3))
    main._start_game(1)
    await create_timer(1.2).timeout
    var world = main._world
    var before: int = world.score
    var res: Dictionary = world.smoke_exercise()
    await create_timer(1.2).timeout
    print("SMOKE exercise=", res, " score ", before, " -> ", world.score)
    if not bool(res.get("ok", false)):
        print("SMOKE_FAIL")
        quit(1)
        return
    print("SMOKE_OK")
    quit()
