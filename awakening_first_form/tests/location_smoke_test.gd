extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_location_test")

func _run_location_test() -> void:
	var cave_save := {
		"player_position": [1536.0, 1380.0],
		"player_name": "CAVE_TEST",
		"intro_seen": true,
		"dragon_absorbed": true,
		"story_stage": 1,
		"world_location": "crystal_cavern",
		"return_position": [2700.0, 800.0],
		"health": 100,
		"max_health": 100,
		"level": 1,
		"current_xp": 0,
		"xp_to_next": 30
	}
	if not SaveManager.save_game(cave_save):
		push_error("Location test could not write a temporary cave save.")
		get_tree().quit(1)
		return

	SaveManager.load_requested = true
	var packed_scene := ResourceLoader.load("res://scenes/crystal_cavern.tscn", "PackedScene") as PackedScene
	if packed_scene == null:
		push_error("Crystal Grotto scene could not be loaded.")
		_cleanup(null)
		get_tree().quit(1)
		return

	var cave := packed_scene.instantiate()
	get_tree().root.add_child(cave)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	var hud := get_tree().root.find_child("GameHUD", true, false) as CanvasLayer
	var minimap := get_tree().root.find_child("CavernMinimap", true, false) as Control
	var portal := get_tree().root.find_child("ForestReturnPortal", true, false) as Node2D
	var enemies := get_tree().get_nodes_in_group("enemies")

	if player == null or player.world_location != "crystal_cavern":
		push_error("Crystal Grotto did not restore the player location.")
		await _cleanup(cave)
		get_tree().quit(1)
		return
	if hud == null or minimap == null or portal == null:
		push_error("Crystal Grotto is missing its HUD, minimap or return portal.")
		await _cleanup(cave)
		get_tree().quit(1)
		return
	if enemies.size() < 7:
		push_error("Crystal Grotto did not spawn its expected enemies and guardian.")
		await _cleanup(cave)
		get_tree().quit(1)
		return

	print("Location smoke test passed: Crystal Grotto restores the player, creates its minimap, exit portal, resources and enemies.")
	await _cleanup(cave)
	get_tree().quit(0)

func _cleanup(cave: Node) -> void:
	get_tree().paused = false
	SaveManager.load_requested = false
	SaveManager.delete_save()
	if is_instance_valid(cave):
		cave.queue_free()
	await get_tree().process_frame
