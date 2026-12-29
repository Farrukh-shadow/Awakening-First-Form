extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const CAVE_TEXTURE: Texture2D = preload("res://assets/environment/prologue_cave.svg")
const SLIME_PORTRAIT: Texture2D = preload("res://assets/ui/slime_portrait.png")
const DRAGON_PORTRAIT: Texture2D = preload("res://assets/characters/sealed_dragon.png")
const WORLD_START := Vector2(1536.0, 900.0)

const STORY_STEPS: Array[Dictionary] = [
	{
		"speaker": "ВОСПОМИНАНИЕ",
		"text": "Когда-то ты был человеком. У тебя была обычная жизнь, планы и мечты. Но однажды твоя жизнь оборвалась. Ты умер — и мир погрузился в тишину.",
		"portrait": "slime"
	},
	{
		"speaker": "ПРОБУЖДЕНИЕ",
		"text": "Ты снова ощущаешь себя. Вокруг темно, слышен шум подземной воды, а вместо рук и ног — мягкое, упругое тело. Ты переродился маленькой синей слизью в незнакомом мире.",
		"portrait": "slime"
	},
	{
		"speaker": "НЕИЗВЕСТНЫЙ ГОЛОС",
		"text": "Эй... маленький слизень. Ты меня слышишь? Не бойся. Я не причиню тебе вреда.",
		"portrait": "dragon"
	},
	{
		"speaker": "ВЕЛДОР · ДРЕВНИЙ ДРАКОН",
		"text": "Меня зовут Велдор. Когда-то я свободно летал над этим миром, но древняя магия заключила меня в печать. Я не могу покинуть круг, а века одиночества почти стёрли мои воспоминания.",
		"portrait": "dragon"
	},
	{
		"speaker": "ВЕЛДОР",
		"text": "В тебе чувствуется необычная способность: ты можешь поглощать и сохранять сущность других существ. Возможно, так мы сможем перенести печать внутрь твоего ядра. Но сначала... как мне тебя называть?",
		"portrait": "dragon"
	}
]

var _step: int = 0
var _chosen_name: String = ""
var _speaker_label: Label
var _body_label: Label
var _portrait: TextureRect
var _name_edit: LineEdit
var _primary_button: Button
var _status_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_interface()
	_render_step()

func _build_interface() -> void:
	var background := TextureRect.new()
	background.name = "CaveBackground"
	background.texture = CAVE_TEXTURE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(background)

	var shade := ColorRect.new()
	shade.color = Color(0.008, 0.015, 0.045, 0.26)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var chapter := Label.new()
	chapter.text = "AWAKENING  ·  ПЕРВАЯ ФОРМА"
	chapter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	chapter.anchor_left = 0.5
	chapter.anchor_right = 0.5
	chapter.offset_left = -300
	chapter.offset_top = 26
	chapter.offset_right = 300
	chapter.offset_bottom = 62
	chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chapter.add_theme_font_size_override("font_size", 22)
	chapter.add_theme_color_override("font_color", Color(0.78, 0.94, 1.0))
	chapter.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.06, 1.0))
	chapter.add_theme_constant_override("shadow_offset_x", 2)
	chapter.add_theme_constant_override("shadow_offset_y", 2)
	chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(chapter)

	var panel := PanelContainer.new()
	panel.name = "PrologueDialoguePanel"
	panel.anchor_left = 0.035
	panel.anchor_right = 0.965
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_top = -258
	panel.offset_bottom = -22
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.012, 0.032, 0.075, 0.94)
	panel_style.border_color = Color(0.22, 0.72, 0.94, 0.95)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(14)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 15)
	_speaker_label.add_theme_color_override("font_color", Color(0.52, 0.88, 1.0))
	content.add_child(_speaker_label)

	var dialogue_row := HBoxContainer.new()
	dialogue_row.add_theme_constant_override("separation", 18)
	content.add_child(dialogue_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(126, 126)
	var portrait_style := StyleBoxFlat.new()
	portrait_style.bg_color = Color(0.035, 0.09, 0.16, 1.0)
	portrait_style.border_color = Color(0.25, 0.65, 0.86, 0.8)
	portrait_style.set_border_width_all(1)
	portrait_style.set_corner_radius_all(10)
	portrait_frame.add_theme_stylebox_override("panel", portrait_style)
	dialogue_row.add_child(portrait_frame)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.custom_minimum_size = Vector2(118, 118)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(_portrait)

	_body_label = Label.new()
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_font_size_override("font_size", 17)
	_body_label.add_theme_color_override("font_color", Color(0.93, 0.97, 1.0))
	_body_label.add_theme_constant_override("line_spacing", 5)
	dialogue_row.add_child(_body_label)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 12)
	content.add_child(action_row)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Введи имя своего персонажа..."
	_name_edit.text = "Аэри"
	_name_edit.max_length = 18
	_name_edit.custom_minimum_size = Vector2(280, 42)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.visible = false
	_name_edit.focus_mode = Control.FOCUS_ALL
	action_row.add_child(_name_edit)
	_name_edit.text_submitted.connect(_on_name_submitted)

	_status_label = Label.new()
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.63))
	action_row.add_child(_status_label)

	_primary_button = Button.new()
	_primary_button.custom_minimum_size = Vector2(250, 42)
	_primary_button.focus_mode = Control.FOCUS_ALL
	_primary_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_primary_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_primary_button.add_theme_font_size_override("font_size", 15)
	_primary_button.add_theme_color_override("font_color", Color(0.95, 1.0, 1.0))
	_primary_button.add_theme_stylebox_override("normal", _button_style(Color(0.04, 0.31, 0.46, 1.0), Color(0.24, 0.78, 0.96)))
	_primary_button.add_theme_stylebox_override("hover", _button_style(Color(0.06, 0.43, 0.61, 1.0), Color(0.55, 0.91, 1.0)))
	_primary_button.add_theme_stylebox_override("pressed", _button_style(Color(0.025, 0.20, 0.32, 1.0), Color(0.20, 0.65, 0.84)))
	_primary_button.pressed.connect(_on_primary_pressed)
	action_row.add_child(_primary_button)

