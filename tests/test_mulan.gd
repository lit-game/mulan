extends "res://tests/test_suite.gd"
## Hua Mulan gameplay regression tests.


func run() -> void:
	await _test_mulan_default_hero()
	await _test_mulan_tuning_data()
	await _test_mulan_attack_value_scaling()
	await _test_mulan_r_resolve_requires_hit()
	await _test_mulan_airborne_r()
	await _test_mulan_light_basics_and_charge()
	await _test_mulan_light_skills()
	await _test_mulan_will_buff()
	await _test_mulan_will_buff_requires_enemy()
	await _test_mulan_will_buff_excludes_r()
	await _test_mulan_profile_styles()
	await _test_mulan_light_q_windmill()
	await _test_mulan_light_e_vertical_blink()
	await _test_mulan_skills_suspend_gravity()
	await _test_mulan_form_and_heavy_moves()
	await _test_mulan_heavy_charged_follow_up()
	await _test_mulan_heavy_e_sequence_control()
	await _test_mulan_heavy_e_short_q_refresh()
	await _test_mulan_heavy_e_long_q_interrupt()
	await _test_mulan_guardian_and_pursuit()
	await _test_mulan_guardian_knockback()
	await _test_mulan_counter_and_heavy_deflect()
	await _test_mulan_heavy_q_charge_release()
	await _test_mulan_heavy_q_slash_buffer()
	await _test_mulan_long_q_and_switch_persistence()

func _test_mulan_default_hero() -> void:
	_check(HeroRegistry.default_id == &"mulan", "Mulan is the registry default hero")
	_check(_player.get_hero_id() == &"mulan", "player starts as Mulan")
	_check(_player.get_hero() is MulanHero, "default player hero uses the Mulan kit")
	var rig := _player.get_node_or_null("Rig/HeroRig")
	_check(rig is MulanRig, "default player rig is the Mulan rig")
	var snapshot := _player.get_hero_snapshot()
	_check(String(snapshot.get("id", "")) == "mulan", "Mulan HUD snapshot identifies the hero")
	_check(String(snapshot.get("form_id", "")) == "light", "Mulan default snapshot marks light form")
	_check((snapshot.get("bars", []) as Array).size() == 1, "Mulan snapshot includes the Resolve bar")
	_check((snapshot.get("pips", {}) as Dictionary).get("max", 0) == MulanMoves.MAX_PETALS, "Mulan snapshot includes four petal pips")
	_check((snapshot.get("slots", []) as Array).size() == 4, "Mulan snapshot includes Q/E/R/T slots")
	_check(_mulan().get_form() == MulanMoves.Form.LIGHT, "Mulan starts in light form")
	_check(is_equal_approx(_mulan().get_resolve(), 0.0) and is_equal_approx(_mulan().get_petals(), 0.0), "Mulan starts with no resources")


func _test_mulan_tuning_data() -> void:
	var expected_lunges: Dictionary = {
		MulanMoves.ID_L1: [MulanMoves.LIGHT_BASIC_LUNGE_DISTANCE[0], MulanMoves.LIGHT_BASIC_LUNGE_TIME[0]],
		MulanMoves.ID_L2: [MulanMoves.LIGHT_BASIC_LUNGE_DISTANCE[1], MulanMoves.LIGHT_BASIC_LUNGE_TIME[1]],
		MulanMoves.ID_L3: [MulanMoves.LIGHT_BASIC_LUNGE_DISTANCE[2], MulanMoves.LIGHT_BASIC_LUNGE_TIME[2]],
		MulanMoves.ID_L4: [MulanMoves.LIGHT_BASIC_LUNGE_DISTANCE[3], MulanMoves.LIGHT_BASIC_LUNGE_TIME[3]],
		MulanMoves.ID_L5: [MulanMoves.LIGHT_BASIC_LUNGE_DISTANCE[4], MulanMoves.LIGHT_BASIC_LUNGE_TIME[4]],
		MulanMoves.ID_LCHARGED: [MulanMoves.LIGHT_CHARGED_LUNGE_DISTANCE, MulanMoves.LIGHT_CHARGED_LUNGE_TIME],
		MulanMoves.ID_LCOUNTER: [MulanMoves.LIGHT_COUNTER_LUNGE_DISTANCE, MulanMoves.LIGHT_COUNTER_LUNGE_TIME],
		MulanMoves.ID_LQ1: [MulanMoves.LIGHT_Q1_LUNGE_DISTANCE, MulanMoves.LIGHT_Q1_LUNGE_TIME],
		MulanMoves.ID_LQ2: [MulanMoves.LIGHT_Q2_LUNGE_DISTANCE, MulanMoves.LIGHT_Q2_LUNGE_TIME],
		MulanMoves.ID_LERECAST: [MulanMoves.LE_RECAST_LUNGE_DISTANCE, MulanMoves.LE_RECAST_LUNGE_TIME],
		MulanMoves.ID_LR_SWITCH: [MulanMoves.LIGHT_R_LUNGE_DISTANCE, MulanMoves.LIGHT_R_LUNGE_TIME],
		MulanMoves.ID_H1: [MulanMoves.HEAVY_BASIC_LUNGE_DISTANCE[0], MulanMoves.HEAVY_BASIC_LUNGE_TIME[0]],
		MulanMoves.ID_H2: [MulanMoves.HEAVY_BASIC_LUNGE_DISTANCE[1], MulanMoves.HEAVY_BASIC_LUNGE_TIME[1]],
		MulanMoves.ID_H3: [MulanMoves.HEAVY_BASIC_LUNGE_DISTANCE[2], MulanMoves.HEAVY_BASIC_LUNGE_TIME[2]],
		MulanMoves.ID_H4: [MulanMoves.HEAVY_BASIC_LUNGE_DISTANCE[3], MulanMoves.HEAVY_BASIC_LUNGE_TIME[3]],
		MulanMoves.ID_HCHARGED: [MulanMoves.HEAVY_CHARGED_LUNGE_DISTANCE, MulanMoves.HEAVY_CHARGED_LUNGE_TIME],
		MulanMoves.ID_HCHARGED_FOLLOW: [MulanMoves.HEAVY_CHARGED_FOLLOW_LUNGE_DISTANCE, MulanMoves.HEAVY_CHARGED_FOLLOW_LUNGE_TIME],
		MulanMoves.ID_HCOUNTER: [MulanMoves.HEAVY_COUNTER_LUNGE_DISTANCE, MulanMoves.HEAVY_COUNTER_LUNGE_TIME],
		MulanMoves.ID_HQ_RUSH: [MulanMoves.HEAVY_Q_RUSH_DISTANCE, MulanMoves.HEAVY_Q_RUSH_LUNGE_TIME],
		MulanMoves.ID_HQ_SLASH: [MulanMoves.HEAVY_Q_SLASH_LUNGE_DISTANCE, MulanMoves.HEAVY_Q_SLASH_LUNGE_TIME],
		MulanMoves.ID_T_GUARDIAN: [MulanMoves.GUARDIAN_LUNGE_DISTANCE, MulanMoves.GUARDIAN_LUNGE_TIME],
	}
	var lunges_follow_constants := true
	for id in expected_lunges:
		var def := MulanMoves.get_def(id)
		var expected: Array = expected_lunges[id]
		if not is_equal_approx(def.lunge_distance, float(expected[0])) or not is_equal_approx(def.lunge_time, float(expected[1])):
			lunges_follow_constants = false
	_check(lunges_follow_constants, "all Mulan lunge definitions reference shared displacement constants")
	_check(is_equal_approx(MulanMoves.LIGHT_Q2_ROLL_FROM, MulanMoves.LIGHT_Q2_RELEASE_TIME * MulanMoves.LIGHT_Q2_ROLL_FRACTION), "Skywheel Slash roll window derives from its release time")
	_check(is_equal_approx(MulanMoves.HEAVY_Q_RUSH_LUNGE_TIME, MulanMoves.HEAVY_Q_RUSH_TIME * MulanMoves.HEAVY_Q_RUSH_LUNGE_FRACTION), "Cangpo Advance lunge timing derives from its rush duration")
	_check(is_equal_approx(MulanMoves.HEAVY_Q_SLASH_LUNGE_TIME, MulanMoves.HEAVY_Q_SLASH_TIME * MulanMoves.HEAVY_Q_SLASH_LUNGE_FRACTION), "Cangpo Slash lunge timing derives from its slash duration")
	_check(is_equal_approx(MulanMoves.HEAVY_E_STEP_SPEED, MulanMoves.HEAVY_E_STEP_DISTANCE / MulanMoves.HEAVY_E_STEP_TIME), "Rapid Bloom step speed derives from step distance and time")
	_check(MulanMoves.HEAVY_E_MAX_SLASHES == int(MulanMoves.MAX_RESOLVE / MulanMoves.RESOLVE_PER_HEAVY_E_SLASH), "Rapid Bloom slash budget derives from Resolve values")
	_check(MulanMoves.LIGHT_Q2_WINDMILL_DIRECTION < 0.0 and MulanMoves.LIGHT_Q2_WINDMILL_TURNS > 0.0, "Skywheel Slash windmill direction and turn count are tunable constants")
	_check(MulanMoves.LE_BLINK_MAX > MulanMoves.LE_RANGE, "light E recast teleport limit exceeds the thrown blade distance")
	var lr_def := MulanMoves.get_def(MulanMoves.ID_LR_SWITCH)
	var hr_def := MulanMoves.get_def(MulanMoves.ID_HR_SWITCH)
	var rush_def := MulanMoves.get_def(MulanMoves.ID_HQ_RUSH)
	var slash_def := MulanMoves.get_def(MulanMoves.ID_HQ_SLASH)
	_check(lr_def.defense_kind == Hero.Defense.DEFLECT and hr_def.defense_kind == Hero.Defense.DEFLECT, "both R forms retain deflect")
	_check(lr_def.defense_to > lr_def.defense_from and lr_def.defense_to < rush_def.defense_to and lr_def.defense_to < slash_def.defense_to, "light R deflects for a shorter window than heavy Q")
	_check(hr_def.defense_to > hr_def.defense_from and hr_def.defense_to < rush_def.defense_to and hr_def.defense_to < slash_def.defense_to, "heavy R deflects for a shorter window than heavy Q")
	_check(is_zero_approx(lr_def.resolve_gain) and hr_def.resolve_gain == int(MulanMoves.RESOLVE_ON_HEAVY_R_ATTACK), "light R grants no Will on hit while heavy R grants 50")
	var slot_totals := {}
	var initial_snapshot := _player.get_hero_snapshot()
	for slot_variant in initial_snapshot.get("slots", []):
		if slot_variant is Dictionary:
			var slot: Dictionary = slot_variant
			slot_totals[String(slot.get("key", ""))] = float(slot.get("total", 0.0))
	_check(is_equal_approx(float(slot_totals.get("Q", 0.0)), MulanMoves.LIGHT_Q_COOLDOWN), "HUD Q cooldown total references LIGHT_Q_COOLDOWN")
	_check(is_equal_approx(float(slot_totals.get("E", 0.0)), MulanMoves.LIGHT_E_COOLDOWN), "HUD E cooldown total references LIGHT_E_COOLDOWN")
	_check(is_equal_approx(float(slot_totals.get("R", 0.0)), MulanMoves.LIGHT_R_COOLDOWN), "HUD R cooldown total references LIGHT_R_COOLDOWN")
	_check(is_equal_approx(float(slot_totals.get("T", 0.0)), MulanMoves.T_COOLDOWN), "HUD T cooldown total references T_COOLDOWN")
	_player.press_slot(Hero.Slot.R)
	var switched_total := 0.0
	for slot_variant in _player.get_hero_snapshot().get("slots", []):
		if slot_variant is Dictionary:
			var slot: Dictionary = slot_variant
			if String(slot.get("key", "")) == "R":
				switched_total = float(slot.get("total", 0.0))
	_check(is_equal_approx(switched_total, MulanMoves.LIGHT_R_COOLDOWN), "HUD keeps the cooldown total actually started by light R after switching form")
	_check(await _wait_state(Player.State.FREE, 50), "Blooming Edge returns to FREE during tuning checks")
	_check(await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 90), "R cooldown clears before the reverse switch check")
	_player.press_slot(Hero.Slot.R)
	switched_total = 0.0
	for slot_variant in _player.get_hero_snapshot().get("slots", []):
		if slot_variant is Dictionary:
			var slot: Dictionary = slot_variant
			if String(slot.get("key", "")) == "R":
				switched_total = float(slot.get("total", 0.0))
	_check(is_equal_approx(switched_total, MulanMoves.HEAVY_R_COOLDOWN), "HUD keeps the cooldown total actually started by heavy R after switching form")
	_check(await _wait_state(Player.State.FREE, 50), "Blooming Return returns to FREE during tuning checks")
	_mulan()._cooldowns[Hero.Slot.R] = 0.0
	_mulan()._cooldown_totals[Hero.Slot.R] = 0.0


