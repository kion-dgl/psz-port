class_name PSZOctoDiabloController
extends RefCounted
## 1:1 Retail Phantasy Star Zero Octo Diablo Controller (ov021 / z_002).
## Encapsulates:
##   - (0, 0, 0) pit anchor in Mode 0, 7-channel rig (z_002 + 4x z_002_tt + 2x z_002_st)
##   - Half-HP Mode-0 clamp & 0 -> 2 -> 14 -> 18 -> 0 dive transition to Mode 1 outer rim orbit
##   - 0x0219FFF4 Ink/Frog spout table ([90,0,10] Normal Mode 0, [0,90,10] SH/Mode 1)
##     with spinning/bouncing o0b_kaeru frog projectile & Super Hard Big Canon (flag114)
##   - Center Suction (0.10/t, 8% damage cancel -> 181t stun) & Edge Suction (0.24/t)
##   - Swallow & Chew (hit[13]/30t) -> >5% part-0 Struggle Escape (EatCancel) vs >150t Vomit (0.70/t)
##   - Long Tentacle Grab (hit[9]) & Tear (20% damage -> torn count++ -> 60s -> 40s -> 20s CD)

const OCTO_ST_GLB := "res://assets/enemies/boss_octopus_st.glb"
const OCTO_TT_GLB := "res://assets/enemies/boss_octopus_tt.glb"
const OCTO_ST_ANIM := "res://data/animations/enemies/boss_octopus_st.tres"
const OCTO_TT_ANIM := "res://data/animations/enemies/boss_octopus_tt.tres"
const KAERU_GLB := "res://assets/enemies/o0b_kaeru.glb"
const FX_SUMI := "res://assets/effects/boss/ff_e_w_sumi.glb"
const FX_PSUMI := "res://assets/effects/boss/ef_e_w_psumi.glb"
const FX_GERO := "res://assets/effects/boss/ef_e_w_gero.glb"
const FX_CANON := "res://assets/effects/boss/ef_e_w_canon.glb"
const FX_IHL := "res://assets/effects/boss/ef_e_w_ihl.glb"
const FX_SHIBUKI := "res://assets/effects/boss/ef_e_w_shibuki.glb"

var boss: PSZBoss
var mode: int = 0                  # 0 = central pit (0,0,0), 1 = outer rim orbit
var dive_state: int = 0            # 0 = idle, 2 = dive down, 14 = underwater transit, 18 = erupt
var _dive_timer: float = 0.0
var _dive_target_pos: Vector3 = Vector3.ZERO
var flag114: bool = false           # Super Hard flag unlocking Big Canon + Mode-1 poison spout
var torn_count: int = 0            # entity+0x280 increments when long tentacles (parts 11..14) tear
var stun_ticks: int = 0            # 181t stun at 30 Hz when Center Suction is interrupted
var _stun_accum: float = 0.0

var long_tentacles: Array[Node3D] = []
var short_tentacles: Array[Node3D] = []
var tentacle_torn: Array[bool] = [false, false, false, false]
var tentacle_hp: Array[int] = [0, 0, 0, 0]

# Active Suction & Swallow / Tentacle Grab state
var suction_mode: String = ""      # "", "center", "edge"
var suction_timer: float = 0.0
var suction_dmg_taken: int = 0
var edge_suction_cd_timer: float = 0.0

var swallow_active: bool = false
var swallow_ticks: int = 0
var _swallow_accum: float = 0.0
var _swallow_chew_tick: int = 0
var swallow_part0_dmg: int = 0

var grab_timer: float = 0.0
var last_spout_kind: String = ""
var forced_spout_roll: float = -1.0  # >=0 deterministic test hook for roll_spout_kind()
var _orbit_angle: float = -PI * 0.5


static func get_edge_suction_cd_for_torn(n_torn: int) -> float:
	if n_torn >= 2:
		return 20.0
	if n_torn == 1:
		return 40.0
	return 60.0


func get_edge_suction_cd() -> float:
	return get_edge_suction_cd_for_torn(torn_count)


