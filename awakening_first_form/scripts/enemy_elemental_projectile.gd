extends Node2D

var direction: Vector2 = Vector2.LEFT
var damage: int = 12
var element_type: String = "fire"
var speed: float = 190.0
var _life: float = 0.0
var _rotation_time: float = 0.0

func configure(aim_direction: Vector2, hit_damage: int, element_name: String) -> void:
	direction = aim_direction.normalized()
	damage = maxi(1, hit_damage)
	element_type = element_name
	rotation = direction.angle()

func _physics_process(delta: float) -> void:
	_life += delta
	_rotation_time += delta
	global_position += direction * speed * delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and global_position.distance_to(player.global_position + Vector2(0, -10)) < 22.0:
		if player.has_method("take_damage"):
			player.take_damage(damage)
		if element_type == "ice" and player.has_method("apply_slow"):
			player.apply_slow(1.25)
		elif element_type == "fire" and player.has_method("apply_slow"):
			player.apply_slow(0.35)
		queue_free()
	elif _life >= 3.0:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var color := _element_color(element_type)
	var perpendicular := Vector2(-direction.y, direction.x)
	draw_line(-direction * 17.0, Vector2.ZERO, Color(color.r, color.g, color.b, 0.35), 7.0, true)
	draw_colored_polygon(PackedVector2Array([
		direction * 11.0,
		perpendicular * 7.0,
		-direction * 9.0,
		-perpendicular * 7.0
	]), color)
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.97, 0.86, 0.95))

func _element_color(element: String) -> Color:
	match element:
		"fire":
			return Color(1.0, 0.39, 0.12)
		"ice", "crystal":
			return Color(0.48, 0.86, 1.0)
		"lightning":
			return Color(0.98, 0.91, 0.30)
		"dark":
			return Color(0.70, 0.27, 0.91)
		"earth":
			return Color(0.65, 0.77, 0.34)
		"light":
			return Color(1.0, 0.87, 0.47)
		_:
			return Color(0.32, 0.73, 1.0)
