class_name PSZEnemySpeciesAI
extends RefCounted
## Dedicated Field Enemy Species AI Controller covering all ov023..ov030 families (56 enemy IDs).
## Drives species-specific movement patterns, frontal cones, elemental attacks, VFX bursts/projectiles,
## burrow/flight/combo/stride sub-states, and authentic NSBCA clip playback via enemy.play_named_clip().

const SPECIES_IDS := [
	"lizard", "vulture", "snake", "snake_rare", "lion", "lion_rare", "hyena", "hyena_rare",
	"frog", "frog_rare", "seal", "seal_rare", "roc", "roc_rare",
	"rabbit", "rabbit_rare", "deer", "wolf", "gorilla", "gorilla_rare", "gorilla_female",
	"mole", "bat", "bat_blue", "tiger", "armadillo", "armadillo_rare",
	"shrimp", "shrimp_rare", "frog_bomb", "quad", "quad_rare", "orangutan", "orangutan_rare",
	"shooter", "shooter_leader", "board", "board_green", "board_blue", "tank", "tank_rare",
	"circle", "circle_black", "leg", "leg_black", "lower", "lower_black",
	"swordman", "swordman_b", "swordman_rare", "swordman_rare_b",
	"rappy", "rappy_blue", "rappy_red", "booma", "jigobooma",
]

var enemy = null
var _state: String = "chase"
var _timer: float = 0.0
var _special_cd: float = 0.95
var _action_kind: String = ""
var _hit_applied: bool = false
var _atk_windows: Array = []
var _hit_windows_fired: Dictionary = {}
var _fx_windows_fired: Dictionary = {}
var _lunge_dir: Vector3 = Vector3.FORWARD
var _clip_dur: float = 0.75
var _combo_step: int = 0
var _is_burrowed: bool = false


static func supports_species(eid: String) -> bool:
	return eid in SPECIES_IDS


func attach(p_enemy) -> void:
	enemy = p_enemy
	_state = "chase"
	_timer = 0.0
	_special_cd = randf_range(0.55, 1.15)
	_action_kind = ""
	_hit_applied = false
	_combo_step = 0
	_is_burrowed = false


func _face(dir: Vector3, delta: float, rate: float = 10.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	enemy.rotation.y = lerp_angle(enemy.rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * rate))


func _step_pos(dir: Vector3, speed: float, delta: float) -> void:
	var nxt: Vector3 = enemy.position + dir * speed * delta
	enemy.position = enemy.collision.resolve_move(enemy.position, nxt) if enemy.collision != null else nxt


func is_invulnerable() -> bool:
	return _is_burrowed


func _prepare_atk_windows(clip_name: String, speed: float = 1.20) -> float:
	_hit_applied = false
	_hit_windows_fired.clear()
	_fx_windows_fired.clear()
	var dur: float = enemy.play_named_clip(clip_name, true, speed)
	_atk_windows = enemy.get_clip_active_windows(enemy._active_atk_clip if not enemy._active_atk_clip.is_empty() else clip_name)
	return dur


func _first_hit_start_frac(fallback: float = 0.42) -> float:
	if _atk_windows.is_empty():
		return fallback
	return float((_atk_windows[0] as Dictionary).get("start_frac", fallback))


func _step_active_melee_windows(
	prog: float,
	to_p: Vector3,
	reach: float,
	min_dot: float,
	mult: float,
	elem: String = "",
	status_eff: String = "",
	fx_burst: String = ""
) -> void:
	var wins := _atk_windows if not _atk_windows.is_empty() else [{"start_frac": 0.42, "end_frac": 0.62}]
	for wi in range(wins.size()):
		var w: Dictionary = wins[wi]
		var sf := float(w.get("start_frac", 0.42))
		var ef := float(w.get("end_frac", 0.62))
		if prog >= sf:
			if not fx_burst.is_empty() and not _fx_windows_fired.has(wi):
				_fx_windows_fired[wi] = true
				_burst(0.75, fx_burst, 0.36, 1.0)
			if prog <= ef and not _hit_windows_fired.has(wi) and enemy.can_hit_player_melee(reach, min_dot):
				_hit_windows_fired[wi] = true
				_hit_applied = true
				_deal_melee(to_p, reach, min_dot, mult, elem, status_eff)


func _in_frontal_cone(_to_p: Vector3, reach: float, min_dot: float = 0.15) -> bool:
	if enemy == null:
		return false
	return enemy.can_hit_player_melee(reach, min_dot)


func _burst(pos_y: float, fx_path: String, dur: float = 0.40, sc: float = 1.0) -> void:
	var par: Node3D = enemy.get_parent() as Node3D
	if par != null and PSZAssetLoader.exists(fx_path):
		PSZVFX.spawn_glb_burst(par, enemy.position + Vector3(0.0, pos_y, 0.0), fx_path, dur, sc)


func _deal_melee(to_p: Vector3, reach: float, min_dot: float, mult: float, elem: String = "", status_eff: String = "") -> void:
	var p: PSZPlayer = enemy.target_player
	if p == null or not is_instance_valid(p):
		return
	if _in_frontal_cone(to_p, reach, min_dot):
		p.take_damage(maxi(1, int(round(float(enemy.get_effective_atp()) * mult))), elem, enemy.ata, status_eff)


