extends SceneTree

const BUTTONS := [
	["Mobileattack", "ATK", 212.0, Vector2(943.0, 423.0)],
	["Mobileskill_q", "Q", 148.0, Vector2(769.0, 513.0)],
	["Mobileskill_e", "E", 148.0, Vector2(795.0, 376.0)],
	["Mobileskill_r", "R", 148.0, Vector2(922.0, 268.0)],
	["Mobileskill_t", "T", 148.0, Vector2(1070.0, 256.0)],
	["Mobiledodge", "DGE", 108.0, Vector2(884.0, 628.0)],
	["Mobilejump", "JMP", 108.0, Vector2(1177.0, 367.0)],
	["Mobilecrouch", "CRH", 84.0, Vector2(1142.0, 621.0)],
	["Mobilepause", "II", 148.0, Vector2(1081.0, 42.0)],
	["Mobileinteract", "USE", 108.0, Vector2(788.0, 396.0)],
]

func _init() -> void:
	var lines: PackedStringArray = []
	lines.append("[gd_scene load_steps=3 format=3]")
	lines.append("")
	lines.append('[ext_resource type="Script" path="res://scripts/ui/mobile_controls.gd" id="1"]')
	lines.append("")
	lines.append('[node name="Root" type="Control"]')
	lines.append("layout_mode = 3")
	lines.append("anchors_preset = 15")
	lines.append("anchor_right = 1.0")
	lines.append("anchor_bottom = 1.0")
	lines.append("grow_horizontal = 2")
	lines.append("grow_vertical = 2")
	lines.append('script = ExtResource("1")')
	lines.append("")
	lines.append('[node name="Joystick" type="Control" parent="."]')
	lines.append("layout_mode = 0")
	lines.append("offset_left = 125.0")
	lines.append("offset_top = 275.0")
	lines.append("offset_right = 485.0")
	lines.append("offset_bottom = 635.0")
	lines.append("")
	for b in BUTTONS:
		var name: String = b[0]
		var label: String = b[1]
		var sz: float = b[2]
		var pos: Vector2 = b[3]
		lines.append('[node name="%s" type="Button" parent="."]' % name)
		lines.append("layout_mode = 0")
		lines.append("offset_left = %f" % pos.x)
		lines.append("offset_top = %f" % pos.y)
		lines.append("offset_right = %f" % (pos.x + sz))
		lines.append("offset_bottom = %f" % (pos.y + sz))
		lines.append('theme_override_font_sizes/font_size = %d' % int(sz * 0.24))
		lines.append('text = "%s"' % label)
		lines.append("")
	var f := FileAccess.open("res://scenes/ui/mobile_controls.tscn", FileAccess.WRITE)
	f.store_string("\n".join(lines))
	f.close()
	print("wrote mobile_controls.tscn")
	quit()
