extends Node2D

const DRAGON_TEXTURE: Texture2D = preload("res://assets/characters/sealed_dragon.png")
const ELDER_TEXTURE: Texture2D = preload("res://assets/characters/goblin_elder_sheet.svg")
const MERCHANT_TEXTURE: Texture2D = preload("res://assets/characters/goblin_trader_sheet.svg")
const BLACKSMITH_TEXTURE: Texture2D = preload("res://assets/characters/goblin_smith_sheet.svg")
const HOBGOBLIN_TEXTURE: Texture2D = preload("res://assets/characters/hobgoblin_sheet.svg")
const WOOD_NODE_TEXTURE: Texture2D = preload("res://assets/items/wood_log_node.svg")
const STONE_NODE_TEXTURE: Texture2D = preload("res://assets/items/stone_ore_node.svg")
const HOUSE_TEXTURE: Texture2D = preload("res://assets/structures/house.svg")
const WORKSHOP_TEXTURE: Texture2D = preload("res://assets/structures/workshop.svg")
const TOWER_TEXTURE: Texture2D = preload("res://assets/structures/watchtower.svg")
const TOWN_HALL_TEXTURE: Texture2D = preload("res://assets/structures/town_hall.svg")
const MINIMAP_SCRIPT: Script = preload("res://scripts/minimap.gd")

var player: SlimePlayer
var _canvas: CanvasLayer
var _root: Control
var _overlay: ColorRect
var _modal: PanelContainer
var _modal_content: VBoxContainer
var _modal_scroll: ScrollContainer
var _hint: Label
var _minimap: Control
var _dragon: Node2D
var _interactables: Array[Node2D] = []
var _resource_timers: Dictionary = {}
var _dialogue_lines: Array[String] = []
var _dialogue_index: int = 0
var _dialogue_reward: String = ""
var _dialogue_title: String = "ВЕЛДОР · ДРЕВНИЙ ДРАКОН"
var _village_visuals: Array[Node2D] = []
var _resident_npcs: Array[Node2D] = []
var _housing_residents: Array[Node2D] = []
var _resident_update_timer: float = 0.0
var _notification_timer: float = 0.0
var _notification: Label
var _animation_clock: float = 0.0
var _construction_timer: float = 0.0
var _construction_notice_timer: float = 0.0

func setup(player_ref: SlimePlayer) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("campaign_system")
	player = player_ref
	if not player.dragon_absorbed:
		_create_dragon()
	_create_elder()
	_create_gathering_nodes()
	_register_choppable_trees()
	_create_ruins_landmark()
	_create_cavern_portal()
	_create_amber_portal()
	_create_hud()
	_refresh_village_visuals()
	if not player.intro_seen:
		call_deferred("_start_intro")

func _process(delta: float) -> void:
	_animation_clock += delta
	if not get_tree().paused and player != null:
		player.world_time_seconds = fposmod(player.world_time_seconds + delta, 240.0)
		_resident_update_timer += delta
		if _resident_update_timer >= 0.15:
			_resident_update_timer = 0.0
			_update_resident_routines()
		_update_goblin_construction(delta)
	for interactable in _interactables:
		if not is_instance_valid(interactable):
			continue
		var idle_sprite := interactable.get_node_or_null("Sprite2D") as Sprite2D
		if idle_sprite != null:
			var base_y: float = float(idle_sprite.get_meta("idle_base_y", idle_sprite.position.y))
			idle_sprite.position.y = base_y + sin(_animation_clock * 2.2 + interactable.position.x * 0.01) * 1.8
			if idle_sprite.hframes > 1:
				var animation_speed: float = 6.0 if bool(interactable.get_meta("schedule_walking", false)) else 2.2
				idle_sprite.frame = int(_animation_clock * animation_speed + interactable.position.x * 0.004) % idle_sprite.hframes
	for instance_id in _resource_timers.keys():
		_resource_timers[instance_id] = float(_resource_timers[instance_id]) - delta
		if float(_resource_timers[instance_id]) <= 0.0:
			for node in _interactables:
				if is_instance_valid(node) and node.get_instance_id() == int(instance_id):
					node.visible = true
					node.rotation = 0.0
					node.modulate = Color.WHITE
					node.set_meta("active", true)
					var restored_body := node.get_node_or_null("TreeBody") as StaticBody2D
					if restored_body != null:
						restored_body.collision_layer = 1
						restored_body.collision_mask = 1
					break
			_resource_timers.erase(instance_id)
	if _notification_timer > 0.0:
		_notification_timer -= delta
		if _notification_timer <= 0.0 and is_instance_valid(_notification):
			_notification.visible = false

func _update_goblin_construction(delta: float) -> void:
	if player == null or not player.has_camp or player.house_count >= 3 or not player.has_hobgoblin_builder():
		_construction_timer = 0.0
		return
	_construction_timer += delta
	_construction_notice_timer = maxf(0.0, _construction_notice_timer - delta)
	if _construction_timer < 12.0:
		return
	_construction_timer = 0.0

	if player.construction_progress <= 0:
		if player.wood_count < 14 or player.stone_count < 5:
			if _construction_notice_timer <= 0.0:
				_show_notice("Хобгоблин-плотник ждёт 14 древесины и 5 камня для нового дома.")
				_construction_notice_timer = 24.0
			return
		player.wood_count -= 14
		player.stone_count -= 5
		player.construction_progress = 1
		_show_notice("Хобгоблин-плотник выровнял площадку и заложил фундамент.")
	elif player.construction_progress == 1:
		player.construction_progress = 2
		_show_notice("Строитель поднял деревянный каркас будущего дома.")
	else:
		player.house_count = mini(3, player.house_count + 1)
		player.construction_progress = 0
		_show_notice("Дом готов! В деревне появится новый гоблин-житель.")
	_refresh_village_visuals()
	SaveManager.save_game(player.export_save_data())

func is_modal_open() -> bool:
	return is_instance_valid(_overlay) and _overlay.visible

func close_modal_from_hud() -> void:
	if is_modal_open():
		_close_modal()

func _mark_event_handled() -> void:
	var input_viewport := get_viewport()
	if is_instance_valid(input_viewport):
		input_viewport.set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	if is_modal_open():
		if key == KEY_ESCAPE:
			_mark_event_handled()
			_close_modal()
		return
	match key:
		KEY_F:
			# Mark the event before interaction: entering a portal can replace
			# this scene, after which get_viewport() on the old node is null.
			_mark_event_handled()
			_interact_nearest()
		KEY_E:
			_mark_event_handled()
			_gather_nearest()
		KEY_N:
			if player != null and player.dragon_absorbed:
				_mark_event_handled()
				_talk_to_inner_dragon()
		KEY_B:
			_mark_event_handled()
			_open_settlement()
		KEY_V:
			_mark_event_handled()
			_open_evolution()
		KEY_J:
			_mark_event_handled()
			_open_skill_codex()

