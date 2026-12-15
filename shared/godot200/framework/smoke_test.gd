extends SceneTree
## Headless smoke test: menu -> play -> exercise core mechanic -> pause/resume.

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	root.add_child(main)
	await create_timer(0.6).timeout
	print("SMOKE state=", main.state, " title=", main.meta.get("title", "?"))
	main._start_play()
	await create_timer(1.0).timeout
	var res: Dictionary = main.world.smoke_exercise()
	await create_timer(1.0).timeout
	print("SMOKE exercise=", res, " score=", main.score, " state=", main.state)
	if main.state == "playing":
		main._pause()
		await create_timer(0.2).timeout
		main._resume()
	if not bool(res.get("ok", false)):
		print("SMOKE_FAIL")
		quit(1)
		return
	print("SMOKE_OK")
	quit()
