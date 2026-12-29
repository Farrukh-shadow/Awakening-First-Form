extends CanvasLayer

var level_label: Label
var health_label: Label
var xp_label: Label
var health_bar: ProgressBar
var xp_bar: ProgressBar
var stamina_bar: ProgressBar
var stamina_label: Label
var mana_bar: ProgressBar
var mana_label: Label
var element_label: Label
var status_label: Label
var skill_slot_labels: Array[TextureRect] = []
var skill_slot_cooldown_labels: Array[Label] = []
var skill_slot_panels: Array[Button] = []
var game_over_panel: PanelContainer
var pause_overlay: ColorRect
var progression_overlay: ColorRect
var settings_overlay: ColorRect
var _settings_volume_slider: HSlider
var _settings_volume_value: Label
var _settings_fullscreen_check: CheckBox
var _settings_resolution_picker: OptionButton
var _settings_feedback: Label
var save_status_label: Label
var progression_content: VBoxContainer
var progression_title: Label
var _player: SlimePlayer
var _progression_tab: String = "inventory"
var inventory_badge: Label
var skill_points_badge: Label
var region_banner: PanelContainer
var region_banner_label: Label
var _status_tween: Tween
var _displayed_level: int = 0
var _clock_refresh_timer: float = 0.0

const UI_ICON_WATER: Texture2D = preload("res://assets/ui/skill_water.png")
const UI_ICON_BURST: Texture2D = preload("res://assets/ui/skill_burst.png")
const UI_ICON_SHIELD: Texture2D = preload("res://assets/ui/skill_shield.png")
const UI_ICON_PREDATOR: Texture2D = preload("res://assets/ui/skill_predator.svg")
const UI_ICON_BAG: Texture2D = preload("res://assets/ui/inventory_bag.png")
const UI_ICON_SKILL_TREE: Texture2D = preload("res://assets/ui/skill_tree.png")
const UI_ICON_MENU: Texture2D = preload("res://assets/ui/menu_icon.png")
const UI_ICON_PORTRAIT: Texture2D = preload("res://assets/ui/slime_portrait.png")
const UI_SKILL_ICONS: Array[Texture2D] = [UI_ICON_WATER, UI_ICON_BURST, UI_ICON_SHIELD, UI_ICON_PREDATOR]
const SETTINGS_RESOLUTIONS: Array[Vector2i] = [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1600, 900)]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()

func _process(delta: float) -> void:
	_clock_refresh_timer += delta
	if _clock_refresh_timer >= 1.0:
		_clock_refresh_timer = 0.0
		_update_region_banner()

func set_player(player: SlimePlayer) -> void:
	_player = player
	_update_region_banner()
	if not _player.progression_changed.is_connected(_on_progression_changed):
		_player.progression_changed.connect(_on_progression_changed)
	if not _player.stamina_changed.is_connected(update_stamina):
		_player.stamina_changed.connect(update_stamina)
	if not _player.skill_cooldown_changed.is_connected(update_skill_cooldown):
		_player.skill_cooldown_changed.connect(update_skill_cooldown)
	if not _player.shield_state_changed.is_connected(update_shield_state):
		_player.shield_state_changed.connect(update_shield_state)
	if not _player.mana_changed.is_connected(update_mana):
		_player.mana_changed.connect(update_mana)
	if not _player.element_changed.is_connected(update_element):
		_player.element_changed.connect(update_element)
	_on_progression_changed(_player.gel_count, _player.skill_points, _player.unlocked_skills)
	update_stamina(_player.stamina, _player.max_stamina, false)
	update_mana(_player.mana, _player.max_mana)
	update_element(_player.current_element)
	var cooldown_totals: Array[float] = [3.0, 7.0, 12.0, 16.0]
	for slot in range(cooldown_totals.size()):
		update_skill_cooldown(slot, _player.get_skill_cooldown(slot), cooldown_totals[slot])

