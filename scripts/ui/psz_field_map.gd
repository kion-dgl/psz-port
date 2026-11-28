class_name PSZFieldMapView
extends Control
## Authentic 1:1 Phantasy Star Zero DS Field Grid Map (`all_map_bgs_allmap.png`).
## Left pane renders the 7xN (A..G x 1..10) dungeon grid with fog-of-war discovery,
## doorway connectors, Key/Double-Key Gate locks, Start/Warp/Treasure/Key/Chest markers,
## and live player facing; Right pane renders the selected cell's DSIF polygon preview & Key x N counter.

signal cell_selected(pos: Vector2i)

const GRID_COLS := 7
const VISIBLE_ROWS := 7
const COL_LETTERS: Array[String] = ["A", "B", "C", "D", "E", "F", "G"]
const OPPOSITE_DIR := {"N": "S", "S": "N", "E": "W", "W": "E"}

var _mode: String = "field"  # "field" | "mid" | "boss" | "tower" | "city"
var _area_name: String = "Field"
var _phase_label: String = "AREA A"
var _keys_held: int = 0
var _keys_required: int = 0
var _cur_pos: Vector2i = Vector2i(2, 2)
var _selected_pos: Vector2i = Vector2i(2, 2)
var _row_offset: int = 0
var _max_row: int = 6
var _player_yaw: float = 0.0
var _player_pos: Vector3 = Vector3.ZERO
var _stage_col: PSZCollision = null
var _live_enemies: Array[Vector3] = []
var _live_drops: Array[Vector3] = []
var _live_portals: Array[Vector3] = []
var _live_keys: Array[Vector3] = []
var _live_chests: Array[Vector3] = []

# Normalized grid cells keyed by Vector2i(gx, gy)
# Each record: {pos, discovered, visited, cleared, role, room_id, collision, rot_steps,
#               neighbors, gates, gates_unlocked, gates_keys_inserted,
#               has_key, key_count, keys_collected, key_collected, chest_spawned, chest_opened, subtitle}
var _cells: Dictionary = {}
var _total_rooms: int = 0
var _visited_count: int = 0
var _discovered_count: int = 0
var _col_cache: Dictionary = {}

var _phase_lbl: Label
var _up_btn: Button
var _down_btn: Button
var _grid_canvas: _FieldGridCanvas
var _info_title_lbl: Label
var _info_role_lbl: Label
var _info_detail_lbl: Label
var _preview_canvas: _RoomPreviewCanvas
var _rooms_lbl: Label
var _key_val_lbl: Label


