extends Node2D

var lifetime: float = 0.95
var elapsed: float = 0.0
var rotation_speed: float = 5.2

func _ready() -> void:
	z_index = 6
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta
	rotation += rotation_speed * delta
	var pulse: float = 0.82 + sin(elapsed * 20.0) * 0.12
	scale = Vector2.ONE * pulse
	queue_redraw()
	if elapsed >= lifetime:
		queue_free()

func _draw() -> void:
	var progress: float = clampf(elapsed / lifetime, 0.0, 1.0)
	var alpha: float = 1.0 - progress
	for ring_index in range(4):
		var radius: float = 24.0 + float(ring_index) * 31.0 + progress * 18.0
		var points := PackedVector2Array()
		for point_index in range(33):
			var angle: float = TAU * float(point_index) / 32.0
			var wave: float = sin(angle * 3.0 + elapsed * 9.0 + float(ring_index)) * 7.0
			var current_radius: float = radius + wave
			points.append(Vector2(cos(angle), sin(angle) * 0.64) * current_radius)
		draw_polyline(points, Color(0.55, 0.20, 0.82, alpha * (0.78 - float(ring_index) * 0.12)), 3.0 - float(ring_index) * 0.35, true)
	for spike in range(8):
		var angle: float = TAU * float(spike) / 8.0 + elapsed * 3.0
		var inner := Vector2(cos(angle), sin(angle)) * 22.0
		var middle := Vector2(cos(angle + 0.18), sin(angle + 0.18)) * 48.0
		var outer := Vector2(cos(angle + 0.42), sin(angle + 0.42)) * 20.0
		draw_colored_polygon(PackedVector2Array([inner, middle, outer]), Color(0.68, 0.28, 0.95, alpha * 0.68))
	draw_circle(Vector2.ZERO, 19.0 * (1.0 - progress * 0.25), Color(0.18, 0.045, 0.28, alpha))
	draw_circle(Vector2.ZERO, 11.0 * (1.0 - progress * 0.2), Color(0.58, 0.20, 0.82, alpha))
	draw_circle(Vector2.ZERO, 4.0, Color(0.96, 0.76, 1.0, alpha))
