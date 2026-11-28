class_name PSZPartnerNPC
extends Node3D
## Authentic PSZ AI Party Companion (Kai, Sarisa, Ogi, Reve — apc/apc_param.zarc + apc_db.json).
## Uses difficulty-tiered ROM weapons/armors, tactics, PSZCombat math, destructible HP & Moon/Resta revival.

const PLAYER_COMMON_ANIMS := "res://data/animations/player_common_anims.tres"

const PARTNER_SPECS: Dictionary = {
	"kai": {
		"name": "Kai",
		"model": "res://assets/players/pc_a01_000.glb",
		"weapon": "res://assets/weapons/wgbr02_1_o.glb",
		"city_lib": "res://data/animations/player/city_m.tres",
		"wpn_lib": "res://data/animations/weapons/m/gunblade.tres",
		"ranged": false,
		"healer": false,
		"base_hp": 180,
		"atp": 52,
		"dfp": 24,
		"mst": 38,
		"ata": 195,
		"evp": 45,
		"range": 2.4,
		"color": Color(1.0, 0.78, 0.35),
		"quips": ["Leave this one to me!", "Here I go! Gunblade!", "Nice combo, partner!"],
	},
	"sarisa": {
		"name": "Sarisa",
		"model": "res://assets/players/pc_a00_000.glb",
		"weapon": "res://assets/weapons/wwan01_1_o.glb",
		"city_lib": "res://data/animations/player/city_w.tres",
		"wpn_lib": "res://data/animations/weapons/w/wand.tres",
		"ranged": true,
		"healer": true,
		"base_hp": 150,
		"atp": 36,
		"dfp": 18,
		"mst": 88,
		"ata": 185,
		"evp": 55,
		"range": 7.5,
		"color": Color(1.0, 0.72, 0.88),
		"quips": ["Resta! Hang in there!", "Foie!", "I've got your back!"],
	},
	"ogi": {
		"name": "Ogi",
		"model": "res://assets/players/pc_a02_000.glb",
		"weapon": "res://assets/weapons/wrfr03_1_b.glb",
		"city_lib": "res://data/animations/player/city_m.tres",
		"wpn_lib": "res://data/animations/weapons/m/rifle.tres",
		"ranged": true,
		"healer": false,
		"base_hp": 220,
		"atp": 50,
		"dfp": 34,
		"mst": 0,
		"ata": 235,
		"evp": 40,
		"range": 9.5,
		"color": Color(0.55, 0.85, 1.0),
		"quips": ["Target locked.", "Engaging hostile.", "Covering fire active."],
	},
	"reve": {
		"name": "Reve",
		"model": "res://assets/players/pc_a03_000.glb",
		"weapon": "res://assets/weapons/wdsn03_1_b.glb",
		"city_lib": "res://data/animations/player/city_m.tres",
		"wpn_lib": "res://data/animations/weapons/m/double_saber.tres",
		"ranged": false,
		"healer": false,
		"base_hp": 175,
		"atp": 60,
		"dfp": 22,
		"mst": 72,
		"ata": 205,
		"evp": 62,
		"range": 2.6,
		"color": Color(0.75, 0.65, 1.0),
		"quips": ["Out of my way.", "Don't slow me down.", "Hmph. Easy."],
	},
}

enum Tactic { FREE, ATTACK, SAFETY, HEAL }

var partner_id: String = "kai"
var display_name: String = "Kai"
var collision: PSZCollision
var follow_player: PSZPlayer
var stage_ref: Node
var tactic: Tactic = Tactic.FREE

var hp: int = 180
var max_hp: int = 180
var atp: int = 52
var dfp: int = 24
var mst: int = 38
var ata: int = 195
var evp: int = 45
var incapacitated: bool = false

var _spec: Dictionary = {}
var _apc_db: Dictionary = {}
var _equipped_weapon: Dictionary = {}
var _model_root: Node3D
var weapon_mount: Node3D
var _anim_player: AnimationPlayer
var _cur_anim: String = ""
var _attack_cd: float = 0.8
var _heal_cd: float = 4.0
var _revive_cd: float = 0.0
var _follow_offset: Vector3 = Vector3(1.6, 0.0, 1.2)
var cutscene_controlled: bool = false


func play_cutscene_anim(anim_name: String) -> void:
	_play(anim_name)


