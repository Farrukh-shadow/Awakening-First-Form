extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_amber_grove_test")

func _run_amber_grove_test() -> void:
	var amber_save := {
		"player_position": [2048.0, 1780.0],
		"return_position": [1020.0, 1240.0],
		"player_name": "EMBER_TEST",
		"intro_seen": true,
		"dragon_absorbed": true,
		"world_location": "amber_grove",
		"story_stage": 1,
		"health": 100,
		"max_health": 100,
		"mana": 100.0,
		"max_mana": 100.0,
		"level": 1,
		"current_xp": 0,
		"xp_to_next": 30,
		"ember_cores": 0
	}
	if not SaveManager.save_game(amber_save):
		push_error("Amber Grove test could not write a temporary save.")
		get_tree().quit(1)
		return

	SaveManager.load_requested = true
	var packed_scene := ResourceLoader.load("res://scenes/amber_grove.tscn", "PackedScene") as PackedScene
	if packed_scene == null:
		push_error("Amber Grove scene could not be loaded.")
		await _cleanup(null)
		get_tree().quit(1)
		return

	var grove := packed_scene.instantiate()
	get_tree().root.add_child(grove)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	var hud := get_tree().root.find_child("GameHUD", true, false) as CanvasLayer
	var minimap := get_tree().root.find_child("AmberMinimap", true, false) as Control
	var portal := get_tree().root.find_child("ForestReturnPortal", true, false) as Node2D
	var resources := get_tree().root.find_children("AmberResource_*", "", true, false)
	var enemies := get_tree().get_nodes_in_group("enemies")

	if player == null or player.world_location != "amber_grove":
		push_error("Amber Grove did not restore the player location.")
		await _cleanup(grove)
		get_tree().quit(1)
		return
	if hud == null or minimap == null or portal == null:
		push_error("Amber Grove is missing its HUD, minimap or return portal.")
		await _cleanup(grove)
		get_tree().quit(1)
		return
	if resources.size() < 9:
		push_error("Amber Grove did not create its expected ember, stone and wood deposits.")
		await _cleanup(grove)
		get_tree().quit(1)
		return
	if enemies.size() < 9:
		push_error("Amber Grove did not spawn its fire creatures and Ember Titan.")
		await _cleanup(grove)
		get_tree().quit(1)
		return

	var titan_found := false
	for enemy in enemies:
		if enemy is ForestSlime and enemy.mob_kind == "ember_titan":
			titan_found = true
			break
	if not titan_found:
		push_error("Amber Titan boss was not found in the enemy group.")
		await _cleanup(grove)
		get_tree().quit(1)
		return

	print("Amber Grove runtime test passed: player, HUD, minimap, return portal, resource deposits, elemental mobs and Ember Titan are present.")
	await _cleanup(grove)
	get_tree().quit(0)

func _cleanup(grove: Node) -> void:
	get_tree().paused = false
	SaveManager.load_requested = false
	SaveManager.delete_save()
	if is_instance_valid(grove):
		grove.queue_free()
	await get_tree().process_frame
