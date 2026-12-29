extends Node2D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const HUD_SCRIPT: Script = preload("res://scripts/hud.gd")
const CAMPAIGN_SCRIPT: Script = preload("res://scripts/campaign_system.gd")
const GROUND_TEXTURE: Texture2D = preload("res://assets/environment/forest_ground_v070.svg")
const TREE_TEXTURES: Array[Texture2D] = [
	preload("res://assets/environment/tree_oak_v070.svg"),
	preload("res://assets/environment/tree_pine_v070.svg"),
	preload("res://assets/environment/tree_blossom_v070.svg")
]

const WORLD_SIZE := Vector2(3072.0, 1800.0)
const WORLD_CENTER := Vector2(1536.0, 900.0)

var _player: SlimePlayer
var _hud: CanvasLayer
var _rng := RandomNumberGenerator.new()
var _campaign: Node2D
var _spawn_timer: float = 18.0
var _spawn_round: int = 0
var _autosave_timer: float = 45.0

func _ready() -> void:
	y_sort_enabled = true
	_rng.seed = 190426
	_create_ground()
	_create_boundaries()
	_create_stream_edges()
	_spawn_trees()
	_spawn_rocks_and_stumps()
	_create_player_and_hud()
	# Restore the player before campaign NPCs are spawned; otherwise a loaded save
	# could briefly create the already-absorbed dragon in the overworld.
	_restore_saved_game_if_requested()
	_spawn_enemies()
	_campaign = Node2D.new()
	_campaign.name = "CampaignSystem"
	_campaign.set_script(CAMPAIGN_SCRIPT)
	add_child(_campaign)
	_campaign.call("setup", _player)
	_spawn_ruin_guardian()
	_campaign.call("_refresh_village_visuals_from_save")


func _process(delta: float) -> void:
	_autosave_timer -= delta
	if _autosave_timer <= 0.0 and is_instance_valid(_player) and _player.intro_seen and not _player.player_name.is_empty():
		_save_progress()
		_autosave_timer = 45.0

	_spawn_timer -= delta
	if _spawn_timer > 0.0 or not is_instance_valid(_player):
		return
	_spawn_timer = 22.0
	var active_count := get_tree().get_nodes_in_group("enemies").size()
	if active_count >= 30:
		return
	var spawn_points: Array[Vector2] = [
		Vector2(690, 680), Vector2(2410, 680), Vector2(2200, 820),
		Vector2(650, 950), Vector2(1930, 1300), Vector2(1170, 570)
	]
	var kinds: Array[String] = ["forest_slime", "moss_wolf", "spore_shroom", "thorn_beetle"]
	var pos: Vector2 = spawn_points[_spawn_round % spawn_points.size()]
	_spawn_round += 1
	if _player.global_position.distance_to(pos) < 280.0:
		return
	var enemy := ENEMY_SCENE.instantiate() as ForestSlime
	enemy.configure(kinds[_rng.randi_range(0, kinds.size() - 1)])
	enemy.position = pos
	add_child(enemy)

func _save_progress() -> void:
	if not is_instance_valid(_player):
		return
	if not _player.player_name.is_empty():
		SaveManager.save_game(_player.export_save_data())

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_progress()

func _spawn_ruin_guardian() -> void:
	if _player != null and _player.guardian_defeated:
		return
	var boss := ENEMY_SCENE.instantiate() as ForestSlime
	boss.configure("ruin_guardian")
	boss.position = Vector2(2480, 1100)
	add_child(boss)

func _create_ground() -> void:
	var ground := Sprite2D.new()
	ground.texture = GROUND_TEXTURE
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.z_index = -100
	add_child(ground)

func _create_player_and_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "GameHUD"
	_hud.set_script(HUD_SCRIPT)
	add_child(_hud)

	_player = PLAYER_SCENE.instantiate() as SlimePlayer
	_player.position = WORLD_CENTER
	_player.stats_changed.connect(Callable(_hud, "update_stats"))
	_player.stamina_changed.connect(Callable(_hud, "update_stamina"))
	_player.skill_cooldown_changed.connect(Callable(_hud, "update_skill_cooldown"))
	_player.shield_state_changed.connect(Callable(_hud, "update_shield_state"))
	_player.died.connect(Callable(_hud, "show_game_over"))
	add_child(_player)
	_hud.call("set_player", _player)

