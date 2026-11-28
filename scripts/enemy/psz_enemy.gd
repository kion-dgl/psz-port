class_name PSZEnemy
extends Node3D
## 1:1 Data-driven PSZ Enemy Actor (ov019..ov023):
## Supports 5 AI archetypes (melee, ranged, leaper, rappy, boss), real NSBCA clip switching,
## status effects (Burn DoT, Freeze, Stun), elemental weaknesses, and floating 3D damage numbers.

const PSZEnemySpeciesAIScript := preload("res://scripts/enemy/psz_enemy_species_ai.gd")
const ENEMY_ANIM_EVENTS_PATH := "res://data/fixtures/enemy_anim_events.json"

static var _anim_events_db: Dictionary = {}
static var _anim_events_loaded: bool = false

signal defeated(enemy: PSZEnemy)
signal damaged(enemy: PSZEnemy, amount: int, hp_after: int, from_remote: bool)

var enemy_key: int = -1       # Exact retail global enemy index (0..N-1 in 0x0210e2fc)
var retail_slot: int = -1     # Exact retail deploy slot index (0..7)
var killed_by_remote: bool = false
var enemy_id: String = "booma"
var display_name: String = "Booma"
var archetype: String = "melee"
var weakness: String = "Fire"
var is_boss: bool = false
var hp: int = 60
var max_hp: int = 60
var atp: int = 24
var atp_min: int = 18
var dfp: int = 8
var evp: int = 20
var mst: int = 0
var ata: int = 200
var crit_rate: int = 10
var melee_res: int = 0
var ranged_res: int = 0
var elem_resists: Dictionary = {}
var parts: Array = []
var is_boosted: bool = false
var exp_reward: int = 24
var meseta_reward: int = 25
var move_speed: float = 2.6
var hit_radius: float = 0.9
var info_dict: Dictionary = {}

var collision: PSZCollision
var target_player: PSZPlayer

var _model_root: Node3D
var _anim_player: AnimationPlayer
var _hp_label: Label3D
var _attack_cd: float = 1.1
var _hit_flash: float = 0.0
var active_status: String = ""
var _status_lv: int = 1
var _freeze_timer: float = 0.0
var _stun_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick: float = 0.0
var _poison_timer: float = 0.0
var _poison_tick: float = 0.0
var _confuse_timer: float = 0.0
var _confuse_wander_dir: Vector3 = Vector3.ZERO
var _confuse_wander_cd: float = 0.0
var _confuse_atk_cd: float = 0.0
var _slow_timer: float = 0.0
var _jellen_timer: float = 0.0
var _zalure_timer: float = 0.0
var _bob: float = 0.0
var _dead: bool = false
var _dying_timer: float = 0.0
var _cur_clip: String = ""
var _clip_cache: Dictionary = {}  # resolved slot -> full "e/<clip>" name
# Authentic Enemy AI Combat State Machine (ov019..ov023):
#   IDLE / CHASE -> WINDUP (telegraph) -> ATTACK (lunge/swipe/shot) -> RECOVER -> CHASE
var _ai_state: String = "chase"
var _state_timer: float = 0.0
var _attack_clip_dur: float = 0.8
var _attack_hit_applied: bool = false
var _active_atk_clip: String = ""
var _atk_windows: Array = []
var _hit_windows_fired: Dictionary = {}
var _lunge_dir: Vector3 = Vector3.ZERO
var _knock_vel: Vector3 = Vector3.ZERO
var _hurt_timer: float = 0.0
var _strafe_sign: float = 1.0
var _has_side_walk: bool = false
var shell_armored: bool = false
var _ov026_raged: bool = false
var _roll_spin_state: String = ""
var _roll_spin_timer: float = 0.0
var _roll_spin_cd: float = 3.0
var _roll_spin_dir: Vector3 = Vector3.FORWARD
var species_ai: PSZEnemySpeciesAIScript = null


