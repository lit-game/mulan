extends "res://tests/test_suite.gd"
## Pause menu regression tests.


func run() -> void:
	await _test_pause_menu()


func _test_pause_menu() -> void:
	var menu := _menu()
	_check(menu != null, "main scene contains the pause menu")
	_monster.attacks_enabled = true
	_check(not menu.is_open(), "pause menu starts closed")
	menu.toggle()
	_check(menu.is_open(), "ESC opens the pause menu")
	_check(ctx._tree.paused, "opening the pause menu pauses the tree")
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "opening the pause menu releases the mouse")
	_check(menu.page_name() == "main", "pause menu opens on the main page")
	_check(menu.is_monster_attack_checked(), "training monster attacks are enabled by default")

	_click(menu, "Settings")
	_check(menu.page_name() == "settings", "Settings opens the settings page")
	menu._attack_check.button_pressed = false
	menu._attack_check.toggled.emit(false)
	_check(not _monster.attacks_enabled, "settings can disable monster attacks")
	menu._attack_check.button_pressed = true
	menu._attack_check.toggled.emit(true)
	_check(_monster.attacks_enabled, "settings can re-enable monster attacks")
	_check(is_equal_approx(menu.monster_attack_frequency(), 1.0), "monster attack frequency defaults to 1.00x")
	_check(menu.frequency_text() == "1.00x", "frequency setting shows 1.00x by default")
	menu._frequency_slider.value = 2.0
	menu._frequency_slider.value_changed.emit(2.0)
	_check(is_equal_approx(_monster.attack_frequency, 2.0), "settings can increase monster attack frequency")
	_check(menu.frequency_text() == "2.00x", "frequency setting shows 2.00x")
	menu._frequency_slider.value = 1.0
	menu._frequency_slider.value_changed.emit(1.0)

	menu._hero_option.select(1)
	menu._hero_option.item_selected.emit(1)
	_check(_player.get_hero_id() == &"swordsman", "settings can change to the swordsman")
	menu._hero_option.select(0)
	menu._hero_option.item_selected.emit(0)
	_check(_player.get_hero_id() == &"mulan", "settings can change back to Mulan")
	_check(menu.is_open(), "changing hero keeps the pause menu open")

	_click(menu, "Back")
	_check(menu.page_name() == "main", "Back returns to the main page")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	menu._unhandled_input(esc)
	_check(not menu.is_open(), "ESC closes the pause menu")
	_check(not ctx._tree.paused, "closing the pause menu resumes the tree")
	if DisplayServer.get_name() != "headless":
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "closing the pause menu captures the mouse")
	_monster.attacks_enabled = false


func _menu() -> PauseMenu:
	return _player.get_parent().get_node("PauseMenu") as PauseMenu


func _click(root: Node, text: String) -> void:
	var button := _find_button(root, text)
	_check(button != null, "pause menu has a %s button" % text)
	if button != null:
		button.pressed.emit()


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null