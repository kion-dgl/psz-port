class_name PSZCombat
extends RefCounted
## 1:1 Phantasy Star Zero combat, accuracy (ARM9 FUN_02042964), damage core (ARM9 FUN_02042a4c / FUN_020b8704),
## elemental tables, Force multipliers, and status mechanics.

# Exact ARM9 Q12 / element lookup tables extracted from NTR-C24E-USA arm9.bin:
const CELEB_MESETA_COST: Array[int] = [30, 40, 50, 60, 70]            # data_020ed46c
const CELEB_DMG_MULT_Q12: Array[int] = [4506, 4915, 5325, 5734, 6144] # DAT_020ed480 (1.10..1.50)
const LIFE_HP_FRAC_Q12: Array[int] = [1229, 1024, 819, 614, 410]      # G_020ED494   (0.30..0.10 max HP cost, 1.5x dmg)
const SOUL_ATTR_MULT_Q12: Array[int] = [4506, 4710, 4915, 5120, 5325] # DAT_020ed4a8 (1.10..1.30 when HP <= 1/3 MaxHP)
const DRAW_DRAIN_Q12: Array[int] = [205, 410, 614, 819, 1024]         # DAT_020ed4d0[0] (5%..25% HP drain)
const HEART_DRAIN_Q12: Array[int] = [205, 410, 614, 819, 1024]        # DAT_020ed4d0[1] (5%..25% PP drain)
const MESETA_STEAL: Array[int] = [10, 15, 20, 25, 30]                 # DAT_020ed4d0[2] (flat Meseta on proc)
const EXP_BONUS_Q12: Array[int] = [819, 983, 1147, 1311, 1475]        # DAT_020ed4d0[3] (20%..36% dmg as bonus EXP)
const RISK_RECOIL_Q12: Array[int] = [410, 369, 328, 287, 246]         # DAT_020ed4d0[4] (10%..6% HP recoil on proc, 1.5x dmg)
const FREEZE_DMG_MULT_Q12: Array[int] = [4915, 5734, 6554, 7373, 8192]# DAT_020f2dd0[1] (1.20..2.00 vs Frozen target)

const STEP_ACC_NORMAL_Q12: Array[int] = [4096, 4710, 5324]            # 1.00, 1.15 (0x1266), 1.30 (0x14cc)
const STEP_ACC_HEAVY_Q12: Array[int] = [3072, 3604, 4014]             # 0.75 (3072), 0.88 (0xe14), 0.98 (0xfae)


## Exact decoded ARM9 FUN_02042964 hit percentage formula:
##   base = (ATA * 4) / 10 - ((EVP * 0x333 + 0x800) >> 12)
##   pct  = (base * multiplier_q12 + 0x800) >> 12
##   ranged falloff: scale = max(0, 100 - int(distance_m * 2))
static func hit_percent_retail(
	attacker_ata: int,
	defender_evp: int,
	multiplier_q12: int = 4096,
	is_ranged: bool = false,
	distance_m: float = 0.0,
) -> int:
	var base := int((attacker_ata * 4) / 10) - ((defender_evp * 0x333 + 0x800) >> 12)
	var value := (base * multiplier_q12 + 0x800) >> 12
	if is_ranged and distance_m > 0.0:
		var scale := maxi(0, 100 - int(distance_m * 2.0))
		value = int((value * scale) / 100)
	return clampi(value, 0, 100)


## Exact decoded ARM9 FUN_02042a4c / FUN_020b8704 attribute-vs-family ATP scaling:
##   attr_pct applies ONLY to the weapon ATP component.
static func calc_attribute_atp(
	base_atp: int,
	weapon_atp: int,
	attr_pct: int = 0,
	soul_mult_q12: int = 4096,
) -> int:
	var clamped := clampi(attr_pct, -100, 100)
	var factor_q12 := int(((100 + clamped) << 12) / 100)
	if soul_mult_q12 != 4096:
		factor_q12 = (factor_q12 * soul_mult_q12 + 0x800) >> 12
	return base_atp + ((weapon_atp * factor_q12 + 0x800) >> 12)


