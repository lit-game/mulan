extends RefCounted
## Base class that gives split suites the original test helper API.

var ctx

var _player: Player
var _monster: TrainingMonster
var _hud: Hud

var _charge_log: Array:
	get:
		return ctx._charge_log

var _dodge_denied: int:
	get:
		return ctx._dodge_denied
	set(value):
		ctx._dodge_denied = value

var _perfect_dodge_count: int:
	get:
		return ctx._perfect_dodge_count
	set(value):
		ctx._perfect_dodge_count = value

var _hit_by_attack_count: int:
	get:
		return ctx._hit_by_attack_count
	set(value):
		ctx._hit_by_attack_count = value

var _deflected_count: int:
	get:
		return ctx._deflected_count
	set(value):
		ctx._deflected_count = value

var _countered_count: int:
	get:
		return ctx._countered_count
	set(value):
		ctx._countered_count = value


func _init(context) -> void:
	ctx = context
	_player = ctx._player
	_monster = ctx._monster
	_hud = ctx._hud


func _check(condition: bool, label: String) -> void:
	ctx._check(condition, label)


func _mulan() -> MulanHero:
	return ctx._mulan()


func _disable_crit() -> void:
	ctx._disable_crit()


func _enable_crit(rate := 1.0, effect := 1.5) -> void:
	ctx._enable_crit(rate, effect)


func _fresh_monster(min_health := 360) -> void:
	await ctx._fresh_monster(min_health)


func _wait_move(id: StringName, max_frames := 120) -> bool:
	return await ctx._wait_move(id, max_frames)


func _slot_state(snapshot: Dictionary, key: String) -> String:
	return ctx._slot_state(snapshot, key)


func _settle_at(z: float) -> void:
	await ctx._settle_at(z)


func _wait_until(condition: Callable, max_frames := 300) -> bool:
	return await ctx._wait_until(condition, max_frames)


func _wait_state(state: Player.State, max_frames := 300) -> bool:
	return await ctx._wait_state(state, max_frames)


func _wait_health_at_most(target: int, max_frames := 300) -> bool:
	return await ctx._wait_health_at_most(target, max_frames)


func _charge_reached(level: int, log_start := 0) -> bool:
	return ctx._charge_reached(level, log_start)
