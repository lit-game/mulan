extends SceneTree
## Headless regression suite: `godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd`

var _passed := 0
var _failed := 0
var _player: Player
var _monster: TrainingMonster
var _hud: Hud
var _charge_log: Array = []
var _dodge_denied := 0
var _perfect_dodge_count := 0
var _hit_by_attack_count := 0
var _deflected_count := 0
var _countered_count := 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)


func _run() -> void:
	_test_input_map()
	_test_skills()
	await _test_gameplay()
	print("TESTS: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _action_has_key(action: StringName, key: int, left := false) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and e.physical_keycode == key:
			if not left or e.location == 1:
				return true
	return false


func _action_has_mouse(action: StringName, button: int) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventMouseButton and e.button_index == button:
			return true
	return false


func _test_input_map() -> void:
	_check(_action_has_key(&"jump", KEY_SPACE), "Space is bound to jump")
	_check(not _action_has_key(&"dodge", KEY_SPACE), "Space is no longer bound to dodge")
	_check(_action_has_key(&"dodge", KEY_CTRL, true), "LCTRL is bound to dodge")
	_check(_action_has_mouse(&"dodge", MOUSE_BUTTON_RIGHT), "RMB is bound to dodge")
	_check(_action_has_key(&"crouch", KEY_SHIFT, true), "LSHIFT is bound to crouch")
	_check(_action_has_key(&"skill_q", KEY_Q), "Q is bound to skill_q")
	_check(_action_has_key(&"skill_e", KEY_E), "E is bound to skill_e")
	_check(_action_has_key(&"skill_r", KEY_R), "R is bound to skill_r")
	_check(_action_has_key(&"skill_t", KEY_T), "T is bound to skill_t")
	_check(_action_has_key(&"hero_1", KEY_1), "1 is bound to hero_1")
	_check(_action_has_key(&"hero_2", KEY_2), "2 is bound to hero_2")


func _on_dodge_denied() -> void:
	_dodge_denied += 1


func _on_perfect_dodge() -> void:
	_perfect_dodge_count += 1


func _on_hit_by_attack() -> void:
	_hit_by_attack_count += 1


func _on_attack_deflected() -> void:
	_deflected_count += 1


func _on_attack_countered() -> void:
	_countered_count += 1


func _test_skills() -> void:
	_check(Skills.charge_level(0.0) == 0, "charge starts at level 0")
	_check(Skills.charge_level(0.69) == 0, "charge below first threshold stays 0")
	_check(Skills.charge_level(0.70) == 1, "first threshold gives level 1")
	_check(Skills.charge_level(1.30) == 2, "second threshold gives level 2")
	_check(Skills.charge_level(1.95) == 3, "third threshold gives level 3")
	_check(Skills.charge_level(99.0) == 3, "charge caps at level 3")
	_check(is_equal_approx(Skills.charge_progress(1.95), 1.0), "full charge progress is 1")

	_check(Skills.effective_level(0, 1) == 1, "tackle floor raises level")
	_check(Skills.effective_level(3, 1) == 3, "tackle floor never lowers level")

	var overhead := Skills.get_def(Skills.ID_OVERHEAD)
	var charged := Skills.get_def(Skills.ID_CHARGED)
	var strong := Skills.get_def(Skills.ID_STRONG)
	var true_slash := Skills.get_def(Skills.ID_TRUE)
	var tackle := Skills.get_def(Skills.ID_TACKLE)
	var roll := Skills.get_def(Skills.ID_ROLL)

	_check(overhead.chain_to == Skills.ID_STRONG, "overhead chains into strong charge")
	_check(charged.chain_to == Skills.ID_STRONG, "charged slash chains into strong charge")
	_check(strong.chain_to == Skills.ID_TRUE, "strong charge chains into true charge")
	_check(not true_slash.can_chain(), "true charged slash ends the combo")
	_check(tackle.kind == Skills.Kind.TACKLE and roll.kind == Skills.Kind.ROLL, "special skill kinds")

	_check(charged.damage_at(0) < charged.damage_at(1), "charged slash scales with level")
	_check(charged.damage_at(3) < true_slash.damage_at(3), "true charge is the heaviest hit")
	_check(charged.damage_at(9) == charged.damage_at(3), "damage clamps above max level")

	for d in Skills.all_defs():
		_check(d.duration > 0.0, "%s has positive duration" % d.id)
		_check(d.windup <= d.duration, "%s windup fits inside duration" % d.id)
		_check(d.lunge_time <= d.duration, "%s lunge fits inside duration" % d.id)
		if d.can_chain():
			_check(d.chain_from >= d.windup and d.chain_from < d.duration, "%s chain window is valid" % d.id)
		if d.roll_from >= 0.0:
			_check(d.roll_from >= d.windup and d.roll_from < d.duration, "%s roll cancel is valid" % d.id)

	_check(overhead.pose(0.0) == &"overhead_windup", "windup pose naming")
	_check(overhead.pose(overhead.windup) == &"overhead_strike", "strike pose naming")
	_check(roll.pose(0.0) == &"roll", "roll keeps a single pose")
	_check(roll.invulnerable_at(0.0) == true, "roll is invulnerable from its first frame")
	_check(roll.invulnerable_at(0.2) == true, "roll mid is invulnerable")
	_check(roll.invulnerable_at(roll.duration) == true, "roll is invulnerable through its full duration")
	_check(roll.invulnerable_at(roll.iframe_end + 0.01) == false, "roll is vulnerable again after it ends")
	_check(roll.stamina_cost > 0.0, "roll has a fixed stamina cost")

	_check(roll.duration <= 0.50, "Roll recovery is shortened")
	_check(roll.duration <= roll.lunge_time + 0.0001, "Roll has no dead tail after its lunge")
	_check(roll.iframe_end <= roll.duration + 0.0001, "Roll i-frames end with the Roll")
	_check(overhead.duration <= 0.46, "Overhead Slash recovery is shortened")
	_check(charged.duration <= 0.60, "Charged Slash recovery is shortened")
	_check(strong.duration <= 0.68, "Strong Charge recovery is shortened")
	_check(true_slash.duration <= 0.80, "True Charge recovery is shortened")
	_check(tackle.duration <= 0.32, "Tackle recovery is shortened")
	for attack in [overhead, charged, strong, true_slash]:
		_check(attack.roll_from - attack.windup <= 0.16, "%s can dodge-cancel shortly after the hit" % attack.id)
	for chaining in [overhead, charged, strong]:
		_check(chaining.chain_from - chaining.windup <= 0.14, "%s can chain shortly after the hit" % chaining.id)


func _test_gameplay() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	_player = main.get_node("Player") as Player
	_monster = main.get_node("TrainingMonster") as TrainingMonster
	_hud = main.get_node("Hud/Root") as Hud
	_player.hitstop_enabled = false
	_monster.attacks_enabled = false
	_player.attack_deflected.connect(_on_attack_deflected)
	_player.attack_countered.connect(_on_attack_countered)

	await _test_mulan_default_hero()
	await _test_mulan_light_basics_and_charge()
	await _test_mulan_light_skills()
	await _test_mulan_form_and_heavy_moves()
	await _test_mulan_heavy_e_sequence_control()
	await _test_mulan_guardian_and_pursuit()
	await _test_mulan_counter_and_heavy_deflect()
	await _test_mulan_long_q_and_switch_persistence()

	_check(_player.switch_hero(&"swordsman"), "legacy gameplay tests switch to the swordsman hero")
	_player.charge_changed.connect(func(active: bool, level: int, _progress: float, title: String) -> void:
		_charge_log.append([active, level, title])
	)
	_player.dodge_denied.connect(_on_dodge_denied)
	_player.perfect_dodge.connect(_on_perfect_dodge)
	_player.hit_by_attack.connect(_on_hit_by_attack)
	await physics_frame

	await _test_tap_overhead()
	await _test_full_charge()
	await _test_chain_combo()
	await _test_tackle_keeps_charge()
	await _test_dodge_stamina_and_direction()
	await _test_roll_cancel_and_distance()
	await _test_double_jump()
	await _test_crouch_toggle()
	await _test_perfect_dodge()
	await _test_monster_revive()

	main.queue_free()
	await process_frame


func _mulan() -> MulanHero:
	return _player.get_hero() as MulanHero


func _fresh_monster(min_health := 360) -> void:
	if _monster.is_alive() and _monster.health >= min_health:
		return
	if _monster.is_alive():
		_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 220), "monster revives for the next Mulan test")
	_check(_monster.health == _monster.max_health, "revived monster is at full health")