class _FieldGridCanvas extends Control:
	var owner_view: PSZFieldMapView
	var _grid_origin: Vector2 = Vector2.ZERO
	var _cell_sz: float = 34.0

	func _init(view: PSZFieldMapView) -> void:
		owner_view = view
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _compute_metrics() -> void:
		var cols_total := GRID_COLS + 1  # Row label column + A..G
		var rows_total := VISIBLE_ROWS + 1  # A..G header + 7 rows
		var pad := 4.0
		var avail_w := maxf(80.0, size.x - pad * 2.0)
		var avail_h := maxf(80.0, size.y - pad * 2.0)
		_cell_sz = floorf(minf(avail_w / float(cols_total), avail_h / float(rows_total)))
		var total_w := _cell_sz * float(cols_total)
		var total_h := _cell_sz * float(rows_total)
		_grid_origin = Vector2(
			floorf((size.x - total_w) * 0.5),
			floorf((size.y - total_h) * 0.5)
		)

	func _gui_input(event: InputEvent) -> void:
		if owner_view == null:
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				owner_view._scroll_rows(-1)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				owner_view._scroll_rows(1)
				accept_event()
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				_compute_metrics()
				var lp: Vector2 = event.position - _grid_origin
				var col := int(floor(lp.x / _cell_sz)) - 1
				var vis_row := int(floor(lp.y / _cell_sz)) - 1
				if col >= 0 and col < GRID_COLS and vis_row >= 0 and vis_row < VISIBLE_ROWS:
					var pos := Vector2i(col, owner_view._row_offset + vis_row)
					if owner_view._select_cell(pos, true):
						PSZAudioFX.play_ui_cursor(owner_view)
				accept_event()

	func _draw() -> void:
		if owner_view == null:
			return
		_compute_metrics()
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		var cs := _cell_sz
		var orig := _grid_origin

		# Outer backing frame
		draw_rect(Rect2(orig, Vector2(cs * 8.0, cs * 8.0)), Color(0.145, 0.173, 0.204, 1.0), true)

		# Top-left corner square
		draw_rect(Rect2(orig, Vector2(cs, cs)), Color(0.56, 0.67, 0.78, 0.92), true)
		draw_rect(Rect2(orig, Vector2(cs, cs)), Color(0.32, 0.44, 0.56, 1.0), false, 1.0)

		# Column headers A..G
		for gx in range(GRID_COLS):
			var hr := Rect2(orig + Vector2(cs * float(gx + 1), 0.0), Vector2(cs, cs))
			draw_rect(hr, Color(0.84, 0.91, 0.98, 0.95), true)
			draw_rect(hr, Color(0.36, 0.50, 0.64, 1.0), false, 1.0)
			if font != null:
				var fsz := clampi(int(cs * 0.44), 10, 15)
				var ch_s: String = COL_LETTERS[gx]
				var tsz := font.get_string_size(ch_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
				draw_string(
					font,
					hr.position + Vector2((cs - tsz.x) * 0.5, (cs + tsz.y * 0.68) * 0.5),
					ch_s,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					fsz,
					PSZTheme.COL_TEXT_DARK
				)

		# Visible rows
		for vr in range(VISIBLE_ROWS):
			var gy := owner_view._row_offset + vr
			var ry := orig.y + cs * float(vr + 1)

			# Row number header (1..10)
			var rr := Rect2(Vector2(orig.x, ry), Vector2(cs, cs))
			draw_rect(rr, Color(0.84, 0.91, 0.98, 0.95), true)
			draw_rect(rr, Color(0.36, 0.50, 0.64, 1.0), false, 1.0)
			if font != null:
				var fsz := clampi(int(cs * 0.42), 10, 14)
				var rn_s := str(gy + 1)
				var tsz := font.get_string_size(rn_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
				draw_string(
					font,
					rr.position + Vector2((cs - tsz.x) * 0.5, (cs + tsz.y * 0.68) * 0.5),
					rn_s,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					fsz,
					PSZTheme.COL_TEXT_DARK
				)

			for gx in range(GRID_COLS):
				var pos := Vector2i(gx, gy)
				var cr := Rect2(Vector2(orig.x + cs * float(gx + 1), ry), Vector2(cs, cs))
				# Dark slate retail cell backdrop + grid line
				draw_rect(cr, Color(0.173, 0.200, 0.231, 1.0), true)
				draw_rect(cr, Color(0.38, 0.49, 0.60, 0.55), false, 1.0)

				if owner_view._cells.has(pos):
					var cell: Dictionary = owner_view._cells[pos]
					if bool(cell.get("discovered", false)):
						_draw_grid_cell(cr, cell, pos, font)

		# Selected cursor corner reticle (drawn last so it sits cleanly on top)
		if owner_view._cells.has(owner_view._selected_pos):
			var scell: Dictionary = owner_view._cells[owner_view._selected_pos]
			if bool(scell.get("discovered", false)):
				var sv := owner_view._selected_pos.y - owner_view._row_offset
				if sv >= 0 and sv < VISIBLE_ROWS:
					var sr := Rect2(
						orig + Vector2(cs * float(owner_view._selected_pos.x + 1), cs * float(sv + 1)),
						Vector2(cs, cs)
					).grow(-1.0)
					_draw_cursor_brackets(sr, Color(1.0, 0.96, 0.52, 1.0))

	func _draw_grid_cell(cr: Rect2, cell: Dictionary, pos: Vector2i, font: Font) -> void:
		var cs := cr.size.x
		var visited := bool(cell.get("visited", false))
		var cleared := bool(cell.get("cleared", false))
		var role := str(cell.get("role", "combat"))
		var is_current := (pos == owner_view._cur_pos)
		var margin := maxf(4.0, floorf(cs * 0.14))
		var room_r := Rect2(cr.position + Vector2(margin, margin), cr.size - Vector2(margin * 2.0, margin * 2.0))

		# Draw doorway corridor connectors first so they sit cleanly behind/flush with room tile
		if visited:
			_draw_door_connectors(cr, room_r, cell)

		if not visited:
			# Discovered adjacent unexplored room (fogged outline tile)
			draw_rect(room_r, Color(0.20, 0.27, 0.35, 0.90), true)
			draw_rect(room_r, Color(0.45, 0.68, 0.86, 0.72), false, 1.5)
			if font != null:
				var qsz := clampi(int(cs * 0.36), 9, 13)
				var ts := font.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, qsz)
				draw_string(
					font,
					room_r.position + Vector2((room_r.size.x - ts.x) * 0.5, (room_r.size.y + ts.y * 0.66) * 0.5),
					"?",
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					qsz,
					Color(0.68, 0.84, 0.96, 0.9)
				)
			return

		# Visited room fill & border (amber border reserved exclusively for [YOU]!)
		var fill := Color(0.18, 0.52, 0.80, 0.96) if cleared else Color(0.18, 0.27, 0.48, 0.96)
		var border := Color(0.64, 0.90, 1.0, 0.95) if cleared else Color(0.54, 0.70, 0.92, 0.90)
		match role:
			"start":
				fill = Color(0.11, 0.56, 0.66, 0.98)
				border = Color(0.56, 0.96, 1.0, 1.0)
			"gate":
				fill = Color(0.22, 0.44, 0.84, 0.98)
				border = Color(1.0, 0.82, 0.26, 1.0)
			"treasure":
				fill = Color(0.32, 0.38, 0.78, 0.96) if not cleared else Color(0.24, 0.50, 0.82, 0.96)
				border = Color(0.76, 0.72, 1.0, 0.95)
			"boss":
				fill = Color(0.56, 0.14, 0.18, 0.98)
				border = Color(1.0, 0.78, 0.22, 1.0)
			"mid":
				fill = Color(0.14, 0.52, 0.62, 0.98)
				border = Color(0.60, 0.96, 1.0, 1.0)
			"city_locked":
				fill = Color(0.22, 0.24, 0.30, 0.90)
				border = Color(0.58, 0.52, 0.44, 0.80)

		draw_rect(room_r, fill, true)
		draw_rect(room_r, border, false, 1.5)

		if is_current:
			draw_rect(room_r.grow(1.5), PSZTheme.COL_ORANGE, false, 2.5)

		# Role badge (S / W / B / M / T) when not obscured by current player arrow
		var badge := ""
		var badge_col := Color.WHITE
		if role == "start":
			badge = "S"
			badge_col = Color(0.76, 1.0, 1.0)
		elif role == "gate":
			badge = "W"
			badge_col = Color(1.0, 0.90, 0.34)
		elif role == "boss":
			badge = "B"
			badge_col = Color(1.0, 0.82, 0.35)
		elif role == "mid":
			badge = "M"
			badge_col = Color(0.80, 1.0, 1.0)
		elif role == "city_locked":
			badge = "X"
			badge_col = Color(0.86, 0.60, 0.55)

		if is_current:
			# Current room: green directional player triangle + small role corner tag if start/warp
			var p2 := room_r.get_center()
			var fwd := Vector2(-sin(owner_view._player_yaw), -cos(owner_view._player_yaw))
			var right := Vector2(-fwd.y, fwd.x)
			var tri_len := maxf(5.5, cs * 0.20)
			var tri_w := maxf(4.0, cs * 0.14)
			draw_colored_polygon(
				PackedVector2Array([
					p2 + fwd * tri_len,
					p2 - fwd * (tri_len * 0.72) + right * tri_w,
					p2 - fwd * (tri_len * 0.72) - right * tri_w,
				]),
				Color(0.26, 1.0, 0.46, 1.0)
			)
			if not badge.is_empty() and font != null:
				draw_string(font, room_r.position + Vector2(2.0, 10.0), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, badge_col)
		elif not badge.is_empty() and font != null:
			var bsz := clampi(int(cs * 0.36), 9, 13)
			var ts := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, bsz)
			draw_string(
				font,
				room_r.position + Vector2((room_r.size.x - ts.x) * 0.5, (room_r.size.y + ts.y * 0.66) * 0.5),
				badge,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				bsz,
				badge_col
			)

		# Micro-badge: uncollected Key (top-right miniature red/white keycard)
		var kcnt := int(cell.get("key_count", 1 if bool(cell.get("has_key", false)) else 0))
		var kcol := int(cell.get("keys_collected", 0))
		if bool(cell.get("has_key", false)) and not bool(cell.get("key_collected", false)) and kcol < kcnt:
			var kr := Rect2(room_r.position.x + room_r.size.x - 7.0, room_r.position.y + 1.5, 5.5, 7.0)
			draw_rect(kr, Color(0.95, 0.20, 0.20), true)
			draw_rect(kr, Color.WHITE, false, 1.0)

		# Micro-badge: unopened spawned chest (bottom-right gold diamond)
		if bool(cell.get("chest_spawned", false)) and not bool(cell.get("chest_opened", false)):
			var dc := Vector2(room_r.position.x + room_r.size.x - 4.5, room_r.position.y + room_r.size.y - 4.5)
			var dr := 3.2
			draw_colored_polygon(
				PackedVector2Array([dc + Vector2(0, -dr), dc + Vector2(dr, 0), dc + Vector2(0, dr), dc + Vector2(-dr, 0)]),
				Color(1.0, 0.88, 0.22, 1.0)
			)

	func _draw_door_connectors(cr: Rect2, room_r: Rect2, cell: Dictionary) -> void:
		var nbs: Dictionary = cell.get("neighbors", {})
		var gates: Dictionary = cell.get("gates", {})
		var unlocked_d: Dictionary = cell.get("gates_unlocked", {})
		var mid := cr.get_center()
		var stub_w := maxf(5.0, cr.size.x * 0.22)
		var bar_w := maxf(8.0, cr.size.x * 0.34)
		for dk in nbs.keys():
			var dname := str(dk)
			var gtype := str(gates.get(dname, "none"))
			var is_open := bool(unlocked_d.get(dname, gtype == "none"))
			var col := Color(0.58, 0.94, 1.0, 0.98)
			if not is_open:
				if gtype == "double_key_gate":
					col = Color(1.0, 0.36, 0.14, 1.0)
				elif gtype == "key_gate":
					col = Color(1.0, 0.80, 0.16, 1.0)
				else:
					col = Color(0.95, 0.25, 0.25, 1.0)

			var stub_r := Rect2()
			var lock_p1 := Vector2.ZERO
			var lock_p2 := Vector2.ZERO
			match dname:
				"N":
					stub_r = Rect2(mid.x - stub_w * 0.5, cr.position.y, stub_w, room_r.position.y - cr.position.y + 1.0)
					lock_p1 = Vector2(mid.x - bar_w * 0.5, cr.position.y + 1.5)
					lock_p2 = Vector2(mid.x + bar_w * 0.5, cr.position.y + 1.5)
				"S":
					var bot := room_r.position.y + room_r.size.y
					stub_r = Rect2(mid.x - stub_w * 0.5, bot - 1.0, stub_w, (cr.position.y + cr.size.y) - bot + 1.0)
					lock_p1 = Vector2(mid.x - bar_w * 0.5, cr.position.y + cr.size.y - 1.5)
					lock_p2 = Vector2(mid.x + bar_w * 0.5, cr.position.y + cr.size.y - 1.5)
				"W":
					stub_r = Rect2(cr.position.x, mid.y - stub_w * 0.5, room_r.position.x - cr.position.x + 1.0, stub_w)
					lock_p1 = Vector2(cr.position.x + 1.5, mid.y - bar_w * 0.5)
					lock_p2 = Vector2(cr.position.x + 1.5, mid.y + bar_w * 0.5)
				"E":
					var right_x := room_r.position.x + room_r.size.x
					stub_r = Rect2(right_x - 1.0, mid.y - stub_w * 0.5, (cr.position.x + cr.size.x) - right_x + 1.0, stub_w)
					lock_p1 = Vector2(cr.position.x + cr.size.x - 1.5, mid.y - bar_w * 0.5)
					lock_p2 = Vector2(cr.position.x + cr.size.x - 1.5, mid.y + bar_w * 0.5)

			draw_rect(stub_r, Color(0.50, 0.86, 1.0, 0.85) if is_open else col.darkened(0.25), true)
			if not is_open:
				draw_line(lock_p1, lock_p2, col, 2.5)
				if gtype == "key_gate" or gtype == "double_key_gate":
					var lmid := (lock_p1 + lock_p2) * 0.5
					draw_circle(lmid, 2.2, col)
					if gtype == "double_key_gate":
						draw_circle(lmid.lerp(lock_p1, 0.45), 1.8, Color(1.0, 0.92, 0.45))

	func _draw_cursor_brackets(sr: Rect2, col: Color) -> void:
		var arm := maxf(5.0, sr.size.x * 0.25)
		var x0 := sr.position.x
		var y0 := sr.position.y
		var x1 := sr.position.x + sr.size.x
		var y1 := sr.position.y + sr.size.y
		draw_polyline(PackedVector2Array([Vector2(x0, y0 + arm), Vector2(x0, y0), Vector2(x0 + arm, y0)]), col, 2.0)
		draw_polyline(PackedVector2Array([Vector2(x1 - arm, y0), Vector2(x1, y0), Vector2(x1, y0 + arm)]), col, 2.0)
		draw_polyline(PackedVector2Array([Vector2(x0, y1 - arm), Vector2(x0, y1), Vector2(x0 + arm, y1)]), col, 2.0)
		draw_polyline(PackedVector2Array([Vector2(x1 - arm, y1), Vector2(x1, y1), Vector2(x1, y1 - arm)]), col, 2.0)