func _create_dragon() -> void:
	_dragon = Node2D.new()
	_dragon.name = "SealedDragonNPC"
	_dragon.position = Vector2(1690, 820)
	_dragon.z_index = 2
	_dragon.add_to_group("campaign_interactables")
	_dragon.set_meta("interact_type", "dragon")
	var sprite := Sprite2D.new()
	sprite.texture = DRAGON_TEXTURE
	sprite.scale = Vector2(0.62, 0.62)
	sprite.position = Vector2(0, -56)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dragon.add_child(sprite)
	var name_label := _world_label("ВЕЛДОР · ЗАПЕЧАТАН", Color(0.68, 0.88, 1.0), 11)
	name_label.position = Vector2(-72, -158)
	_dragon.add_child(name_label)
	add_child(_dragon)
	_interactables.append(_dragon)

func _create_elder() -> void:
	var elder := Node2D.new()
	elder.name = "ForestElderNPC"
	elder.position = Vector2(1390, 1010)
	elder.z_index = 2
	elder.add_to_group("campaign_interactables")
	elder.set_meta("interact_type", "elder")
	elder.set_meta("resident_id", "elder_eiren")
	elder.set_meta("resident_role", "elder")
	elder.set_meta("resident_name", "Старый гоблин")
	elder.set_meta("profession", "старейшина гоблинов")
	elder.set_meta("home_position", Vector2(1490, 1140))
	elder.set_meta("work_position", Vector2(1390, 1010))
	elder.set_meta("leisure_position", Vector2(1450, 1150))
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = ELDER_TEXTURE
	sprite.position = Vector2(0, -38)
	sprite.scale = Vector2(1.05, 1.05)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.set_meta("idle_base_y", sprite.position.y)
	elder.add_child(sprite)
	var label := _world_label("СТАРЕЙШИНА ГОБЛИНОВ", Color(0.94, 0.82, 0.57), 10)
	label.name = "NameLabel"
	label.position = Vector2(-66, -90)
	elder.add_child(label)
	add_child(elder)
	_interactables.append(elder)
	_resident_npcs.append(elder)
	_apply_goblin_roster_identity(elder)

	_create_villager_npc("VillageMerchantNPC", Vector2(1570, 1050), MERCHANT_TEXTURE, "Гоблин-торговец", "merchant")
	_create_villager_npc("VillageBlacksmithNPC", Vector2(1700, 1085), BLACKSMITH_TEXTURE, "Гоблин-кузнец", "blacksmith")

func _create_villager_npc(node_name: String, world_position: Vector2, texture: Texture2D, display_name: String, interaction_type: String) -> Node2D:
	var npc := Node2D.new()
	npc.name = node_name
	npc.position = world_position
	npc.z_index = 2
	npc.add_to_group("campaign_interactables")
	npc.set_meta("interact_type", interaction_type)
	npc.set_meta("resident_id", node_name)
	npc.set_meta("resident_role", interaction_type)
	npc.set_meta("resident_name", display_name)
	var default_professions := {"merchant": "торговец", "blacksmith": "кузнец", "resident": "житель племени"}
	npc.set_meta("profession", str(default_professions.get(interaction_type, interaction_type)))
	npc.set_meta("home_position", world_position + Vector2(0, 55))
	npc.set_meta("work_position", world_position)
	npc.set_meta("leisure_position", Vector2(1450, 1150))
	var sprite := Sprite2D.new()
	sprite.name = "Sprite2D"
	sprite.texture = texture
	sprite.position = Vector2(0, -38)
	sprite.scale = Vector2(1.05, 1.05)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.set_meta("idle_base_y", sprite.position.y)
	npc.add_child(sprite)
	var label := _world_label(display_name.to_upper(), Color(0.86, 0.92, 0.99), 9)
	label.name = "NameLabel"
	label.position = Vector2(-54, -90)
	npc.add_child(label)
	add_child(npc)
	_interactables.append(npc)
	_resident_npcs.append(npc)
	_apply_goblin_roster_identity(npc)
	return npc

func _apply_goblin_roster_identity(resident: Node2D) -> void:
	if player == null or not is_instance_valid(resident):
		return
	var resident_id := str(resident.get_meta("resident_id", resident.name))
	if not player.monster_roster.has(resident_id):
		return
	var record: Variant = player.monster_roster[resident_id]
	if not record is Dictionary:
		return
	var chosen_name := str(record.get("name", "Безымянный"))
	var profession := str(record.get("profession", resident.get_meta("profession", "житель племени")))
	resident.set_meta("resident_name", chosen_name)
	resident.set_meta("profession", profession)
	resident.set_meta("hobgoblin_awakened", true)
	var label := resident.get_node_or_null("NameLabel") as Label
	if label != null:
		label.text = "%s · ХОБГОБЛИН" % chosen_name.to_upper()
		label.add_theme_color_override("font_color", Color(0.72, 0.96, 0.63))
	var sprite := resident.get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		sprite.texture = HOBGOBLIN_TEXTURE
		sprite.hframes = 4
		sprite.vframes = 1
		sprite.scale = Vector2(1.18, 1.18)
		sprite.position = Vector2(0, -43)
		sprite.set_meta("idle_base_y", sprite.position.y)

func _append_goblin_naming_controls(resident: Node2D) -> void:
	if player == null or not is_instance_valid(resident):
		return
	var resident_id := str(resident.get_meta("resident_id", resident.name))
	if player.monster_roster.has(resident_id):
		var record: Dictionary = player.monster_roster[resident_id]
		_modal_content.add_child(_make_label("Имя даровано: %s · форма: ХОБГОБЛИН" % str(record.get("name", "")), 13, Color(0.70, 0.96, 0.65)))
		return
	_modal_content.add_child(_make_label("ПРОБУЖДЕНИЕ ИМЕНИ · 30 МАНЫ", 13, Color(0.74, 0.88, 1.0)))
	_modal_content.add_child(_make_label("Даруй гоблину имя. Его тело изменится, он станет хобгоблином и сохранит свою профессию. Традиция племени говорит: имя дарует силу и ответственность.", 12, Color(0.80, 0.89, 0.84)))
	var name_input := LineEdit.new()
	name_input.placeholder_text = "Введи имя (2–16 символов)"
	name_input.max_length = 16
	name_input.custom_minimum_size.y = 38
	_modal_content.add_child(name_input)
	var name_button := _make_button("ДАРОВАТЬ ИМЯ · 30 МАНЫ", _awaken_named_goblin.bind(resident, name_input), player.mana < 30.0)
	_modal_content.add_child(name_button)

func _awaken_named_goblin(resident: Node2D, name_input: LineEdit) -> void:
	if player == null or not is_instance_valid(resident):
		return
	var resident_id := str(resident.get_meta("resident_id", resident.name))
	var chosen_name := name_input.text.strip_edges()
	var profession := str(resident.get_meta("profession", "житель племени"))
	if player.awaken_goblin(resident_id, chosen_name, profession):
		_apply_goblin_roster_identity(resident)
		SaveManager.save_game(player.export_save_data())
		_show_notice("%s пробуждён как хобгоблин. Потрачено 30 маны." % chosen_name)
		_close_modal()
	else:
		_show_notice("Нужно 30 маны и имя длиной от 2 до 16 символов. Этот гоблин уже мог получить имя.")


