class_name MulanHero
extends Hero
## Hua Mulan: dual-blade / heavy-sword form-switching hero.
##
## Resources: Swift Blade Will (0..1000) and Cangpo marks (0..8).
## All move numbers live in MulanMoves. Skills execute as short atomic actions
## that can be dodge-cancelled once their roll_from window opens.

const GOLD := Color(0.88, 0.62, 0.14)
const PETAL_RED := Color(0.80, 0.16, 0.12)
const PETAL_PINK := Color(0.98, 0.40, 0.58)
const STEEL := Color(0.78, 0.82, 0.86)
const ULTIMATE_GOLD := Color(0.94, 0.72, 0.20)
const HUD_INK := Color(0.11, 0.10, 0.09)
const HUD_PAPER := Color(0.96, 0.93, 0.86)

enum SwordPhase { NONE, FLYING, ATTACHED, LANDED }

var form: int = MulanMoves.Form.LIGHT
var resolve := 0.0
var marks := 0
var petals: float:
	get:
		return float(marks) / MulanMoves.MARKS_PER_PETAL
var perfect_counter_ready := false
var free_pursuit_ready := false
## Hero Profile styles (synced from the pause menu).
var profile_style_a := PauseMenu.ProfileStyleA.TIGER
var profile_style_b := PauseMenu.ProfileStyleB.SEA
var crit_rate := 0.05
var crit_effect := 1.5
var _attack_stacks := 0
var _attack_stack_left := 0.0

var _now := 0.0
var _action: MulanMoves.Def = null
var _action_time := 0.0
var _action_hit_index := 0
var _action_spawned := false
var _action_dir := Vector3.FORWARD

var _attack_held := false
var _pending_attack := false
var _pending_hold := 0.0
var _buffered_attack := false
var _chain_buffer_hold := 0.0
var _buffered_slot := -1

var _cooldowns: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _cooldown_totals: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _light_q_recast_left := 0.0
var _will_buff_stacks := 0
var _will_buff_left := 0.0
## Toggles the passive Will regeneration buff (off for deterministic tests).
var will_buff_enabled := true
var _resolve_granted := false
var _heavy_q_pressing := false
var _heavy_q_hold := 0.0
var _heavy_q_consumed := false
var _heavy_chain_index := 0
var _queued_pursuit := false
var _heavy_q_deflected := false
var _charged_pending := false
var _followup_slot := -1
var _followup_attack := false
var _heavy_e_step_cycle := -1
var _heavy_e_paid_cycle := -1
var _pending_impacts: Array[Dictionary] = []
var _pursuit_target: Node3D

var _sword_phase := SwordPhase.NONE
var _sword_target: Node3D
var _sword_anchor := Vector3.ZERO
var _sword_dir := Vector3.FORWARD
var _sword_travel_left := 0.0
var _sword_life := 0.0
var _sword_tick_left := 0.0
var _sword_angle := 0.0
var _sword_node: Node3D


func t_closeup_pose() -> StringName:
	return &"heavy_q_charge"


func on_equip(rig: Node3D) -> void:
	_rig = rig
	_reset_transient()
	if _rig != null and _rig.has_method(&"set_form"):
		_rig.set_form(_form_rig_name())


func on_unequip() -> void:
	_flush_impacts()
	_reset_transient()
	_clear_sword(true)
	_rig = null


func on_roll_buffered() -> void:
	_buffered_attack = false
	_buffered_slot = -1


## Jump cancels Rapid Bloom immediately so the player can jump out of it.
func on_jump_pressed() -> bool:
	if _is_heavy_e_active():
		_cancel_action_for_roll()
		player.set_state(Player.State.FREE)
	return false


func on_roll_started() -> void:
	_cancel_action_for_roll()


func on_roll_finished() -> void:
	pass


func on_player_died() -> void:
	_cancel_action_for_roll()
	_attack_held = false


func on_attack_pressed() -> void:
	_attack_held = true
	match player.get_state():
		Player.State.FREE:
			if perfect_counter_ready:
				perfect_counter_ready = false
				_start_action(MulanMoves.get_def(MulanMoves.ID_LCOUNTER if form == MulanMoves.Form.LIGHT else MulanMoves.ID_HCOUNTER))
			else:
				_pending_attack = true
				_pending_hold = 0.0
				_buffered_attack = false
				player.set_crouched(false)
				player.set_state(Player.State.CHARGING)
		Player.State.ATTACK:
			if _action == null:
				return
			if _action.chain_to != &"" and _action_time >= _action.windup:
				_buffered_attack = true
				_chain_buffer_hold = 0.0
			elif _action.id == MulanMoves.ID_LQ1:
				_buffered_slot = Slot.Q
			elif _action.id == MulanMoves.ID_LETHROW:
				_buffered_slot = Slot.E
			elif _action.id == MulanMoves.ID_HE_RAPID:
				_buffered_attack = true
			elif _action.id == MulanMoves.ID_HQ_SLASH:
				_buffered_attack = true


func on_attack_released() -> void:
	_attack_held = false
	if _pending_attack:
		_pending_attack = false
		_pending_hold = 0.0
		_start_basic_stage(0)


func on_slot_released(slot: int) -> void:
	if slot != Slot.Q:
		return
	var was_pressing := _heavy_q_pressing
	var was_consumed := _heavy_q_consumed
	_heavy_q_pressing = false
	_heavy_q_hold = 0.0
	_heavy_q_consumed = false
	if form != MulanMoves.Form.HEAVY or not was_pressing or was_consumed:
		return
	if _action != null:
		return
	if player.get_state() == Player.State.ROLL:
		return
	_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_RUSH))


func active_move() -> Object:
	return _action


func can_start_buffered_roll() -> bool:
	match player.get_state():
		Player.State.FREE, Player.State.CHARGING:
			return true
		Player.State.ATTACK:
			if _action == null:
				return false
			return _action.can_roll_from(_action_time) or _action.id == MulanMoves.ID_HE_RAPID
	return false


func can_buffer_roll() -> bool:
	match player.get_state():
		Player.State.FREE, Player.State.CHARGING:
			return true
		Player.State.ATTACK:
			if _action == null:
				return false
			if _action.id == MulanMoves.ID_HE_RAPID:
				return true
			return _action.roll_from >= 0.0
	return false


func is_action_invulnerable() -> bool:
	if super.is_action_invulnerable():
		return true
	if _action == null:
		return false
	return _action.invulnerable_at(_action_time) or _action.defense_at(_action_time) != Defense.NONE


## Holding the heavy Q charge roots the hero in place until release or full charge.
func is_rooted() -> bool:
	return _heavy_q_pressing and form == MulanMoves.Form.HEAVY and _action == null


func defense_against(_center: Vector3) -> int:
	if _action == null:
		return Defense.NONE
	return _action.defense_at(_action_time)


func on_perfect_dodge(_center: Vector3) -> void:
	perfect_counter_ready = true


func on_deflect(_center: Vector3) -> void:
	if _action == null:
		return
	_grant_deflect_reward()
	match _action.id:
		MulanMoves.ID_LR_SWITCH, MulanMoves.ID_HR_SWITCH:
			perfect_counter_ready = true
		MulanMoves.ID_HQ_RUSH, MulanMoves.ID_HQ_SLASH:
			_heavy_q_pressing = false
			_heavy_q_hold = 0.0
			_heavy_q_consumed = false
			_queued_pursuit = true
			_heavy_q_deflected = true


func on_counter(_center: Vector3) -> void:
	pass


func on_hit_by_enemy(_center: Vector3) -> void:
	pass


func get_damage_reduction() -> float:
	if _action == null:
		return 0.0
	return _action.reduction_at(_action_time)


func has_super_armor() -> bool:
	return _action != null and _action.super_armor


# --- Form / resource helpers ------------------------------------------------