func _test_mulan_attack_value_scaling() -> void:
	var mulan := _mulan()
	_check(mulan.basic_attack_value > 0.0, "Mulan has a positive basic attack value")
	var expected_light_basic: Array = [
		[1.0],
		[0.69, 0.69],
		[0.69, 0.69],
		[0.77, 0.77],
		[1.96, 1.96],
	]
	var basic_matches := true
	for i in expected_light_basic.size():
		var basic_def := MulanMoves.get_def(MulanMoves.BASIC_LIGHT_CHAIN[i])
		if not _percents_match(basic_def.damage_percents, expected_light_basic[i]):
			basic_matches = false
	_check(basic_matches, "light basic percentages match [1.0, x2(.69), x2(.69), x2(.77), x2(1.96)]")
	for id in MulanMoves.MOVE_IDS:
		var def := MulanMoves.get_def(id)
		var matches := not def.damage_percents.is_empty()
		if matches:
			for percent_value in def.damage_percents:
				if percent_value <= 0.0:
					matches = false
		_check(matches, "%s stores positive percentage damage data" % String(id))
	await _fresh_monster(500)
	await _settle_at(2.0)
	var original := mulan.basic_attack_value
	var percent := MulanMoves.get_def(MulanMoves.ID_L1).damage_percent_at(0)
	var before := _monster.health
	mulan.basic_attack_value = original * 3.0
	_player.press_attack()
	await ctx._tree.physics_frame
	_player.release_attack()
	_check(await _wait_move(MulanMoves.ID_L1, 50), "light basic starts with a scaled hero attack value")
	var expected := mulan.attack_damage(percent)
	_check(await _wait_health_at_most(before - expected, 80), "light basic damage derives from the hero attack value and percentage")
	mulan.basic_attack_value = original
	await _wait_state(Player.State.FREE, 60)
	await _settle_at(2.0)


func _test_mulan_r_resolve_requires_hit() -> void:
	var mulan := _mulan()
	await _fresh_monster(600)
	await _settle_at(10.0)
	mulan.resolve = 0.0
	mulan.marks = 0
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge for the whiff check")
	_check(await _wait_state(Player.State.FREE, 60), "Blooming Edge whiff returns to FREE")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "light R grants no Swift Blade Will when it hits no enemy")
	_check(mulan.get_petals() == 0, "light R grants no Cangpo petals when it hits no enemy")

	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0
	var before_whiff := _monster.health
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_HR_SWITCH, 10), "heavy R starts Blooming Return for the whiff check")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "starting heavy R grants no Swift Blade Will before its hit")
	_check(mulan.get_petals() == 0, "starting heavy R grants no Cangpo petals before its hit")
	_check(await _wait_state(Player.State.FREE, 60), "Blooming Return whiff returns to FREE")
	_check(_monster.health == before_whiff, "Blooming Return whiff deals no damage")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "heavy R grants no Swift Blade Will when it hits no enemy")
	_check(mulan.get_petals() == 0, "heavy R grants no Cangpo petals when it hits no enemy")

	await _settle_at(2.0)
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0
	mulan.marks = 0
	var before_light_hit := _monster.health
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge to enter heavy form")
	_check(await _wait_health_at_most(before_light_hit - _move_total_damage(MulanMoves.ID_LR_SWITCH), 60), "Blooming Edge lands its hit")
	_check(is_zero_approx(mulan.get_resolve()), "Blooming Edge grants no Swift Blade Will on hit")
	_check(mulan.get_petals() == 0, "Blooming Edge grants no Cangpo petals on hit without Unflinching Tiger Migh")
	_check(await _wait_state(Player.State.FREE, 60), "Blooming Edge returns to FREE before the heavy R hit check")
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0
	mulan.resolve = 0.0
	mulan.marks = 0
	var before_hit := _monster.health
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_HR_SWITCH, 10), "heavy R starts Blooming Return for the hit check")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "heavy R does not grant Swift Blade Will before landing")
	_check(mulan.get_petals() == 0, "heavy R does not grant Cangpo petals before landing without Unflinching Tiger Migh")
	_check(await _wait_health_at_most(before_hit - _move_total_damage(MulanMoves.ID_HR_SWITCH), 60), "Blooming Return lands its hit")
	_check(is_equal_approx(mulan.get_resolve(), MulanMoves.RESOLVE_ON_HEAVY_R_ATTACK), "Blooming Return grants Swift Blade Will when it hits an enemy")
	_check(mulan.get_petals() == 0, "Blooming Return grants no Cangpo petals on hit without Unflinching Tiger Migh")
	_check(_player.active_skill() != null and _player.active_skill().id == MulanMoves.ID_HR_SWITCH, "Blooming Return hit does not trigger Cangpo Assault")
	_check(await _wait_state(Player.State.FREE, 60), "Blooming Return hit returns to FREE")
	for i in 10:
		await ctx._tree.physics_frame
	#_check(mulan.get_petals() == 0, "R hit never consumes Cangpo petals for Cangpo Assault")
	_check(_player.active_skill() == null, "full-petal R hit never starts Cangpo Assault")
	mulan.resolve = 0.0
	mulan.marks = 0
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0


func _test_mulan_airborne_r() -> void:
	var mulan := _mulan()
	await _settle_at(24.0)
	mulan.resolve = 0.0
	mulan.marks = 0
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0
	var air_def := MulanMoves.get_def(MulanMoves.ID_AIR_R)
	var lr_def := MulanMoves.get_def(MulanMoves.ID_LR_SWITCH)
	var hr_def := MulanMoves.get_def(MulanMoves.ID_HR_SWITCH)
	_check(air_def.defense_kind == Hero.Defense.DEFLECT, "Airborne R retains deflect")
	_check(air_def.defense_to > lr_def.defense_to and air_def.defense_to > hr_def.defense_to, "Airborne R deflects for a longer window than normal R")
	_check(air_def.defense_to > MulanMoves.R_DEFLECT_TIME, "Airborne R deflect window exceeds normal R")
	_check(air_def.duration < lr_def.duration and air_def.duration < hr_def.duration, "Airborne R floats for less time than normal R")
	_check(is_equal_approx(air_def.duration, MulanMoves.AIR_R_FLOAT_TIME), "Airborne R float time follows AIR_R_FLOAT_TIME")
	_check(air_def.resolve_gain == 0, "Airborne R leaves Cangpo rewards to Unflinching Tiger Migh deflects")
	_check(air_def.anim == &"airborne_r" and MulanRig.MULAN_POSES.has(&"airborne_r"), "Airborne R has a dedicated rig pose")

	_player.global_position = Vector3(24.0, 4.0, 24.0)
	_player.velocity = Vector3.ZERO
	_player.set_facing(Vector3.FORWARD)
	await ctx._tree.physics_frame
	_check(not _player.is_on_floor(), "player is off the ground before Airborne R")
	mulan.marks = 0
	mulan.profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_deflected_count = 0
	var hits_before := _player.hits_taken
	var start_y := _player.global_position.y
	_player.press_slot(Hero.Slot.R)
	_check(mulan.get_form() == MulanMoves.Form.HEAVY, "Airborne R from light form switches to heavy form")
	_check(await _wait_move(MulanMoves.ID_AIR_R, 5), "R off the ground starts Airborne R")
	var float_frames := 0
	var y_stable := true
	var deflected_in_air := false
	while _player.get_state() == Player.State.ATTACK and float_frames < 90:
		if absf(_player.global_position.y - start_y) > 0.02:
			y_stable = false
		if not deflected_in_air and mulan._action_time > MulanMoves.R_DEFLECT_TIME + 0.01:
			if mulan._action_time <= MulanMoves.AIR_R_DEFLECT_TIME + 0.0001:
				_check(_player.resolve_enemy_attack(_player.global_position), "Airborne R deflects after the normal R window closes")
				_check(_deflected_count == 1, "Airborne R deflect emits the deflected signal")
				_check(_player.hits_taken == hits_before, "Airborne R deflect negates the enemy hit")
				_check(is_equal_approx(mulan.get_resolve(), MulanMoves.RESOLVE_ON_DEFLECT), "Airborne R deflect grants Swift Blade Will")
				_check(mulan.get_petals() == MulanMoves.DEFLECT_PETALS_TIGER, "Airborne R grants the 'Unflinching Tiger Migh' Cangpo petals")
				deflected_in_air = true
		await ctx._tree.physics_frame
		float_frames += 1
	_check(deflected_in_air, "Airborne R remains deflect-ready longer than normal R")
	_check(y_stable, "Airborne R holds its height during the short float")
	_check(absf(float(float_frames) / 60.0 - MulanMoves.AIR_R_FLOAT_TIME) <= 0.06, "Airborne R float duration matches its short tuned time")
	_check(_player.get_state() == Player.State.FREE, "Airborne R returns to FREE after its short float")
	_check(_player.velocity.y < 0.0, "gravity resumes after Airborne R")
	for i in 6:
		await ctx._tree.physics_frame
	_check(_player.active_skill() == null and mulan.get_petals() == MulanMoves.DEFLECT_PETALS_TIGER, "Airborne R deflect never triggers Cangpo Assault")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 180), "player lands after Airborne R")

	await _settle_at(24.0)
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0
	_player.global_position = Vector3(24.0, 4.0, 24.0)
	_player.velocity = Vector3.ZERO
	await ctx._tree.physics_frame
	_check(mulan.get_form() == MulanMoves.Form.HEAVY and not _player.is_on_floor(), "heavy form is airborne before the reverse Airborne R")
	_player.press_slot(Hero.Slot.R)
	_check(mulan.get_form() == MulanMoves.Form.LIGHT, "Airborne R from heavy form switches to light form")
	_check(await _wait_move(MulanMoves.ID_AIR_R, 5), "heavy Airborne R starts off the ground")
	_check(await _wait_state(Player.State.FREE, 60), "heavy Airborne R finishes its short float")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 180), "player lands after heavy Airborne R")
	await _settle_at(2.0)
	mulan.resolve = 0.0
	mulan.marks = 0
	mulan._cooldowns[Hero.Slot.R] = 0.0
	mulan._cooldown_totals[Hero.Slot.R] = 0.0


