class_name PSZCollision
extends RefCounted
## Direct 1:1 /lnd/cl DSIF triangle collision loader & navigator with wall raycasting.

# DSIF /lnd/cl triangle flags:
const FLAG_FLOOR_DEFAULT := 0x0000
const FLAG_PIT_GAP := 0x0080
const FLAG_WALKABLE_FLOOR := 0x0101
const FLAG_CAMERA_PLANE := 0x0102
const FLAG_WATER_PLANE := 0x0103
const FLAG_PROJECTILE_PASS_MASK := 0x0080  # Chasm/pit triangles allow bullets/techs over gaps

var vertices: PackedVector2Array = PackedVector2Array()
var triangles: Array = []          # Walkable floor tris: [i0, i1, i2, flags]
var gap_triangles: Array = []      # Chasm/pit tris allowing projectiles across gaps: [i0, i1, i2, flags]
var all_triangles: Array = []      # Complete DSIF tri list for debug/inspection
var doors: Dictionary = {}         # Rotated cardinal "N"/"E"/"S"/"W" -> {"spawn": Vector2, "waypoint": Vector2}
var min_bounds: Vector2 = Vector2(-20.0, -20.0)
var max_bounds: Vector2 = Vector2(20.0, 20.0)
var valid: bool = false


static func rotate_dir_ccw(dir_name: String, rot_steps: int) -> String:
	const ORDER := ["N", "W", "S", "E"]
	var idx := ORDER.find(dir_name)
	if idx < 0:
		return dir_name
	return ORDER[(idx + posmod(rot_steps, 4)) % 4]


static func rotate_xz(pt: Vector2, rot_steps: int) -> Vector2:
	match posmod(rot_steps, 4):
		1:
			return Vector2(pt.y, -pt.x)
		2:
			return Vector2(-pt.x, -pt.y)
		3:
			return Vector2(-pt.y, pt.x)
		_:
			return pt


static func _signed_area2(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)


func load_from_json(path: String, rot_steps: int = 0) -> bool:
	valid = false
	vertices.clear()
	triangles.clear()
	gap_triangles.clear()
	all_triangles.clear()
	doors.clear()
	var parsed: Variant = PSZAssetLoader.load_json(path)
	if not (parsed is Dictionary):
		return false
	var raw_v: Array = parsed.get("vertices", [])
	var raw_t: Array = parsed.get("triangles", [])
	if raw_v.is_empty() or raw_t.is_empty():
		return false
	var r := posmod(rot_steps, 4)
	for v in raw_v:
		var pt := rotate_xz(Vector2(float(v[0]), float(v[1])), r)
		vertices.append(pt)

	var used_walkable := {}
	for t in raw_t:
		var flg := int(t[3]) if t.size() > 3 else 0
		var i0 := int(t[0])
		var i1 := int(t[1])
		var i2 := int(t[2])
		if i0 < 0 or i1 < 0 or i2 < 0 or i0 >= vertices.size() or i1 >= vertices.size() or i2 >= vertices.size():
			continue
		# Normalize winding consistently (CCW in XZ plane)
		if _signed_area2(vertices[i0], vertices[i1], vertices[i2]) < 0.0:
			var tmp := i1
			i1 = i2
			i2 = tmp
		var rec := [i0, i1, i2, flg]
		all_triangles.append(rec)
		if (flg & FLAG_PIT_GAP) != 0:
			gap_triangles.append(rec)
			continue
		if flg != FLAG_FLOOR_DEFAULT and flg != FLAG_WALKABLE_FLOOR:
			continue
		triangles.append(rec)
		used_walkable[i0] = true
		used_walkable[i1] = true
		used_walkable[i2] = true

	if triangles.is_empty():
		for t in all_triangles:
			triangles.append(t)
			used_walkable[int(t[0])] = true
			used_walkable[int(t[1])] = true
			used_walkable[int(t[2])] = true

	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for vi in used_walkable.keys():
		var pt: Vector2 = vertices[int(vi)]
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
		min_z = minf(min_z, pt.y)
		max_z = maxf(max_z, pt.y)
	min_bounds = Vector2(min_x, min_z)
	max_bounds = Vector2(max_x, max_z)

	var raw_doors = parsed.get("doors", {})
	if raw_doors is Dictionary:
		for dk in raw_doors.keys():
			var d_entry = raw_doors[dk]
			if not (d_entry is Dictionary):
				continue
			var rot_d := rotate_dir_ccw(str(dk), r)
			var sp_arr: Array = d_entry.get("spawn", [0.0, 0.0])
			var wp_arr: Array = d_entry.get("waypoint", sp_arr)
			doors[rot_d] = {
				"spawn": rotate_xz(Vector2(float(sp_arr[0]), float(sp_arr[1])), r),
				"waypoint": rotate_xz(Vector2(float(wp_arr[0]), float(wp_arr[1])), r),
			}
	valid = true
	return true


func get_door_spawn(dir: String) -> Vector2:
	if doors.has(dir):
		var sp: Vector2 = doors[dir]["spawn"]
		return find_nearest_walkable(sp)
	return get_door_point(dir, 3.0)


func get_door_waypoint(dir: String) -> Vector2:
	if doors.has(dir):
		return doors[dir]["waypoint"]
	return get_door_point(dir, 1.4)


