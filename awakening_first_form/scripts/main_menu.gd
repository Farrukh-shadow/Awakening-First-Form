extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const PROLOGUE_SCENE := "res://scenes/prologue.tscn"
const CRYSTAL_CAVERN_SCENE := "res://scenes/crystal_cavern.tscn"
const AMBER_GROVE_SCENE := "res://scenes/amber_grove.tscn"
const SLIME_TEXTURE: Texture2D = preload("res://assets/characters/slime_player.png")
const GROUND_TEXTURE: Texture2D = preload("res://assets/environment/forest_ground_large.png")
const RESOLUTIONS: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900)]

var _menu_buttons: VBoxContainer
var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_content: VBoxContainer
var _volume_slider: HSlider
var _volume_value_label: Label
var _fullscreen_check: CheckBox
var _resolution_picker: OptionButton
var _settings_status: Label
var _new_game_dialog: ConfirmationDialog

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveManager.apply_settings()
	_build_background()
	_build_main_layout()
	_build_modal_layer()
	_build_dialogs()

func _build_background() -> void:
	var background := TextureRect.new()
	background.name = "ForestMenuBackground"
	background.texture = GROUND_TEXTURE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.modulate = Color(0.35, 0.51, 0.40, 1.0)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.045, 0.035, 0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

func _build_main_layout() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	margin.add_child(columns)

	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(480, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.065, 0.050, 0.78), Color(0.23, 0.49, 0.35, 0.95), 12))
	columns.add_child(left_panel)

	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	left_panel.add_child(left)

	var eyebrow := _label("ИНДИ- RPG  •  PIXEL FANTASY", 13, Color(0.61, 0.92, 0.73))
	left.add_child(eyebrow)

	var title := _label("AWAKENING", 42, Color(0.96, 1.0, 0.88))
	title.add_theme_font_size_override("font_size", 42)
	left.add_child(title)

	var subtitle := _label("П Е Р В А Я   Ф О Р М А", 18, Color(0.49, 0.88, 0.77))
	left.add_child(subtitle)

	var description := _label("Ты переродился в неизвестном мире.\nТвоё путешествие начинается с одной\nмаленькой слизи.", 14, Color(0.85, 0.92, 0.83))
	description.add_theme_constant_override("line_spacing", 4)
	left.add_child(description)

	var divider := HSeparator.new()
	divider.add_theme_color_override("separator", Color(0.27, 0.52, 0.37, 0.8))
	left.add_child(divider)

	_menu_buttons = VBoxContainer.new()
	_menu_buttons.add_theme_constant_override("separation", 6)
	_menu_buttons.custom_minimum_size.x = 340
	left.add_child(_menu_buttons)

	_add_menu_button("НОВАЯ ИГРА", _on_new_game_pressed, true)
	_add_menu_button("ЗАГРУЗИТЬ ИГРУ", _on_load_game_pressed)
	_add_menu_button("НАСТРОЙКИ", _show_settings)
	_add_menu_button("О РАЗРАБОТЧИКАХ", _show_about)
	_add_menu_button("ВЫХОД", _on_exit_pressed)

	var right := CenterContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(right)

	var art_column := VBoxContainer.new()
	art_column.alignment = BoxContainer.ALIGNMENT_CENTER
	art_column.add_theme_constant_override("separation", 18)
	right.add_child(art_column)

	var glow := PanelContainer.new()
	glow.custom_minimum_size = Vector2(260, 260)
	glow.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.15, 0.12, 0.42), Color(0.30, 0.72, 0.56, 0.55), 150))
	art_column.add_child(glow)
	var art_center := CenterContainer.new()
	glow.add_child(art_center)
	var slime_art := TextureRect.new()
	slime_art.texture = SLIME_TEXTURE
	slime_art.custom_minimum_size = Vector2(220, 220)
	slime_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slime_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	slime_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art_center.add_child(slime_art)

	var caption := _label("МАЛЕНЬКАЯ ФОРМА.\nБЕСКОНЕЧНЫЙ ПОТЕНЦИАЛ.", 15, Color(0.85, 0.96, 0.88))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_column.add_child(caption)

	var footer := _label("WASD — движение     ЛКМ — атака     Esc — меню", 11, Color(0.68, 0.80, 0.70))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_top = -23
	footer.offset_bottom = -5
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)

func _build_modal_layer() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.name = "ModalBackdrop"
	_modal_backdrop.color = Color(0.008, 0.025, 0.020, 0.82)
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.visible = false
	_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_backdrop.z_index = 20
	add_child(_modal_backdrop)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(480, 360)
	_center_control(_modal_panel, 480.0, 360.0)
	_modal_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.085, 0.065, 0.99), Color(0.38, 0.72, 0.51, 1.0), 12))
	_modal_backdrop.add_child(_modal_panel)

	_modal_content = VBoxContainer.new()
	_modal_content.add_theme_constant_override("separation", 12)
	_modal_panel.add_child(_modal_content)

