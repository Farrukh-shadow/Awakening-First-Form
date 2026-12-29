extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_settlement_test")

func _run_settlement_test() -> void:
	var test_save := {
		"player_position": [1536.0, 900.0],
		"player_name": "ПОСЁЛОК-ТЕСТ",
		"intro_seen": true,
		"dragon_absorbed": true,
		"story_stage": 1,
		"has_camp": true,
		"house_count": 1,
		"wood_count": 12,
		"stone_count": 8,
		"world_location": "forest",
		"world_time_seconds": 80.0,
		"market_supply_quest": 0,
		"monster_roster": {
			"VillageResident_1": {
				"name": "Лина",
				"form": "hobgoblin",
				"profession": "собиратель"
			}
		}
	}
	if not SaveManager.save_game(test_save):
		push_error("Settlement test could not write a temporary save.")
		get_tree().quit(1)
		return

	SaveManager.load_requested = true
	var packed_scene := ResourceLoader.load("res://scenes/main.tscn", "PackedScene") as PackedScene
	if packed_scene == null:
		push_error("Settlement test could not load the forest scene.")
		_cleanup(null)
		get_tree().quit(1)
		return

	var world := packed_scene.instantiate()
	get_tree().root.add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	var player := get_tree().get_first_node_in_group("player") as SlimePlayer
	var campaign := get_tree().get_first_node_in_group("campaign_system") as Node2D
	var resident := get_tree().root.find_child("VillageResident_1", true, false) as Node2D

	if player == null or campaign == null:
		push_error("Settlement test could not find the player or campaign system.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if resident == null:
		push_error("Building a house did not create its first resident.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if str(resident.get_meta("resident_name", "")) != "Лина":
		push_error("The first house resident did not restore its saved goblin name.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if str(resident.get_meta("profession", "")) != "собиратель" or not bool(resident.get_meta("hobgoblin_awakened", false)):
		push_error("The named first resident did not restore the Hobgoblin form and profession.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	var resident_sprite := resident.get_node_or_null("Sprite2D") as Sprite2D
	if resident_sprite == null or not resident_sprite.texture.resource_path.ends_with("hobgoblin_sheet.svg"):
		push_error("The named resident did not use the Hobgoblin sprite sheet.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if int(campaign.call("_current_game_hour")) != 8:
		push_error("The village clock did not restore the expected 08:00 start time.")
		await _cleanup(world)
		get_tree().quit(1)
		return

	var resident_start := resident.position
	campaign.call("_update_resident_routines")
	if resident.position.distance_squared_to(resident_start) < 0.01:
		push_error("The first resident did not move toward the daytime work location.")
		await _cleanup(world)
		get_tree().quit(1)
		return

	player.global_position = resident.global_position
	campaign.call("_interact_nearest")
	if not bool(campaign.call("is_modal_open")):
		push_error("Pressing F near a resident did not open the resident dialogue.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	campaign.call("_close_modal")

	campaign.call("_accept_market_supply_quest")
	if player.market_supply_quest != 1:
		push_error("Mira's supply quest did not change to the active state.")
		await _cleanup(world)
		get_tree().quit(1)
		return

	campaign.call("_complete_market_supply_quest")
	if player.market_supply_quest != 2:
		push_error("Mira's supply quest could not be completed with sufficient resources.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if player.wood_count != 4 or player.stone_count != 3:
		push_error("The merchant did not consume the requested wood and stone.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if player.arcane_cores != 2:
		push_error("The completed merchant quest did not grant two magic cores.")
		await _cleanup(world)
		get_tree().quit(1)
		return

	var saved_data := SaveManager.load_save()
	if int(saved_data.get("market_supply_quest", 0)) != 2:
		push_error("The completed merchant quest was not persisted to the save.")
		await _cleanup(world)
		get_tree().quit(1)
		return
	if not saved_data.has("world_time_seconds"):
		push_error("The in-game clock was not persisted to the save.")
		await _cleanup(world)
		get_tree().quit(1)
		return

	print("Settlement test passed: house residents spawn, follow a schedule, and the merchant quest completes and saves its rewards.")
	await _cleanup(world)
	get_tree().quit(0)

func _cleanup(world: Node) -> void:
	get_tree().paused = false
	SaveManager.load_requested = false
	if is_instance_valid(world):
		world.queue_free()
	await get_tree().process_frame
	SaveManager.delete_save()
