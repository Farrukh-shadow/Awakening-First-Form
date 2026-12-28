extends CharacterBody2D
class_name ForestSlime

signal defeated(kind: String, at_position: Vector2)

const XP_ORB_SCENE: PackedScene = preload("res://scenes/xp_orb.tscn")
const GEL_SCENE: PackedScene = preload("res://scenes/slime_gel.tscn")
const SPORE_SCRIPT: Script = preload("res://scripts/spore_projectile.gd")

@export var mob_kind: String = "forest_slime"
@export var max_health: int = 45
@export var move_speed: float = 72.0
@export var contact_damage: int = 8
@export var detection_range: float = 235.0
@export var xp_reward: int = 15
@export var gel_reward: int = 1

@onready var sprite: Sprite2D = $Sprite2D

var health: int = 45
var mob_name: String = "Лесная слизь"
var _player: Node2D
var _attack_timer: float = 0.0
var _bob_time: float = 0.0
var _dead: bool = false
var _knockback_velocity: Vector2 = Vector2.ZERO
var _flash_timer: float = 0.0
var _windup_timer: float = 0.0
var _facing_left: bool = false
var _damage_resistance: float = 1.0
var _base_sprite_y: float = -18.0
var _attack_flash: float = 0.0

func configure(kind: String) -> void:
	mob_kind = kind
	match mob_kind:
		"moss_wolf":
			mob_name = "Моховой волк"
			max_health = 72
			move_speed = 118.0
			contact_damage = 14
			detection_range = 330.0
			xp_reward = 28
			gel_reward = 1
		"crystal_slime":
			mob_name = "Кристальная слизь"
			max_health = 82
			move_speed = 88.0
			contact_damage = 12
			detection_range = 290.0
			xp_reward = 42
			gel_reward = 2
		"crystal_beetle":
			mob_name = "Кристальный жук"
			max_health = 168
			move_speed = 50.0
			contact_damage = 21
			detection_range = 285.0
			xp_reward = 70
			gel_reward = 3
			_damage_resistance = 0.74
		"crystal_warden":
			mob_name = "Хранитель кристального ядра"
			max_health = 560
			move_speed = 62.0
			contact_damage = 25
			detection_range = 520.0
			xp_reward = 300
			gel_reward = 8
			_damage_resistance = 0.82
		"spore_shroom":
			mob_name = "Споровик"
			max_health = 58
			move_speed = 54.0
			contact_damage = 7
			detection_range = 390.0
			xp_reward = 32
			gel_reward = 2
		"thorn_beetle":
			mob_name = "Шипастый жук"
			max_health = 125
			move_speed = 42.0
			contact_damage = 19
			detection_range = 260.0
			xp_reward = 45
			gel_reward = 2
			_damage_resistance = 0.68
		"ruin_guardian":
			mob_name = "Страж древних руин"
			max_health = 720
			move_speed = 55.0
			contact_damage = 28
			detection_range = 470.0
			xp_reward = 320
			gel_reward = 10
			_damage_resistance = 0.78
		_:
			mob_kind = "forest_slime"
			mob_name = "Лесная слизь"
			max_health = 45
			move_speed = 72.0
			contact_damage = 8
			detection_range = 235.0
			xp_reward = 15
			gel_reward = 1