func _create_housing_resident(index: int, home_position: Vector2) -> void:
	var resident_names: Array[String] = ["Гоблин-собиратель", "Гоблин-плотник", "Гоблин-вестник"]
	var resident_jobs: Array[String] = ["собиратель", "плотник", "курьер"]
	var resident_roles: Array[String] = ["gatherer", "builder", "courier"]
	var resident_textures: Array[Texture2D] = [MERCHANT_TEXTURE, BLACKSMITH_TEXTURE, ELDER_TEXTURE]
	if index < 0 or index >= resident_names.size():
		return
	var resident := _create_villager_npc(
		"VillageResident_%d" % (index + 1),
		home_position,
		resident_textures[index],
		resident_names[index],
		"resident"
	)
	resident.set_meta("resident_role", resident_roles[index])
	resident.set_meta("profession", resident_jobs[index])
	resident.set_meta("home_position", home_position + Vector2(0, 34))
	resident.set_meta("work_position", [
		Vector2(1300, 1100), Vector2(1715, 1110), Vector2(1630, 1210)
	][index])
	resident.set_meta("leisure_position", [
		Vector2(1460, 1180), Vector2(1510, 1160), Vector2(1600, 1190)
	][index])
	_apply_goblin_roster_identity(resident)
	_housing_residents.append(resident)

func _sync_residents_to_housing() -> void:
	if player == null or not player.has_camp:
		return
	var house_positions: Array[Vector2] = [
		Vector2(1524, 1128), Vector2(1598, 1150), Vector2(1672, 1128)
	]
	while _housing_residents.size() < mini(player.house_count, house_positions.size()):
		var resident_index := _housing_residents.size()
		_create_housing_resident(resident_index, house_positions[resident_index])

func _current_game_hour() -> int:
	if player == null:
		return 8
	return int(floor(player.world_time_seconds / 10.0)) % 24

func _resident_destination(resident: Node2D, hour: int) -> Vector2:
	var home: Vector2 = resident.get_meta("home_position", resident.position)
	var work: Vector2 = resident.get_meta("work_position", resident.position)
	var leisure: Vector2 = resident.get_meta("leisure_position", home)
	var role := str(resident.get_meta("resident_role", ""))
	if role == "blacksmith" and player != null and not player.has_workshop:
		work = Vector2(1450, 1170)
	elif role == "blacksmith" and player != null and player.has_workshop:
		work = Vector2(1760, 1115)
	var shift_start := 8
	var shift_end := 17
	if role == "elder":
		shift_start = 7
		shift_end = 18
	elif role == "blacksmith":
		shift_start = 7
		shift_end = 17
	if hour >= shift_start and hour < shift_end:
		return work
	if hour >= 17 and hour < 21:
		return leisure
	return home

func _update_resident_routines() -> void:
	var hour := _current_game_hour()
	for resident in _resident_npcs:
		if not is_instance_valid(resident):
			continue
		var destination := _resident_destination(resident, hour)
		var previous_position := resident.position
		resident.position = resident.position.move_toward(destination, 34.0 * 0.15)
		var is_walking := previous_position.distance_squared_to(resident.position) > 0.01
		resident.set_meta("schedule_walking", is_walking)
		var sprite := resident.get_node_or_null("Sprite2D") as Sprite2D
		if sprite != null and is_walking:
			sprite.flip_h = resident.position.x < previous_position.x

func _create_gathering_nodes() -> void:
	var nodes: Array[Dictionary] = [
		{"kind":"wood", "pos":Vector2(1260, 1160), "amount":4},
		{"kind":"wood", "pos":Vector2(1160, 930), "amount":4},
		{"kind":"wood", "pos":Vector2(1900, 1120), "amount":4},
		{"kind":"wood", "pos":Vector2(2140, 780), "amount":4},
		{"kind":"wood", "pos":Vector2(940, 1360), "amount":4},
		{"kind":"stone", "pos":Vector2(1200, 690), "amount":3},
		{"kind":"stone", "pos":Vector2(2010, 1390), "amount":3},
		{"kind":"stone", "pos":Vector2(2370, 980), "amount":3},
		{"kind":"stone", "pos":Vector2(820, 1020), "amount":3},
		{"kind":"arcane_core", "pos":Vector2(2320, 875), "amount":1},
		{"kind":"arcane_core", "pos":Vector2(2580, 900), "amount":1},
		{"kind":"arcane_core", "pos":Vector2(2600, 1220), "amount":1}
	]
	for data in nodes:
		var node := Node2D.new()
		node.position = data["pos"]
		node.z_index = 1
		node.add_to_group("campaign_interactables")
		node.set_meta("interact_type", str(data["kind"]))
		node.set_meta("amount", int(data["amount"]))
		node.set_meta("active", true)
		if str(data["kind"]) == "wood" or str(data["kind"]) == "stone":
			var resource_sprite := Sprite2D.new()
			resource_sprite.texture = WOOD_NODE_TEXTURE if str(data["kind"]) == "wood" else STONE_NODE_TEXTURE
			resource_sprite.position = Vector2(0, -7)
			resource_sprite.scale = Vector2(0.88, 0.88)
			resource_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			node.add_child(resource_sprite)
		else:
			var crystal := Polygon2D.new()
			crystal.polygon = PackedVector2Array([
				Vector2(-12, 8), Vector2(-9, -9), Vector2(-3, -21),
				Vector2(3, -10), Vector2(10, -5), Vector2(13, 9), Vector2(0, 14)
			])
			crystal.color = Color(0.32, 0.70, 0.94)
			node.add_child(crystal)
			var crystal_shine := Polygon2D.new()
			crystal_shine.polygon = PackedVector2Array([
				Vector2(-4, 4), Vector2(-3, -10), Vector2(0, -17), Vector2(2, 1)
			])
			crystal_shine.color = Color(0.83, 0.96, 1.0, 0.94)
			node.add_child(crystal_shine)
		add_child(node)
		_interactables.append(node)

func _register_choppable_trees() -> void:
	for tree_node in get_tree().get_nodes_in_group("choppable_trees"):
		var tree := tree_node as Node2D
		if tree == null:
			continue
		tree.set_meta("interact_type", "tree")
		tree.set_meta("amount", 4)
		tree.set_meta("active", true)
		if not _interactables.has(tree):
			_interactables.append(tree)
	for rock_node in get_tree().get_nodes_in_group("choppable_rocks"):
		var rock := rock_node as Node2D
		if rock == null:
			continue
		rock.set_meta("interact_type", "stone")
		rock.set_meta("amount", 2)
		rock.set_meta("active", true)
		if not _interactables.has(rock):
			_interactables.append(rock)

