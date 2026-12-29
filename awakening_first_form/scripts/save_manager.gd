extends Node

const SAVE_PATH := "user://awakening_save.json"
const SAVE_BACKUP_PATH := "user://awakening_save.json.bak"
const SAVE_TEMP_PATH := "user://awakening_save.json.tmp"
const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)
const CURRENT_SAVE_VERSION := 9

var load_requested: bool = false
var last_load_used_backup: bool = false

func has_save() -> bool:
	return not load_save().is_empty()

func save_game(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["save_version"] = CURRENT_SAVE_VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true)

	var temp_absolute: String = ProjectSettings.globalize_path(SAVE_TEMP_PATH)
	var save_absolute: String = ProjectSettings.globalize_path(SAVE_PATH)
	var backup_absolute: String = ProjectSettings.globalize_path(SAVE_BACKUP_PATH)

	if FileAccess.file_exists(SAVE_TEMP_PATH):
		DirAccess.remove_absolute(temp_absolute)

	var file := FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось создать временное сохранение: %s" % error_string(FileAccess.get_open_error()))
		return false

	file.store_string(JSON.stringify(payload, "\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		push_error("Ошибка записи сохранения: %s" % error_string(write_error))
		DirAccess.remove_absolute(temp_absolute)
		return false

	# Keep the previous good save before replacing it.
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(SAVE_BACKUP_PATH):
			DirAccess.remove_absolute(backup_absolute)
		var backup_error: Error = DirAccess.copy_absolute(save_absolute, backup_absolute)
		if backup_error != OK:
			push_error("Не удалось создать резервную копию сохранения: %s" % error_string(backup_error))
			DirAccess.remove_absolute(temp_absolute)
			return false

	if FileAccess.file_exists(SAVE_PATH):
		var remove_error: Error = DirAccess.remove_absolute(save_absolute)
		if remove_error != OK:
			push_error("Не удалось заменить старое сохранение: %s" % error_string(remove_error))
			DirAccess.remove_absolute(temp_absolute)
			return false

	var rename_error: Error = DirAccess.rename_absolute(temp_absolute, save_absolute)
	if rename_error != OK:
		push_error("Не удалось завершить сохранение: %s" % error_string(rename_error))
		if FileAccess.file_exists(SAVE_BACKUP_PATH) and not FileAccess.file_exists(SAVE_PATH):
			DirAccess.copy_absolute(backup_absolute, save_absolute)
		return false

	return true

func load_save() -> Dictionary:
	last_load_used_backup = false
	var primary: Dictionary = _read_save_file(SAVE_PATH)
	if not primary.is_empty():
		return _migrate_save(primary)

	var backup: Dictionary = _read_save_file(SAVE_BACKUP_PATH)
	if not backup.is_empty():
		last_load_used_backup = true
		push_warning("Основное сохранение повреждено или недоступно. Загружена резервная копия.")
		return _migrate_save(backup)

	return {}

func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Не удалось открыть сохранение %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return {}

	var parser := JSON.new()
	var parse_error: Error = parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		push_warning("Сохранение %s повреждено: %s" % [path, parser.get_error_message()])
		return {}
	if not parser.data is Dictionary:
		push_warning("Сохранение %s имеет неверный формат." % path)
		return {}

	var data: Dictionary = parser.data
	if data.is_empty() or (not data.has("player_position") and not data.has("level")):
		push_warning("Сохранение %s не содержит данных персонажа." % path)
		return {}
	return data

func _migrate_save(source: Dictionary) -> Dictionary:
	var data: Dictionary = source.duplicate(true)
	if not data.has("save_version"):
		data["save_version"] = 1
	if not data.has("player_name"):
		data["player_name"] = "Путник"
	if not data.has("dragon_absorbed"):
		data["dragon_absorbed"] = int(data.get("story_stage", 0)) >= 1
	if not data.has("intro_seen"):
		data["intro_seen"] = bool(data.get("dragon_absorbed", false))
	if not data.has("world_location"):
		data["world_location"] = "forest"
	if not data.has("return_position"):
		data["return_position"] = [2600.0, 950.0]
	if not data.has("world_time_seconds"):
		data["world_time_seconds"] = 80.0
	if not data.has("market_supply_quest"):
		data["market_supply_quest"] = 0
	if not data.has("mana"):
		data["mana"] = 100.0
	if not data.has("max_mana"):
		data["max_mana"] = 100.0
	if not data.has("known_elements"):
		data["known_elements"] = ["water"]
	if not data.has("current_element"):
		data["current_element"] = "water"
	if not data.has("monster_roster"):
		data["monster_roster"] = {}
	if not data.has("construction_progress"):
		data["construction_progress"] = 0
	if not data.has("ember_cores"):
		data["ember_cores"] = 0
	if int(data.get("save_version", 1)) < 8:
		data["predator_unlocked"] = true
	return data

func delete_save() -> void:
	for path in [SAVE_PATH, SAVE_BACKUP_PATH, SAVE_TEMP_PATH]:
		if FileAccess.file_exists(path):
			var absolute_path: String = ProjectSettings.globalize_path(path)
			var error: Error = DirAccess.remove_absolute(absolute_path)
			if error != OK:
				push_warning("Не удалось удалить файл сохранения %s: %s" % [path, error_string(error)])
	load_requested = false
	last_load_used_backup = false

func get_settings() -> Dictionary:
	var config := ConfigFile.new()
	var settings := {
		"master_volume": 0.8,
		"fullscreen": false,
		"window_width": DEFAULT_WINDOW_SIZE.x,
		"window_height": DEFAULT_WINDOW_SIZE.y
	}
	if config.load(SETTINGS_PATH) == OK:
		settings["master_volume"] = clampf(float(config.get_value("audio", "master_volume", settings["master_volume"])), 0.0, 1.0)
		settings["fullscreen"] = bool(config.get_value("display", "fullscreen", settings["fullscreen"]))
		settings["window_width"] = int(config.get_value("display", "window_width", settings["window_width"]))
		settings["window_height"] = int(config.get_value("display", "window_height", settings["window_height"]))
	return settings

func save_settings(master_volume: float, fullscreen: bool, window_width: int = 1280, window_height: int = 720) -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "master_volume", clampf(master_volume, 0.0, 1.0))
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "window_width", clampi(window_width, 960, 1920))
	config.set_value("display", "window_height", clampi(window_height, 540, 1080))
	var error := config.save(SETTINGS_PATH)
	if error != OK:
		push_error("Не удалось сохранить настройки: %s" % error_string(error))
		return false
	apply_settings()
	return true

func apply_settings() -> void:
	var settings := get_settings()
	var volume := clampf(float(settings.get("master_volume", 0.8)), 0.0, 1.0)
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, -80.0 if volume <= 0.001 else linear_to_db(volume))

	var width := int(settings.get("window_width", DEFAULT_WINDOW_SIZE.x))
	var height := int(settings.get("window_height", DEFAULT_WINDOW_SIZE.y))
	var is_fullscreen := bool(settings.get("fullscreen", false))
	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(width, height))
		var screen := DisplayServer.window_get_current_screen()
		var screen_size := DisplayServer.screen_get_size(screen)
		DisplayServer.window_set_position((screen_size - Vector2i(width, height)) / 2)