func _spawn_enemies() -> void:
	var spawns: Array[Dictionary] = [
		{"kind": "forest_slime", "pos": Vector2(1230, 825)},
		{"kind": "forest_slime", "pos": Vector2(1380, 670)},
		{"kind": "forest_slime", "pos": Vector2(1770, 820)},
		{"kind": "forest_slime", "pos": Vector2(1860, 1040)},
		{"kind": "forest_slime", "pos": Vector2(1070, 1160)},
		{"kind": "forest_slime", "pos": Vector2(1620, 1250)},
		{"kind": "moss_wolf", "pos": Vector2(930, 595)},
		{"kind": "moss_wolf", "pos": Vector2(2070, 690)},
		{"kind": "moss_wolf", "pos": Vector2(2300, 1230)},
		{"kind": "moss_wolf", "pos": Vector2(1140, 1390)},
		{"kind": "spore_shroom", "pos": Vector2(920, 850)},
		{"kind": "spore_shroom", "pos": Vector2(1850, 520)},
		{"kind": "spore_shroom", "pos": Vector2(2280, 1010)},
		{"kind": "spore_shroom", "pos": Vector2(1380, 1490)},
		{"kind": "thorn_beetle", "pos": Vector2(780, 600)},
		{"kind": "thorn_beetle", "pos": Vector2(2200, 1250)},
		{"kind": "thorn_beetle", "pos": Vector2(2510, 710)},
		{"kind": "thorn_beetle", "pos": Vector2(700, 1150)},
		{"kind": "forest_slime", "pos": Vector2(550, 690)},
		{"kind": "forest_slime", "pos": Vector2(2620, 1040)},
		{"kind": "moss_wolf", "pos": Vector2(1740, 1510)},
		{"kind": "spore_shroom", "pos": Vector2(600, 1120)},
		{"kind": "thorn_beetle", "pos": Vector2(2100, 500)},
		{"kind": "moss_wolf", "pos": Vector2(2220, 900)}
	]
	for spawn_data in spawns:
		var enemy := ENEMY_SCENE.instantiate() as ForestSlime
		enemy.configure(str(spawn_data["kind"]))
		enemy.position = spawn_data["pos"]
		add_child(enemy)

func _spawn_trees() -> void:
	var protected_positions: Array[Vector2] = [
		Vector2(1230, 825), Vector2(1380, 670), Vector2(1770, 820), Vector2(1860, 1040),
		Vector2(1070, 1160), Vector2(1620, 1250), Vector2(930, 595), Vector2(2070, 690),
		Vector2(2300, 1230), Vector2(1140, 1390), Vector2(920, 850), Vector2(1850, 520),
		Vector2(2280, 1010), Vector2(1380, 1490), Vector2(780, 600), Vector2(2200, 1250),
		Vector2(2510, 710), Vector2(850, 1250), Vector2(550, 690), Vector2(2620, 1040),
		Vector2(600, 1120), Vector2(2100, 500), Vector2(2700, 840), Vector2(1740, 1510), Vector2(2480, 1030), Vector2(2480, 1100), Vector2(2550, 1100), Vector2(2700, 800), Vector2(1020, 1240)
	]
	var created := 0
	var attempts := 0
	while created < 74 and attempts < 600:
		attempts += 1
		var candidate := Vector2(_rng.randf_range(120.0, WORLD_SIZE.x - 120.0), _rng.randf_range(120.0, WORLD_SIZE.y - 120.0))
		# Keep trees on the isometric ground diamond and leave clearings around the player and mob spawn points.
		var diamond_score := absf(candidate.x - WORLD_CENTER.x) / 1580.0 + absf(candidate.y - WORLD_CENTER.y) / 790.0
		if diamond_score > 0.91:
			continue
		if candidate.distance_to(WORLD_CENTER) < 280.0:
			continue
		# Keep the main trail clear so randomly placed trees do not block navigation.
		var road_center_y: float = candidate.x * 0.50 + 140.0
		if absf(candidate.y - road_center_y) < 118.0:
			continue
		var too_close_to_spawn := false
		for protected_position in protected_positions:
			if candidate.distance_to(protected_position) < 74.0:
				too_close_to_spawn = true
				break
		if too_close_to_spawn:
			continue
		var tree := Node2D.new()
		tree.position = candidate
		tree.z_index = 0
		tree.name = "ChoppableTree_%d" % created
		tree.add_to_group("choppable_trees")
		tree.set_meta("amount", 4)
		tree.set_meta("active", true)
		var tree_sprite := Sprite2D.new()
		tree_sprite.texture = TREE_TEXTURES[_rng.randi_range(0, TREE_TEXTURES.size() - 1)]
		tree_sprite.position = Vector2(0, -34)
		tree_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tree_sprite.scale = Vector2.ONE * _rng.randf_range(0.72, 0.98)
		tree.add_child(tree_sprite)
		var body := StaticBody2D.new()
		body.name = "TreeBody"
		body.collision_layer = 1
		body.collision_mask = 1
		var collision := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 13.0
		collision.shape = circle
		collision.position = Vector2(0, -2)
		body.add_child(collision)
		tree.add_child(body)
		add_child(tree)
		created += 1