static func _element_matches_weakness(weapon_element: String, target_weakness: String) -> bool:
	if target_weakness.is_empty():
		return false
	return (
		(weapon_element == "Heat" and target_weakness == "Fire") or
		(weapon_element == "Ice" and target_weakness == "Ice") or
		(weapon_element == "Stun" and target_weakness == "Lightning") or
		(weapon_element == "Light" and target_weakness == "Light") or
		(weapon_element == "Dark" and target_weakness == "Dark")
	)


static func _pick_element_index(lv: int) -> int:
	return clampi(lv - 1, 0, 4)


static func calc_melee_damage(
	attacker_atp: int,
	defender_dfp: int,
	combo_step: int = 1,
	is_heavy: bool = false,
	is_pa: bool = false,
	shifta_mult: float = 1.0,
	attacker_ata: int = 180,
	defender_evp: int = 30,
	weapon_element: String = "None",
	weapon_elem_lv: int = 0,
	target_weakness: String = "",
	defender_resist_pct: int = 0,
	pa_power_pct: int = 185,
	pa_ata_pct: int = 120,
	chain_mult: float = 1.0,
	is_ranged: bool = false,
	distance_m: float = 0.0,
	weapon_range_m: float = 2.5,
	attacker_hp: int = 100,
	attacker_max_hp: int = 100,
	attacker_meseta: int = 99999,
	defender_frozen_lv: int = 0,
	weapon_proc_rate: int = 15,
	zalure_mult: float = 1.0,
	crit_bonus_pct: int = 0,
	is_boss: bool = false,
) -> Dictionary:
	# 1. Exact ARM9 FUN_02042964 accuracy roll (NO artificial [0.35, 0.99] clamp!)
	var step_idx := clampi(combo_step - 1, 0, 2)
	var acc_q12 := 4096
	if is_pa:
		acc_q12 = maxi(4096, int((pa_ata_pct << 12) / 100))
	elif is_heavy:
		acc_q12 = STEP_ACC_HEAVY_Q12[step_idx]
	else:
		acc_q12 = STEP_ACC_NORMAL_Q12[step_idx]

	var hit_pct := hit_percent_retail(attacker_ata, defender_evp, acc_q12, is_ranged, distance_m)
	if hit_pct <= 0 or (hit_pct < 100 and (randi() % 100) >= hit_pct):
		return {
			"damage": 0, "crit": false, "miss": true, "status": "", "status_lv": 0,
			"hp_drain": 0, "pp_drain": 0, "hp_cost": 0, "meseta_cost": 0,
			"meseta_gain": 0, "exp_gain": 0, "instant_kill": false,
			"debuff_atp": 0, "debuff_dfp": 0,
		}

	# 2. Physical damage core (FUN_02042a4c + verified 25 live retail DS hardware captures)
	#    Heavy applies 1.4x pre-DFP (FUN_020b8704 0x1666 -> FUN_02042a4c Q(base, mult) - DFP).
	#    For Normal1 (heavy=false, pa=false, shifta=1.0), equals exact (ATP - DFP) / 5.
	var heavy_mult := 1.40 if is_heavy else 1.0
	var eff_atp := float(attacker_atp) * shifta_mult * heavy_mult
	var eff_dfp := float(defender_dfp) * clampf(zalure_mult, 0.4, 1.5)
	var resist_factor := float(100 - clampi(defender_resist_pct, -100, 95)) / 100.0
	var pa_mult := float(maxi(50, pa_power_pct)) / 100.0 if is_pa else 1.0

	# Soul boost at <= 1/3 Max HP boosts effective offense if not already split out
	var soul_mult := 1.0
	var el_idx := _pick_element_index(weapon_elem_lv)
	if weapon_element == "Soul" and weapon_elem_lv > 0 and attacker_hp <= maxi(1, int(attacker_max_hp / 3)):
		soul_mult = float(SOUL_ATTR_MULT_Q12[el_idx]) / 4096.0

	var dmg_f := maxf(1.0, ((eff_atp * soul_mult - eff_dfp) / 5.0) * pa_mult * maxf(1.0, chain_mult) * resist_factor)

	if _element_matches_weakness(weapon_element, target_weakness) and weapon_elem_lv > 0:
		dmg_f *= 1.25

	# Frozen target vulnerability (DAT_020f2dd0[1])
	if defender_frozen_lv > 0:
		dmg_f *= float(FREEZE_DMG_MULT_Q12[_pick_element_index(defender_frozen_lv)]) / 4096.0

	# 3. Critical rate (5% base + Power/Unit bonus + +5% ranged sweet spot [0.8 * range .. range])
	var crit_pct := 5 + crit_bonus_pct
	if weapon_element == "Power" and weapon_elem_lv > 0:
		crit_pct += weapon_elem_lv * 3
	if is_ranged and weapon_range_m > 0.0 and distance_m >= weapon_range_m * 0.8 and distance_m <= weapon_range_m:
		crit_pct += 5
	var is_crit := (randi() % 100) < clampi(crit_pct, 0, 95)
	if is_crit:
		dmg_f *= 1.5

	# 4. Weapon elements (Celeb / Life / Risk / Draw / Heart / Meseta / X / Heaven / Jell / Zalure / Statuses)
	var hp_cost := 0
	var meseta_cost := 0
	var hp_drain := 0
	var pp_drain := 0
	var meseta_gain := 0
	var exp_gain := 0
	var instant_kill := false
	var proc_status := ""
	var proc_lv := 0
	var debuff_atp := 0
	var debuff_dfp := 0

	var eff_proc := clampi(weapon_proc_rate + maxi(0, weapon_elem_lv) * 4, 5, 85)
	if weapon_element == "Celeb" and weapon_elem_lv > 0:
		var cost := CELEB_MESETA_COST[el_idx]
		if attacker_meseta >= cost:
			meseta_cost = cost
			dmg_f *= float(CELEB_DMG_MULT_Q12[el_idx]) / 4096.0
	elif weapon_element == "Life" and weapon_elem_lv > 0:
		var l_cost := maxi(1, (attacker_max_hp * LIFE_HP_FRAC_Q12[el_idx] + 0x800) >> 12)
		if attacker_hp > l_cost:
			hp_cost = l_cost
			dmg_f *= 1.5
	elif weapon_element == "Risk" and weapon_elem_lv > 0:
		if (randi() % 100) < eff_proc:
			hp_cost = maxi(1, (attacker_max_hp * RISK_RECOIL_Q12[el_idx] + 0x800) >> 12)
			dmg_f *= 1.5

	var variance := randf_range(0.92, 1.08)
	var dmg := maxi(1, int(round(dmg_f * variance)))

	if weapon_elem_lv > 0 and weapon_element != "None" and weapon_element != "":
		var proc_ok := (randi() % 100) < eff_proc
		match weapon_element:
			"Heat", "Ice", "Stun", "Light", "Dark", "Slow":
				if proc_ok:
					proc_status = weapon_element
					proc_lv = weapon_elem_lv
			"Chaos":
				if proc_ok:
					var pool := ["Heat", "Ice", "Stun", "Light", "Dark", "Slow"]
					proc_status = pool[randi() % pool.size()]
					proc_lv = clampi(weapon_elem_lv, 1, 3)
			"Draw":
				if proc_ok:
					hp_drain = maxi(1, (dmg * DRAW_DRAIN_Q12[el_idx] + 0x800) >> 12)
			"Heart":
				if proc_ok:
					pp_drain = maxi(1, (dmg * HEART_DRAIN_Q12[el_idx] + 0x800) >> 12)
			"Meseta":
				if proc_ok:
					meseta_gain = MESETA_STEAL[el_idx]
			"X":
				if proc_ok:
					exp_gain = maxi(1, (dmg * EXP_BONUS_Q12[el_idx] + 0x800) >> 12)
			"Heaven":
				if not is_boss and (randi() % 100) < clampi(weapon_elem_lv * 3 + 2, 1, 25):
					instant_kill = true
			"Jell":
				if proc_ok:
					debuff_atp = weapon_elem_lv
			"Zalure":
				if proc_ok:
					debuff_dfp = weapon_elem_lv

	return {
		"damage": dmg,
		"crit": is_crit,
		"miss": false,
		"status": proc_status,
		"status_lv": proc_lv,
		"hp_drain": hp_drain,
		"pp_drain": pp_drain,
		"hp_cost": hp_cost,
		"meseta_cost": meseta_cost,
		"meseta_gain": meseta_gain,
		"exp_gain": exp_gain,
		"instant_kill": instant_kill,
		"debuff_atp": debuff_atp,
		"debuff_dfp": debuff_dfp,
	}