func get_form() -> int:
	return form


func get_form_name() -> StringName:
	return &"heavy" if form == MulanMoves.Form.HEAVY else &"light"


func get_resolve() -> float:
	return resolve


func get_petals() -> float:
	return petals


func get_cooldown(slot: int) -> float:
	return _slot_cooldown(slot)


func _slot_cooldown(slot: int) -> float:
	if form == MulanMoves.Form.HEAVY and (slot == Slot.Q or slot == Slot.E):
		return 0.0
	return _cooldowns[slot]


func _set_cooldown(slot: int, total: float) -> void:
	_cooldowns[slot] = total
	_cooldown_totals[slot] = total


func _cooldown_total(slot: int) -> float:
	if _cooldowns[slot] > 0.0 and _cooldown_totals[slot] > 0.0:
		return _cooldown_totals[slot]
	match slot:
		Slot.Q:
			return MulanMoves.LIGHT_Q_COOLDOWN if form == MulanMoves.Form.LIGHT else 0.0
		Slot.E:
			return MulanMoves.LIGHT_E_COOLDOWN if form == MulanMoves.Form.LIGHT else 0.0
		Slot.R:
			return MulanMoves.HEAVY_R_COOLDOWN if form == MulanMoves.Form.HEAVY else MulanMoves.LIGHT_R_COOLDOWN
		Slot.T:
			return MulanMoves.T_COOLDOWN
	return 0.0


func is_recast_ready(slot: int) -> bool:
	match slot:
		Slot.Q:
			return form == MulanMoves.Form.LIGHT and _light_q_recast_left > 0.0
		Slot.E:
			return form == MulanMoves.Form.LIGHT and _has_sword()
	return false


func _add_resolve(amount: float) -> void:
	resolve = clampf(resolve + amount, 0.0, MulanMoves.MAX_RESOLVE)


func _grants_will_buff(id: StringName) -> bool:
	return id == MulanMoves.ID_LQ1 or id == MulanMoves.ID_LQ2 or id == MulanMoves.ID_LETHROW or id == MulanMoves.ID_LERECAST


## A landed light Q/E skill phase adds a Will regeneration stack and refreshes its duration.
func _grant_will_buff() -> void:
	if not will_buff_enabled:
		return
	if _will_buff_left > 0.0:
		return
	_will_buff_stacks = mini(_will_buff_stacks + 1, MulanMoves.WILL_BUFF_MAX_STACKS)
	_will_buff_left = MulanMoves.WILL_BUFF_DURATION


func _add_marks(amount: int) -> void:
	marks = clampi(marks + amount, 0, MulanMoves.MAX_MARKS)


## 忘我酣战: each consumed Cangpo stack grants +5% attack for 10s, max 6 stacks.
func _grant_attack_stacks(stacks: int) -> void:
	if profile_style_b != PauseMenu.ProfileStyleB.FOCUS:
		return
	_attack_stacks = mini(_attack_stacks + stacks, MulanMoves.ATTACK_STACK_MAX)
	_attack_stack_left = MulanMoves.ATTACK_STACK_DURATION


## Syncs the hero profile and crit settings from the pause menu.
func configure_profile(style_a: int, style_b: int, rate: float, effect: float) -> void:
	profile_style_a = style_a
	profile_style_b = style_b
	crit_rate = rate
	crit_effect = effect


func _attack_multiplier() -> float:
	if profile_style_b != PauseMenu.ProfileStyleB.FOCUS:
		return 1.0
	return 1.0 + 0.05 * float(_attack_stacks)


## Rolls the crit system; returns the damage multiplier when the hit crits.
func _roll_crit(base: int) -> int:
	if randf() >= crit_rate:
		return base
	return int(round(float(base) * crit_effect))


func _tick_attack_stacks(delta: float) -> void:
	if _attack_stack_left > 0.0:
		_attack_stack_left = maxf(0.0, _attack_stack_left - delta)
		if _attack_stack_left <= 0.0:
			_attack_stacks = 0


func _grant_deflect_reward() -> void:
	_add_resolve(MulanMoves.RESOLVE_ON_DEFLECT)
	# 不怯虎威: each deflect grants two petals (4 stacks of Cangpo).
	if profile_style_a == PauseMenu.ProfileStyleA.TIGER:
		_add_marks(MulanMoves.MARKS_ON_DEFLECT)


func _spend_marks_for_pursuit() -> int:
	var spent := marks
	marks = 0
	_grant_attack_stacks(spent)
	return spent


# --- Frame tick -------------------------------------------------------------

func tick(delta: float) -> void:
	_now += delta
	_tick_attack_stacks(delta)
	for i in _cooldowns.size():
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)
	if _light_q_recast_left > 0.0:
		_light_q_recast_left = maxf(0.0, _light_q_recast_left - delta)
	if will_buff_enabled and _will_buff_left > 0.0:
		_will_buff_left = maxf(0.0, _will_buff_left - delta)
		_add_resolve(MulanMoves.WILL_BUFF_RATE * float(_will_buff_stacks) * delta)
		if _will_buff_left <= 0.0:
			_will_buff_stacks = 0

	_tick_sword(delta)
	_tick_impacts()

	# Heavy Cangpo hold charge continues while Q is held, even after the
	# advance finishes. Holding never starts the slash on its own: releasing
	# before full charge starts it, while reaching full charge triggers pursuit.
	if _heavy_q_pressing and form == MulanMoves.Form.HEAVY:
		_heavy_q_hold += delta
		if not _heavy_q_consumed and _heavy_q_hold >= MulanMoves.HEAVY_OBSERVE_Q_FULL:
			_heavy_q_consumed = true
			_heavy_q_pressing = false
			_heavy_q_hold = 0.0
			_queued_pursuit = true
			if _action == null and player.get_state() == Player.State.FREE:
				_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_RUSH))
				return

	if player.get_state() == Player.State.ROLL:
		return

	if _pending_attack:
		_pending_hold += delta
		if _pending_hold >= MulanMoves.CHARGE_HOLD:
			_pending_attack = false
			_pending_hold = 0.0
			_start_charged_basic()

	if _queued_pursuit and _action == null:
		_queued_pursuit = false
		_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_RUSH))
		return

	if _action != null:
		_tick_action(delta)


func _tick_heavy_e_sequence(def: MulanMoves.Def, delta: float) -> bool:
	var cycle_count := maxi(1, def.hit_times.size())
	var cycle := clampi(int(floor((_action_time + 0.0001) / MulanMoves.HEAVY_E_CYCLE_TIME)), 0, cycle_count - 1)
	var local := _action_time - float(cycle) * MulanMoves.HEAVY_E_CYCLE_TIME

	if cycle != _heavy_e_step_cycle:
		if _try_start_heavy_e_buffered_action():
			return true
		_heavy_e_step_cycle = cycle
		if resolve + 0.0001 < MulanMoves.RESOLVE_PER_HEAVY_E_SLASH:
			player.set_horizontal_velocity(Vector3.ZERO)
			_finish_action()
			return true
		_action_dir = player.get_facing()

	var input := player.move_input()
	if local >= MulanMoves.HEAVY_E_SLASH_END and input != Vector3.ZERO:
		player.turn_toward(input, MulanMoves.HEAVY_E_TURN_SPEED * delta)

	if local < MulanMoves.HEAVY_E_STEP_TIME:
		player.set_horizontal_velocity(_action_dir * MulanMoves.HEAVY_E_STEP_SPEED)
	else:
		player.set_horizontal_velocity(Vector3.ZERO)

	if local >= MulanMoves.HEAVY_E_STEP_TIME and _heavy_e_paid_cycle < cycle:
		if resolve + 0.0001 < MulanMoves.RESOLVE_PER_HEAVY_E_SLASH:
			_finish_action()
			return true
		_add_resolve(-MulanMoves.RESOLVE_PER_HEAVY_E_SLASH)
		_add_marks(1)
		_heavy_e_paid_cycle = cycle

	if local >= MulanMoves.HEAVY_E_SLASH_END:
		if _try_start_heavy_e_buffered_action():
			return true
	return false


