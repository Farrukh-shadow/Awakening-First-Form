extends CharacterBody2D
class_name SlimePlayer

signal stats_changed(level: int, current_xp: int, xp_to_next: int, health: int, max_health: int)
signal progression_changed(gel_count: int, skill_points: int, unlocked_skills: Array)
signal stamina_changed(current_stamina: float, max_stamina: float, sprinting: bool)
signal skill_cooldown_changed(slot: int, remaining: float, total: float)
signal shield_state_changed(active: bool)
signal died
signal attacked(origin: Vector2, direction: Vector2)
signal mana_changed(current_mana: float, maximum_mana: float)
signal element_changed(element_name: String)

const WATER_BOLT_SCRIPT: Script = preload("res://scripts/water_bolt.gd")
const BURST_EFFECT_SCRIPT: Script = preload("res://scripts/ability_effect.gd")
const PREDATOR_VORTEX_SCRIPT: Script = preload("res://scripts/predator_vortex.gd")
const ELEMENTAL_BOLT_SCRIPT: Script = preload("res://scripts/elemental_bolt.gd")

@export var move_speed: float = 175.0
@export var sprint_multiplier: float = 1.65
@export var max_health: int = 100
@export var attack_damage: int = 20
@export var attack_range: float = 66.0
@export var attack_cooldown: float = 0.42

@onready var sprite: Sprite2D = $Sprite2D

var health: int = 100
var mana: float = 100.0
var max_mana: float = 100.0
var mana_regen_rate: float = 4.0
var known_elements: Array[String] = ["water"]
var current_element: String = "water"
var monster_roster: Dictionary = {}
var construction_progress: int = 0
var player_name: String = "Путник"
var dragon_absorbed: bool = false
var world_location: String = "forest"
var return_position: Vector2 = Vector2(2600.0, 950.0)
var world_time_seconds: float = 80.0
var market_supply_quest: int = 0
var level: int = 1
var current_xp: int = 0
var xp_to_next: int = 30
var last_direction: Vector2 = Vector2(1.0, 0.0)
var gel_count: int = 0
var wood_count: int = 0
var stone_count: int = 0
var arcane_cores: int = 0
var ember_cores: int = 0
var skill_points: int = 0
var unlocked_skills: Array[String] = []
var evolution_stage: int = 0
var story_stage: int = 0
var intro_seen: bool = false
var great_sage_unlocked: bool = false
var predator_unlocked: bool = false
var gluttony_unlocked: bool = false
var guardian_defeated: bool = false
var has_camp: bool = false
var house_count: int = 0
var has_workshop: bool = false
var has_watchtower: bool = false
var water_mastery: bool = false
var regeneration_core: bool = false
var _regen_timer: float = 0.0
var stamina: float = 100.0
var max_stamina: float = 100.0
var shield_active: bool = false

var _attack_timer: float = 0.0
var _attack_animation_timer: float = 0.0
var _is_alive: bool = true
var _is_moving: bool = false
var _is_sprinting: bool = false
var _anim_time: float = 0.0
var _shield_timer: float = 0.0
var _skill_cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _mana_emit_timer: float = 0.0
var _slow_timer: float = 0.0

const MOUSE_AIM_DEADZONE: float = 8.0
const ATTACK_CONE_DOT: float = 0.57
const SPRINT_STAMINA_DRAIN: float = 34.0
const STAMINA_REGEN: float = 24.0
const SKILL_COOLDOWNS: Array[float] = [3.0, 7.0, 12.0, 16.0]
const SKILL_MANA_COSTS: Array[float] = [8.0, 18.0, 22.0, 30.0]
const SHIELD_DURATION: float = 4.5