func _create_ruins_landmark() -> void:
	var ruins := Node2D.new()
	ruins.name = "ForgottenRuinsLandmark"
	ruins.position = Vector2(2480, 1030)
	ruins.z_index = -1
	var left_pillar := Polygon2D.new()
	left_pillar.polygon = PackedVector2Array([Vector2(-62,-6), Vector2(-58,-86), Vector2(-39,-104), Vector2(-19,-87), Vector2(-16,-5)])
	left_pillar.color = Color(0.35, 0.40, 0.48)
	ruins.add_child(left_pillar)
	var right_pillar := Polygon2D.new()
	right_pillar.polygon = PackedVector2Array([Vector2(16,-5), Vector2(19,-87), Vector2(40,-104), Vector2(59,-86), Vector2(63,-6)])
	right_pillar.color = Color(0.35, 0.40, 0.48)
	ruins.add_child(right_pillar)
	var lintel := Polygon2D.new()
	lintel.polygon = PackedVector2Array([Vector2(-72,-86), Vector2(-53,-116), Vector2(52,-116), Vector2(73,-86)])
	lintel.color = Color(0.45, 0.50, 0.59)
	ruins.add_child(lintel)
	var portal := Polygon2D.new()
	portal.polygon = PackedVector2Array([Vector2(-25,-15), Vector2(-21,-65), Vector2(0,-82), Vector2(21,-65), Vector2(25,-15)])
	portal.color = Color(0.23, 0.70, 0.92, 0.72)
	ruins.add_child(portal)
	var label := _world_label("ЗАБЫТЫЕ РУИНЫ · БОСС", Color(0.75, 0.84, 1.0), 12)
	label.position = Vector2(-105, -146)
	ruins.add_child(label)
	add_child(ruins)

func _create_cavern_portal() -> void:
	var portal := Node2D.new()
	portal.name = "CrystalCavernPortal"
	portal.position = Vector2(2700, 800)
	portal.z_index = 1
	portal.add_to_group("campaign_interactables")
	portal.set_meta("interact_type", "cave_portal")

	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(-42, 4), Vector2(-36, -52), Vector2(-20, -86),
		Vector2(0, -98), Vector2(20, -86), Vector2(36, -52),
		Vector2(42, 4), Vector2(20, 24), Vector2(-20, 24)
	])
	glow.color = Color(0.10, 0.54, 0.83, 0.26)
	portal.add_child(glow)

	var outer_ring := Polygon2D.new()
	outer_ring.polygon = PackedVector2Array([
		Vector2(-29, 6), Vector2(-26, -48), Vector2(-13, -71),
		Vector2(0, -80), Vector2(13, -71), Vector2(26, -48),
		Vector2(29, 6), Vector2(0, 20)
	])
	outer_ring.color = Color(0.24, 0.68, 0.91, 0.96)
	portal.add_child(outer_ring)

	var inner_opening := Polygon2D.new()
	inner_opening.polygon = PackedVector2Array([
		Vector2(-20, 4), Vector2(-18, -43), Vector2(-9, -61),
		Vector2(0, -68), Vector2(9, -61), Vector2(18, -43),
		Vector2(20, 4), Vector2(0, 12)
	])
	inner_opening.color = Color(0.035, 0.075, 0.15, 1.0)
	portal.add_child(inner_opening)

	var rune := Polygon2D.new()
	rune.polygon = PackedVector2Array([
		Vector2(0, -54), Vector2(7, -39), Vector2(0, -25),
		Vector2(-7, -39)
	])
	rune.color = Color(0.74, 0.96, 1.0, 1.0)
	portal.add_child(rune)

	for side in [-1, 1]:
		var shard := Polygon2D.new()
		shard.polygon = PackedVector2Array([
			Vector2(0, 14), Vector2(-7, -10), Vector2(0, -39),
			Vector2(8, -8)
		])
		shard.position = Vector2(float(side) * 40.0, 0.0)
		shard.scale.x = float(side)
		shard.color = Color(0.31, 0.78, 0.96, 0.9)
		portal.add_child(shard)

	var label := _world_label("КРИСТАЛЬНЫЙ ГРОТ · F", Color(0.70, 0.91, 1.0), 10)
	label.position = Vector2(-90, -120)
	portal.add_child(label)
	add_child(portal)
	_interactables.append(portal)

func _create_amber_portal() -> void:
	var portal := Node2D.new()
	portal.name = "AmberGrovePortal"
	portal.position = Vector2(1020, 1240)
	portal.z_index = 1
	portal.add_to_group("campaign_interactables")
	portal.set_meta("interact_type", "amber_portal")

	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(-44, 5), Vector2(-38, -54), Vector2(-20, -90),
		Vector2(0, -104), Vector2(20, -90), Vector2(38, -54),
		Vector2(44, 5), Vector2(0, 24)
	])
	glow.color = Color(1.0, 0.39, 0.12, 0.30)
	portal.add_child(glow)

	var outer_ring := Polygon2D.new()
	outer_ring.polygon = PackedVector2Array([
		Vector2(-30, 7), Vector2(-27, -49), Vector2(-13, -75),
		Vector2(0, -86), Vector2(13, -75), Vector2(27, -49),
		Vector2(30, 7), Vector2(0, 20)
	])
	outer_ring.color = Color(0.98, 0.53, 0.19, 0.98)
	portal.add_child(outer_ring)

	var inner_opening := Polygon2D.new()
	inner_opening.polygon = PackedVector2Array([
		Vector2(-21, 5), Vector2(-19, -43), Vector2(-9, -64),
		Vector2(0, -72), Vector2(9, -64), Vector2(19, -43),
		Vector2(21, 5), Vector2(0, 14)
	])
	inner_opening.color = Color(0.13, 0.055, 0.035, 1.0)
	portal.add_child(inner_opening)

	var rune := Polygon2D.new()
	rune.polygon = PackedVector2Array([
		Vector2(0, -56), Vector2(8, -39), Vector2(0, -25),
		Vector2(-8, -39)
	])
	rune.color = Color(1.0, 0.88, 0.52, 1.0)
	portal.add_child(rune)

	var label := _world_label("ЯНТАРНАЯ РОЩА · F", Color(1.0, 0.72, 0.42), 10)
	label.position = Vector2(-82, -122)
	portal.add_child(label)
	add_child(portal)
	_interactables.append(portal)

func _create_hud() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 5
	_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_canvas)
	_root = Control.new()
	_root.name = "CampaignOverlayRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# This CanvasLayer sits above the main HUD. It must not swallow clicks
	# while its dialog overlay is hidden, otherwise lower-layer buttons never fire.
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	_canvas.add_child(_root)
	_hint = Label.new()
	_hint.text = "F: поговорить   ·   E: собрать ресурсы   ·   B: поселение   ·   V: эволюция   ·   J: навыки"
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(300, 508)
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.size = Vector2(640, 20)
	_hint.add_theme_color_override("font_color", Color(0.86, 0.94, 0.91))
	_hint.add_theme_color_override("font_shadow_color", Color(0.02,0.04,0.04,0.9))
	_hint.add_theme_constant_override("shadow_offset_x", 1)
	_hint.add_theme_constant_override("shadow_offset_y", 1)
	_root.add_child(_hint)
	_notification = Label.new()
	_notification.anchor_left = 0.5
	_notification.anchor_right = 0.5
	_notification.anchor_top = 1.0
	_notification.anchor_bottom = 1.0
	_notification.offset_left = -220
	_notification.offset_top = -76
	_notification.offset_right = 220
	_notification.offset_bottom = -48
	_notification.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notification.add_theme_font_size_override("font_size", 14)
	_notification.add_theme_color_override("font_color", Color(0.84, 1.0, 0.87))
	_notification.visible = false
	_notification.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_notification)
	_overlay = ColorRect.new()
	_overlay.color = Color(0.015, 0.026, 0.04, 0.80)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.add_child(_overlay)
	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.offset_left = -270
	_modal.offset_top = -205
	_modal.offset_right = 270
	_modal.offset_bottom = 205
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.075, 0.09, 0.98)
	style.border_color = Color(0.20, 0.68, 0.77, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	_modal.add_theme_stylebox_override("panel", style)
	_overlay.add_child(_modal)
	_modal_scroll = ScrollContainer.new()
	_modal_scroll.custom_minimum_size = Vector2(500, 370)
	_modal_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal.add_child(_modal_scroll)
	_modal_content = VBoxContainer.new()
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content.add_theme_constant_override("separation", 10)
	_modal_scroll.add_child(_modal_content)

	_minimap = Control.new()
	_minimap.name = "WorldMinimap"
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
	_root.add_child(_minimap)
	_minimap.call("set_player", player)

func _world_label(text_value: String, color_value: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color_value)
	label.add_theme_color_override("font_shadow_color", Color(0.02,0.03,0.05,1.0))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label

func _make_label(text_value: String, size: int = 14, color: Color = Color(0.9,0.95,0.95)) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(text_value: String, callback: Callable, disabled: bool = false) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 38)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.disabled = disabled
	button.pressed.connect(callback)
	return button

