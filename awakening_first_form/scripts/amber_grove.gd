extends Node2D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const HUD_SCRIPT: Script = preload("res://scripts/hud.gd")
const MINIMAP_SCRIPT: Script = preload("res://scripts/minimap.gd")
const AMBER_TEXTURE: Texture2D = preload("res://assets/environment/amber_grove_expanded.svg")
const WORLD_SIZE := Vector2(4096.0, 2304.0)
const WORLD_CENTER := Vector2(2048.0, 1152.0)
const RETURN_PORTAL_POSITION := Vector2(2048.0, 2050.0)

var _player: SlimePlayer
var _hud: CanvasLayer
var _minimap_layer: CanvasLayer
var _minimap: Control
var _rng := RandomNumberGenerator.new()
var _resource_nodes: Array[Node2D] = []
var _resource_respawn: Dictionary = {}
var _notice: Label
var _notice_timer: float = 0.0
var _autosave_timer: float = 45.0
var _portal: Node2D

func _ready() -> void:
	y_sort_enabled = true
	_rng.seed = 291226
	_create_ground()
	_create_boundaries()
	_create_player_and_hud()
	_restore_saved_game_if_requested()
	_create_exit_portal()
	_create_resource_nodes()
	_create_minimap()
	_spawn_cavern_enemies()
	_create_notice()

func _process(delta: float) -> void:
	if _player != null:
		_player.world_time_seconds = fposmod(_player.world_time_seconds + delta, 240.0)
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_save_progress()
		_autosave_timer = 45.0

	for instance_id in _resource_respawn.keys():
		_resource_respawn[instance_id] = float(_resource_respawn[instance_id]) - delta
		if float(_resource_respawn[instance_id]) <= 0.0:
			for node in _resource_nodes:
				if is_instance_valid(node) and node.get_instance_id() == int(instance_id):
					node.visible = true
					node.set_meta("active", true)
					break
			_resource_respawn.erase(instance_id)

	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0 and is_instance_valid(_notice):
			_notice.visible = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_progress()

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	var input_viewport := get_viewport()
	if is_instance_valid(input_viewport):
		input_viewport.set_input_as_handled()
	match key:
		KEY_F:
			_try_exit_grove()
		KEY_E:
			_gather_nearest()

func _create_ground() -> void:
	var ground := Sprite2D.new()
	ground.texture = AMBER_TEXTURE
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.z_index = -100
	add_child(ground)

func _create_boundaries() -> void:
	_add_border_wall(Vector2(2048, 76), Vector2(4140, 1152))
	_add_border_wall(Vector2(4140, 1152), Vector2(2048, 2228))
	_add_border_wall(Vector2(2048, 2228), Vector2(-44, 1152))
	_add_border_wall(Vector2(-44, 1152), Vector2(2048, 76))

func _add_border_wall(point_a: Vector2, point_b: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.position = (point_a + point_b) * 0.5
	wall.rotation = (point_b - point_a).angle()
	wall.collision_layer = 1
	wall.collision_mask = 1
	var collision := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(point_a.distance_to(point_b), 24.0)
	collision.shape = rectangle
	wall.add_child(collision)
	add_child(wall)

func _create_player_and_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "GameHUD"
	_hud.set_script(HUD_SCRIPT)
	add_child(_hud)

	_player = PLAYER_SCENE.instantiate() as SlimePlayer
	_player.world_location = "amber_grove"
	_player.position = Vector2(2048.0, 1780.0)
	_player.stats_changed.connect(Callable(_hud, "update_stats"))
	_player.stamina_changed.connect(Callable(_hud, "update_stamina"))
	_player.skill_cooldown_changed.connect(Callable(_hud, "update_skill_cooldown"))
	_player.shield_state_changed.connect(Callable(_hud, "update_shield_state"))
	_player.died.connect(Callable(_hud, "show_game_over"))
	add_child(_player)
	var amber_camera := _player.get_node_or_null("Camera2D") as Camera2D
	if amber_camera != null:
		amber_camera.limit_right = 4096
		amber_camera.limit_bottom = 2304
	_hud.call("set_player", _player)

func _restore_saved_game_if_requested() -> void:
	if not SaveManager.load_requested:
		return
	var save_data: Dictionary = SaveManager.load_save()
	SaveManager.load_requested = false
	if save_data.is_empty():
		return
	if is_instance_valid(_player):
		_player.import_save_data(save_data)
		_player.world_location = "amber_grove"
		var amber_camera := _player.get_node_or_null("Camera2D") as Camera2D
		if amber_camera != null:
			amber_camera.limit_right = 4096
			amber_camera.limit_bottom = 2304
		if _player.health <= 0:
			_hud.call("show_game_over")

func _create_exit_portal() -> void:
	_portal = Node2D.new()
	_portal.name = "ForestReturnPortal"
	_portal.position = RETURN_PORTAL_POSITION
	_portal.z_index = 2

	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(-46, 5), Vector2(-42, -55), Vector2(-22, -94),
		Vector2(0, -112), Vector2(22, -94), Vector2(42, -55),
		Vector2(46, 5), Vector2(0, 28)
	])
	glow.color = Color(0.97, 0.60, 0.23, 0.28)
	_portal.add_child(glow)

	var ring := Polygon2D.new()
	ring.polygon = PackedVector2Array([
		Vector2(-30, 8), Vector2(-28, -50), Vector2(-14, -77),
		Vector2(0, -88), Vector2(14, -77), Vector2(28, -50),
		Vector2(30, 8), Vector2(0, 21)
	])
	ring.color = Color(0.98, 0.72, 0.34, 1.0)
	_portal.add_child(ring)

	var opening := Polygon2D.new()
	opening.polygon = PackedVector2Array([
		Vector2(-21, 6), Vector2(-19, -44), Vector2(-9, -64),
		Vector2(0, -72), Vector2(9, -64), Vector2(19, -44),
		Vector2(21, 6), Vector2(0, 14)
	])
	opening.color = Color(0.09, 0.15, 0.24, 1.0)
	_portal.add_child(opening)

	var rune := Polygon2D.new()
	rune.polygon = PackedVector2Array([
		Vector2(0, -56), Vector2(7, -39), Vector2(0, -25),
		Vector2(-7, -39)
	])
	rune.color = Color(1.0, 0.90, 0.66, 1.0)
	_portal.add_child(rune)

	var label := Label.new()
	label.text = "ВОЗВРАТ В ЛЕС · F"
	label.position = Vector2(-82, -132)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.08, 1.0))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	_portal.add_child(label)

	add_child(_portal)