func _wait_move(id: StringName, max_frames := 120) -> bool:
	return await _wait_until(func() -> bool:
		var move := _player.active_skill()
		return move != null and move.get(&"id") == id, max_frames)


func _slot_state(snapshot: Dictionary, key: String) -> String:
	var slots: Variant = snapshot.get("slots", [])
	if slots is Array:
		for slot_variant in slots:
			if slot_variant is Dictionary:
				var slot: Dictionary = slot_variant
				if String(slot.get("key", "")) == key:
					return String(slot.get("state", ""))
	return ""


func _test_mulan_default_hero() -> void:
	_check(HeroRegistry.default_id() == &"mulan", "Mulan is the registry default hero")
	_check(_player.get_hero_id() == &"mulan", "player starts as Mulan")
	_check(_player.get_hero() is MulanHero, "default player hero uses the Mulan kit")
	var rig := _player.get_node_or_null("Rig/HeroRig")
	_check(rig is MulanRig, "default player rig is the Mulan rig")
	var snapshot := _player.get_hero_snapshot()
	_check(String(snapshot.get("id", "")) == "mulan", "Mulan HUD snapshot identifies the hero")
	_check((snapshot.get("bars", []) as Array).size() == 1, "Mulan snapshot includes the Resolve bar")
	_check((snapshot.get("pips", {}) as Dictionary).get("max", 0) == 4, "Mulan snapshot includes four petal pips")
	_check((snapshot.get("slots", []) as Array).size() == 4, "Mulan snapshot includes Q/E/R/T slots")
	_check(_mulan().get_form() == MulanMoves.Form.LIGHT, "Mulan starts in light form")
	_check(is_equal_approx(_mulan().get_resolve(), 0.0) and is_equal_approx(_mulan().get_petals(), 0.0), "Mulan starts with no resources")


func _test_mulan_light_basics_and_charge() -> void:
	await _fresh_monster(500)
	await _settle_at(2.0)
	var before := _monster.health
	var resolve_before := _mulan().get_resolve()
	var ids: Array[StringName] = [MulanMoves.ID_L1, MulanMoves.ID_L2, MulanMoves.ID_L3, MulanMoves.ID_L4, MulanMoves.ID_L5]
	var cumulative: Array[int] = [18, 36, 56, 78, 106]
	for i in 5:
		_player.press_attack()
		await physics_frame
		_player.release_attack()
		_check(await _wait_move(ids[i], 50), "light basic %d is %s" % [i + 1, ids[i]])
		if i == 0:
			var basic_snapshot := _player.get_hero_snapshot()
			_check(_slot_state(basic_snapshot, "Q") == "ready", "light basic leaves Q ready")
			_check(_slot_state(basic_snapshot, "R") == "ready", "light basic does not highlight R")
		_check(await _wait_health_at_most(before - cumulative[i], 80), "light basic %d deals its share of 106" % [i + 1])
	_check(await _wait_state(Player.State.FREE, 40), "five light basics return to FREE")
	_check(_monster.health == before - 106, "five light basics deal exactly 106")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before + 125.0), "five light basic hits grant 125 Resolve")

	await _settle_at(2.0)
	before = _monster.health
	resolve_before = _mulan().get_resolve()
	_player.press_attack()
	_check(await _wait_move(MulanMoves.ID_LCHARGED, 40), "holding LMB starts Whirlwind Petals in light form")
	_check(await _wait_health_at_most(before - 64, 90), "Whirlwind Petals lands four hits for 64")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 50), "charged light basic recovers to FREE")
	_check(_monster.health == before - 64, "charged light basic deals exactly 64")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before + 100.0), "four charged light hits grant 100 Resolve")