func _fire_proj(aim: Vector3, col: Color, mult: float, elem: String = "", status_eff: String = "", fx_glb: String = PSZVFX.FX_BULLET, dur: float = 0.28, hit_rad: float = 2.2) -> void:
	var wall_blk: bool = enemy.collision != null and enemy.collision.valid and enemy.target_player != null and (enemy.collision.raycast_wall(enemy.position + Vector3.UP * 0.7, aim + Vector3.UP * 0.7).get("blocked", false) == true)
	if wall_blk:
		return
	var par: Node3D = enemy.get_parent() as Node3D
	var en_wr: WeakRef = weakref(enemy)
	var p_ref: PSZPlayer = enemy.target_player
	var e_ata: int = enemy.ata
	var dmg_v: int = maxi(1, int(round(float(enemy.get_effective_atp()) * mult)))
	var fx_path := fx_glb if PSZAssetLoader.exists(fx_glb) else PSZVFX.FX_BULLET
	PSZVFX.spawn_projectile(par, enemy.position + Vector3(0.0, 0.9, 0.0), aim, col, func():
		var en: Node3D = en_wr.get_ref() as Node3D
		if en != null and not bool(en.get("_dead")) and is_instance_valid(p_ref) and p_ref.position.distance_to(aim) < hit_rad:
			p_ref.take_damage(dmg_v, elem, e_ata, status_eff)
	, fx_path, dur)


func _begin_action(kind: String, windup_s: float, clip_name: String, dir: Vector3) -> void:
	_state = "windup"
	_action_kind = kind
	_timer = windup_s
	_hit_applied = false
	_hit_windows_fired.clear()
	_fx_windows_fired.clear()
	_lunge_dir = dir
	if not clip_name.is_empty():
		enemy._cur_clip = ""
		_clip_dur = enemy.play_named_clip(clip_name, false, 1.0)
	enemy._play_clip("clip_idle", false, 1.0)


func tick(delta: float, to_p: Vector3, dist: float) -> bool:
	if enemy == null or enemy.target_player == null:
		return false
	_special_cd = maxf(0.0, _special_cd - delta)
	var dir := (Vector3(to_p.x, 0.0, to_p.z).normalized()) if dist > 0.01 else Vector3.FORWARD

	match enemy.enemy_id:
		"lizard":
			return _tick_lizard(delta, to_p, dist, dir)
		"vulture":
			return _tick_vulture(delta, to_p, dist, dir)
		"snake", "snake_rare":
			return _tick_snake(delta, to_p, dist, dir)
		"lion", "lion_rare":
			return _tick_lion(delta, to_p, dist, dir)
		"hyena", "hyena_rare":
			return _tick_hyena(delta, to_p, dist, dir)
		"frog", "frog_rare":
			return _tick_frog(delta, to_p, dist, dir)
		"seal", "seal_rare":
			return _tick_seal(delta, to_p, dist, dir)
		"roc", "roc_rare":
			return _tick_roc(delta, to_p, dist, dir)
		"rabbit", "rabbit_rare":
			return _tick_rabbit(delta, to_p, dist, dir)
		"deer":
			return _tick_deer(delta, to_p, dist, dir)
		"wolf":
			return _tick_wolf(delta, to_p, dist, dir)
		"gorilla", "gorilla_rare", "gorilla_female":
			return _tick_gorilla(delta, to_p, dist, dir)
		"mole":
			return _tick_mole(delta, to_p, dist, dir)
		"bat", "bat_blue":
			return _tick_bat(delta, to_p, dist, dir)
		"tiger":
			return _tick_tiger(delta, to_p, dist, dir)
		"armadillo", "armadillo_rare":
			return _tick_armadillo_species(delta, to_p, dist, dir)
		"shrimp", "shrimp_rare":
			return _tick_shrimp(delta, to_p, dist, dir)
		"frog_bomb":
			return _tick_frog_bomb(delta, to_p, dist, dir)
		"quad", "quad_rare":
			return _tick_quad(delta, to_p, dist, dir)
		"orangutan", "orangutan_rare":
			return _tick_orangutan(delta, to_p, dist, dir)
		"shooter", "shooter_leader":
			return _tick_shooter(delta, to_p, dist, dir)
		"board", "board_green", "board_blue":
			return _tick_board(delta, to_p, dist, dir)
		"tank", "tank_rare":
			return _tick_tank(delta, to_p, dist, dir)
		"circle", "circle_black":
			return _tick_circle(delta, to_p, dist, dir)
		"leg", "leg_black", "lower", "lower_black":
			return _tick_leg_lower(delta, to_p, dist, dir)
		"swordman", "swordman_b", "swordman_rare", "swordman_rare_b":
			return _tick_swordman(delta, to_p, dist, dir)
		"rappy", "rappy_blue", "rappy_red":
			return _tick_rappy(delta, to_p, dist, dir)
		"booma", "jigobooma":
			return _tick_booma(delta, to_p, dist, dir)
	return false


func _finish_attack(rec_s: float = 0.65, cd_s: float = 1.35) -> void:
	if enemy._model_root != null:
		enemy._model_root.position.y = 0.0
	_state = "recover"
	_timer = rec_s
	enemy._attack_cd = cd_s
	enemy._strafe_sign = -enemy._strafe_sign if randf() < 0.5 else enemy._strafe_sign
	enemy._play_clip("clip_idle", false, 1.0)


func _tick_recover(delta: float, dir: Vector3, walk_spd: float, dist: float) -> void:
	_face(dir, delta, 6.0)
	_timer -= delta
	if enemy._has_side_walk and dist < 6.5:
		var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * enemy._strafe_sign
		_step_pos(side, walk_spd * 0.55, delta)
		enemy._play_clip("clip_walk_l" if enemy._strafe_sign > 0.0 else "clip_walk_r", false, 1.25)
	else:
		enemy._play_clip("clip_idle", false, 1.0)
	if _timer <= 0.0:
		_state = "chase"