static func roll_spout_kind(is_sh: bool, cur_mode: int, roll_val: float = -1.0) -> String:
	var r := randf() if roll_val < 0.0 else roll_val
	# Retail 0x0219FFF4: [90, 0, 10] Normal Mode 0 -> Black Ink / Kaeru Frog; [0, 90, 10] SH or Mode 1 -> Poison / Kaeru Frog
	if r < 0.10:
		return "kaeru_frog"
	return "poison_ink" if (is_sh or cur_mode >= 1) else "black_ink"


func attach(p_boss: PSZBoss) -> void:
	boss = p_boss
	flag114 = GameState.selected_difficulty.to_upper().begins_with("SUPER")
	mode = 0
	dive_state = 0
	torn_count = 0
	stun_ticks = 0
	suction_mode = ""
	swallow_active = false
	grab_timer = 0.0
	boss.position = Vector3.ZERO
	boss.hit_radius = maxf(boss.hit_radius, 10.8)  # Mode-0 center pit rim (s02z_na1 planks sit at r>=10.7m; tentacles drape onto rim)
	var per_t_hp := maxi(1, int(round(float(boss.max_hp) * 0.20)))
	tentacle_hp = [per_t_hp, per_t_hp, per_t_hp, per_t_hp]
	tentacle_torn = [false, false, false, false]
	_build_tentacle_channels()


func _load_anim_player(root: Node, anim_path: String, clip_hint: String) -> AnimationPlayer:
	var lib := PSZAssetLoader.load_animation_library(anim_path)
	if lib == null or lib.get_animation_list().is_empty():
		return null
	var skel := _find_skel(root)
	if skel == null or skel.get_parent() == null:
		return null
	var ap := AnimationPlayer.new()
	ap.name = "TentacleNSBCA"
	skel.get_parent().add_child(ap)
	ap.add_animation_library("t", lib)
	var chosen := String(lib.get_animation_list()[0])
	for a in lib.get_animation_list():
		var nm := String(a)
		if nm.to_lower().contains(clip_hint):
			chosen = nm
			break
	var anim := lib.get_animation(chosen)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play("t/" + chosen)
	return ap


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null


func _build_tentacle_channels() -> void:
	if boss == null or boss._model_root == null:
		return
	for t in long_tentacles:
		if is_instance_valid(t):
			t.queue_free()
	for t in short_tentacles:
		if is_instance_valid(t):
			t.queue_free()
	long_tentacles.clear()
	short_tentacles.clear()

	# 4x Long Tentacles (z_002_tt, parts 11..14) flanking the central pit ring
	# Native boss_octopus_tt.glb spans Z=[0, 26.13m]; scale 0.56x Z (~14.6m) drapes cleanly over r=[11.6..18m] planks without clipping camera!
	var tt_coords := [
		Vector3(-3.0, 0.0, 2.8),
		Vector3(3.0, 0.0, 2.8),
		Vector3(-3.2, 0.0, -2.8),
		Vector3(3.2, 0.0, -2.8),
	]
	var tt_pack := PSZAssetLoader.load_model_packed(OCTO_TT_GLB)
	if tt_pack != null:
		for i in range(4):
			var wrap := Node3D.new()
			wrap.name = "OctoLongTentacle_%d" % i
			wrap.position = tt_coords[i]
			wrap.rotation.y = atan2(tt_coords[i].x, tt_coords[i].z)
			wrap.scale = Vector3(0.62, 0.62, 0.56)
			var inst := tt_pack.instantiate()
			wrap.add_child(inst)
			_load_anim_player(inst, OCTO_TT_ANIM, "_wat")
			boss._model_root.add_child(wrap)
			long_tentacles.append(wrap)

	# 2x Short Front Flanking Tentacles (z_002_st -> active in Mode 1 edge phase, hidden in Mode 0 pit)
	var st_coords := [Vector3(-3.0, 0.0, 1.8), Vector3(3.0, 0.0, 1.8)]
	var st_pack := PSZAssetLoader.load_model_packed(OCTO_ST_GLB)
	if st_pack != null:
		for i in range(2):
			var wrap := Node3D.new()
			wrap.name = "OctoShortTentacle_%d" % i
			wrap.position = st_coords[i]
			wrap.rotation.y = -0.35 if i == 0 else 0.35
			wrap.scale = Vector3(0.45, 0.45, 0.45)
			wrap.visible = false
			var inst := st_pack.instantiate()
			wrap.add_child(inst)
				_load_anim_player(inst, OCTO_ST_ANIM, "_wat")
				boss._model_root.add_child(wrap)
				short_tentacles.append(wrap)


