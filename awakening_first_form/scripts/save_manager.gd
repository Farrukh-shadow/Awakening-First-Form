extends Node

const SAVE_PATH := "user://awakening_save.json"
const SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)

var load_requested: bool = false

func has_save() -> bool:
	return not load_save().is_empty()

func save_game(data: Dictionary) -> bool:
	var payload := data.duplicate(true)
	payload["save_version"] = 4
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось создать сохранение: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true

func load_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Не удалось открыть сохранение: %s" % error_string(FileAccess.get_open_error()))
		return {}
	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		push_error("Файл сохранения повреждён: %s" % parser.get_error_message())
		return {}
	if parser.data is Dictionary:
		return parser.data
	return {}

func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var absolute_path := ProjectSettings.globalize_path(SAVE_PATH)
		var error := DirAccess.remove_absolute(absolute_path)
		if error != OK:
			push_warning("Не удалось удалить сохранение: %s" % error_string(error))
	load_requested = false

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