func _run_melee_cycle(
	delta: float,
	to_p: Vector3,
	dist: float,
	dir: Vector3,
	walk_spd: float,
	atk_range: float,
	hit_range: float,
	lunge_spd: float,
	clip_name: String,
	mult: float,
	elem: String = "",
	status_eff: String = "",
	fx_burst: String = "",
	hop_height: float = 0.0,
	min_dot: float = 0.15
) -> void:
	match _state:
		"windup":
			_face(dir, delta, 11.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				_lunge_dir = (-enemy.global_transform.basis.z)
				_lunge_dir.y = 0.0
				_lunge_dir = _lunge_dir.normalized() if _lunge_dir.length_squared() > 0.01 else dir
				_clip_dur = _prepare_atk_windows(clip_name, 1.20)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if prog >= 0.16 and prog <= 0.55 and lunge_spd > 0.0:
				_step_pos(_lunge_dir, lunge_spd, delta)
				if hop_height > 0.0 and enemy._model_root != null:
					var arc := (prog - 0.16) / 0.39
					enemy._model_root.position.y = maxf(0.0, sin(arc * PI) * hop_height)
			elif enemy._model_root != null:
				enemy._model_root.position.y = lerpf(enemy._model_root.position.y, 0.0, minf(1.0, delta * 14.0))
			_step_active_melee_windows(prog, to_p, hit_range, min_dot, mult, elem, status_eff, fx_burst)
			if _timer <= 0.0:
				_finish_attack(randf_range(0.50, 0.80), randf_range(1.10, 1.65))
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if enemy._model_root != null:
				enemy._model_root.position.y = 0.0
			if dist <= atk_range and enemy._attack_cd <= 0.0:
				_begin_action("melee", 0.28, "", dir)
			elif dist < 24.0 and dist > enemy.hit_radius + 0.95:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.40)
			else:
				_face(dir, delta, 7.0)
				enemy._play_clip("clip_idle", false, 1.0)


func _tick_lizard(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov024 Ghowl: threat sprint -> leaping bite pounce
	var walk_spd: float = minf(enemy.move_speed, 2.75) * 1.15
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 8.5 and enemy._attack_cd <= 0.0:
		_special_cd = 3.2
		_action_kind = "leap_pounce"
		_begin_action("leap_pounce", 0.30, "s_001_tht", dir)
		return true
	var is_leap := (_action_kind == "leap_pounce")
	var clip := "s_001_atk"
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.3, enemy.hit_radius + 1.8, walk_spd * (2.25 if is_leap else 1.7), clip, 1.15 if is_leap else 1.0, "", "", PSZVFX.FX_ATK_SP, 0.65)
	if _state == "chase":
		_action_kind = ""
	return true


func _tick_vulture(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov024 Vulkure: hover strafe + wind shot / swoop dive
	var walk_spd: float = minf(enemy.move_speed, 2.5)
	match _state:
		"windup":
			_face(dir, delta, 10.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				_clip_dur = _prepare_atk_windows("s002_atk", 1.2)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if _action_kind == "swoop" and prog <= 0.55:
				_step_pos(dir, walk_spd * 2.1, delta)
			var sf_v := _first_hit_start_frac(0.42)
			if not _hit_applied and prog >= sf_v:
				_hit_applied = true
				if dist <= enemy.hit_radius + 2.4:
					_deal_melee(to_p, enemy.hit_radius + 2.4, 0.1, 1.05, "Fire")
				elif enemy.target_player != null:
					_fire_proj(enemy.target_player.position, Color(0.55, 0.95, 0.45), 0.90, "", "", PSZVFX.FX_TECH)
			if _timer <= 0.0:
				_finish_attack(0.65, 1.55)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist <= 13.5 and enemy._attack_cd <= 0.0:
				_action_kind = "swoop" if dist < 6.0 else "wind_shot"
				_begin_action(_action_kind, 0.30, "s002_stt", dir)
			elif dist > 9.5 and dist < 24.0:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.3)
			else:
				var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * enemy._strafe_sign
				_step_pos(side, walk_spd * 0.65, delta)
				_face(dir, delta, 8.0)
				enemy._play_clip("clip_walk", false, 1.2)
	return true


func _tick_snake(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov024 Garapython / Garahadan: coil strike + Poison/Heat spit
	var walk_spd: float = minf(enemy.move_speed, 2.35)
	var is_rare: bool = (enemy.enemy_id == "snake_rare")
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.5 and dist <= 12.0 and enemy._attack_cd <= 0.0:
		_special_cd = 3.8
		_action_kind = "spit"
		_begin_action("spit", 0.32, "m_003_atk2", dir)
		return true
	if _state == "attack" and _action_kind == "spit":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42) and enemy.target_player != null:
			_hit_applied = true
			_fire_proj(enemy.target_player.position, Color(1.0, 0.45, 0.2) if is_rare else Color(0.65, 0.25, 0.95), 0.95,
				"Fire" if is_rare else "Dark", "Burn" if is_rare else "Poison",
				PSZVFX.get_tech_primary_fx("tech_foie" if is_rare else "tech_megid"))
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.60, 1.50)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 1.85, enemy.hit_radius + 1.85, walk_spd * 1.1,
		"m_003_atk1" if _combo_step % 2 == 0 else "m_003_atk2", 1.10,
		"Fire" if is_rare else "", "Burn" if is_rare else "Poison")
	if _state == "recover":
		_combo_step += 1
	return true