func _clear_modal() -> void:
	for child in _modal_content.get_children():
		child.queue_free()

func _show_modal(title: String, subtitle: String = "") -> void:
	_clear_modal()
	_modal_content.add_child(_make_label(title, 23, Color(0.76, 0.94, 1.0)))
	if not subtitle.is_empty():
		_modal_content.add_child(_make_label(subtitle, 13, Color(0.77, 0.85, 0.87)))
	_overlay.visible = true
	get_tree().paused = true

func _close_modal() -> void:
	_overlay.visible = false
	get_tree().paused = false

func _show_notice(text_value: String) -> void:
	_notification.text = text_value
	_notification.visible = true
	_notification_timer = 3.0

func _nearest_interactable(allowed_types: Array[String]) -> Node2D:
	if player == null:
		return null
	var best: Node2D = null
	var best_distance := 110.0
	for candidate in _interactables:
		if not is_instance_valid(candidate) or not candidate.visible:
			continue
		if candidate.has_meta("active") and not bool(candidate.get_meta("active")):
			continue
		if not allowed_types.has(str(candidate.get_meta("interact_type", ""))):
			continue
		var distance := player.global_position.distance_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best

func _interact_nearest() -> void:
	var best := _nearest_interactable(["dragon", "elder", "merchant", "blacksmith", "resident", "cave_portal", "amber_portal"])
	if best == null:
		_show_notice("Подойди к NPC и нажми F. Для сбора ресурсов используй E.")
		return
	match str(best.get_meta("interact_type", "")):
		"dragon":
			_talk_to_dragon()
		"elder":
			_talk_to_elder()
			_append_goblin_naming_controls(best)
		"merchant":
			_talk_to_merchant()
			_append_goblin_naming_controls(best)
		"blacksmith":
			_talk_to_blacksmith()
			_append_goblin_naming_controls(best)
		"resident":
			_talk_to_resident(best)
			_append_goblin_naming_controls(best)
		"cave_portal":
			_enter_crystal_cavern()
		"amber_portal":
			_enter_amber_grove()

func _enter_amber_grove() -> void:
	if player == null:
		return
	player.return_position = player.global_position
	player.world_location = "amber_grove"
	player.global_position = Vector2(2048.0, 1780.0)
	if not SaveManager.save_game(player.export_save_data()):
		player.world_location = "forest"
		player.global_position = player.return_position
		_show_notice("Не удалось сохранить переход в Янтарную рощу.")
		return
	SaveManager.load_requested = true
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/amber_grove.tscn")
	if change_error != OK:
		SaveManager.load_requested = false
		player.world_location = "forest"
		player.global_position = player.return_position
		SaveManager.save_game(player.export_save_data())
		push_error("Не удалось открыть Янтарную рощу: %s" % error_string(change_error))
		_show_notice("Не удалось открыть Янтарную рощу.")

func _talk_to_resident(resident: Node2D) -> void:
	var resident_name := str(resident.get_meta("resident_name", "Житель"))
	var profession := str(resident.get_meta("profession", "житель"))
	var role := str(resident.get_meta("resident_role", "resident"))
	_show_modal("%s · %s" % [resident_name.to_upper(), profession.to_upper()])
	match role:
		"gatherer":
			_modal_content.add_child(_make_label("Я собираю древесину и травы для племени. Когда получу имя, смогу освоить более сложную работу и помогать с запасами.", 15))
		"builder":
			_modal_content.add_child(_make_label("Я мечтаю стать мастером-строителем. Если вождь дарует мне имя, я смогу пробудиться как хобгоблин и самостоятельно возводить постройки по чертежам.", 15))
		"courier":
			_modal_content.add_child(_make_label("Я разношу вести между стоянками гоблинов. Когда деревня станет больше, я смогу помогать с торговлей и снабжением.", 15))
		_:
			_modal_content.add_child(_make_label("Я принадлежу к племени гоблинов. Если вождь дарует мне имя, я смогу пробудить скрытую силу и стать хобгоблином.", 15))
	_modal_content.add_child(_make_button("ПОПРОЩАТЬСЯ", _close_modal))

func _enter_crystal_cavern() -> void:
	if player == null:
		return
	player.return_position = player.global_position
	player.world_location = "crystal_cavern"
	player.global_position = Vector2(1536.0, 1380.0)
	if not SaveManager.save_game(player.export_save_data()):
		player.world_location = "forest"
		player.global_position = player.return_position
		_show_notice("Не удалось сохранить переход в пещеру.")
		return
	SaveManager.load_requested = true
	var change_error: Error = get_tree().change_scene_to_file("res://scenes/crystal_cavern.tscn")
	if change_error != OK:
		SaveManager.load_requested = false
		player.world_location = "forest"
		player.global_position = player.return_position
		SaveManager.save_game(player.export_save_data())
		push_error("Не удалось войти в Кристальный грот: %s" % error_string(change_error))
		_show_notice("Не удалось открыть Кристальный грот.")

func _gather_nearest() -> void:
	var best := _nearest_interactable(["tree", "wood", "stone", "arcane_core"])
	if best == null:
		_show_notice("Подойди к дереву, камню или магическому ядру и нажми E.")
		return
	var kind := str(best.get_meta("interact_type", ""))
	match kind:
		"tree":
			_gather_node(best, "tree", "Древесина")
		"wood":
			_gather_node(best, "wood", "Древесина")
		"stone":
			_gather_node(best, "stone", "Камень")
		"arcane_core":
			_gather_node(best, "arcane_core", "Магическое ядро")

