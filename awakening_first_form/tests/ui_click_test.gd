extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_ui_button_test")

func _run_ui_button_test() -> void:
	var test_save := {
		"player_position": [1536.0, 900.0],
		"player_name": "UI_TEST",
		"intro_seen": true,
		"dragon_absorbed": true,
		"story_stage": 1
	}
	if not SaveManager.save_game(test_save):
		push_error("UI button test could not create its temporary save.")
		get_tree().quit(1)
		return

	SaveManager.load_requested = true
	var packed_scene := ResourceLoader.load("res://scenes/main.tscn", "PackedScene") as PackedScene
	if packed_scene == null:
		push_error("UI button test could not load the main scene.")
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
		push_error("UI button test could not find both HUD CanvasLayers.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	var hud_root := hud.get_child(0) as Control
	if hud_root == null or hud_root.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_ENABLED:
		push_error("The gameplay HUD must explicitly allow mouse input on child controls.")
		await _cleanup(game)
		get_tree().quit(1)
		return
	if campaign_root.get_mouse_filter_with_override() != Control.MOUSE_FILTER_IGNORE:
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
		push_error("UI button test could not find the backpack, skills or pause button.")
		await _cleanup(game)
		get_tree().quit(1)
		return
	if progression_overlay == null or pause_overlay == null or settings_overlay == null:
		push_error("UI button test could not find a gameplay overlay.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	for button: Button in [inventory_button, skills_button, pause_button]:
		if button.get_mouse_filter_with_override() != Control.MOUSE_FILTER_STOP:
			push_error("HUD button %s is not receiving mouse input." % button.name)
			await _cleanup(game)
			get_tree().quit(1)
			return

	# A headless runner has no physical mouse device, so activate the actual
	# BaseButton signal after checking the mouse-filter configuration. This
	# validates that each button is wired to its gameplay action.
	inventory_button.pressed.emit()
	await get_tree().process_frame
	if not progression_overlay.visible:
		push_error("The backpack button signal did not open the inventory.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	hud.call("_close_progression")
	await get_tree().process_frame
	skills_button.pressed.emit()
	await get_tree().process_frame
	if not progression_overlay.visible:
		push_error("The skills button signal did not open the skills panel.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	hud.call("_close_progression")
	await get_tree().process_frame
	pause_button.pressed.emit()
	await get_tree().process_frame
	if not pause_overlay.visible:
		push_error("The menu button signal did not open the pause menu.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	var settings_button := hud.find_child("PauseSettingsButton", true, false) as Button
	if settings_button == null or settings_button.get_mouse_filter_with_override() != Control.MOUSE_FILTER_STOP:
		push_error("The pause settings button is missing or does not receive mouse input.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	settings_button.pressed.emit()
	await get_tree().process_frame
	if not settings_overlay.visible:
		push_error("The pause settings button signal did not open settings.")
		await _cleanup(game)
		get_tree().quit(1)
		return

	print("UI button test passed: backpack, skills, pause and settings actions are wired, and all buttons accept mouse input.")
	await _cleanup(game)
	get_tree().quit(0)

func _cleanup(game: Node) -> void:
	get_tree().paused = false
	SaveManager.load_requested = false
	SaveManager.delete_save()
	if is_instance_valid(game):
		game.queue_free()
	await get_tree().process_frame
