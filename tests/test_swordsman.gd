extends "res://tests/test_suite.gd"
## Legacy swordsman and generic Player gameplay regression tests.


func run() -> void:
	await _test_tap_overhead()
	await _test_t_closeup_pose()
	await _test_full_charge()
	await _test_chain_combo()
	await _test_tackle_keeps_charge()
	await _test_dodge_stamina_and_direction()
	await _test_roll_cancel_and_distance()
	await _test_double_jump()
	await _test_crouch_toggle()
	await _test_perfect_dodge()
	await _test_monster_revive()

func _test_tap_overhead() -> void:
	await _settle_at(2.0)
	var before := _monster.health
	_player.press_attack()
	await ctx._tree.physics_frame
	_player.release_attack()
	_check(await _wait_state(Player.State.ATTACK, 10), "tap starts an attack")
	_check(_player.active_skill().id == Skills.ID_OVERHEAD, "short press is Overhead Slash")
	_check(await _wait_health_at_most(before - 26), "Overhead Slash deals 26")
	_check(await _wait_state(Player.State.FREE, 20), "Overhead Slash recovers to FREE quickly")
	_check(_monster.health == before - 26, "no extra hits after Overhead Slash")

func _test_t_closeup_pose() -> void:
	await _settle_at(2.0)
	var camera := _player.get_parent().get_node("OrbitCamera") as OrbitCamera
	var rig := _player.get_node("Rig/HeroRig")
	_player.press_slot(Hero.Slot.T)
	_check(camera.is_closeup_active(), "swordsman T starts a close-up shot")
	_check(_player.is_invulnerable(), "swordsman is invulnerable during the T close-up")
	_check(_player.get_hero().is_action_invulnerable(), "all heroes are invulnerable during the T close-up")
	_check(_player.resolve_enemy_attack(_player.global_position), "enemy attack cannot hit the swordsman during the T close-up")
	_check(await _wait_until(func() -> bool: return rig != null and rig.get(&"_active_pose") == &"charged_windup", 12), "swordsman holds a charging pose during the T close-up")
	_check(await _wait_until(func() -> bool: return camera.closeup_blend() > 0.75, 20), "swordsman T close-up moves the camera in")
	_check(camera.global_position.distance_to(_player.global_position + Vector3(0.0, 1.32, 0.0)) < 3.0, "swordsman T close-up frames the hero closely")
	_check(await _wait_until(func() -> bool: return not camera.is_closeup_active(), 90), "swordsman T close-up ends")
	_check(not _player.get_hero().is_action_invulnerable(), "swordsman is vulnerable again after the T release")
	_check(_player.get_state() == Player.State.FREE, "swordsman T close-up does not lock the hero in an attack")
	camera._yaw = 2.0
	camera._elevation = 0.9
	camera._distance = 8.0
	_player.press_slot(Hero.Slot.T)
	for i in int(ceil(Hero.T_CLOSEUP_TIME * 60.0)) + 1:
		await ctx._tree.physics_frame
	_check(not camera.is_closeup_active() and is_zero_approx(camera.closeup_blend()), "camera restores after T_CLOSEUP_TIME")
	_check(is_equal_approx(camera.fov, float(camera.get(&"_base_fov"))), "camera restores its normal FOV after T_CLOSEUP_TIME")
	_check(camera.global_position.distance_to(_player.global_position + Vector3(0.0, camera.target_height, 0.0)) > 4.5, "camera restores its normal distance after T_CLOSEUP_TIME")
	var behind_yaw := atan2(-_player.get_facing().x, -_player.get_facing().z)
	_check(is_equal_approx(camera._yaw, behind_yaw), "camera moves behind the hero after T_CLOSEUP_TIME")
	_check(is_equal_approx(camera._elevation, deg_to_rad(camera.elevation_deg)), "camera restores its default back elevation after T_CLOSEUP_TIME")
	_check(is_equal_approx(camera._distance, camera.distance), "camera restores its default back distance after T_CLOSEUP_TIME")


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
	await ctx._tree.physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26), "combo starts with Overhead Slash")

	_player.press_attack()
	await ctx._tree.physics_frame
	_player.release_attack()
	_check(await _wait_health_at_most(before - 26 - 72), "buffered tap chains into uncharged Strong Charge")
	_player.press_attack()
	await ctx._tree.physics_frame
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
		await ctx._tree.physics_frame
	_check(_player.get_state() == Player.State.ROLL and _player.is_invulnerable(), "Roll stays invulnerable mid-roll")
	_check(await _wait_state(Player.State.FREE, 90), "Roll recovers to FREE")
	_check(not _player.is_invulnerable(), "invulnerability ends when Roll ends")
	_check(_monster.health == before - 56, "roll cancel adds no damage")

	_player.global_position = Vector3(0.0, 0.02, 12.0)
	_player.velocity = Vector3.ZERO
	await ctx._tree.physics_frame
	var start := _player.global_position
	_check(not _player.is_invulnerable(), "FREE is not invulnerable")
	_player.press_dodge()
	_check(await _wait_state(Player.State.ROLL, 10), "dodge from FREE starts Roll")
	_check(await _wait_state(Player.State.FREE, 36), "free Roll recovers to FREE without a tail")
	var travelled := Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	_check(absf(travelled - 3.3) < 0.25, "Roll travels its designed 3.3m (got %.2f)" % travelled)