func setup(p_id: String, p_col: PSZCollision, p_player: PSZPlayer, p_stage: Node, slot_idx: int = 0) -> void:
	GameState.db.ensure_loaded()
	partner_id = p_id
	_spec = PARTNER_SPECS.get(p_id, PARTNER_SPECS["kai"])
	_apc_db = GameState.db.apc_partners_by_id.get(p_id, {})
	display_name = str(_apc_db.get("name", _spec.get("name", "Kai")))
	collision = p_col
	follow_player = p_player
	stage_ref = p_stage
	_follow_offset = Vector3(1.6 if (slot_idx % 2 == 0) else -1.6, 0.0, 1.3 + float(slot_idx) * 0.6)

	var wpath := str(_spec.get("weapon", ""))
	var diff := GameState.selected_difficulty.to_upper()
	var plv := p_player.character.level if (p_player != null and p_player.character != null) else 1
	var tier := clampi(int(maxi(0, plv - 1) / 5) + (6 if diff == "HARD" else (12 if diff.begins_with("SUPER") else 0)), 0, 19)
	var mult := GameState.get_difficulty_multiplier()
	max_hp = int(round(float(_spec.get("base_hp", 180)) * mult + float(plv) * 14.0))
	hp = max_hp
	atp = int(round((float(_spec.get("atp", 50)) + float(plv) * 5.5) * (1.0 + float(tier) * 0.05)))
	dfp = int(round((float(_spec.get("dfp", 22)) + float(plv) * 2.5) * (1.0 + float(tier) * 0.05)))
	mst = int(round((float(_spec.get("mst", 35)) + float(plv) * 4.5) * (1.0 + float(tier) * 0.05)))
	ata = int(_spec.get("ata", 190)) + plv * 2
	evp = int(_spec.get("evp", 45)) + plv * 2

	# Equip retail weapon/armor tier from apc_db.json
	var tier_wpns: Array = _apc_db.get("equip_weapons_by_tier", [])
	if not tier_wpns.is_empty():
		var t_row: Dictionary = tier_wpns[clampi(tier, 0, tier_wpns.size() - 1)]
		var w_cands: Array = t_row.get("weapons", [])
		if not w_cands.is_empty():
			var wid := str((w_cands[0] as Dictionary).get("item_id", ""))
			if not wid.is_empty():
				_equipped_weapon = GameState.db.get_weapon(wid)
				atp += int(_equipped_weapon.get("atp", 0))
				mst += int(_equipped_weapon.get("mst", 0))
				ata += int(_equipped_weapon.get("ata", 0))
				var mdl := str(_equipped_weapon.get("model", ""))
				if not mdl.is_empty() and PSZAssetLoader.exists(mdl):
					wpath = mdl

	var tier_arms: Array = _apc_db.get("equip_armors_by_tier", [])
	if not tier_arms.is_empty():
		var a_row: Dictionary = tier_arms[clampi(tier, 0, tier_arms.size() - 1)]
		var aid := str(a_row.get("armor_id", ""))
		if not aid.is_empty():
			var arm := GameState.db.get_armor(aid)
			dfp += int(arm.get("dfp", 0))
			evp += int(arm.get("evp", 0))

	_model_root = Node3D.new()
	_model_root.rotation.y = PI
	add_child(_model_root)

	var mpath := str(_spec.get("model", ""))
	if not mpath.is_empty():
		var inst := PSZAssetLoader.instantiate_model(mpath)
		if inst != null:
			_model_root.add_child(inst)
			var skel := _find_skel(inst)
			if skel != null:
				_setup_anims(skel)
				_attach_weapon(skel, wpath)
				_play("wpn/wait" if (_anim_player != null and _anim_player.has_animation("wpn/wait")) else "city/wait")


func _setup_anims(skel: Skeleton3D) -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	skel.get_parent().add_child(_anim_player)
	var clib := PSZAssetLoader.load_animation_library(PLAYER_COMMON_ANIMS)
	if clib != null:
		_anim_player.add_animation_library("common", clib)
	var cpath := str(_spec.get("city_lib", ""))
	var cl := PSZAssetLoader.load_animation_library(cpath)
	if cl != null:
		_anim_player.add_animation_library("city", cl)
	var wpath := str(_apc_db.get("wpn_lib", _spec.get("wpn_lib", "")))
	var wl := PSZAssetLoader.load_animation_library(wpath)
	if wl != null:
		_anim_player.add_animation_library("wpn", wl)