func _tick_action(delta: float) -> void:
	var def := _action
	_action_time += delta

	if def.spawn_at >= 0.0 and not _action_spawned and _action_time >= def.spawn_at:
		_action_spawned = true
		_throw_light_sword()

	if def.hover_from >= 0.0 and _action_time >= def.hover_from and _action_time <= def.hover_to:
		player.velocity.y = maxf(player.velocity.y, def.hover_min_vy)

	if def.id == MulanMoves.ID_HE_RAPID:
		if _tick_heavy_e_sequence(def, delta):
			return
	elif def.lunge_distance > 0.0 and def.lunge_time > 0.0:
		player.set_horizontal_velocity(player.lunge_velocity(def.lunge_distance, def.lunge_time, _action_time, _action_dir))

	while _action_hit_index < def.hit_times.size() and _action_time >= float(def.hit_times[_action_hit_index]):
		_perform_action_hit(def, _action_hit_index)
		_action_hit_index += 1

	if def.id == MulanMoves.ID_HQ_RUSH and _action_time >= def.duration:
		_finish_heavy_q_rush()
		return

	if def.id == MulanMoves.ID_HQ_SLASH and (_queued_pursuit or (_action_hit_index > 0 and (_buffered_slot != -1 or _buffered_attack))):
		_finish_action()
		return

	if _buffered_attack and def.chain_to != &"":
		if _attack_held:
			_chain_buffer_hold += delta
		if _action_time >= def.chain_from:
			var use_charged := _attack_held and _chain_buffer_hold >= MulanMoves.CHARGE_HOLD
			_buffered_attack = false
			if use_charged:
				_start_charged_basic()
			else:
				var next_def := MulanMoves.get_def(def.chain_to)
				if MulanMoves.is_heavy_basic(next_def.id):
					_heavy_chain_index = MulanMoves.basic_chain(MulanMoves.Form.HEAVY).find(next_def.id)
				_start_action(next_def)
			return

	if _action_time >= def.duration:
		_finish_action()


# --- Action lifecycle -------------------------------------------------------

func _start_action(def: MulanMoves.Def) -> void:
	_action = def
	_action_time = 0.0
	_action_hit_index = 0
	_action_spawned = false
	_resolve_granted = false
	_action_dir = player.get_facing()
	_pending_attack = false
	_pending_hold = 0.0
	_buffered_attack = false
	_chain_buffer_hold = 0.0
	if def.id == MulanMoves.ID_HE_RAPID:
		_buffered_slot = -1
		_heavy_e_step_cycle = -1
		_heavy_e_paid_cycle = -1
	player.set_crouched(false)
	if def.lunge_distance <= 0.0:
		player.set_horizontal_velocity(Vector3.ZERO)
	player.velocity.y = 0.0
	if def.vertical_impulse > 0.0:
		player.velocity.y = def.vertical_impulse
	player.set_state(Player.State.ATTACK)


func _start_basic_stage(index: int) -> void:
	var chain := MulanMoves.basic_chain(form)
	if chain.is_empty():
		player.set_state(Player.State.FREE)
		return
	_heavy_chain_index = index if form == MulanMoves.Form.HEAVY else 0
	_start_action(MulanMoves.get_def(chain[clampi(index, 0, chain.size() - 1)]))


func _start_charged_basic() -> void:
	if perfect_counter_ready:
		perfect_counter_ready = false
		_start_action(MulanMoves.get_def(MulanMoves.ID_LCOUNTER if form == MulanMoves.Form.LIGHT else MulanMoves.ID_HCOUNTER))
		return
	if form == MulanMoves.Form.LIGHT:
		_charged_pending = true
		_start_action(MulanMoves.get_def(MulanMoves.ID_L1))
		return
	_start_action(MulanMoves.get_def(MulanMoves.ID_HCHARGED))


func _finish_action() -> void:
	var finished := _action
	_action = null
	_action_time = 0.0
	_action_hit_index = 0
	_action_spawned = false

	match finished.id:
		MulanMoves.ID_L1:
			if _charged_pending:
				_charged_pending = false
				_start_action(MulanMoves.get_def(MulanMoves.ID_LCHARGED))
				return
		MulanMoves.ID_HCHARGED:
			if _attack_held:
				_start_action(MulanMoves.get_def(MulanMoves.ID_HCHARGED_FOLLOW))
				return
		MulanMoves.ID_LQ1:
			if _buffered_slot == Slot.Q:
				_buffered_slot = -1
				_start_action(MulanMoves.get_def(MulanMoves.ID_LQ2))
				return
			_light_q_recast_left = MulanMoves.LIGHT_Q_RECAST_WINDOW
		MulanMoves.ID_LQ2:
			_light_q_recast_left = 0.0
		MulanMoves.ID_LETHROW:
			if _buffered_slot == Slot.E and _has_sword():
				_buffered_slot = -1
				_start_e_recast()
				return
		MulanMoves.ID_T_GUARDIAN:
			finish_t_release()
			_set_cooldown(Slot.T, MulanMoves.T_COOLDOWN)
			_add_resolve(MulanMoves.RESOLVE_ON_LIGHT_T)
			free_pursuit_ready = true
		MulanMoves.ID_HQ_SLASH:
			pass
		MulanMoves.ID_HQ_PURSUIT:
			if _followup_slot != -1:
				var slot := _followup_slot
				_followup_slot = -1
				if _start_buffered_slot(slot):
					return
			if _followup_attack:
				_followup_attack = false
				_start_basic_stage(0)
				return

	if _queued_pursuit:
		_followup_slot = _buffered_slot
		_followup_attack = _buffered_attack
		_buffered_slot = -1
		_buffered_attack = false
		_resolve_heavy_q_followup()
		return

	if _buffered_slot != -1:
		var slot := _buffered_slot
		_buffered_slot = -1
		if _start_buffered_slot(slot):
			return

	if _buffered_attack:
		_buffered_attack = false
		_start_basic_stage(0)
		return

	player.set_state(Player.State.FREE)


## Starts a buffered skill slot; returns false when nothing fired.
func _start_buffered_slot(slot: int) -> bool:
	if form == MulanMoves.Form.LIGHT:
		match slot:
			Slot.Q:
				_start_action(MulanMoves.get_def(MulanMoves.ID_LQ2))
				return true
			Slot.E:
				if _has_sword():
					_start_e_recast()
					return true
		return false
	match slot:
		Slot.Q:
			_start_heavy_q_cast()
			return true
		Slot.E:
			return _start_rapid_bloom()
		Slot.R:
			return _start_form_switch()
		Slot.T:
			if _cooldowns[Slot.T] <= 0.0 and not is_t_release_active():
				_cancel_action_for_roll()
				player.set_state(Player.State.FREE)
				start_t_release()
				return true
	return false


func _cancel_action_for_roll() -> void:
	_action = null
	_action_time = 0.0
	_action_hit_index = 0
	_action_spawned = false
	_pending_attack = false
	_pending_hold = 0.0
	_buffered_attack = false
	_chain_buffer_hold = 0.0
	_buffered_slot = -1
	_light_q_recast_left = 0.0
	_charged_pending = false
	_heavy_e_step_cycle = -1
	_heavy_e_paid_cycle = -1
	_heavy_q_pressing = false
	_heavy_q_hold = 0.0
	_heavy_q_consumed = false
	_queued_pursuit = false
	_heavy_q_deflected = false
	_followup_slot = -1
	_followup_attack = false
	finish_t_release()


func _reset_transient() -> void:
	_cancel_action_for_roll()
	_attack_held = false