func _test_mulan_light_skills() -> void:
	await _fresh_monster(360)
	await _settle_at(2.0)
	var before := _monster.health
	var resolve_before := _mulan().get_resolve()
	_player.press_slot(Hero.Slot.Q)
	_check(_mulan().get_cooldown(Hero.Slot.Q) > 0.0, "light Q starts its cooldown")
	_check(await _wait_move(MulanMoves.ID_LQ1, 10), "light Q press starts Air Split")
	_check(await _wait_health_at_most(before - 60, 70), "Air Split lands three hits for 60")
	_check(await _wait_state(Player.State.FREE, 40), "Air Split returns to FREE")
	_check(_mulan().is_recast_ready(Hero.Slot.Q), "Air Split opens its Q recast window")
	_check(is_equal_approx(_mulan().get_resolve(), minf(MulanMoves.MAX_RESOLVE, resolve_before + 375.0)), "Air Split grants Resolve on each hit")
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_LQ2, 10), "recasting light Q starts Skywheel Slash")
	_check(await _wait_health_at_most(before - 60 - 96, 90), "Skywheel Slash lands four hits for 96")
	_check(await _wait_state(Player.State.FREE, 40), "Skywheel Slash returns to FREE")
	_check(not _mulan().is_recast_ready(Hero.Slot.Q), "Q recast window closes after Skywheel Slash")
	_check(_monster.health == before - 156, "light Q combo deals exactly 156")

	await _settle_at(2.0)
	before = _monster.health
	resolve_before = _mulan().get_resolve()
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LETHROW, 10), "light E starts Flower Dance throw")
	_check(_slot_state(_player.get_hero_snapshot(), "E") == "active", "light E highlights the slot while throwing")
	_check(await _wait_health_at_most(before - 20, 50), "thrown blade attaches and deals 20")
	_check(await _wait_state(Player.State.FREE, 40), "Flower Dance throw returns to FREE")
	_check(_mulan().is_recast_ready(Hero.Slot.E), "thrown blade enables the E recast")
	_check(_slot_state(_player.get_hero_snapshot(), "E") == "recast", "orbiting blade marks E as recast ready")
	_check(is_equal_approx(_mulan().get_resolve(), minf(MulanMoves.MAX_RESOLVE, resolve_before + 125.0)), "thrown blade attach grants Resolve")
	_check(await _wait_health_at_most(before - 32, 90), "attached blade starts its orbit damage ticks")
	_check(await _wait_state(Player.State.FREE, 20), "player is FREE while the blade orbits")
	var recast_from := _player.global_position
	var health_before_recast := _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_LERECAST, 10), "light E recast starts Gathered Bloom")
	_check(await _wait_health_at_most(health_before_recast - 58, 50), "Gathered Bloom slash deals 58")
	_check(_player.global_position.distance_to(recast_from) > 0.15, "E recast blinks the player toward the blade")
	_check(await _wait_state(Player.State.FREE, 50), "Gathered Bloom returns to FREE")
	_check(not _mulan().is_recast_ready(Hero.Slot.E), "E recast consumes the thrown blade")
	_check(_mulan().get_cooldown(Hero.Slot.E) > 0.0, "E recast places Flower Dance on cooldown")