func _test_mulan_light_basics_and_charge() -> void:
	await _fresh_monster(500)
	await _settle_at(2.0)
	var before := _monster.health
	var resolve_before := _mulan().get_resolve()
	var ids: Array[StringName] = [MulanMoves.ID_L1, MulanMoves.ID_L2, MulanMoves.ID_L3, MulanMoves.ID_L4, MulanMoves.ID_L5]
	var cumulative: Array[int] = []
	var light_total := 0
	for id in ids:
		light_total += _move_total_damage(id)
		cumulative.append(light_total)
	for i in 5:
		_player.press_attack()
		await ctx._tree.physics_frame
		_player.release_attack()
		_check(await _wait_move(ids[i], 50), "light basic %d is %s" % [i + 1, ids[i]])
		if i == 0:
			var basic_snapshot := _player.get_hero_snapshot()
			_check(_slot_state(basic_snapshot, "Q") == "ready", "light basic leaves Q ready")
			_check(_slot_state(basic_snapshot, "R") == "ready", "light basic does not highlight R")
		_check(await _wait_health_at_most(before - cumulative[i], 80), "light basic %d deals its share of %d" % [i + 1, light_total])
	_check(await _wait_state(Player.State.FREE, 40), "five light basics return to FREE")
	_check(_monster.health == before - light_total, "five light basics deal their derived total damage")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before + 70.0), "five light basic hits grant 70 Resolve")

	await _settle_at(2.0)
	before = _monster.health
	resolve_before = _mulan().get_resolve()
	_player.press_attack()
	_check(await _wait_move(MulanMoves.ID_L1, 40), "holding LMB starts the first light chain phase before Whirlwind Petals")
	_check(await _wait_move(MulanMoves.ID_LCHARGED, 60), "Whirlwind Petals follows the first light chain phase")
	var charged_opening := _move_total_damage(MulanMoves.ID_L1)
	var whirlwind := _move_total_damage(MulanMoves.ID_LCHARGED)
	_check(await _wait_health_at_most(before - charged_opening - whirlwind, 90), "Whirlwind Petals lands its hits after the opening slash")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 50), "charged light basic recovers to FREE")
	_check(_monster.health == before - charged_opening - whirlwind, "charged light basic deals the opening slash plus Whirlwind Petals")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before + 20.0), "the opening slash and Whirlwind Petals grant 20 Resolve")

func _test_mulan_light_skills() -> void:
	await _fresh_monster(360)
	await _settle_at(2.0)
	var before := _monster.health
	var resolve_before := _mulan().get_resolve()
	_mulan().will_buff_enabled = true
	_mulan()._will_buff_stacks = 0
	_mulan()._will_buff_left = 0.0
	_player.press_slot(Hero.Slot.Q)
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), MulanMoves.LIGHT_Q_COOLDOWN), "light Q starts its full cooldown")
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q press starts Air Split")
	var air_split := _move_total_damage(MulanMoves.ID_LQ1)
	var skywheel := _move_total_damage(MulanMoves.ID_LQ2)
	_check(await _wait_health_at_most(before - air_split, 70), "Air Split lands its derived hits")
	_check(await _wait_state(Player.State.FREE, 40), "Air Split returns to FREE")
	_check(_mulan().is_recast_ready(Hero.Slot.Q), "Air Split opens its Q recast window")
	_check(_mulan()._will_buff_stacks == 1 and _mulan()._will_buff_left > 0.0, "Air Split grants one stacking Will buff per landed skill")
	_check(_mulan().get_resolve() >= resolve_before + 220.0 - 0.01, "Air Split grants Resolve for the phase")
	_check(_mulan().get_resolve() <= resolve_before + 220.0 + MulanMoves.WILL_BUFF_RATE * 2.0, "the Will buff regenerates Resolve over time")
	_mulan().will_buff_enabled = false
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ2, 10), "recasting light Q starts Skywheel Slash")
	_check(await _wait_health_at_most(before - air_split - skywheel, 90), "Skywheel Slash lands its derived hits")
	_check(await _wait_state(Player.State.FREE, 40), "Skywheel Slash returns to FREE")
	_check(not _mulan().is_recast_ready(Hero.Slot.Q), "Q recast window closes after Skywheel Slash")
	_check(_monster.health == before - air_split - skywheel, "light Q combo deals its derived total damage")

	await _settle_at(2.0)
	before = _monster.health
	resolve_before = _mulan().get_resolve()
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LETHROW, 10), "light E starts Flower Dance throw")
	_check(_slot_state(_player.get_hero_snapshot(), "E") == "active", "light E highlights the slot while throwing")
	var throw_damage := _move_total_damage(MulanMoves.ID_LETHROW)
	var tick_damage := _mulan().attack_damage(MulanMoves.LE_TICK_PERCENT)
	_check(await _wait_health_at_most(before - throw_damage, 50), "thrown blade attaches and deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 40), "Flower Dance throw returns to FREE")
	_check(_mulan().is_recast_ready(Hero.Slot.E), "thrown blade enables the E recast")
	_check(_slot_state(_player.get_hero_snapshot(), "E") == "recast", "orbiting blade marks E as recast ready")
	_check(is_equal_approx(_mulan().get_resolve(), minf(MulanMoves.MAX_RESOLVE, resolve_before + MulanMoves.RESOLVE_ON_LIGHT_E_THROW)), "thrown blade attach grants Resolve")
	_check(await _wait_health_at_most(before - throw_damage - tick_damage, 90), "attached blade starts its orbit damage ticks")
	_check(await _wait_state(Player.State.FREE, 20), "player is FREE while the blade orbits")
	var recast_from := _player.global_position
	var health_before_recast := _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LERECAST, 10), "light E recast starts Gathered Bloom")
	_check(await _wait_health_at_most(health_before_recast - _move_total_damage(MulanMoves.ID_LERECAST), 50), "Gathered Bloom slash deals its derived damage")
	_check(_player.global_position.distance_to(recast_from) > 0.15, "E recast blinks the player toward the blade")
	_check(await _wait_state(Player.State.FREE, 50), "Gathered Bloom returns to FREE")
	_check(not _mulan().is_recast_ready(Hero.Slot.E), "E recast consumes the thrown blade")
	_check(_mulan().get_cooldown(Hero.Slot.E) > 0.0, "E recast places Flower Dance on cooldown")

func _test_mulan_will_buff() -> void:
	await _fresh_monster(400)
	await _settle_at(2.0)
	_mulan().resolve = 0.0
	_mulan().will_buff_enabled = true
	_mulan()._will_buff_stacks = 0
	_mulan()._will_buff_left = 0.0
	await _wait_state(Player.State.FREE, 60)
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.Q) <= 0.0, int(MulanMoves.LIGHT_Q_COOLDOWN * 60.0) + 30)
	# First light Q cast: one stack for the landed skill phase.
	var hp_before := _monster.health
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q starts for the Will buff")
	assert(await _wait_health_at_most(hp_before - _move_total_damage(MulanMoves.ID_LQ1), 60), "the first Air Split lands on the monster")
	_check(_mulan()._will_buff_stacks == 1, "the first landed light Q cast grants one Will stack")
	await _wait_state(Player.State.FREE, 40)
	_mulan()._will_buff_left = 0.0
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.Q) <= 0.0, int(MulanMoves.LIGHT_Q_COOLDOWN * 60.0) + 30)
	# Second light Q cast: refreshes and stacks to two.
	hp_before = _monster.health
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "second light Q cast refreshes the Will buff")
	_check(await _wait_health_at_most(hp_before - _move_total_damage(MulanMoves.ID_LQ1), 60), "the second Air Split lands on the monster")
	_check(_mulan()._will_buff_stacks == 2, "the second landed light Q cast stacks the Will buff to two")
	# The buff regenerates Resolve at 30/s per stack for its full duration.
	_mulan().resolve = 0.0
	var resolve_before := _mulan().get_resolve()
	_check(_mulan()._will_buff_left > 0.0, "the Will buff is active after a landed hit")
	await ctx._tree.process_frame
	await ctx._tree.process_frame
	_check(_mulan().get_resolve() > resolve_before, "the Will buff regenerates Resolve over time")
	# The buff keeps generating for its full duration without further hits.
	var idle_resolve := _mulan().get_resolve()
	await ctx._tree.process_frame
	await ctx._tree.process_frame
	_check(_mulan().get_resolve() > idle_resolve, "the Will buff keeps generating without further hits")
	await _wait_state(Player.State.FREE, 60)
	await _settle_at(2.0)

func _test_mulan_will_buff_requires_enemy() -> void:
	await _fresh_monster(400)
	await _settle_at(2.0)
	_mulan().will_buff_enabled = true
	_mulan()._will_buff_stacks = 0
	_mulan()._will_buff_left = 0.0
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.Q) <= 0.0, int(MulanMoves.LIGHT_Q_COOLDOWN * 60.0) + 30)
	_monster.set_active(false)
	var start_pos := _player.global_position
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q starts against no enemy")
	_check(await _wait_state(Player.State.FREE, 60), "Air Split whiffs and returns to FREE")
	_check(_mulan()._will_buff_stacks == 0, "the Will buff does not activate without an enemy")
	_check(_mulan()._will_buff_left <= 0.0, "the Will buff has no duration without an enemy")
	_monster.set_active(true)
	await _settle_at(2.0)

func _test_mulan_will_buff_excludes_r() -> void:
	await _fresh_monster(400)
	await _settle_at(2.0)
	_mulan().will_buff_enabled = true
	_mulan()._will_buff_stacks = 0
	_mulan()._will_buff_left = 0.0
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 90)
	var before := _monster.health
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts for the Will buff exclusion check")
	_check(await _wait_health_at_most(before - _move_total_damage(MulanMoves.ID_LR_SWITCH), 60), "light R lands for the Will buff exclusion check")
	_check(await _wait_state(Player.State.FREE, 50), "light R returns to FREE for the Will buff exclusion check")
	_check(_mulan()._will_buff_stacks == 0 and _mulan()._will_buff_left <= 0.0, "light R does not start the Will buff")
	_mulan()._cooldowns[Hero.Slot.R] = 0.0
	_mulan()._cooldown_totals[Hero.Slot.R] = 0.0
	before = _monster.health
	_player.press_slot(Hero.Slot.R)
	_check(await _wait_move(MulanMoves.ID_HR_SWITCH, 10), "heavy R starts for the Will buff exclusion check")
	_check(await _wait_health_at_most(before - _move_total_damage(MulanMoves.ID_HR_SWITCH), 60), "heavy R lands for the Will buff exclusion check")
	_check(await _wait_state(Player.State.FREE, 50), "heavy R returns to FREE for the Will buff exclusion check")
	_check(_mulan()._will_buff_stacks == 0 and _mulan()._will_buff_left <= 0.0, "heavy R does not start the Will buff")
	_mulan().will_buff_enabled = false
	await _settle_at(2.0)


