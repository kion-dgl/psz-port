class_name EternalTowerStage
extends PSZAreaStage
## 1:1 101-Floor Eternal Tower Controller (scene/08/0..7 + ov030 Heaven's Mother at 101F).
## Cycles authentic tower rooms s080..s086 across floors 1F..100F, spawns Bosses every 10th floor,
## and culminates at 101F (s087_na1) against Heaven's Mother -> Ending Sequence (ov006)!

var current_floor: int = 1
var current_sub_room: int = 0
const MAX_FLOOR := 101
const ROOMS_PER_FLOOR := 7

var _tower_rooms: Array = []
var _mother_boss_room: Dictionary = {}
var _summit_room: Dictionary = {}


func _ready() -> void:
	area_code = "08"
	super._ready()


func _build_room_sequence(_seed_override: int = 0, _settings_override: Dictionary = {}) -> void:
	room_sequence.clear()
	_tower_rooms.clear()
	_mother_boss_room = {}
	var all_r: Array = area_info.get("all_rooms", [])
	for r in all_r:
		var rid := str((r as Dictionary).get("id", ""))
		if rid == "s087_na1":
			_summit_room = r
		elif rid == "s08e_ib1" or rid == "s08e_ib0":
			_mother_boss_room = r
		else:
			_tower_rooms.append(r)
	_tower_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	if _tower_rooms.is_empty() and not all_r.is_empty():
		_tower_rooms = all_r.duplicate()
	if _mother_boss_room.is_empty() and not _tower_rooms.is_empty():
		_mother_boss_room = _tower_rooms[0]
	if _summit_room.is_empty() and not _tower_rooms.is_empty():
		_summit_room = _tower_rooms[0]
	room_sequence = _tower_rooms.duplicate()


static func roll_10th_floor_mother_id(floor_num: int) -> String:
	# Authentic Retail group_f1.rel s08e_ib1 (1:1:1 equal-weight Mother roll)
	var prng := PSZRetailPRNG.new(floor_num * 7919 + 101)
	var gen := PSZEnemyGenerator.generate_retail_enemies([{"room_id": "s08e_ib1", "flags51": 0}], prng, "f1", 1, false, 0)
	var rw_list: Array = gen.get("per_room_waves", {}).get(0, [])
	if not rw_list.is_empty():
		var slugs: Array = (rw_list[0] as Dictionary).get("species_slugs", [])
		if not slugs.is_empty():
			return str(slugs[0])
	var mother_cycle: Array[String] = ["mother_sword", "mother_gun", "mother_tech"]
	return mother_cycle[maxi(0, (floor_num / 10) - 1) % mother_cycle.size()]


func _get_tower_scale_ratios(is_boss_floor: bool) -> Dictionary:
	var ts: Dictionary = GameState.db.tower_scaling
	var rows: Array = ts.get("boss_rows" if is_boss_floor else "normal_rows", [])
	if rows.is_empty():
		var f := 1.0 + float(current_floor - 1) * 0.025
		return {"hp": f, "atp": f, "dfp": f, "exp": f}
	var div_n := maxi(1, int(ts.get("floor_divisor", 10)))
	var idx := clampi(current_floor / div_n, 0, rows.size() - 1)
	var row: Array = rows[idx]
	return {
		"hp": maxf(0.5, float(row[0]) / 100.0) if row.size() > 0 else 1.0,
		"atp": maxf(0.5, float(row[1]) / 100.0) if row.size() > 1 else 1.0,
		"dfp": maxf(0.5, float(row[2]) / 100.0) if row.size() > 2 else 1.0,
		"exp": maxf(0.5, float(row[6]) / 100.0) if row.size() > 6 else 1.0,
	}