func _test_mulan_form_and_heavy_moves() -> void:
	await _fresh_monster(500)
	await _settle_at(2.0)
	var before := _monster.health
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
	_check(light_weapon != null and not light_weapon.visible, "heavy form hides the dual light blades")
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge")
	_check(await _wait_health_at_most(before - 44, 60), "Blooming Edge deals 44")
	_check(await _wait_state(Player.State.FREE, 40), "Blooming Edge returns to FREE")
	_check(await _wait_health_at_most(before - 44, 10) and _monster.health == before - 44, "Blooming Edge deals exactly 44")

	await _settle_at(2.0)
	before = _monster.health
	var resolve_before := _mulan().get_resolve()
	var heavy_ids: Array[StringName] = [MulanMoves.ID_H1, MulanMoves.ID_H2, MulanMoves.ID_H3, MulanMoves.ID_H4]
	var heavy_cumulative: Array[int] = [30, 62, 96, 156]
	for i in 4:
		_player.press_attack()
		await physics_frame
		_player.release_attack()
		_check(await _wait_move(heavy_ids[i], 50), "heavy basic %d is %s" % [i + 1, heavy_ids[i]])
		_check(await _wait_health_at_most(before - heavy_cumulative[i], 90), "heavy basic %d deals its share of 156" % [i + 1])
	_check(await _wait_state(Player.State.FREE, 40), "four heavy basics return to FREE")
	_check(_monster.health == before - 156, "four heavy basics deal exactly 156")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before), "heavy basics do not grant Resolve")

	await _settle_at(4.1)
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.E), 0.0), "heavy E exposes no cooldown")
	before = _monster.health
	resolve_before = _mulan().get_resolve()
	var petals_before := _mulan().get_petals()
	var slashes := mini(4, int(floor((resolve_before + 0.0001) / MulanMoves.RESOLVE_PER_HEAVY_E_SLASH)))
	_check(slashes > 0, "heavy E has enough Resolve to slash")
	var previous_z := _player.global_position.z
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "heavy E starts Rapid Bloom")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before), "Rapid Bloom does not consume Resolve on cast")
	_check(_mulan().has_super_armor(), "Rapid Bloom grants super armor")
	_check(is_equal_approx(_mulan().get_damage_reduction(), 0.5), "Rapid Bloom grants 50% damage reduction")
	for i in slashes:
		_check(await _wait_health_at_most(before - (i + 1) * 28, 130), "Rapid Bloom slash %d lands one hit" % [i + 1])
		_check(is_equal_approx(_mulan().get_resolve(), resolve_before - float(i + 1) * MulanMoves.RESOLVE_PER_HEAVY_E_SLASH), "Rapid Bloom consumes 250 Resolve only when slash %d begins" % [i + 1])
		_check(is_equal_approx(_mulan().get_petals(), minf(MulanMoves.MAX_PETALS, petals_before + float(i + 1) * MulanMoves.PETALS_PER_HEAVY_E_SLASH)), "Rapid Bloom grants half a petal by slash %d" % [i + 1])
		var stepped := previous_z - _player.global_position.z
		_check(absf(stepped - MulanMoves.HEAVY_E_STEP_DISTANCE) <= 0.08, "Rapid Bloom slash %d takes one forward step" % [i + 1])
		previous_z = _player.global_position.z
	_check(await _wait_state(Player.State.FREE, 130), "Rapid Bloom returns to FREE")
	_check(_monster.health == before - slashes * 28, "Rapid Bloom deals one slash per 250 Resolve")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.E), 0.0), "Rapid Bloom does not start a cooldown")
	_check(is_equal_approx(_mulan().get_resolve(), resolve_before - float(slashes) * MulanMoves.RESOLVE_PER_HEAVY_E_SLASH), "Rapid Bloom consumes 250 Resolve per slash")
	_check(is_equal_approx(_mulan().get_petals(), minf(MulanMoves.MAX_PETALS, petals_before + float(slashes) * MulanMoves.PETALS_PER_HEAVY_E_SLASH)), "Rapid Bloom grants half a petal per slash")


func _test_mulan_heavy_e_sequence_control() -> void:
	var mulan := _mulan()

	await _fresh_monster(600)
	await _settle_at(2.0)
	mulan.resolve = 600.0
	mulan.petals = 0.0
	var before := _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts with partial Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 600.0), "Rapid Bloom does not spend Resolve before the first step")
	_check(await _wait_health_at_most(before - 28, 70), "Rapid Bloom first slash lands from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 350.0), "Rapid Bloom consumes 250 for the first slash")
	_check(is_equal_approx(mulan.get_petals(), 0.5), "Rapid Bloom earns half a petal on the first slash")
	_check(_monster.health == before - 28, "Rapid Bloom has dealt only one slash before the next cycle")
	_check(await _wait_health_at_most(before - 56, 130), "Rapid Bloom second slash lands from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 100.0), "Rapid Bloom consumes 250 for the second slash")
	_check(is_equal_approx(mulan.get_petals(), 1.0), "Rapid Bloom earns one petal across two slashes")
	_check(await _wait_state(Player.State.FREE, 130), "Rapid Bloom stops when less than 250 Resolve remains")
	_check(_monster.health == before - 56, "Rapid Bloom performs exactly two slashes from 600 Resolve")
	_check(is_equal_approx(mulan.get_resolve(), 100.0), "Rapid Bloom leaves sub-250 Resolve unspent")
	_check(is_equal_approx(mulan.get_petals(), 1.0), "Rapid Bloom leaves exactly one petal after stopping")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.petals = 2.0
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before buffered Cangpo Advance")
	_check(await _wait_health_at_most(before - 28, 70), "Rapid Bloom lands its first slash before Q is buffered")
	_player.press_slot(Hero.Slot.Q)
	var active := _player.active_skill()
	_check(active != null and active.get(&"id") == MulanMoves.ID_HE_RAPID, "buffered Q waits for the current slash to finish")
	await physics_frame
	active = _player.active_skill()
	_check(active != null and active.get(&"id") == MulanMoves.ID_HE_RAPID, "Rapid Bloom stays active right after Q is buffered")
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 120), "buffered Q starts Cangpo Advance after slash recovery")
	_check(_monster.health == before - 28, "buffered Q interrupts before a second Rapid Bloom slash")
	_check(is_equal_approx(mulan.get_resolve(), 750.0), "buffered Q interrupt spends only the completed slash")
	_check(is_equal_approx(mulan.get_petals(), 2.5), "buffered Q interrupt keeps the completed slash petal")
	_check(await _wait_state(Player.State.FREE, 90), "buffered Cangpo Advance recovers to FREE")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 1000.0
	mulan.petals = 1.0
	await _wait_until(func() -> bool: return _player.get_stamina() >= Skills.MAX_STAMINA - 0.01, 240)
	before = _monster.health
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before buffered dodge")
	_check(await _wait_health_at_most(before - 28, 70), "Rapid Bloom lands its first slash before dodge is buffered")
	_player.press_dodge()
	_check(_player.get_state() == Player.State.ATTACK, "buffered dodge does not cancel the active slash")
	_check(await _wait_state(Player.State.ROLL, 120), "buffered dodge starts Roll after the slash finishes")
	_check(is_equal_approx(mulan.get_resolve(), 750.0), "dodge interrupt spends only the completed slash")
	_check(is_equal_approx(mulan.get_petals(), 1.5), "dodge interrupt keeps the completed slash petal")
	_check(_monster.health == before - 28, "dodge interrupt lands only the completed slash")
	_check(await _wait_state(Player.State.FREE, 90), "Rapid Bloom dodge recovery returns to FREE")
	_check(_monster.health == before - 28, "no further Rapid Bloom slashes land after the dodge")

	await _fresh_monster(500)
	await _settle_at(2.0)
	mulan.resolve = 500.0
	mulan.petals = 0.0
	before = _monster.health
	Input.action_press(&"move_right")
	var turn_dir := _player.move_input()
	_check(turn_dir != Vector3.ZERO, "movement input provides a Rapid Bloom turn direction")
	var start_pos := _player.global_position
	_player.press_slot(Hero.Slot.E)
	_check(await _wait_move(MulanMoves.ID_HE_RAPID, 10), "Rapid Bloom starts before turning")
	_check(await _wait_health_at_most(before - 28, 70), "first Rapid Bloom slash lands before turning")
	var first_pos := _player.global_position
	var first_step := first_pos - start_pos
	first_step.y = 0.0
	_check(first_step.length() >= MulanMoves.HEAVY_E_STEP_DISTANCE - 0.08 and first_step.normalized().dot(Vector3.FORWARD) > 0.95, "first Rapid Bloom step follows the starting facing")
	var turned := await _wait_until(func() -> bool: return _player.get_facing().dot(turn_dir) > 0.995, 20)
	Input.action_release(&"move_right")
	_check(turned, "holding movement during the slash turns Mulan toward the input")
	_check(await _wait_health_at_most(before - 56, 130), "second Rapid Bloom slash lands after turning")
	var second_step := _player.global_position - first_pos
	second_step.y = 0.0
	_check(absf(second_step.length() - MulanMoves.HEAVY_E_STEP_DISTANCE) <= 0.08, "turned Rapid Bloom step keeps the same step distance")
	_check(second_step.normalized().dot(turn_dir) > 0.95, "second Rapid Bloom step follows the turn input")
	_check(await _wait_state(Player.State.FREE, 130), "turned Rapid Bloom sequence returns to FREE")
	_check(_monster.health == before - 56, "turned Rapid Bloom sequence deals two slashes")
	_check(is_equal_approx(mulan.get_resolve(), 0.0), "turned Rapid Bloom consumes both available slashes")


