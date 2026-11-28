class_name PSZRadar
extends Control
## Live Nintendo DS Bottom-Screen Minimap Radar rendering DSIF floor polygons, player, enemies, drops, keys, traps & warp gate!

var collision: PSZCollision
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var enemy_positions: Array[Vector3] = []
var drop_positions: Array[Vector3] = []
var portal_positions: Array[Vector3] = []
var key_positions: Array[Vector3] = []
var trap_positions: Array[Vector3] = []


func _init() -> void:
	custom_minimum_size = Vector2(210, 176)


func update_radar(
	col: PSZCollision,
	p_pos: Vector3,
	p_yaw: float,
	enemies: Array,
	drops: Array,
	portals: Array,
	keys: Array = [],
	traps: Array = [],
) -> void:
	collision = col
	player_pos = p_pos
	player_yaw = p_yaw
	enemy_positions.clear()
	for e in enemies:
		if is_instance_valid(e) and e is Node3D:
			enemy_positions.append((e as Node3D).position)
	drop_positions.clear()
	for d in drops:
		if is_instance_valid(d) and d is Node3D:
			drop_positions.append((d as Node3D).position)
	portal_positions.clear()
	for pt in portals:
		if pt is Node3D and is_instance_valid(pt):
			portal_positions.append((pt as Node3D).position)
	key_positions.clear()
	for k in keys:
		if k is Node3D and is_instance_valid(k):
			key_positions.append((k as Node3D).position)
	trap_positions.clear()
	for tr in traps:
		if tr is Node3D and is_instance_valid(tr):
			trap_positions.append((tr as Node3D).position)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.02, 0.06, 0.13, 0.96), true)
	draw_rect(r, Color(0.20, 0.52, 0.78, 0.9), false, 2.0)

	var min_b := collision.min_bounds if (collision != null and collision.valid) else Vector2(-18.0, -18.0)
	var max_b := collision.max_bounds if (collision != null and collision.valid) else Vector2(18.0, 18.0)
	var span := Vector2(maxf(4.0, max_b.x - min_b.x), maxf(4.0, max_b.y - min_b.y))
	var pad := 14.0
	var scale_f := minf((size.x - pad * 2.0) / span.x, (size.y - pad * 2.0) / span.y)
	var mid_w := (min_b + max_b) * 0.5
	var mid_s := size * 0.5

	var to_scr := func(wx: float, wz: float) -> Vector2:
		return mid_s + Vector2((wx - mid_w.x) * scale_f, (wz - mid_w.y) * scale_f)

	# Draw DSIF floor collision triangles
	if collision != null and collision.valid:
		var floor_col := Color(0.11, 0.30, 0.52, 0.75)
		var edge_col := Color(0.22, 0.55, 0.80, 0.55)
		for tri in collision.triangles:
			var a: Vector2 = to_scr.call(collision.vertices[tri[0]].x, collision.vertices[tri[0]].y)
			var b: Vector2 = to_scr.call(collision.vertices[tri[1]].x, collision.vertices[tri[1]].y)
			var c: Vector2 = to_scr.call(collision.vertices[tri[2]].x, collision.vertices[tri[2]].y)
			draw_colored_polygon(PackedVector2Array([a, b, c]), floor_col)
			draw_polyline(PackedVector2Array([a, b, c, a]), edge_col, 1.0)

	# Portals / Counters (cyan)
	for pp in portal_positions:
		draw_circle(to_scr.call(pp.x, pp.z), 4.5, Color(0.22, 0.92, 1.0))

	# Drops (gold)
	for dp in drop_positions:
		draw_circle(to_scr.call(dp.x, dp.z), 3.0, Color(1.0, 0.88, 0.25))

	# Visible / Trap Vision traps (orange-red diamond)
	for tp in trap_positions:
		var tc: Vector2 = to_scr.call(tp.x, tp.z)
		var tr_outer := 4.8
		var tr_inner := 3.8
		draw_colored_polygon(
			PackedVector2Array([tc + Vector2(0, -tr_outer), tc + Vector2(tr_outer, 0), tc + Vector2(0, tr_outer), tc + Vector2(-tr_outer, 0)]),
			Color(0.18, 0.05, 0.03, 0.92)
		)
		draw_colored_polygon(
			PackedVector2Array([tc + Vector2(0, -tr_inner), tc + Vector2(tr_inner, 0), tc + Vector2(0, tr_inner), tc + Vector2(-tr_inner, 0)]),
			Color(1.0, 0.38, 0.12, 0.96)
		)

	# Enemies (red)
	for ep in enemy_positions:
		draw_circle(to_scr.call(ep.x, ep.z), 4.0, Color(1.0, 0.28, 0.28))

	# Room Keys (vivid gold-bordered key diamond + bow highlight drawn on top so keys are always legible)
	for kp in key_positions:
		var kc: Vector2 = to_scr.call(kp.x, kp.z)
		var ko := 6.4
		var ki := 5.0
		var poly_o := PackedVector2Array([kc + Vector2(0, -ko), kc + Vector2(ko, 0), kc + Vector2(0, ko), kc + Vector2(-ko, 0)])
		var poly_i := PackedVector2Array([kc + Vector2(0, -ki), kc + Vector2(ki, 0), kc + Vector2(0, ki), kc + Vector2(-ki, 0)])
		draw_colored_polygon(poly_o, Color(0.14, 0.10, 0.02, 0.96))
		draw_colored_polygon(poly_i, Color(1.0, 0.84, 0.14, 1.0))
		draw_circle(kc, 2.0, Color(1.0, 1.0, 0.85, 1.0))
		draw_polyline(PackedVector2Array([kc + Vector2(0, -ki), kc + Vector2(ki, 0), kc + Vector2(0, ki), kc + Vector2(-ki, 0), kc + Vector2(0, -ki)]), Color(1.0, 0.98, 0.72, 1.0), 1.3)

	# Player (green directional triangle)
	var p2: Vector2 = to_scr.call(player_pos.x, player_pos.z)
	var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
	var right := Vector2(-fwd.y, fwd.x)
	draw_colored_polygon(
		PackedVector2Array([p2 + fwd * 7.0, p2 - fwd * 5.0 + right * 4.5, p2 - fwd * 5.0 - right * 4.5]),
		Color(0.25, 1.0, 0.45)
	)
