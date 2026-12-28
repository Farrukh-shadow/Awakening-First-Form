extends Node2D

var effect_kind: String = "burst"
var _life: float = 0.55
var _elapsed: float = 0.0

func _process(delta: float) -> void:
	_elapsed += delta
	_life -= delta
	queue_redraw()
	if _life <= 0.0:
		queue_free()

func _draw() -> void:
	if effect_kind == "shield":
		var pulse := 1.0 + sin(_elapsed * 10.0) * 0.025
		draw_arc(Vector2(0, -8), 34.0 * pulse, 0.0, TAU, 48, Color(0.36, 0.86, 1.0, 0.8), 3.0, true)
		draw_arc(Vector2(0, -8), 40.0 * pulse, 0.0, TAU, 48, Color(0.65, 0.95, 1.0, 0.38), 2.0, true)
		return
	var progress := clampf(_elapsed / 0.55, 0.0, 1.0)
	var radius := lerpf(20.0, 116.0, progress)
	var alpha := 1.0 - progress
	draw_arc(Vector2(0, -5), radius, 0.0, TAU, 64, Color(0.43, 0.94, 1.0, alpha), 5.0, true)
	draw_arc(Vector2(0, -5), radius * 0.78, 0.0, TAU, 64, Color(0.80, 1.0, 1.0, alpha * 0.65), 2.0, true)
