extends Node
## Persistent save: progress, best scores, full-game ownership, settings.
## Stored locally only in user:// — nothing leaves the device.

const SAVE_PATH := "user://frontline_strike_save.cfg"
const TOTAL_MISSIONS := 6
const FREE_MISSIONS := 2 ## Missions 1-2 are the free demo.

var unlocked_mission: int = 1 ## Highest mission number the player has reached.
var best_scores: Dictionary = {}
var full_game_owned: bool = false
var music_volume: float = 0.8
var sfx_volume: float = 0.9
var touch_sensitivity: float = 1.0
var muted: bool = false

func _ready() -> void:
	load_game()

func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked_mission = int(cfg.get_value("progress", "unlocked_mission", 1))
	best_scores = cfg.get_value("progress", "best_scores", {})
	full_game_owned = bool(cfg.get_value("shop", "full_game_owned", false))
	music_volume = float(cfg.get_value("settings", "music_volume", 0.8))
	sfx_volume = float(cfg.get_value("settings", "sfx_volume", 0.9))
	touch_sensitivity = float(cfg.get_value("settings", "touch_sensitivity", 1.0))
	muted = bool(cfg.get_value("settings", "muted", false))

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_mission", unlocked_mission)
	cfg.set_value("progress", "best_scores", best_scores)
	cfg.set_value("shop", "full_game_owned", full_game_owned)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("settings", "muted", muted)
	cfg.save(SAVE_PATH)

func can_play(mission: int) -> bool:
	if mission < 1 or mission > TOTAL_MISSIONS:
		return false
	if mission > FREE_MISSIONS and not full_game_owned:
		return false
	return mission <= unlocked_mission

func needs_purchase(mission: int) -> bool:
	return mission > FREE_MISSIONS and not full_game_owned

func complete_mission(mission: int, score: int) -> void:
	var key := str(mission)
	if score > int(best_scores.get(key, 0)):
		best_scores[key] = score
	if mission < TOTAL_MISSIONS:
		unlocked_mission = maxi(unlocked_mission, mission + 1)
	save_game()

func set_full_game_owned() -> void:
	full_game_owned = true
	save_game()