func _gather_node(node: Node2D, kind: String, label: String) -> void:
	var amount := int(node.get_meta("amount", 1))
	var material_kind := "wood" if kind == "tree" else kind
	player.collect_material(material_kind, amount)
	node.set_meta("active", false)
	_resource_timers[node.get_instance_id()] = 24.0
	if kind == "tree":
		var tree_body := node.get_node_or_null("TreeBody") as StaticBody2D
		if tree_body != null:
			tree_body.collision_layer = 0
			tree_body.collision_mask = 0
		var fall_tween := create_tween()
		fall_tween.set_parallel(true)
		fall_tween.tween_property(node, "rotation", 0.95, 0.24)
		fall_tween.tween_property(node, "modulate:a", 0.0, 0.24)
		fall_tween.chain().tween_callback(func() -> void:
			if is_instance_valid(node):
				node.visible = false
		)
	else:
		node.visible = false
	_show_notice("Срублено дерево · древесина ×%d" % amount if kind == "tree" else "Получено: %s ×%d" % [label, amount])
	if not SaveManager.save_game(player.export_save_data()):
		_show_notice("Предмет собран, но сохранение не удалось.")

func _start_intro() -> void:
	if player.intro_seen or _overlay.visible:
		return
	_dialogue_title = "ПРОБУЖДЕНИЕ · НОВАЯ ЖИЗНЬ"
	_dialogue_lines = [
		"Последнее, что ты помнишь, — вспышка света и конец прежней жизни. Но сознание не исчезло: ты пробудился в незнакомом мире в теле крошечной синей слизи.",
		"Впереди мерцает древняя печать. Из глубины доносится спокойный, но могущественный голос: «Эй, маленький слизень... Ты меня слышишь?» Подойди к дракону и нажми F, чтобы поговорить. Позже E будет собирать ресурсы."
	]
	_dialogue_reward = "opening"
	_dialogue_index = 0
	_show_dialogue_line()

func _talk_to_inner_dragon() -> void:
	if player == null:
		return
	_show_modal("ВНУТРЕННЕЕ ЯДРО · ПЕЧАТЬ ВЕЛДОРА")
	_modal_content.add_child(_make_label("Внутри ядра тихо. Сущность Велдора находится под древней печатью и пока не может отвечать. Чтобы однажды освободить дракона, тебе предстоит стать сильнее и найти способ разрушить печать.", 15))
	_modal_content.add_child(_make_label("Состояние: СОЗНАНИЕ ЗАПЕЧАТАНО · СВЯЗЬ НЕДОСТУПНА", 12, Color(0.55, 0.83, 1.0)))
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _talk_to_dragon() -> void:
	_dialogue_title = "ВЕЛДОР · ДРЕВНИЙ ДРАКОН"
	if player.story_stage <= 0:
		_dialogue_lines = [
			"...Очнулся? Необычно. Ты — маленькая слизь, но внутри тебя чувствуется чужая душа.",
			"Я — Велдор, древний дракон, запечатанный в этих руинах. Моя сила скована печатью, и я не могу покинуть это место.",
			"В тебе скрыт необычный разум. Я пробужу его — пусть Великий мудрец поможет тебе анализировать врагов и быстрее учиться. А ты помоги мне ослабить печать."
		]
		_dialogue_reward = "dragon_intro"
	elif player.guardian_defeated:
		_dialogue_lines = [
			"Ты победил Стража и принёс древнее ядро. Печать дрогнула, но её корни уходят глубже.",
			"Создай поселение и собери вокруг себя союзников. Сила растёт не только через битвы — она растёт через тех, кого ты защищаешь."
		]
		_dialogue_reward = "dragon_after_boss"
	else:
		_dialogue_lines = [
			"Сначала укрепи тело и создай убежище. В руинах на востоке пробудился древний страж.",
			"Собирай древесину и камень, строй лагерь, а затем отправляйся к руинам. Не спеши: подготовка — тоже часть силы."
		]
		_dialogue_reward = ""
	_dialogue_index = 0
	_show_dialogue_line()