func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	add_child(root)

	# Compact player card: portrait, level, HP, XP and stamina.
	var profile_panel := PanelContainer.new()
	profile_panel.position = Vector2(14, 14)
	profile_panel.custom_minimum_size = Vector2(286, 108)
	profile_panel.size = Vector2(286, 108)
	var profile_style := _make_panel_style(Color(0.018, 0.052, 0.045, 0.90))
	profile_style.border_color = Color(0.35, 0.62, 0.48, 0.95)
	profile_style.set_border_width_all(1)
	profile_style.set_corner_radius_all(10)
	profile_style.content_margin_left = 8
	profile_style.content_margin_right = 8
	profile_style.content_margin_top = 7
	profile_style.content_margin_bottom = 7
	profile_panel.add_theme_stylebox_override("panel", profile_style)
	profile_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(profile_panel)

	var profile_row := HBoxContainer.new()
	profile_row.add_theme_constant_override("separation", 9)
	profile_panel.add_child(profile_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(62, 62)
	var portrait_style := _make_panel_style(Color(0.08, 0.20, 0.19, 1.0))
	portrait_style.border_color = Color(0.34, 0.77, 0.73, 0.95)
	portrait_style.set_border_width_all(1)
	portrait_style.content_margin_left = 2
	portrait_style.content_margin_right = 2
	portrait_style.content_margin_top = 2
	portrait_style.content_margin_bottom = 2
	portrait_frame.add_theme_stylebox_override("panel", portrait_style)
	profile_row.add_child(portrait_frame)

	var portrait := TextureRect.new()
	portrait.texture = UI_ICON_PORTRAIT
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.custom_minimum_size = Vector2(56, 56)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(portrait)

	var profile_info := VBoxContainer.new()
	profile_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_info.add_theme_constant_override("separation", 2)
	profile_row.add_child(profile_info)

	level_label = _new_label("УР. 01 · ОБЫЧНАЯ СЛИЗЬ", 12, Color(0.91, 0.97, 0.83))
	profile_info.add_child(level_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 5)
	profile_info.add_child(hp_row)
	health_label = _new_label("100/100", 9, Color(1.0, 0.72, 0.68))
	health_label.custom_minimum_size.x = 48
	hp_row.add_child(health_label)
	health_bar = _new_bar(Color(0.88, 0.27, 0.27), Vector2(0, 7))
	health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(health_bar)

	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 5)
	profile_info.add_child(xp_row)
	xp_label = _new_label("0/30", 9, Color(0.68, 0.88, 1.0))
	xp_label.custom_minimum_size.x = 48
	xp_row.add_child(xp_label)
	xp_bar = _new_bar(Color(0.27, 0.70, 0.94), Vector2(0, 6))
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_row.add_child(xp_bar)

	var stamina_row := HBoxContainer.new()
	stamina_row.add_theme_constant_override("separation", 5)
	profile_info.add_child(stamina_row)
	stamina_label = _new_label("ВЫН", 8, Color(0.79, 0.94, 0.70))
	stamina_label.custom_minimum_size.x = 38
	stamina_row.add_child(stamina_label)
	stamina_bar = _new_bar(Color(0.60, 0.86, 0.35), Vector2(0, 5))
	stamina_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stamina_bar.tooltip_text = "Выносливость — расходуется при беге на Shift"
	stamina_row.add_child(stamina_bar)

	var mana_row := HBoxContainer.new()
	mana_row.add_theme_constant_override("separation", 5)
	profile_info.add_child(mana_row)
	mana_label = _new_label("МАНА", 8, Color(0.70, 0.82, 1.0))
	mana_label.custom_minimum_size.x = 38
	mana_row.add_child(mana_label)
	mana_bar = _new_bar(Color(0.48, 0.45, 0.92), Vector2(0, 5))
	mana_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mana_bar.tooltip_text = "Мана расходуется на стихийные навыки и дарование имён гоблинам"
	mana_row.add_child(mana_bar)
	element_label = _new_label("ВОДА", 8, Color(0.66, 0.84, 1.0))
	element_label.custom_minimum_size.x = 38
	mana_row.add_child(element_label)

	# Icon-only utility buttons at the upper-right corner.
	var inventory_button := _make_corner_button(UI_ICON_BAG, Vector2(-176, 14), Vector2(-128, 62), "Сумка · I")
	inventory_button.name = "InventoryButton"
	inventory_button.pressed.connect(_open_inventory)
	root.add_child(inventory_button)
	var skills_button := _make_corner_button(UI_ICON_SKILL_TREE, Vector2(-120, 14), Vector2(-72, 62), "Древо навыков · K")
	skills_button.name = "SkillsButton"
	skills_button.pressed.connect(_open_skills)
	root.add_child(skills_button)
	var pause_button := _make_corner_button(UI_ICON_MENU, Vector2(-64, 12), Vector2(-12, 64), "Игровое меню · Esc", true)
	pause_button.name = "PauseButton"
	pause_button.pressed.connect(_open_pause_menu)
	root.add_child(pause_button)

	inventory_badge = _make_count_badge(root, Vector2(-139, 7), "0", Color(0.96, 0.72, 0.34))
	skill_points_badge = _make_count_badge(root, Vector2(-83, 7), "0", Color(0.72, 0.55, 1.0))

	# A short region title gives the forest a stronger sense of place.
	_build_region_banner(root)

	# Small, unobtrusive status toast.
	var status_panel := PanelContainer.new()
	status_panel.anchor_left = 0.5
	status_panel.anchor_right = 0.5
	status_panel.anchor_top = 1.0
	status_panel.anchor_bottom = 1.0
	status_panel.offset_left = -230
	status_panel.offset_top = -116
	status_panel.offset_right = 230
	status_panel.offset_bottom = -88
	var status_style := _make_panel_style(Color(0.018, 0.055, 0.047, 0.82))
	status_style.border_color = Color(0.23, 0.48, 0.39, 0.8)
	status_style.set_border_width_all(1)
	status_style.set_corner_radius_all(8)
	status_style.content_margin_left = 10
	status_style.content_margin_right = 10
	status_style.content_margin_top = 3
	status_style.content_margin_bottom = 3
	status_panel.add_theme_stylebox_override("panel", status_style)
	status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(status_panel)
	status_label = _new_label("Исследуй лес и открывай новые формы.", 10, Color(0.83, 0.94, 0.86))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_panel.add_child(status_label)

	_build_skill_hotbar(root)

	var controls := _new_label("WASD ходьба · Shift бег · ЛКМ удар\nE собрать · F поговорить · 1–3 навыки · 4 Хищник · C стихия · B поселение", 9, Color(0.73, 0.83, 0.76))
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	controls.offset_left = 16
	controls.offset_top = -48
	controls.offset_right = 560
	controls.offset_bottom = -12
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(controls)

	_build_game_over(root)
	_build_pause_overlay(root)
	_build_progression_overlay(root)
	_build_settings_overlay(root)
	_refresh_hud_badges()