func _test_mulan_profile_styles() -> void:
	await _fresh_monster(400)
	await _settle_at(2.0)
	# 不怯虎威: each deflect grants two Cangpo petals.
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_mulan().marks = 0
	_mulan().resolve = 0.0
	_mulan()._grant_deflect_reward()
	_check(_mulan().get_petals() == MulanMoves.DEFLECT_PETALS_TIGER, "'Unflinching Tiger Migh' grants two Cangpo petals from a deflect")
	_mulan().marks = 0
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.ARMY
	_mulan().resolve = 0.0
	_mulan()._grant_deflect_reward()
	_check(_mulan().get_petals() == MulanMoves.DEFLECT_PETALS_BASE, "other profile styles grant no Cangpo petals from a deflect")
	_mulan().marks = 0
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	# 瀚海鏖兵: Cangpo Slash with at least two petals deals amplified damage.
	_mulan().profile_style_b = PauseMenu.ProfileStyleB.SEA
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_mulan().marks = 4
	_mulan().resolve = 0.0
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 90)
	await _wait_until(func() -> bool: return _player.is_on_floor(), 30)
	_player.press_slot(Hero.Slot.R)
	await _wait_state(Player.State.FREE, 60)
	var before_slash := _monster.health
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 60), "瀚海鏖兵 Cangpo Slash starts")
	await _wait_health_at_most(before_slash - int(round(float(_move_total_damage(MulanMoves.ID_HQ_SLASH)) * MulanMoves.SEA_SLASH_DAMAGE_MULT)), 40)
	# 忘我酣战: consumed Cangpo stacks grant attack power.
	_mulan().profile_style_b = PauseMenu.ProfileStyleB.FOCUS
	_mulan()._attack_stacks = 0
	_mulan()._attack_stack_left = 0.0
	_mulan()._grant_attack_stacks(4)
	_check(_mulan()._attack_stacks == 4, "忘我酣战 grants attack stacks from consumed Cangpo")
	_check(is_equal_approx(_mulan()._attack_multiplier(), 1.2), "忘我酣战 attack multiplier scales with stacks")
	await _wait_state(Player.State.FREE, 60)
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_mulan().profile_style_b = PauseMenu.ProfileStyleB.SEA
	_mulan()._attack_stacks = 0
	_mulan()._attack_stack_left = 0.0
	# Return to light form for the following tests.
	if _mulan().get_form() == MulanMoves.Form.HEAVY:
		await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 90)
		await _wait_until(func() -> bool: return _player.is_on_floor(), 30)
		_player.press_slot(Hero.Slot.R)
		await _wait_state(Player.State.FREE, 60)
	await _settle_at(2.0)

func _test_mulan_light_q_windmill() -> void:
	await _fresh_monster(360)
	await _settle_at(2.0)
	_check(await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.Q) <= 0.0, int(MulanMoves.LIGHT_Q_COOLDOWN * 60.0) + 30), "Q cooldown clears before Skywheel Slash windmill test")
	var rig := _player.get_node_or_null("Rig/HeroRig") as MulanRig
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q starts Air Split before recast")
	_check(await _wait_until(func() -> bool: return _mulan().is_recast_ready(Hero.Slot.Q), 90), "Air Split opens the recast window")
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ2, 10), "light Q recast starts Skywheel Slash")
	var def := MulanMoves.get_def(MulanMoves.ID_LQ2)
	_check(is_zero_approx(def.vertical_impulse) and def.hover_from < 0.0, "Skywheel Slash has no jump impulse or hover")
	_check(def.anim == &"light_q_windmill" and MulanRig.MULAN_POSES.has(&"light_q_windmill"), "Skywheel Slash uses the windmill pose")
	_check(MulanMoves.LIGHT_Q_RECAST_WINDOW > 0.0 and MulanMoves.LIGHT_Q2_RELEASE_TIME > 0.0, "light Q recast window and second-stage release time are separate tuning constants")
	_check(is_equal_approx(def.duration, MulanMoves.LIGHT_Q2_RELEASE_TIME), "Skywheel Slash duration follows LIGHT_Q2_RELEASE_TIME")
	_check(def.hit_times.size() == 2 and float(def.hit_times[-1]) < def.duration and float(def.hit_times[0]) > 0.0, "Skywheel Slash hit timings stay inside its tunable duration")
	_check(is_equal_approx(def.lunge_time, MulanMoves.LIGHT_Q2_RELEASE_TIME * (5.0 / 12.0)) and def.lunge_time < def.duration, "Skywheel Slash lunge timing scales with its tunable duration")
	var recast_y := _player.global_position.y
	if rig != null:
		_mulan().update_rig()
		rig._apply()
		var windmill_pose: Dictionary = MulanRig.MULAN_POSES[&"light_q_windmill"]
		_check(rig._active_pose == &"light_q_windmill" and rig._windmill_active, "Skywheel Slash activates the windmill rig spin")
		_check(is_equal_approx((windmill_pose[&"arm_r"] as Vector3).z, 90.0) and is_equal_approx((windmill_pose[&"arm_l"] as Vector3).z, -90.0), "windmill pose stretches both arms straight out to the body sides")
		_check(is_zero_approx((windmill_pose[&"elbow_r"] as Vector3).length()) and is_zero_approx((windmill_pose[&"elbow_l"] as Vector3).length()), "windmill pose keeps both elbows straight")
		var first_spin := rig._windmill_angle
		var axis_stable := rig._spin.basis.y.dot(Vector3.RIGHT) > 0.999
		var arms_rotate_about_axis := absf(rig._spin.basis.x.x) < 0.001
		var spun := false
		var min_spin := first_spin
		var reversed := true
		var jumped := false
		for i in 90:
			await ctx._tree.physics_frame
			var move := _player.active_skill()
			if move == null or move.get(&"id") != MulanMoves.ID_LQ2:
				break
			if _player.velocity.y > 0.001:
				jumped = true
			_mulan().update_rig()
			rig._apply()
			min_spin = minf(min_spin, rig._windmill_angle)
			if rig._windmill_angle > first_spin + 0.0001:
				reversed = false
			if rig._spin.basis.y.dot(Vector3.RIGHT) < 0.999 or rig._active_pose != &"light_q_windmill":
				axis_stable = false
			if absf(rig._spin.basis.x.x) > 0.001:
				arms_rotate_about_axis = false
			if rig._windmill_angle < first_spin - 0.5:
				spun = true
		_check(axis_stable, "Skywheel Slash keeps the transformed head-foot line as a fixed axis")
		_check(arms_rotate_about_axis, "Skywheel Slash rotates the spread arms around the head-foot axis")
		_check(spun, "Skywheel Slash spins through the slash action")
		_check(reversed, "Skywheel Slash spins in the reversed direction")
		_check(min_spin < -TAU * (MulanMoves.LIGHT_Q2_WINDMILL_TURNS - 0.1), "Skywheel Slash completes two full reversed rotations before the skill ends")
		_check(not jumped and _player.global_position.y - recast_y < 0.05, "Skywheel Slash recast does not jump or rise off the floor")
	_check(await _wait_state(Player.State.FREE, 90), "Skywheel Slash windmill recast returns to FREE")
	if rig != null:
		_mulan().update_rig()
		_check(not rig._windmill_active, "windmill spin resets after Skywheel Slash ends")
	_mulan()._cooldowns[Hero.Slot.Q] = 0.0
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q starts Air Split for the recast-window test")
	_check(await _wait_until(func() -> bool: return _mulan().is_recast_ready(Hero.Slot.Q), 90), "Air Split opens the tunable Q recast window")
	var window_frames := 0
	while _mulan().is_recast_ready(Hero.Slot.Q) and window_frames < 600:
		await ctx._tree.physics_frame
		window_frames += 1
	_check(not _mulan().is_recast_ready(Hero.Slot.Q), "light Q recast window closes after its tuned duration")
	_check(absf(float(window_frames) / 60.0 - MulanMoves.LIGHT_Q_RECAST_WINDOW) <= 0.08, "light Q recast window matches LIGHT_Q_RECAST_WINDOW without other changes")


func _test_mulan_light_e_vertical_blink() -> void:
	await _fresh_monster(350)
	_check(await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.E) <= 0.0, int(MulanMoves.LIGHT_E_COOLDOWN * 60.0) + 30), "Flower Dance cooldown clears before the vertical blink test")
	_player.global_position = Vector3(24.0, 4.5, 24.0)
	_player.velocity = Vector3.ZERO
	_player.set_facing(Vector3.RIGHT)
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LETHROW, 10), "light E starts Flower Dance in midair")
	_check(await _wait_until(func() -> bool: return _mulan().is_recast_ready(Hero.Slot.E), 60), "midair thrown blade becomes ready for recast")
	_check(await _wait_state(Player.State.FREE, 40), "midair Flower Dance throw returns to FREE")
	var free_y := _player.global_position.y
	_check(await _wait_until(func() -> bool: return _player.global_position.y < free_y - 0.8 and _player.velocity.y < 0.0, 40), "thrown blade spin does not suspend gravity")
	var recast_from := _player.global_position
	var blade_ground_y: float = _mulan()._sword_anchor.y
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LERECAST, 10), "midair E recast starts Gathered Bloom")
	_check(_player.global_position.y > recast_from.y + 0.5, "E recast blinks upward toward the thrown blade")
	_check(absf(_player.global_position.y - blade_ground_y) <= 0.12, "E recast lands at the blade's height instead of keeping the old height")
	var recast_y := _player.global_position.y
	var hovered := true
	for i in 12:
		await ctx._tree.physics_frame
		if _player.get_state() != Player.State.ATTACK or not is_equal_approx(_player.global_position.y, recast_y) or not is_zero_approx(_player.velocity.y):
			hovered = false
	_check(hovered, "Gathered Bloom suspends gravity during the slash after teleport")
	_check(await _wait_state(Player.State.FREE, 50), "midair Gathered Bloom returns to FREE")
	_check(_player.velocity.y < 0.0, "gravity resumes after Gathered Bloom ends")
	await _settle_at(2.0)


func _test_mulan_skills_suspend_gravity() -> void:
	await _settle_at(2.0)
	_check(await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.Q) <= 0.0, int(MulanMoves.LIGHT_Q_COOLDOWN * 60.0) + 30), "Q cooldown clears before the gravity suspension test")
	_player.global_position = Vector3(24.0, 8.0, 24.0)
	_player.velocity = Vector3(0.0, 4.0, 0.0)
	_player.set_facing(Vector3.RIGHT)
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "midair light Q starts Air Split")
	_check(is_zero_approx(_player.velocity.y), "Air Split resets inherited vertical velocity at action start")
	var skill_y := _player.global_position.y
	var hovered := true
	for i in 12:
		await ctx._tree.physics_frame
		if _player.get_state() != Player.State.ATTACK or not is_equal_approx(_player.global_position.y, skill_y) or not is_zero_approx(_player.velocity.y):
			hovered = false
	_check(hovered, "Air Split suspends gravity while discharging")
	_check(await _wait_state(Player.State.FREE, 50), "midair Air Split returns to FREE")
	_check(_player.velocity.y < 0.0, "gravity resumes after Air Split ends")
	await _settle_at(2.0)