func _release_player_restraint(push_out: float = 0.0, fx_path: String = "") -> void:
	if boss == null or boss.target_player == null or not is_instance_valid(boss.target_player):
		return
	var p := boss.target_player
	p.set_restrained(false)
	var out_dir := p.position - boss.position
	out_dir.y = 0.0
	if out_dir.length() < 0.1:
		out_dir = Vector3(0.0, 0.0, 1.0)
	out_dir = out_dir.normalized()
	var target_xz := Vector2(p.position.x + out_dir.x * maxf(1.5, push_out), p.position.z + out_dir.z * maxf(1.5, push_out))
	if boss.collision != null and boss.collision.valid:
		target_xz = boss.collision.find_nearest_walkable(target_xz)
	p.position = Vector3(target_xz.x, 0.0, target_xz.y)
	if not fx_path.is_empty():
		_spawn_fx_burst(p.position + Vector3(0.0, 0.6, 0.0), fx_path, 0.85, 1.4)


func _spawn_fx_burst(pos: Vector3, fx_path: String, dur: float = 0.7, sc: float = 1.2) -> void:
	if boss == null or boss.get_parent() == null:
		return
	PSZVFX.spawn_glb_burst(boss.get_parent() as Node3D, pos, fx_path if PSZAssetLoader.exists(fx_path) else PSZVFX.FX_EXPLOSION, dur, sc)


func on_boss_defeated() -> void:
	var had_restraint := swallow_active or grab_timer > 0.0 or not suction_mode.is_empty()
	var was_swallowed := swallow_active
	swallow_active = false
	grab_timer = 0.0
	suction_mode = ""
	suction_timer = 0.0
	suction_dmg_taken = 0
	stun_ticks = 0
	dive_state = 0
	if had_restraint or (boss != null and boss.target_player != null and is_instance_valid(boss.target_player) and boss.target_player.is_restrained):
		_release_player_restraint(2.5 if was_swallowed else 0.0)


