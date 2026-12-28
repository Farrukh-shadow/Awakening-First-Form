extends Node2D

var direction: Vector2 = Vector2.RIGHT
var damage: int = 30
var speed: float = 390.0
var lifetime: float = 1.5
var _time: float = 0.0
var _hit: bool = false

func configure(aim_direction: Vector2, hit_damage: int) -> void:
	direction = aim_direction.normalized()
	damage = hit_damage
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	_time += delta
	global_position += direction * speed * delta
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_damage"):
			continue
		if global_position.distance_to(enemy.global_position + Vector2(0, -12)) <= 24.0:
			enemy.take_damage(damage)
			if enemy.has_method("apply_knockback"):
				enemy.apply_knockback(direction, 130.0)
			_hit = true
			queue_free()
			return
	if _time >= lifetime or _hit:
		queue_free()
	queue_redraw()

func _draw() -> void:
	for i in range(3):
		var offset := Vector2(-float(i) * 8.0, 0.0)
		draw_circle(offset, 7.0 - float(i) * 1.2, Color(0.36, 0.89, 1.0, 0.88 - float(i) * 0.18))
	draw_circle(Vector2(2, 0), 3.0, Color(0.94, 1.0, 1.0))
