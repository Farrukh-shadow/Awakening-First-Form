extends Control

const WORLD_SIZE := Vector2(3072.0, 1800.0)
const AMBER_WORLD_SIZE := Vector2(4096.0, 2304.0)

var player: Node2D
var location_mode: String = "forest"
var _refresh_clock: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(166.0, 132.0)
	queue_redraw()

func set_player(player_ref: Node2D) -> void:
	player = player_ref
	queue_redraw()

func set_location_mode(mode: String) -> void:
	location_mode = mode
	queue_redraw()

func _process(delta: float) -> void:
	_refresh_clock += delta
	if _refresh_clock >= 0.08:
		_refresh_clock = 0.0
		queue_redraw()

func _world_to_map(world_position: Vector2, map_rect: Rect2) -> Vector2:
	var active_world_size: Vector2 = AMBER_WORLD_SIZE if location_mode == "amber_grove" else WORLD_SIZE
	var normalized := Vector2(
		clampf(world_position.x / active_world_size.x, 0.0, 1.0),
		clampf(world_position.y / active_world_size.y, 0.0, 1.0)
	)
	return map_rect.position + normalized * map_rect.size

func _draw() -> void:
	var outer := Rect2(Vector2.ZERO, size)
	draw_rect(outer, Color(0.012, 0.035, 0.03, 0.94), true)
	draw_rect(outer, Color(0.34, 0.67, 0.50, 0.98), false, 2.0)

	var map_rect := Rect2(Vector2(9, 9), size - Vector2(18, 18))
	var field := PackedVector2Array([
		map_rect.position + Vector2(map_rect.size.x * 0.50, 3),
		map_rect.position + Vector2(map_rect.size.x - 3, map_rect.size.y * 0.49),
		map_rect.position + Vector2(map_rect.size.x * 0.50, map_rect.size.y - 3),
		map_rect.position + Vector2(3, map_rect.size.y * 0.49)
	])
	draw_colored_polygon(field, Color(0.10, 0.24, 0.16, 1.0))
	draw_polyline(PackedVector2Array([
		field[0], field[1], field[2], field[3], field[0]
	]), Color(0.43, 0.70, 0.48, 0.95), 1.4, true)

	if location_mode == "amber_grove":
		draw_colored_polygon(field, Color(0.25, 0.13, 0.075, 1.0))
		draw_polyline(PackedVector2Array([
			field[0], field[1], field[2], field[3], field[0]
		]), Color(0.88, 0.54, 0.22, 0.95), 1.4, true)

		var amber_trail_world := PackedVector2Array([
			Vector2(2048, 1780), Vector2(2000, 1540), Vector2(1880, 1330),
			Vector2(2048, 1185), Vector2(2300, 1050), Vector2(2600, 930),
			Vector2(2950, 760), Vector2(3260, 600), Vector2(3650, 470)
		])
		var amber_trail := PackedVector2Array()
		for path_point: Vector2 in amber_trail_world:
			amber_trail.append(_world_to_map(path_point, map_rect))
		draw_polyline(amber_trail, Color(0.85, 0.55, 0.28, 0.96), 3.2, true)
		draw_polyline(amber_trail, Color(0.49, 0.28, 0.16, 0.9), 1.0, true)

		var ember_tree_positions := [
			Vector2(320, 420), Vector2(800, 620), Vector2(1410, 420), Vector2(2090, 560),
			Vector2(2770, 410), Vector2(3430, 650), Vector2(700, 1710), Vector2(1350, 1900),
			Vector2(2800, 1800), Vector2(3550, 1590), Vector2(3850, 1110)
		]
		for tree_world: Vector2 in ember_tree_positions:
			var tree_point: Vector2 = _world_to_map(tree_world, map_rect)
			draw_circle(tree_point + Vector2(0, 1), 3.5, Color(0.10, 0.035, 0.018, 0.95))
			draw_circle(tree_point, 2.8, Color(0.82, 0.32, 0.12, 1.0))
			draw_circle(tree_point + Vector2(-1, -1), 1.2, Color(1.0, 0.67, 0.27, 1.0))

		var ember_deposits := [
			Vector2(1050, 870), Vector2(1760, 940), Vector2(2550, 1340),
			Vector2(3160, 940), Vector2(3560, 1240), Vector2(1880, 1780)
		]
		for deposit_world: Vector2 in ember_deposits:
			var deposit_point: Vector2 = _world_to_map(deposit_world, map_rect)
			draw_colored_polygon(PackedVector2Array([
				deposit_point + Vector2(0, -4), deposit_point + Vector2(3, 0),
				deposit_point + Vector2(0, 4), deposit_point + Vector2(-3, 0)
			]), Color(1.0, 0.60, 0.18, 0.98))

		var exit_point: Vector2 = _world_to_map(Vector2(2048, 2050), map_rect)
		draw_circle(exit_point, 4.3, Color(1.0, 0.85, 0.51, 1.0))
		draw_circle(exit_point, 1.8, Color(0.18, 0.08, 0.025, 1.0))

		var titan_point: Vector2 = _world_to_map(Vector2(3630, 1050), map_rect)
		draw_circle(titan_point, 5.2, Color(0.95, 0.32, 0.16, 1.0))
		draw_circle(titan_point, 2.2, Color(0.28, 0.06, 0.025, 1.0))
		draw_line(titan_point + Vector2(-4, 0), titan_point + Vector2(4, 0), Color(1.0, 0.9, 0.7, 1.0), 1.2)
		draw_line(titan_point + Vector2(0, -4), titan_point + Vector2(0, 4), Color(1.0, 0.9, 0.7, 1.0), 1.2)

		if player != null and is_instance_valid(player):
			var amber_player_point: Vector2 = _world_to_map(player.global_position, map_rect)
			draw_circle(amber_player_point, 5.0, Color(0.16, 0.055, 0.025, 0.92))
			draw_circle(amber_player_point, 3.1, Color(1.0, 0.76, 0.34, 1.0))
		return

	if location_mode == "crystal_cavern":
		draw_colored_polygon(field, Color(0.055, 0.10, 0.19, 1.0))
		draw_polyline(PackedVector2Array([
			field[0], field[1], field[2], field[3], field[0]
		]), Color(0.29, 0.62, 0.83, 0.95), 1.4, true)

		var cavern_path_world := PackedVector2Array([
			Vector2(1536, 1380), Vector2(1510, 1200), Vector2(1410, 1040),
			Vector2(1536, 900), Vector2(1710, 760), Vector2(1920, 650),
			Vector2(2250, 520)
		])
		var cavern_path := PackedVector2Array()
		for path_point: Vector2 in cavern_path_world:
			cavern_path.append(_world_to_map(path_point, map_rect))
		draw_polyline(cavern_path, Color(0.22, 0.55, 0.83, 0.9), 3.2, true)
		draw_polyline(cavern_path, Color(0.62, 0.89, 1.0, 0.85), 1.0, true)

		var cave_crystals := [
			Vector2(840, 1010), Vector2(1240, 570), Vector2(1860, 1240),
			Vector2(2260, 820), Vector2(2300, 500), Vector2(1030, 1430),
			Vector2(2020, 380)
		]
		for crystal_world: Vector2 in cave_crystals:
			var crystal_point: Vector2 = _world_to_map(crystal_world, map_rect)
			draw_colored_polygon(PackedVector2Array([
				crystal_point + Vector2(0, -4), crystal_point + Vector2(3, 0),
				crystal_point + Vector2(0, 4), crystal_point + Vector2(-3, 0)
			]), Color(0.49, 0.83, 1.0, 0.95))
			draw_circle(crystal_point, 1.1, Color(0.87, 0.98, 1.0, 1.0))

		var cave_exit_point: Vector2 = _world_to_map(Vector2(1536, 1500), map_rect)
		draw_circle(cave_exit_point, 4.2, Color(1.0, 0.78, 0.36, 1.0))
		draw_circle(cave_exit_point, 1.7, Color(0.16, 0.10, 0.04, 1.0))

		var guardian_point: Vector2 = _world_to_map(Vector2(2360, 820), map_rect)
		draw_circle(guardian_point, 5.2, Color(0.95, 0.43, 0.64, 1.0))
		draw_circle(guardian_point, 2.2, Color(0.24, 0.055, 0.16, 1.0))
		draw_line(guardian_point + Vector2(-4, 0), guardian_point + Vector2(4, 0), Color(1.0, 0.85, 0.94, 1.0), 1.2)
		draw_line(guardian_point + Vector2(0, -4), guardian_point + Vector2(0, 4), Color(1.0, 0.85, 0.94, 1.0), 1.2)

		if player != null and is_instance_valid(player):
			var cave_player_point: Vector2 = _world_to_map(player.global_position, map_rect)
			draw_circle(cave_player_point, 5.0, Color(0.02, 0.08, 0.13, 0.9))
			draw_circle(cave_player_point, 3.1, Color(0.48, 0.94, 1.0, 1.0))
		return

	# Small forest clearings and a winding trail.
	var clearings := [
		Vector2(0.28, 0.48), Vector2(0.43, 0.65), Vector2(0.67, 0.42),
		Vector2(0.77, 0.65), Vector2(0.54, 0.33)
	]
	for clearing: Vector2 in clearings:
		var point: Vector2 = map_rect.position + clearing * map_rect.size
		draw_circle(point, 5.0, Color(0.20, 0.36, 0.20, 0.9))

	var trail_world := PackedVector2Array([
		Vector2(1130, 1120), Vector2(1320, 1030), Vector2(1510, 940),
		Vector2(1740, 920), Vector2(1980, 970), Vector2(2200, 1020),
		Vector2(2460, 1030)
	])
	var trail := PackedVector2Array()
	for point in trail_world:
		trail.append(_world_to_map(point, map_rect))
	draw_polyline(trail, Color(0.83, 0.69, 0.40, 0.92), 3.2, true)
	draw_polyline(trail, Color(0.39, 0.27, 0.17, 0.9), 1.0, true)

	var river_world := PackedVector2Array([
		Vector2(250, 1010), Vector2(520, 940), Vector2(790, 890),
		Vector2(980, 820), Vector2(1140, 760)
	])
	var river := PackedVector2Array()
	for point in river_world:
		river.append(_world_to_map(point, map_rect))
	draw_polyline(river, Color(0.17, 0.54, 0.75, 0.96), 3.0, true)
	draw_polyline(river, Color(0.51, 0.82, 0.90, 0.8), 1.0, true)

	var tree_positions := [
		Vector2(420, 400), Vector2(690, 480), Vector2(940, 390), Vector2(1170, 500),
		Vector2(1850, 450), Vector2(2110, 540), Vector2(2700, 500),
		Vector2(500, 1390), Vector2(790, 1310), Vector2(1110, 1450),
		Vector2(1830, 1400), Vector2(2110, 1330), Vector2(2800, 1450),
		Vector2(250, 700), Vector2(2790, 850)
	]
	for tree_world: Vector2 in tree_positions:
		var tree_point: Vector2 = _world_to_map(tree_world, map_rect)
		draw_circle(tree_point + Vector2(0, 1), 3.3, Color(0.035, 0.10, 0.065, 0.95))
		draw_circle(tree_point, 2.6, Color(0.31, 0.57, 0.29, 1.0))
		draw_rect(Rect2(tree_point + Vector2(-0.7, 1.0), Vector2(1.4, 2.0)), Color(0.35, 0.23, 0.13, 1.0))

	# Village, ruins and guardian markers.
	var village_point := _world_to_map(Vector2(1450, 1150), map_rect)
	draw_circle(village_point, 4.0, Color(1.0, 0.78, 0.34, 1.0))
	draw_circle(village_point, 1.6, Color(0.16, 0.10, 0.04, 1.0))

	var ruins_point := _world_to_map(Vector2(2480, 1030), map_rect)
	draw_circle(ruins_point, 4.2, Color(0.78, 0.61, 1.0, 1.0))
	draw_circle(ruins_point, 1.8, Color(0.18, 0.10, 0.29, 1.0))

	var portal_point := _world_to_map(Vector2(2700, 800), map_rect)
	draw_circle(portal_point, 5.0, Color(0.24, 0.82, 1.0, 1.0))
	draw_circle(portal_point, 2.0, Color(0.06, 0.18, 0.34, 1.0))
	draw_line(portal_point + Vector2(-3, -3), portal_point + Vector2(3, 3), Color(0.90, 0.98, 1.0, 1.0), 1.2)
	draw_line(portal_point + Vector2(-3, 3), portal_point + Vector2(3, -3), Color(0.90, 0.98, 1.0, 1.0), 1.2)

	if player != null and is_instance_valid(player):
		var player_point := _world_to_map(player.global_position, map_rect)
		draw_circle(player_point, 5.0, Color(0.06, 0.12, 0.16, 0.9))
		draw_circle(player_point, 3.1, Color(0.45, 0.94, 1.0, 1.0))
		draw_line(player_point + Vector2(0, -7), player_point + Vector2(0, -3), Color(1, 1, 1, 1), 1.2)