func setup(p_info: Dictionary, p_col: PSZCollision, p_player: PSZPlayer, diff_mult: float = 1.0, boosted: bool = false) -> void:
	info_dict = p_info
	enemy_id = str(p_info.get("id", "booma"))
	display_name = str(p_info.get("name", "Enemy"))
	archetype = str(p_info.get("archetype", "melee"))
	weakness = str(p_info.get("weakness", "Fire"))
	is_boss = bool(p_info.get("is_boss", false))
	var diffs: Dictionary = p_info.get("difficulties", {})
	var normal_row: Dictionary = diffs.get("normal", {})
	var diff_key := "normal"
	match GameState.selected_difficulty:
		"Hard": diff_key = "hard"
		"Super Hard": diff_key = "super_hard"
	var drow: Dictionary = diffs.get(diff_key, normal_row)
	var has_drow := not drow.is_empty()
	var base_diff_m := GameState.get_difficulty_multiplier()
	var extra_m := 1.0
	if has_drow:
		if not is_equal_approx(diff_mult, base_diff_m):
			extra_m = diff_mult / maxf(0.01, base_diff_m)
	else:
		extra_m = diff_mult

	var hp_override := p_info.has("hp") and (normal_row.is_empty() or int(p_info.get("hp", -1)) != int(normal_row.get("hp", -999)))
	var evp_override := p_info.has("evp") and (normal_row.is_empty() or int(p_info.get("evp", -1)) != int(normal_row.get("evp", -999)))
	var raw_hp := int(p_info.get("hp", 60)) if hp_override else int(drow.get("hp", p_info.get("hp", 60)))
	var raw_atp := int(drow.get("atp_max", p_info.get("atp", 24)))
	var raw_atp_min := int(drow.get("atp_min", p_info.get("atp_min", maxi(1, int(raw_atp * 8 / 10)))))
	var raw_dfp := int(drow.get("dfp", p_info.get("dfp", 8)))
	var raw_evp := int(p_info.get("evp", 20)) if evp_override else int(drow.get("evp", p_info.get("evp", 20)))
	var raw_mst := int(drow.get("mst_max", p_info.get("mst", 0)))
	var raw_ata := int(drow.get("ata", p_info.get("ata", 200)))
	var raw_exp := int(drow.get("exp", p_info.get("exp", 20)))

	max_hp = maxi(10, int(round(float(raw_hp) * extra_m)))
	atp = maxi(5, int(round(float(raw_atp) * extra_m)))
	atp_min = maxi(1, int(round(float(raw_atp_min) * extra_m)))
	dfp = maxi(1, int(round(float(raw_dfp) * extra_m)))
	evp = maxi(0, int(round(float(raw_evp) * extra_m)))
	mst = maxi(0, int(round(float(raw_mst) * extra_m)))
	ata = maxi(1, int(round(float(raw_ata) * extra_m)))
	crit_rate = int(drow.get("crit", 10))
	melee_res = int(drow.get("melee_res", 0))
	ranged_res = int(drow.get("ranged_res", 0))
	elem_resists = (drow.get("resists", {}) as Dictionary).duplicate()
	parts = (p_info.get("parts", []) as Array).duplicate()
	exp_reward = maxi(2, int(round(float(raw_exp) * extra_m)))
	meseta_reward = int(p_info.get("meseta", 25))
	move_speed = float(p_info.get("move_speed", 2.6)) * float(drow.get("speed", 1.0))
	hit_radius = float(p_info.get("radius", 2.6 if is_boss else 0.95))

	# Authentic retail boosted enemy (has_flag10): 250% HP, 120% ATP/DFP, 150% ATA, 130% MST, 300% EXP, 250% Meseta
	is_boosted = boosted or bool(p_info.get("boosted", false))
	if is_boosted and not is_boss:
		max_hp = maxi(10, int(round(float(max_hp) * 2.5)))
		atp = maxi(5, int(round(float(atp) * 1.2)))
		atp_min = maxi(1, int(round(float(atp_min) * 1.2)))
		dfp = maxi(1, int(round(float(dfp) * 1.2)))
		ata = maxi(1, int(round(float(ata) * 1.5)))
		mst = maxi(0, int(round(float(mst) * 1.3)))
		exp_reward = maxi(5, int(round(float(exp_reward) * 3.0)))
		meseta_reward = maxi(5, int(round(float(meseta_reward) * 2.5)))
	hp = max_hp
	collision = p_col
	target_player = p_player

	_model_root = Node3D.new()
	_model_root.rotation.y = PI  # NDS models face +Z; Godot forward is -Z (matches PSZPlayer & PSZPartnerNPC)
	add_child(_model_root)
	var mpath := str(p_info.get("model_path", ""))
	if not mpath.is_empty():
		var inst := PSZAssetLoader.instantiate_model(mpath)
		if inst != null:
			_model_root.add_child(inst)
			PSZModManager.apply_3d_overrides(inst, mpath)
			_attach_enemy_nsbca(inst)

	if not is_boss and PSZEnemySpeciesAIScript.supports_species(enemy_id):
		species_ai = PSZEnemySpeciesAIScript.new()
		species_ai.attach(self)

	_hp_label = Label3D.new()
	_hp_label.position = Vector3(0.0, 3.2 if is_boss else 1.75, 0.0)
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font_size = 26 if is_boss else 19
	_hp_label.modulate = Color(0.95, 0.35, 1.0) if is_boosted else (Color(1.0, 0.45, 0.35) if is_boss else Color(1.0, 0.88, 0.45))
	add_child(_hp_label)
	_refresh_label()


func _attach_enemy_nsbca(inst: Node) -> void:
	var skel := _find_skel(inst)
	if skel == null or skel.get_parent() == null:
		return
	var lib_path := "res://data/animations/enemies/%s.tres" % enemy_id
	var lib := PSZAssetLoader.load_animation_library(lib_path)
	if lib == null or lib.get_animation_list().is_empty():
		return
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "EnemyNSBCA"
	skel.get_parent().add_child(_anim_player)
	_anim_player.add_animation_library("e", lib)
	_build_clip_cache(lib)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	_attack_cd = randf_range(0.65, 1.35)
	_play_clip("clip_idle")