class _RoomPreviewCanvas extends Control:
	var owner_view: PSZFieldMapView

	func _init(view: PSZFieldMapView) -> void:
		owner_view = view
		custom_minimum_size = Vector2(204, 174)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.145, 0.176, 0.216, 1.0), true)
		draw_rect(r, Color(0.32, 0.52, 0.72, 0.92), false, 2.0)
		if owner_view == null:
			return

		var cell: Dictionary = owner_view._cells.get(owner_view._selected_pos, {})
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		if cell.is_empty() or not bool(cell.get("visited", false)):
			if font != null:
				var msg := "?  UNEXPLORED" if not cell.is_empty() else "SELECT ROOM"
				var tsz := font.get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
				draw_string(
					font,
					(size - tsz) * 0.5 + Vector2(0.0, tsz.y * 0.7),
					msg,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1,
					13,
					Color(0.58, 0.72, 0.86, 0.85)
				)
			return

		var is_current := (owner_view._selected_pos == owner_view._cur_pos)
		var col: PSZCollision = owner_view._stage_col if (is_current and owner_view._stage_col != null and owner_view._stage_col.valid) else owner_view._get_cached_collision(str(cell.get("collision", "")), int(cell.get("rot_steps", 0)))

		var min_b := col.min_bounds if (col != null and col.valid) else Vector2(-16.0, -16.0)
		var max_b := col.max_bounds if (col != null and col.valid) else Vector2(16.0, 16.0)
		var span := Vector2(maxf(4.0, max_b.x - min_b.x), maxf(4.0, max_b.y - min_b.y))
		var pad := 14.0
		var scale_f := minf((size.x - pad * 2.0) / span.x, (size.y - pad * 2.0) / span.y)
		var mid_w := (min_b + max_b) * 0.5
		var mid_s := size * 0.5

		var to_scr := func(wx: float, wz: float) -> Vector2:
			return mid_s + Vector2((wx - mid_w.x) * scale_f, (wz - mid_w.y) * scale_f)

		if col != null and col.valid:
			var floor_col := Color(0.14, 0.42, 0.68, 0.86)
			var edge_col := Color(0.36, 0.72, 0.96, 0.58)
			for tri in col.triangles:
				var a: Vector2 = to_scr.call(col.vertices[tri[0]].x, col.vertices[tri[0]].y)
				var b: Vector2 = to_scr.call(col.vertices[tri[1]].x, col.vertices[tri[1]].y)
				var c: Vector2 = to_scr.call(col.vertices[tri[2]].x, col.vertices[tri[2]].y)
				draw_colored_polygon(PackedVector2Array([a, b, c]), floor_col)
				draw_polyline(PackedVector2Array([a, b, c, a]), edge_col, 1.0)

			# Cardinal doorway markers on selected room preview
			var nbs: Dictionary = cell.get("neighbors", {})
			var gates: Dictionary = cell.get("gates", {})
			var unlocked_d: Dictionary = cell.get("gates_unlocked", {})
			for dk in nbs.keys():
				var dname := str(dk)
				var dp := col.get_door_waypoint(dname)
				var dscr: Vector2 = to_scr.call(dp.x, dp.y)
				var gtype := str(gates.get(dname, "none"))
				var is_open := bool(unlocked_d.get(dname, gtype == "none"))
				var dc := Color(0.45, 0.95, 1.0)
				if not is_open:
					dc = Color(1.0, 0.36, 0.14) if gtype == "double_key_gate" else (Color(1.0, 0.80, 0.16) if gtype == "key_gate" else Color(0.95, 0.25, 0.25))
				draw_circle(dscr, 4.5, dc)

		if is_current:
			for pp in owner_view._live_portals:
				draw_circle(to_scr.call(pp.x, pp.z), 4.0, Color(0.24, 0.94, 1.0))
			for dp_v in owner_view._live_drops:
				draw_circle(to_scr.call(dp_v.x, dp_v.z), 3.0, Color(1.0, 0.88, 0.24))
			for cp in owner_view._live_chests:
				var cc: Vector2 = to_scr.call(cp.x, cp.z)
				draw_rect(Rect2(cc - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(1.0, 0.72, 0.20), true)
				draw_rect(Rect2(cc - Vector2(3.5, 3.5), Vector2(7.0, 7.0)), Color(1.0, 0.96, 0.72), false, 1.0)
			for ep in owner_view._live_enemies:
				draw_circle(to_scr.call(ep.x, ep.z), 3.8, Color(1.0, 0.30, 0.30))
			for kp in owner_view._live_keys:
				var kc: Vector2 = to_scr.call(kp.x, kp.z)
				var kr := 5.2
				draw_colored_polygon(
					PackedVector2Array([kc + Vector2(0, -kr), kc + Vector2(kr, 0), kc + Vector2(0, kr), kc + Vector2(-kr, 0)]),
					Color(1.0, 0.86, 0.16)
				)
				draw_polyline(
					PackedVector2Array([kc + Vector2(0, -kr), kc + Vector2(kr, 0), kc + Vector2(0, kr), kc + Vector2(-kr, 0), kc + Vector2(0, -kr)]),
					Color(1.0, 0.98, 0.75),
					1.3
				)
				draw_circle(kc, 1.8, Color(1.0, 1.0, 0.88))

			var p2: Vector2 = to_scr.call(owner_view._player_pos.x, owner_view._player_pos.z)
			var fwd := Vector2(-sin(owner_view._player_yaw), -cos(owner_view._player_yaw))
			var right := Vector2(-fwd.y, fwd.x)
			draw_colored_polygon(
				PackedVector2Array([p2 + fwd * 7.0, p2 - fwd * 5.0 + right * 4.5, p2 - fwd * 5.0 - right * 4.5]),
				Color(0.26, 1.0, 0.46)
			)


class _KeycardIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(20, 18)

	func _draw() -> void:
		var card := Rect2(4.0, 2.0, 11.0, 14.0)
		draw_rect(card, Color(0.95, 0.22, 0.22), true)
		draw_rect(card, Color(0.14, 0.16, 0.22), false, 1.5)
		draw_rect(Rect2(6.5, 4.5, 6.0, 5.0), Color.WHITE, true)
		draw_rect(Rect2(7.0, 11.0, 5.0, 2.0), Color(1.0, 0.86, 0.24), true)


class _LegendSwatch extends Control:
	var kind: String = "visited"

	func _init(k: String) -> void:
		kind = k
		custom_minimum_size = Vector2(14, 14)

	func _draw() -> void:
		var r := Rect2(1.0, 1.0, 12.0, 12.0)
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		match kind:
			"visited":
				draw_rect(r, Color(0.18, 0.52, 0.80), true)
				draw_rect(r, Color(0.64, 0.90, 1.0), false, 1.0)
			"current":
				draw_rect(r, Color(0.18, 0.52, 0.80), true)
				draw_rect(r, PSZTheme.COL_ORANGE, false, 2.0)
				draw_circle(r.get_center(), 2.5, Color(0.26, 1.0, 0.46))
			"start":
				draw_rect(r, Color(0.11, 0.56, 0.66), true)
				if font != null:
					draw_string(font, Vector2(3.5, 11.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.80, 1.0, 1.0))
			"warp":
				draw_rect(r, Color(0.22, 0.44, 0.84), true)
				draw_rect(r, Color(1.0, 0.82, 0.26), false, 1.0)
				if font != null:
					draw_string(font, Vector2(3.0, 11.0), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.90, 0.34))
			"key_gate":
				draw_line(Vector2(2.0, 7.0), Vector2(12.0, 7.0), Color(1.0, 0.80, 0.16), 3.0)
				draw_circle(Vector2(7.0, 7.0), 2.5, Color(1.0, 0.80, 0.16))
			"key":
				draw_rect(Rect2(3.0, 1.5, 8.0, 11.0), Color(0.95, 0.22, 0.22), true)
				draw_rect(Rect2(3.0, 1.5, 8.0, 11.0), Color(0.14, 0.16, 0.22), false, 1.0)
				draw_rect(Rect2(5.0, 3.5, 4.0, 3.5), Color.WHITE, true)
			"chest":
				var dc := r.get_center()
				draw_colored_polygon(
					PackedVector2Array([dc + Vector2(0, -4.5), dc + Vector2(4.5, 0), dc + Vector2(0, 4.5), dc + Vector2(-4.5, 0)]),
					Color(1.0, 0.88, 0.22, 1.0)
				)
			"fog":
				draw_rect(r, Color(0.20, 0.27, 0.35), true)
				draw_rect(r, Color(0.45, 0.68, 0.86), false, 1.0)
				if font != null:
					draw_string(font, Vector2(3.5, 11.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.74, 0.88, 0.98))


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()