func _build_dialogs() -> void:
	_new_game_dialog = ConfirmationDialog.new()
	_new_game_dialog.title = "Начать новую игру?"
	_new_game_dialog.dialog_text = "Старое сохранение будет удалено. Начать новое приключение?"
	_new_game_dialog.ok_button_text = "Начать"
	_new_game_dialog.cancel_button_text = "Отмена"
	_new_game_dialog.confirmed.connect(_start_new_game)
	add_child(_new_game_dialog)

func _add_menu_button(text_value: String, callback: Callable, primary: bool = false, disabled: bool = false) -> void:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(340, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.94, 1.0, 0.91))
	button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	var normal_color := Color(0.12, 0.35, 0.25, 0.98) if primary else Color(0.045, 0.14, 0.105, 0.97)
	button.add_theme_stylebox_override("normal", _panel_style(normal_color, Color(0.31, 0.60, 0.43), 8))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.17, 0.45, 0.31, 1.0), Color(0.64, 0.91, 0.66), 8))
	button.add_theme_stylebox_override("pressed", _panel_style(Color(0.07, 0.22, 0.16, 1.0), Color(0.40, 0.75, 0.52), 8))
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.06, 0.10, 0.08, 0.72), Color(0.18, 0.27, 0.20), 8))
	button.pressed.connect(AudioManager.play_ui_click)
	button.pressed.connect(callback)
	_menu_buttons.add_child(button)

func _show_settings() -> void:
	_open_modal()
	_clear_modal()
	_modal_panel.custom_minimum_size = Vector2(500, 410)
	_center_control(_modal_panel, 500.0, 410.0)
	_modal_content.add_child(_label("НАСТРОЙКИ", 27, Color(0.78, 0.97, 0.83)))

	var settings := SaveManager.get_settings()
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(_label("ГРОМКОСТЬ МАСТЕР", 14, Color(0.90, 0.96, 0.88)))
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 1.0
	_volume_slider.step = 0.01
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.value = float(settings.get("master_volume", 0.8))
	_volume_slider.focus_mode = Control.FOCUS_ALL
	volume_row.add_child(_volume_slider)
	_volume_value_label = _label("%d%%" % roundi(_volume_slider.value * 100.0), 14, Color(0.80, 0.94, 0.83))
	_volume_value_label.custom_minimum_size.x = 52
	volume_row.add_child(_volume_value_label)
	_modal_content.add_child(volume_row)
	_volume_slider.value_changed.connect(_on_volume_changed)

	_modal_content.add_child(_label("РАЗРЕШЕНИЕ ОКНА", 14, Color(0.90, 0.96, 0.88)))
	_resolution_picker = OptionButton.new()
	_resolution_picker.custom_minimum_size.y = 40
	_resolution_picker.focus_mode = Control.FOCUS_ALL
	for resolution in RESOLUTIONS:
		_resolution_picker.add_item("%d × %d" % [resolution.x, resolution.y])
	var selected_resolution := _find_resolution_index(int(settings.get("window_width", 1280)), int(settings.get("window_height", 720)))
	_resolution_picker.select(selected_resolution)
	_modal_content.add_child(_resolution_picker)
	_resolution_picker.item_selected.connect(_on_resolution_selected)

	_fullscreen_check = CheckBox.new()
	_fullscreen_check.text = "Полноэкранный режим"
	_fullscreen_check.button_pressed = bool(settings.get("fullscreen", false))
	_fullscreen_check.focus_mode = Control.FOCUS_ALL
	_fullscreen_check.add_theme_color_override("font_color", Color(0.92, 0.97, 0.89))
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_modal_content.add_child(_fullscreen_check)

	var sound_button := _make_modal_button("ПРОВЕРИТЬ ЗВУК", _test_sound)
	_modal_content.add_child(sound_button)
	_settings_status = _label("Изменения сохраняются автоматически.", 12, Color(0.66, 0.91, 0.72))
	_modal_content.add_child(_settings_status)
	_modal_content.add_child(_make_modal_button("НАЗАД В МЕНЮ", _close_modal, true))
	_update_resolution_enabled()

func _show_about() -> void:
	_open_modal()
	_clear_modal()
	_modal_panel.custom_minimum_size = Vector2(500, 320)
	_center_control(_modal_panel, 500.0, 320.0)
	_modal_content.add_child(_label("О РАЗРАБОТЧИКАХ", 26, Color(0.78, 0.97, 0.83)))
	_modal_content.add_child(_label("AWAKENING: FIRST FORM", 18, Color(0.94, 1.0, 0.91)))
	_modal_content.add_child(_label("Небольшая 2D Action RPG о перерождении\nи эволюции необычного существа.\n\nРазработка: Фаррух + ChatGPT\nДвижок: Godot 4.8 · Язык: GDScript\nВерсия: 0.7.0", 15, Color(0.82, 0.91, 0.83)))
	_modal_content.add_child(_make_modal_button("НАЗАД В МЕНЮ", _close_modal, true))