func _build_clip_cache(lib: AnimationLibrary) -> void:
	_clip_cache.clear()
	var avail: Array[String] = []
	for a in lib.get_animation_list():
		avail.append(String(a))
	var body_clips: Array[String] = []
	for a in avail:
		if not a.begins_with("ef_") and not a.begins_with("ff_"):
			body_clips.append(a)
	if body_clips.is_empty():
		body_clips = avail

	for slot in ["clip_idle", "clip_walk", "clip_attack", "clip_damage", "clip_death"]:
		var wanted := str(info_dict.get(slot, ""))
		if not wanted.is_empty() and lib.has_animation(wanted):
			_clip_cache[slot] = "e/" + wanted
			continue
		var found := ""
		var hints: Array = []
		match slot:
			"clip_idle": hints = ["_wat", "wait", "_stt"]
			"clip_walk": hints = ["_run", "_wlk", "_mov", "_fly"]
			"clip_attack": hints = ["_atk", "brs", "sht", "cmb", "hedb"]
			"clip_damage": hints = ["_dmg", "_dam"]
			"clip_death": hints = ["_ded", "_end"]
		for h in hints:
			for c in body_clips:
				if c.to_lower().contains(h):
					found = c
					break
			if not found.is_empty():
				break
		if found.is_empty() and not body_clips.is_empty():
			found = body_clips[0]
		if not found.is_empty():
			_clip_cache[slot] = "e/" + found

	# Detect wolf/hyena directional prowl clips (_wlk_l / _wlk_r) so they never slide laterally!
	_has_side_walk = false
	for a in body_clips:
		if a.ends_with("_wlk_l"):
			_clip_cache["clip_walk_l"] = "e/" + a
		elif a.ends_with("_wlk_r"):
			_clip_cache["clip_walk_r"] = "e/" + a
	_has_side_walk = _clip_cache.has("clip_walk_l") and _clip_cache.has("clip_walk_r")

	# Set looping cleanly on idle & walk clips; keep attack / damage / death one-shot!
	for loop_slot in ["clip_idle", "clip_walk", "clip_walk_l", "clip_walk_r"]:
		var full := str(_clip_cache.get(loop_slot, ""))
		if full.begins_with("e/"):
			var anim := lib.get_animation(full.substr(2))
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
	for once_slot in ["clip_attack", "clip_damage", "clip_death"]:
		var full := str(_clip_cache.get(once_slot, ""))
		if full.begins_with("e/"):
			var anim := lib.get_animation(full.substr(2))
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
	for atk_c in info_dict.get("attack_clips", []):
		var anim_a := lib.get_animation(str(atk_c))
		if anim_a != null:
			anim_a.loop_mode = Animation.LOOP_NONE


func _play_clip(slot_key: String, force_restart: bool = false, speed: float = 1.0) -> void:
	if _anim_player == null:
		return
	var full := str(_clip_cache.get(slot_key, ""))
	if full.is_empty():
		var direct := slot_key if slot_key.begins_with("e/") else "e/" + slot_key
		if _anim_player.has_animation(direct):
			full = direct
		else:
			var cname := str(info_dict.get(slot_key, ""))
			if cname.is_empty():
				return
			full = "e/" + cname
	_anim_player.speed_scale = speed
	if not force_restart and _cur_clip == full and _anim_player.is_playing():
		return
	if _anim_player.has_animation(full):
		_cur_clip = full
		if force_restart:
			_anim_player.stop()
		_anim_player.play(full, 0.10 if not force_restart else 0.04)


func _play_random_attack_clip() -> float:
	if _anim_player == null:
		return 0.75
	var atks: Array = info_dict.get("attack_clips", [])
	var chosen := ""
	if not atks.is_empty():
		var cand := "e/" + str(atks[randi() % atks.size()])
		if _anim_player.has_animation(cand):
			chosen = cand
	if chosen.is_empty():
		chosen = str(_clip_cache.get("clip_attack", ""))
	if chosen.is_empty() or not _anim_player.has_animation(chosen):
		return 0.75
	_cur_clip = chosen
	_active_atk_clip = chosen.substr(2) if chosen.begins_with("e/") else chosen
	_anim_player.speed_scale = 1.25
	_anim_player.stop()
	_anim_player.play(chosen, 0.05)
	var anim := _anim_player.get_animation(chosen)
	return clampf((anim.length / 1.25), 0.55, 1.55) if anim != null else 0.75


func play_named_clip(clip_name: String, force_restart: bool = true, speed: float = 1.15) -> float:
	if _anim_player == null:
		return 0.75
	var full := clip_name if clip_name.begins_with("e/") else "e/" + clip_name
	if not _anim_player.has_animation(full):
		return _play_random_attack_clip()
	_active_atk_clip = full.substr(2) if full.begins_with("e/") else full
	var anim := _anim_player.get_animation(full)
	if anim != null and not clip_name.contains("_lp"):
		anim.loop_mode = Animation.LOOP_NONE
	_anim_player.speed_scale = speed
	if force_restart or _cur_clip != full or not _anim_player.is_playing():
		_cur_clip = full
		if force_restart:
			_anim_player.stop()
		_anim_player.play(full, 0.05)
	return clampf((anim.length / maxf(0.1, speed)), 0.45, 1.60) if anim != null else 0.75


static func _ensure_anim_events_db() -> void:
	if _anim_events_loaded:
		return
	_anim_events_loaded = true
	var parsed: Variant = PSZAssetLoader.load_json(ENEMY_ANIM_EVENTS_PATH)
	if parsed is Dictionary:
		_anim_events_db = (parsed as Dictionary).get("enemies", {})


func get_clip_active_windows(clip_name: String = "") -> Array:
	_ensure_anim_events_db()
	var clean := clip_name.substr(2) if clip_name.begins_with("e/") else clip_name
	if clean.is_empty():
		clean = _active_atk_clip if not _active_atk_clip.is_empty() else str(info_dict.get("clip_attack", ""))
	var en_entry: Dictionary = _anim_events_db.get(enemy_id, {})
	var by_clip: Dictionary = en_entry.get("by_clip", {})
	var centry: Dictionary = by_clip.get(clean, {})
	var wins: Array = centry.get("hit_windows", [])
	if not wins.is_empty():
		return wins
	var c1s: Array = centry.get("c1_events", [])
	for c1v in c1s:
		if c1v is Dictionary:
			var f := float((c1v as Dictionary).get("frac", 0.0))
			if f >= 0.08:
				var sf := clampf(f - 0.04, 0.12, 0.84)
				var ef := clampf(f + 0.14, sf + 0.08, 0.96)
				return [{"start_frac": sf, "end_frac": ef}]
	return [{"start_frac": 0.42, "end_frac": 0.62}]