func _build_ui() -> void:
	var root_vb := VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 6)
	add_child(root_vb)

	var main_hb := HBoxContainer.new()
	main_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(main_hb)

	# ── Left Pane: Retail 7xN Grid with Up/Down Chevron Bars ──
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.38
	left_panel.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	main_hb.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 3)
	left_panel.add_child(left_vb)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	left_vb.add_child(top_bar)

	_phase_lbl = Label.new()
	_phase_lbl.text = "AREA A"
	_phase_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phase_lbl.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	_phase_lbl.add_theme_font_size_override("font_size", 11)
	top_bar.add_child(_phase_lbl)

	_up_btn = Button.new()
	_up_btn.text = "^  Rows Up"
	_up_btn.custom_minimum_size = Vector2(98, 20)
	_up_btn.add_theme_font_size_override("font_size", 10)
	PSZTheme.style_tab_button(_up_btn, false)
	_up_btn.pressed.connect(func(): _scroll_rows(-1))
	top_bar.add_child(_up_btn)

	_grid_canvas = _FieldGridCanvas.new(self)
	left_vb.add_child(_grid_canvas)

	_down_btn = Button.new()
	_down_btn.text = "v  Scroll Rows"
	_down_btn.custom_minimum_size = Vector2(0, 20)
	_down_btn.add_theme_font_size_override("font_size", 10)
	PSZTheme.style_tab_button(_down_btn, false)
	_down_btn.pressed.connect(func(): _scroll_rows(1))
	left_vb.add_child(_down_btn)

	# ── Right Pane: Top Room Info Card + Room Polygon Canvas + Bottom Key x N Bar ──
	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_stretch_ratio = 1.0
	right_vb.custom_minimum_size = Vector2(236, 0)
	right_vb.add_theme_constant_override("separation", 6)
	main_hb.add_child(right_vb)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	info_card.custom_minimum_size = Vector2(0, 84)
	right_vb.add_child(info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 2)
	info_card.add_child(info_vb)

	_info_title_lbl = Label.new()
	_info_title_lbl.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	_info_title_lbl.add_theme_font_size_override("font_size", 13)
	_info_title_lbl.clip_text = true
	info_vb.add_child(_info_title_lbl)

	_info_role_lbl = Label.new()
	_info_role_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_info_role_lbl.add_theme_font_size_override("font_size", 11)
	_info_role_lbl.clip_text = true
	info_vb.add_child(_info_role_lbl)

	_info_detail_lbl = Label.new()
	_info_detail_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_info_detail_lbl.add_theme_font_size_override("font_size", 10)
	_info_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(_info_detail_lbl)

	_preview_canvas = _RoomPreviewCanvas.new(self)
	right_vb.add_child(_preview_canvas)

	var key_pill := PanelContainer.new()
	key_pill.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	right_vb.add_child(key_pill)

	var key_hb := HBoxContainer.new()
	key_hb.add_theme_constant_override("separation", 6)
	key_pill.add_child(key_hb)

	_rooms_lbl = Label.new()
	_rooms_lbl.text = "Rooms: 1/1"
	_rooms_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_rooms_lbl.add_theme_font_size_override("font_size", 11)
	key_hb.add_child(_rooms_lbl)

	key_hb.add_child(_KeycardIcon.new())

	_key_val_lbl = Label.new()
	_key_val_lbl.text = "x 0"
	_key_val_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_key_val_lbl.add_theme_font_size_override("font_size", 13)
	key_hb.add_child(_key_val_lbl)

	# ── Compact Bottom Legend Strip ──
	var legend_panel := PanelContainer.new()
	legend_panel.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	root_vb.add_child(legend_panel)

	var leg_hb := HBoxContainer.new()
	leg_hb.add_theme_constant_override("separation", 10)
	legend_panel.add_child(leg_hb)

	var leg_items := [
		["visited", "Visited"],
		["fog", "Fog"],
		["current", "You"],
		["start", "Start"],
		["warp", "Warp"],
		["key_gate", "Key Gate"],
		["key", "Key"],
		["chest", "Chest"],
	]
	for item in leg_items:
		var ihb := HBoxContainer.new()
		ihb.add_theme_constant_override("separation", 4)
		ihb.add_child(_LegendSwatch.new(item[0]))
		var ll := Label.new()
		ll.text = item[1]
		ll.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
		ll.add_theme_font_size_override("font_size", 10)
		ihb.add_child(ll)
		leg_hb.add_child(ihb)