func _test_mulan_guardian_and_pursuit() -> void:
	await _fresh_monster(400)
	await _settle_at(2.0)
	var before := _monster.health
	var petals_before := _mulan().get_petals()
	_player.press_slot(Hero.Slot.T)
	_check(await _wait_move(MulanMoves.ID_T_GUARDIAN, 10), "T starts Guardian Blade")
	_check(_mulan().get_cooldown(Hero.Slot.T) > 0.0, "Guardian Blade starts its cooldown")
	_check(await _wait_health_at_most(before - 230, 110), "Guardian Blade lands five ultimate hits for 230")
	_check(await _wait_state(Player.State.FREE, 60), "Guardian Blade returns to FREE")
	_check(is_equal_approx(_mulan().get_resolve(), MulanMoves.MAX_RESOLVE), "Guardian Blade completion fills Resolve to 1000")
	_check(_mulan().free_pursuit_ready, "Guardian Blade completion prepares a free Cangpo Assault")
	_check(is_equal_approx(_mulan().get_petals(), petals_before), "Guardian Blade does not consume petals")

	before = _monster.health
	var expected_swords := 1 + int(floor(petals_before + 0.0001))
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 5), "free pursuit starts Cangpo Assault immediately")
	_check(not _mulan().free_pursuit_ready, "free pursuit is consumed")
	_check(is_equal_approx(_mulan().get_petals(), petals_before - float(expected_swords - 1)), "Cangpo Assault spends one whole petal per extra sword")
	_check(await _wait_health_at_most(before - expected_swords * 46, 100), "Cangpo Assault spawns one giant sword per petal plus one")
	_check(await _wait_state(Player.State.FREE, 60), "Cangpo Assault returns to FREE")
	_check(_monster.health == before - expected_swords * 46, "Cangpo Assault giant swords deal exact damage")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "free pursuit does not start Q cooldown")