func _try_exit_grove() -> void:
	if _player == null:
		return
	if _player.global_position.distance_to(RETURN_PORTAL_POSITION) > 125.0:
		_show_notice("Найди золотой портал у входа в рощу и подойди ближе.")
		return

	var cave_position := _player.global_position
	_player.world_location = "forest"
	_player.global_position = _player.return_position
	if not SaveManager.save_game(_player.export_save_data()):
		_player.global_position = cave_position
		_player.world_location = "amber_grove"
		_show_notice("Не удалось сохранить выход из Янтарной рощи.")
		return

	SaveManager.load_requested = true
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/main.tscn")
	if change_error != OK:
		SaveManager.load_requested = false
		_player.global_position = cave_position
		_player.world_location = "amber_grove"
		SaveManager.save_game(_player.export_save_data())
		push_error("Не удалось вернуться из Янтарной рощи: %s" % error_string(change_error))
		_show_notice("Не удалось открыть лесную локацию.")

func _create_resource_nodes() -> void:
	var nodes: Array[Dictionary] = [
		{"kind": "ember_core", "position": Vector2(1050, 870), "amount": 1},
		{"kind": "ember_core", "position": Vector2(1760, 940), "amount": 1},
		{"kind": "ember_core", "position": Vector2(2550, 1340), "amount": 2},
		{"kind": "ember_core", "position": Vector2(3160, 940), "amount": 2},
		{"kind": "ember_core", "position": Vector2(3560, 1240), "amount": 2},
		{"kind": "ember_core", "position": Vector2(1880, 1780), "amount": 1},
		{"kind": "stone", "position": Vector2(1450, 500), "amount": 5},
		{"kind": "stone", "position": Vector2(3000, 1650), "amount": 5},
		{"kind": "stone", "position": Vector2(700, 1400), "amount": 4},
		{"kind": "wood", "position": Vector2(1180, 1370), "amount": 4},
		{"kind": "wood", "position": Vector2(3320, 1250), "amount": 4}
	]
	for data in nodes:
		var node := Node2D.new()
		node.name = "AmberResource_%s" % str(data["kind"])
		node.add_to_group("amber_resources")
		node.position = data["position"]
		node.z_index = 1
		node.set_meta("resource_kind", str(data["kind"]))
		node.set_meta("amount", int(data["amount"]))
		node.set_meta("active", true)
		var shadow := Polygon2D.new()
		shadow.polygon = PackedVector2Array([
			Vector2(-22, 8), Vector2(-13, 0), Vector2(14, 0),
			Vector2(23, 8), Vector2(14, 14), Vector2(-14, 14)
		])
		shadow.color = Color(0.10, 0.035, 0.015, 0.8)
		node.add_child(shadow)

		var resource_sprite := Sprite2D.new()
		match str(data["kind"]):
			"ember_core":
				resource_sprite.texture = preload("res://assets/items/ember_core.svg")
			"stone":
				resource_sprite.texture = preload("res://assets/items/stone_ore_node.svg")
			_:
				resource_sprite.texture = preload("res://assets/items/wood_log_node.svg")
		resource_sprite.position = Vector2(0, -7)
		resource_sprite.scale = Vector2(0.95, 0.95)
		resource_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node.add_child(resource_sprite)
		add_child(node)
		_resource_nodes.append(node)