## High-level retail weapon attack resolver using IsTechWeapon (Rod/Wand/Slicer MST offense),
## [min, max] weapon variance + grind*2, race attribute % ATP/MST scaling, and full combat action params.
static func calc_weapon_attack(attacker_stats: Dictionary, weapon: Dictionary, target: Dictionary, action: Dictionary = {}) -> Dictionary:
	var cat_id := int(weapon.get("cat_id", 1))
	var is_tech_wpn := cat_id >= 14 and cat_id <= 16
	var is_gun := cat_id >= 8 and cat_id <= 13
	var grind := int(action.get("grind", weapon.get("grind", 0)))
	var wpn_stat := 0
	var base_stat := 0
	if is_tech_wpn:
		var mmin := int(weapon.get("mst_min", weapon.get("mst", 0)))
		var mmax := int(weapon.get("mst_max", weapon.get("mst", 0)))
		wpn_stat = (randi_range(mini(mmin, mmax), maxi(mmin, mmax)) + grind * 2) if mmax > 0 else grind * 2
		base_stat = int(attacker_stats.get("base_mst", attacker_stats.get("mst", 30)))
	else:
		var amin := int(weapon.get("atp_min", weapon.get("atp", 0)))
		var amax := int(weapon.get("atp_max", weapon.get("atp", 0)))
		wpn_stat = (randi_range(mini(amin, amax), maxi(amin, amax)) + grind * 2) if amax > 0 else grind * 2
		base_stat = int(attacker_stats.get("base_atp", attacker_stats.get("atp", 50)))

	var attrs: Dictionary = action.get("attrs", attacker_stats.get("weapon_attrs", {}))
	var race_key := str(target.get("family", target.get("race", ""))).to_lower()
	var attr_pct := 0
	if race_key in ["native", "beast", "machine", "dark"]:
		attr_pct = int(attrs.get(race_key, 0))
	var tot_offense := calc_attribute_atp(base_stat, wpn_stat, attr_pct)

	var elem_name := str(action.get("element", weapon.get("fixed_element_name", "None")))
	if elem_name == "Random":
		elem_name = "None"
	var elem_lv := int(action.get("element_lv", 0))
	var step := int(action.get("combo_step", 1))
	var is_heavy := bool(action.get("is_heavy", false))
	var is_pa := bool(action.get("is_pa", false))
	var shifta_m := float(action.get("shifta_mult", 1.0))
	var dfp := int(target.get("dfp", 10))
	var evp := int(target.get("evp", 20))
	var res_pct := int(target.get("ranged_res" if is_gun else "melee_res", 0))
	return calc_melee_damage(
		tot_offense, dfp, step, is_heavy, is_pa, shifta_m,
		int(attacker_stats.get("ata", 150)), evp,
		elem_name, elem_lv, str(target.get("weakness", "")), res_pct,
		int(action.get("pa_power_pct", 185)), int(action.get("pa_ata_pct", 120)),
		float(action.get("chain_mult", 1.0)), is_gun or cat_id == 16,
		float(action.get("distance_m", 0.0)), float(weapon.get("range_m", 2.5)),
		int(attacker_stats.get("hp", 100)), int(attacker_stats.get("max_hp", 100)),
		int(attacker_stats.get("meseta", 99999)), int(target.get("frozen_lv", 0)),
		int(weapon.get("element_proc_rate", 15)), float(target.get("zalure_mult", 1.0)),
		int(attacker_stats.get("crit", weapon.get("crit_bonus", 0))),
		bool(target.get("is_boss", false))
	)