func _test_mulan_counter_and_heavy_deflect() -> void:
	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 120)
	await _fresh_monster(350)
	await _settle_at(2.0)
	_player.press_slot(Hero.Slot.R)
	_check(_mulan().get_form() == MulanMoves.Form.LIGHT, "heavy R switches Mulan back to light form")
	_check(await _wait_move(MulanMoves.ID_HR_SWITCH, 10), "heavy R starts Blooming Return")
	_check(await _wait_state(Player.State.FREE, 50), "Blooming Return returns to FREE")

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
	_check(await _wait_health_at_most(before_counter - 72, 60), "Swift Twin Slash lands two hits for 72")
	_check(await _wait_state(Player.State.FREE, 50), "Swift Twin Slash returns to FREE")
	_check(_monster.health == before_counter - 72, "Swift Twin Slash deals exact damage")

	await _wait_until(func() -> bool: return _mulan().get_cooldown(Hero.Slot.R) <= 0.0, 120)
	await _settle_at(2.0)
	_player.press_slot(Hero.Slot.R)
	_check(_mulan().get_form() == MulanMoves.Form.HEAVY, "light R returns to heavy form for Cangpo Advance")
	_check(await _wait_move(MulanMoves.ID_LR_SWITCH, 10), "light R starts Blooming Edge again")
	_check(await _wait_state(Player.State.FREE, 50), "second Blooming Edge returns to FREE")

	await _settle_at(2.0)
	var before_deflect := _monster.health
	var petals_before_deflect := _mulan().get_petals()
	hits_before = _player.hits_taken
	_deflected_count = 0
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "heavy Q starts Cangpo Advance")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "Cangpo Advance has no cooldown")
	_check(_player.resolve_enemy_attack(_player.global_position), "Cangpo Advance deflects a hit during its rush")
	_check(_deflected_count == 1, "deflect emits the deflected signal")
	_check(_player.hits_taken == hits_before, "deflect negates the enemy hit")
	_check(_hud.get_callout() == "DEFLECT", "HUD labels the deflect callout")
	_check(is_equal_approx(_mulan().get_cooldown(Hero.Slot.Q), 0.0), "rush deflect leaves heavy Q without a cooldown")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 5), "successful rush deflect triggers Cangpo Assault immediately")
	var after_deflect_petals := minf(MulanMoves.MAX_PETALS, petals_before_deflect + MulanMoves.PETALS_ON_DEFLECT)
	var deflect_swords := 1 + int(floor(after_deflect_petals + 0.0001))
	_check(is_equal_approx(_mulan().get_petals(), after_deflect_petals - float(deflect_swords - 1)), "rush deflect gains two petals and spends them on pursuit swords")
	_check(await _wait_health_at_most(before_deflect - deflect_swords * 46, 100), "rush deflect pursuit lands its giant swords")
	_check(await _wait_state(Player.State.FREE, 60), "rush deflect pursuit returns to FREE")
	_check(_monster.health == before_deflect - deflect_swords * 46, "rush deflect pursuit deals exact damage")


func _test_mulan_long_q_and_switch_persistence() -> void:
	await _fresh_monster(350)
	await _settle_at(2.0)
	var before := _monster.health
	var petals_before := _mulan().get_petals()
	_player.press_slot(Hero.Slot.Q)
	_check(await _wait_move(MulanMoves.ID_HQ_RUSH, 5), "held heavy Q starts Cangpo Advance")
	_check(await _wait_move(MulanMoves.ID_HQ_PURSUIT, 240), "holding heavy Q for 3.3s triggers Cangpo Assault")
	_player.release_slot(Hero.Slot.Q)
	var expected_swords := 1 + int(floor(petals_before + 0.0001))
	_check(await _wait_health_at_most(before - 55 - expected_swords * 46, 120), "held-Q Cangpo combo lands slash and pursuit damage")
	_check(await _wait_state(Player.State.FREE, 60), "held-Q Cangpo combo returns to FREE")
	_check(is_equal_approx(_mulan().get_petals(), petals_before - float(expected_swords - 1)), "held-Q pursuit spends whole petals")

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


func _settle_at(z: float) -> void:
	_check(await _wait_state(Player.State.FREE, 300), "player returns to FREE before next test")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(0.0, 0.02, z)
	_player.set_facing(Vector3.FORWARD)
	await physics_frame
	await physics_frame


func _wait_until(condition: Callable, max_frames := 300) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return false


func _wait_state(state: Player.State, max_frames := 300) -> bool:
	return await _wait_until(func() -> bool: return _player.get_state() == state, max_frames)


func _wait_health_at_most(target: int, max_frames := 300) -> bool:
	return await _wait_until(func() -> bool: return _monster.health <= target, max_frames)


func _charge_reached(level: int, log_start := 0) -> bool:
	for i in range(_charge_log.size() - 1, log_start - 1, -1):
		var entry: Array = _charge_log[i]
		if entry[0]:
			return entry[1] >= level
		return false
	return false


func _test_tap_overhead() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_state(Player.State.ATTACK, 10), "tap starts an attack")
	_check(_player.active_skill().id == Skills.ID_OVERHEAD, "short press is Overhead Slash")
	_check(await _wait_health_at_most(before - 26), "Overhead Slash deals 26")
	_check(await _wait_state(Player.State.FREE, 20), "Overhead Slash recovers to FREE quickly")
	_check(_monster.health == before - 26, "no extra hits after Overhead Slash")


func _test_full_charge() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	var log_start := _charge_log.size()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(Skills.MAX_CHARGE_LEVEL), 240), "holding reaches level 3")
	var last: Array = _charge_log[_charge_log.size() - 1]
	_check(last[0] == true and last[2] == "Charged Slash", "charge signal reports Charged Slash")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 102), "level 3 Charged Slash deals 102")
	_check(await _wait_state(Player.State.FREE, 26), "Charged Slash recovers to FREE quickly")
	_check(_charge_log[_charge_log.size() - 1][0] == false, "charge signal clears after release")
	_check(_charge_log.size() > log_start, "charge signal was emitted")


func _test_chain_combo() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26), "combo starts with Overhead Slash")

	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26 - 72), "buffered tap chains into uncharged Strong Charge")
	_player.press_attack()
	await physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26 - 72 - 115), "second buffered tap chains into uncharged True Charge")
	_check(await _wait_state(Player.State.FREE, 30), "combo ends in FREE quickly")
	_check(_monster.health == before - 26 - 72 - 115, "combo damage totals exactly")


func _test_tackle_keeps_charge() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	var log_start := _charge_log.size()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(1), 180), "charge reaches level 1")
	_player.press_jump()
	_check(await _wait_until(func() -> bool:
		var skill := _player.active_skill()
		return skill != null and skill.id == Skills.ID_TACKLE, 20), "jump while charging starts Tackle")
	_check(await _wait_health_at_most(before - 18), "Tackle deals 18")
	_check(await _wait_state(Player.State.CHARGING, 18), "Tackle resumes charging quickly while attack is held")
	_check(await _wait_until(func() -> bool: return _charge_reached(2, log_start), 20), "Tackle boosts the held charge to level 2")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 18 - 74), "boosted release deals level 2 Charged Slash (74)")
	_check(await _wait_state(Player.State.FREE, 26), "boosted slash recovers to FREE quickly")
	_check(_monster.health == before - 92, "Tackle combo deals exactly 92")