func refresh_from_stage(player: PSZPlayer) -> void:
	_cells.clear()
	_total_rooms = 0
	_visited_count = 0
	_discovered_count = 0
	_keys_held = 0
	_keys_required = 0
	_live_enemies.clear()
	_live_drops.clear()
	_live_portals.clear()
	_live_keys.clear()
	_live_chests.clear()
	_stage_col = null
	_player_pos = Vector3.ZERO
	_player_yaw = 0.0

	if player == null or not is_instance_valid(player):
		_update_info_panel()
		_redraw_all()
		return

	_player_pos = player.position
	_player_yaw = player.rotation.y
	var stg := player.stage_ref

	# Check EternalTowerStage BEFORE PSZAreaStage because EternalTowerStage extends PSZAreaStage!
	if stg is EternalTowerStage:
		_load_tower_map(stg as EternalTowerStage)
	elif stg is PSZAreaStage:
		_load_area_map(stg as PSZAreaStage)
	elif stg is DaironCityStage:
		_load_city_map(stg as DaironCityStage)
	else:
		_mode = "field"
		_area_name = "Field"
		_phase_label = "NO MAP DATA"

	_ensure_row_visible(_selected_pos.y)
	_update_scroll_buttons()
	_update_info_panel()
	_redraw_all()


func _snapshot_live_stage_entities(stg: PSZAreaStage) -> void:
	_stage_col = stg.collision
	for e in stg._active_enemies:
		if is_instance_valid(e) and e is Node3D:
			_live_enemies.append((e as Node3D).position)
	for d in stg._drops:
		if is_instance_valid(d) and d is Node3D:
			_live_drops.append((d as Node3D).position)
	for pinfo in stg._room_portals:
		if pinfo is Dictionary:
			var nd = (pinfo as Dictionary).get("node", null)
			if nd is Node3D and is_instance_valid(nd):
				_live_portals.append((nd as Node3D).position)
	if stg.stage_objects != null:
		for k in stg.stage_objects.keys:
			if is_instance_valid(k) and k is Node3D:
				_live_keys.append((k as Node3D).position)
		for tc in stg.stage_objects.treasure_chests:
			if is_instance_valid(tc) and tc is Node3D and not bool(tc.get_meta("opened", false)):
				_live_chests.append((tc as Node3D).position)