func _ready() -> void:
	add_to_group("enemies")
	if mob_kind == "forest_slime":
		configure("forest_slime")
	health = max_health
	_player = get_tree().get_first_node_in_group("player") as Node2D
	match mob_kind:
		"moss_wolf":
			sprite.texture = preload("res://assets/characters/moss_wolf_sheet.svg")
			sprite.scale = Vector2(0.84, 0.84)
			sprite.position.y = -18.0
		"crystal_slime":
			sprite.texture = preload("res://assets/characters/forest_slime_sheet.svg")
			sprite.scale = Vector2(0.88, 0.88)
			sprite.position.y = -18.0
			sprite.modulate = Color(0.48, 0.86, 1.0, 1.0)
		"crystal_beetle":
			sprite.texture = preload("res://assets/characters/thorn_beetle_sheet.svg")
			sprite.scale = Vector2(0.90, 0.90)
			sprite.position.y = -18.0
			sprite.modulate = Color(0.65, 0.83, 1.0, 1.0)
		"crystal_warden":
			sprite.texture = preload("res://assets/characters/ruin_guardian_sheet.svg")
			sprite.scale = Vector2(1.08, 1.08)
			sprite.modulate = Color(0.56, 0.85, 1.0, 1.0)
			sprite.position.y = -38.0
			_base_sprite_y = -38.0
		"spore_shroom":
			sprite.texture = preload("res://assets/characters/spore_shroom_sheet.svg")
			sprite.scale = Vector2(0.95, 0.95)
			sprite.position.y = -18.0
		"thorn_beetle":
			sprite.texture = preload("res://assets/characters/thorn_beetle_sheet.svg")
			sprite.scale = Vector2(0.84, 0.84)
			sprite.position.y = -18.0
		"ruin_guardian":
			sprite.texture = preload("res://assets/characters/ruin_guardian_sheet.svg")
			sprite.scale = Vector2(0.95, 0.95)
			sprite.modulate = Color(0.78, 0.76, 1.0, 1.0)
			sprite.position.y = -38.0
			_base_sprite_y = -38.0
	# All monster sheets contain four hand-drawn animation frames in a row.
	sprite.hframes = 4
	sprite.vframes = 1
	sprite.frame = 0
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, 700.0 * delta)
	if not is_instance_valid(_player):
		velocity = _knockback_velocity
		move_and_slide()
		return

	var offset := _player.global_position - global_position
	var distance := offset.length()
	var direction := offset.normalized() if distance > 0.01 else Vector2.ZERO
	var desired_velocity := Vector2.ZERO

	if distance < detection_range:
		match mob_kind:
			"spore_shroom":
				if distance > 175.0:
					desired_velocity = direction * move_speed
				elif distance < 118.0:
					desired_velocity = -direction * move_speed * 0.85
				if distance <= 300.0 and _attack_timer <= 0.0:
					_shoot_spore(direction)
					_attack_timer = 2.35
			"moss_wolf":
				if distance > 40.0:
					desired_velocity = direction * move_speed
				if distance <= 74.0 and _attack_timer <= 0.0:
					_windup_timer = 0.16
					_attack_timer = 1.35
			"ruin_guardian":
				if distance > 62.0:
					desired_velocity = direction * move_speed
				if distance <= 150.0 and _attack_timer <= 0.0:
					_windup_timer = 0.62
					_attack_timer = 2.5
			"thorn_beetle":
				if distance > 42.0:
					desired_velocity = direction * move_speed
			"_":
				if distance > 36.0:
					desired_velocity = direction * move_speed

	if _windup_timer > 0.0:
		_windup_timer -= delta
		if _windup_timer <= 0.0 and is_instance_valid(_player):
			var target_distance := global_position.distance_to(_player.global_position)
			var hit_range := 170.0 if mob_kind == "ruin_guardian" else 108.0
			if target_distance <= hit_range:
				var leap_direction := (_player.global_position - global_position).normalized()
				_knockback_velocity += leap_direction * (120.0 if mob_kind == "ruin_guardian" else 220.0)
				if _player.has_method("take_damage"):
					_player.take_damage(contact_damage + (8 if mob_kind == "ruin_guardian" else 4))

	velocity = desired_velocity + _knockback_velocity
	move_and_slide()
	if distance <= 38.0 and mob_kind != "spore_shroom" and _attack_timer <= 0.0 and _player.has_method("take_damage"):
		_player.take_damage(contact_damage)
		_attack_timer = 1.15
	if absf(velocity.x) > 1.0:
		_facing_left = velocity.x < 0.0
		sprite.flip_h = _facing_left
	queue_redraw()

func _process(delta: float) -> void:
	_bob_time += delta
	var is_boss := mob_kind == "ruin_guardian" or mob_kind == "crystal_warden"
	var pace := 10.0 if mob_kind == "moss_wolf" else (3.4 if is_boss else 6.0)
	var bounce := sin(_bob_time * pace)
	var base_scale := 1.42 if is_boss else (0.85 if mob_kind == "forest_slime" or mob_kind == "crystal_slime" else 0.88)
	sprite.scale.y = base_scale + absf(bounce) * (0.07 if velocity.length() > 5.0 else 0.028)
	sprite.scale.x = base_scale - absf(bounce) * (0.03 if velocity.length() > 5.0 else 0.012)
	sprite.position.y = _base_sprite_y + sin(_bob_time * pace * 0.65) * (2.8 if velocity.length() > 5.0 else 1.2)
	sprite.rotation = sin(_bob_time * pace * 0.45) * (0.045 if velocity.length() > 5.0 else 0.018)
	if sprite.hframes > 1:
		var frame_rate: float = 7.5 if velocity.length() > 5.0 else 2.4
		sprite.frame = int(_bob_time * frame_rate) % sprite.hframes
	if _flash_timer > 0.0:
		sprite.modulate = Color(1.0, 0.58, 0.52, 1.0)
	elif mob_kind == "ruin_guardian":
		sprite.modulate = Color(0.78, 0.76, 1.0, 1.0)
	elif mob_kind == "crystal_slime":
		sprite.modulate = Color(0.48, 0.86, 1.0, 1.0)
	elif mob_kind == "crystal_beetle":
		sprite.modulate = Color(0.65, 0.83, 1.0, 1.0)
	elif mob_kind == "crystal_warden":
		sprite.modulate = Color(0.56, 0.85, 1.0, 1.0)
	else:
		sprite.modulate = Color.WHITE