func _show_dialogue_line() -> void:
	_show_modal(_dialogue_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = DRAGON_TEXTURE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(110, 125)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(portrait)
	var text := _make_label(_dialogue_lines[_dialogue_index], 16, Color(0.91,0.95,1.0))
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var next_text := "ДАЛЕЕ" if _dialogue_index < _dialogue_lines.size() - 1 else "ЗАВЕРШИТЬ ДИАЛОГ"
	_modal_content.add_child(_make_button(next_text, _advance_dialogue))

func _advance_dialogue() -> void:
	_dialogue_index += 1
	if _dialogue_index < _dialogue_lines.size():
		_show_dialogue_line()
		return
	if _dialogue_reward == "opening":
		player.intro_seen = true
		_show_notice("Найди запечатанного дракона и поговори с ним · F")
	elif _dialogue_reward == "dragon_intro":
		player.story_stage = 1
		player.unlock_unique_skill("great_sage")
		_show_notice("Получен уникальный навык: ВЕЛИКИЙ МУДРЕЦ")
	elif _dialogue_reward == "dragon_after_boss":
		player.story_stage = 2
		_show_notice("Новая глава открыта: Основание поселения")
	_close_modal()
	SaveManager.save_game(player.export_save_data())

func _talk_to_elder() -> void:
	_show_modal("СТАРЕЙШИНА ГОБЛИНОВ")
	_modal_content.add_child(_make_label("Наш клан слишком долго скрывался в лесу. Здесь мы построим первую стоянку, а затем настоящую деревню монстров. Собирай брёвна и камень, открывай чертежи и помогай племени расти.", 15))
	_modal_content.add_child(_make_label("Гоблины, получившие имя, пробуждаются как хобгоблины и могут брать на себя более сложную работу.", 12, Color(0.82, 0.91, 0.78)))
	_modal_content.add_child(_make_button("ПОНЯТНО", _close_modal, false))

func _talk_to_merchant() -> void:
	_show_modal("ТОРГОВЕЦ ПЛЕМЕНИ")
	_modal_content.add_child(_make_label("Я храню запасы племени и веду обмен с соседними стоянками. Когда гоблины обретут имена и деревня окрепнет, мы откроем настоящий рынок монстров.", 15))
	match player.market_supply_quest:
		0:
			_modal_content.add_child(_make_label("ПОРУЧЕНИЕ: первые поставки\nНужно принести 8 древесины и 5 камня. Я обменяю их на 2 магических ядра и 90 опыта. Это поможет подготовить рынок.", 13, Color(0.82, 0.91, 0.78)))
			_modal_content.add_child(_make_button("ПРИНЯТЬ ПОРУЧЕНИЕ", _accept_market_supply_quest))
		1:
			var ready_to_deliver := player.wood_count >= 8 and player.stone_count >= 5
			_modal_content.add_child(_make_label("ПОРУЧЕНИЕ В РАБОТЕ\nДревесина: %d/8\nКамень: %d/5" % [mini(player.wood_count, 8), mini(player.stone_count, 5)], 13, Color(0.77, 0.90, 0.98)))
			_modal_content.add_child(_make_button("СДАТЬ МАТЕРИАЛЫ", _complete_market_supply_quest, not ready_to_deliver))
		2:
			_modal_content.add_child(_make_label("Спасибо за поставки! Теперь на площади достаточно припасов, чтобы открыть небольшой рынок. Жители уже готовят торговые места.", 14, Color(0.82, 0.91, 0.78)))
	_modal_content.add_child(_make_label("Подсказка: деревья рубятся клавишей E, камни и магические ядра собираются рядом с залежами.", 12, Color(0.65, 0.86, 0.93)))
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _accept_market_supply_quest() -> void:
	player.market_supply_quest = 1
	SaveManager.save_game(player.export_save_data())
	_show_notice("Получено поручение Миры: принеси 8 древесины и 5 камня.")
	_talk_to_merchant()

func _complete_market_supply_quest() -> void:
	if player.market_supply_quest != 1 or player.wood_count < 8 or player.stone_count < 5:
		_show_notice("Пока не хватает материалов для поставки.")
		_talk_to_merchant()
		return
	player.wood_count -= 8
	player.stone_count -= 5
	player.market_supply_quest = 2
	player.collect_material("arcane_core", 2)
	player.gain_xp(90)
	SaveManager.save_game(player.export_save_data())
	_show_notice("Поставка завершена: получено 2 магических ядра и 90 опыта.")
	_talk_to_merchant()

func _talk_to_blacksmith() -> void:
	_show_modal("КУЗНЕЦ ГОБЛИНОВ")
	_modal_content.add_child(_make_label("Я кую инструменты и оружие для нашего племени. Принеси крепкую древесину, камень и магические ядра. Хобгоблины смогут работать с более сложными чертежами и строить быстрее.", 15))
	_modal_content.add_child(_make_label("Кристальные ядра лежат в пещере. Огонь и вода помогают обрабатывать разные материалы.", 12, Color(0.87, 0.77, 0.62)))
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _open_settlement() -> void:
	if player == null:
		return
	var tier := _settlement_tier()
	_show_modal("ДЕРЕВНЯ ГОБЛИНОВ · %s" % tier, "Древесина: %d    Камень: %d    Мана: %.0f" % [player.wood_count, player.stone_count, player.mana])
	_modal_content.add_child(_make_label("Строй жилища, чтобы привлечь гоблинов. Даруй имена за ману, пробуждай хобгоблинов и назначай им профессию. Хобгоблин-плотник сможет самостоятельно возводить следующий дом, если в запасах есть материалы.", 13))
	_add_build_button("Разбить лагерь", "camp", 8, 4, not player.has_camp)
	_add_build_button("Построить жилище гоблинов", "house", 14, 5, player.has_camp and player.house_count < 3 and not player.has_hobgoblin_builder())
	_add_build_button("Открыть мастерскую", "workshop", 22, 10, player.has_camp and player.house_count > 0 and not player.has_workshop)
	_add_build_button("Построить сторожевую башню", "tower", 28, 14, player.has_workshop and not player.has_watchtower)
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _add_build_button(title: String, kind: String, wood_cost: int, stone_cost: int, requirement_met: bool) -> void:
	var available := player.wood_count >= wood_cost and player.stone_count >= stone_cost
	var suffix := " · %d дерева / %d камня" % [wood_cost, stone_cost]
	var callback := Callable(self, "_build_structure").bind(kind, wood_cost, stone_cost)
	_modal_content.add_child(_make_button(title + suffix, callback, not requirement_met or not available))

func _build_structure(kind: String, wood_cost: int, stone_cost: int) -> void:
	if player.wood_count < wood_cost or player.stone_count < stone_cost:
		_show_notice("Недостаточно материалов.")
		return
	player.wood_count -= wood_cost
	player.stone_count -= stone_cost
	match kind:
		"camp":
			player.has_camp = true
		"house":
			player.house_count = mini(3, player.house_count + 1)
		"workshop":
			player.has_workshop = true
		"tower":
			player.has_watchtower = true
	_refresh_village_visuals()
	_show_notice("Постройка завершена: %s" % _building_title(kind))
	SaveManager.save_game(player.export_save_data())
	_open_settlement()

func _building_title(kind: String) -> String:
	match kind:
		"camp":
			return "Стоянка племени"
		"house":
			return "Жилище гоблинов"
		"worksite":
			return "Стройка хобгоблина"
		"workshop":
			return "Мастерская"
		"tower":
			return "Сторожевая башня"
		"town_hall":
			return "Ратуша"
	return kind

func _settlement_tier() -> String:
	if player.has_camp and player.house_count >= 3 and player.has_workshop and player.has_watchtower:
		return "ГОРОД МОНСТРОВ"
	if player.has_camp and player.house_count >= 2 and player.has_workshop:
		return "ДЕРЕВНЯ МОНСТРОВ"
	if player.has_camp:
		return "СТОЯНКА ГОБЛИНОВ"
	return "ДИКИЙ ЛЕС"

func _refresh_village_visuals() -> void:
	for visual in _village_visuals:
		if is_instance_valid(visual):
			visual.queue_free()
	_village_visuals.clear()
	if player == null:
		return
	var base := Vector2(1450, 1150)
	if player.has_camp:
		_add_building_visual("camp", base)
	for i in range(player.house_count):
		_add_building_visual("house", base + Vector2(74.0 * float(i + 1), -22.0 * float(i % 2)))
	if player.has_workshop:
		_add_building_visual("workshop", base + Vector2(310, 18))
	if player.has_watchtower:
		_add_building_visual("tower", base + Vector2(385, -35))
	if player.has_camp and player.house_count >= 3 and player.has_workshop and player.has_watchtower:
		_add_building_visual("town_hall", base + Vector2(480, 55))
	if player.construction_progress > 0 and player.house_count < 3:
		_add_building_visual("worksite", base + Vector2(74.0 * float(player.house_count + 1), -22.0 * float(player.house_count % 2)))
	_sync_residents_to_housing()

func _add_building_visual(kind: String, position_value: Vector2) -> void:
	var building := Node2D.new()
	building.position = position_value
	building.z_index = 2
	if kind == "worksite":
		var foundation := Polygon2D.new()
		foundation.polygon = PackedVector2Array([Vector2(-28, 8), Vector2(-20, -4), Vector2(20, -4), Vector2(28, 8), Vector2(20, 15), Vector2(-20, 15)])
		foundation.color = Color(0.48, 0.38, 0.28)
		building.add_child(foundation)
		for beam_x in [-20.0, 20.0]:
			var upright := Polygon2D.new()
			upright.polygon = PackedVector2Array([Vector2(beam_x - 2, 0), Vector2(beam_x - 2, -42), Vector2(beam_x + 2, -42), Vector2(beam_x + 2, 0)])
			upright.color = Color(0.67, 0.43, 0.24)
			building.add_child(upright)
		var beam := Polygon2D.new()
		beam.polygon = PackedVector2Array([Vector2(-24, -40), Vector2(-20, -45), Vector2(20, -45), Vector2(24, -40)])
		beam.color = Color(0.78, 0.56, 0.32)
		building.add_child(beam)
		var canvas_label := _world_label("СТРОЙКА %d/3" % player.construction_progress, Color(1.0, 0.84, 0.53), 9)
		canvas_label.position = Vector2(-46, -64)
		building.add_child(canvas_label)
	elif kind == "camp":
		var shadow := Polygon2D.new()
		shadow.polygon = PackedVector2Array([Vector2(-25, 8), Vector2(-18, -1), Vector2(18, -1), Vector2(25, 8), Vector2(16, 13), Vector2(-16, 13)])
		shadow.color = Color(0.04, 0.07, 0.08, 0.75)
		building.add_child(shadow)
		var log_a := Polygon2D.new()
		log_a.polygon = PackedVector2Array([Vector2(-18, 7), Vector2(-9, -1), Vector2(14, 7), Vector2(7, 13)])
		log_a.color = Color(0.34, 0.20, 0.13)
		building.add_child(log_a)
		var flame := Polygon2D.new()
		flame.polygon = PackedVector2Array([Vector2(-10, 4), Vector2(-9, -12), Vector2(-2, -24), Vector2(2, -10), Vector2(10, 2), Vector2(4, 9), Vector2(-5, 9)])
		flame.color = Color(1.0, 0.48, 0.12)
		building.add_child(flame)
		var core := Polygon2D.new()
		core.polygon = PackedVector2Array([Vector2(-3, 5), Vector2(-1, -8), Vector2(4, 3)])
		core.color = Color(1.0, 0.88, 0.42)
		building.add_child(core)
	else:
		var building_texture: Texture2D = HOUSE_TEXTURE
		match kind:
			"workshop":
				building_texture = WORKSHOP_TEXTURE
			"tower":
				building_texture = TOWER_TEXTURE
			"town_hall":
				building_texture = TOWN_HALL_TEXTURE
		var sprite := Sprite2D.new()
		sprite.texture = building_texture
		sprite.position = Vector2(0, -36)
		sprite.scale = Vector2(0.82, 0.82) if kind != "town_hall" else Vector2(0.96, 0.96)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		building.add_child(sprite)
	var label := _world_label(_building_title(kind), Color(0.95, 0.93, 0.82), 9)
	label.position = Vector2(-56, -112 if kind != "camp" else -42)
	building.add_child(label)
	add_child(building)
	_village_visuals.append(building)

func _open_evolution() -> void:
	# Use an explicitly typed value: inferred typing from an indexed Array literal
	# can fail in Godot 4.8 because the literal elements are treated as Variant.
	var current_name: String = "Обычная слизь"
	match player.evolution_stage:
		0:
			current_name = "Обычная слизь"
		1:
			current_name = "Кристальная слизь"
		2:
			current_name = "Хищная слизь"
		_:
			current_name = "Неизвестная форма"
	_show_modal("ЭВОЛЮЦИЯ · %s" % current_name, "Форма меняет характеристики, внешний вид и боевые возможности. Эволюция необратима.")
	if player.evolution_stage == 0:
		_modal_content.add_child(_make_label("Следующая форма: Кристальная слизь\nТребуется: уровень 3, 12 геля, 5 камня, 5 древесины.\nБонус: больше здоровья и урона, повышенная защита.", 14))
		_modal_content.add_child(_make_button("ЭВОЛЮЦИОНИРОВАТЬ", _evolve.bind(1), player.level < 3 or player.gel_count < 12 or player.stone_count < 5 or player.wood_count < 5))
	elif player.evolution_stage == 1:
		_modal_content.add_child(_make_label("Следующая форма: Хищная слизь\nТребуется: уровень 8, 30 геля, 12 камня, 2 древних ядра.\nБонус: сильный удар, ускоренная охота и усиленные навыки.", 14))
		_modal_content.add_child(_make_button("ЭВОЛЮЦИОНИРОВАТЬ", _evolve.bind(2), player.level < 8 or player.gel_count < 30 or player.stone_count < 12 or player.arcane_cores < 2))
	else:
		_modal_content.add_child(_make_label("Ты достиг высшей доступной формы этой главы. Следующая эволюция появится в будущей главе.", 14))
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _evolve(next_stage: int) -> void:
	if not player.evolve_to(next_stage):
		_show_notice("Пока не хватает уровня или материалов.")
		return
	_show_notice("Эволюция завершена! Новая форма пробуждена.")
	SaveManager.save_game(player.export_save_data())
	_open_evolution()

func _open_skill_codex() -> void:
	_show_modal("ГРИМУАР НАВЫКОВ", "Иерархия: ОБЫЧНЫЕ → РЕДКИЕ → УНИКАЛЬНЫЕ → УЛЬТИМЕЙТ.")
	_modal_content.add_child(_make_label("ОБЫЧНЫЕ · доступны через очки навыков", 14, Color(0.82,0.88,0.91)))
	_add_codex_skill("strong_slime", "Сильная слизь", "+8 к урону обычной атаки.", true)
	_add_codex_skill("elastic_body", "Упругое тело", "+25 к максимальному здоровью.", true)
	_add_codex_skill("quick_bounce", "Быстрый отскок", "+22 к скорости передвижения.", true)
	_modal_content.add_child(_make_label("РЕДКИЕ · требуют очки навыков", 14, Color(0.55,0.83,1.0)))
	_add_codex_skill("water_mastery", "Водное мастерство", "Усиливает Водный импульс.", true)
	_add_codex_skill("regeneration_core", "Ядро регенерации", "Восстанавливает 2 HP в секунду вне боя и во время боя.", true)
	_modal_content.add_child(_make_label("УНИКАЛЬНЫЕ · сюжетные пробуждения", 14, Color(0.76,0.60,1.0)))
	_modal_content.add_child(_make_label("Великий мудрец: %s\nАнализ и обучение; +15%% опыта." % _skill_state(player.great_sage_unlocked), 13))
	_modal_content.add_child(_make_label("Хищник: %s\n+18%% к обычному урону и дополнительный гель с врагов." % _skill_state(player.predator_unlocked), 13))
	_modal_content.add_child(_make_label("УЛЬТИМЕЙТ · доступен после двух уникальных навыков и второй эволюции", 14, Color(1.0,0.72,0.34)))
	_add_codex_skill("gluttony_core", "Ядро чревоугодия", "Поглощает остаточную энергию поверженных врагов и восстанавливает 4%% максимального HP.", player.evolution_stage >= 2 and player.great_sage_unlocked and player.predator_unlocked and player.skill_points >= 3)
	_modal_content.add_child(_make_button("ЗАКРЫТЬ", _close_modal))

func _skill_state(unlocked: bool) -> String:
	return "ПРОБУЖДЁН" if unlocked else "НЕ ОТКРЫТ"

func _add_codex_skill(skill_id: String, title: String, description: String, requirement_met: bool) -> void:
	var unlocked := player.unlocked_skills.has(skill_id) or (skill_id == "gluttony_core" and player.gluttony_unlocked)
	var cost := 3 if skill_id == "gluttony_core" else 1
	var label := "%s — %s" % [title, "ИЗУЧЕНО" if unlocked else description]
	var button_title := "ИЗУЧЕНО" if unlocked else ("ИЗУЧИТЬ · %d очк." % cost)
	var callback := Callable(self, "_learn_codex_skill").bind(skill_id)
	_modal_content.add_child(_make_label(label, 12, Color(0.89,0.94,0.93)))
	_modal_content.add_child(_make_button(button_title, callback, unlocked or not requirement_met or player.skill_points < cost))

func _learn_codex_skill(skill_id: String) -> void:
	if player.unlock_skill(skill_id):
		_show_notice("Навык изучен: %s" % skill_id)
		SaveManager.save_game(player.export_save_data())
	_open_skill_codex()

func _refresh_village_visuals_from_save() -> void:
	_refresh_village_visuals()