func _render_step() -> void:
	_status_label.text = ""
	_name_edit.visible = false

	if _step < STORY_STEPS.size():
		var entry: Dictionary = STORY_STEPS[_step]
		_speaker_label.text = str(entry["speaker"])
		_body_label.text = str(entry["text"])
		_portrait.texture = DRAGON_PORTRAIT if str(entry["portrait"]) == "dragon" else SLIME_PORTRAIT
		_primary_button.text = "ДАЛЕЕ"
	elif _step == 5:
		_speaker_label.text = "НОВОЕ ИМЯ"
		_body_label.text = "У каждого существа должно быть имя. Я мог бы назвать тебя сам, но пусть это будет твоё решение. Какое имя станет началом новой жизни?"
		_portrait.texture = DRAGON_PORTRAIT
		_name_edit.visible = true
		_name_edit.grab_focus()
		_name_edit.select_all()
		_primary_button.text = "ПОДТВЕРДИТЬ ИМЯ"
	elif _step == 6:
		_speaker_label.text = "ВЕЛДОР · КЛЯТВА"
		_body_label.text = "Хорошее имя, %s. Я доверяю тебе свою сущность. Поглоти меня и перенеси печать в своё ядро. Снаружи я исчезну, но моё сознание останется внутри — пока мы не найдём способ освободить меня." % _chosen_name
		_portrait.texture = DRAGON_PORTRAIT
		_primary_button.text = "ПРИНЯТЬ ДАР"
	else:
		_speaker_label.text = "ПРОЛОГ ЗАВЕРШЁН"
		_body_label.text = "%s, твой путь начинается. Теперь ты маленькая слизь с разумом Великого мудреца и древней силой, запечатанной внутри. Исследуй мир, становись сильнее и найди способ однажды освободить своего нового союзника." % _chosen_name
		_portrait.texture = SLIME_PORTRAIT
		_primary_button.text = "НАЧАТЬ ПУТЕШЕСТВИЕ"

func _on_primary_pressed() -> void:
	AudioManager.play_ui_click()
	if _step < STORY_STEPS.size():
		_step += 1
		_render_step()
		return
	if _step == 5:
		_confirm_player_name()
		return
	if _step == 6:
		_step = 7
		_render_step()
		return
	_finish_prologue()

func _on_name_submitted(_value: String) -> void:
	_confirm_player_name()

func _confirm_player_name() -> void:
	_chosen_name = _name_edit.text.strip_edges()
	if _chosen_name.length() < 2:
		_status_label.text = "Имя должно содержать хотя бы 2 символа."
		_name_edit.grab_focus()
		return
	if _chosen_name.length() > 18:
		_chosen_name = _chosen_name.substr(0, 18)
	_step = 6
	_render_step()

func _finish_prologue() -> void:
	var initial_save: Dictionary = {
		"player_position": [WORLD_START.x, WORLD_START.y],
		"player_name": _chosen_name,
		"dragon_absorbed": true,
		"intro_seen": true,
		"story_stage": 1,
		"health": 100,
		"max_health": 100,
		"level": 1,
		"current_xp": 0,
		"xp_to_next": 30,
		"attack_damage": 20,
		"move_speed": 175.0,
		"gel_count": 0,
		"mana": 100.0,
		"max_mana": 100.0,
		"known_elements": ["water"],
		"current_element": "water",
		"monster_roster": {},
		"construction_progress": 0,
		"wood_count": 0,
		"stone_count": 0,
		"arcane_cores": 0,
		"skill_points": 0,
		"unlocked_skills": [],
		"evolution_stage": 0,
		"great_sage_unlocked": true,
		"predator_unlocked": true,
		"gluttony_unlocked": false,
		"guardian_defeated": false,
		"has_camp": false,
		"house_count": 0,
		"has_workshop": false,
		"has_watchtower": false,
		"water_mastery": false,
		"regeneration_core": false
	}
	if not SaveManager.save_game(initial_save):
		_status_label.text = "Не удалось создать сохранение. Проверь свободное место и повтори."
		return

	SaveManager.load_requested = true
	var change_error: Error = get_tree().change_scene_to_file(GAME_SCENE)
	if change_error != OK:
		SaveManager.load_requested = false
		_status_label.text = "Не удалось открыть игровой мир: %s" % error_string(change_error)

func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
