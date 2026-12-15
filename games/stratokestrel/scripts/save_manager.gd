extends Node
## Persistent save: progress, best scores, full-game ownership, settings.
## Stored locally only in user:// — nothing leaves the device.

const SAVE_PATH := "user://stratokestrel_save.cfg"
const TOTAL_LEVELS := 6
const FREE_LEVELS := 2 ## First levels are the free demo.

var unlocked_level: int = 1 ## Highest level number the player has reached.
var best_scores: Dictionary = {}
var best_extra: Dictionary = {} ## Best times / laps / misc per level (string values).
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
	unlocked_level = int(cfg.get_value("progress", "unlocked_level", 1))
	best_scores = cfg.get_value("progress", "best_scores", {})
	best_extra = cfg.get_value("progress", "best_extra", {})
	full_game_owned = bool(cfg.get_value("shop", "full_game_owned", false))
	music_volume = float(cfg.get_value("settings", "music_volume", 0.8))
	sfx_volume = float(cfg.get_value("settings", "sfx_volume", 0.9))
	touch_sensitivity = float(cfg.get_value("settings", "touch_sensitivity", 1.0))
	muted = bool(cfg.get_value("settings", "muted", false))

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked_level", unlocked_level)
	cfg.set_value("progress", "best_scores", best_scores)
	cfg.set_value("progress", "best_extra", best_extra)
	cfg.set_value("shop", "full_game_owned", full_game_owned)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "touch_sensitivity", touch_sensitivity)
	cfg.set_value("settings", "muted", muted)
	cfg.save(SAVE_PATH)

func can_play(level: int) -> bool:
	if level < 1 or level > TOTAL_LEVELS:
		return false
	if level > FREE_LEVELS and not full_game_owned:
		return false
	return level <= unlocked_level

func needs_purchase(level: int) -> bool:
	return level > FREE_LEVELS and not full_game_owned

func complete_level(level: int, score: int, extra: String = "") -> void:
	var key := str(level)
	if score > int(best_scores.get(key, 0)):
		best_scores[key] = score
	if extra != "":
		best_extra[key] = extra
	if level < TOTAL_LEVELS:
		unlocked_level = maxi(unlocked_level, level + 1)
	save_game()

func set_full_game_owned() -> void:
	full_game_owned = true
	save_game()