func _tick_lion(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov024 Helion / Blaze Helion: pounce claw + Fire breath cone
	var walk_spd: float = minf(enemy.move_speed, 2.55)
	var is_rare: bool = (enemy.enemy_id == "lion_rare")
	var use_breath: bool = (_special_cd <= 0.0 and dist <= 7.5 and _state == "chase" and enemy._attack_cd <= 0.0)
	if use_breath:
		_special_cd = 3.6
		_action_kind = "breath"
		_begin_action("breath", 0.34, "b_004_atkb", dir)
		return true
	if _state == "attack" and _action_kind == "breath":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42):
			_hit_applied = true
			_burst(0.8, PSZVFX.get_tech_primary_fx("tech_foie", "Fire"), 0.50, 1.35)
			_deal_melee(to_p, enemy.hit_radius + 3.4, 0.25, 1.25 if is_rare else 1.15, "Fire", "Burn")
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.65, 1.55)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 1.8, enemy.hit_radius + 1.8, walk_spd * 1.3,
		"b_004_atk", 1.05, "Fire" if is_rare else "", "", PSZVFX.FX_ATK_SP)
	return true


func _tick_hyena(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov024 Grimble / Tormatible: strafe prowl + pounce bite
	var walk_spd: float = minf(enemy.move_speed, 2.75) * 1.15
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.25, enemy.hit_radius + 1.85, walk_spd * 2.1, "m005_atk", 1.05, "", "", "", 0.45)
	return true


func _tick_frog(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov025 Porel / Pomarr: hop pursuit + tongue whip / Ice water glob
	var walk_spd: float = minf(enemy.move_speed, 2.5) * 1.1
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 10.0 and enemy._attack_cd <= 0.0:
		_special_cd = 3.5
		_action_kind = "water_spit"
		_begin_action("water_spit", 0.30, "s_020_jmp", dir)
		return true
	if _state == "attack" and _action_kind == "water_spit":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42) and enemy.target_player != null:
			_hit_applied = true
			_fire_proj(enemy.target_player.position, Color(0.35, 0.78, 1.0), 0.95, "Ice", "Slow" if enemy.enemy_id == "frog_rare" else "", PSZVFX.get_tech_primary_fx("tech_barta", "Ice"))
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.60, 1.45)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.1, enemy.hit_radius + 1.8, walk_spd * 1.85, "s_020_atk", 1.0, "Ice", "", "", 0.55)
	return true


func _tick_seal(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov025 Hypao / Vespao: sliding belly rush + Frost shot
	var walk_spd: float = minf(enemy.move_speed, 2.4)
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.0 and dist <= 10.5 and enemy._attack_cd <= 0.0:
		_special_cd = 3.8
		_action_kind = "ice_spit"
		_begin_action("ice_spit", 0.30, "m_021_atk2", dir)
		return true
	if _state == "attack" and _action_kind == "ice_spit":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42) and enemy.target_player != null:
			_hit_applied = true
			_fire_proj(enemy.target_player.position, Color(0.45, 0.88, 1.0), 0.95, "Ice", "Freeze" if enemy.enemy_id == "seal_rare" else "", PSZVFX.get_tech_primary_fx("tech_barta", "Ice"))
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.60, 1.45)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 1.85, enemy.hit_radius + 1.8, walk_spd * 1.65, "m_021_atk1", 1.1, "Ice", "", "", 0.0)
	return true


