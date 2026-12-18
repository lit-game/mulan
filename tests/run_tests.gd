extends SceneTree
## Headless regression suite: `godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd`

const TestContext = preload("res://tests/test_context.gd")
const DataTests = preload("res://tests/test_data.gd")
const MulanTests = preload("res://tests/test_mulan.gd")
const MenuTests = preload("res://tests/test_menu.gd")
const SwordsmanTests = preload("res://tests/test_swordsman.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ctx = TestContext.new(self)
	DataTests.new(ctx).run()

	var main = await ctx._setup_main_scene()
	await MulanTests.new(ctx).run()
	await MenuTests.new(ctx).run()

	ctx._check(ctx._player.switch_hero(&"swordsman"), "legacy gameplay tests switch to the swordsman hero")
	ctx._connect_legacy_signals()
	await physics_frame
	await SwordsmanTests.new(ctx).run()

	main.queue_free()
	await process_frame
	print("TESTS: %d passed, %d failed" % [ctx._passed, ctx._failed])
	quit(1 if ctx._failed > 0 else 0)