func on_before_damage(raw_amount: int) -> Dictionary:
	# Handle Mode-0 half-HP clamp + dive trigger, Center Suction interrupt, Swallow Escape, and Long Tentacle Tear
	if raw_amount >= boss.max_hp * 2:
		if swallow_active or grab_timer > 0.0 or not suction_mode.is_empty():
			on_boss_defeated()
		return {"amount": raw_amount, "clamp_min": 0}

	if suction_mode == "center":
		suction_dmg_taken += raw_amount
		if suction_dmg_taken >= int(round(float(boss.max_hp) * 0.08)):
			suction_mode = ""
			suction_timer = 0.0
			stun_ticks = 181
			_stun_accum = 0.0
			boss.boss_announcement.emit("%s interrupted during Suction — STUNNED (181t)!" % boss.display_name)
			PSZAudioFX.play_enemy_sfx(boss, "boss_octopus", "hurt")

	if swallow_active:
		swallow_part0_dmg += raw_amount
		if swallow_part0_dmg > int(round(float(boss.max_hp) * 0.05)):
			swallow_active = false
			suction_mode = ""
			_release_player_restraint(3.2, FX_SHIBUKI)
			boss.boss_announcement.emit("EatCancel! Broke free from %s's jaws!" % boss.display_name)

	# Tear a Long Tentacle (parts 11..14) once each 20% damage threshold is exceeded
	for i in range(4):
		if not tentacle_torn[i]:
			tentacle_hp[i] -= raw_amount
			if tentacle_hp[i] <= 0:
				tentacle_torn[i] = true
				torn_count += 1
				if i < long_tentacles.size() and is_instance_valid(long_tentacles[i]):
					long_tentacles[i].visible = false
					_spawn_fx_burst(long_tentacles[i].global_position if long_tentacles[i].is_inside_tree() else boss.position, FX_SHIBUKI, 0.8, 1.5)
				boss.boss_announcement.emit("Long Tentacle TORN (%d)! Edge Suction CD -> %ds!" % [torn_count, int(get_edge_suction_cd())])
			break

	var clamp_min := 0
	if mode == 0:
		var half := boss.max_hp / 2
		clamp_min = half
		if boss.hp - raw_amount <= half and dive_state == 0:
			boss._phase = 2
			dive_state = 2
			_dive_timer = 1.65
			suction_mode = ""
			if swallow_active:
				swallow_active = false
				_release_player_restraint(3.0)
			# Surface right beside the outer octagon plank edge (outer water r=24.5m) facing inward!
			var ang := atan2(boss.target_player.position.z, boss.target_player.position.x) if boss.target_player != null else 0.0
			_orbit_angle = ang
			_dive_target_pos = Vector3(cos(ang) * 24.5, 0.0, sin(ang) * 24.5)
			boss.boss_announcement.emit("%s DIVES TO OUTER RIM (Mode 1)!" % boss.display_name.to_upper())
			PSZAudioFX.play_octo_sfx(boss, "appear")
			_spawn_fx_burst(boss.position + Vector3(0.0, 0.6, 0.0), FX_SHIBUKI, 0.9, 1.8)
	return {"amount": raw_amount, "clamp_min": clamp_min}