func _load_area_map(stg: PSZAreaStage) -> void:
	_area_name = str(stg.area_info.get("name", "Field"))
	_snapshot_live_stage_entities(stg)
	var phase := str(stg._stage_phase)

	if phase == "half_a" or phase == "half_b":
		_mode = "field"
		_phase_label = "ROUTE: %s > Mid > %s > Boss" % [
			"[AREA A]" if phase == "half_a" else "Area A",
			"[AREA B]" if phase == "half_b" else "Area B",
		]
		var half_d: Dictionary = stg._run_plan.get(phase, {})
		var raw_cells: Dictionary = half_d.get("cells", {})
		_keys_held = stg._get_keys_held()
		_keys_required = int(half_d.get("keys_required", 0))
		_cur_pos = stg._cur_grid_pos
		_total_rooms = raw_cells.size()
		_max_row = 6

		for k in raw_cells.keys():
			var pos: Vector2i = k
			var rc: Dictionary = raw_cells[k]
			_max_row = maxi(_max_row, pos.y)
			var is_vis := bool(rc.get("visited", false)) or (pos == _cur_pos)
			var is_disc := is_vis
			var nbs: Dictionary = rc.get("neighbors", {})
			if not is_disc:
				for dkey in nbs.keys():
					var nb_pos: Vector2i = nbs[dkey]
					if nb_pos == _cur_pos or bool((raw_cells.get(nb_pos, {}) as Dictionary).get("visited", false)):
						is_disc = true
						break
			if is_vis:
				_visited_count += 1
			if is_disc:
				_discovered_count += 1

			_cells[pos] = {
				"pos": pos,
				"discovered": is_disc,
				"visited": is_vis,
				"cleared": bool(rc.get("cleared", false)),
				"role": str(rc.get("role", "combat")),
				"room_id": str(rc.get("room_id", "")),
				"collision": str(rc.get("collision", "")),
				"rot_steps": int(rc.get("rot_steps", 0)),
				"neighbors": nbs.duplicate(),
				"gates": (rc.get("gates", {}) as Dictionary).duplicate(),
				"gates_unlocked": (rc.get("gates_unlocked", {}) as Dictionary).duplicate(),
				"gates_keys_inserted": (rc.get("gates_keys_inserted", {}) as Dictionary).duplicate(),
				"has_key": bool(rc.get("has_key", false)),
				"key_count": int(rc.get("key_count", 1 if bool(rc.get("has_key", false)) else 0)),
				"keys_collected": int(rc.get("keys_collected", 0)),
				"key_collected": bool(rc.get("key_collected", false)),
				"chest_spawned": bool(rc.get("chest_spawned", false)),
				"chest_opened": bool(rc.get("chest_opened", false)),
				"subtitle": "",
			}
		_selected_pos = _cur_pos if _cells.has(_cur_pos) else half_d.get("start_pos", Vector2i(2, 2))
	elif phase == "mid":
		_mode = "mid"
		_phase_label = "INTERMISSION AREA"
		_cur_pos = Vector2i(3, 3)
		_selected_pos = _cur_pos
		_max_row = 6
		_total_rooms = 1
		_visited_count = 1
		_discovered_count = 1
		var mr: Dictionary = stg._run_plan.get("mid_room", {})
		_cells[_cur_pos] = {
			"pos": _cur_pos,
			"discovered": true,
			"visited": true,
			"cleared": bool(mr.get("cleared", false)),
			"role": "mid",
			"room_id": str(mr.get("id", "s%se_ia1" % stg.area_code)),
			"collision": str(mr.get("collision", "")),
			"rot_steps": 0,
			"neighbors": {"N": Vector2i(3, 2)},
			"gates": {"N": "gate"},
			"gates_unlocked": {"N": bool(mr.get("cleared", false))},
			"gates_keys_inserted": {},
			"has_key": false, "key_count": 0, "keys_collected": 0, "key_collected": false,
			"chest_spawned": false, "chest_opened": false,
			"subtitle": "Midway Safe / Ambush Sector",
		}
	else:
		_mode = "boss"
		_phase_label = "BOSS ARENA"
		_cur_pos = Vector2i(3, 2)
		_selected_pos = _cur_pos
		_max_row = 6
		_total_rooms = 1
		_visited_count = 1
		_discovered_count = 1
		var br: Dictionary = stg._run_plan.get("boss_room", {})
		_cells[_cur_pos] = {
			"pos": _cur_pos,
			"discovered": true,
			"visited": true,
			"cleared": stg._active_enemies.is_empty(),
			"role": "boss",
			"room_id": str(br.get("id", "s%sz_na1" % stg.area_code)),
			"collision": str(br.get("collision", "")),
			"rot_steps": 0,
			"neighbors": {},
			"gates": {},
			"gates_unlocked": {},
			"gates_keys_inserted": {},
			"has_key": false, "key_count": 0, "keys_collected": 0, "key_collected": false,
			"chest_spawned": false, "chest_opened": false,
			"subtitle": "Boss Climax Arena",
		}