func _attach_weapon(skel: Skeleton3D, wpath: String) -> void:
	var packed := PSZAssetLoader.load_model_packed(wpath)
	if packed == null:
		return
	var mount: Node3D = null
	var hand_idx := skel.find_bone("080_RWeapon")
	if hand_idx < 0:
		hand_idx = skel.find_bone("loc_hand_r")
	if hand_idx < 0:
		hand_idx = skel.find_bone("jnt_hand_r")
	if hand_idx >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "RightHandAttachment"
		ba.bone_idx = hand_idx
		ba.bone_name = skel.get_bone_name(hand_idx)
		skel.add_child(ba)
		mount = ba
	else:
		mount = Node3D.new()
		mount.name = "WeaponMountFallback"
		mount.position = Vector3(-0.32, 0.9, 0.2)
		_model_root.add_child(mount)
	weapon_mount = mount
	var winst := packed.instantiate()
	if not (mount is BoneAttachment3D) and winst is Node3D:
		(winst as Node3D).rotation_degrees = Vector3(-75.0, 0.0, 0.0)
	mount.add_child(winst)


func _play(anim_name: String) -> void:
	if _anim_player == null or _cur_anim == anim_name:
		return
	if _anim_player.has_animation(anim_name):
		_cur_anim = anim_name
		_anim_player.play(anim_name, 0.12)


func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var f := _find_skel(c)
		if f != null:
			return f
	return null


func apply_damage(enemy_atp: int, enemy_ata: int = 190) -> int:
	if incapacitated:
		return 0
	var dmg := PSZCombat.calc_enemy_damage(enemy_atp, dfp, 1.0, enemy_ata, evp, 0, 1.0, true)
	if dmg <= 0:
		PSZVFX.spawn_damage_number(get_parent() as Node3D, position, "DODGE", Color(0.8, 0.9, 1.0))
		return 0
	hp = maxi(0, hp - dmg)
	PSZVFX.spawn_damage_number(get_parent() as Node3D, position, str(dmg), Color(1.0, 0.55, 0.35))
	if hp <= 0:
		incapacitated = true
		_revive_cd = 15.0
		_cur_anim = ""
		_play("wpn/die" if (_anim_player != null and _anim_player.has_animation("wpn/die")) else "city/wait")
		if follow_player != null:
			follow_player.status_message.emit("%s fell in battle! (Use Moon Atomizer or Resta to revive)" % display_name)
	return dmg


func can_revive_player() -> bool:
	return not incapacitated and hp > 0


func perform_player_revive(p: PSZPlayer) -> void:
	if p == null or not is_instance_valid(p):
		return
	var to_p := p.position - position
	to_p.y = 0.0
	if to_p.length() > 2.8:
		var dest := p.position - to_p.normalized() * 1.8
		position = collision.resolve_move(position, dest) if collision != null else dest
	if to_p.length() > 0.05:
		rotation.y = atan2(to_p.x, to_p.z) + PI
	_cur_anim = ""
	_play("wpn/atk1" if _anim_player != null and _anim_player.has_animation("wpn/atk1") else "city/wait")
	var restored := maxi(1, int(round(float(p.max_hp) * 0.70)))
	p.hp = restored
	p.status_effect = ""
	p._status_timer = 0.0
	p._invuln_timer = 2.4
	p.controls_enabled = true
	if p.character != null:
		p.character.current_hp = p.hp
	var par := get_parent() as Node3D
	if par != null:
		PSZVFX.spawn_technique_cast_fx(par, "tech_resta", p.position, true)
		PSZVFX.spawn_damage_number(par, p.position, "REVIVE +%d" % restored, Color(0.35, 1.0, 0.72))
	var method_name := "Reverser" if bool(_spec.get("healer", false)) else "Moon Atomizer"
	p.status_message.emit("%s used %s! Revived with %d HP!" % [display_name, method_name, p.hp])
	p.stats_changed.emit()


func revive(heal_pct: float = 0.65) -> void:
	if not incapacitated:
		hp = mini(max_hp, hp + maxi(30, int(float(max_hp) * heal_pct)))
		return
	incapacitated = false
	_revive_cd = 0.0
	hp = maxi(1, int(float(max_hp) * heal_pct))
	PSZVFX.spawn_technique_cast_fx(get_parent() as Node3D, "tech_resta", position, true)
	if follow_player != null:
		follow_player.status_message.emit("%s revived!" % display_name)