func tick(delta: float) -> bool:
	if boss == null or boss._dead or boss.target_player == null:
		return true
	if edge_suction_cd_timer > 0.0:
		edge_suction_cd_timer = maxf(0.0, edge_suction_cd_timer - delta)

	# 1. Center Suction Stun (181 ticks @ 30 Hz)
	if stun_ticks > 0:
		_stun_accum += delta * 30.0
		var dec := int(_stun_accum)
		if dec > 0:
			_stun_accum -= float(dec)
			stun_ticks = maxi(0, stun_ticks - dec)
		if boss._model_root != null:
			boss._model_root.position.y = lerpf(boss._model_root.position.y, -0.65, minf(1.0, delta * 8.0))
		return true

	# 2. Dive transition 0 -> 2 -> 14 -> 18 -> 0 (Mode 0 pit -> Mode 1 outer rim)
	if dive_state != 0:
		_dive_timer = maxf(0.0, _dive_timer - delta)
		if _dive_timer > 1.25:
			dive_state = 2
			if boss._model_root != null:
				boss._model_root.position.y = lerpf(0.0, -5.0, (1.65 - _dive_timer) / 0.40)
		elif _dive_timer > 0.45:
			dive_state = 14
			boss.position = boss.position.lerp(_dive_target_pos, minf(1.0, delta * 5.0))
			if boss._model_root != null:
				boss._model_root.position.y = -5.0
		elif _dive_timer > 0.0:
			dive_state = 18
			boss.position = _dive_target_pos
			if boss._model_root != null:
				boss._model_root.position.y = lerpf(-5.0, 0.0, (0.45 - _dive_timer) / 0.45)
		else:
			dive_state = 0
			mode = 1
			boss._phase = 2
			boss._special_cd = minf(boss._special_cd, 1.0)
			boss.position = _dive_target_pos
			boss.hit_radius = 6.2
			for lt_nd in long_tentacles:
				if is_instance_valid(lt_nd):
					lt_nd.visible = false
			for st_nd in short_tentacles:
				if is_instance_valid(st_nd):
					st_nd.visible = true
			if boss._model_root != null:
				boss._model_root.position.y = 0.0
			_spawn_fx_burst(boss.position + Vector3(0.0, 0.6, 0.0), FX_SHIBUKI, 0.9, 1.8)
			PSZAudioFX.play_octo_sfx(boss, "appear")
		return true

	if boss._model_root != null and absf(boss._model_root.position.y) > 0.01:
		boss._model_root.position.y = lerpf(boss._model_root.position.y, 0.0, minf(1.0, delta * 8.0))

	# 3. Active Swallow & Chew / EatCancel / >150t Vomit
	if swallow_active:
		var p := boss.target_player
		_swallow_accum += delta * 30.0
		var tstep := int(_swallow_accum)
		if tstep > 0:
			_swallow_accum -= float(tstep)
			swallow_ticks += tstep
			_swallow_chew_tick += tstep
			if _swallow_chew_tick >= 30:
				_swallow_chew_tick -= 30
				p.take_damage(int(round(float(boss.get_effective_atp()) * 0.45)), "", boss.ata)
				PSZAudioFX.play_octo_sfx(boss, "eat")
		if p.restraint_struggle_hits >= 5 or swallow_part0_dmg > int(round(float(boss.max_hp) * 0.05)):
			swallow_active = false
			_release_player_restraint(3.2, FX_SHIBUKI)
			boss.boss_announcement.emit("EatCancel! Escaped %s's jaws!" % boss.display_name)
			return true
		if swallow_ticks > 150:
			swallow_active = false
			_release_player_restraint(7.5, FX_GERO)
			p._invuln_timer = 0.0
			p.take_damage(int(round(float(boss.get_effective_atp()) * 1.10)), "Dark", boss.ata, "Poison")
			if p.status_effect.is_empty():
				p.apply_status_effect("Poison", 8.0)
			PSZAudioFX.play_octo_sfx(boss, "vomit")
			boss.boss_announcement.emit("%s VOMIT EJECTION! (0.70/t + Poison)" % boss.display_name.to_upper())
		return true

	# 4. Active Long Tentacle Grab
	if grab_timer > 0.0:
		grab_timer = maxf(0.0, grab_timer - delta)
		if boss.target_player.restraint_struggle_hits >= 4 or grab_timer <= 0.0:
			grab_timer = 0.0
			_release_player_restraint(2.5)
		return true

	# 5. Active Suction (Center 0.10/t vs Edge 0.24/t)
	if not suction_mode.is_empty():
		suction_timer -= delta
		var p := boss.target_player
		var pull_dir := boss.position - p.position
		pull_dir.y = 0.0
		var dist := pull_dir.length()
		var rate := 0.10 if suction_mode == "center" else 0.24
		if dist > 0.5:
			p.apply_external_pull(pull_dir.normalized() * (rate * 30.0 * delta))
		if suction_mode == "edge" and dist <= 3.0:
			suction_mode = ""
			suction_timer = 0.0
			swallow_active = true
			swallow_ticks = 0
			_swallow_accum = 0.0
			_swallow_chew_tick = 0
			swallow_part0_dmg = 0
			var anchor := boss.position + (p.position - boss.position).normalized() * 1.6
			anchor.y = 0.0
			p.set_restrained(true, anchor)
			PSZAudioFX.play_octo_sfx(boss, "eat")
			boss.boss_announcement.emit("%s SWALLOWED YOU! Attack to Struggle Escape (EatCancel)!" % boss.display_name.to_upper())
			return true
		if suction_timer <= 0.0:
			if suction_mode == "edge" and dist < 5.0:
				p.take_damage(int(round(float(boss.get_effective_atp()) * 1.15)), "", boss.ata)
			elif suction_mode == "center" and dist < 4.5:
				p.take_damage(int(round(float(boss.get_effective_atp()) * 0.85)), "", boss.ata)
				_spawn_fx_burst(boss.position + Vector3(0.0, 0.6, 0.0), FX_SHIBUKI, 0.6, 1.4)
			suction_mode = ""
		return true

	# 6. Face player in pit (Mode 0 stays anchored at 0,0,0!) or Mode 1 rim facing center
	var to_p := boss.target_player.position - boss.position
	to_p.y = 0.0
	if to_p.length() > 0.05:
		boss.rotation.y = lerp_angle(boss.rotation.y, atan2(to_p.x, to_p.z) + PI, minf(1.0, delta * 5.0))
	if mode == 0 and boss.position.length() > 0.15:
		boss.position = boss.position.lerp(Vector3.ZERO, minf(1.0, delta * 6.0))
	boss.hit_radius = 10.8 if mode == 0 else 6.2
	boss._play_clip("clip_idle", false, 1.0)
	return true