func is_invulnerable() -> bool:
	return _dead or (species_ai != null and species_ai.is_invulnerable())


func can_hit_player_melee(reach: float, min_dot: float = 0.15) -> bool:
	if _dead or target_player == null or not is_instance_valid(target_player):
		return false
	var diff := target_player.position - position
	if absf(diff.y) > 2.4:
		return false
	var flat := Vector3(diff.x, 0.0, diff.z)
	var d := flat.length()
	if d > reach:
		return false
	if collision != null and collision.valid:
		var wall := collision.raycast_wall(position + Vector3.UP * 0.7, target_player.position + Vector3.UP * 0.7)
		if bool(wall.get("blocked", false)):
			return false
	if d <= hit_radius * 0.60 or min_dot <= -0.99:
		return true
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return true
	return fwd.normalized().dot(flat / maxf(0.001, d)) >= min_dot


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null


func get_effective_atp() -> int:
	return maxi(1, int(floor(float(atp) * 0.80))) if _jellen_timer > 0.0 else atp


func get_effective_dfp() -> int:
	return maxi(0, int(floor(float(dfp) * 0.80))) if _zalure_timer > 0.0 else dfp


func get_frozen_level() -> int:
	return _status_lv if _freeze_timer > 0.0 else 0


func get_zalure_mult() -> float:
	return 0.80 if _zalure_timer > 0.0 else 1.0


func is_confused() -> bool:
	return _confuse_timer > 0.0


func get_resist_for_element(elem: String) -> int:
	var key := elem.to_lower()
	match key:
		"heat", "fire": key = "fire"
		"ice": key = "ice"
		"stun", "lightning": key = "lightning"
		"light": key = "light"
		"dark": key = "dark"
	return int(elem_resists.get(key, 0))


func _refresh_label() -> void:
	if _hp_label != null:
		var st := ""
		if _freeze_timer > 0.0: st += " [FRZ]"
		elif _stun_timer > 0.0: st += " [STN]"
		elif _confuse_timer > 0.0: st += " [CNF]"
		elif _burn_timer > 0.0: st += " [BRN]"
		elif _poison_timer > 0.0: st += " [PSN]"
		elif _slow_timer > 0.0: st += " [SLW]"
		if _jellen_timer > 0.0: st += " [JLN]"
		if _zalure_timer > 0.0: st += " [ZLR]"
		var pref := "[BOOST] " if is_boosted else ""
		var extra := (" [RAGE]" if _ov026_raged else "") + (" [ARMOR]" if shell_armored else "")
		_hp_label.text = "%s%s [%d/%d]%s%s" % [pref, display_name, hp, max_hp, st, extra]


func _physics_process(delta: float) -> void:
	if _dead:
		_dying_timer -= delta
		if _dying_timer <= 0.0:
			queue_free()
		return
	if target_player == null:
		return
	# Pause enemy AI completely during Visual Novel cutscenes, Boss Entrance intro, and Pause Menu!
	if not target_player.controls_enabled:
		return

	# Smooth knockback velocity decay (no instant 1-frame teleport slide!)
	if _knock_vel.length() > 0.05:
		var kn_next := position + _knock_vel * delta
		position = collision.resolve_move(position, kn_next) if collision != null else kn_next
		_knock_vel = _knock_vel.lerp(Vector3.ZERO, minf(1.0, delta * 14.0))

	# Debuff timers (Jellen / Zalure)
	if _jellen_timer > 0.0:
		_jellen_timer = maxf(0.0, _jellen_timer - delta)
	if _zalure_timer > 0.0:
		_zalure_timer = maxf(0.0, _zalure_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
		if _slow_timer <= 0.0 and active_status == "Slow":
			active_status = ""

	# Non-lethal Burn / Poison ticks (retail FUN_0203a458: DoT cannot drop HP below 1)
	if _burn_timer > 0.0:
		_burn_timer = maxf(0.0, _burn_timer - delta)
		_burn_tick += delta
		if _burn_tick >= 1.0:
			_burn_tick = 0.0
			var before_hp := hp
			hp = PSZCombat.tick_status_non_lethal(hp, max_hp, "Burn", _status_lv)
			var shown := maxi(1, before_hp - hp)
			_hit_flash = 0.15
			PSZVFX.spawn_damage_number(get_parent() as Node3D, position, str(shown), Color(1.0, 0.5, 0.15))
		if _burn_timer <= 0.0 and active_status in ["Heat", "Burn"]:
			active_status = ""
	if _poison_timer > 0.0:
		_poison_timer = maxf(0.0, _poison_timer - delta)
		_poison_tick += delta
		if _poison_tick >= 1.0:
			_poison_tick = 0.0
			var before_p := hp
			hp = PSZCombat.tick_status_non_lethal(hp, max_hp, "Poison", _status_lv)
			var shown_p := maxi(1, before_p - hp)
			_hit_flash = 0.15
			PSZVFX.spawn_damage_number(get_parent() as Node3D, position, str(shown_p), Color(0.75, 0.35, 0.95))
		if _poison_timer <= 0.0 and active_status == "Poison":
			active_status = ""

	if _freeze_timer > 0.0:
		_freeze_timer = maxf(0.0, _freeze_timer - delta)
		if _freeze_timer <= 0.0:
			if active_status in ["Ice", "Freeze"]:
				active_status = ""
			if _anim_player != null:
				_anim_player.speed_scale = 1.0
		else:
			if _anim_player != null:
				_anim_player.speed_scale = 0.0
			_refresh_label()
			return
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		if _stun_timer <= 0.0:
			if active_status == "Stun":
				active_status = ""
		else:
			_refresh_label()
			return

	var ai_delta := delta * 0.55 if _slow_timer > 0.0 else delta
	_attack_cd = maxf(0.0, _attack_cd - ai_delta)
	if _confuse_atk_cd > 0.0:
		_confuse_atk_cd = maxf(0.0, _confuse_atk_cd - ai_delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		_model_root.scale = Vector3.ONE * (1.0 + sin(_hit_flash * 35.0) * 0.08)
	else:
		_model_root.scale = Vector3.ONE

	# Brief flinch reaction when hit (feet planted, no sliding!)
	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		return

	if _confuse_timer > 0.0:
		_confuse_timer = maxf(0.0, _confuse_timer - delta)
		if _confuse_timer <= 0.0:
			if active_status == "Confuse":
				active_status = ""
		else:
			_ai_confused(ai_delta)
			_apply_body_separation(delta)
			_refresh_label()
			return

	var to_p := target_player.position - position
	to_p.y = 0.0
	var dist := to_p.length()

	if not is_boss and enemy_id in ["gorilla", "gorilla_female", "gorilla_rare"]:
		if not _ov026_raged and hp * 3 < max_hp * 2:
			_ov026_raged = true
			move_speed *= 1.25
			atp = maxi(1, int(round(float(atp) * 1.25)))
			PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.9, 0.0), PSZVFX.FX_EXPLOSION, 0.45, 1.25)
			_refresh_label()

	if not is_boss and enemy_id in ["armadillo", "armadillo_rare"] and not _roll_spin_state.is_empty():
		_ai_armadillo(ai_delta, to_p, dist)
	elif not is_boss and species_ai != null and species_ai.tick(ai_delta, to_p, dist):
		pass
	elif not is_boss and enemy_id in ["armadillo", "armadillo_rare"]:
		_ai_armadillo(ai_delta, to_p, dist)
	elif archetype == "ranged":
		_ai_ranged(ai_delta, to_p, dist)
	elif archetype == "rappy":
		_ai_rappy(ai_delta, to_p, dist)
	else:
		_ai_melee(ai_delta, to_p, dist)

	# Enemy-enemy & enemy-player soft body separation so packs fan out cleanly instead of overlapping!
	_apply_body_separation(delta)