func _tick_roc(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov025 Pelcatraz / Pelcatobur: aerial hover + 3-feather barrage or swoop kick
	var walk_spd: float = minf(enemy.move_speed, 2.6)
	match _state:
		"windup":
			_face(dir, delta, 10.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				var cl: String = "b_022_atk2" if _action_kind == "feathers" else ("b_022_atk3" if _action_kind == "gust" else "b_022_atk1")
				_clip_dur = _prepare_atk_windows(cl, 1.2)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if not _hit_applied and prog >= _first_hit_start_frac(0.42):
				_hit_applied = true
				if dist <= enemy.hit_radius + 2.4:
					_deal_melee(to_p, enemy.hit_radius + 2.4, 0.1, 1.10, "Lightning" if enemy.enemy_id == "roc_rare" else "")
				elif enemy.target_player != null:
					for k in range(-1, 2):
						var spread: Vector3 = (enemy.target_player.position - enemy.position).rotated(Vector3.UP, float(k) * 0.22)
						_fire_proj(enemy.position + spread, Color(0.55, 0.90, 1.0), 0.78, "", "", PSZVFX.FX_BULLET_RF)
			if _timer <= 0.0:
				_finish_attack(0.60, 1.50)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist <= 13.5 and enemy._attack_cd <= 0.0:
				_combo_step += 1
				_action_kind = "feathers" if _combo_step % 2 == 0 else "swoop"
				_begin_action(_action_kind, 0.30, "b_022_fly", dir)
			elif dist > 9.5 and dist < 24.0:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.35)
			else:
				_face(dir, delta, 8.0)
				enemy.play_named_clip("b_022_fly", false, 1.1)
	return true


func _tick_rabbit(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov026 Usanny / Usanimere: nimble hop dash + kick
	var walk_spd: float = minf(enemy.move_speed, 2.95) * 1.18
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.25, enemy.hit_radius + 1.85, walk_spd * 2.0, "s_010_atk", 1.0, "Ice" if enemy.enemy_id == "rabbit_rare" else "", "", "", 0.50)
	return true


func _tick_deer(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov026 Stagg: prowl + antler dash smash
	var walk_spd: float = minf(enemy.move_speed, 2.75) * 1.1
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.25, enemy.hit_radius + 1.85, walk_spd * 1.95, "m011_atk", 1.1, "Ice", "", PSZVFX.FX_ATK_SP, 0.35)
	return true


func _tick_wolf(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov026 Reyhound: directional side-prowl + lunging fang bite
	var walk_spd: float = minf(enemy.move_speed, 2.8) * 1.15
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.35, enemy.hit_radius + 1.85, walk_spd * 2.15, "m_012_atk", 1.05, "", "", "", 0.55)
	return true


func _tick_gorilla(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov026 Hildegao / Hildegigas / Hildeghana: rage <2/3 HP + combo fist slam / spin sweep / Fire or Ice AoE
	var walk_spd: float = minf(enemy.move_speed, 2.45)
	var is_fem: bool = (enemy.enemy_id == "gorilla_female")
	var elem: String = "Ice" if is_fem else "Fire"
	var st_eff: String = ("Slow" if is_fem else "Burn") if randf() < 0.30 else ""
	var mult: float = (1.15 if is_fem else 1.20) if enemy._ov026_raged else 1.05
	var atk_clips: Array[String] = ["b_014_atk1", "b_014_atk2_st", "b_014_atk3"]
	var chosen: String = atk_clips[_combo_step % atk_clips.size()]
	var fx: String = PSZVFX.get_tech_primary_fx("tech_barta" if is_fem else "tech_foie", elem)
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.0, enemy.hit_radius + 1.9, walk_spd * 0.9, chosen, mult, elem, st_eff, fx)
	if _state == "recover":
		_combo_step += 1
	return true


func _tick_mole(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov027 Rumole: brief burrow ambush (m_032_grd01/02/03) + claw swipe / spin-uppercut
	var walk_spd: float = minf(enemy.move_speed, 2.65)
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 13.0:
		_special_cd = 5.2
		_state = "burrow"
		_is_burrowed = true
		_timer = 0.80
		enemy.play_named_clip("m_032_grd01", true, 1.25)
		_burst(0.25, PSZVFX.FX_EXPLOSION, 0.35, 0.9)
		return true
	if _state == "burrow":
		_timer -= delta
		_face(dir, delta, 10.0)
		_step_pos(dir, walk_spd * 1.9, delta)
		if enemy._model_root != null:
			enemy._model_root.position.y = lerpf(enemy._model_root.position.y, -1.1, minf(1.0, delta * 12.0))
		if _timer <= 0.0 or dist <= enemy.hit_radius + 1.65:
			_is_burrowed = false
			if enemy._model_root != null:
				enemy._model_root.position.y = 0.0
			_action_kind = "popup"
			_begin_action("popup", 0.16, "m_032_grd02", dir)
		return true
	var cl: String = "m_032_grd03" if _action_kind == "popup" else ("m_032_atkb" if _combo_step % 2 == 1 else "m_032_atk")
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.1, enemy.hit_radius + 1.85, walk_spd * 1.5, cl, 1.15 if _action_kind == "popup" else 1.0, "", "", PSZVFX.FX_HIT if _action_kind == "popup" else "")
	if _state == "recover":
		_action_kind = ""
		_combo_step += 1
	return true


func _tick_bat(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov027 Batt / Bullbatt: aerial hover + sonic pulse orb / drain dive
	var walk_spd: float = minf(enemy.move_speed, 2.55)
	var is_blue: bool = (enemy.enemy_id == "bat_blue")
	if _state == "chase" and dist <= 12.0 and enemy._attack_cd <= 0.0:
		_action_kind = "bite" if dist < 4.5 else "sonic"
		_begin_action(_action_kind, 0.28, "s_033_stt", dir)
		return true
	if _state == "attack" and _action_kind == "sonic":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42):
			_hit_applied = true
			if dist <= enemy.hit_radius + 2.3:
				_deal_melee(to_p, enemy.hit_radius + 2.3, 0.1, 1.0, "Dark")
			elif enemy.target_player != null:
				_fire_proj(enemy.target_player.position, Color(0.65, 0.35, 1.0), 0.90, "Dark", "Confuse" if is_blue else "", PSZVFX.FX_TECH)
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.60, 1.45)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.2, enemy.hit_radius + 2.0, walk_spd * 1.8, "s_033_atk", 1.0)
	return true


func _tick_tiger(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov027 Kapantha: agile prowling sidestep + leaping fang rush
	var walk_spd: float = minf(enemy.move_speed, 2.85) * 1.15
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.35, enemy.hit_radius + 1.85, walk_spd * 2.1, "m034_atk", 1.10, "", "", "", 0.50)
	return true