func pick_move() -> String:
	var kit: Array[String] = ["Ink Spout", "Center Suction", "Long Tentacle Grab", "Tentacle Spin"]
	if edge_suction_cd_timer <= 0.0:
		kit.append("Edge Suction")
	if flag114:
		kit.append("Big Canon")
	if mode >= 1:
		kit.append("5-Way Ink Fan")
	return kit[randi() % kit.size()]


func execute_move(move_name: String) -> void:
	if boss == null or boss.target_player == null:
		return
	var p := boss.target_player
	var par := boss.get_parent() as Node3D
	var eff_atp := boss.get_effective_atp()

	match move_name:
		"Ink Spout":
			var kind := roll_spout_kind(flag114, mode, forced_spout_roll)
			last_spout_kind = kind
			if kind == "kaeru_frog":
				_spawn_kaeru_frog_projectile(p.position, eff_atp)
			else:
				var is_poi := (kind == "poison_ink")
				var fx := FX_PSUMI if is_poi else FX_SUMI
				var col := Color(0.65, 0.25, 0.95) if is_poi else Color(0.20, 0.25, 0.35)
				var aim := p.position
				PSZVFX.spawn_projectile(par, boss.position + Vector3(0.0, 1.5, 0.0), aim, col, func():
					if is_instance_valid(boss) and not boss._dead and is_instance_valid(p) and p.position.distance_to(aim) < 2.4:
						p.take_damage(int(round(float(eff_atp) * 0.95)), "Dark" if is_poi else "", boss.ata, "Poison" if is_poi else "")
				, fx if PSZAssetLoader.exists(fx) else "")
				PSZAudioFX.play_octo_sfx(boss, "attack")
		"5-Way Ink Fan":
			for k in range(-2, 3):
				var spread := (p.position - boss.position).rotated(Vector3.UP, float(k) * 0.24)
				var aim := boss.position + spread
				PSZVFX.spawn_projectile(par, boss.position + Vector3(0.0, 1.5, 0.0), aim, Color(0.65, 0.25, 0.95), func():
					if is_instance_valid(boss) and not boss._dead and is_instance_valid(p) and p.position.distance_to(aim) < 2.2:
						p.take_damage(int(round(float(eff_atp) * 0.90)), "Dark", boss.ata, "Poison")
				, FX_PSUMI if PSZAssetLoader.exists(FX_PSUMI) else "")
			PSZAudioFX.play_octo_sfx(boss, "spin")
		"Big Canon":
			var aim := p.position
			PSZVFX.spawn_projectile(par, boss.position + Vector3(0.0, 1.6, 0.0), aim, Color(0.25, 0.90, 1.0), func():
				if is_instance_valid(boss) and not boss._dead and is_instance_valid(p) and p.position.distance_to(aim) < 2.8:
					p.take_damage(int(round(float(eff_atp) * 1.65)), "Water", boss.ata)
			, FX_CANON if PSZAssetLoader.exists(FX_CANON) else "")
			PSZAudioFX.play_octo_sfx(boss, "bigcanon")
			boss.boss_announcement.emit("%s fires BIG CANON!" % boss.display_name)
		"Center Suction":
			suction_mode = "center"
			suction_timer = 2.2
			suction_dmg_taken = 0
			_spawn_fx_burst(boss.position + Vector3(0.0, 0.8, 0.0), FX_IHL, 2.2, 2.0)
			PSZAudioFX.play_octo_sfx(boss, "drain")
			boss.boss_announcement.emit("%s initiates CENTER SUCTION! Hit it (8%% HP) to stun (181t)!" % boss.display_name)
		"Edge Suction":
			suction_mode = "edge"
			suction_timer = 3.6
			suction_dmg_taken = 0
			edge_suction_cd_timer = get_edge_suction_cd()
			_spawn_fx_burst(boss.position + Vector3(0.0, 0.8, 0.0), FX_IHL, 2.4, 2.2)
			PSZAudioFX.play_octo_sfx(boss, "drain")
			boss.boss_announcement.emit("%s initiates EDGE SUCTION (CD: %ds)!" % [boss.display_name, int(edge_suction_cd_timer)])
		"Long Tentacle Grab":
			PSZAudioFX.play_octo_sfx(boss, "clows")
			var dist := boss.position.distance_to(p.position)
			if dist <= 16.5:
				grab_timer = 1.65
				p.set_restrained(true, p.position)
				p.take_damage(int(round(float(eff_atp) * 0.85)), "", boss.ata)
				boss.boss_announcement.emit("%s SNARED YOU WITH A TENTACLE! Struggle free!" % boss.display_name)
			else:
				boss._spawn_shockwave_vfx(5.0, Color(0.55, 0.25, 0.90))
		_:  # "Tentacle Spin"
			PSZAudioFX.play_octo_sfx(boss, "spin")
			var spin_r := 15.5 if mode == 0 else 9.5
			boss._spawn_shockwave_vfx(spin_r, Color(0.25, 0.80, 1.0))
			if boss.position.distance_to(p.position) <= spin_r:
				var out_d := p.position - boss.position
				out_d.y = 0.0
				p.apply_external_pull((out_d.normalized() if out_d.length() > 0.1 else Vector3.BACK) * 3.8)
				p.take_damage(int(round(float(eff_atp) * 1.25)), "", boss.ata)


