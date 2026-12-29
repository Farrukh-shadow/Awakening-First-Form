extends Node2D

var direction: Vector2 = Vector2.LEFT
var damage: int = 10
var speed: float = 175.0
var _life: float = 0.0
var _time: float = 0.0

func configure(aim_direction: Vector2, hit_damage: int) -> void:
	direction = aim_direction.normalized()
	damage = hit_damage
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	_time += delta
	_life += delta
	global_position += direction * speed * delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and global_position.distance_to(player.global_position + Vector2(0, -10)) < 22.0:
		if player.has_method("take_damage"):
			player.take_damage(damage)
		if player.has_method("apply_slow"):
			player.apply_slow(0.8)
		queue_free()
	elif _life >= 3.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color(0.63, 0.92, 0.39, 0.9))
	draw_circle(Vector2(1.0, -1.0), 4.0, Color(0.89, 1.0, 0.63))
	draw_circle(Vector2(-4.0, 2.0), 2.0, Color(0.30, 0.62, 0.34))