func _tick_armadillo_species(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov027 Rohjade / Rohcrysta: invokes transform clips b_035_trf1 / b_035_trf2 around _ai_armadillo
	if enemy._roll_spin_state.is_empty() and enemy._roll_spin_cd <= 0.0 and dist >= 3.2 and dist <= 16.0:
		enemy.set_armadillo_roll_stage("curl")
		enemy._roll_spin_timer = 0.55
		enemy._roll_spin_dir = dir
		enemy._attack_hit_applied = false
		enemy.rotation.y = atan2(dir.x, dir.z) + PI
		enemy.play_named_clip("b_035_trf1", true, 1.15)
		return true
	enemy._ai_armadillo(delta, to_p, dist)
	return true


func _tick_shrimp(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov028 Bolix / Goldix: jet tackle rush + pincer slash + plasma snap
	var walk_spd: float = minf(enemy.move_speed, 2.7)
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 10.5 and enemy._attack_cd <= 0.0:
		_special_cd = 3.4
		_action_kind = "tackle"
		_begin_action("tackle", 0.28, "s_040_tk1", dir)
		return true
	var is_tk := (_action_kind == "tackle")
	var cl: String = "s_040_tk2" if is_tk else "s_040_atk"
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.1, enemy.hit_radius + 1.9, walk_spd * (2.3 if is_tk else 1.1), cl, 1.20 if is_tk else 1.0, "Lightning" if enemy.enemy_id == "shrimp_rare" else "")
	if _state == "recover":
		_action_kind = ""
	return true


func _tick_frog_bomb(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov028 Pobomma: rapid fuse hop + self-destruct explosion blast (1.65x Fire)
	var walk_spd: float = minf(enemy.move_speed, 2.8) * 1.15
	match _state:
		"windup":
			_face(dir, delta, 12.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				_clip_dur = _prepare_atk_windows("s_020_atk", 1.3)
				_timer = _clip_dur
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			var sf_fb := _first_hit_start_frac(0.42)
			if prog < sf_fb:
				_step_pos(dir, walk_spd * 1.7, delta)
			if not _hit_applied and prog >= sf_fb:
				_hit_applied = true
				_burst(0.7, PSZVFX.FX_EXPLOSION, 0.45, 1.45)
				_deal_melee(to_p, enemy.hit_radius + 2.6, -1.0, 1.65, "Fire")
				enemy.apply_damage(99999, Vector3.ZERO)
				return true
		_:
			if dist <= enemy.hit_radius + 2.45:
				_begin_action("detonate", 0.28, "s_020_jmp", dir)
			else:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.55)
	return true


func _tick_quad(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov028 Izhirak-S6 / Azherowa-B2: heavy stomp + twin photon salvo
	var walk_spd: float = minf(enemy.move_speed, 2.35)
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 11.5 and enemy._attack_cd <= 0.0:
		_special_cd = 3.8
		_action_kind = "salvo"
		_begin_action("salvo", 0.34, "m_042_atkb", dir)
		return true
	if _state == "attack" and _action_kind == "salvo":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if not _hit_applied and prog >= 0.45 and enemy.target_player != null:
			_hit_applied = true
			for k in [-1, 1]:
				var aim: Vector3 = enemy.target_player.position + Vector3(float(k) * 1.1, 0.0, 0.0)
				_fire_proj(aim, Color(0.95, 0.72, 0.25), 0.85, "Lightning" if enemy.enemy_id == "quad_rare" else "")
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.65, 1.55)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.0, enemy.hit_radius + 1.9, walk_spd * 0.8, "m_042_atk", 1.15, "", "", PSZVFX.FX_ATK_SH)
	return true


func _tick_orangutan(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov028 Fruoutang / Frunaked: 4-move kit (swing smash, shoulder thrust, ranged shot barrage, stance)
	var walk_spd: float = minf(enemy.move_speed, 2.45)
	var is_rare: bool = (enemy.enemy_id == "orangutan_rare")
	if _state == "chase" and dist <= 11.5 and enemy._attack_cd <= 0.0:
		if dist > 4.4:
			_action_kind = "shot" if (_combo_step % 2 == 0) else "thrust"
		else:
			_action_kind = "swing" if (_combo_step % 2 == 0) else "thrust"
		_combo_step += 1
		_begin_action(_action_kind, 0.34, "b_044_atckstt", dir)
		return true
	if _state == "attack":
		_timer -= delta
		var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
		if _action_kind == "thrust" and prog >= 0.16 and prog <= 0.52:
			_step_pos(_lunge_dir, walk_spd * 2.2, delta)
		if not _hit_applied and prog >= _first_hit_start_frac(0.42):
			_hit_applied = true
			if _action_kind == "shot" and enemy.target_player != null:
				_fire_proj(enemy.target_player.position, Color(0.95, 0.35, 0.25), 1.05, "Fire" if is_rare else "Lightning", "", PSZVFX.FX_EXPLOSION)
			elif _action_kind == "thrust":
				_burst(0.85, PSZVFX.FX_ATK_ST, 0.4, 1.2)
				_deal_melee(to_p, enemy.hit_radius + 2.3, 0.2, 1.25)
			else:
				_burst(0.85, PSZVFX.FX_PA_SWR, 0.4, 1.2)
				_deal_melee(to_p, enemy.hit_radius + 2.4, -0.1, 1.20)
		if _timer <= 0.0:
			_action_kind = ""
			_finish_attack(0.65, 1.45)
		return true
	var cl: String = "b_044_atcksht" if _action_kind == "shot" else ("b_044_atcktuki" if _action_kind == "thrust" else "b_044_atckswg")
	if _state == "windup":
		_face(dir, delta, 10.0)
		_timer -= delta
		if _timer <= 0.0:
			_state = "attack"
			_lunge_dir = dir
			_clip_dur = _prepare_atk_windows(cl, 1.15)
			_timer = _clip_dur
			PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.1, enemy.hit_radius + 1.9, walk_spd, cl, 1.1)
	return true


func _tick_shooter(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov029 Korse / Akorse: kite/strafe + 3-shot burst / stun laser / leader wave
	var walk_spd: float = minf(enemy.move_speed, 2.35)
	var is_leader: bool = (enemy.enemy_id == "shooter_leader")
	match _state:
		"windup":
			_face(dir, delta, 10.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				var cl: String = "s050_atk_ji" if (_combo_step % 3 == 2) else ("s050_atk_an" if (_combo_step % 2 == 1) else "s050_atk_sh")
				_combo_step += 1
				_clip_dur = _prepare_atk_windows(cl, 1.2)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if not _hit_applied and prog >= _first_hit_start_frac(0.42) and enemy.target_player != null:
				_hit_applied = true
				var ppos: Vector3 = enemy.target_player.position
				if is_leader and _combo_step % 2 == 0:
					for k in range(-1, 2):
						var spr: Vector3 = (ppos - enemy.position).rotated(Vector3.UP, float(k) * 0.22)
						_fire_proj(enemy.position + spr, Color(1.0, 0.72, 0.22), 0.80, "Lightning", "Stun" if k == 0 else "")
				else:
					_fire_proj(ppos, Color(1.0, 0.42, 0.22), 0.95, "Lightning" if _combo_step % 3 == 0 else "")
			if _timer <= 0.0:
				_finish_attack(0.65, 1.65)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist > 10.5 and dist < 26.0:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.35)
			elif dist < 4.2:
				enemy._move_grounded_forward(delta, -dir, walk_spd * 0.9, "clip_walk", 1.35)
			else:
				_face(dir, delta, 8.0)
				enemy._play_clip("clip_idle", false, 1.0)
			if dist <= 13.5 and enemy._attack_cd <= 0.0:
				_begin_action("shoot", 0.34, "", dir)
	return true


func _tick_board(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov029 Finjer R/G/B: hoverboard spin-dash rush + elemental shot (Fire / Lightning / Ice)
	var walk_spd: float = minf(enemy.move_speed, 2.95) * 1.15
	var elem: String = "Ice" if enemy.enemy_id == "board_blue" else ("Lightning" if enemy.enemy_id == "board_green" else "Fire")
	var col: Color = Color(0.35, 0.85, 1.0) if elem == "Ice" else (Color(0.35, 1.0, 0.55) if elem == "Lightning" else Color(1.0, 0.45, 0.20))
	match _state:
		"windup":
			_face(dir, delta, 10.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				_lunge_dir = dir
				var cl: String = "m051_atk_sp_lp" if _action_kind == "spin_dash" else "m051_atk_sh"
				_clip_dur = _prepare_atk_windows(cl, 1.2)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if _action_kind == "spin_dash" and prog <= 0.70:
				_step_pos(_lunge_dir, walk_spd * 2.25, delta)
			if _action_kind == "spin_dash":
				_step_active_melee_windows(prog, to_p, enemy.hit_radius + 2.3, -0.2, 1.15, elem)
			elif not _hit_applied and prog >= _first_hit_start_frac(0.42):
				_hit_applied = true
				if dist <= enemy.hit_radius + 2.3:
					_deal_melee(to_p, enemy.hit_radius + 2.3, -0.2, 1.15, elem)
				elif enemy.target_player != null:
					_fire_proj(enemy.target_player.position, col, 0.95, elem, "", PSZVFX.get_tech_primary_fx("", elem))
			if _timer <= 0.0:
				_action_kind = ""
				_finish_attack(0.55, 1.40)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist <= 13.0 and enemy._attack_cd <= 0.0:
				_action_kind = "spin_dash" if (dist < 7.5 and _special_cd <= 0.0) else "board_shot"
				if _action_kind == "spin_dash":
					_special_cd = 3.5
				_begin_action(_action_kind, 0.30, "m051_atk_sp_st" if _action_kind == "spin_dash" else "", dir)
			elif dist > 2.8:
				enemy._move_grounded_forward(delta, dir, walk_spd, "m051_run_lp", 1.35)
			else:
				_face(dir, delta, 8.0)
				enemy._play_clip("clip_idle", false, 1.0)
	return true


func _tick_tank(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov029 Arkzein / Arkzein R: tracked advance + Bazooka blast / Missile salvo / Machinegun sweep
	var walk_spd: float = minf(enemy.move_speed, 2.2)
	match _state:
		"windup":
			_face(dir, delta, 9.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				var clips := ["b052_atk_sh", "b052_atk_mi", "b052_atk_bz"]
				var cl: String = clips[_combo_step % clips.size()]
				_action_kind = cl
				_combo_step += 1
				_clip_dur = _prepare_atk_windows(cl, 1.15)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if not _hit_applied and prog >= _first_hit_start_frac(0.42):
				_hit_applied = true
				if dist <= enemy.hit_radius + 2.2:
					_deal_melee(to_p, enemy.hit_radius + 2.2, 0.0, 1.20, "Fire")
				elif enemy.target_player != null:
					var ppos: Vector3 = enemy.target_player.position
					if _action_kind == "b052_atk_bz":
						_fire_proj(ppos, Color(1.0, 0.42, 0.15), 1.30, "Fire", "Burn", PSZVFX.FX_EXPLOSION, 0.34, 2.6)
					elif _action_kind == "b052_atk_mi":
						for k in [-1, 1]:
							_fire_proj(ppos + Vector3(float(k) * 1.4, 0.0, 0.0), Color(0.95, 0.65, 0.25), 0.85, "Fire")
					else:
						for k in range(-1, 2):
							_fire_proj(ppos + Vector3(float(k) * 1.1, 0.0, 0.0), Color(1.0, 0.85, 0.35), 0.55)
			if _timer <= 0.0:
				_action_kind = ""
				_finish_attack(0.70, 1.55)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist <= 13.5 and enemy._attack_cd <= 0.0:
				_begin_action("cannon", 0.34, "", dir)
			elif dist > 5.0 and dist < 24.0:
				enemy._move_grounded_forward(delta, dir, walk_spd, "b052_run_lp", 1.25)
			else:
				_face(dir, delta, 7.0)
				enemy._play_clip("clip_idle", false, 1.0)
	return true


func _tick_circle(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov030 Derreo / Zerreo: floating ring caster -> Megid orb & dark pulse wave
	var walk_spd: float = minf(enemy.move_speed, 2.35)
	var is_black: bool = (enemy.enemy_id == "circle_black")
	match _state:
		"windup":
			_face(dir, delta, 10.0)
			_timer -= delta
			if _timer <= 0.0:
				_state = "attack"
				_clip_dur = _prepare_atk_windows("s_060_atk", 1.2)
				_timer = _clip_dur
				PSZAudioFX.play_enemy_sfx(enemy, enemy.enemy_id, "attack")
		"attack":
			_timer -= delta
			var prog := 1.0 - clampf(_timer / maxf(0.1, _clip_dur), 0.0, 1.0)
			if not _hit_applied and prog >= _first_hit_start_frac(0.42):
				_hit_applied = true
				if dist <= enemy.hit_radius + 2.4:
					_burst(0.8, PSZVFX.get_tech_primary_fx("tech_megid", "Dark"), 0.45, 1.25)
					_deal_melee(to_p, enemy.hit_radius + 2.4, -1.0, 1.15, "Dark", "Poison" if is_black else "")
				elif enemy.target_player != null:
					_fire_proj(enemy.target_player.position, Color(0.68, 0.25, 0.98), 1.10, "Dark", "Poison" if is_black else "", PSZVFX.get_tech_primary_fx("tech_megid", "Dark"))
			if _timer <= 0.0:
				_finish_attack(0.60, 1.50)
		"recover":
			_tick_recover(delta, dir, walk_spd, dist)
		_:
			if dist <= 13.0 and enemy._attack_cd <= 0.0:
				_begin_action("dark_orb", 0.32, "s_060_stt", dir)
			elif dist > 6.5 and dist < 24.0:
				enemy._move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.3)
			else:
				var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * enemy._strafe_sign
				_step_pos(side, walk_spd * 0.7, delta)
				_face(dir, delta, 8.0)
				enemy._play_clip("clip_walk", false, 1.2)
	return true


func _tick_leg_lower(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov030 Eulid / Eulada / Eulidveil / Euladaveil: alternating twin blade slash m061_atk_a / m061_atk_b
	var walk_spd: float = minf(enemy.move_speed, 2.7)
	var is_black: bool = enemy.enemy_id.ends_with("black")
	var cl: String = "m061_atk_b" if _combo_step % 2 == 1 else "m061_atk_a"
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 1.95, enemy.hit_radius + 1.8, walk_spd * 1.35, cl, 1.12 if is_black else 1.0, "Dark" if is_black else "", "", PSZVFX.FX_ATK_SH if _combo_step % 2 == 1 else "")
	if _state == "recover":
		_combo_step += 1
	return true


func _tick_swordman(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov030 Phobos / Zaphobos / Dyna: step-dash b062_stp_* + punch / sword sweep / 3-part thrust combo
	var walk_spd: float = minf(enemy.move_speed, 2.55)
	var is_rare: bool = ("rare" in enemy.enemy_id)
	var clips := ["b062_atk_sw", "b062_atk_pu", "b062_atk_th_sw"]
	var cl: String = clips[_combo_step % clips.size()]
	if _state == "chase" and _special_cd <= 0.0 and dist > 4.2 and dist <= 9.5 and enemy._attack_cd <= 0.0:
		_special_cd = 3.4
		_action_kind = "step_slash"
		_begin_action("step_slash", 0.30, "b062_stp_st", dir)
		return true
	var is_step := (_action_kind == "step_slash")
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.2, enemy.hit_radius + 2.1, walk_spd * (2.2 if is_step else 1.25), cl, 1.25 if is_rare else 1.10, "Dark", "", PSZVFX.FX_PA_SWR)
	if _state == "recover":
		_action_kind = ""
		_combo_step += 1
	return true


func _tick_rappy(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov023 Rappy / Ar Rappy / Rab Rappy: nimble hop-flee & peck + play-dead tumble at low HP
	var walk_spd: float = minf(enemy.move_speed, 2.75) * 1.18
	if enemy.hp < enemy.max_hp and dist < 14.0 and _state != "attack":
		var cl: String = "s_070_ded1" if enemy.hp * 3 <= enemy.max_hp else "s_070_wlk"
		enemy._move_grounded_forward(delta, -dir, walk_spd * 1.2, cl, 1.5)
		return true
	if dist < 4.5 and _state == "chase":
		enemy._move_grounded_forward(delta, -dir, walk_spd, "s_070_wlk", 1.45)
		return true
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 1.8, enemy.hit_radius + 1.6, walk_spd, "s_070_atk", 0.90)
	return true


func _tick_booma(delta: float, to_p: Vector3, dist: float, dir: Vector3) -> bool:
	# ov023 Booma Origin / Gigobooma Origin: rapid sprint + alternating hi/mi claw combo
	var walk_spd: float = minf(enemy.move_speed, 2.75) * 1.1
	var is_jigo: bool = (enemy.enemy_id == "jigobooma")
	var clips := ["s071_atk", "s071_atk_hi", "s071_atk_mi"]
	var cl: String = clips[_combo_step % clips.size()]
	_run_melee_cycle(delta, to_p, dist, dir, walk_spd, enemy.hit_radius + 2.0, enemy.hit_radius + 1.85, walk_spd * 1.25, cl, 1.20 if is_jigo else 1.05, "Ice" if is_jigo else "")
	if _state == "recover":
		_combo_step += 1
	return true