func _test_roll_cancel_and_distance() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _charge_reached(1), 180), "charge reaches level 1 before roll cancel")
	_player.release_attack()
	_check(await _wait_health_at_most(before - 56), "level 1 Charged Slash deals 56")
	_check(await _wait_state(Player.State.ATTACK, 10), "still recovering after charged hit")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 20), "buffered dodge cancels recovery into Roll quickly")
	_check(_player.is_invulnerable(), "Roll is invulnerable from its first frame")
	for i in 20:
		await physics_frame
	_check(_player.get_state() == Player.State.ROLL and _player.is_invulnerable(), "Roll stays invulnerable mid-roll")
	_check(await _wait_state(Player.State.FREE, 90), "Roll recovers to FREE")
	_check(not _player.is_invulnerable(), "invulnerability ends when Roll ends")
	_check(_monster.health == before - 56, "roll cancel adds no damage")

	_player.global_position = Vector3(0.0, 0.02, 12.0)
	_player.velocity = Vector3.ZERO
	await physics_frame
	var start := _player.global_position
	_check(not _player.is_invulnerable(), "FREE is not invulnerable")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(await _wait_state(Player.State.FREE, 36), "free Roll recovers to FREE without a tail")
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	_check(absf(travelled - 3.3) < 0.25, "Roll travels its designed 3.3m (got %.2f)" % travelled)


func _test_dodge_stamina_and_direction() -> void:
	await _settle_at(12.0)
	var roll_cost := Skills.get_def(Skills.ID_ROLL).stamina_cost
	_check(is_equal_approx(_player.get_stamina(), Skills.MAX_STAMINA), "stamina is full before the first dodge")

	var facing_before := _player.get_facing()
	var start := _player.global_position
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(_player.is_invulnerable(), "dodge is invulnerable from its first frame")
	_check(is_equal_approx(_player.get_stamina(), Skills.MAX_STAMINA - roll_cost), "dodge spends the fixed stamina cost")
	_check(await _wait_state(Player.State.FREE, 120), "first dodge recovers to FREE")
	var moved := _player.global_position - start
	moved.y = 0.0
	_check(moved.length() > 0.5 and moved.normalized().dot(-facing_before) > 0.99, "dodge defaults to backward")
	_check(absf(moved.length() - 3.3) < 0.25, "backward dodge travels its designed 3.3m (got %.2f)" % moved.length())

	# Rapid consecutive dodges never reach the regen delay, so they drain the bar.
	for i in 3:
		_check(await _wait_state(Player.State.FREE, 120), "player is FREE before chained dodge")
		_player.press_dodge()
		_check(await _wait_state(Player.State.ROLL, 10), "chained dodge starts Roll")
		_check(await _wait_state(Player.State.FREE, 120), "chained dodge recovers to FREE")
	_check(_player.get_stamina() <= 0.01, "four dodges consume the full stamina bar")

	_dodge_denied = 0
	var pos_before_denied := _player.global_position
	_player.press_dodge()
	_check(_player.get_state() == Player.State.FREE, "dodge without stamina does not start Roll")
	_check(_dodge_denied == 1, "dodge_denied fires when stamina is insufficient")
	_check(_player.get_stamina() <= 0.01, "denied dodge spends no stamina")
	_check(_player.global_position.distance_to(pos_before_denied) < 0.001, "denied dodge does not move the player")

	_check(await _wait_until(func() -> bool: return _player.get_stamina() > 2.0, 120), "stamina regenerates after the delay")
	_check(await _wait_until(func() -> bool: return _player.get_stamina() >= Skills.MAX_STAMINA - 0.01, 360), "stamina regenerates back to full")

	Input.action_press(&"move_right")
	_check(await _wait_until(func() -> bool: return Vector2(_player.velocity.x, _player.velocity.z).length() > Player.MOVE_SPEED * 0.9, 60), "player reaches run speed while moving")
	var move_dir := _player.get_facing()
	var start_moving := _player.global_position
	var stamina_before := _player.get_stamina()
	_player.press_dodge()
	Input.action_release(&"move_right")
	_check(await _wait_state(Player.State.ROLL, 10), "dodge while moving starts Roll")
	_check(absf((stamina_before - _player.get_stamina()) - roll_cost) < 0.01, "moving dodge spends the same fixed cost")
	_check(await _wait_state(Player.State.FREE, 120), "moving dodge recovers to FREE")
	var moved_moving := _player.global_position - start_moving
	moved_moving.y = 0.0
	_check(moved_moving.length() > 0.5 and moved_moving.normalized().dot(move_dir) > 0.99, "dodge while moving follows the movement direction")

	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _player.get_state() == Player.State.CHARGING, 10), "attack starts a charge before dodge")
	stamina_before = _player.get_stamina()
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge during charge starts Roll")
	var skill := _player.active_skill()
	_check(skill != null and skill.id == Skills.ID_ROLL, "dodge during charge uses Roll, not Tackle")
	_check(absf((stamina_before - _player.get_stamina()) - roll_cost) < 0.01, "charge dodge spends the fixed dodge cost")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 120), "charge dodge recovers to FREE")