func _load_room(_idx: int, _entry_dir: String = "") -> void:
	var ch := GameState.get_active_character()
	if ch != null and current_floor > ch.tower_best_floor:
		ch.tower_best_floor = current_floor
		GameState.save_characters()

	for c in _room_root.get_children():
		c.queue_free()
	for c in _entities_root.get_children():
		c.queue_free()
	_active_enemies.clear()
	_drops.clear()
	_room_portals.clear()
	_cur_cell = {}
	_exit_portal = null
	_portal_unlocked = false
	_active_boss = null
	_boss_bar_panel.visible = false
	_portal_grace_timer = 0.85
	_partner_revives_remaining = 3
	_defeat_sequence_active = false

	var is_summit := (current_floor >= MAX_FLOOR)
	var is_boss_floor := is_summit or (current_floor % 10 == 0)
	in_boss_room = is_boss_floor
	if is_boss_floor:
		current_sub_room = 0

	var rm: Dictionary = _summit_room if is_summit else (_mother_boss_room if is_boss_floor else _tower_rooms[(current_floor - 1 + current_sub_room) % _tower_rooms.size()])
	var room_id := str(rm.get("id", "s081_ga1"))

	collision.load_from_json(str(rm.get("collision", "")))
	var glb_path := str(rm.get("glb", ""))
	var inst := PSZAssetLoader.instantiate_model(glb_path)
	if inst != null:
		_room_root.add_child(inst)
	PSZStageUVAnimator.attach_to_room(_room_root, room_id)

	var spawn := collision.get_spawn_center() if collision.valid else Vector3.ZERO
	player.position = Vector3(spawn.x, 0.0, collision.max_bounds.y - 2.0) if collision.valid else Vector3(0, 0, 5)
	if collision.valid:
		var wp := collision.find_nearest_walkable(Vector2(player.position.x, player.position.z))
		player.position = Vector3(wp.x, 0.0, wp.y)
	camera.attach_target(player)

	var tag := "101F SUMMIT" if is_summit else (("%dF / 101F" % current_floor) if is_boss_floor else ("%dF-%d / 101F" % [current_floor, current_sub_room + 1]))
	hud.set_area_header("ETERNAL TOWER %s" % tag)
	stage_objects.populate_room(room_id, "08", collision, 0, not is_boss_floor, true, false, current_floor * 131 + current_sub_room, 0, is_boss_floor, false)
	if stage_objects.has_player_spawn:
		player.position = stage_objects.player_spawn_point
		player.rotation.y = 0.0
		camera.attach_target(player)
	elif collision.valid:
		var wp_s := collision.find_nearest_walkable(Vector2(spawn.x, collision.max_bounds.y - 2.0))
		player.position = Vector3(wp_s.x, 0.0, wp_s.y)
		player.rotation.y = 0.0
		camera.attach_target(player)

	var diff_m := GameState.get_difficulty_multiplier()
	# Retail FUN_020831a0 / ov023: 101F Heaven's Mother uses normal_rows; 10th-floor Mothers use boss_rows
	var ratios := _get_tower_scale_ratios(is_boss_floor and not is_summit)
	if is_boss_floor:
		# Authentic retail Eternal Tower boss cadence:
		#   Every 10th floor (10F..100F): s08e_ib1 rolling 1:1:1 Blade / Shot / Force Mother from group_f1.rel
		#   101F Summit (s087_na1): Heaven's Mother (ov023 mother #57, scaled via normal_rows)
		var bid: String = "mother" if is_summit else roll_10th_floor_mother_id(current_floor)
		var binfo := GameState.db.get_enemy(bid).duplicate()
		if is_summit and binfo.is_empty():
			binfo = GameState.db.get_enemy("boss_mother").duplicate()
		if is_summit:
			binfo["name"] = "Heaven's Mother"
			binfo["is_boss"] = true
		var boss := PSZBoss.new()
		var bp := collision.find_nearest_walkable(Vector2(spawn.x, spawn.z - 3.5)) if collision.valid else Vector2(0, -3.5)
		boss.position = Vector3(bp.x, 0.0, bp.y)
		_entities_root.add_child(boss)
		boss.setup(binfo, collision, player, diff_m)
		boss.max_hp = maxi(20, int(round(float(boss.max_hp) * float(ratios["hp"]))))
		boss.hp = boss.max_hp
		boss.atp = maxi(10, int(round(float(boss.atp) * float(ratios["atp"]))))
		boss.dfp = maxi(1, int(round(float(boss.dfp) * float(ratios["dfp"]))))
		boss.exp_reward = maxi(10, int(round(float(boss.exp_reward) * float(ratios["exp"]))))
		boss._refresh_label()
		boss.defeated.connect(_on_enemy_defeated)
		boss.boss_announcement.connect(func(msg: String): hud.show_message(msg, 2.5))
		boss.minion_spawn_requested.connect(_on_boss_minion_spawn)
		_active_enemies.append(boss)
		_active_boss = boss
		_boss_bar_panel.visible = true
		_boss_bar_lbl.text = "%s (%dF)" % [str(binfo.get("name", "Boss")).to_upper(), current_floor]
		_boss_bar.max_value = boss.max_hp
		_boss_bar.value = boss.hp
	else:
		var pool := ["lizard", "lion", "frog", "roc", "wolf", "gorilla", "mole", "armadillo", "shrimp", "orangutan", "shooter", "tank", "swordman", "booma", "jigobooma"]
		for i in range(3):
			var eid: String = pool[(current_floor * ROOMS_PER_FLOOR + current_sub_room + i) % pool.size()]
			var einfo := GameState.db.get_enemy(eid)
			if einfo.is_empty():
				continue
			var ang := float(i) * TAU / 3.0
			var pt := collision.find_nearest_walkable(Vector2(spawn.x + cos(ang) * 4.0, spawn.z + sin(ang) * 4.0)) if collision.valid else Vector2(cos(ang) * 4.0, sin(ang) * 4.0)
			var en := PSZEnemy.new()
			en.position = Vector3(pt.x, 0.0, pt.y)
			_entities_root.add_child(en)
			en.setup(einfo, collision, player, diff_m)
			en.max_hp = maxi(10, int(round(float(en.max_hp) * float(ratios["hp"]))))
			en.hp = en.max_hp
			en.atp = maxi(5, int(round(float(en.atp) * float(ratios["atp"]))))
			en.dfp = maxi(1, int(round(float(en.dfp) * float(ratios["dfp"]))))
			en.exp_reward = maxi(5, int(round(float(en.exp_reward) * float(ratios["exp"]))))
			en._refresh_label()
			en.defeated.connect(_on_enemy_defeated)
			_active_enemies.append(en)

	var pp := collision.get_door_point("N", 2.4) if collision.valid else Vector2(0.0, -10.0)
	var portal_pos := Vector3(pp.x, 0.0, pp.y)
	if is_boss_floor and stage_objects != null:
		if is_summit and stage_objects.has_boss_telepipe:
			portal_pos = stage_objects.boss_telepipe_point
		elif not is_summit:
			for dw in stage_objects.decorative_warps:
				if is_instance_valid(dw) and str(dw.get_meta("warp_kind", dw.name)) == "AREAWARP":
					portal_pos = dw.position
					break
	var wlbl := "101F VICTORY WARP" if is_summit else (("WARP -> %dF-%d" % [current_floor, current_sub_room + 2]) if (not is_boss_floor and current_sub_room + 1 < ROOMS_PER_FLOOR) else ("WARP -> %dF" % (current_floor + 1)))
	_exit_portal = _add_portal_node(portal_pos, "warp", "N", Vector2i(-1, -1), wlbl)
	if _active_enemies.is_empty():
		_unlock_portal(false)


func _trigger_interact() -> void:
	if not player.controls_enabled:
		return
	for dnode in _drops.duplicate():
		if is_instance_valid(dnode) and player.position.distance_to(dnode.position) < 2.0:
			super._trigger_interact()
			return
	if stage_objects != null and stage_objects.try_open_nearby_chest(player.position, 2.5):
		return
	if _portal_unlocked and _exit_portal != null and player.position.distance_to(_exit_portal.position) < 2.8:
		if current_floor >= MAX_FLOOR:
			GameState.save_characters()
			get_tree().change_scene_to_file("res://scenes/frontend/ending_sequence.tscn")
		elif (current_floor % 10 != 0) and current_sub_room + 1 < ROOMS_PER_FLOOR:
			current_sub_room += 1
			_load_room(0)
		else:
			current_sub_room = 0
			current_floor += 1
			_load_room(0)
