extends Node2D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")
const HUD_SCRIPT: Script = preload("res://scripts/hud.gd")
const MINIMAP_SCRIPT: Script = preload("res://scripts/minimap.gd")
const CAVE_TEXTURE: Texture2D = preload("res://assets/environment/crystal_cavern.svg")
const WORLD_SIZE := Vector2(3072.0, 1800.0)
const WORLD_CENTER := Vector2(1536.0, 900.0)
const RETURN_PORTAL_POSITION := Vector2(1536.0, 1500.0)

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
	_rng.seed = 281226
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
			_try_exit_cavern()
		KEY_E:
			_gather_nearest()

func _create_ground() -> void:
	var ground := Sprite2D.new()
	ground.texture = CAVE_TEXTURE
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.z_index = -100
	add_child(ground)

func _create_boundaries() -> void:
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
	_player.position = Vector2(1536.0, 1380.0)
	_player.stats_changed.connect(Callable(_hud, "update_stats"))
	_player.stamina_changed.connect(Callable(_hud, "update_stamina"))
	_player.skill_cooldown_changed.connect(Callable(_hud, "update_skill_cooldown"))
	_player.shield_state_changed.connect(Callable(_hud, "update_shield_state"))
	_player.died.connect(Callable(_hud, "show_game_over"))
	add_child(_player)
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
		_player.world_location = "crystal_cavern"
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
	label.text = "ВЫХОД В ЛЕС · F"
	label.position = Vector2(-82, -132)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.08, 1.0))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	_portal.add_child(label)

	add_child(_portal)

func _try_exit_cavern() -> void:
	if _player == null:
		return
	if _player.global_position.distance_to(RETURN_PORTAL_POSITION) > 125.0:
		_show_notice("Найди золотой портал у входа и подойди ближе.")
		return

	var cave_position := _player.global_position
	_player.world_location = "forest"
	_player.global_position = _player.return_position
	if not SaveManager.save_game(_player.export_save_data()):
		_player.global_position = cave_position
		_player.world_location = "crystal_cavern"
		_show_notice("Не удалось сохранить выход из пещеры.")
		return

	SaveManager.load_requested = true
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/main.tscn")
	if change_error != OK:
		SaveManager.load_requested = false
		_player.global_position = cave_position
		_player.world_location = "crystal_cavern"
		SaveManager.save_game(_player.export_save_data())
		push_error("Не удалось вернуться в лес: %s" % error_string(change_error))
		_show_notice("Не удалось открыть лесную локацию.")

func _create_resource_nodes() -> void:
	var nodes: Array[Dictionary] = [
		{"kind": "arcane_core", "position": Vector2(840, 1010), "amount": 2},
		{"kind": "arcane_core", "position": Vector2(1240, 570), "amount": 2},
		{"kind": "arcane_core", "position": Vector2(1860, 1240), "amount": 2},
		{"kind": "arcane_core", "position": Vector2(2260, 820), "amount": 3},
		{"kind": "arcane_core", "position": Vector2(2300, 500), "amount": 2},
		{"kind": "stone", "position": Vector2(1030, 1430), "amount": 5},
		{"kind": "stone", "position": Vector2(2020, 380), "amount": 5},
		{"kind": "stone", "position": Vector2(690, 650), "amount": 4},
		{"kind": "arcane_core", "position": Vector2(1730, 720), "amount": 2}
	]

	for data in nodes:
		var node := Node2D.new()
		node.name = "CavernResource_%s" % str(data["kind"])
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
		shadow.color = Color(0.015, 0.025, 0.05, 0.8)
		node.add_child(shadow)

		if str(data["kind"]) == "arcane_core":
			var crystal := Polygon2D.new()
			crystal.polygon = PackedVector2Array([
				Vector2(-14, 9), Vector2(-11, -11), Vector2(-4, -28),
				Vector2(2, -15), Vector2(12, -20), Vector2(16, 8), Vector2(0, 17)
			])
			crystal.color = Color(0.27, 0.68, 0.94, 1.0)
			node.add_child(crystal)

			var shine := Polygon2D.new()
			shine.polygon = PackedVector2Array([
				Vector2(-6, 5), Vector2(-4, -12), Vector2(0, -24),
				Vector2(2, -2)
			])
			shine.color = Color(0.86, 0.98, 1.0, 0.96)
			node.add_child(shine)
		else:
			var rock := Polygon2D.new()
			rock.polygon = PackedVector2Array([
				Vector2(-20, 3), Vector2(-14, -12), Vector2(-5, -19),
				Vector2(11, -17), Vector2(21, -1), Vector2(12, 9),
				Vector2(-13, 10)
			])
			rock.color = Color(0.39, 0.48, 0.58, 1.0)
			node.add_child(rock)

			var rock_shine := Polygon2D.new()
			rock_shine.polygon = PackedVector2Array([
				Vector2(-10, -5), Vector2(-5, -14), Vector2(4, -15),
				Vector2(0, -6)
			])
			rock_shine.color = Color(0.70, 0.82, 0.92, 0.85)
			node.add_child(rock_shine)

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
		_show_notice("Подойди к кристаллу или камню и нажми E.")
		return

	var kind := str(node.get_meta("resource_kind", "arcane_core"))
	var amount := int(node.get_meta("amount", 1))
	var material_name := "Магическое ядро" if kind == "arcane_core" else "Камень"
	_player.collect_material(kind, amount)
	node.visible = false
	node.set_meta("active", false)
	_resource_respawn[node.get_instance_id()] = 35.0
	_show_notice("Получено: %s ×%d" % [material_name, amount])
	if not SaveManager.save_game(_player.export_save_data()):
		_show_notice("Предмет собран, но сохранение не удалось.")

func _spawn_cavern_enemies() -> void:
	var spawns: Array[Dictionary] = [
		{"kind": "crystal_slime", "position": Vector2(1120, 930)},
		{"kind": "crystal_slime", "position": Vector2(1710, 820)},
		{"kind": "crystal_slime", "position": Vector2(1990, 1150)},
		{"kind": "crystal_beetle", "position": Vector2(900, 690)},
		{"kind": "crystal_beetle", "position": Vector2(2080, 590)},
		{"kind": "spore_shroom", "position": Vector2(1430, 620)},
		{"kind": "spore_shroom", "position": Vector2(2180, 1040)}
	]
	for data in spawns:
		var enemy := ENEMY_SCENE.instantiate() as ForestSlime
		enemy.configure(str(data["kind"]))
		enemy.position = data["position"]
		add_child(enemy)

	var guardian := ENEMY_SCENE.instantiate() as ForestSlime
	guardian.configure("crystal_warden")
	guardian.position = Vector2(2360, 820)
	add_child(guardian)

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
	_minimap.name = "CavernMinimap"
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
	_minimap.call("set_location_mode", "crystal_cavern")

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
	if is_instance_valid(_player) and _player.world_location == "crystal_cavern":
		SaveManager.save_game(_player.export_save_data())
