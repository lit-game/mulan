extends SceneTree
## Cold-start bootstrap for a clean .godot/ load.
##
## The GDScript parser reads the global class cache once at startup, so a cold
## load resolves no class_name types. This bootstrap runs a headless editor
## scan (a separate process) to rebuild the cache, then runs the regression
## suite in a second process that reads the freshly written cache.
##
## Usage: godot --headless --fixed-fps 60 --path . -s res://tests/bootstrap.gd

const RunnerScript := "res://tests/run_tests.gd"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_run_editor_scan()
	_run_tests()
	quit()


func _run_editor_scan() -> void:
	var exe := OS.get_executable_path()
	var args := PackedStringArray(["--headless", "--editor", "--quit", "--path", ProjectSettings.globalize_path("res://")])
	OS.execute(exe, args)


func _run_tests() -> void:
	var exe := OS.get_executable_path()
	var args := PackedStringArray(["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "-s", RunnerScript])
	var output: Array = []
	OS.execute(exe, args, output, true, false)
	for line in output:
		print(line)