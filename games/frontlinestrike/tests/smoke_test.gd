extends SceneTree
## Headless smoke test: loads the game, opens mission 1, exercises combat paths.

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	root.add_child(main)
	await create_timer(2.2).timeout # splash -> menu
	var sm = root.get_node("SaveManager")
	print("SMOKE menu reached, owned=", sm.full_game_owned, " can_play1=", sm.can_play(1), " can_play3=", sm.can_play(3), " needs_purchase3=", sm.needs_purchase(3))
	main._start_game(1)
	await create_timer(3.5).timeout # wave banner + first wave spawns
	var world = main._world
	print("SMOKE world mission=", world.mission, " wave=", world.wave_index, " enemies=", world.enemies.size(), " queue=", world.spawn_queue.size())
	world._player_shoot()
	world._player_shoot()
	print("SMOKE after shots ammo=", world.ammo, " bullets=", world.bullets.size())
	world.spawn_explosion(world.player_pos + Vector2(120, 0), Color(1, 0.5, 0.2), 24, 260.0)
	world._damage_player(10.0)
	print("SMOKE hp after damage=", world.player_hp)
	world.start_reload()
	await create_timer(1.6).timeout
	print("SMOKE after reload ammo=", world.ammo, " reserve=", world.reserve, " enemies now=", world.enemies.size())
	if world.enemies.size() > 0:
		var before: int = world.enemies.size()
		world.enemies[0]["hp"] = 1.0
		world.bullets.append({"pos": world.enemies[0]["pos"], "vel": Vector2(10, 0), "friendly": true, "damage": 50.0, "life": 0.5})
		await create_timer(0.4).timeout
		print("SMOKE kill path: enemies ", before, " -> ", world.enemies.size(), " score=", world.score)
	print("SMOKE_OK")
	quit()