# --- Heavy E: Rapid Bloom sequence helpers ----------------------------------

func _is_heavy_e_active() -> bool:
	return _action != null and _action.id == MulanMoves.ID_HE_RAPID and player.get_state() == Player.State.ATTACK


func _try_start_heavy_e_buffered_action() -> bool:
	if _buffered_slot != -1:
		var slot := _buffered_slot
		_buffered_slot = -1
		match slot:
			Slot.Q:
				_start_heavy_q_cast()
				return true
			Slot.R:
				if _start_form_switch():
					return true
			Slot.T:
				if _cooldowns[Slot.T] <= 0.0 and not is_t_release_active():
					_cancel_action_for_roll()
					player.set_state(Player.State.FREE)
					start_t_release()
					return true
	if _buffered_attack:
		_buffered_attack = false
		_start_basic_stage(0)
		return true
	return false


func _start_heavy_q_cast() -> void:
	_heavy_q_pressing = false
	_heavy_q_hold = 0.0
	_heavy_q_consumed = false
	_queued_pursuit = false
	_heavy_q_deflected = false
	if free_pursuit_ready:
		free_pursuit_ready = false
		_start_pursuit()
	else:
		_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_RUSH))


func _start_rapid_bloom() -> bool:
	if resolve + 0.0001 < MulanMoves.RESOLVE_PER_HEAVY_E_SLASH:
		return false
	var def := MulanMoves.get_def(MulanMoves.ID_HE_RAPID).copy()
	var times: Array = []
	for i in MulanMoves.HEAVY_E_MAX_SLASHES:
		times.append(MulanMoves.HEAVY_E_FIRST_HIT + float(i) * MulanMoves.HEAVY_E_CYCLE_TIME)
	def.hit_times = times
	def.windup = def.first_hit_time()
	def.duration = float(times.size()) * MulanMoves.HEAVY_E_CYCLE_TIME
	def.roll_from = MulanMoves.HEAVY_E_SLASH_END
	def.reduction_to = def.duration
	_start_action(def)
	return true


# --- Input: Q / E / R / T ---------------------------------------------------

func _press_q() -> void:
	if form == MulanMoves.Form.LIGHT:
		match player.get_state():
			Player.State.FREE:
				if _light_q_recast_left > 0.0:
					_light_q_recast_left = 0.0
					_start_action(MulanMoves.get_def(MulanMoves.ID_LQ2))
				elif _cooldowns[Slot.Q] <= 0.0:
					_set_cooldown(Slot.Q, MulanMoves.LIGHT_Q_COOLDOWN)
					_light_q_recast_left = 0.0
					_start_action(MulanMoves.get_def(MulanMoves.ID_LQ1))
			Player.State.ATTACK:
				if _action != null and _action.id == MulanMoves.ID_LQ1:
					_buffered_slot = Slot.Q
	else:
		if _is_heavy_e_active():
			_buffered_slot = Slot.Q
			var charging := not free_pursuit_ready
			_try_start_heavy_e_buffered_action()
			if charging:
				_heavy_q_pressing = true
				_heavy_q_hold = 0.0
				_heavy_q_consumed = false
			return
		_heavy_q_pressing = false
		_heavy_q_hold = 0.0
		_heavy_q_consumed = false
		if player.get_state() != Player.State.FREE:
			return
		if free_pursuit_ready:
			free_pursuit_ready = false
			_heavy_q_pressing = false
			_heavy_q_hold = 0.0
			_heavy_q_consumed = false
			_start_pursuit()
			return
		_heavy_q_pressing = true


func _press_e() -> void:
	if form == MulanMoves.Form.LIGHT:
		match player.get_state():
			Player.State.FREE:
				if _has_sword():
					_start_e_recast()
				elif _cooldowns[Slot.E] <= 0.0:
					_start_action(MulanMoves.get_def(MulanMoves.ID_LETHROW))
			Player.State.ATTACK:
				if _action != null and _action.id == MulanMoves.ID_LETHROW:
					_buffered_slot = Slot.E
	else:
		if _action != null and _action.id == MulanMoves.ID_HQ_SLASH:
			_buffered_slot = Slot.E
			return
		if player.get_state() != Player.State.FREE:
			return
		if _heavy_q_pressing:
			return
		_start_rapid_bloom()


func _press_r() -> void:
	if _is_heavy_e_active():
		if _cooldowns[Slot.R] <= 0.0:
			_buffered_slot = Slot.R
		return
	if _action != null and _action.id == MulanMoves.ID_HQ_SLASH:
		_buffered_slot = Slot.R
		return
	if player.get_state() != Player.State.FREE:
		return
	_start_form_switch()


func _start_form_switch() -> bool:
	if _cooldowns[Slot.R] > 0.0:
		return false
	var airborne := not player.is_on_floor()
	if form == MulanMoves.Form.LIGHT:
		form = MulanMoves.Form.HEAVY
		_on_form_changed()
		_set_cooldown(Slot.R, MulanMoves.LIGHT_R_COOLDOWN)
		_start_action(MulanMoves.get_def(MulanMoves.ID_AIR_R if airborne else MulanMoves.ID_LR_SWITCH))
	else:
		form = MulanMoves.Form.LIGHT
		_on_form_changed()
		_set_cooldown(Slot.R, MulanMoves.HEAVY_R_COOLDOWN)
		_start_action(MulanMoves.get_def(MulanMoves.ID_AIR_R if airborne else MulanMoves.ID_HR_SWITCH))
	return true


func press_t() -> void:
	if _is_heavy_e_active():
		if _cooldowns[Slot.T] <= 0.0:
			_buffered_slot = Slot.T
		return
	if _action != null and _action.id == MulanMoves.ID_HQ_SLASH:
		if _cooldowns[Slot.T] <= 0.0 and not is_t_release_active():
			_buffered_slot = Slot.T
		return
	if _cooldowns[Slot.T] > 0.0 or is_t_release_active():
		return
	super.press_t()


func _on_t_release_started() -> void:
	if form != MulanMoves.Form.HEAVY:
		form = MulanMoves.Form.HEAVY
		_on_form_changed()


func _start_t_release_action() -> bool:
	_start_action(MulanMoves.get_def(MulanMoves.ID_T_GUARDIAN))
	return true


func _on_form_changed() -> void:
	if _rig != null and _rig.has_method(&"set_form"):
		_rig.set_form(_form_rig_name())
	if form == MulanMoves.Form.HEAVY:
		_light_q_recast_left = 0.0
		_buffered_slot = -1
		if _has_sword():
			_clear_sword(true)
	else:
		_heavy_q_pressing = false
		_heavy_q_hold = 0.0
		_heavy_q_consumed = false
		_queued_pursuit = false
		_heavy_q_deflected = false


# --- Hit resolution / FX ----------------------------------------------------

