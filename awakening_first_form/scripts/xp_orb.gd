extends Area2D

@export var xp_value: int = 15

var _time: float = 0.0
var _base_y: float = 0.0

func _ready() -> void:
    _base_y = position.y
    body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
    _time += delta
    position.y = _base_y + sin(_time * 4.5) * 3.0
    rotation = sin(_time * 2.0) * 0.08

func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player") and body.has_method("gain_xp"):
        body.gain_xp(xp_value)
        queue_free()