func take_damage(amount: int) -> void:
	if _dead:
		return
	var final_damage := maxi(1, roundi(float(amount) * _damage_resistance))
	health = maxi(0, health - final_damage)
	_flash_timer = 0.12
	queue_redraw()
	if health <= 0:
		_die()

func apply_knockback(direction: Vector2, force: float) -> void:
	if _dead:
		return
	_knockback_velocity += direction.normalized() * force

func _shoot_spore(direction: Vector2) -> void:
	var projectile := Node2D.new()
	projectile.set_script(SPORE_SCRIPT)
	projectile.call("configure", direction, 10)
	projectile.global_position = global_position + direction * 24.0 + Vector2(0.0, -10.0)
	get_parent().add_child(projectile)

func _die() -> void:
	if _dead:
		return
	_dead = true
	defeated.emit(mob_kind, global_position)
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("on_enemy_defeated"):
		player.on_enemy_defeated()
	if mob_kind == "ruin_guardian" and player != null:
		player.guardian_defeated = true
		player.collect_material("arcane_core", 2)
		player.unlock_unique_skill("predator")
		player.skill_points += 2
		player._emit_progression()
		SaveManager.save_game(player.export_save_data())
	elif mob_kind == "crystal_warden" and player != null:
		player.collect_material("arcane_core", 5)
		player.skill_points += 1
		player._emit_progression()
		SaveManager.save_game(player.export_save_data())
	var drop_position := position
	var orb := XP_ORB_SCENE.instantiate() as Area2D
	orb.position = drop_position + Vector2(-9, -4)
	orb.set("xp_value", xp_reward)
	get_parent().add_child(orb)
	var gel := GEL_SCENE.instantiate() as Area2D
	gel.position = drop_position + Vector2(12, -4)
	gel.set("amount", gel_reward)
	get_parent().add_child(gel)
	queue_free()

func _draw() -> void:
	if _dead:
		return
	var is_boss := mob_kind == "ruin_guardian" or mob_kind == "crystal_warden"
	var bar_width := 86.0 if is_boss else (42.0 if mob_kind == "thorn_beetle" or mob_kind == "crystal_beetle" else 34.0)
	var bar_y := -92.0 if is_boss else (-66.0 if mob_kind != "forest_slime" and mob_kind != "crystal_slime" else -38.0)
	draw_rect(Rect2(-bar_width * 0.5, bar_y, bar_width, 5.0), Color(0.08, 0.10, 0.09, 0.9), true)
	draw_rect(Rect2(-bar_width * 0.5 + 1.0, bar_y + 1.0, (bar_width - 2.0) * (float(health) / float(max_health)), 3.0), Color(0.40, 0.83, 0.43), true)
	if mob_kind == "thorn_beetle" or mob_kind == "ruin_guardian" or mob_kind == "crystal_beetle" or mob_kind == "crystal_warden":
		draw_circle(Vector2(0, bar_y - 5.0), 3.0 if is_boss else 2.0, Color(0.92, 0.80, 0.48))
	if mob_kind == "ruin_guardian" or mob_kind == "crystal_warden":
		var title := "СТРАЖ ДРЕВНИХ РУИН" if mob_kind == "ruin_guardian" else "ХРАНИТЕЛЬ КРИСТАЛЬНОГО ЯДРА"
		draw_string(ThemeDB.fallback_font, Vector2(-82, bar_y - 10), title, HORIZONTAL_ALIGNMENT_CENTER, 164, 10, Color(0.78, 0.91, 1.0))