func _test_mulan_form_and_heavy_moves() -> void:
	await _fresh_monster(500)
	await _settle_at(2.0)
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 90)
	var before := _monster.health
	await _wait_until(func() -> bool: return _player.is_on_floor(), 30)
	_player.press_slot(Hero.Slot.R)
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "light R switches Mulan to heavy form immediately")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.R), MulanMoves.LIGHT_R_COOLDOWN), "light R starts its 1s cooldown")
	_check(_slot_state(_player.get_hero_snapshot(), "R") == "active", "heavy switch highlights R during the action")
	var rig := _player.get_node_or_null("Rig/HeroRig") as MulanRig
	var heavy_weapon: Node3D = null
	var light_weapon: Node3D = null
	if rig != null:
		heavy_weapon = rig.find_child("heavy_weapon", true, false) as Node3D
		light_weapon = rig.find_child("weapon", true, false) as Node3D
	_check(heavy_weapon != null and heavy_weapon.visible, "heavy form shows the carried great sword")
	_check(heavy_weapon != null and heavy_weapon.get_parent().name == "elbow_r", "heavy form grips the great sword in the right hand")
	_check(light_weapon != null and not light_weapon.visible, "heavy form hides the dual light blades")
	_check(String(_player.get_hero_snapshot().get("form_id", "")) == "heavy", "heavy snapshot marks heavy form for the HUD")
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge")
	var blooming_edge := _move_total_damage(MulanMoves.ID_LR_SWITCH)
	_check(await _wait_health_at_most(before - blooming_edge, 60), "Blooming Edge deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 40), "Blooming Edge returns to FREE")
	_player.toggle_crouch()
	await ctx._tree.physics_frame
	_check(rig != null and not heavy_weapon.visible, "crouching hides the great sword")
	_player.toggle_crouch()
	await ctx._tree.physics_frame
	_check(rig != null and heavy_weapon.visible, "standing up shows the great sword again")
	_check(await _wait_health_at_most(before - blooming_edge, 10) and _monster.health == before - blooming_edge, "Blooming Edge deals its exact derived damage")

	var left_hand: Node3D = rig.find_child("weapon_l", true, false) as Node3D if rig != null else null
	if left_hand != null and heavy_weapon != null:
		for i in 10:
			await ctx._tree.physics_frame
		_check(left_hand.global_position.distance_to(heavy_weapon.global_position) < 0.05, "heavy idle keeps the left hand on the hilt")
		Input.action_press(&"move_forward")
		for i in 8:
			await ctx._tree.physics_frame
		_check(left_hand.global_position.distance_to(heavy_weapon.global_position) < 0.05, "heavy run keeps the left hand on the hilt")
		Input.action_release(&"move_forward")
		for i in 4:
			await ctx._tree.physics_frame

	await _settle_at(2.0)
	before = _monster.health
	var resolve_before := _mulan().get_resolve()
	var heavy_ids: Array[StringName] = [MulanMoves.ID_H1, MulanMoves.ID_H2, MulanMoves.ID_H3, MulanMoves.ID_H4]
	var heavy_cumulative: Array[int] = []
	var heavy_total := 0
	for id in heavy_ids:
		heavy_total += _move_total_damage(id)
		heavy_cumulative.append(heavy_total)
	for i in 4:
		_player.press_attack()
		await ctx._tree.physics_frame
		_player.release_attack()
		_check(await _wait_move(heavy_ids[i], 50), "heavy basic %d is %s" % [i + 1, heavy_ids[i]])
		_check(await _wait_health_at_most(before - heavy_cumulative[i], 90), "heavy basic %d deals its share of %d" % [i + 1, heavy_total])
		if rig != null:
			_check(rig._heavy_slash_spin == (i > 0), "heavy basic %d sword spin follows the chain" % [i + 1])
		if i == 3 and rig != null:
			_check(rig._active_pose == MulanRig.MOTION_LEAP_SLASH, "heavy basic 4 plays the leap slash motion")
	_check(await _wait_state(Player.State.FREE, 40), "four heavy basics return to FREE")
	_check(_monster.health == before - heavy_total, "four heavy basics deal their derived total damage")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before), "heavy basics do not grant Resolve")

	await _settle_at(4.1)
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.E), 0.0), "heavy E exposes no cooldown")
	before = _monster.health
	_mulan().resolve = 1000.0
	resolve_before = _mulan().get_resolve()
	var marks_before := _mulan().marks
	var slashes := mini(4, int(floor((resolve_before + 0.0001) / MulanMoves.RESOLVE_PER_HEAVY_E_SLASH)))
	_check(slashes > 0, "heavy E has enough Resolve to slash")
	var previous_z := _player.global_position.z
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "heavy E starts Rapid Bloom")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before), "Rapid Bloom does not consume Resolve on cast")
	_check(_mulan().has_super_armor(), "Rapid Bloom grants super armor")
	_check(is_equal_approx(_mulan().get_damage_reduction(), MulanMoves.DAMAGE_REDUCTION), "Rapid Bloom grants 50% damage reduction")
	_player.health = _player.MAX_HEALTH
	_check(not _player.resolve_enemy_attack(_player.global_position + Vector3(0.0, 0.0, 1.0)), "heavy E hit lands on Mulan")
	_check(_player.health == _player.MAX_HEALTH - _reduced_enemy_damage(), "heavy E reduces enemy damage by 50%")
	var rapid_cumulative: Array[int] = []
	var rapid_total := 0
	for i in slashes:
		rapid_total += _move_damage_at(MulanMoves.ID_HE_RAPID, i)
		rapid_cumulative.append(rapid_total)
		_check(await _wait_health_at_most(before - rapid_cumulative[i], 130), "Rapid Bloom slash %d lands one hit" % [i + 1])
		_check(is_equal_approx(_mulan().get_resolve(), resolve_before - float(i + 1) * MulanMoves.RESOLVE_PER_HEAVY_E_SLASH), "Rapid Bloom consumes 250 Resolve only when slash %d begins" % [i + 1])
		_check(_mulan().marks == marks_before + (i + 1) * MulanMoves.MARKS_PER_HEAVY_E_SLASH, "Rapid Bloom grants a Cangpo petal by slash %d" % [i + 1])
		if rig != null:
			_check(rig._heavy_slash_spin == (i > 0), "Rapid Bloom sword spin follows the slash cycle")
			if i == slashes - 1:
				_check(rig._active_pose == MulanRig.MOTION_LEAP_SLASH, "Rapid Bloom's last slash plays the leap slash motion")
			else:
				_check(rig._active_pose != MulanRig.MOTION_LEAP_SLASH, "Rapid Bloom slash %d keeps its fast slash pose" % [i + 1])
		var stepped := previous_z - _player.global_position.z
		_check(absf(stepped - MulanMoves.HEAVY_E_STEP_DISTANCE) <= 0.08, "Rapid Bloom slash %d takes one forward step" % [i + 1])
		previous_z = _player.global_position.z
	_check(await _wait_state(Player.State.FREE, 130), "Rapid Bloom returns to FREE")
	_check(_monster.health == before - rapid_total, "Rapid Bloom deals one slash per 250 Resolve")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.E), 0.0), "Rapid Bloom does not start a cooldown")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before - float(slashes) * MulanMoves.RESOLVE_PER_HEAVY_E_SLASH), "Rapid Bloom consumes 250 Resolve per slash")
	_check(_mulan().marks == marks_before + slashes * MulanMoves.MARKS_PER_HEAVY_E_SLASH, "Rapid Bloom grants half a Cangpo petal per slash")

func _test_mulan_heavy_charged_follow_up() -> void:
	await _fresh_monster(700)
	await _settle_at(4.5)
	var before := _monster.health
	var charged_damage := _move_total_damage(MulanMoves.ID_HCHARGED)
	var follow_damage := _move_total_damage(MulanMoves.ID_HCHARGED_FOLLOW)
	_player.press_attack()
	_check(await _wait_move(MulanMoves.ID_HCHARGED, 40), "holding LMB starts Charging Bull in heavy form")
	_check(await _wait_health_at_most(before - charged_damage, 80), "Charging Bull forward slash deals its derived damage")
	_check(await _wait_move(MulanMoves.ID_HCHARGED_FOLLOW, 80), "holding LMB through Charging Bull starts the forward follow-up slash")
	var follow_rig := _player.get_node_or_null("Rig/HeroRig") as MulanRig
	_check(follow_rig != null and follow_rig._active_pose == MulanRig.MOTION_LEAP_SLASH, "Charging Bull follow-up plays the leap slash motion")
	_check(await _wait_health_at_most(before - charged_damage - follow_damage, 80), "Charging Bull follow-up slash deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 90), "Charging Bull follow-up ends while LMB remains held")
	_check(_monster.health == before - charged_damage - follow_damage, "held Charging Bull combo performs exactly one follow-up")
	_player.release_attack()

	await _fresh_monster(700)
	await _settle_at(4.5)
	before = _monster.health
	_player.press_attack()
	_check(await _wait_move(MulanMoves.ID_HCHARGED, 40), "holding LMB starts Charging Bull before release")
	_player.release_attack()
	_check(await _wait_health_at_most(before - charged_damage, 80), "released Charging Bull still lands its forward slash")
	_check(await _wait_state(Player.State.FREE, 80), "released Charging Bull recovers to FREE")
	_check(_monster.health == before - charged_damage, "releasing LMB after Charging Bull prevents the follow-up slash")
	await ctx._tree.physics_frame
	await ctx._tree.physics_frame
	_check(_monster.health == before - charged_damage, "released Charging Bull does not add a delayed follow-up hit")


func _test_mulan_heavy_e_sequence_control() -> void:
	var mulan := _mulan()

	await _fresh_monster(600)
	await _settle_at(2.0)
	mulan.resolve = 600.0
	mulan.marks = 0
	var before := _monster.health
	var rapid_one := _move_damage_at(MulanMoves.ID_HE_RAPID, 0)
	var rapid_two := _move_damage_at(MulanMoves.ID_HE_RAPID, 1)
	var rapid_pair := rapid_one + rapid_two
	var short_q_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH) + _move_total_damage(MulanMoves.ID_HQ_SLASH)
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts with partial Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 600.0), "Rapid Bloom does not spend Resolve before the first step")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom first slash lands from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 350.0), "Rapid Bloom consumes 250 for the first slash")
	_check(mulan.marks == 1, "Rapid Bloom earns half a petal on the first slash")
	_check(_monster.health == before - rapid_one, "Rapid Bloom has dealt only one slash before the next cycle")
	_check(await _wait_health_at_most(before - rapid_pair, 130), "Rapid Bloom second slash lands from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 100.0), "Rapid Bloom consumes 250 for the second slash")
	_check(mulan.marks == 2, "Rapid Bloom earns one Cangpo petal across two slashes")
	_check(await _wait_state(Player.State.FREE, 130), "Rapid Bloom stops when less than 250 Resolve remains")
	_check(_monster.health == before - rapid_pair, "Rapid Bloom performs exactly two slashes from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 100.0), "Rapid Bloom leaves sub-250 Resolve unspent")
	_check(mulan.marks == 2, "Rapid Bloom leaves exactly one petal after stopping")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.marks = 4
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before buffered Cangpo Advance")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before Q is buffered")
	_player.press_slot(Hero.Slot.Q)
	var active := _player.active_skill()
	_check(active != null and active.get(&"id") == MulanMoves.ID_HQ_RUSH, "Q during Rapid Bloom starts Cangpo Advance immediately")
	await ctx._tree.physics_frame
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 10), "Cangpo Advance continues after Q is released")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 60), "the Cangpo Advance lands its slash")
	_check(await _wait_health_at_most(before - rapid_one - short_q_damage, 90), "the short Q slash deals its damage")
	_check(await _wait_state(Player.State.FREE, 200), "the short Q interrupt ends Rapid Bloom without a refresh")
	_check(_monster.health == before - rapid_one - short_q_damage, "Rapid Bloom does not resume after the short Q")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.marks = 2
	await _wait_until(func() -> bool: return _player.get_stamina() >= Skills.MAX_STAMINA - 0.01, 240)
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before buffered dodge")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before dodge is buffered")
	_player.press_dodge()
	_check(_player.get_state() == Player.State.ROLL, "dodge cancels Rapid Bloom immediately")
	_check(is_equal_approx(mulan.get_resolve(), 750.0), "dodge interrupt spends only the completed slash")
	_check(mulan.marks == 3, "dodge interrupt keeps the completed slash petal")
	_check(_monster.health == before - rapid_one, "dodge interrupt lands only the completed slash")
	_check(await _wait_state(Player.State.FREE, 90), "Rapid Bloom dodge recovery returns to FREE")
	_check(_monster.health == before - rapid_one, "no further Rapid Bloom slashes land after the dodge")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before the jump")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before the jump")
	_player.press_jump()
	_check(_player.velocity.y > 0.0, "jump cancels Rapid Bloom immediately and launches the player")
	_check(_monster.health == before - rapid_one, "jump interrupt lands only the completed slash")
	_check(await _wait_state(Player.State.FREE, 120), "Rapid Bloom jump recovery returns to FREE")