func _perform_action_hit(def: MulanMoves.Def, index: int) -> void:
	var color := _damage_color(def.damage_type)
	var emphasis := _emphasis(def.damage_type)
	var percent := def.damage_percent_at(index)
	if def.id == MulanMoves.ID_HQ_PURSUIT:
		var target := _pursuit_target
		_pursuit_target = null
		if _heavy_q_deflected:
			percent += MulanMoves.HEAVY_Q_DEFLECT_DAMAGE_PERCENT
			_heavy_q_deflected = false
		if percent > 0.0 and target != null and is_instance_valid(target):
			var hit_pos: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
			_apply_direct_damage(target, attack_damage(percent), def.damage_type, hit_pos, -1.0)
			player.hit_feedback(def.shake, def.hit_stop)
		return
	if percent > 0.0 and def.hit_range > 0.0:
		CombatFx.slash_arc(
			player.get_parent(), player.global_position, _action_dir,
			def.hit_range * 0.86, def.hit_arc, color, emphasis
		)

	if percent <= 0.0:
		return

	var landed := false
	var targets := player.collect_hits(def.hit_range, def.hit_arc)
	var is_heavy_e := def.id == MulanMoves.ID_HE_RAPID
	# 瀚海鏖兵: Cangpo Slash with at least two Cangpo petals deals amplified damage.
	var slash_mult := 1.0
	if def.id == MulanMoves.ID_HQ_SLASH and profile_style_b == PauseMenu.ProfileStyleB.SEA and petals >= MulanMoves.SEA_SLASH_PETAL_THRESHOLD:
		slash_mult = MulanMoves.SEA_SLASH_DAMAGE_MULT
	var base_damage := attack_damage(percent)
	for target in targets:
		var hit_pos: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
		var damage := _roll_crit(base_damage)
		if is_heavy_e and profile_style_a == PauseMenu.ProfileStyleA.ARMY and damage > base_damage:
			# 军锋临阵: a Heavy E crit grants one extra Cangpo mark.
			_add_marks(MulanMoves.MARKS_PER_HEAVY_E_SLASH)
		target.take_damage(int(round(float(damage) * slash_mult * _attack_multiplier())), hit_pos, emphasis)
		if def.knockback > 0.0 and target.has_method(&"apply_knockback"):
			var away: Vector3 = target.global_position - player.global_position
			away.y = 0.0
			if away.length_squared() < 0.0001:
				away = _action_dir
			target.apply_knockback(away.normalized(), def.knockback)
		CombatFx.hit_ring(player.get_parent(), hit_pos, color, emphasis)
		landed = true

	if landed:
		if def.resolve_gain > 0:
			var grant := float(def.resolve_gain) * float(targets.size())
			if def.resolve_once:
				if _resolve_granted:
					grant = 0.0
				else:
					grant = float(def.resolve_gain)
					_resolve_granted = true
			_add_resolve(grant)
		if _grants_will_buff(def.id):
			_grant_will_buff()
		player.hit_feedback(def.shake, def.hit_stop)


func _apply_direct_damage(target: Node3D, amount: int, damage_type: int, hit_pos: Vector3, resolve_gain: float = -1.0) -> void:
	if target == null or not is_instance_valid(target) or not target.has_method(&"take_damage"):
		return
	if target.has_method(&"is_alive") and not target.is_alive():
		return
	var emphasis := _emphasis(damage_type)
	var color := _damage_color(damage_type)
	target.take_damage(amount, hit_pos, emphasis)
	CombatFx.hit_ring(player.get_parent(), hit_pos, color, emphasis)
	if resolve_gain >= 0.0:
		_add_resolve(resolve_gain)


func _damage_color(damage_type: int) -> Color:
	match damage_type:
		MulanMoves.DamageType.FLOW:
			return GOLD
		MulanMoves.DamageType.ULTIMATE:
			return ULTIMATE_GOLD
	return STEEL


func _emphasis(damage_type: int) -> int:
	match damage_type:
		MulanMoves.DamageType.FLOW:
			return 1
		MulanMoves.DamageType.ULTIMATE:
			return 3
	return 0


# --- Light E: thrown sword, orbit ticks and blink recast --------------------

func _has_sword() -> bool:
	return _sword_phase != SwordPhase.NONE


func _throw_light_sword() -> void:
	_clear_sword(false)
	_sword_phase = SwordPhase.FLYING
	_sword_dir = player.get_facing()
	_sword_anchor = player.global_position + _sword_dir * MulanMoves.LE_THROW_OFFSET
	_sword_travel_left = maxf(0.0, MulanMoves.LE_RANGE - MulanMoves.LE_THROW_OFFSET)
	_sword_life = MulanMoves.LE_LIFETIME
	_sword_tick_left = MulanMoves.LE_TICK
	_sword_angle = 0.0
	_sword_node = MulanFx.create_thrown_blade(player.get_parent())
	_update_sword_node()


func _tick_sword(delta: float) -> void:
	if not _has_sword():
		return
	_sword_angle += delta * 9.0

	match _sword_phase:
		SwordPhase.FLYING:
			var step := minf(MulanMoves.LE_THROW_SPEED * delta, _sword_travel_left)
			_sword_anchor += _sword_dir * step
			_sword_travel_left -= step
			var hit_target := _find_sword_target()
			if hit_target != null:
				_attach_sword(hit_target)
			elif _sword_travel_left <= 0.0001:
				_sword_phase = SwordPhase.LANDED
				_sword_life = MulanMoves.LE_LIFETIME
		SwordPhase.ATTACHED:
			_sword_life -= delta
			if is_instance_valid(_sword_target):
				var target_pos := _sword_target.global_position
				_sword_anchor = Vector3(
					target_pos.x + cos(_sword_angle * 1.6) * MulanMoves.LE_ORBIT_RADIUS,
					target_pos.y,
					target_pos.z + sin(_sword_angle * 1.6) * MulanMoves.LE_ORBIT_RADIUS
				)
			_sword_tick_left -= delta
			while _sword_tick_left <= 0.0 and _sword_life > 0.0:
				_sword_tick_left += MulanMoves.LE_TICK
				_sword_tick_damage()
		SwordPhase.LANDED:
			_sword_life -= delta

	_update_sword_node()
	if _sword_life <= 0.0:
		_clear_sword(true)


func _update_sword_node() -> void:
	if _sword_node == null or not is_instance_valid(_sword_node):
		return
	var hover := MulanMoves.LE_THROW_HEIGHT
	if _sword_phase == SwordPhase.ATTACHED:
		hover = MulanMoves.LE_ORBIT_HEIGHT + sin(_sword_angle * 3.2) * MulanMoves.LE_ORBIT_BOB
	_sword_node.global_position = _sword_anchor + Vector3(0.0, hover, 0.0)
	_sword_node.rotation = Vector3(0.0, _sword_angle * 2.2, 0.0)


func _find_sword_target() -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for target in player.get_tree().get_nodes_in_group(&"damageable"):
		if not (target is Node3D) or not target.has_method(&"take_damage"):
			continue
		if target.has_method(&"is_alive") and not target.is_alive():
			continue
		var radius := 0.6
		var prop: Variant = target.get(&"hit_radius")
		if prop != null:
			radius = float(prop)
		var dx: float = target.global_position.x - _sword_anchor.x
		var dz: float = target.global_position.z - _sword_anchor.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist <= radius + MulanMoves.LE_HIT_RADIUS and dist < best_dist:
			best = target
			best_dist = dist
	return best


func _attach_sword(target: Node3D) -> void:
	_sword_phase = SwordPhase.ATTACHED
	_sword_target = target
	_sword_life = MulanMoves.LE_LIFETIME
	_sword_tick_left = MulanMoves.LE_TICK
	_sword_anchor = target.global_position + Vector3(MulanMoves.LE_ORBIT_RADIUS, 0.0, 0.0)
	var throw_percent := MulanMoves.get_def(MulanMoves.ID_LETHROW).damage_percent_at(0)
	_apply_direct_damage(target, attack_damage(throw_percent), MulanMoves.DamageType.FLOW, target.global_position + Vector3(0.0, 1.1, 0.0), MulanMoves.RESOLVE_ON_LIGHT_E_THROW)


func _sword_tick_damage() -> void:
	if _sword_phase != SwordPhase.ATTACHED or not is_instance_valid(_sword_target):
		return
	_apply_direct_damage(
		_sword_target, attack_damage(MulanMoves.LE_TICK_PERCENT), MulanMoves.DamageType.FLOW,
		_sword_target.global_position + Vector3(0.0, 1.1, 0.0), -1.0
	)