func _spawn_rocks_and_stumps() -> void:
	var rock_positions: Array[Vector2] = [
		Vector2(720, 600), Vector2(820, 720), Vector2(1090, 430),
		Vector2(2020, 520), Vector2(2300, 850), Vector2(2400, 1120),
		Vector2(680, 1120), Vector2(1240, 1450), Vector2(1900, 1370),
		Vector2(2500, 720), Vector2(1450, 370), Vector2(1630, 1470)
	]
	for i in rock_positions.size():
		var rock := Node2D.new()
		rock.name = "ChoppableRock_%d" % i
		rock.position = rock_positions[i]
		rock.add_to_group("choppable_rocks")
		rock.set_meta("amount", 2)
		rock.set_meta("active", true)
		var shadow := Polygon2D.new()
		shadow.polygon = PackedVector2Array([Vector2(-24, 8), Vector2(-16, 1), Vector2(18, 1), Vector2(24, 8), Vector2(12, 13), Vector2(-14, 13)])
		shadow.color = Color(0.05, 0.08, 0.07, 0.64)
		rock.add_child(shadow)
		var rock_sprite := Sprite2D.new()
		rock_sprite.texture = preload("res://assets/items/stone_ore_node.svg")
		rock_sprite.position = Vector2(0, -8)
		rock_sprite.scale = Vector2(0.95, 0.95)
		rock_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rock.add_child(rock_sprite)
		add_child(rock)

func _create_stream_edges() -> void:
	# Decorative stepping stones along the shallow stream; no invisible wall is added.
	for i in range(9):
		var stone := Polygon2D.new()
		stone.position = Vector2(330.0 + float(i) * 63.0, 1010.0 - float(i) * 32.0)
		stone.polygon = PackedVector2Array([Vector2(-13, 0), Vector2(-7, -7), Vector2(8, -6), Vector2(14, 1), Vector2(5, 7), Vector2(-9, 6)])
		stone.color = Color(0.37, 0.45, 0.39)
		add_child(stone)

func _create_boundaries() -> void:
	# The playfield itself is a large isometric diamond. Keep the slime inside it.
	_add_border_wall(Vector2(1536, 72), Vector2(3200, 904))
	_add_border_wall(Vector2(3200, 904), Vector2(1536, 1736))
	_add_border_wall(Vector2(1536, 1736), Vector2(-128, 904))
	_add_border_wall(Vector2(-128, 904), Vector2(1536, 72))

func _add_border_wall(point_a: Vector2, point_b: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.position = (point_a + point_b) * 0.5
	wall.rotation = (point_b - point_a).angle()
	wall.collision_layer = 1
	wall.collision_mask = 1
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(point_a.distance_to(point_b), 20.0)
	collision.shape = rectangle
	wall.add_child(collision)
	add_child(wall)

func _restore_saved_game_if_requested() -> void:
	if not SaveManager.load_requested:
		return
	var save_data := SaveManager.load_save()
	SaveManager.load_requested = false
	if save_data.is_empty():
		return
	if is_instance_valid(_player):
		_player.import_save_data(save_data)
		if _player.health <= 0:
			_hud.call("show_game_over")