func _build_region_banner(root: Control) -> void:
	region_banner = PanelContainer.new()
	region_banner.anchor_left = 0.5
	region_banner.anchor_right = 0.5
	region_banner.anchor_top = 0.0
	region_banner.anchor_bottom = 0.0
	region_banner.offset_left = -168
	region_banner.offset_top = 14
	region_banner.offset_right = 168
	region_banner.offset_bottom = 58
	var style := _make_panel_style(Color(0.02, 0.07, 0.06, 0.84))
	style.border_color = Color(0.48, 0.72, 0.51, 0.78)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	region_banner.add_theme_stylebox_override("panel", style)
	region_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(region_banner)
	region_banner_label = _new_label("ЗЕЛЁНЫЙ ПРЕДЕЛ", 13, Color(0.86, 0.96, 0.76))
	region_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	region_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	region_banner.add_child(region_banner_label)

func _update_region_banner() -> void:
	if _player == null or not is_instance_valid(region_banner_label):
		return
	var hour: int = int(floor(_player.world_time_seconds / 10.0)) % 24
	var minute: int = int(floor(fmod(_player.world_time_seconds, 10.0) * 6.0))
	var clock_text := "%02d:%02d" % [hour, minute]
	match _player.world_location:
		"crystal_cavern":
			region_banner_label.text = "КРИСТАЛЬНЫЙ ГРОТ · " + clock_text
			region_banner_label.add_theme_color_override("font_color", Color(0.73, 0.91, 1.0))
		"amber_grove":
			region_banner_label.text = "ЯНТАРНАЯ РОЩА · " + clock_text
			region_banner_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.40))
		_:
			region_banner_label.text = "ЗЕЛЁНЫЙ ПРЕДЕЛ · " + clock_text
			region_banner_label.add_theme_color_override("font_color", Color(0.86, 0.96, 0.76))