func _start_e_recast() -> void:
	if not _has_sword():
		return
	var to_target := _sword_anchor - player.global_position
	var dist := to_target.length()
	var dir := to_target / dist if dist > 0.001 else player.get_facing()
	player.global_position += _resolve_blink_motion(dir * minf(dist, MulanMoves.LE_BLINK_MAX))
	player.velocity.y = 0.0
	var face_to := _sword_anchor
	if _sword_phase == SwordPhase.ATTACHED and is_instance_valid(_sword_target):
		face_to = _sword_target.global_position
	face_to -= player.global_position
	face_to.y = 0.0
	if face_to.length_squared() > 0.001:
		player.set_facing(face_to.normalized())
	_clear_sword(false)
	_set_cooldown(Slot.E, MulanMoves.LIGHT_E_COOLDOWN)
	_start_action(MulanMoves.get_def(MulanMoves.ID_LERECAST))


func _resolve_blink_motion(motion: Vector3) -> Vector3:
	if motion.length_squared() <= 0.0001:
		return Vector3.ZERO
	var probe := player.global_transform.translated(Vector3(0.0, MulanMoves.LE_BLINK_PROBE_HEIGHT, 0.0))
	if not player.test_move(probe, motion):
		return motion
	var lo := 0.0
	var hi := 1.0
	for i in 6:
		var mid := (lo + hi) * 0.5
		if player.test_move(probe, motion * mid):
			hi = mid
		else:
			lo = mid
	return motion * lo


func _clear_sword(start_cooldown: bool) -> void:
	var had_sword := _has_sword()
	if _sword_node != null and is_instance_valid(_sword_node):
		_sword_node.queue_free()
	_sword_node = null
	_sword_phase = SwordPhase.NONE
	_sword_target = null
	_sword_anchor = Vector3.ZERO
	_sword_dir = Vector3.FORWARD
	_sword_life = 0.0
	_sword_tick_left = 0.0
	_sword_travel_left = 0.0
	_sword_angle = 0.0
	if start_cooldown and had_sword and _cooldowns[Slot.E] <= 0.0:
		_set_cooldown(Slot.E, MulanMoves.LIGHT_E_COOLDOWN)


# --- Heavy Q: Cangpo assault -------------------------------------------------

func _find_locked_enemy() -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for target in player.get_tree().get_nodes_in_group(&"damageable"):
		if not (target is Node3D) or not target.has_method(&"take_damage"):
			continue
		if target.has_method(&"is_alive") and not target.is_alive():
			continue
		var flat: Vector3 = target.global_position - player.global_position
		flat.y = 0.0
		var dist := flat.length()
		if dist < best_dist and dist <= MulanMoves.HEAVY_Q_LOCK_RANGE:
			best = target
			best_dist = dist
	return best


## Ends the Cangpo Advance and resolves its follow-up in one step.
func _finish_heavy_q_rush() -> void:
	_action = null
	_action_time = 0.0
	_action_hit_index = 0
	_action_spawned = false
	_resolve_heavy_q_followup()


## Resolves what follows a Cangpo Advance: a held charge keeps charging, a
## released/charged Q lands the leap slash, and a full charge (or queued
## pursuit) escalates it to the giant-sword Cangpo Assault.
func _resolve_heavy_q_followup() -> void:
	if _heavy_q_pressing and not _heavy_q_consumed:
		player.set_state(Player.State.FREE)
		return
	if _queued_pursuit or _heavy_q_consumed:
		_queued_pursuit = false
		_start_pursuit()
		return
	_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_SLASH))


func _start_pursuit() -> void:
	var sword_count := _spend_marks_for_pursuit()
	var sword_damage := attack_damage(MulanMoves.HEAVY_Q_PURSUIT_SWORD_PERCENT)
	var target := _find_locked_enemy()
	_pursuit_target = target
	var center := player.global_position + player.get_facing() * MulanMoves.HEAVY_Q_PURSUIT_AHEAD_OFFSET
	if target != null:
		center = target.global_position
	for i in sword_count:
		var delay := MulanMoves.HEAVY_Q_PURSUIT_FIRST_DELAY + MulanMoves.HEAVY_Q_PURSUIT_DELAY_STEP * float(i)
		var offset := Vector3.ZERO
		if i > 0:
			var angle := TAU * float(i) / float(maxi(1, sword_count - 1))
			offset = Vector3(cos(angle), 0.0, sin(angle)) * MulanMoves.HEAVY_Q_PURSUIT_SCATTER_RADIUS
		var impact_pos := Vector3(center.x, center.y, center.z) + offset
		_pending_impacts.append({
			"time": _now + delay + MulanMoves.HEAVY_Q_PURSUIT_IMPACT_DELAY,
			"pos": impact_pos,
			"target": target,
			"damage": sword_damage,
		})
		MulanFx.giant_sword(player.get_parent(), impact_pos, delay)
	_start_action(MulanMoves.get_def(MulanMoves.ID_HQ_PURSUIT))


func _tick_impacts() -> void:
	if _pending_impacts.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for impact in _pending_impacts:
		if _now >= float(impact["time"]):
			var target = impact["target"]
			if target != null and is_instance_valid(target):
				var pos: Vector3 = (target as Node3D).global_position + Vector3(0.0, 1.1, 0.0) + (impact["pos"] as Vector3 - (target as Node3D).global_position) * MulanMoves.HEAVY_Q_PURSUIT_HIT_BLEND
				_apply_direct_damage(target, int(impact["damage"]), MulanMoves.DamageType.ULTIMATE, pos, -1.0)
			player.hit_feedback(0.22, 0.02)
		else:
			remaining.append(impact)
	_pending_impacts = remaining