func _physics_process(delta: float) -> void:
	if cutscene_controlled:
		return
	if follow_player == null or not is_instance_valid(follow_player):
		return
	if incapacitated:
		_revive_cd -= delta
		if _revive_cd <= 0.0:
			revive(0.5)
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_heal_cd = maxf(0.0, _heal_cd - delta)

	# Healer / Resta AI (respecting Tactic & authentic PSZCombat.calc_resta_heal)
	var heal_thresh := 0.80 if tactic == Tactic.HEAL else (0.75 if tactic == Tactic.SAFETY else 0.65)
	if (bool(_spec.get("healer", false)) or tactic == Tactic.HEAL) and _heal_cd <= 0.0 and follow_player.hp < int(float(follow_player.max_hp) * heal_thresh):
		_heal_cd = 4.5 if (tactic == Tactic.HEAL or follow_player.hp < int(float(follow_player.max_hp) * 0.55)) else 6.5
		var heal := PSZCombat.calc_resta_heal(mst, 1.85)
		follow_player.hp = mini(follow_player.max_hp, follow_player.hp + heal)
		if follow_player.character != null:
			follow_player.character.current_hp = follow_player.hp
		follow_player.stats_changed.emit()
		follow_player.status_message.emit("%s: Resta! (+%d HP)" % [display_name, heal])
		PSZVFX.spawn_damage_number(get_parent() as Node3D, follow_player.position, "+%d HP" % heal, Color(0.35, 1.0, 0.55))

	# Find nearest live enemy in the room (unless Safety forces tight follow when far from player)
	var target_en: PSZEnemy = null
	var best_d := 14.0 if tactic != Tactic.SAFETY else 6.0
	if stage_ref != null and stage_ref.has_method("get_active_enemies"):
		var enemies: Array = stage_ref.get_active_enemies()
		for raw_e in enemies:
			var en := raw_e as PSZEnemy
			if en == null or not is_instance_valid(en):
				continue
			var d := position.distance_to(en.position)
			if d < best_d:
				best_d = d
				target_en = en

	var atk_range := float(_spec.get("range", 2.3))
	var move_spd := 4.8

	if target_en != null:
		var to_en := target_en.position - position
		to_en.y = 0.0
		var dist := to_en.length()
		if dist > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(to_en.x, to_en.z) + PI, minf(1.0, delta * 12.0))
		if dist > atk_range + target_en.hit_radius * 0.85:
			var next_p := position + to_en.normalized() * move_spd * delta
			position = collision.resolve_move(position, next_p) if collision != null else next_p
			_play("wpn/run" if _anim_player != null and _anim_player.has_animation("wpn/run") else "city/run")
		elif _attack_cd <= 0.0:
			_attack_cd = 1.05 if tactic == Tactic.ATTACK else 1.25
			var res := PSZCombat.calc_melee_damage(
				atp, target_en.dfp, 1, false, false, 1.0,
				ata, target_en.evp, "None", 0, target_en.weakness
			)
			if _anim_player != null and _anim_player.has_animation("wpn/atk1"):
				_cur_anim = ""
				_play("wpn/atk1")
			if not bool(res.get("miss", false)):
				var dmg := maxi(5, int(res["damage"]))
				var crit := bool(res.get("crit", false))
				if bool(_spec.get("ranged", false)):
					var t_en := target_en
					var wall := collision.raycast_wall(position, target_en.position) if collision != null else {"blocked": false}
					if not bool(wall.get("blocked", false)):
						PSZVFX.spawn_projectile(get_parent() as Node3D, position, target_en.position, _spec.get("color", Color.CYAN), func():
							if is_instance_valid(t_en):
								t_en.apply_damage(dmg, t_en.position - position, crit)
						)
				else:
					target_en.apply_damage(dmg, to_en, crit)
		else:
			_play("wpn/wait" if _anim_player != null and _anim_player.has_animation("wpn/wait") else "city/wait")
		return

	# No enemies nearby -> follow player smoothly
	var goal := follow_player.position + _follow_offset.rotated(Vector3.UP, follow_player.rotation.y)
	var to_p := goal - position
	to_p.y = 0.0
	var pdist := to_p.length()
	if pdist > 14.0:
		var wp := collision.find_nearest_walkable(Vector2(goal.x, goal.z)) if collision != null else Vector2(goal.x, goal.z)
		position = Vector3(wp.x, 0.0, wp.y)
		_play("wpn/wait" if _anim_player != null and _anim_player.has_animation("wpn/wait") else "city/wait")
	elif pdist > 1.2:
		rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z) + PI, minf(1.0, delta * 10.0))
		var next_p := position + to_p.normalized() * minf(move_spd * delta, pdist)
		position = collision.resolve_move(position, next_p) if collision != null else next_p
		_play("wpn/run" if _anim_player != null and _anim_player.has_animation("wpn/run") else "city/run")
	else:
		_play("wpn/wait" if _anim_player != null and _anim_player.has_animation("wpn/wait") else "city/wait")
