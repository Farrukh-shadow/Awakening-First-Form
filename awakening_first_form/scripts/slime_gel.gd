extends Area2D

@export var amount: int = 1

var _time: float = 0.0
var _base_y: float = 0.0

func _ready() -> void:
	_base_y = position.y
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	_time += delta
	position.y = _base_y + sin(_time * 4.0) * 3.0
	rotation = sin(_time * 2.2) * 0.07

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("collect_gel"):
		body.collect_gel(amount)
		AudioManager.play_ui_click()
		queue_free()