func _test_mulan_heavy_e_long_q_interrupt() -> void:
	var mulan := _mulan()
	await _fresh_monster(800)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.marks = 8
	var before := _monster.health
	var rapid_one := _move_damage_at(MulanMoves.ID_HE_RAPID, 0)
	var rush_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH)
	var assault_damage := _move_total_damage(MulanMoves.ID_HQ_PURSUIT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before the long Q")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before the long Q")
	var after_first := _monster.health
	var expected_swords := 8
	_player.press_slot(Hero.Slot.Q)
	_check(_player.active_skill() != null and _player.active_skill().get(&"id") == MulanMoves.ID_HQ_RUSH, "holding Q during Rapid Bloom starts Cangpo Advance immediately")
	_check(mulan._heavy_q_pressing, "Q during Rapid Bloom starts tracking the held charge")
	_check(await _wait_until(func() -> bool: return mulan.active_move() == null and mulan._heavy_q_pressing, 60), "holding Q interrupts Rapid Bloom and continues into the Cangpo charge")
	var charge_health := _monster.health
	_player.press_slot(Hero.Slot.E)
	for i in 30:
		await ctx._tree.physics_frame
	_check(mulan.active_move() == null and mulan._heavy_q_pressing, "Rapid Bloom cannot resume its continuous slashes during the long Q charge")
	_check(_monster.health == charge_health, "no Rapid Bloom slash lands during the long Q charge")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 240), "holding Q through Rapid Bloom reaches full charge and triggers Cangpo Assault")
	_player.release_slot(Hero.Slot.Q)
	var full_q_damage := 2 * rush_damage + assault_damage + expected_swords * pursuit_sword
	_check(await _wait_health_at_most(after_first - full_q_damage, 100), "held-Q Cangpo Assault lands its giant swords")
	_check(_monster.health == after_first - full_q_damage, "held Q during Rapid Bloom skips Cangpo Slash")
	_check(is_zero_approx(mulan.get_petals()), "held Q during Rapid Bloom spends all whole petals on Cangpo Assault")
	_check(await _wait_state(Player.State.FREE, 120), "long Q during Rapid Bloom ends in FREE without resuming E")
	for i in 30:
		await ctx._tree.physics_frame
	_check(mulan.active_move() == null and _player.get_state() == Player.State.FREE, "Rapid Bloom does not auto-continue after full-charge Q")
	_check(_monster.health == after_first - full_q_damage, "no extra Rapid Bloom slashes land after full-charge Q")
	_check(is_equal_approx(mulan.get_resolve(), 750.0), "full-charge Q leaves the remaining Rapid Bloom Resolve unspent")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.marks = 8
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before the held-then-released Q")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before the held-then-released Q")
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_until(func() -> bool: return mulan.active_move() == null and mulan._heavy_q_pressing, 60), "holding Q after the immediate Cangpo Advance continues into its charge")
	_player.release_slot(Hero.Slot.Q)
	_check(_player.active_skill() != null and _player.active_skill().get(&"id") == MulanMoves.ID_HQ_RUSH, "releasing a partial Rapid Bloom Q charge starts Cangpo Advance")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 60), "the released partial charge advance reaches Cangpo Slash")
	var partial_q_damage := rapid_one + 2 * rush_damage + _move_total_damage(MulanMoves.ID_HQ_SLASH)
	_check(await _wait_health_at_most(before - partial_q_damage, 90), "the released partial charge slash deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 120), "the released partial charge slash ends in FREE without resuming E")
	for i in 30:
		await ctx._tree.physics_frame
	_check(mulan.active_move() == null, "Rapid Bloom does not auto-continue after a partial Q charge")
	_check(_monster.health == before - partial_q_damage, "partial Q charge deals slash and Rapid Bloom damage")
	_check(is_equal_approx(mulan.get_resolve(), 750.0), "partial Q charge leaves Rapid Bloom Resolve unspent")


func _test_mulan_heavy_e_short_q_refresh() -> void:
	var mulan := _mulan()
	await _fresh_monster(700)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.marks = 0
	var before := _monster.health
	var rapid_one := _move_damage_at(MulanMoves.ID_HE_RAPID, 0)
	var rush_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH)
	var deflected_assault := _mulan().attack_damage(MulanMoves.get_def(MulanMoves.ID_HQ_PURSUIT).damage_percent_at(0) + MulanMoves.HEAVY_Q_DEFLECT_DAMAGE_PERCENT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before the refresh Q")
	_check(await _wait_health_at_most(before - rapid_one, 70), "Rapid Bloom lands its first slash before the refresh Q")
	_player.press_slot(Hero.Slot.Q)
	_check(_player.active_skill() != null and _player.active_skill().get(&"id") == MulanMoves.ID_HQ_RUSH, "Q interrupts Rapid Bloom immediately without waiting for slash recovery")
	await ctx._tree.physics_frame
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 120), "short Q starts Cangpo Advance during Rapid Bloom")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 60), "Cangpo Advance reaches Cangpo Slash")
	_deflected_count = 0
	var hits_before := _player.hits_taken
	_check(_player.resolve_enemy_attack(_player.global_position), "Cangpo Slash deflects during the combo")
	_check(_deflected_count == 1, "the Q deflect emits the deflected signal")
	_check(_player.hits_taken == hits_before, "the Q deflect negates the enemy hit")
	_check(is_equal_approx(mulan.get_resolve(), 1000.0), "the Q deflect refills Resolve")
	_check(mulan._queued_pursuit, "the Q deflect queues the Cangpo Assault pursuit")
	_check(await _wait_health_at_most(before - rapid_one - rush_damage - deflected_assault, 100), "Cangpo Assault deals its deflected bonus damage before the pursuit")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 60), "the Q deflect fires the Cangpo Assault when the slash finishes")
	_check(await _wait_state(Player.State.FREE, 120), "the deflect pursuit ends in FREE without resuming Rapid Bloom")
	var expected := before - rapid_one - rush_damage - deflected_assault - pursuit_sword
	_check(_monster.health == expected, "the deflect pursuit lands its derived sword damage")
	_check(await _wait_health_at_most(expected, 120), "the deflect pursuit reaches its exact expected health")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 500.0
	mulan.marks = 0
	before = _monster.health
	Input.action_press(&"move_right")
	var turn_dir := _player.move_input()
	_check(turn_dir != Vector3.ZERO, "movement input provides a Rapid Bloom turn direction")
	var start_pos := _player.global_position
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before turning")
	var rapid_pair := rapid_one + _move_damage_at(MulanMoves.ID_HE_RAPID, 1)
	_check(await _wait_health_at_most(before - rapid_one, 70), "first Rapid Bloom slash lands before turning")
	var first_pos := _player.global_position
	var first_step := first_pos - start_pos
	first_step.y = 0.0
	_check(first_step.length() >= MulanMoves.HEAVY_E_STEP_DISTANCE - 0.08 and first_step.normalized().dot(Vector3.FORWARD) > 0.95, "first Rapid Bloom step follows the starting facing")
	var turned := await _wait_until(func() -> bool: return _player.get_facing().dot(turn_dir) > 0.995, 90)
	Input.action_release(&"move_right")
	_check(turned, "holding movement in the recovery gap turns Mulan toward the input")
	_check(await _wait_health_at_most(before - rapid_pair, 130), "second Rapid Bloom slash lands after turning")
	var second_step := _player.global_position - first_pos
	second_step.y = 0.0
	_check(absf(second_step.length() - MulanMoves.HEAVY_E_STEP_DISTANCE) <= 0.08, "turned Rapid Bloom step keeps the same step distance")
	_check(second_step.normalized().dot(turn_dir) > 0.95, "second Rapid Bloom step follows the turn input")
	_check(await _wait_state(Player.State.FREE, 130), "turned Rapid Bloom sequence returns to FREE")
	_check(_monster.health == before - rapid_pair, "turned Rapid Bloom sequence deals two slashes")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "turned Rapid Bloom consumes both available slashes")

func _test_mulan_guardian_and_pursuit() -> void:
	await _fresh_monster(900)
	await _settle_at(2.0)
	var before := _monster.health
	_mulan().marks = 2
	var marks_before := _mulan().marks
	var camera := _player.get_parent().get_node("OrbitCamera") as OrbitCamera
	var rig := _player.get_node("Rig/HeroRig")
	_player.press_slot(Hero.Slot.T)
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "T switches Mulan to heavy form immediately on press")
	_check(rig != null and rig.get(&"_form") == &"heavy", "T charging shows the heavy form rig immediately")
	_check(_player.active_skill() == null, "Guardian Blade waits for the close-up to finish")
	_check(_mulan().is_action_invulnerable(), "Guardian Blade makes Mulan invulnerable as soon as T is pressed")
	_check(_player.resolve_enemy_attack(_player.global_position), "enemy attack cannot hit Mulan during the T close-up")
	_check(is_zero_approx(_mulan().get_cooldown(Hero.Slot.T)), "Guardian Blade cooldown waits for the skill to finish")
	_check(camera.is_closeup_active(), "Guardian Blade starts a close-up shot")
	_check(await _wait_until(func() -> bool: return rig != null and rig.get(&"_active_pose") == &"heavy_q_charge", 12), "Mulan holds the heavy Q charging pose during the T close-up")
	_check(await _wait_until(func() -> bool: return camera.closeup_blend() > 0.75, 20), "Guardian Blade close-up moves the camera in")
	_check(camera.global_position.distance_to(_player.global_position + Vector3(0.0, 1.32, 0.0)) < 2.8, "Guardian Blade close-up frames Mulan closely")
	_check(_player.active_skill() == null, "Guardian Blade still waits while the close-up is active")
	_check(await _wait_move(MulanMoves.ID_T_GUARDIAN, int(ceil(Hero.T_CLOSEUP_TIME * 60.0)) + 20), "T starts Guardian Blade after the close-up")
	_check(not camera.is_closeup_active(), "close-up ends before Guardian Blade starts")
	var behind := -_player.get_facing()
	behind.y = 0.0
	var to_camera := camera.global_position - _player.global_position
	to_camera.y = 0.0
	_check(to_camera.normalized().dot(behind.normalized()) > 0.99, "after T charging the camera sits behind Mulan")
	var to_hero := _player.global_position + Vector3(0.0, camera.target_height, 0.0) - camera.global_position
	_check((-camera.global_basis.z).normalized().dot(to_hero.normalized()) > 0.98, "after T charging the camera looks toward Mulan")
	_check(is_zero_approx(_mulan().get_cooldown(Hero.Slot.T)), "Guardian Blade cooldown does not start with the action")
	_check(_mulan().is_action_invulnerable(), "Guardian Blade makes Mulan untargetable while casting")
	_check(_player.resolve_enemy_attack(_player.global_position), "enemy attack cannot hit casting Mulan")
	var past_iframe := await _wait_until(func() -> bool:
		var move := _player.active_skill()
		return move != null and move.get(&"id") == MulanMoves.ID_T_GUARDIAN and _mulan()._action_time > MulanMoves.GUARDIAN_IFRAME_TIME, 90)
	_check(past_iframe, "Guardian Blade reaches the end of its action past the normal i-frame window")
	_check(_mulan().is_action_invulnerable(), "Guardian Blade stays invulnerable through the whole T release")
	_check(_player.resolve_enemy_attack(_player.global_position), "enemy attack cannot hit Mulan late in the T release")
	var guardian_damage := _move_total_damage(MulanMoves.ID_T_GUARDIAN)
	_check(await _wait_health_at_most(before - guardian_damage, 110), "Guardian Blade lands its ultimate phases for the derived total")
	_check(await _wait_state(Player.State.FREE, 60), "Guardian Blade returns to FREE")
	_check(not _mulan().is_action_invulnerable(), "Mulan is vulnerable again after the T release finishes")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.T), MulanMoves.T_COOLDOWN), "Guardian Blade starts cooldown after finishing")
	_check(not camera.is_closeup_active(), "Guardian Blade close-up ends before returning to FREE")
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "Guardian Blade leaves Mulan in heavy form")
	_check(is_equal_approx(_mulan().get_resolve(), MulanMoves.MAX_RESOLVE), "Guardian Blade completion fills Resolve to 1000")
	_check(_mulan().free_pursuit_ready, "Guardian Blade completion prepares a free Cangpo Assault")
	_check(_mulan().marks == marks_before, "Guardian Blade does not consume Cangpo petals")

	before = _monster.health
	var expected_swords := 2
	var assault_damage := _move_total_damage(MulanMoves.ID_HQ_PURSUIT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 5), "free pursuit starts Cangpo Assault immediately")
	_check(not _mulan().free_pursuit_ready, "free pursuit is consumed")
	_check(is_zero_approx(_mulan().get_petals()), "Cangpo Assault spends all whole petals")
	var total := before - assault_damage - expected_swords * pursuit_sword
	_check(await _wait_health_at_most(total, 100), "Cangpo Assault spawns two giant swords per petal")
	_check(await _wait_state(Player.State.FREE, 60), "Cangpo Assault returns to FREE")
	_check(_monster.health == total, "Cangpo Assault giant swords deal exact derived damage")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "free pursuit does not start Q cooldown")