func _test_double_jump() -> void:
	await _settle_at(12.0)
	var ground_y := _player.global_position.y
	_player.press_jump()
	await physics_frame
	_check(_player.velocity.y > 0.0, "jump gives upward velocity")
	_check(_player.global_position.y > ground_y, "jump leaves the ground")
	for i in 8:
		await physics_frame
	_check(not _player.is_on_floor(), "player is airborne before the second jump")
	var vy_before := _player.velocity.y
	_player.press_jump()
	_check(_player.velocity.y > vy_before, "second jump adds upward velocity")
	var vy_after_second := _player.velocity.y
	_player.press_jump()
	_check(is_equal_approx(_player.velocity.y, vy_after_second), "third jump is ignored (max two jumps)")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands after the double jump")
	_player.press_jump()
	await physics_frame
	_check(_player.velocity.y > 0.0, "jump count resets after landing")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands again")


func _test_crouch_toggle() -> void:
	await _settle_at(12.0)
	_check(not _player.is_crouched(), "player starts standing")
	_player.toggle_crouch()
	_check(_player.is_crouched(), "crouch toggles on")
	await physics_frame
	var shape := (_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_check(is_equal_approx(shape.height, Player.CROUCH_HEIGHT), "crouch lowers the collision capsule")

	Input.action_press(&"move_right")
	for i in 30:
		await physics_frame
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check(speed > 0.5 and speed <= Player.MOVE_SPEED * Player.CROUCH_SPEED_SCALE + 0.05, "crouch move speed is reduced (got %.2f)" % speed)
	Input.action_release(&"move_right")
	for i in 20:
		await physics_frame

	_player.toggle_crouch()
	_check(not _player.is_crouched(), "crouch toggles off")
	await physics_frame
	_check(is_equal_approx(shape.height, Player.STAND_HEIGHT), "standing restores the collision capsule")

	_player.toggle_crouch()
	_player.press_attack()
	_check(await _wait_until(func() -> bool: return _player.get_state() == Player.State.CHARGING, 10), "attack starts charging from crouch")
	_check(not _player.is_crouched(), "starting an attack cancels crouch")
	_player.release_attack()
	_check(await _wait_state(Player.State.FREE, 180), "attack from crouch recovers to FREE")


func _test_perfect_dodge() -> void:
	await _settle_at(2.6)
	_perfect_dodge_count = 0
	_hit_by_attack_count = 0
	var dodges_before := _player.perfect_dodges
	var hits_before := _player.hits_taken

	# I-frames active when the burst lands negate the hit: Perfect Dodge.
	var center := _player.global_position
	center.y = 0.0
	_check(_monster.start_attack_at(center), "monster can start a telegraphed attack")
	_check(_monster.is_attacking(), "monster reports an active attack")
	for i in 48:
		await physics_frame
	_player.press_dodge()
	_check(await _wait_until(func() -> bool: return _perfect_dodge_count == 1, 60), "rolling through the enemy hit triggers Perfect Dodge")
	_check(_player.get_state() == Player.State.ROLL and _player.is_invulnerable(), "Perfect Dodge resolves during Roll i-frames")
	_check(_player.perfect_dodges == dodges_before + 1, "player tracks Perfect Dodge count")
	_check(_hit_by_attack_count == 0, "Perfect Dodge negates the hit")
	_check(_hud.get_callout() == "PERFECT DODGE", "HUD labels the successful dodge PERFECT DODGE")
	_check(await _wait_state(Player.State.FREE, 120), "Roll finishes after Perfect Dodge")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the dodged attack")

	# Rolling too early carries the player out of the zone: neither hit nor Perfect Dodge.
	await _settle_at(2.6)
	var early_start := _player.global_position
	center = early_start
	center.y = 0.0
	_monster.start_attack_at(center)
	_player.press_dodge()
	_check(await _wait_state(Player.State.FREE, 120), "early Roll recovers before the burst")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the early dodge")
	_check(_player.global_position.distance_to(early_start) > 3.0, "early Roll carries the player out of the burst zone")
	_check(_perfect_dodge_count == 1 and _hit_by_attack_count == 0, "escaping the zone is neither Perfect Dodge nor a hit")

	# Failing to dodge the burst hits and knocks the player back.
	await _settle_at(2.6)
	var hit_start := _player.global_position
	center = hit_start
	center.y = 0.0
	_monster.start_attack_at(center)
	_check(await _wait_until(func() -> bool: return _hit_by_attack_count == 1, 90), "taking the burst without i-frames triggers a hit")
	_check(_perfect_dodge_count == 1, "a hit is not a Perfect Dodge")
	_check(_player.hits_taken == hits_before + 1, "player tracks hits taken")
	_check(_hud.get_callout() == "HIT", "HUD reports a failed dodge as HIT")
	_check(await _wait_until(func() -> bool: return _player.global_position.distance_to(hit_start) > 0.3, 30), "hit knocks the player away")
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 120), "monster recovers after the hit")

	# A burst outside the player's position resolves untouched.
	await _settle_at(12.0)
	var pos_before := _player.global_position
	_monster.start_attack_at(Vector3(0.0, 0.0, 20.0))
	_check(await _wait_until(func() -> bool: return not _monster.is_attacking(), 180), "out-of-range attack finishes")
	_check(_perfect_dodge_count == 1 and _hit_by_attack_count == 1, "attacks outside the zone neither hit nor grant Perfect Dodge")
	_check(_player.global_position.distance_to(pos_before) < 0.2, "out-of-range attack leaves the player untouched")

	# Enabling attacks resumes the automatic telegraphed cycle when in range.
	await _settle_at(2.6)
	_monster.attacks_enabled = true
	_check(await _wait_until(func() -> bool: return _monster.is_attacking(), 170), "monster automatically attacks when enabled and the player is in range")
	_monster.attacks_enabled = false


func _test_monster_revive() -> void:
	await _settle_at(12.0)
	_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(not _monster.is_alive() and _monster.health == 0, "monster enters defeated state at zero health")
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 180), "monster revives after delay")
	_check(_monster.health == _monster.max_health, "revived monster has full health")