func _ready() -> void:
	add_to_group("player")
	_ensure_input_actions()
	health = max_health
	_apply_form_appearance()
	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.limit_left = -32
		camera.limit_top = 0
		camera.limit_right = 3072
		camera.limit_bottom = 1800
	_emit_stats()
	_emit_progression()
	stamina_changed.emit(stamina, max_stamina, false)
	for slot in range(SKILL_COOLDOWNS.size()):
		skill_cooldown_changed.emit(slot, 0.0, SKILL_COOLDOWNS[slot])
	mana_changed.emit(mana, max_mana)

func _ensure_input_actions() -> void:
	_add_physical_key("move_up", KEY_W)
	_add_physical_key("move_down", KEY_S)
	_add_physical_key("move_left", KEY_A)
	_add_physical_key("move_right", KEY_D)
	_add_physical_key("sprint", KEY_SHIFT)
	_add_mouse_button("attack", MOUSE_BUTTON_LEFT)

func _add_mouse_button(action_name: StringName, button_index: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventMouseButton and existing_event.button_index == button_index:
			return
	var mouse_event := InputEventMouseButton.new()
	mouse_event.button_index = button_index
	InputMap.action_add_event(action_name, mouse_event)

func _add_physical_key(action_name: StringName, key_code: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.2)
	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventKey and existing_event.physical_keycode == key_code:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key_code
	InputMap.action_add_event(action_name, key_event)

func _physics_process(delta: float) -> void:
	if not _is_alive:
		velocity = Vector2.ZERO
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
	mana = minf(max_mana, mana + mana_regen_rate * delta)
	_mana_emit_timer += delta
	if _mana_emit_timer >= 0.25:
		_mana_emit_timer = 0.0
		mana_changed.emit(mana, max_mana)
	for slot in range(_skill_cooldowns.size()):
		if _skill_cooldowns[slot] > 0.0:
			_skill_cooldowns[slot] = maxf(0.0, _skill_cooldowns[slot] - delta)
			skill_cooldown_changed.emit(slot, _skill_cooldowns[slot], SKILL_COOLDOWNS[slot])
	if shield_active:
		_shield_timer -= delta
		if _shield_timer <= 0.0:
			shield_active = false
			shield_state_changed.emit(false)
			_apply_form_appearance()
	if regeneration_core and health > 0 and health < max_health:
		_regen_timer += delta
		if _regen_timer >= 1.0:
			_regen_timer = 0.0
			heal(2)

	var input_vector := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vector.length_squared() < 0.001:
		var horizontal := 0.0
		var vertical := 0.0
		if Input.is_physical_key_pressed(KEY_A): horizontal -= 1.0
		if Input.is_physical_key_pressed(KEY_D): horizontal += 1.0
		if Input.is_physical_key_pressed(KEY_W): vertical -= 1.0
		if Input.is_physical_key_pressed(KEY_S): vertical += 1.0
		input_vector = Vector2(horizontal, vertical).limit_length(1.0)

	_is_moving = input_vector.length_squared() > 0.001
	var sprint_requested := (Input.is_action_pressed("sprint") or Input.is_physical_key_pressed(KEY_SHIFT)) and _is_moving
	if _is_sprinting:
		_is_sprinting = sprint_requested and stamina > 0.0
	else:
		_is_sprinting = sprint_requested and stamina >= 6.0
	if _is_sprinting:
		stamina = maxf(0.0, stamina - SPRINT_STAMINA_DRAIN * delta)
	else:
		stamina = minf(max_stamina, stamina + STAMINA_REGEN * delta)
	stamina_changed.emit(stamina, max_stamina, _is_sprinting)

	var screen_direction := Vector2(
		input_vector.x - input_vector.y,
		(input_vector.x + input_vector.y) * 0.55
	)
	if screen_direction.length_squared() > 0.001:
		screen_direction = screen_direction.normalized()
		var actual_speed := move_speed * (sprint_multiplier if _is_sprinting else 1.0)
		if _slow_timer > 0.0:
			actual_speed *= 0.62
		velocity = screen_direction * actual_speed
	else:
		velocity = Vector2.ZERO
	move_and_slide()

	var mouse_offset := get_global_mouse_position() - global_position
	if mouse_offset.length() >= MOUSE_AIM_DEADZONE:
		last_direction = mouse_offset.normalized()

func _unhandled_input(event: InputEvent) -> void:
	if not _is_alive:
		return
	var key_event := event as InputEventKey
	if key_event != null and key_event.pressed and not key_event.echo:
		var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
		match key:
			KEY_1:
				_cast_active_skill(0)
				_mark_player_input_handled()
			KEY_2:
				_cast_active_skill(1)
				_mark_player_input_handled()
			KEY_3:
				_cast_active_skill(2)
				_mark_player_input_handled()
			KEY_4:
				_cast_active_skill(3)
				_mark_player_input_handled()
			KEY_C:
				cycle_element()
				_mark_player_input_handled()
		return

	if _attack_timer > 0.0:
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event != null and mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
		var mouse_offset := get_global_mouse_position() - global_position
		if mouse_offset.length() >= MOUSE_AIM_DEADZONE:
			last_direction = mouse_offset.normalized()
		_perform_attack()
		_mark_player_input_handled()

func _mark_player_input_handled() -> void:
	var input_viewport := get_viewport()
	if is_instance_valid(input_viewport):
		input_viewport.set_input_as_handled()

func _process(delta: float) -> void:
	_anim_time += delta
	if _attack_animation_timer > 0.0:
		_attack_animation_timer = maxf(0.0, _attack_animation_timer - delta)
		var attack_progress := 1.0 - (_attack_animation_timer / 0.28)
		sprite.frame = 8 + mini(3, int(attack_progress * 4.0))
	elif _is_moving:
		var frame_rate := 14.0 if _is_sprinting else 9.0
		sprite.frame = 4 + (int(_anim_time * frame_rate) % 4)
	else:
		sprite.frame = int(_anim_time * 2.2) % 4
	if absf(last_direction.x) > 0.05:
		sprite.flip_h = last_direction.x < 0.0

func _perform_attack() -> void:
	_attack_timer = attack_cooldown
	_attack_animation_timer = 0.28
	attacked.emit(global_position, last_direction)
	AudioManager.play_attack()
	var damage := attack_damage
	if predator_unlocked:
		damage = roundi(float(damage) * 1.18)
	if evolution_stage >= 1:
		damage = roundi(float(damage) * 1.18)
	if evolution_stage >= 2:
		damage = roundi(float(damage) * 1.30)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var offset: Vector2 = enemy.global_position - global_position
		var distance := offset.length()
		if distance > 1.0 and distance <= attack_range:
			var direction_to_enemy := offset / distance
			if direction_to_enemy.dot(last_direction) >= ATTACK_CONE_DOT:
				enemy.take_damage(damage)

func use_active_skill(slot: int) -> void:
	if not _is_alive:
		return
	_cast_active_skill(slot)

func _cast_active_skill(slot: int) -> void:
	if slot < 0 or slot >= _skill_cooldowns.size() or _skill_cooldowns[slot] > 0.0:
		return
	if slot == 3 and not predator_unlocked:
		return
	if not spend_mana(SKILL_MANA_COSTS[slot]):
		return
	var mouse_offset := get_global_mouse_position() - global_position
	if mouse_offset.length() >= MOUSE_AIM_DEADZONE:
		last_direction = mouse_offset.normalized()
	match slot:
		0:
			_cast_elemental_bolt()
		1:
			_cast_slime_burst()
		2:
			_cast_bubble_shield()
		3:
			_cast_predator()
	_skill_cooldowns[slot] = SKILL_COOLDOWNS[slot]
	skill_cooldown_changed.emit(slot, _skill_cooldowns[slot], SKILL_COOLDOWNS[slot])
	AudioManager.play_attack()

func _cast_elemental_bolt() -> void:
	var bolt := Node2D.new()
	bolt.set_script(ELEMENTAL_BOLT_SCRIPT)
	var bolt_damage := float(attack_damage) * (2.0 if water_mastery and current_element == "water" else 1.5)
	if evolution_stage >= 1:
		bolt_damage *= 1.2
	bolt.call("configure", current_element, last_direction, maxi(18, roundi(bolt_damage)))
	bolt.global_position = global_position + last_direction * 24.0
	get_parent().add_child(bolt)

func _cast_predator() -> void:
	var effect := Node2D.new()
	effect.set_script(PREDATOR_VORTEX_SCRIPT)
	effect.global_position = global_position
	get_parent().add_child(effect)
	var consumed_count := 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_elemental_damage"):
			continue
		var offset: Vector2 = enemy.global_position - global_position
		var distance := offset.length()
		if distance <= 188.0:
			if enemy.has_method("apply_knockback") and distance > 0.01:
				enemy.apply_knockback(-offset.normalized(), 390.0)
			enemy.take_elemental_damage(maxi(24, roundi(float(attack_damage) * 2.15)), "dark")
			if int(enemy.get("health")) <= 0:
				consumed_count += 1
	if consumed_count > 0:
		mana = minf(max_mana, mana + float(consumed_count) * 6.0)
		mana_changed.emit(mana, max_mana)

func spend_mana(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if mana + 0.001 < amount:
		return false
	mana = maxf(0.0, mana - amount)
	mana_changed.emit(mana, max_mana)
	return true

func cycle_element() -> void:
	if known_elements.is_empty():
		known_elements = ["water"]
	var current_index: int = known_elements.find(current_element)
	current_element = known_elements[(current_index + 1) % known_elements.size()]
	element_changed.emit(current_element)

func unlock_element(element_name: String) -> bool:
	var available_elements: Array[String] = ["water", "fire", "earth", "wind", "light", "dark"]
	if not available_elements.has(element_name) or known_elements.has(element_name):
		return false
	known_elements.append(element_name)
	current_element = element_name
	element_changed.emit(current_element)
	return true

func apply_slow(duration: float) -> void:
	_slow_timer = maxf(_slow_timer, duration)

func awaken_goblin(resident_id: String, chosen_name: String, profession: String) -> bool:
	var clean_name := chosen_name.strip_edges()
	if resident_id.is_empty() or clean_name.length() < 2 or clean_name.length() > 16:
		return false
	if monster_roster.has(resident_id) or not spend_mana(30.0):
		return false
	monster_roster[resident_id] = {
		"name": clean_name,
		"form": "hobgoblin",
		"profession": profession
	}
	_emit_progression()
	return true

func has_hobgoblin_builder() -> bool:
	for resident_data in monster_roster.values():
		if resident_data is Dictionary and str(resident_data.get("form", "")) == "hobgoblin":
			if str(resident_data.get("profession", "")) in ["плотник", "строитель"]:
				return true
	return false


func _cast_slime_burst() -> void:
	var effect := Node2D.new()
	effect.set_script(BURST_EFFECT_SCRIPT)
	effect.set("effect_kind", "burst")
	effect.global_position = global_position
	get_parent().add_child(effect)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		var offset: Vector2 = enemy.global_position - global_position
		if offset.length() <= 116.0:
			enemy.take_damage(maxi(12, roundi(float(attack_damage) * 1.15)))
			if enemy.has_method("apply_knockback") and offset.length_squared() > 0.01:
				enemy.apply_knockback(offset.normalized(), 260.0)

func _cast_bubble_shield() -> void:
	shield_active = true
	_shield_timer = SHIELD_DURATION
	sprite.modulate = Color(0.62, 0.91, 1.0, 1.0)
	shield_state_changed.emit(true)
	var effect := Node2D.new()
	effect.set_script(BURST_EFFECT_SCRIPT)
	effect.set("effect_kind", "shield")
	effect.position = Vector2(0.0, -8.0)
	add_child(effect)

func get_skill_cooldown(slot: int) -> float:
	if slot < 0 or slot >= _skill_cooldowns.size():
		return 0.0
	return _skill_cooldowns[slot]

func gain_xp(amount: int) -> void:
	if not _is_alive:
		return
	var adjusted_amount := amount
	if great_sage_unlocked:
		adjusted_amount = roundi(float(amount) * 1.15)
	current_xp += adjusted_amount
	var gained_level := false
	while current_xp >= xp_to_next:
		current_xp -= xp_to_next
		level += 1
		skill_points += 1
		xp_to_next = roundi(float(xp_to_next) * 1.35)
		max_health += 12
		health = max_health
		attack_damage += 4
		gained_level = true
	_emit_stats()
	_emit_progression()
	if gained_level:
		AudioManager.play_level_up()

func collect_gel(amount: int = 1) -> void:
	if not _is_alive:
		return
	var collected := maxi(1, amount)
	if predator_unlocked:
		collected += 1
	gel_count += collected
	_emit_progression()

func collect_material(kind: String, amount: int) -> void:
	if amount <= 0:
		return
	match kind:
		"wood":
			wood_count += amount
		"stone":
			stone_count += amount
		"arcane_core":
			arcane_cores += amount
		"ember_core":
			ember_cores += amount
	_emit_progression()

func unlock_unique_skill(skill_id: String) -> void:
	match skill_id:
		"great_sage":
			great_sage_unlocked = true
		"predator":
			predator_unlocked = true
	_emit_progression()

func evolve_to(next_stage: int) -> bool:
	if next_stage != evolution_stage + 1 or next_stage > 2:
		return false
	if next_stage == 1:
		if level < 3 or gel_count < 12 or stone_count < 5 or wood_count < 5:
			return false
		gel_count -= 12
		stone_count -= 5
		wood_count -= 5
	elif next_stage == 2:
		if level < 8 or gel_count < 30 or stone_count < 12 or arcane_cores < 2:
			return false
		gel_count -= 30
		stone_count -= 12
		arcane_cores -= 2
	evolution_stage = next_stage
	max_health += 30 if next_stage == 1 else 65
	health = max_health
	attack_damage += 8 if next_stage == 1 else 18
	move_speed += 8.0 if next_stage == 1 else 12.0
	_apply_form_appearance()
	_emit_stats()
	_emit_progression()
	return true

func _apply_form_appearance() -> void:
	if not is_instance_valid(sprite):
		return
	var size_scale := 0.78 + float(evolution_stage) * 0.035
	sprite.scale = Vector2.ONE * size_scale
	if shield_active:
		sprite.modulate = Color(0.62, 0.91, 1.0, 1.0)
	elif evolution_stage == 1:
		sprite.modulate = Color(0.82, 0.96, 1.0, 1.0)
	elif evolution_stage >= 2:
		sprite.modulate = Color(0.86, 0.78, 1.0, 1.0)
	else:
		sprite.modulate = Color.WHITE

func heal(amount: int) -> void:
	if amount <= 0 or health <= 0:
		return
	health = mini(max_health, health + amount)
	_emit_stats()

func on_enemy_defeated() -> void:
	if gluttony_unlocked:
		heal(maxi(2, roundi(float(max_health) * 0.04)))

func unlock_skill(skill_id: String) -> bool:
	if skill_points <= 0 or unlocked_skills.has(skill_id):
		return false
	match skill_id:
		"strong_slime":
			attack_damage += 8
		"elastic_body":
			max_health += 25
			health = mini(max_health, health + 25)
		"quick_bounce":
			move_speed += 22.0
		"water_mastery":
			water_mastery = true
		"regeneration_core":
			regeneration_core = true
		"gluttony_core":
			if evolution_stage < 2 or not great_sage_unlocked or not predator_unlocked or skill_points < 3:
				return false
			gluttony_unlocked = true
			skill_points -= 2
		"fire_affinity":
			if not unlock_element("fire"): return false
		"earth_affinity":
			if not unlock_element("earth"): return false
		"wind_affinity":
			if not unlock_element("wind"): return false
		"light_affinity":
			if not unlock_element("light"): return false
		"dark_affinity":
			if not unlock_element("dark"): return false
		_:
			return false
	skill_points -= 1
	unlocked_skills.append(skill_id)
	_emit_stats()
	_emit_progression()
	return true

func _emit_stats() -> void:
	stats_changed.emit(level, current_xp, xp_to_next, health, max_health)

func _emit_progression() -> void:
	progression_changed.emit(gel_count, skill_points, unlocked_skills.duplicate())

func take_damage(amount: int) -> void:
	if not _is_alive:
		return
	var actual_damage := amount
	if shield_active:
		actual_damage = maxi(1, roundi(float(amount) * 0.35))
	if evolution_stage >= 1:
		actual_damage = maxi(1, roundi(float(actual_damage) * 0.90))
	if evolution_stage >= 2:
		actual_damage = maxi(1, roundi(float(actual_damage) * 0.85))
	health = maxi(0, health - actual_damage)
	_emit_stats()
	if health <= 0:
		_is_alive = false
		died.emit()

func export_save_data() -> Dictionary:
	return {
		"player_position": [global_position.x, global_position.y],
		"health": health,
		"max_health": max_health,
		"level": level,
		"current_xp": current_xp,
		"xp_to_next": xp_to_next,
		"attack_damage": attack_damage,
		"move_speed": move_speed,
		"gel_count": gel_count,
		"mana": mana,
		"max_mana": max_mana,
		"known_elements": known_elements.duplicate(),
		"current_element": current_element,
		"monster_roster": monster_roster.duplicate(true),
		"construction_progress": construction_progress,
		"skill_points": skill_points,
		"unlocked_skills": unlocked_skills.duplicate(),
		"wood_count": wood_count,
		"stone_count": stone_count,
		"arcane_cores": arcane_cores,
		"ember_cores": ember_cores,
		"evolution_stage": evolution_stage,
		"story_stage": story_stage,
		"intro_seen": intro_seen,
		"player_name": player_name,
		"dragon_absorbed": dragon_absorbed,
		"world_location": world_location,
		"return_position": [return_position.x, return_position.y],
		"world_time_seconds": world_time_seconds,
		"market_supply_quest": market_supply_quest,
		"great_sage_unlocked": great_sage_unlocked,
		"predator_unlocked": predator_unlocked,
		"gluttony_unlocked": gluttony_unlocked,
		"guardian_defeated": guardian_defeated,
		"has_camp": has_camp,
		"house_count": house_count,
		"has_workshop": has_workshop,
		"has_watchtower": has_watchtower,
		"water_mastery": water_mastery,
		"regeneration_core": regeneration_core
	}

func import_save_data(data: Dictionary) -> void:
	world_location = str(data.get("world_location", "forest"))
	if world_location not in ["forest", "crystal_cavern", "amber_grove"]:
		world_location = "forest"
	var current_world_size := Vector2(3072.0, 1800.0)
	if world_location == "amber_grove":
		current_world_size = Vector2(4096.0, 2304.0)
	if world_location == "crystal_cavern":
		current_world_size = Vector2(3072.0, 1800.0)

	var saved_position: Variant = data.get("player_position", [])
	if saved_position is Array and saved_position.size() >= 2:
		var restored_position := Vector2(float(saved_position[0]), float(saved_position[1]))
		# v0.3.0 used a 1536x900 map. Preserve progress while mapping old coordinates
		# into the expanded 3072x1800 world.
		if int(data.get("save_version", 1)) < 3:
			restored_position *= 2.0
		global_position = Vector2(
			clampf(restored_position.x, 100.0, current_world_size.x - 100.0),
			clampf(restored_position.y, 100.0, current_world_size.y - 100.0)
		)
	var saved_return_position: Variant = data.get("return_position", [])
	if saved_return_position is Array and saved_return_position.size() >= 2:
		return_position = Vector2(float(saved_return_position[0]), float(saved_return_position[1]))
	max_health = maxi(1, int(data.get("max_health", max_health)))
	health = clampi(int(data.get("health", max_health)), 0, max_health)
	level = maxi(1, int(data.get("level", level)))
	current_xp = maxi(0, int(data.get("current_xp", current_xp)))
	xp_to_next = maxi(1, int(data.get("xp_to_next", xp_to_next)))
	attack_damage = maxi(1, int(data.get("attack_damage", attack_damage)))
	move_speed = maxf(1.0, float(data.get("move_speed", move_speed)))
	gel_count = maxi(0, int(data.get("gel_count", 0)))
	max_mana = maxf(40.0, float(data.get("max_mana", 100.0)))
	mana = clampf(float(data.get("mana", max_mana)), 0.0, max_mana)
	known_elements.clear()
	var saved_elements: Variant = data.get("known_elements", ["water"])
	if saved_elements is Array:
		for element in saved_elements:
			if str(element) in ["water", "fire", "earth", "wind", "light", "dark"] and not known_elements.has(str(element)):
				known_elements.append(str(element))
	if known_elements.is_empty():
		known_elements.append("water")
	current_element = str(data.get("current_element", "water"))
	if not known_elements.has(current_element):
		current_element = known_elements[0]
	var saved_roster: Variant = data.get("monster_roster", {})
	monster_roster = saved_roster.duplicate(true) if saved_roster is Dictionary else {}
	construction_progress = clampi(int(data.get("construction_progress", 0)), 0, 3)
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	unlocked_skills.clear()
	var saved_skills: Variant = data.get("unlocked_skills", [])
	if saved_skills is Array:
		for skill in saved_skills:
			unlocked_skills.append(str(skill))
	wood_count = maxi(0, int(data.get("wood_count", 0)))
	stone_count = maxi(0, int(data.get("stone_count", 0)))
	arcane_cores = maxi(0, int(data.get("arcane_cores", 0)))
	ember_cores = maxi(0, int(data.get("ember_cores", 0)))
	evolution_stage = clampi(int(data.get("evolution_stage", 0)), 0, 2)
	story_stage = maxi(0, int(data.get("story_stage", 0)))
	intro_seen = bool(data.get("intro_seen", false))
	player_name = str(data.get("player_name", player_name)).strip_edges()
	if player_name.is_empty():
		player_name = "Путник"
	dragon_absorbed = bool(data.get("dragon_absorbed", story_stage >= 1))
	world_time_seconds = fposmod(maxf(0.0, float(data.get("world_time_seconds", 80.0))), 240.0)
	market_supply_quest = clampi(int(data.get("market_supply_quest", 0)), 0, 2)
	great_sage_unlocked = bool(data.get("great_sage_unlocked", false))
	predator_unlocked = bool(data.get("predator_unlocked", true))
	if int(data.get("save_version", 1)) < 8:
		predator_unlocked = true
	gluttony_unlocked = bool(data.get("gluttony_unlocked", false))
	guardian_defeated = bool(data.get("guardian_defeated", false))
	has_camp = bool(data.get("has_camp", false))
	house_count = clampi(int(data.get("house_count", 0)), 0, 3)
	has_workshop = bool(data.get("has_workshop", false))
	has_watchtower = bool(data.get("has_watchtower", false))
	water_mastery = bool(data.get("water_mastery", false))
	regeneration_core = bool(data.get("regeneration_core", false))
	_is_alive = health > 0
	stamina = max_stamina
	_slow_timer = 0.0
	_apply_form_appearance()
	_emit_stats()
	_emit_progression()
	stamina_changed.emit(stamina, max_stamina, false)
	mana_changed.emit(mana, max_mana)
	element_changed.emit(current_element)
	for slot in range(_skill_cooldowns.size()):
		_skill_cooldowns[slot] = 0.0
		skill_cooldown_changed.emit(slot, 0.0, SKILL_COOLDOWNS[slot])
