extends SceneTree
## Headless regression suite: run with `godot --headless --path . -s res://tests/run_tests.gd`.

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + label)


func _run() -> void:
	_test_skills()
	print("TESTS: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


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
	_check(roll.invulnerable_at(0.0) == false, "roll start is vulnerable")
	_check(roll.invulnerable_at(0.2) == true, "roll mid is invulnerable")
	_check(roll.invulnerable_at(roll.iframe_end + 0.01) == false, "roll recovery is vulnerable")
