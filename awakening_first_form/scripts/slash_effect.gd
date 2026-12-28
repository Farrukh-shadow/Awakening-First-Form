extends Node2D

var _life: float = 0.18
const DURATION: float = 0.18

func _process(delta: float) -> void:
    _life -= delta
    queue_redraw()
    if _life <= 0.0:
        queue_free()

func _draw() -> void:
    var alpha := clampf(_life / DURATION, 0.0, 1.0)
    draw_arc(Vector2.ZERO, 38.0, -0.78, 0.78, 14, Color(0.50, 0.94, 1.0, alpha), 4.0, true)
    draw_arc(Vector2.ZERO, 30.0, -0.60, 0.60, 12, Color(0.88, 1.0, 1.0, alpha * 0.8), 2.0, true)