func _make_count_badge(root: Control, top_right_offset: Vector2, initial_text: String, badge_color: Color) -> Label:
	var badge := _new_label(initial_text, 9, Color(0.08, 0.10, 0.08))
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.custom_minimum_size = Vector2(18, 18)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = top_right_offset.x
	badge.offset_top = top_right_offset.y
	badge.offset_right = top_right_offset.x + 18
	badge.offset_bottom = top_right_offset.y + 18
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = badge_color
	badge_style.border_color = Color(0.97, 0.96, 0.82)
	badge_style.set_border_width_all(1)
	badge_style.set_corner_radius_all(9)
	badge_style.content_margin_left = 0
	badge_style.content_margin_right = 0
	badge_style.content_margin_top = 0
	badge_style.content_margin_bottom = 0
	badge.add_theme_stylebox_override("normal", badge_style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	root.add_child(badge)
	return badge

func _refresh_hud_badges() -> void:
	if _player == null:
		return
	if inventory_badge != null:
		inventory_badge.text = str(_player.gel_count)
		inventory_badge.visible = _player.gel_count > 0
	if skill_points_badge != null:
		skill_points_badge.text = str(_player.skill_points)
		skill_points_badge.visible = _player.skill_points > 0

func _show_status(message: String) -> void:
	if status_label == null:
		return
	status_label.text = message
	status_label.modulate.a = 1.0
	if _status_tween != null and _status_tween.is_running():
		_status_tween.kill()
	_status_tween = create_tween()
	_status_tween.tween_interval(3.0)
	_status_tween.tween_property(status_label, "modulate:a", 0.45, 0.8)

func _build_skill_hotbar(root: Control) -> void:
	var hotbar := HBoxContainer.new()
	hotbar.anchor_left = 0.5
	hotbar.anchor_right = 0.5
	hotbar.anchor_top = 1.0
	hotbar.anchor_bottom = 1.0
	hotbar.offset_left = -148
	hotbar.offset_top = -82
	hotbar.offset_right = 148
	hotbar.offset_bottom = -12
	hotbar.add_theme_constant_override("separation", 8)
	hotbar.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(hotbar)

	var skill_names: Array[String] = ["Стихийный снаряд", "Волна слизи", "Пузырный щит", "Хищник"]
	var skill_hints: Array[String] = [
		"Снаряд выбранной стихии · 8 маны · 3 сек.",
		"Круговая волна и отбрасывание · 18 маны · 7 сек.",
		"Снижает получаемый урон на 65% · 22 маны · 12 сек.",
		"Фиолетовая воронка поглощения · 30 маны · 16 сек."
	]
	for i in range(4):
		var panel := Button.new()
		panel.name = "ActiveSkillButton%d" % (i + 1)
		panel.process_mode = Node.PROCESS_MODE_ALWAYS
		panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
		panel.text = ""
		panel.custom_minimum_size = Vector2(66, 66)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		panel.focus_mode = Control.FOCUS_ALL
		var panel_style := _make_panel_style(Color(0.018, 0.055, 0.075, 0.94))
		panel_style.border_color = Color(0.30, 0.64, 0.76, 0.95)
		panel_style.set_border_width_all(1)
		panel_style.set_corner_radius_all(9)
		panel_style.content_margin_left = 2
		panel_style.content_margin_right = 2
		panel_style.content_margin_top = 2
		panel_style.content_margin_bottom = 2
		panel.add_theme_stylebox_override("normal", panel_style)
		panel.add_theme_stylebox_override("hover", _round_button_style(Color(0.08, 0.20, 0.25, 1.0), Color(0.55, 0.88, 1.0)))
		panel.add_theme_stylebox_override("pressed", _round_button_style(Color(0.03, 0.12, 0.18, 1.0), Color(0.35, 0.72, 0.94)))
		panel.tooltip_text = "%s\n%s\nКлавиша %d · нажми мышью" % [skill_names[i], skill_hints[i], i + 1]
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.pressed.connect(_use_hotbar_skill.bind(i))
		hotbar.add_child(panel)
		skill_slot_panels.append(panel)

		var slot_content := Control.new()
		slot_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(slot_content)

		var icon_view := TextureRect.new()
		icon_view.texture = UI_SKILL_ICONS[i]
		icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_view.position = Vector2(5, 5)
		icon_view.size = Vector2(52, 52)
		icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_content.add_child(icon_view)
		skill_slot_labels.append(icon_view)

		var key_badge := _new_label(str(i + 1), 9, Color(0.95, 0.98, 0.91))
		key_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_badge.position = Vector2(2, 1)
		key_badge.size = Vector2(15, 15)
		var key_style := StyleBoxFlat.new()
		key_style.bg_color = Color(0.025, 0.07, 0.08, 0.94)
		key_style.border_color = Color(0.37, 0.76, 0.84, 0.95)
		key_style.set_border_width_all(1)
		key_style.set_corner_radius_all(4)
		key_style.content_margin_left = 0
		key_style.content_margin_right = 0
		key_style.content_margin_top = 0
		key_style.content_margin_bottom = 0
		key_badge.add_theme_stylebox_override("normal", key_style)
		key_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_content.add_child(key_badge)

		var cooldown := _new_label("", 9, Color(1.0, 0.91, 0.68))
		cooldown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cooldown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cooldown.anchor_left = 0.0
		cooldown.anchor_right = 1.0
		cooldown.anchor_top = 1.0
		cooldown.anchor_bottom = 1.0
		cooldown.offset_left = 0
		cooldown.offset_top = -17
		cooldown.offset_right = 0
		cooldown.offset_bottom = -1
		cooldown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_content.add_child(cooldown)
		skill_slot_cooldown_labels.append(cooldown)

func _use_hotbar_skill(slot: int) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as SlimePlayer
	if _player != null and _player.has_method("use_active_skill"):
		_player.use_active_skill(slot)

func update_mana(current_mana: float, maximum_mana: float) -> void:
	if mana_bar == null:
		return
	mana_bar.max_value = maximum_mana
	mana_bar.value = current_mana
	mana_label.text = "МАНА"
	mana_label.tooltip_text = "Мана: %d / %d" % [roundi(current_mana), roundi(maximum_mana)]

func update_element(element_name: String) -> void:
	if element_label == null:
		return
	var labels := {
		"water": "ВОДА",
		"fire": "ОГОНЬ",
		"earth": "ЗЕМЛЯ",
		"wind": "ВЕТЕР",
		"light": "СВЕТ",
		"dark": "ТЬМА"
	}
	var colors := {
		"water": Color(0.66, 0.84, 1.0),
		"fire": Color(1.0, 0.57, 0.31),
		"earth": Color(0.75, 0.83, 0.48),
		"wind": Color(0.57, 0.94, 0.83),
		"light": Color(1.0, 0.89, 0.52),
		"dark": Color(0.82, 0.55, 1.0)
	}
	element_label.text = str(labels.get(element_name, "ВОДА"))
	element_label.add_theme_color_override("font_color", colors.get(element_name, Color(0.66, 0.84, 1.0)))
	element_label.tooltip_text = "Текущая стихия · C — переключить"

func update_stamina(current_stamina: float, max_stamina: float, sprinting: bool) -> void:
	if stamina_bar == null:
		return
	stamina_bar.max_value = max_stamina
	stamina_bar.value = current_stamina
	stamina_label.text = "БЕГ" if sprinting else "SP"
	stamina_label.add_theme_color_override("font_color", Color(1.0, 0.83, 0.46) if sprinting else Color(0.76, 0.94, 0.75))

func update_skill_cooldown(slot: int, remaining: float, _total: float) -> void:
	if slot < 0 or slot >= skill_slot_cooldown_labels.size():
		return
	var ready := remaining <= 0.0
	skill_slot_cooldown_labels[slot].text = "" if ready else "%.1f" % remaining
	skill_slot_cooldown_labels[slot].add_theme_color_override("font_color", Color(0.50, 0.94, 0.80) if ready else Color(1.0, 0.84, 0.52))
	if slot < skill_slot_panels.size():
		skill_slot_panels[slot].modulate = Color.WHITE if ready else Color(0.72, 0.77, 0.78)

func update_shield_state(active: bool) -> void:
	if status_label == null:
		return
	if active:
		_show_status("Пузырный щит активен · получаемый урон −65%")
	else:
		_show_status("Пузырный щит рассеялся")

func _make_corner_button(icon_texture: Texture2D, top_left: Vector2, bottom_right: Vector2, hint: String, round_button: bool = false) -> Button:
	var button := Button.new()
	button.text = ""
	button.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = top_left.x
	button.offset_top = top_left.y
	button.offset_right = bottom_right.x
	button.offset_bottom = bottom_right.y
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.tooltip_text = hint
	button.add_theme_stylebox_override("normal", _round_button_style(Color(0.018, 0.065, 0.058, 0.94), Color(0.34, 0.65, 0.51), round_button))
	button.add_theme_stylebox_override("hover", _round_button_style(Color(0.10, 0.25, 0.20, 1.0), Color(0.67, 0.91, 0.65), round_button))
	button.add_theme_stylebox_override("pressed", _round_button_style(Color(0.05, 0.16, 0.13, 1.0), Color(0.42, 0.77, 0.55), round_button))
	if icon_texture != null:
		var icon_view := TextureRect.new()
		icon_view.texture = icon_texture
		icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_view.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		icon_view.offset_left = -17
		icon_view.offset_top = -17
		icon_view.offset_right = 17
		icon_view.offset_bottom = 17
		icon_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon_view)
	button.pressed.connect(AudioManager.play_ui_click)
	return button