func _ai_confused(delta: float) -> void:
	var par := get_parent()
	var best_sib: PSZEnemy = null
	var best_d := 11.0
	if par != null:
		for sib in par.get_children():
			if sib == self or not (sib is PSZEnemy):
				continue
			var other := sib as PSZEnemy
			if other._dead or other.hp <= 0:
				continue
			var d := Vector2(other.position.x - position.x, other.position.z - position.z).length()
			if d < best_d:
				best_d = d
				best_sib = other
	if best_sib != null:
		var to_s := best_sib.position - position
		to_s.y = 0.0
		var strike_r := hit_radius + best_sib.hit_radius + 1.4
		if best_d > strike_r:
			_move_grounded_forward(delta, to_s.normalized(), minf(move_speed, 2.2), "clip_walk", 1.1)
		else:
			rotation.y = lerp_angle(rotation.y, atan2(to_s.x, to_s.z) + PI, minf(1.0, delta * 8.0))
			if _confuse_atk_cd <= 0.0:
				_confuse_atk_cd = 1.35
				_play_random_attack_clip()
				var ff_dmg := maxi(1, int(round(float(get_effective_atp()) * 0.45)))
				best_sib.apply_damage(ff_dmg, to_s, false, Color(1.0, 0.88, 0.32))
		return
	_confuse_wander_cd -= delta
	if _confuse_wander_cd <= 0.0 or _confuse_wander_dir.length_squared() < 0.01:
		_confuse_wander_cd = randf_range(0.9, 1.7)
		var ang := randf() * TAU
		_confuse_wander_dir = Vector3(cos(ang), 0.0, sin(ang))
	_move_grounded_forward(delta, _confuse_wander_dir, minf(move_speed, 1.85), "clip_walk", 1.0)


func _apply_body_separation(delta: float) -> void:
	var par := get_parent()
	if par == null:
		return
	var sep := Vector3.ZERO
	for sib in par.get_children():
		if sib == self or not (sib is PSZEnemy):
			continue
		var other := sib as PSZEnemy
		if other._dead:
			continue
		var diff := position - other.position
		diff.y = 0.0
		var min_d := (hit_radius + other.hit_radius) * 0.92
		var d2 := diff.length_squared()
		if d2 < min_d * min_d:
			var dir := Vector3.ZERO
			if d2 > 0.0001:
				dir = diff / sqrt(d2)
			else:
				var ang := float(posmod(get_instance_id(), 360)) * PI / 180.0
				dir = Vector3(cos(ang), 0.0, sin(ang))
			sep += dir * (min_d - sqrt(d2)) * 0.65
	if target_player != null and is_instance_valid(target_player):
		var pdiff := position - target_player.position
		pdiff.y = 0.0
		var pmin := hit_radius + 0.55
		var pd2 := pdiff.length_squared()
		if pd2 < pmin * pmin and pd2 > 0.0001:
			sep += (pdiff / sqrt(pd2)) * (pmin - sqrt(pd2)) * 0.5
	if sep.length_squared() > 0.00001:
		var max_step := minf(sep.length(), 4.5 * delta)
		var next_p := position + sep.normalized() * max_step
		position = collision.resolve_move(position, next_p) if collision != null else next_p