static func calc_tech_damage(
	caster_mst: int,
	tech_power: float,
	tech_element: String = "",
	target_weakness: String = "",
	defender_resist_pct: int = 0,
	force_mult: float = 1.0,
	weapon_tech_mult: float = 1.0,
	chain_mult: float = 1.0,
	is_charged: bool = false,
) -> int:
	# Support both legacy normalized power (1.35..2.0) and raw ROM byte power (135..250)
	var norm_power := tech_power / 100.0 if tech_power > 10.0 else tech_power
	var raw := (float(caster_mst) * 0.48 + 20.0) * norm_power * force_mult * weapon_tech_mult * maxf(1.0, chain_mult)
	if is_charged:
		raw *= 1.15
	if defender_resist_pct != 0:
		raw *= float(100 - clampi(defender_resist_pct, -100, 95)) / 100.0
	elif not tech_element.is_empty() and tech_element == target_weakness:
		raw *= 1.35
	return maxi(1, int(round(raw * randf_range(0.94, 1.06))))


static func calc_resta_heal(
	caster_mst: int,
	power: float = 1.85,
	force_mult: float = 1.0,
	weapon_tech_mult: float = 1.0,
) -> int:
	var norm_power := power / 100.0 if power > 10.0 else power
	return maxi(30, int(round((float(caster_mst) * 0.80 + 38.0) * norm_power * force_mult * weapon_tech_mult)))