func _build_pause_overlay(root: Control) -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.color = Color(0.015, 0.035, 0.029, 0.80)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(pause_overlay)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 430)
	_center_control(panel, 380.0, 430.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.035, 0.085, 0.067, 0.99)))
	pause_overlay.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)
	var title := _new_label("ИГРОВОЕ МЕНЮ", 25, Color(0.73, 0.96, 0.80))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var hint := _new_label("Путешествие приостановлено", 13, Color(0.76, 0.85, 0.77))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
	content.add_child(_make_menu_button("ПРОДОЛЖИТЬ", _close_pause_menu, true))
	content.add_child(_make_menu_button("СОХРАНИТЬ ИГРУ", _save_current_game))
	var settings_button := _make_menu_button("НАСТРОЙКИ", _open_game_settings)
	settings_button.name = "PauseSettingsButton"
	content.add_child(settings_button)
	content.add_child(_make_menu_button("В ГЛАВНОЕ МЕНЮ", _return_to_title))
	content.add_child(_make_menu_button("ВЫЙТИ ИЗ ИГРЫ", _quit_game))
	save_status_label = _new_label("", 12, Color(0.63, 0.94, 0.72))
	save_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(save_status_label)

func _build_settings_overlay(root: Control) -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.name = "SettingsOverlay"
	settings_overlay.color = Color(0.008, 0.025, 0.021, 0.90)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.visible = false
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(settings_overlay)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 360)
	_center_control(panel, 460.0, 360.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.025, 0.075, 0.058, 0.99)))
	settings_overlay.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	panel.add_child(content)

	var title := _new_label("НАСТРОЙКИ ИГРЫ", 25, Color(0.76, 0.97, 0.82))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var settings := SaveManager.get_settings()
	content.add_child(_new_label("ГРОМКОСТЬ", 13, Color(0.89, 0.95, 0.88)))
	var volume_row := HBoxContainer.new()
	volume_row.add_theme_constant_override("separation", 10)
	content.add_child(volume_row)
	_settings_volume_slider = HSlider.new()
	_settings_volume_slider.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_volume_slider.min_value = 0.0
	_settings_volume_slider.max_value = 1.0
	_settings_volume_slider.step = 0.01
	_settings_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_volume_slider.value = float(settings.get("master_volume", 0.8))
	volume_row.add_child(_settings_volume_slider)
	_settings_volume_value = _new_label("%d%%" % roundi(_settings_volume_slider.value * 100.0), 13, Color(0.83, 0.94, 0.84))
	_settings_volume_value.custom_minimum_size.x = 48
	volume_row.add_child(_settings_volume_value)
	_settings_volume_slider.value_changed.connect(_on_game_volume_changed)

	_settings_fullscreen_check = CheckBox.new()
	_settings_fullscreen_check.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_fullscreen_check.text = "Полноэкранный режим"
	_settings_fullscreen_check.button_pressed = bool(settings.get("fullscreen", false))
	_settings_fullscreen_check.add_theme_color_override("font_color", Color(0.91, 0.96, 0.90))
	_settings_fullscreen_check.toggled.connect(_persist_game_settings)
	content.add_child(_settings_fullscreen_check)

	content.add_child(_new_label("РАЗРЕШЕНИЕ", 13, Color(0.89, 0.95, 0.88)))
	_settings_resolution_picker = OptionButton.new()
	_settings_resolution_picker.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings_resolution_picker.custom_minimum_size.y = 40
	for resolution in SETTINGS_RESOLUTIONS:
		_settings_resolution_picker.add_item("%d × %d" % [resolution.x, resolution.y])
	_settings_resolution_picker.select(_find_game_resolution(
		int(settings.get("window_width", 1280)),
		int(settings.get("window_height", 720))
	))
	_settings_resolution_picker.item_selected.connect(_persist_game_settings)
	content.add_child(_settings_resolution_picker)

	_settings_feedback = _new_label("Изменения сохраняются автоматически.", 12, Color(0.66, 0.91, 0.72))
	_settings_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_settings_feedback)
	content.add_child(_make_menu_button("ГОТОВО", _close_game_settings, true))