func _move_grounded_forward(delta: float, desired_dir: Vector3, speed: float, walk_slot: String = "clip_walk", anim_spd: float = 1.35) -> void:
	# Authentic PSZ grounded locomotion: rotate cleanly toward travel direction, then step strictly forward
	# only once facing reasonably aligned — eliminates sideways ice-skating!
	var target_yaw := atan2(desired_dir.x, desired_dir.z) + PI
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 9.0))
	var yaw_err := absf(wrapf(target_yaw - rotation.y, -PI, PI))
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	if yaw_err < 0.85:
		var next_pos := position + fwd * speed * delta
		position = collision.resolve_move(position, next_pos) if collision != null else next_pos
	_play_clip(walk_slot, false, anim_spd)


func _ai_melee(delta: float, to_p: Vector3, dist: float) -> void:
	var is_leaper := (archetype == "leaper")
	var atk_trigger_range := hit_radius + (2.35 if is_leaper else 1.55)
	var atk_hit_range := hit_radius + (1.85 if is_leaper else 1.55)
	# Grounded stride speed matched to NSBCA walk/run cycle (never ice-skating!)
	var walk_spd := minf(move_speed, 2.35) * (1.15 if is_leaper else 0.92)
	var dir := (to_p / maxf(0.001, dist)) if dist > 0.01 else Vector3.FORWARD

	match _ai_state:
		"windup":
			# Plant feet, face player, brief telegraph before strike so player can dodge-roll!
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 10.0))
			_state_timer -= delta
			_model_root.position.y = 0.0
			_play_clip("clip_idle", false, 1.0)
			if _state_timer <= 0.0:
				_ai_state = "attack"
				_lunge_dir = -global_transform.basis.z
				_lunge_dir.y = 0.0
				_lunge_dir = _lunge_dir.normalized()
				_attack_hit_applied = false
				_hit_windows_fired.clear()
				_attack_clip_dur = _play_random_attack_clip()
				_atk_windows = get_clip_active_windows(_active_atk_clip)
				_state_timer = _attack_clip_dur
				PSZAudioFX.play_enemy_sfx(self, enemy_id, "attack")
		"attack":
			# Full non-interrupted attack animation with crisp strike windows from retail Pair 4 anim events!
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.1, _attack_clip_dur), 0.0, 1.0)
			# Only step forward during the lunge frames (0.20..0.52), feet planted before & after!
			if progress >= 0.18 and progress <= 0.52:
				var step_spd := (walk_spd * 2.15 if is_leaper else walk_spd * 0.55)
				var next_p := position + _lunge_dir * step_spd * delta
				position = collision.resolve_move(position, next_p) if collision != null else next_p
				if is_leaper:
					var arc_t := (progress - 0.18) / 0.34
					_model_root.position.y = maxf(0.0, sin(arc_t * PI) * 0.55)
			else:
				_model_root.position.y = lerpf(_model_root.position.y, 0.0, minf(1.0, delta * 14.0))

			# Active hit windows (zero damage in windup before start_frac, at most once per window inside [start_frac, end_frac])
			var m_dot := -1.0 if enemy_id == "frog_bomb" else 0.15
			for wi in range(_atk_windows.size()):
				var w: Dictionary = _atk_windows[wi]
				var sf := float(w.get("start_frac", 0.42))
				var ef := float(w.get("end_frac", 0.62))
				if not _hit_windows_fired.has(wi) and progress >= sf and progress <= ef:
					if can_hit_player_melee(atk_hit_range, m_dot):
						_hit_windows_fired[wi] = true
						_attack_hit_applied = true
						if enemy_id == "frog_bomb":
							# Authentic Bomb Frog self-destruct AoE!
							target_player.take_damage(int(round(float(get_effective_atp()) * 1.65)), "Fire", 999)
							PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.7, 0.0), PSZVFX.FX_EXPLOSION, 0.4, 1.4)
							apply_damage(99999, Vector3.ZERO)
							break
						elif enemy_id in ["gorilla", "gorilla_rare"]:
							var st_g := "Burn" if randf() < 0.28 else ""
							target_player.take_damage(int(round(float(get_effective_atp()) * (1.2 if _ov026_raged else 1.0))), "Fire", ata, st_g)
						elif enemy_id == "gorilla_female":
							var st_f := "Slow" if randf() < 0.30 else ""
							target_player.take_damage(int(round(float(get_effective_atp()) * (1.15 if _ov026_raged else 1.0))), "Ice", ata, st_f)
						else:
							target_player.take_damage(get_effective_atp(), "", ata)

			if _state_timer <= 0.0:
				_model_root.position.y = 0.0
				_ai_state = "recover"
				_state_timer = 0.65 if is_boss else randf_range(0.55, 0.90)
				_attack_cd = (1.55 if is_boss else randf_range(1.25, 1.85))
				_strafe_sign = -_strafe_sign if randf() < 0.5 else _strafe_sign
				_play_clip("clip_idle", false, 1.0)
		"recover":
			# Grounded post-attack pause (or wolf/hyena prowl using authentic _wlk_l / _wlk_r!)
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 6.0))
			_state_timer -= delta
			if _has_side_walk and dist < 6.5 and not is_boss:
				var side := Vector3(-dir.z, 0.0, dir.x) * _strafe_sign
				var sp := position + side * (walk_spd * 0.55) * delta
				position = collision.resolve_move(position, sp) if collision != null else sp
				_play_clip("clip_walk_l" if _strafe_sign > 0.0 else "clip_walk_r", false, 1.25)
			else:
				_play_clip("clip_idle", false, 1.0)
			if _state_timer <= 0.0:
				_ai_state = "chase"
		_:
			# CHASE / IDLE
			_model_root.position.y = 0.0
			if dist <= atk_trigger_range and _attack_cd <= 0.0:
				_ai_state = "windup"
				_state_timer = 0.36 if is_leaper else 0.28
				_play_clip("clip_idle", false, 1.0)
			elif dist < 24.0 and dist > hit_radius + 1.15:
				_move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.45)
			else:
				if dist < 24.0 and dist > 0.05:
					rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 7.0))
				_play_clip("clip_idle", false, 1.0)


