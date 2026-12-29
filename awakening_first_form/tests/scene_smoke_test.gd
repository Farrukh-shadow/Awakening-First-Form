extends SceneTree

const SCENE_PATHS: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/prologue.tscn",
	"res://scenes/main.tscn",
	"res://scenes/crystal_cavern.tscn",
	"res://scenes/amber_grove.tscn",
	"res://scenes/player.tscn",
	"res://scenes/enemy.tscn"
]

func _initialize() -> void:
	var failures: Array[String] = []
	for scene_path in SCENE_PATHS:
		var packed_scene := ResourceLoader.load(scene_path, "PackedScene") as PackedScene
		if packed_scene == null:
			failures.append(scene_path)
			push_error("Scene smoke test failed to load: %s" % scene_path)
		else:
			print("Scene smoke test loaded: %s" % scene_path)

	if not failures.is_empty():
		push_error("Scene smoke test failed for %d scene(s)." % failures.size())
		quit(1)
		return

	print("All scene resources loaded successfully.")
	quit(0)