func _nearest_resource() -> Node2D:
	var best: Node2D = null
	var best_distance := 110.0
	for node in _resource_nodes:
		if not is_instance_valid(node) or not node.visible or not bool(node.get_meta("active", true)):
			continue
		var distance := _player.global_position.distance_to(node.global_position)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best

func _gather_nearest() -> void:
	if _player == null:
		return
	var node := _nearest_resource()
	if node == null:
		_show_notice("Подойди к залежи огненного ядра, камню или древесине и нажми E.")
		return

	var kind := str(node.get_meta("resource_kind", "ember_core"))
	var amount := int(node.get_meta("amount", 1))
	var material_name := "Огненное ядро" if kind == "ember_core" else ("Камень" if kind == "stone" else "Древесина")
	if kind == "ember_core":
		_player.collect_material("ember_core", amount)
	elif kind == "wood":
		_player.collect_material("wood", amount)
	else:
		_player.collect_material("stone", amount)
	node.visible = false
	node.set_meta("active", false)
	_resource_respawn[node.get_instance_id()] = 42.0
	_show_notice("Получено: %s ×%d" % [material_name, amount])
	if not SaveManager.save_game(_player.export_save_data()):
		_show_notice("Предмет собран, но сохранение не удалось.")

func _spawn_cavern_enemies() -> void:
	var spawns: Array[Dictionary] = [
		{"kind": "ember_fox", "position": Vector2(1120, 1020)},
		{"kind": "ember_fox", "position": Vector2(1700, 740)},
		{"kind": "ember_fox", "position": Vector2(2900, 780)},
		{"kind": "magma_slime", "position": Vector2(880, 1190)},
		{"kind": "magma_slime", "position": Vector2(2450, 1390)},
		{"kind": "flare_moth", "position": Vector2(2040, 500)},
		{"kind": "flare_moth", "position": Vector2(3320, 1130)},
		{"kind": "flare_moth", "position": Vector2(2870, 1700)}
	]
	for data in spawns:
		var enemy := ENEMY_SCENE.instantiate() as ForestSlime
		enemy.configure(str(data["kind"]))
		enemy.position = data["position"]
		add_child(enemy)

	var titan := ENEMY_SCENE.instantiate() as ForestSlime
	titan.configure("ember_titan")
	titan.position = Vector2(3630, 1050)
	add_child(titan)

func _create_minimap() -> void:
	_minimap_layer = CanvasLayer.new()
	_minimap_layer.name = "CavernMinimapLayer"
	_minimap_layer.layer = 5
	_minimap_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_minimap_layer)

	var root := Control.new()
	root.name = "CavernMinimapRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_layer.add_child(root)

	_minimap = Control.new()
	_minimap.name = "AmberMinimap"
	_minimap.set_script(MINIMAP_SCRIPT)
	_minimap.anchor_left = 1.0
	_minimap.anchor_top = 1.0
	_minimap.anchor_right = 1.0
	_minimap.anchor_bottom = 1.0
	_minimap.offset_left = -184
	_minimap.offset_top = -148
	_minimap.offset_right = -14
	_minimap.offset_bottom = -14
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_minimap)
	_minimap.call("set_player", _player)
	_minimap.call("set_location_mode", "amber_grove")

func _create_notice() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	_notice = Label.new()
	_notice.anchor_left = 0.5
	_notice.anchor_right = 0.5
	_notice.anchor_top = 1.0
	_notice.anchor_bottom = 1.0
	_notice.offset_left = -240
	_notice.offset_top = -118
	_notice.offset_right = 240
	_notice.offset_bottom = -90
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 13)
	_notice.add_theme_color_override("font_color", Color(0.74, 0.93, 1.0))
	_notice.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.05, 1.0))
	_notice.add_theme_constant_override("shadow_offset_x", 1)
	_notice.add_theme_constant_override("shadow_offset_y", 1)
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	layer.add_child(_notice)

func _show_notice(message: String) -> void:
	if not is_instance_valid(_notice):
		return
	_notice.text = message
	_notice.visible = true
	_notice_timer = 3.2

func _save_progress() -> void:
	if is_instance_valid(_player) and _player.world_location == "amber_grove":
		SaveManager.save_game(_player.export_save_data())