func _ai_ranged(delta: float, to_p: Vector3, dist: float) -> void:
	var dir := (to_p / maxf(0.001, dist)) if dist > 0.01 else Vector3.FORWARD
	var walk_spd := minf(move_speed, 2.2)

	match _ai_state:
		"windup":
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 10.0))
			_state_timer -= delta
			_play_clip("clip_idle", false, 1.0)
			if _state_timer <= 0.0:
				_ai_state = "attack"
				_attack_hit_applied = false
				_hit_windows_fired.clear()
				_attack_clip_dur = _play_random_attack_clip()
				_atk_windows = get_clip_active_windows(_active_atk_clip)
				_state_timer = _attack_clip_dur
				PSZAudioFX.play_enemy_sfx(self, enemy_id, "attack")
		"attack":
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 6.0))
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.1, _attack_clip_dur), 0.0, 1.0)
			var fire_frac := float((_atk_windows[0] as Dictionary).get("start_frac", 0.42)) if not _atk_windows.is_empty() else 0.42
			if not _attack_hit_applied and progress >= fire_frac:
				_attack_hit_applied = true
				var wall_blk := collision != null and collision.valid and bool(collision.raycast_wall(position + Vector3.UP * 0.7, target_player.position + Vector3.UP * 0.7).get("blocked", false))
				if not wall_blk:
					var p_ref := target_player
					var dmg_atp := get_effective_atp()
					var enemy_ata_v := ata
					var aim_pos := target_player.position
					PSZVFX.spawn_projectile(get_parent() as Node3D, position, aim_pos, Color(1.0, 0.38, 0.22), func():
						if is_instance_valid(p_ref) and p_ref.position.distance_to(aim_pos) < 2.2:
							p_ref.take_damage(dmg_atp, "", enemy_ata_v)
					)
			if _state_timer <= 0.0:
				_ai_state = "recover"
				_state_timer = randf_range(0.65, 1.05)
				_attack_cd = randf_range(1.8, 2.5)
				_play_clip("clip_idle", false, 1.0)
		"recover":
			# Plant feet briefly before repositioning
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 6.0))
			_state_timer -= delta
			_play_clip("clip_idle", false, 1.0)
			if _state_timer <= 0.0:
				_ai_state = "chase"
		_:
			if dist > 10.5 and dist < 26.0:
				_move_grounded_forward(delta, dir, walk_spd, "clip_walk", 1.35)
			elif dist < 4.2:
				# Turn and walk away instead of sliding backwards!
				_move_grounded_forward(delta, -dir, walk_spd * 0.9, "clip_walk", 1.35)
			else:
				rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 8.0))
				_play_clip("clip_idle", false, 1.0)
			if dist <= 13.5 and _attack_cd <= 0.0:
				_ai_state = "windup"
				_state_timer = 0.34
				_play_clip("clip_idle", false, 1.0)


func _ai_rappy(delta: float, to_p: Vector3, dist: float) -> void:
	if hp < max_hp and dist < 14.0 and _ai_state != "attack":
		_move_grounded_forward(delta, (-to_p).normalized(), minf(move_speed, 2.6) * 1.2, "clip_walk", 1.6)
	else:
		_ai_melee(delta, to_p, dist)


func set_armadillo_roll_stage(stage_name: String) -> void:
	_roll_spin_state = stage_name
	var prev_armor := shell_armored
	shell_armored = stage_name in ["curl", "spin_charge", "decel"]
	if prev_armor != shell_armored:
		_refresh_label()


func _ai_armadillo(delta: float, to_p: Vector3, dist: float) -> void:
	# ov027 Rohjade / Rohcrysta 4-stage roll-spin cycle: curl -> spin_charge -> decel -> uncurl
	var dir := (to_p / maxf(0.001, dist)) if dist > 0.01 else Vector3.FORWARD
	if _roll_spin_state.is_empty():
		_roll_spin_cd = maxf(0.0, _roll_spin_cd - delta)
		if _roll_spin_cd <= 0.0 and dist >= 3.2 and dist <= 16.0:
			set_armadillo_roll_stage("curl")
			_roll_spin_timer = 0.55
			_roll_spin_dir = dir
			_attack_hit_applied = false
			rotation.y = atan2(dir.x, dir.z) + PI
			_play_clip("clip_attack", true, 1.1)
			return
		shell_armored = false
		_ai_melee(delta, to_p, dist)
		return

	_roll_spin_timer -= delta
	match _roll_spin_state:
		"curl":
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 12.0))
			_roll_spin_dir = (-global_transform.basis.z)
			_roll_spin_dir.y = 0.0
			_roll_spin_dir = _roll_spin_dir.normalized() if _roll_spin_dir.length() > 0.01 else Vector3.FORWARD
			if _roll_spin_timer <= 0.0:
				set_armadillo_roll_stage("spin_charge")
				_roll_spin_timer = 1.25
				PSZAudioFX.play_enemy_sfx(self, enemy_id, "attack")
		"spin_charge":
			var charge_spd := minf(8.5, move_speed * 2.6)
			var next_p := position + _roll_spin_dir * charge_spd * delta
			position = collision.resolve_move(position, next_p) if collision != null else next_p
			_model_root.rotation.x += delta * 14.0
			if not _attack_hit_applied and dist <= hit_radius + 1.45:
				_attack_hit_applied = true
				target_player.take_damage(int(round(float(get_effective_atp()) * 1.35)), "", ata)
			if _roll_spin_timer <= 0.0:
				set_armadillo_roll_stage("decel")
				_roll_spin_timer = 0.45
		"decel":
			var decel_spd := minf(3.2, move_speed)
			var next_d := position + _roll_spin_dir * decel_spd * delta
			position = collision.resolve_move(position, next_d) if collision != null else next_d
			_model_root.rotation.x = lerp_angle(_model_root.rotation.x, 0.0, minf(1.0, delta * 8.0))
			if _roll_spin_timer <= 0.0:
				set_armadillo_roll_stage("uncurl")
				_roll_spin_timer = 0.70
				_model_root.rotation.x = 0.0
		_:  # "uncurl" -> vulnerable post-spin window (shell_armored = false)
			_model_root.rotation.x = 0.0
			_play_clip("clip_idle", false, 1.0)
			if _roll_spin_timer <= 0.0:
				set_armadillo_roll_stage("")
				_roll_spin_cd = 4.2