func _load_tower_map(stg: EternalTowerStage) -> void:
	_mode = "tower"
	_area_name = "Eternal Tower"
	_snapshot_live_stage_entities(stg)
	var fl := int(stg.current_floor)
	var is_summit := fl >= EternalTowerStage.MAX_FLOOR
	var is_boss := is_summit or (fl % 10 == 0)
	_phase_label = "FLOOR %dF / %dF" % [fl, EternalTowerStage.MAX_FLOOR]
	_max_row = 6

	if is_boss:
		_cur_pos = Vector2i(3, 2)
		_selected_pos = _cur_pos
		_total_rooms = 1
		_visited_count = 1
		_discovered_count = 1
		_cells[_cur_pos] = {
			"pos": _cur_pos,
			"discovered": true,
			"visited": true,
			"cleared": stg._active_enemies.is_empty(),
			"role": "boss",
			"room_id": "s087_na1" if is_summit else "s08e_ib1",
			"collision": "",
			"rot_steps": 0,
			"neighbors": {},
			"gates": {},
			"gates_unlocked": {},
			"gates_keys_inserted": {},
			"has_key": false, "key_count": 0, "keys_collected": 0, "key_collected": false,
			"chest_spawned": false, "chest_opened": false,
			"subtitle": "101F Summit" if is_summit else "%dF Mother Encounter" % fl,
		}
		return

	var sub_idx := clampi(int(stg.current_sub_room), 0, EternalTowerStage.ROOMS_PER_FLOOR - 1)
	_total_rooms = EternalTowerStage.ROOMS_PER_FLOOR
	_cur_pos = Vector2i(sub_idx, 3)
	_selected_pos = _cur_pos
	for gx in range(EternalTowerStage.ROOMS_PER_FLOOR):
		var pos := Vector2i(gx, 3)
		var is_vis := gx <= sub_idx
		var is_disc := gx <= mini(EternalTowerStage.ROOMS_PER_FLOOR - 1, sub_idx + 1)
		if is_vis:
			_visited_count += 1
		if is_disc:
			_discovered_count += 1
		var nbs := {}
		var gates := {}
		var unlocked := {}
		if gx > 0:
			nbs["W"] = Vector2i(gx - 1, 3)
			gates["W"] = "none"
			unlocked["W"] = true
		if gx < EternalTowerStage.ROOMS_PER_FLOOR - 1:
			nbs["E"] = Vector2i(gx + 1, 3)
			gates["E"] = "gate"
			unlocked["E"] = (gx < sub_idx) or (gx == sub_idx and stg._active_enemies.is_empty())
		_cells[pos] = {
			"pos": pos,
			"discovered": is_disc,
			"visited": is_vis,
			"cleared": (gx < sub_idx) or (gx == sub_idx and stg._active_enemies.is_empty()),
			"role": "start" if gx == 0 else ("gate" if gx == EternalTowerStage.ROOMS_PER_FLOOR - 1 else "combat"),
			"room_id": "%dF Room %d/%d" % [fl, gx + 1, EternalTowerStage.ROOMS_PER_FLOOR],
			"collision": "",
			"rot_steps": 0,
			"neighbors": nbs,
			"gates": gates,
			"gates_unlocked": unlocked,
			"gates_keys_inserted": {},
			"has_key": false, "key_count": 0, "keys_collected": 0, "key_collected": false,
			"chest_spawned": false, "chest_opened": false,
			"subtitle": "Tower Floor %dF Sector %d" % [fl, gx + 1],
		}


func _load_city_map(stg: DaironCityStage) -> void:
	_mode = "city"
	_area_name = "Dairon City"
	_phase_label = "CITY DISTRICTS  •  %s" % str(stg._current_title).to_upper()
	_stage_col = stg.collision
	_max_row = 6
	var ch := GameState.get_active_character()
	var sewer_open := ch != null and QuestManager.is_sewer_unlocked(ch)
	var districts := [
		{"pos": Vector2i(3, 1), "id": "s00e_sa3", "name": "Teleporter Room", "role": "gate", "unlocked": true, "nbs": {"S": Vector2i(3, 2)}, "sub": "Planetary Warp & Story Missions"},
		{"pos": Vector2i(3, 2), "id": "s00e_sa2", "name": "Main Gate & Guild", "role": "combat", "unlocked": true, "nbs": {"N": Vector2i(3, 1), "S": Vector2i(3, 3)}, "sub": "Guild Quest Counter & Shop"},
		{"pos": Vector2i(3, 3), "id": "s00e_sa1", "name": "Main Plaza", "role": "start", "unlocked": true, "nbs": {"N": Vector2i(3, 2), "W": Vector2i(2, 3)}, "sub": "Mayor Dairon, Bakery & Hub"},
		{"pos": Vector2i(2, 3), "id": "s00e_sa4", "name": "Underground Sewer", "role": "treasure" if sewer_open else "city_locked", "unlocked": sewer_open, "nbs": {"E": Vector2i(3, 3)}, "sub": "Password Terminal (Ch.3+)" if sewer_open else "Locked until Ch.3 Progress"},
	]
	_total_rooms = districts.size()
	_cur_pos = Vector2i(3, 3)
	for d in districts:
		var pos: Vector2i = d["pos"]
		var rid := str(d["id"])
		var col_path := "res://assets/collision/%s.collision.json" % rid
		if rid == stg._current_room:
			_cur_pos = pos
		var is_open := bool(d["unlocked"])
		if is_open:
			_visited_count += 1
		_discovered_count += 1
		var nbs: Dictionary = d["nbs"]
		var gates := {}
		var unlocked_d := {}
		for dk in nbs.keys():
			gates[dk] = "none" if is_open else "gate"
			unlocked_d[dk] = is_open
		_cells[pos] = {
			"pos": pos,
			"discovered": true,
			"visited": is_open,
			"cleared": is_open,
			"role": str(d["role"]),
			"room_id": "%s (%s)" % [str(d["name"]), rid],
			"collision": col_path,
			"rot_steps": 0,
			"neighbors": nbs,
			"gates": gates,
			"gates_unlocked": unlocked_d,
			"gates_keys_inserted": {},
			"has_key": false, "key_count": 0, "keys_collected": 0, "key_collected": false,
			"chest_spawned": false, "chest_opened": false,
			"subtitle": str(d["sub"]),
		}
	_selected_pos = _cur_pos


func _select_cell(pos: Vector2i, emit_signal_flag: bool = true) -> bool:
	if not _cells.has(pos):
		return false
	var c: Dictionary = _cells[pos]
	if not bool(c.get("discovered", false)):
		return false
	_selected_pos = pos
	_ensure_row_visible(pos.y)
	_update_scroll_buttons()
	_update_info_panel()
	_redraw_all()
	if emit_signal_flag:
		cell_selected.emit(pos)
	return true


func select_current_room() -> void:
	_select_cell(_cur_pos, false)