func _find_game_resolution(width: int, height: int) -> int:
	for index in SETTINGS_RESOLUTIONS.size():
		if SETTINGS_RESOLUTIONS[index] == Vector2i(width, height):
			return index
	return 1

func _on_game_volume_changed(value: float) -> void:
	_settings_volume_value.text = "%d%%" % roundi(value * 100.0)
	_persist_game_settings()

func _persist_game_settings(_value: Variant = null) -> void:
	if not is_instance_valid(_settings_volume_slider):
		return
	var resolution := SETTINGS_RESOLUTIONS[_settings_resolution_picker.selected]
	var saved := SaveManager.save_settings(
		_settings_volume_slider.value,
		_settings_fullscreen_check.button_pressed,
		resolution.x,
		resolution.y
	)
	_settings_feedback.text = "Настройки сохранены." if saved else "Не удалось сохранить настройки."

func _open_game_settings() -> void:
	settings_overlay.visible = true
	get_tree().paused = true

func _close_game_settings() -> void:
	settings_overlay.visible = false
	if not pause_overlay.visible and not progression_overlay.visible:
		get_tree().paused = false

func _build_progression_overlay(root: Control) -> void:
	progression_overlay = ColorRect.new()
	progression_overlay.name = "ProgressionOverlay"
	progression_overlay.color = Color(0.012, 0.030, 0.024, 0.84)
	progression_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	progression_overlay.visible = false
	progression_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	progression_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(progression_overlay)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 430)
	_center_control(panel, 520.0, 430.0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.085, 0.065, 0.99)))
	progression_overlay.add_child(panel)
	progression_content = VBoxContainer.new()
	progression_content.add_theme_constant_override("separation", 12)
	panel.add_child(progression_content)

func _show_progression(tab: String) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as SlimePlayer
	if _player == null:
		return
	_progression_tab = tab
	progression_overlay.visible = true
	get_tree().paused = true
	for child in progression_content.get_children():
		child.queue_free()

	var heading := _new_label("ИНВЕНТАРЬ" if tab == "inventory" else "НАВЫКИ", 25, Color(0.75, 0.96, 0.81))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progression_content.add_child(heading)
	var tabs := HBoxContainer.new()
	tabs.add_child(_make_menu_button("ИНВЕНТАРЬ", _open_inventory, tab == "inventory"))
	tabs.add_child(_make_menu_button("НАВЫКИ", _open_skills, tab == "skills"))
	progression_content.add_child(tabs)

	if tab == "inventory":
		var gel_row := HBoxContainer.new()
		var gel_icon := TextureRect.new()
		gel_icon.texture = preload("res://assets/items/slime_gel.png")
		gel_icon.custom_minimum_size = Vector2(52, 52)
		gel_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gel_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gel_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gel_row.add_child(gel_icon)
		var gel_info := VBoxContainer.new()
		gel_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gel_info.add_child(_new_label("СЛИЗЬ-МАТЕРИАЛ × %d" % _player.gel_count, 17, Color(0.80, 0.98, 0.87)))
		gel_info.add_child(_new_label("Остаток магической субстанции лесных слизей.\nПозже пригодится для крафта и эволюции.", 12, Color(0.72, 0.84, 0.75)))
		gel_row.add_child(gel_info)
		progression_content.add_child(gel_row)
		progression_content.add_child(_new_label("Мана: %.0f / %.0f" % [_player.mana, _player.max_mana], 15, Color(0.68, 0.78, 1.0)))
		progression_content.add_child(_new_label("Древесина: %d    Камень: %d    Магические ядра: %d" % [_player.wood_count, _player.stone_count, _player.arcane_cores], 13, Color(0.75, 0.87, 0.77)))
		progression_content.add_child(_new_label("Огненные ядра: %d" % _player.ember_cores, 13, Color(1.0, 0.70, 0.40)))
		var element_names := PackedStringArray()
		for element in _player.known_elements:
			element_names.append(_element_name(str(element)))
		progression_content.add_child(_new_label("Открытые стихии: %s" % ", ".join(element_names), 13, Color(0.75, 0.87, 0.77)))
	else:
		var active_heading := _new_label("АКТИВНЫЕ НАВЫКИ", 14, Color(0.72, 0.94, 0.82))
		progression_content.add_child(active_heading)
		var active_row := HBoxContainer.new()
		active_row.add_theme_constant_override("separation", 10)
		progression_content.add_child(active_row)
		_add_active_skill_card(active_row, UI_ICON_WATER, "1", "ВОДНЫЙ ИМПУЛЬС", "Снаряд по курсору · урон ×1,5.")
		_add_active_skill_card(active_row, UI_ICON_BURST, "2", "ВОЛНА СЛИЗИ", "Круговая атака и отбрасывание.")
		_add_active_skill_card(active_row, UI_ICON_SHIELD, "3", "ПУЗЫРНЫЙ ЩИТ", "Урон по тебе снижен на 65%.")
		_add_active_skill_card(active_row, UI_ICON_PREDATOR, "4", "ХИЩНИК", "Стягивает врагов в тёмную воронку и поглощает их энергию.")
		var points := _new_label("Свободные очки навыков: %d" % _player.skill_points, 15, Color(0.79, 0.95, 0.82))
		progression_content.add_child(points)
		_add_skill_row("strong_slime", "СИЛЬНЫЙ УДАР", "+8 к урону обычной атаки.")
		_add_skill_row("elastic_body", "УПРУГОЕ ТЕЛО", "+25 к максимальному здоровью.")
		_add_skill_row("quick_bounce", "БЫСТРЫЙ ОТСКОК", "+22 к скорости передвижения.")
		var element_heading := _new_label("СТИХИЙНЫЕ НАСТРОЙКИ", 14, Color(0.70, 0.85, 1.0))
		progression_content.add_child(element_heading)
		progression_content.add_child(_new_label("Текущая стихия: %s · нажми C, чтобы переключить открытые стихии." % _element_name(_player.current_element), 12, Color(0.77, 0.88, 0.96)))
		_add_skill_row("fire_affinity", "СТИХИЯ ОГНЯ", "Открывает огненный снаряд. Стоимость: 1 очко навыка.")
		_add_skill_row("earth_affinity", "СТИХИЯ ЗЕМЛИ", "Открывает земную стихию. Стоимость: 1 очко навыка.")
		_add_skill_row("wind_affinity", "СТИХИЯ ВЕТРА", "Открывает стихию ветра. Стоимость: 1 очко навыка.")
		_add_skill_row("light_affinity", "СТИХИЯ СВЕТА", "Открывает стихию света. Стоимость: 1 очко навыка.")
		_add_skill_row("dark_affinity", "СТИХИЯ ТЬМЫ", "Открывает стихию тьмы. Стоимость: 1 очко навыка.")

	var close_button := _make_menu_button("ЗАКРЫТЬ  (Esc)", _close_progression, true)
	progression_content.add_child(close_button)