func _open_modal() -> void:
	_modal_backdrop.visible = true

func _clear_modal() -> void:
	for child in _modal_content.get_children():
		child.queue_free()

func _close_modal() -> void:
	AudioManager.play_ui_click()
	_modal_backdrop.visible = false

func _make_modal_button(text_value: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 42)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.95, 1.0, 0.92))
	var color := Color(0.12, 0.35, 0.25, 1.0) if primary else Color(0.055, 0.16, 0.12, 1.0)
	button.add_theme_stylebox_override("normal", _panel_style(color, Color(0.32, 0.59, 0.43), 8))
	button.add_theme_stylebox_override("hover", _panel_style(Color(0.17, 0.43, 0.31, 1.0), Color(0.58, 0.86, 0.63), 8))
	button.pressed.connect(AudioManager.play_ui_click)
	button.pressed.connect(callback)
	return button

func _on_volume_changed(value: float) -> void:
	_volume_value_label.text = "%d%%" % roundi(value * 100.0)
	_persist_settings()

func _on_fullscreen_toggled(_enabled: bool) -> void:
	_persist_settings()
	_update_resolution_enabled()

func _on_resolution_selected(_index: int) -> void:
	_persist_settings()

func _persist_settings() -> void:
	var resolution := RESOLUTIONS[_resolution_picker.selected]
	var saved := SaveManager.save_settings(
		_volume_slider.value,
		_fullscreen_check.button_pressed,
		resolution.x,
		resolution.y
	)
	if is_instance_valid(_settings_status):
		_settings_status.text = "Настройки сохранены." if saved else "Не удалось сохранить настройки."

func _update_resolution_enabled() -> void:
	if is_instance_valid(_resolution_picker) and is_instance_valid(_fullscreen_check):
		_resolution_picker.disabled = _fullscreen_check.button_pressed

func _test_sound() -> void:
	AudioManager.play_test_sound()
	_settings_status.text = "Проверочный звук воспроизведён."

func _find_resolution_index(width: int, height: int) -> int:
	for index in RESOLUTIONS.size():
		if RESOLUTIONS[index] == Vector2i(width, height):
			return index
	return 1

func _on_new_game_pressed() -> void:
	AudioManager.play_ui_click()
	if SaveManager.has_save():
		_new_game_dialog.popup_centered()
	else:
		_start_new_game()

func _start_new_game() -> void:
	AudioManager.play_ui_click()
	SaveManager.delete_save()
	SaveManager.load_requested = false
	var change_error: Error = get_tree().change_scene_to_file(PROLOGUE_SCENE)
	if change_error != OK:
		push_error("Не удалось открыть пролог: %s" % error_string(change_error))

func _show_missing_save() -> void:
	_open_modal()
	_clear_modal()
	_modal_panel.custom_minimum_size = Vector2(480, 250)
	_center_control(_modal_panel, 480.0, 250.0)
	_modal_content.add_child(_label("СОХРАНЕНИЕ НЕ НАЙДЕНО", 23, Color(0.94, 0.78, 0.63)))
	_modal_content.add_child(_label("Сохранение отсутствует или повреждено. Если резервная копия доступна, игра восстановит её автоматически.", 14, Color(0.85, 0.91, 0.85)))
	_modal_content.add_child(_make_modal_button("НАЧАТЬ НОВУЮ ИГРУ", _start_new_game, true))
	_modal_content.add_child(_make_modal_button("ЗАКРЫТЬ", _close_modal))

func _on_load_game_pressed() -> void:
	AudioManager.play_ui_click()
	var save_data: Dictionary = SaveManager.load_save()
	if save_data.is_empty():
		_show_missing_save()
		return
	SaveManager.load_requested = true
	var target_scene := GAME_SCENE
	match str(save_data.get("world_location", "forest")):
		"crystal_cavern":
			target_scene = CRYSTAL_CAVERN_SCENE
		"amber_grove":
			target_scene = AMBER_GROVE_SCENE
	var change_error: Error = get_tree().change_scene_to_file(target_scene)
	if change_error != OK:
		SaveManager.load_requested = false
		push_error("Не удалось загрузить игру: %s" % error_string(change_error))
		_show_missing_save()

func _on_exit_pressed() -> void:
	AudioManager.play_ui_click()
	get_tree().quit()

func _label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _center_control(control: Control, width: float, height: float) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 0.5
	control.anchor_right = 0.5
	control.anchor_bottom = 0.5
	control.offset_left = -width * 0.5
	control.offset_top = -height * 0.5
	control.offset_right = width * 0.5
	control.offset_bottom = height * 0.5

func _panel_style(background: Color, border: Color, radius: int = 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	if key == KEY_ESCAPE and _modal_backdrop.visible:
		_close_modal()
		get_viewport().set_input_as_handled()