func move_cursor(delta: Vector2i) -> bool:
	if delta == Vector2i.ZERO or _cells.is_empty():
		return false

	# 1. Exact step along axis (checking up to 6 tiles across a gap on the same row/col)
	for step in range(1, 7):
		var cand := _selected_pos + delta * step
		if _cells.has(cand) and bool((_cells[cand] as Dictionary).get("discovered", false)):
			return _select_cell(cand, false)

	# 2. Best discovered cell in the half-plane of `delta`
	var best_pos := Vector2i(-99, -99)
	var best_score := INF
	var delta_v := Vector2(delta.x, delta.y)
	for k in _cells.keys():
		var p: Vector2i = k
		if p == _selected_pos:
			continue
		var c: Dictionary = _cells[p]
		if not bool(c.get("discovered", false)):
			continue
		var dv := Vector2(p.x - _selected_pos.x, p.y - _selected_pos.y)
		var forward := dv.dot(delta_v)
		if forward <= 0.0:
			continue
		var perp := absf(dv.x) if delta.y != 0 else absf(dv.y)
		var score := perp * 10.0 + forward
		if score < best_score:
			best_score = score
			best_pos = p

	if best_pos.x != -99:
		return _select_cell(best_pos, false)
	return false


func _scroll_rows(delta: int) -> void:
	var max_off := maxi(0, _max_row - (VISIBLE_ROWS - 1))
	var next_off := clampi(_row_offset + delta, 0, max_off)
	if next_off != _row_offset:
		_row_offset = next_off
		_update_scroll_buttons()
		_redraw_all()


func _ensure_row_visible(gy: int) -> void:
	var max_off := maxi(0, _max_row - (VISIBLE_ROWS - 1))
	if gy < _row_offset:
		_row_offset = clampi(gy, 0, max_off)
	elif gy >= _row_offset + VISIBLE_ROWS:
		_row_offset = clampi(gy - VISIBLE_ROWS + 1, 0, max_off)


func _update_scroll_buttons() -> void:
	var max_off := maxi(0, _max_row - (VISIBLE_ROWS - 1))
	if _up_btn != null:
		_up_btn.disabled = (_row_offset <= 0)
		_up_btn.visible = max_off > 0
	if _down_btn != null:
		_down_btn.disabled = (_row_offset >= max_off)
		_down_btn.visible = max_off > 0


func _update_info_panel() -> void:
	if _phase_lbl != null:
		_phase_lbl.text = _phase_label
	if _rooms_lbl != null:
		_rooms_lbl.text = "Visited: %d/%d" % [_visited_count, maxi(1, _total_rooms)]
	if _key_val_lbl != null:
		_key_val_lbl.text = "x %d" % _keys_held

	var coord := "%s%d" % [COL_LETTERS[clampi(_selected_pos.x, 0, 6)], _selected_pos.y + 1]
	var cell: Dictionary = _cells.get(_selected_pos, {})
	if cell.is_empty():
		_info_title_lbl.text = "%s  //  EMPTY" % coord
		_info_role_lbl.text = "No room mapped"
		_info_detail_lbl.text = ""
		return

	var visited := bool(cell.get("visited", false))
	var is_cur := (_selected_pos == _cur_pos)
	var rid := str(cell.get("room_id", ""))
	if not visited:
		_info_title_lbl.text = "%s  //  UNEXPLORED" % coord
		_info_role_lbl.text = "Adjacent Sector (Fog)"
		_info_detail_lbl.text = "Enter doorway to reveal room layout and gates."
		return

	_info_title_lbl.text = "%s  //  %s%s" % [coord, rid, "  [YOU]" if is_cur else ""]

	var role := str(cell.get("role", "combat"))
	var cleared := bool(cell.get("cleared", false))
	var role_name := "Combat Sector"
	match role:
		"start": role_name = "Start / Return Zone"
		"gate": role_name = "Gate / Area Warp"
		"treasure": role_name = "Treasure Room"
		"boss": role_name = "Boss Climax"
		"mid": role_name = "Intermission"
		"city_locked": role_name = "Locked District"
	var state_tag := "CLEARED" if cleared else "ACTIVE"
	if role == "start" or role == "city_locked":
		state_tag = "SAFE" if role == "start" else "LOCKED"
	_info_role_lbl.text = "%s  •  %s" % [role_name, state_tag]

	var notes: PackedStringArray = PackedStringArray()
	var sub := str(cell.get("subtitle", ""))
	if not sub.is_empty():
		notes.append(sub)

	var nbs: Dictionary = cell.get("neighbors", {})
	var gates: Dictionary = cell.get("gates", {})
	var unlocked_d: Dictionary = cell.get("gates_unlocked", {})
	var exit_tags: PackedStringArray = PackedStringArray()
	for dk in ["N", "E", "S", "W"]:
		if not nbs.has(dk):
			continue
		var gtype := str(gates.get(dk, "none"))
		var is_open := bool(unlocked_d.get(dk, gtype == "none"))
		if is_open:
			exit_tags.append(dk)
		elif gtype == "double_key_gate":
			exit_tags.append("%s[2xKey]" % dk)
		elif gtype == "key_gate":
			exit_tags.append("%s[Key]" % dk)
		else:
			exit_tags.append("%s[Gate]" % dk)
	if not exit_tags.is_empty():
		notes.append("Exits: " + " ".join(exit_tags))

	var kcnt := int(cell.get("key_count", 1 if bool(cell.get("has_key", false)) else 0))
	var kcol := int(cell.get("keys_collected", 0))
	if bool(cell.get("has_key", false)) and not bool(cell.get("key_collected", false)) and kcol < kcnt:
		notes.append("Uncollected Key (%d)" % maxi(1, kcnt - kcol))
	if bool(cell.get("chest_spawned", false)) and not bool(cell.get("chest_opened", false)):
		notes.append("Unopened Chest")
	if is_cur and not _live_enemies.is_empty():
		notes.append("Hostiles Remaining: %d" % _live_enemies.size())

	_info_detail_lbl.text = "  |  ".join(notes)


func _get_cached_collision(path: String, rot_steps: int) -> PSZCollision:
	if path.is_empty():
		return null
	var key := "%s|%d" % [path, posmod(rot_steps, 4)]
	if _col_cache.has(key):
		return _col_cache[key] as PSZCollision
	var col := PSZCollision.new()
	if col.load_from_json(path, rot_steps):
		_col_cache[key] = col
		return col
	return null


func _redraw_all() -> void:
	if _grid_canvas != null:
		_grid_canvas.queue_redraw()
	if _preview_canvas != null:
		_preview_canvas.queue_redraw()


func get_visited_count() -> int:
	return _visited_count


func get_discovered_count() -> int:
	return _discovered_count


func get_selected_summary() -> Dictionary:
	return {
		"mode": _mode,
		"area_name": _area_name,
		"phase_label": _phase_label,
		"cur_pos": _cur_pos,
		"selected_pos": _selected_pos,
		"keys_held": _keys_held,
		"visited_count": _visited_count,
		"discovered_count": _discovered_count,
		"total_rooms": _total_rooms,
		"info_title": _info_title_lbl.text if _info_title_lbl != null else "",
	}