func _flush_impacts() -> void:
	if _pending_impacts.is_empty():
		return
	var pending := _pending_impacts.duplicate()
	_pending_impacts.clear()
	for impact in pending:
		var target = impact["target"]
		if target != null and is_instance_valid(target):
			var pos: Vector3 = (target as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
			_apply_direct_damage(target, int(impact["damage"]), MulanMoves.DamageType.ULTIMATE, pos, -1.0)


# --- Presentation -----------------------------------------------------------

func update_rig() -> void:
	if _rig == null:
		return
	_rig.set_roll_angle(0.0)
	_rig.set_windmill_spin(false)
	var state := player.get_state()
	if state == Player.State.ROLL:
		_apply_rig_form(form)
		_rig.set_charge(-1, 0.0)
		_rig.set_pose(&"roll")
		var roll := Skills.get_def(Skills.ID_ROLL)
		var u := clampf(player.get_state_time() / roll.lunge_time, 0.0, 1.0)
		_rig.set_roll_angle(-TAU * smoothstep(0.0, 1.0, u))
		return
	if state == Player.State.DEAD:
		_apply_rig_form(form)
		_rig.set_charge(-1, 0.0)
		_rig.set_roll_angle(0.0)
		_rig.set_pose(&"crouch_idle")
		return
	if state == Player.State.CHARGING and _pending_attack:
		_apply_rig_form(form)
		_rig.set_pose(&"idle_heavy" if form == MulanMoves.Form.HEAVY else &"idle_light")
		_rig.set_charge(0, clampf(_pending_hold / MulanMoves.CHARGE_HOLD, 0.0, 1.0))
		return
	if _action != null:
		_rig.set_charge(-1, 0.0)
		if _action.id == MulanMoves.ID_T_GUARDIAN:
			_apply_rig_form(MulanMoves.Form.HEAVY)
		else:
			_apply_rig_form(form)
		if _action.id == MulanMoves.ID_LQ2:
			var progress := clampf(_action_time / maxf(_action.duration, 0.001), 0.0, 1.0)
			_rig.set_heavy_slash_spin(false)
			_rig.set_windmill_spin(true, TAU * MulanMoves.LIGHT_Q2_WINDMILL_DIRECTION * MulanMoves.LIGHT_Q2_WINDMILL_TURNS * progress)
			_rig.set_pose(&"light_q_windmill")
		elif _action.id == MulanMoves.ID_HE_RAPID:
			var slash_cycle := mini(_action.hit_times.size() - 1, int(floor((_action_time + 0.0001) / MulanMoves.HEAVY_E_CYCLE_TIME)))
			var local := _action_time - float(slash_cycle) * MulanMoves.HEAVY_E_CYCLE_TIME
			_rig.set_heavy_slash_spin(slash_cycle > 0)
			if slash_cycle == _action.hit_times.size() - 1:
				_rig.set_motion(MulanRig.MOTION_LEAP_SLASH, local, MulanMoves.HEAVY_E_CYCLE_TIME, MulanMoves.HEAVY_E_FIRST_HIT)
			else:
				_rig.set_pose(&"heavy_rapid_b" if slash_cycle % 2 == 1 else &"heavy_rapid")
		elif MulanRig.MOTION_CLIPS.has(_action.anim):
			var heavy_basic := MulanMoves.is_heavy_basic(_action.id)
			_rig.set_heavy_slash_spin(heavy_basic and _heavy_chain_index > 0)
			var impact_time := float(_action.hit_times[0]) if not _action.hit_times.is_empty() else -1.0
			_rig.set_motion(_action.anim, _action_time, _action.duration, impact_time)
		else:
			var heavy_basic := MulanMoves.is_heavy_basic(_action.id)
			_rig.set_heavy_slash_spin(heavy_basic and _heavy_chain_index > 0)
			_rig.set_pose(_action.anim)
		return
	_rig.set_heavy_slash_spin(false)
	_apply_rig_form(form)
	if _heavy_q_pressing:
		_rig.set_charge(2, clampf(_heavy_q_hold / MulanMoves.HEAVY_OBSERVE_Q_FULL, 0.0, 1.0))
	else:
		_rig.set_charge(-1, 0.0)
	if _heavy_q_pressing and form == MulanMoves.Form.HEAVY:
		_rig.set_pose(&"heavy_q_charge")
		return
	if not player.is_on_floor():
		_rig.set_pose(&"jump_rise" if player.velocity.y > 0.0 else &"jump_fall")
		return
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > Player.RUN_ANIM_THRESHOLD
	if player.is_crouched():
		_rig.set_pose(&"crouch_run" if moving else &"crouch_idle")
	else:
		if form == MulanMoves.Form.HEAVY:
			_rig.set_pose(&"run_heavy" if moving else &"idle_heavy")
		else:
			_rig.set_pose(&"run_light" if moving else &"idle_light")


func _form_rig_name() -> StringName:
	return &"heavy" if form == MulanMoves.Form.HEAVY else &"light"


func _apply_rig_form(target_form: int) -> void:
	if _rig != null and _rig.has_method(&"set_form"):
		_rig.set_form(&"heavy" if target_form == MulanMoves.Form.HEAVY else &"light")


func hints() -> Array:
	return [
		"WASD move  Mouse orbit  Space jump x2  LSHIFT crouch",
		"LCTRL / RMB dodge (25)  |  Perfect dodge -> boosted LMB",
		"LMB attack / hold charge  |  R switch form (deflect)",
		"Q Air Split / Cangpo  |  E Flower Dance / Rapid Bloom",
		"T Guardian Blade  |  1 Mulan  2 Swordsman",
	]


func snapshot() -> Dictionary:
	var status_parts: Array[String] = []
	if perfect_counter_ready:
		status_parts.append("COUNTER READY")
	if free_pursuit_ready:
		status_parts.append("CANGPO ASSAULT READY")
	if _light_q_recast_left > 0.0:
		status_parts.append("AIR SPLIT RECAST")
	if _has_sword():
		status_parts.append("BLADE RECALL READY")
	var status := "  |  ".join(status_parts)
	var charge := {}
	if _pending_attack:
		charge = {
			"active": true,
			"label": "CHARGED STRIKE" if form == MulanMoves.Form.LIGHT else "CHARGING BULL",
			"progress": clampf(_pending_hold / MulanMoves.CHARGE_HOLD, 0.0, 1.0),
			"color": GOLD,
			"ticks": [],
		}
	elif _heavy_q_pressing:
		charge = {
			"active": true,
			"label": "CANGPO ASSAULT CHARGE",
			"progress": clampf(_heavy_q_hold / MulanMoves.HEAVY_OBSERVE_Q_FULL, 0.0, 1.0),
			"color": ULTIMATE_GOLD,
			"ticks": [],
		}
	return {
		"id": hero_id(),
		"name": display_name(),
		"accent": accent_color(),
		"form_id": "heavy" if form == MulanMoves.Form.HEAVY else "light",
		"form": "LIGHT FORM  /  DUAL BLADES" if form == MulanMoves.Form.LIGHT else "HEAVY FORM  /  GREAT SWORD",
		"status": status,
		"bars": [{
			"label": "SWIFT BLADE WILL",
			"value": resolve,
			"max": MulanMoves.MAX_RESOLVE,
			"color": GOLD,
			"text": "%d / %d" % [int(round(resolve)), int(MulanMoves.MAX_RESOLVE)],
		}],
		"pips": {
			"label": "CANGPO PETALS",
			"filled": petals,
			"max": MulanMoves.MAX_PETALS,
			"marks": marks,
			"color": PETAL_RED,
		},
		"slots": _slot_snapshots(),
		"charge": charge,
		"hints": hints(),
	}


func draw_resource_hud(hud: Control, width: float, height: float) -> bool:
	var ring_radius := clampf(minf(width, height) * 0.024, 14.0, 22.0)
	var arc_radius := clampf(minf(width, height) * 0.075, 34.0, 58.0)
	var y := height * 0.46
	var ring_center := Vector2(width * 0.64, y)
	var arc_center := Vector2(ring_center.x + ring_radius + arc_radius * 0.15 + 4.0, y)
	_draw_resolve_ring_hud(hud, ring_center, ring_radius)
	_draw_petal_arc_hud(hud, arc_center, arc_radius)
	return true


func _draw_resolve_ring_hud(hud: Control, center: Vector2, radius: float) -> void:
	var ratio := clampf(resolve / MulanMoves.MAX_RESOLVE, 0.0, 1.0)
	var thickness := maxf(4.0, radius * 0.24)
	var start := -PI * 0.5
	var track := Color(0.06, 0.10, 0.16, 0.58)
	hud.draw_circle(center, radius + thickness * 0.45, Color(0.03, 0.06, 0.10, 0.26))
	hud.draw_arc(center, radius, 0.0, TAU, 56, Color(0.03, 0.05, 0.09, 0.72), thickness + 4.0, true)
	hud.draw_arc(center, radius, 0.0, TAU, 56, track, thickness, true)
	hud.draw_arc(center, radius - thickness * 0.72, 0.0, TAU, 48, Color(HUD_PAPER, 0.20), 1.2, true)
	for i in 4:
		var tick := start + TAU * float(i) * 0.25
		var dir := Vector2(cos(tick), sin(tick))
		hud.draw_line(center + dir * (radius - thickness * 0.45), center + dir * (radius + thickness * 0.45), Color(HUD_PAPER, 0.34), 1.2, true)
	if ratio > 0.0:
		var end := start + TAU * ratio
		var segments := maxi(4, int(ceil(56.0 * ratio)))
		hud.draw_arc(center, radius, start, end, segments, PETAL_PINK, thickness, true)
		hud.draw_arc(center, radius + thickness * 0.38, start, end, segments, Color(1.0, 0.86, 0.92, 0.72), 1.6, true)
		var marker := center + Vector2(cos(end), sin(end)) * radius
		hud.draw_circle(marker, thickness * 0.34, Color(1.0, 0.92, 0.96, 0.96))
	else:
		hud.draw_circle(center, thickness * 0.22, Color(HUD_PAPER, 0.42))


func _draw_petal_arc_hud(hud: Control, center: Vector2, radius: float) -> void:
	var maximum := MulanMoves.MAX_PETALS
	var thickness := maxf(4.0, radius * 0.09)
	var span := 2.10
	var start := -span * 0.5
	var end := span * 0.5
	var filled_ratio := clampf(petals / float(maximum), 0.0, 1.0)

	hud.draw_arc(center, radius, start, end, 48, Color(0.03, 0.05, 0.09, 0.72), thickness + 4.0, true)
	hud.draw_arc(center, radius, start, end, 48, Color(0.08, 0.10, 0.15, 0.66), thickness, true)
	hud.draw_arc(center, radius - thickness * 0.78, start, end, 48, Color(HUD_PAPER, 0.18), 1.2, true)
	if filled_ratio > 0.0:
		var lit_end := start + span * filled_ratio
		hud.draw_arc(center, radius, start, lit_end, 32, Color(PETAL_PINK.r, PETAL_PINK.g, PETAL_PINK.b, 0.78), thickness * 0.70, true)

	var petal_radius := radius - thickness * 1.35
	var petal_len := clampf(radius * 0.46, 18.0, 30.0)
	var petal_width := petal_len * 0.54
	for i in maximum:
		var t := (float(i) + 0.5) / float(maximum)
		var angle := start + span * t
		var pos := center + Vector2(cos(angle), sin(angle)) * petal_radius
		var rotation := angle + PI * 0.5
		var amount := clampf(float(marks) / float(MulanMoves.MARKS_PER_PETAL) - float(i), 0.0, 1.0)
		_draw_petal_hud(hud, pos, rotation, petal_len, petal_width, amount)


func _draw_petal_hud(hud: Control, center: Vector2, rotation: float, length: float, width: float, amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	var points := _petal_polygon(center, rotation, length, width)
	hud.draw_colored_polygon(points, Color(0.05, 0.07, 0.11, 0.58))
	if amount <= 0.0:
		var inactive_outline := points.duplicate()
		inactive_outline.append(points[0])
		hud.draw_polyline(inactive_outline, Color(HUD_PAPER, 0.24), 1.3, true)
		return
	if amount >= 0.999:
		hud.draw_circle(center, length * 0.42, Color(PETAL_PINK.r, PETAL_PINK.g, PETAL_PINK.b, 0.10))
		hud.draw_colored_polygon(points, Color(PETAL_PINK.r, PETAL_PINK.g, PETAL_PINK.b, 0.94))
		var highlight := _petal_polygon(center, rotation, length * 0.55, width * 0.36)
		hud.draw_colored_polygon(highlight, Color(1.0, 0.88, 0.94, 0.62))
	else:
		var scale := clampf(amount * 2.0, 0.45, 1.0)
		var diamond_center := center + Vector2(0.0, width * 0.5).rotated(rotation)
		hud.draw_circle(diamond_center, length * 0.32, Color(PETAL_PINK.r, PETAL_PINK.g, PETAL_PINK.b, 0.10 * amount))
		var diamond := _petal_diamond_polygon(center, rotation, length, width, scale)
		hud.draw_colored_polygon(diamond, Color(PETAL_PINK.r, PETAL_PINK.g, PETAL_PINK.b, 0.94))
		var diamond_highlight := _petal_diamond_polygon(center, rotation, length, width, scale * 0.52)
		hud.draw_colored_polygon(diamond_highlight, Color(1.0, 0.88, 0.94, 0.62 * amount))
	var outline := points.duplicate()
	outline.append(points[0])
	hud.draw_polyline(outline, Color(HUD_INK, 0.88), 1.7, true)


func _petal_polygon(center: Vector2, rotation: float, length: float, width: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := 12
	var half := length * 0.5
	for i in steps + 1:
		var t := float(i) / float(steps)
		var local := Vector2(lerpf(-half, half, t), -width * sin(PI * t))
		points.append(center + local.rotated(rotation))
	for i in range(steps - 1, 0, -1):
		var t := float(i) / float(steps)
		var local := Vector2(lerpf(-half, half, t), width * sin(PI * t))
		points.append(center + local.rotated(rotation))
	return points


func _petal_diamond_polygon(center: Vector2, rotation: float, length: float, width: float, scale: float) -> PackedVector2Array:
	var half := length * 0.5
	var side_y := width * 0.5
	var mid := Vector2(0.0, width * 0.5)
	var vertices := [
		Vector2(-half, side_y),
		Vector2(0.0, -width * 0.08),
		Vector2(half, side_y),
		Vector2(0.0, width),
	]
	var points := PackedVector2Array()
	for vertex in vertices:
		var local: Vector2 = mid + (vertex - mid) * scale
		points.append(center + local.rotated(rotation))
	return points


func _slot_snapshots() -> Array:
	var slots: Array = []
	if form == MulanMoves.Form.LIGHT:
		slots.append(_slot_data("Q", tr("AIR SPLIT"), _slot_state(Slot.Q), _cooldowns[Slot.Q], _cooldown_total(Slot.Q)))
		slots.append(_slot_data("E", tr("FLOWER DANCE"), _slot_state(Slot.E), _cooldowns[Slot.E], _cooldown_total(Slot.E)))
		slots.append(_slot_data("R", tr("BLOOMING EDGE"), _slot_state(Slot.R), _slot_cooldown(Slot.R), _cooldown_total(Slot.R), "HEAVY"))
	else:
		slots.append(_slot_data("Q", tr("CANGPO SLASH"), _slot_state(Slot.Q), 0.0, 0.0))
		slots.append(_slot_data("E", tr("RAPID BLOOM"), _slot_state(Slot.E), 0.0, 0.0))
		slots.append(_slot_data("R", tr("BLOOMING EDGE"), _slot_state(Slot.R), _slot_cooldown(Slot.R), _cooldown_total(Slot.R), "LIGHT"))
	slots.append(_slot_data("T", tr("GUARDIAN BLADE"), _slot_state(Slot.T), _cooldowns[Slot.T], _cooldown_total(Slot.T)))
	return slots


func _slot_state(slot: int) -> String:
	var action_id: StringName = _action.id if _action != null else &""
	match slot:
		Slot.Q:
			if form == MulanMoves.Form.LIGHT:
				if action_id == MulanMoves.ID_LQ1 or action_id == MulanMoves.ID_LQ2:
					return "active"
				if _light_q_recast_left > 0.0:
					return "recast"
			else:
				if free_pursuit_ready:
					return "ready"
				if _heavy_q_pressing and not _heavy_q_consumed:
					return "charging"
				if action_id == MulanMoves.ID_HQ_RUSH or action_id == MulanMoves.ID_HQ_SLASH or action_id == MulanMoves.ID_HQ_PURSUIT:
					return "active"
		Slot.E:
			if form == MulanMoves.Form.LIGHT:
				if action_id == MulanMoves.ID_LETHROW or action_id == MulanMoves.ID_LERECAST:
					return "active"
				if _has_sword():
					return "recast"
			else:
				if action_id == MulanMoves.ID_HE_RAPID:
					return "active"
				if resolve < MulanMoves.RESOLVE_PER_HEAVY_E_SLASH:
					return "disabled"
		Slot.R:
			if action_id == MulanMoves.ID_LR_SWITCH or action_id == MulanMoves.ID_HR_SWITCH or action_id == MulanMoves.ID_AIR_R:
				return "active"
		Slot.T:
			if is_t_release_charging():
				return "charging"
			if action_id == MulanMoves.ID_T_GUARDIAN:
				return "active"
	if _slot_cooldown(slot) > 0.0:
		return "cooldown"
	return "ready"


func _slot_data(key: String, title: String, state: String, cooldown: float, total: float, detail := "") -> Dictionary:
	return {
		"key": key,
		"name": title,
		"state": state,
		"cooldown": cooldown,
		"total": total,
		"detail": detail,
	}
