extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_ui_click_test")

func _run_ui_click_test() -> void:
	var test_save := {
		"player_position": [1536.0, 900.0],
		"player_name": "UI_TEST",
		"intro_seen": true,
		"dragon_absorbed": true,
		"story_stage": 1
	}
	if not SaveManager.save_game(test_save):
		push_error("UI click test could not create its temporary save.")
		get_tree().quit(1)
		return

	SaveManager.load_requested = true
	var packed_scene := ResourceLoader.load("res://scenes/main.tscn", "PackedScene") as PackedScene
	if packed_scene == null:
		push_error("UI click test could not load the main scene.")
		SaveManager.delete_save()
		get_tree().quit(1)
		return

	var game := packed_scene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame

	var hud := get_tree().root.find_child("GameHUD", true, false) as CanvasLayer
	var campaign_root := get_tree().root.find_child("CampaignOverlayRoot", true, false) as Control
	if hud == null or campaign_root == null:
		push_error("UI click test could not find both HUD CanvasLayers.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	if campaign_root.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		push_error("The upper campaign layer must ignore mouse input while no modal is open.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	var inventory_button := hud.find_child("InventoryButton", true, false) as Button
	var skills_button := hud.find_child("SkillsButton", true, false) as Button
	var pause_button := hud.find_child("PauseButton", true, false) as Button
	var progression_overlay := hud.find_child("ProgressionOverlay", true, false) as ColorRect
	var pause_overlay := hud.find_child("PauseOverlay", true, false) as ColorRect
	var settings_overlay := hud.find_child("SettingsOverlay", true, false) as ColorRect

	if inventory_button == null or skills_button == null or pause_button == null:
		push_error("UI click test could not find the backpack, skills or pause button.")
		await _cleanup(game)
		get_tree().quit(1)
		return
	if progression_overlay == null or pause_overlay == null or settings_overlay == null:
		push_error("UI click test could not find a gameplay overlay.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	await _click_control(inventory_button)
	if not progression_overlay.visible:
		push_error("Clicking the backpack button did not open the inventory.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	hud.call("_close_progression")
	await get_tree().process_frame
	await _click_control(skills_button)
	if not progression_overlay.visible:
		push_error("Clicking the skills button did not open the skills panel.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	hud.call("_close_progression")
	await get_tree().process_frame
	await _click_control(pause_button)
	if not pause_overlay.visible:
		push_error("Clicking the menu button did not open the pause menu.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	var settings_button := hud.find_child("PauseSettingsButton", true, false) as Button
	if settings_button == null:
		push_error("UI click test could not find the pause settings button.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	await _click_control(settings_button)
	if not settings_overlay.visible:
		push_error("Clicking the pause settings button did not open settings.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	print("UI click test passed: backpack, skills, pause and settings buttons respond to mouse input.")
	await _cleanup(game)
	get_tree().quit(0)

func _click_control(control: Control) -> void:
	var rect := control.get_global_rect()
	var global_position := rect.get_center()
	var screen_position: Vector2 = control.get_screen_transform() * (control.size * 0.5)
	print("UI click target: ", control.get_path(), " rect=", rect, " size=", control.size,
		" global_center=", global_position, " screen_center=", screen_position,
		" visible=", control.is_visible_in_tree(), " disabled=", control is BaseButton and (control as BaseButton).disabled,
		" mouse_filter=", control.get_mouse_filter_with_override(),
		" viewport_size=", get_viewport().get_visible_rect().size)

	var motion := InputEventMouseMotion.new()
	motion.position = screen_position
	motion.global_position = screen_position
	get_viewport().push_input(motion)
	await get_tree().process_frame
	var hovered := get_viewport().gui_get_hovered_control()
	print("GUI hovered after motion: ", hovered.get_path() if hovered != null else "<none>")

	var press := InputEventMouseButton.new()
	press.position = screen_position
	press.global_position = screen_position
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	get_viewport().push_input(press)
	await get_tree().process_frame

	var release := InputEventMouseButton.new()
	release.position = screen_position
	release.global_position = screen_position
	release.button_index = MOUSE_BUTTON_LEFT
	release.button_mask = 0
	release.pressed = false
	get_viewport().push_input(release)
	await get_tree().process_frame

func _cleanup(game: Node) -> void:
	get_tree().paused = false
	SaveManager.load_requested = false
	SaveManager.delete_save()
	if is_instance_valid(game):
		game.queue_free()
	await get_tree().process_frame