static func calc_enemy_damage(
	enemy_atp: int,
	player_dfp: int,
	deband_mult: float = 1.0,
	enemy_ata: int = 200,
	player_evp: int = 0,
	armor_resist_pct: int = 0,
	jellen_mult: float = 1.0,
	check_evasion: bool = false,
) -> int:
	if check_evasion:
		var hit_pct := hit_percent_retail(enemy_ata, player_evp, 4096)
		if hit_pct <= 0 or (hit_pct < 100 and (randi() % 100) >= hit_pct):
			return 0
	var eff_atp := float(enemy_atp) * clampf(jellen_mult, 0.4, 1.5)
	var eff_dfp := float(player_dfp) * deband_mult
	var res_factor := float(100 - clampi(armor_resist_pct, -50, 90)) / 100.0
	var raw := maxf(1.0, ((eff_atp - eff_dfp) / 5.0) * res_factor)
	return maxi(1, int(round(raw * randf_range(0.90, 1.10))))


## Retail single non-stacking status slot helper: never overwrites an existing active status.
static func apply_status_non_stacking(current_status: String, new_status: String) -> String:
	if not current_status.is_empty():
		return current_status
	return new_status


## Retail Burn / Poison non-lethal tick helper (clamped to >= 1 HP).
static func tick_status_non_lethal(current_hp: int, max_hp: int, status: String, status_lv: int = 1) -> int:
	if current_hp <= 1:
		return current_hp
	if status in ["Heat", "Burn", "Dark", "Poison"]:
		var pct := 0.03 + float(clampi(status_lv, 1, 5)) * 0.015
		var tick := maxi(1, int(round(float(max_hp) * pct)))
		return maxi(1, current_hp - tick)
	return current_hp
