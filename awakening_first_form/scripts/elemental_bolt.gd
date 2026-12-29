extends Node2D

var element_type: String = "water"
var direction: Vector2 = Vector2.RIGHT
var damage: int = 24
var speed: float = 440.0
var lifetime: float = 2.4
var _rotation_time: float = 0.0

func configure(element_name: String, travel_direction: Vector2, damage_value: int) -> void:
	element_type = element_name
	direction = travel_direction.normalized()
	damage = maxi(1, damage_value)

func _process(delta: float) -> void:
	_rotation_time += delta
	global_position += direction * speed * delta
	lifetime -= delta
	queue_redraw()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or not enemy.has_method("take_elemental_damage"):
			continue
		if global_position.distance_to(enemy.global_position) <= 23.0:
			enemy.call("take_elemental_damage", damage, element_type)
			queue_free()
			return
	if lifetime <= 0.0:
		queue_free()

func _draw() -> void:
	var color := _element_color(element_type)
	var perpendicular := Vector2(-direction.y, direction.x)
	var tail := -direction * 17.0
	draw_line(tail, Vector2.ZERO, Color(color.r, color.g, color.b, 0.34), 7.0, true)
	draw_circle(Vector2.ZERO, 9.0, Color(color.r * 0.45, color.g * 0.45, color.b * 0.45, 0.9))
	var points := PackedVector2Array([
		direction * 13.0,
		perpendicular * 7.0,
		-direction * 10.0,
		-perpendicular * 7.0
	])
	draw_colored_polygon(points, color)
	draw_circle(Vector2.ZERO, 3.2, Color(1.0, 0.97, 0.88, 0.96))
	draw_line(-direction * 12.0 + perpendicular * 4.0, -direction * 25.0 + perpendicular * 4.0, Color(color.r, color.g, color.b, 0.7), 2.0, true)

func _element_color(element: String) -> Color:
	match element:
		"fire":
			return Color(1.0, 0.40, 0.12)
		"earth":
			return Color(0.57, 0.76, 0.31)
		"wind":
			return Color(0.55, 0.93, 0.81)
		"light":
			return Color(1.0, 0.88, 0.42)
		"dark":
			return Color(0.72, 0.30, 0.94)
		"lightning":
			return Color(0.96, 0.92, 0.37)
		"ice", "crystal":
			return Color(0.46, 0.86, 1.0)
		_:
			return Color(0.22, 0.70, 1.0)