func _test_mulan_guardian_knockback() -> void:
	_check(is_equal_approx(MulanMoves.get_def(MulanMoves.ID_T_GUARDIAN).knockback, MulanMoves.GUARDIAN_KNOCKBACK), "Guardian Blade carries the Knockback attribute")
	var center := _player.get_parent().get_node("MonsterControlCenter") as MonsterControlCenter
	var roaming := _player.get_parent().get_node("RoamingMonster") as RoamingMonster
	center.select_index(1)
	roaming.attacks_enabled = false
	roaming.respawn()
	await _settle_at(2.0)
	roaming.global_position = _player.global_position + Vector3(0.0, 0.0, -2.0)
	_mulan()._cooldowns[Hero.Slot.T] = 0.0
	var start := roaming.global_position
	var before := roaming.health
	_player.press_slot(Hero.Slot.T)
	_check(await _wait_move(MulanMoves.ID_T_GUARDIAN, int(ceil(Hero.T_CLOSEUP_TIME * 60.0)) + 20), "T starts Guardian Blade on the roaming monster after the close-up")
	_check(await _wait_until(func() -> bool: return roaming.health < before, 60), "Guardian Blade hits the movable monster")
	_check(await _wait_state(Player.State.FREE, 90), "Guardian Blade knockback test returns to FREE")
	_check(roaming.global_position.z < start.z - 0.5, "Guardian Blade knocks the movable monster away")
	center.select_index(0)
	roaming.attacks_enabled = false
	roaming.respawn()
	roaming.global_position = Vector3.ZERO
	_mulan().free_pursuit_ready = false
	_mulan()._cooldowns[Hero.Slot.T] = 0.0


func _test_mulan_counter_and_heavy_deflect() -> void:
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 120)
	await _fresh_monster(900)
	await _settle_at(2.0)
	_mulan().resolve = 0.0
	_mulan().marks = 0
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	await _wait_until(func() -> bool: return _player.is_on_floor(), 30)
	_player.press_slot(Hero.Slot.R)
	_check(_mulan().get_form() == MulanMoves.Form.LIGHT, "heavy R switches Mulan back to light form")
	_check(await _wait_move(MulanMoves.ID_HR_SWITCH, 10), "heavy R starts Blooming Return")
	_deflected_count = 0
	var first_r_hits_before := _player.hits_taken
	_check(_player.resolve_enemy_attack(_player.global_position), "heavy R Blooming Return deflects an enemy hit")
	_check(_deflected_count == 1, "heavy R deflect emits the deflected signal")
	_check(_player.hits_taken == first_r_hits_before, "heavy R deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "heavy R deflect shows the DEFLECT callout")
	_check(is_equal_approx(_mulan().get_resolve(), MulanMoves.RESOLVE_ON_DEFLECT), "heavy R deflect grants Swift Blade Will from the deflect")
	_check(_mulan().perfect_counter_ready, "heavy R deflect arms the Attack After Perfect Dodge counter")
	_check(_mulan().get_petals() == MulanMoves.DEFLECT_PETALS_TIGER, "heavy R deflect grants two Cangpo petals immediately")
	_check(_player.active_skill() != null and _player.active_skill().id == MulanMoves.ID_HR_SWITCH, "heavy R deflect keeps Blooming Return active")
	_check(await _wait_state(Player.State.FREE, 50), "Blooming Return returns to FREE")
	_check(is_equal_approx(_mulan().get_resolve(), MulanMoves.RESOLVE_ON_DEFLECT + MulanMoves.RESOLVE_ON_HEAVY_R_ATTACK), "Blooming Return grants its hit Swift Blade Will after deflecting")
	_check(_mulan().get_petals() == MulanMoves.DEFLECT_PETALS_TIGER, "Blooming Return grants two Cangpo petals after deflecting")

	await _settle_at(2.0)
	_perfect_dodge_count = 0
	var dodges_before := _player.perfect_dodges
	var hits_before := _player.hits_taken
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 5), "Mulan roll starts")
	_check(_player.resolve_enemy_attack(_player.global_position), "roll i-frames negate an enemy hit")
	_check(_player.perfect_dodges == dodges_before + 1, "roll i-frames count as Perfect Dodge")
	_check(_mulan().perfect_counter_ready, "Mulan arms her perfect-dodge counter")
	_check(_player.hits_taken == hits_before, "Perfect Dodge takes no hit")
	_check(await _wait_state(Player.State.FREE, 60), "Mulan roll recovers")

	await _settle_at(2.0)
	var before_counter := _monster.health
	_countered_count = 0
	hits_before = _player.hits_taken
	_player.press_attack()
	_check(await _wait_move(MulanMoves.ID_LCOUNTER, 5), "armed light counter upgrades the next attack to Swift Twin Slash")
	_check(not _mulan().perfect_counter_ready, "perfect counter is consumed by the attack")
	_check(_player.resolve_enemy_attack(_player.global_position), "Swift Twin Slash counters an enemy hit")
	_check(_countered_count == 1, "counter emits the countered signal")
	_check(_player.hits_taken == hits_before, "counter negates the enemy hit")
	_check(_hud.get_callout() == "COUNTER", "HUD labels the counter callout")
	var counter_damage := _move_total_damage(MulanMoves.ID_LCOUNTER)
	_check(await _wait_health_at_most(before_counter - counter_damage, 60), "Swift Twin Slash lands its derived hits")
	_check(await _wait_state(Player.State.FREE, 50), "Swift Twin Slash returns to FREE")
	_check(_monster.health == before_counter - counter_damage, "Swift Twin Slash deals its exact derived damage")

	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 120)
	await _settle_at(2.0)
	_mulan().resolve = 100.0
	_player.press_slot(Hero.Slot.R)
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "light R returns to heavy form for Cangpo Advance")
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge again")
	_deflected_count = 0
	var second_r_hits_before := _player.hits_taken
	_check(_player.resolve_enemy_attack(_player.global_position), "light R Blooming Edge deflects an enemy hit")
	_check(_deflected_count == 1, "light R deflect emits the deflected signal")
	_check(_player.hits_taken == second_r_hits_before, "light R deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "light R deflect shows the DEFLECT callout")
	_check(is_equal_approx(_mulan().get_resolve(), 100.0 + MulanMoves.RESOLVE_ON_DEFLECT), "light R deflect grants Swift Blade Will immediately")
	_check(_mulan().get_petals() == min(MulanMoves.MAX_PETALS, MulanMoves.MARKS_ON_DEFLECT * 2), "light R deflect grants Cangpo marks immediately")
	_check(_player.active_skill() != null and _player.active_skill().id == MulanMoves.ID_LR_SWITCH, "light R deflect keeps Blooming Edge active")
	_check(await _wait_state(Player.State.FREE, 50), "second Blooming Edge returns to FREE")

	await _settle_at(2.0)
	var before_deflect := _monster.health
	_check(before_deflect >= 500, "counter test starts with a high enough health monster")
	var petals_before_deflect := _mulan().get_petals()
	_mulan().resolve = 100.0
	hits_before = _player.hits_taken
	_deflected_count = 0
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "heavy Q release starts Cangpo Advance")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "Cangpo Advance has no cooldown")
	_check(_player.resolve_enemy_attack(_player.global_position), "Cangpo Advance deflects a hit during its rush")
	_check(_deflected_count == 1, "deflect emits the deflected signal")
	_check(_player.hits_taken == hits_before, "deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "HUD labels the deflect callout")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "rush deflect leaves heavy Q without a cooldown")
	_check(is_equal_approx(_mulan().get_resolve(), 100.0 + MulanMoves.RESOLVE_ON_DEFLECT), "rush deflect grants Swift Blade Will immediately")
	var after_deflect_marks: int = min(MulanMoves.MAX_MARKS, petals_before_deflect * 2 + MulanMoves.MARKS_ON_DEFLECT)
	_check(after_deflect_marks == MulanMoves.MAX_MARKS, "rush deflect reaches four Cangpo marks")
	_check(_mulan()._queued_pursuit, "rush deflect queues the Cangpo Assault pursuit")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 60), "rush deflect triggers Cangpo Assault when the rush finishes")
	var deflect_swords := 8
	var rush_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH)
	var deflected_assault := _mulan().attack_damage(MulanMoves.get_def(MulanMoves.ID_HQ_PURSUIT).damage_percent_at(0) + MulanMoves.HEAVY_Q_DEFLECT_DAMAGE_PERCENT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	_check(is_zero_approx(_mulan().get_petals()), "rush deflect spends whole petals on pursuit swords")
	var expected := before_deflect - rush_damage - deflected_assault - deflect_swords * pursuit_sword
	var rush_ok := await _wait_health_at_most(expected, 100)
	var rush_state := await _wait_state(Player.State.FREE, 60)
	_check(rush_ok, "rush deflect pursuit lands its giant swords")
	_check(rush_state, "rush deflect pursuit returns to FREE")
	_check(_monster.health == expected, "rush deflect pursuit deals exact derived damage")

func _test_mulan_heavy_q_charge_release() -> void:
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "heavy Q release tests start in heavy form")
	var rush_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH)
	var slash_damage := _move_total_damage(MulanMoves.ID_HQ_SLASH)
	var short_q_damage := rush_damage + slash_damage
	var deflected_assault := _mulan().attack_damage(MulanMoves.get_def(MulanMoves.ID_HQ_PURSUIT).damage_percent_at(0) + MulanMoves.HEAVY_Q_DEFLECT_DAMAGE_PERCENT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)

	await _fresh_monster(500)
	await _settle_at(2.0)
	var before := _monster.health
	var start_pos := _player.global_position
	_mulan().marks = 0
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.ARMY
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "short heavy Q release starts Cangpo Advance rush")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into Cangpo Slash")
	var q_rig := _player.get_node_or_null("Rig/HeroRig") as MulanRig
	_check(q_rig != null and q_rig._active_pose == MulanRig.MOTION_LEAP_SLASH, "Cangpo Slash plays the leap slash motion")
	_check(await _wait_until(func() -> bool:
		return is_equal_approx(_mulan().get_damage_reduction(), MulanMoves.DAMAGE_REDUCTION) \
			and _mulan().defense_against(_player.global_position) == Hero.Defense.NONE, 60),
		"heavy Q slash grants 50% damage reduction")
	_player.health = _player.MAX_HEALTH
	_check(not _player.resolve_enemy_attack(_player.global_position + Vector3(0.0, 0.0, 1.0)), "heavy Q slash hit lands on Mulan")
	_check(_player.health == _player.MAX_HEALTH - _reduced_enemy_damage(), "heavy Q slash reduces enemy damage by 50%")
	_check(await _wait_health_at_most(before - short_q_damage, 90), "short heavy Q release slash deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 60), "short heavy Q slash returns to FREE")
	_check(_monster.health == before - short_q_damage, "short heavy Q release deals lunge and slash damage")
	_check(_player.global_position.distance_to(start_pos) > 0.5, "short heavy Q release keeps the rush displacement")

	await _fresh_monster(500)
	await _settle_at(2.0)
	before = _monster.health
	_player.press_slot(Hero.Slot.Q)
	for i in 10:
		await ctx._tree.physics_frame
	_check(_mulan().active_move() == null, "pressing heavy Q only charges")
	_check(_monster.health == before, "pressing heavy Q deals no damage")
	var charge_rig := _player.get_node_or_null("Rig/HeroRig") as MulanRig
	_check(charge_rig != null and charge_rig._active_pose == &"heavy_q_charge", "charging heavy Q kneels with the sword slanted rear-right")
	var charge_pos := _player.global_position
	Input.action_press(&"move_forward")
	for i in 20:
		await ctx._tree.physics_frame
	Input.action_release(&"move_forward")
	_check(_player.global_position.distance_to(charge_pos) < 0.05, "charging heavy Q roots the hero in place")
	var held_snapshot: Dictionary = _player.get_hero_snapshot()
	_check(_slot_state(held_snapshot, "Q") == "charging", "holding heavy Q exposes the charging slot state")
	var held_charge: Dictionary = held_snapshot.get("charge", {})
	_check(bool(held_charge.get("active", false)) and String(held_charge.get("label", "")) == "CANGPO ASSAULT CHARGE", "holding heavy Q shows Cangpo Assault charge")
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "releasing heavy Q starts Cangpo Advance rush")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into Cangpo Slash")
	_check(await _wait_health_at_most(before - short_q_damage, 90), "released heavy Q charge slash deals its derived damage")
	_check(await _wait_state(Player.State.FREE, 60), "released heavy Q slash returns to FREE")
	_check(_monster.health == before - short_q_damage, "released heavy Q charge deals lunge and slash damage")

	await _fresh_monster(500)
	await _settle_at(2.0)
	before = _monster.health
	_mulan().marks = 4
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_mulan().resolve = 100.0
	var marks_before := _mulan().marks
	var hits_before := _player.hits_taken
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "deflect-ready heavy Q release starts Cangpo Advance rush")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into Cangpo Slash before the deflect check")
	_deflected_count = 0
	_check(_player.resolve_enemy_attack(_player.global_position), "released heavy Q slash also deflects enemy attacks")
	_check(_deflected_count == 1, "released heavy Q slash deflect emits the deflected signal")
	_check(_player.hits_taken == hits_before, "released heavy Q slash deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "released heavy Q slash deflect shows the DEFLECT callout")
	_check(is_equal_approx(_mulan().get_resolve(), 100.0 + MulanMoves.RESOLVE_ON_DEFLECT), "released heavy Q slash deflect grants Swift Blade Will immediately")
	_check(_mulan()._queued_pursuit, "released heavy Q slash deflect queues the Cangpo Assault pursuit")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 60), "released heavy Q slash deflect triggers Cangpo Assault when the slash finishes")
	var expected_deflect_marks: int = min(MulanMoves.MAX_MARKS, marks_before + MulanMoves.MARKS_ON_DEFLECT)
	var deflect_swords := expected_deflect_marks
	_check(is_zero_approx(_mulan().get_petals()), "released heavy Q slash deflect grants and spends whole petals")
	var expected := before - rush_damage - deflected_assault - deflect_swords * pursuit_sword
	_check(await _wait_health_at_most(expected, 100), "released heavy Q slash deflect pursues for giant sword damage")
	_check(await _wait_state(Player.State.FREE, 60), "released heavy Q slash deflect pursuit returns to FREE")
	_check(_monster.health == expected, "released heavy Q slash deflect lands its bonus slash then the pursuit")

	await _fresh_monster(500)
	await _settle_at(2.0)
	before = _monster.health
	_mulan().marks = 2
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.TIGER
	_mulan().resolve = 100.0
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "low-petal heavy Q release starts Cangpo Advance rush")
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into low-petal Cangpo Slash")
	_deflected_count = 0
	hits_before = _player.hits_taken
	_check(_player.resolve_enemy_attack(_player.global_position), "low-petal released heavy Q slash deflects enemy attacks")
	_check(_deflected_count == 1, "low-petal heavy Q deflect emits the deflected signal")
	_check(_player.hits_taken == hits_before, "low-petal heavy Q deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "low-petal heavy Q slash deflect shows the DEFLECT callout")
	_check(is_equal_approx(_mulan().get_resolve(), 100.0 + MulanMoves.RESOLVE_ON_DEFLECT), "low-petal heavy Q deflect grants Swift Blade Will")
	_check(_mulan().get_petals() == MulanMoves.DEFLECT_PETALS_TIGER + 1, "low-petal heavy Q deflect grants two Cangpo petals")
	_check(_mulan()._queued_pursuit, "low-petal heavy Q deflect queues the Cangpo Assault pursuit")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 60), "low-petal heavy Q deflect triggers Cangpo Assault when the slash finishes")
	var low_swords := (2 + MulanMoves.MARKS_ON_DEFLECT)
	_check(is_zero_approx(_mulan().get_petals()), "low-petal heavy Q deflect spends whole petals on pursuit swords")
	var expected_low := before - rush_damage - deflected_assault - low_swords * pursuit_sword
	_check(await _wait_health_at_most(expected_low, 90), "low-petal Cangpo Assault lands its giant swords")
	_check(await _wait_state(Player.State.FREE, 60), "low-petal Cangpo Assault returns to FREE")
	_check(_monster.health == expected_low, "low-petal heavy Q deflect deals bonus slash then pursuit")
	await _fresh_monster(600)