func _element_name(element: String) -> String:
	var names := {
		"water": "Вода",
		"fire": "Огонь",
		"earth": "Земля",
		"wind": "Ветер",
		"light": "Свет",
		"dark": "Тьма"
	}
	return str(names.get(element, "Вода"))

func _add_active_skill_card(parent: HBoxContainer, icon_texture: Texture2D, hotkey: String, title_text: String, description: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 112)
	var card_style := _make_panel_style(Color(0.025, 0.075, 0.085, 0.94))
	card_style.border_color = Color(0.30, 0.58, 0.70, 0.90)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", card_style)
	parent.add_child(card)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 3)
	card.add_child(content)
	var icon_view := TextureRect.new()
	icon_view.texture = icon_texture
	icon_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_view.custom_minimum_size = Vector2(44, 44)
	content.add_child(icon_view)
	var title := _new_label("%s · %s" % [hotkey, title_text], 9, Color(0.91, 0.97, 0.88))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var hint := _new_label(description, 8, Color(0.70, 0.84, 0.78))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)

func _add_skill_row(skill_id: String, skill_name: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var skill_icon := TextureRect.new()
	match skill_id:
		"strong_slime":
			skill_icon.texture = UI_ICON_BURST
		"elastic_body":
			skill_icon.texture = UI_ICON_SHIELD
		"quick_bounce":
			skill_icon.texture = UI_ICON_WATER
		_:
			skill_icon.texture = UI_ICON_SKILL_TREE
	skill_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skill_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skill_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	skill_icon.custom_minimum_size = Vector2(42, 42)
	row.add_child(skill_icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_new_label(skill_name, 14, Color(0.90, 0.97, 0.90)))
	info.add_child(_new_label(description, 11, Color(0.70, 0.83, 0.73)))
	row.add_child(info)
	var already_unlocked := _player.unlocked_skills.has(skill_id)
	var button_text := "ИЗУЧЕНО" if already_unlocked else ("ИЗУЧИТЬ" if _player.skill_points > 0 else "НЕТ ОЧКОВ")
	var button := _make_menu_button(button_text, Callable(self, "_unlock_skill").bind(skill_id), false)
	button.custom_minimum_size = Vector2(112, 42)
	button.disabled = already_unlocked or _player.skill_points <= 0
	row.add_child(button)
	progression_content.add_child(row)

func _unlock_skill(skill_id: String) -> void:
	if _player != null and _player.unlock_skill(skill_id):
		_show_status("Навык изучен · слизь стала сильнее")
		AudioManager.play_level_up()
		_show_progression("skills")

func _open_inventory() -> void:
	AudioManager.play_ui_click()
	_show_progression("inventory")

func _open_skills() -> void:
	AudioManager.play_ui_click()
	_show_progression("skills")

func _close_progression() -> void:
	AudioManager.play_ui_click()
	progression_overlay.visible = false
	if not pause_overlay.visible:
		get_tree().paused = false

func _build_game_over(root: Control) -> void:
	game_over_panel = PanelContainer.new()
	game_over_panel.visible = false
	game_over_panel.custom_minimum_size = Vector2(340, 160)
	_center_control(game_over_panel, 340.0, 160.0)
	game_over_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.07, 0.065, 0.97)))
	root.add_child(game_over_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	game_over_panel.add_child(content)
	var title := _new_label("СЛИЗЬ ПОТЕРЯЛА ФОРМУ", 17, Color(1.0, 0.73, 0.65))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var hint := _new_label("Нажми R, чтобы начать заново", 13, Color(0.92, 0.93, 0.85))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	var campaign_system := get_tree().get_first_node_in_group("campaign_system")
	var campaign_modal_open := campaign_system != null and campaign_system.has_method("is_modal_open") and bool(campaign_system.call("is_modal_open"))
	if campaign_modal_open:
		if key == KEY_ESCAPE:
			campaign_system.call("close_modal_from_hud")
		get_viewport().set_input_as_handled()
		return
	if key == KEY_ESCAPE:
		if settings_overlay.visible:
			_close_game_settings()
		elif progression_overlay.visible:
			_close_progression()
		elif pause_overlay.visible:
			_close_pause_menu()
		else:
			_open_pause_menu()
		get_viewport().set_input_as_handled()
	elif key == KEY_I and not pause_overlay.visible and not settings_overlay.visible:
		if progression_overlay.visible:
			_close_progression()
		else:
			_open_inventory()
		get_viewport().set_input_as_handled()
	elif key == KEY_K and not pause_overlay.visible and not settings_overlay.visible:
		if progression_overlay.visible:
			_close_progression()
		else:
			_open_skills()
		get_viewport().set_input_as_handled()

func _open_pause_menu() -> void:
	if pause_overlay.visible or progression_overlay.visible or settings_overlay.visible:
		return
	pause_overlay.visible = true
	get_tree().paused = true

func _close_pause_menu() -> void:
	pause_overlay.visible = false
	if not progression_overlay.visible:
		get_tree().paused = false

func _save_current_game() -> void:
	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	if player == null:
		save_status_label.text = "Не удалось найти игрока."
		return
	var success := SaveManager.save_game(player.export_save_data())
	save_status_label.text = "Игра сохранена!" if success else "Ошибка сохранения."

func _return_to_title() -> void:
	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	if player != null and not SaveManager.save_game(player.export_save_data()):
		save_status_label.text = "Не удалось сохранить игру. Повтори попытку."
		return
	get_tree().paused = false
	SaveManager.load_requested = false
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	if change_error != OK:
		push_error("Не удалось вернуться в главное меню: %s" % error_string(change_error))

func _quit_game() -> void:
	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	if player != null:
		SaveManager.save_game(player.export_save_data())
	get_tree().paused = false
	get_tree().quit()

func _make_menu_button(text_value: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 43)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.95, 1.0, 0.92))
	var normal := Color(0.12, 0.34, 0.25, 1.0) if primary else Color(0.055, 0.16, 0.12, 1.0)
	button.add_theme_stylebox_override("normal", _round_button_style(normal, Color(0.32, 0.59, 0.43)))
	button.add_theme_stylebox_override("hover", _round_button_style(Color(0.17, 0.43, 0.31, 1.0), Color(0.58, 0.86, 0.63)))
	button.add_theme_stylebox_override("pressed", _round_button_style(Color(0.07, 0.22, 0.17, 1.0), Color(0.38, 0.72, 0.51)))
	button.pressed.connect(AudioManager.play_ui_click)
	button.pressed.connect(callback)
	return button