func _test_double_jump() -> void:
	await _settle_at(12.0)
	var ground_y := _player.global_position.y
	_player.press_jump()
	await ctx._tree.physics_frame
	_check(_player.velocity.y > 0.0, "jump gives upward velocity")
	_check(_player.global_position.y > ground_y, "jump leaves the ground")
	for i in 8:
		await ctx._tree.physics_frame
	_check(not _player.is_on_floor(), "player is airborne before the second jump")
	var vy_before := _player.velocity.y
	_player.press_jump()
	_check(_player.velocity.y > vy_before, "second jump adds upward velocity")
	var vy_after_second := _player.velocity.y
	_player.press_jump()
	_check(is_equal_approx(_player.velocity.y, vy_after_second), "third jump is ignored (max two jumps)")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands after the double jump")
	_player.press_jump()
	await ctx._tree.physics_frame
	_check(_player.velocity.y > 0.0, "jump count resets after landing")
	_check(await _wait_until(func() -> bool: return _player.is_on_floor(), 240), "player lands again")

func _test_crouch_toggle() -> void:
	await _settle_at(12.0)
	_check(not _player.is_crouched(), "player starts standing")
	_player.toggle_crouch()
	_check(_player.is_crouched(), "crouch toggles on")
	await ctx._tree.physics_frame
	var shape := (_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_check(is_equal_approx(shape.height, Player.CROUCH_HEIGHT), "crouch lowers the collision capsule")

	Input.action_press(&"move_right")
	for i in 30:
		await ctx._tree.physics_frame
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check(speed > 0.5 and speed <= Player.MOVE_SPEED * Player.CROUCH_SPEED_SCALE + 0.05, "crouch move speed is reduced (got %.2f)" % speed)
	Input.action_release(&"move_right")
	for i in 20:
		await ctx._tree.physics_frame

	_player.toggle_crouch()
	_check(not _player.is_crouched(), "crouch toggles off")
	await ctx._tree.physics_frame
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
		await ctx._tree.physics_frame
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
	_monster.auto_respawn = true
	_monster.take_damage(_monster.health, Vector3(0.0, 1.1, 0.0), 3)
	_check(not _monster.is_alive() and _monster.health == 0, "monster enters defeated state at zero health")
	_check(await _wait_until(func() -> bool: return _monster.is_alive(), 180), "monster revives after delay")
	_check(_monster.health == _monster.max_health, "revived monster has full health")