func apply_debuff(debuff_name: String, dur: float = 15.0) -> void:
	match debuff_name:
		"Jellen":
			_jellen_timer = maxf(_jellen_timer, dur)
		"Zalure":
			_zalure_timer = maxf(_zalure_timer, dur)
	_refresh_label()


func apply_status(status_name: String, se_lv: int = 1) -> void:
	if status_name in ["Jellen", "Zalure"]:
		apply_debuff(status_name)
		return
	if is_boss:
		return
	var canon := ""
	match status_name:
		"Heat", "Burn", "Fire": canon = "Burn"
		"Ice", "Freeze": canon = "Freeze"
		"Stun", "Paralyze", "Lightning": canon = "Stun"
		"Dark", "Poison": canon = "Poison"
		"Light", "Confuse": canon = "Confuse"
		"Slow": canon = "Slow"
	if canon.is_empty():
		return
	# Non-stacking primary status (retail FUN_0203a458): reject if another primary status is active
	var nxt := PSZCombat.apply_status_non_stacking(active_status, canon)
	if nxt == active_status and not active_status.is_empty():
		return
	active_status = nxt
	_status_lv = clampi(se_lv, 1, 5)
	var extra_s := float(_status_lv - 1) * 0.45
	match canon:
		"Burn":
			_burn_timer = 5.0 + extra_s
			_burn_tick = 0.0
		"Freeze":
			_freeze_timer = 2.8 + extra_s * 0.75
		"Stun":
			_stun_timer = 2.0 + extra_s * 0.55
		"Poison":
			_poison_timer = 5.5 + extra_s
			_poison_tick = 0.0
		"Confuse":
			_confuse_timer = 5.0 + extra_s
			_confuse_wander_cd = 0.0
		"Slow":
			_slow_timer = 4.5 + extra_s
	_refresh_label()


func apply_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO, is_crit: bool = false, num_color: Color = Color.WHITE, from_remote: bool = false) -> bool:
	if _dead:
		return false
	if is_invulnerable() and amount < max_hp * 10:
		PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "NO EFFECT", Color(0.72, 0.76, 0.84))
		return false
	var dmg := maxi(1, amount)
	var col := Color(1.0, 0.92, 0.2) if is_crit else num_color
	if shell_armored and amount < max_hp * 10:
		dmg = maxi(1, int(round(float(dmg) * 0.10)))
		col = Color(0.68, 0.72, 0.80)
	hp = maxi(0, hp - dmg)
	_hit_flash = 0.25
	if not is_boss and _ai_state != "attack":
		_hurt_timer = 0.28
		_ai_state = "chase"
		_play_clip("clip_damage", true, 1.25)
	elif not is_boss:
		_play_clip("clip_damage", false, 1.2)
	_refresh_label()
	damaged.emit(self, dmg, hp, from_remote)

	var txt := ("%d!" % dmg) if is_crit else str(dmg)
	PSZVFX.spawn_damage_number(get_parent() as Node3D, position, txt, col)
	PSZVFX.spawn_glb_burst(get_parent() as Node3D, position + Vector3(0.0, 0.8, 0.0), PSZVFX.FX_EXHIT if is_crit else PSZVFX.FX_HIT, 0.28 if is_crit else 0.25, 1.0 if is_crit else 0.8)

	if knock_dir.length() > 0.01 and not is_boss:
		var kd := knock_dir
		kd.y = 0.0
		if kd.length() > 0.01:
			_knock_vel = kd.normalized() * 4.2
	if hp <= 0:
		_dead = true
		killed_by_remote = from_remote
		_dying_timer = 0.70
		_knock_vel = Vector3.ZERO
		if _hp_label != null:
			_hp_label.visible = false
		_play_clip("clip_death", true, 1.15)
		PSZAudioFX.play_enemy_sfx(self, enemy_id, "death")
		defeated.emit(self)
		return true
	PSZAudioFX.play_enemy_sfx(self, enemy_id, "hurt")
	return false


func force_remote_kill() -> void:
	if _dead:
		return
	apply_damage(maxi(1, hp), Vector3.ZERO, false, Color(0.35, 0.95, 1.0), true)