func _new_label(text_value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _new_bar(fill: Color, minimum_size: Vector2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = minimum_size
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.16, 0.13)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

func _center_control(control: Control, width: float, height: float) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 0.5
	control.anchor_right = 0.5
	control.anchor_bottom = 0.5
	control.offset_left = -width * 0.5
	control.offset_top = -height * 0.5
	control.offset_right = width * 0.5
	control.offset_bottom = height * 0.5

func _make_panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.24, 0.46, 0.35, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _round_button_style(color: Color, border: Color, round_button: bool = false) -> StyleBoxFlat:
	var style := _make_panel_style(color)
	style.border_color = border
	style.set_corner_radius_all(24 if round_button else 8)
	return style

func update_stats(level: int, current_xp: int, xp_to_next: int, health: int, max_health: int) -> void:
	var hero_name := _player.player_name if _player != null else "Путник"
	level_label.text = "%s · УР. %02d" % [hero_name, level]
	level_label.tooltip_text = _form_name(level)
	health_label.text = "%d/%d" % [health, max_health]
	xp_label.text = "%d/%d" % [current_xp, xp_to_next]
	health_bar.max_value = max_health
	health_bar.value = health
	xp_bar.max_value = xp_to_next
	xp_bar.value = current_xp
	if level > _displayed_level:
		_displayed_level = level
		if level > 1:
			_show_status("Новый уровень · %d" % level)

func _on_progression_changed(gel_count: int, skill_points: int, _unlocked_skills: Array) -> void:
	_refresh_hud_badges()
	if status_label != null and _player != null:
		_show_status("Гель %d  ·  Дерево %d  ·  Камень %d  ·  Очки %d" % [gel_count, _player.wood_count, _player.stone_count, skill_points])
	if progression_overlay.visible:
		_show_progression(_progression_tab)

func _form_name(level: int) -> String:
	if _player != null:
		match _player.evolution_stage:
			1:
				return "Кристальная слизь"
			2:
				return "Хищная слизь"
	if level >= 5:
		return "Развитая слизь"
	return "Обычная слизь"

func show_game_over() -> void:
	game_over_panel.visible = true
	status_label.text = "Твоё путешествие пока окончено..."