func get_door_point(dir: String, inset: float = 2.4) -> Vector2:
	if not valid or vertices.is_empty():
		match dir:
			"N": return Vector2(0.0, -12.0)
			"S": return Vector2(0.0, 12.0)
			"W": return Vector2(-12.0, 0.0)
			"E": return Vector2(12.0, 0.0)
			_: return Vector2.ZERO
	var sum := Vector2.ZERO
	var cnt := 0
	var tol := 2.6
	for v in vertices:
		var hit := false
		match dir:
			"N": hit = v.y <= min_bounds.y + tol
			"S": hit = v.y >= max_bounds.y - tol
			"W": hit = v.x <= min_bounds.x + tol
			"E": hit = v.x >= max_bounds.x - tol
		if hit:
			sum += v
			cnt += 1
	var raw_pt := (sum / float(cnt)) if cnt > 0 else ((min_bounds + max_bounds) * 0.5)
	match dir:
		"N": raw_pt.y += inset
		"S": raw_pt.y -= inset
		"W": raw_pt.x += inset
		"E": raw_pt.x -= inset
	return find_nearest_walkable(raw_pt)


func is_walkable(x: float, z: float) -> bool:
	if not valid:
		return true
	if x < min_bounds.x - 0.5 or x > max_bounds.x + 0.5 or z < min_bounds.y - 0.5 or z > max_bounds.y + 0.5:
		return false
	var p := Vector2(x, z)
	for tri in triangles:
		var a := vertices[tri[0]]
		var b := vertices[tri[1]]
		var c := vertices[tri[2]]
		if _point_in_tri(p, a, b, c):
			return true
	return false


func is_projectile_clear(x: float, z: float) -> bool:
	if not valid:
		return true
	if is_walkable(x, z):
		return true
	var p := Vector2(x, z)
	for tri in gap_triangles:
		if _point_in_tri(p, vertices[tri[0]], vertices[tri[1]], vertices[tri[2]]):
			return true
	return false


## Raycast a line segment in XZ against /lnd/cl walls (and optional barriers) for bullets & tech LOS.
func raycast_wall(from_pos: Vector3, to_pos: Vector3, step_m: float = 0.45) -> Dictionary:
	if not valid:
		return {"blocked": false, "hit_pos": to_pos}
	var delta := Vector2(to_pos.x - from_pos.x, to_pos.z - from_pos.z)
	var dist := delta.length()
	if dist < 0.15:
		return {"blocked": false, "hit_pos": to_pos}
	var steps := maxi(2, int(ceil(dist / maxf(0.15, step_m))))
	var prev_p := Vector3(from_pos.x, to_pos.y, from_pos.z)
	for s in range(1, steps):
		var t := float(s) / float(steps)
		var px := lerpf(from_pos.x, to_pos.x, t)
		var pz := lerpf(from_pos.z, to_pos.z, t)
		if not is_projectile_clear(px, pz):
			return {"blocked": true, "hit_pos": prev_p}
		prev_p = Vector3(px, lerpf(from_pos.y, to_pos.y, t), pz)
	return {"blocked": false, "hit_pos": to_pos}


func resolve_move(from_pos: Vector3, to_pos: Vector3) -> Vector3:
	if not valid:
		return to_pos
	if is_walkable(to_pos.x, to_pos.z):
		return to_pos
	var slide_x := Vector3(to_pos.x, to_pos.y, from_pos.z)
	if is_walkable(slide_x.x, slide_x.z):
		return slide_x
	var slide_z := Vector3(from_pos.x, to_pos.y, to_pos.z)
	if is_walkable(slide_z.x, slide_z.z):
		return slide_z
	if not is_walkable(from_pos.x, from_pos.z):
		var c := find_nearest_walkable(Vector2(to_pos.x, to_pos.z))
		return Vector3(c.x, to_pos.y, c.y)
	return from_pos


func get_spawn_center() -> Vector3:
	if not valid or triangles.is_empty():
		return Vector3.ZERO
	var mid := (min_bounds + max_bounds) * 0.5
	var p := find_nearest_walkable(mid)
	return Vector3(p.x, 0.0, p.y)


func find_nearest_walkable(pt: Vector2) -> Vector2:
	if not valid or triangles.is_empty():
		return pt
	if is_walkable(pt.x, pt.y):
		return pt
	var best_pt := pt
	var best_d2 := INF
	for tri in triangles:
		var a := vertices[tri[0]]
		var b := vertices[tri[1]]
		var c := vertices[tri[2]]
		var cand := _closest_point_on_tri(pt, a, b, c)
		var d2 := pt.distance_squared_to(cand)
		if d2 < best_d2:
			best_d2 = d2
			best_pt = cand
	return best_pt


static func _closest_point_on_seg(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-8:
		return a
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return a + ab * t


static func _closest_point_on_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	if _point_in_tri(p, a, b, c):
		return p
	var p1 := _closest_point_on_seg(p, a, b)
	var p2 := _closest_point_on_seg(p, b, c)
	var p3 := _closest_point_on_seg(p, c, a)
	var d1 := p.distance_squared_to(p1)
	var d2 := p.distance_squared_to(p2)
	var d3 := p.distance_squared_to(p3)
	if d1 <= d2 and d1 <= d3:
		return p1
	if d2 <= d3:
		return p2
	return p3


static func _point_in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var v0 := c - a
	var v1 := b - a
	var v2 := p - a
	var dot00 := v0.dot(v0)
	var dot01 := v0.dot(v1)
	var dot02 := v0.dot(v2)
	var dot11 := v1.dot(v1)
	var dot12 := v1.dot(v2)
	var denom := dot00 * dot11 - dot01 * dot01
	if absf(denom) < 1e-8:
		return false
	var inv := 1.0 / denom
	var u := (dot11 * dot02 - dot01 * dot12) * inv
	var v := (dot00 * dot12 - dot01 * dot02) * inv
	return u >= -0.002 and v >= -0.002 and (u + v) <= 1.002