func _spawn_kaeru_frog_projectile(target_pos: Vector3, eff_atp: int) -> void:
	PSZAudioFX.play_octo_sfx(boss, "frog")
	boss.boss_announcement.emit("%s launched a Bouncing KAERU FROG!" % boss.display_name)
	var par := boss.get_parent() as Node3D
	var p := boss.target_player
	var end_p := Vector3(target_pos.x, 0.0, target_pos.z)
	if par == null or DisplayServer.get_name() == "headless":
		if is_instance_valid(p) and p.position.distance_to(end_p) < 2.6:
			p.take_damage(int(round(float(eff_atp) * 1.15)), "", boss.ata, "Poison")
		return
	var frog := Node3D.new()
	frog.name = "KaeruFrogProjectile"
	frog.position = boss.position + Vector3(0.0, 0.8, 0.0)
	var f_inst := PSZAssetLoader.instantiate_model(KAERU_GLB)
	if f_inst != null:
		frog.add_child(f_inst)
	par.add_child(frog)
	var start_p := frog.position
	var tw := frog.create_tween()
	tw.tween_method(func(t: float):
		if not is_instance_valid(frog):
			return
		var xz := start_p.lerp(end_p, t)
		xz.y = absf(sin(t * PI * 3.0)) * 1.5
		frog.position = xz
		frog.rotation.y = t * TAU * 4.0
	, 0.0, 1.0, 1.25)
	tw.tween_callback(func():
		if is_instance_valid(frog):
			if is_instance_valid(boss) and not boss._dead and is_instance_valid(p) and p.position.distance_to(frog.position) < 2.8:
				p.take_damage(int(round(float(eff_atp) * 1.15)), "", boss.ata, "Poison")
			if is_instance_valid(par):
				PSZVFX.spawn_glb_burst(par, frog.position + Vector3(0.0, 0.4, 0.0), FX_PSUMI if PSZAssetLoader.exists(FX_PSUMI) else PSZVFX.FX_EXPLOSION, 0.55, 1.2)
			frog.queue_free()
	)