func _test_mulan_heavy_q_slash_buffer() -> void:
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "heavy Q slash buffer tests start in heavy form")
	var short_q_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH) + _move_total_damage(MulanMoves.ID_HQ_SLASH)
	var rapid_one := _move_damage_at(MulanMoves.ID_HE_RAPID, 0)
	await _fresh_monster(600)
	await _settle_at(2.0)
	var before := _monster.health
	_mulan().resolve = 1000.0
	_mulan().marks = 0
	_mulan().profile_style_a = PauseMenu.ProfileStyleA.ARMY
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "heavy Q release starts the rush")
	# Buffer E during the rush (before the slash begins): ignored.
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into the slash")
	_check(await _wait_health_at_most(before - short_q_damage, 90), "the slash lands its hit")
	_check(await _wait_state(Player.State.FREE, 90), "a pre-slash buffered skill is ignored and the slash runs to completion")
	_check(_monster.health == before - short_q_damage, "the ignored pre-slash buffer deals no extra damage")

	await _fresh_monster(600)
	await _settle_at(2.0)
	before = _monster.health
	_mulan().resolve = 1000.0
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into the slash for the post-hit buffer")
	_check(await _wait_health_at_most(before - short_q_damage, 90), "the slash lands its hit before the buffer fires")
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 30), "the buffered E starts after the slash hit, skipping its recovery")
	_check(await _wait_health_at_most(before - short_q_damage - rapid_one, 90), "the buffered Rapid Bloom lands its first slash")
	_check(await _wait_state(Player.State.FREE, 400), "the buffered Rapid Bloom completes")

	# Deflect during the slash with a buffered skill: pursuit fires, then the skill.
	await _fresh_monster(600)
	await _settle_at(2.0)
	before = _monster.health
	_mulan().resolve = 1000.0
	_mulan().petals = 1
	_player.press_slot(Hero.Slot.Q)
	_player.release_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_SLASH, 40), "the rush finishes into the slash for the deflect buffer")
	_check(await _wait_health_at_most(before - short_q_damage, 90), "the slash lands its hit")
	_deflected_count = 0
	_check(_player.resolve_enemy_attack(_player.global_position), "the slash deflects during the buffered combo")
	_player.press_slot(Hero.Slot.E)
	_check(_mulan()._queued_pursuit, "the deflect queues the Cangpo Assault pursuit")
	await ctx._tree.physics_frame
	_check(_mulan()._followup_slot == Hero.Slot.E, "the buffered E is deferred behind the pursuit")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 60), "the deflect pursuit fires at the slash hit")
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 60), "the buffered E follows the pursuit")
	_check(await _wait_state(Player.State.FREE, 400), "the deflect pursuit and buffered E complete")

func _test_mulan_long_q_and_switch_persistence() -> void:
	await _fresh_monster(350)
	await _settle_at(2.0)
	_mulan().marks = 2
	var before := _monster.health
	var marks_before := _mulan().marks
	var expected_swords := _mulan().marks
	var rush_damage := _move_total_damage(MulanMoves.ID_HQ_RUSH)
	var assault_damage := _move_total_damage(MulanMoves.ID_HQ_PURSUIT)
	var pursuit_sword := _mulan().attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 240), "holding heavy Q for 3.3s triggers Cangpo Assault")
	_player.release_slot(Hero.Slot.Q)
	var expected := before - rush_damage - assault_damage - expected_swords * pursuit_sword
	_check(await _wait_health_at_most(expected, 120), "held-Q full charge lands only pursuit damage")
	_check(await _wait_state(Player.State.FREE, 60), "held-Q Cangpo combo returns to FREE")
	_check(_monster.health == expected, "held-Q full charge skips Cangpo Slash on release")
	_check(is_zero_approx(_mulan().get_petals()), "held-Q pursuit spends whole petals")
	var mulan := _player.get_hero() as MulanHero
	var resolve_before := mulan.get_resolve()
	var form_before := mulan.get_form()
	var petals_after := mulan.get_petals()
	_check(_player.switch_hero(&"swordsman"), "player can switch from Mulan to the swordsman")
	var sword_rig := _player.get_node_or_null("Rig/HeroRig")
	_check(_player.get_hero_id() == &"swordsman", "switching updates the active hero id")
	_check(sword_rig is StickmanRig and not (sword_rig is MulanRig), "swordsman uses the original stickman rig")
	_check(_player.get_state() == Player.State.FREE, "hero switching leaves the player FREE")
	_check(_player.switch_hero(&"mulan"), "player can switch back to Mulan")
	_check(_player.get_hero() == mulan, "switching back reuses the persistent Mulan kit")
	_check(is_equal_approx(mulan.get_resolve(), resolve_before), "switching preserves Mulan Resolve")
	_check(is_equal_approx(mulan.get_petals(), petals_after), "switching preserves Mulan petals")
	_check(mulan.get_form() == form_before, "switching preserves Mulan form")
	_check(_player.get_node_or_null("Rig/HeroRig") is MulanRig, "switching back rebuilds the Mulan rig")


func _move_damage_at(id: StringName, index: int) -> int:
	return _mulan().attack_damage(MulanMoves.get_def(id).damage_percent_at(index))


func _move_total_damage(id: StringName) -> int:
	var total := 0
	for percent in MulanMoves.get_def(id).damage_percents:
		total += _mulan().attack_damage(float(percent))
	return total


func _percents_match(actual: Array, expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for i in actual.size():
		if not is_equal_approx(float(actual[i]), float(expected[i])):
			return false
	return true


func _reduced_enemy_damage() -> int:
	return int(roundi(Player.ENEMY_HIT_DAMAGE * (1.0 - MulanMoves.DAMAGE_REDUCTION)))
