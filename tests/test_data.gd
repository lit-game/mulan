extends "res://tests/test_suite.gd"
## Input-map and pure data checks.


func run() -> void:
	_test_input_map()
	_test_skills()
	_test_content_resources()


func _preview_node(path: String) -> HeroPreview:
	var preview: HeroPreview = load(path).instantiate()
	ctx._tree.root.add_child(preview)
	return preview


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
	_check(_action_has_key(&"interact", KEY_F), "F is bound to interact")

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

func _test_content_resources() -> void:
	var mulan := HeroRegistry.definition(&"mulan")
	var swordsman := HeroRegistry.definition(&"swordsman")
	_check(mulan != null and mulan.kit_script != null and mulan.rig_script != null, "Mulan is an editable hero resource")
	_check(swordsman != null and swordsman.kit_script != null and swordsman.rig_script != null, "Swordsman is an editable hero resource")
	_check(mulan.moves.size() == MulanMoves.MOVE_IDS.size(), "Mulan hero resource references every move")
	_check(swordsman.moves.size() == Skills.MOVE_IDS.size(), "Swordsman hero resource references every move")
	_check(load("res://resources/moves/mulan/guardian_blade.tres") is MoveDef, "Mulan moves are editable resources")
	_check(load("res://resources/moves/swordsman/roll.tres") is MoveDef, "Swordsman moves are editable resources")
	_check(MulanRig.MOTION_CLIPS.has(MulanRig.MOTION_LEAP_SLASH), "Mulan motions are editable resources")
	var leap_motion: MotionDef = MulanRig.MOTION_CLIPS[MulanRig.MOTION_LEAP_SLASH]
	_check(leap_motion.get_track_count() >= 15, "leap_slash animation has joint rotation and position tracks")
	_check(leap_motion.length > 0.0, "leap_slash animation has a timeline")
	var idle_pose: PoseDef = load("res://resources/poses/mulan/idle_light.tres")
	_check(idle_pose != null and idle_pose.get_track_count() >= 15, "Mulan poses are editable animation resources")
	var training_def: MonsterDef = load("res://resources/monsters/training_monster.tres")
	_check(training_def is MonsterDef, "training monster is an editable resource")
	_check(training_def.charge_anim == &"charge_seal", "training monster explicitly uses the charge_seal animation")
	var roaming_def: RoamingMonsterDef = load("res://resources/monsters/roaming_monster.tres")
	_check(roaming_def is RoamingMonsterDef, "roaming monster is an editable resource")
	_check(roaming_def.charge_anim == &"charge", "roaming monster charges with the charge animation")
	for name in ["idle", "charge", "attack", "lunge", "charge_seal"]:
		_check(load("res://resources/motions/monsters/%s.tres" % name) is MotionDef, "%s monster motion is an editable resource" % name)
	_check((load("res://resources/worlds/ink_arena.tres") as ArenaDef).pillars.size() == 7, "arena is an editable resource")
	_check(load("res://resources/worlds/paper_dawn.tres") is WorldDef, "world lighting is an editable resource")
	_check(load("res://resources/ui/ink_theme.tres") is UiThemeDef, "UI theme is an editable resource")
	for path in [
		"res://scenes/showcase/hero.tscn",
	]:
		var preview := _preview_node(path)
		_check(preview.character != null and preview.get_child_count() == 3, "%s builds an editor rig preview" % path)
		preview.free()
	var mulan_preview := _preview_node("res://scenes/showcase/hero.tscn")
	var mulan_anims: PackedStringArray = (mulan_preview.get_node(^"MotionAnim") as AnimationPlayer).get_animation_list()
	for id in MulanMoves.MOVE_IDS:
		_check(mulan_anims.has(id), "Mulan preview lists the %s move in the Animation panel" % id)
	_check(mulan_anims.size() == MulanMoves.MOVE_IDS.size(), "Mulan preview lists every move once")
	mulan_preview.free()
	var stickman_preview := _preview_node("res://scenes/showcase/hero.tscn")
	stickman_preview.character = &"swordsman"
	var stickman_anims: PackedStringArray = (stickman_preview.get_node(^"MotionAnim") as AnimationPlayer).get_animation_list()
	for id in Skills.MOVE_IDS:
		_check(stickman_anims.has(id), "Swordsman preview lists the %s move in the Animation panel" % id)
	_check(stickman_anims.size() == Skills.MOVE_IDS.size(), "Swordsman preview lists every move once")
	stickman_preview.free()
	var widget_preview := _preview_node("res://scenes/showcase/hero.tscn")
	var hero_opt: OptionButton = widget_preview.get_node(^"PreviewUI/Box").get_child(1)
	var form_opt: OptionButton = widget_preview.get_node(^"PreviewUI/Box").get_child(3)
	var pose_opt: OptionButton = widget_preview.get_node(^"PreviewUI/Box").get_child(5)
	_check(hero_opt.item_count == HeroRegistry.heroes.size(), "preview hero widget lists every hero")
	_check(form_opt.item_count == 2, "preview form widget lists Mulan's two forms")
	_check(pose_opt.item_count == MulanRig.MULAN_POSES.size(), "preview pose widget lists every Mulan pose")
	hero_opt.select(1)
	hero_opt.emit_signal(&"item_selected", 1)
	_check(widget_preview.character == HeroRegistry.heroes[1].id, "selecting a hero in the widget switches the preview")
	_check(form_opt.item_count == 0, "Swordsman has no forms in the widget")
	widget_preview.free()
	var inspector_preview := _preview_node("res://scenes/showcase/hero.tscn")
	var prop_hero := {}
	for prop in inspector_preview.call(&"_get_property_list"):
		if prop.name == "character":
			prop_hero = prop
	_check(prop_hero.get("hint") == PROPERTY_HINT_ENUM and prop_hero.get("hint_string") == "mulan,swordsman", "character is an inspector dropdown of the roster")
	var prop_form := {}
	var prop_pose := {}
	for prop in inspector_preview.call(&"_get_property_list"):
		if prop.name == "form":
			prop_form = prop
		elif prop.name == "pose":
			prop_pose = prop
	_check(prop_form.get("hint") == PROPERTY_HINT_ENUM and prop_form.get("hint_string") == "light,heavy", "form is an inspector dropdown of the rig forms")
	_check(prop_pose.get("hint") == PROPERTY_HINT_ENUM and prop_pose.get("hint_string").split(",", false).size() == MulanRig.MULAN_POSES.size(), "pose is an inspector dropdown of the rig poses")
	inspector_preview.form = &"heavy"
	_check(inspector_preview.get_node(^"Rig").get(&"_form") == &"heavy", "changing the inspector form rebuilds the rig in the editor")
	inspector_preview.free()
	var monster_showcase: MonsterPreview = load("res://scenes/showcase/monster.tscn").instantiate()
	ctx._tree.root.add_child(monster_showcase)
	_check(monster_showcase.character == MonsterRegistry.default_id, "monster showcase defaults to the registry default monster")
	_check(monster_showcase.get_child_count() == 3, "monster showcase builds the monster and its widget overlay")
	var monster_prop := {}
	for prop in monster_showcase.call(&"_get_property_list"):
		if prop.name == "character":
			monster_prop = prop
	_check(monster_prop.get("hint") == PROPERTY_HINT_ENUM and monster_prop.get("hint_string") == "roaming,training", "monster is an inspector dropdown of the roster")
	monster_showcase.character = &"roaming"
	var showcase_monster: TrainingMonster = null
	for child in monster_showcase.get_children():
		if child is TrainingMonster:
			showcase_monster = child
	_check(showcase_monster != null and showcase_monster.definition == MonsterRegistry.definition(&"roaming"), "selecting a monster in the showcase switches the monster")
	var monster_anims: PackedStringArray = (monster_showcase.get_node(^"MotionAnim") as AnimationPlayer).get_animation_list()
	for name in TrainingMonster.MOTIONS:
		_check(monster_anims.has(String(name)), "monster showcase lists the %s motion" % name)
	_check(monster_anims.size() == TrainingMonster.MOTIONS.size(), "monster showcase lists every monster motion once")
	_check(showcase_monster._anim_driven, "monster showcase animation drives the monster")
	monster_showcase.free()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	# _check((main.get_node("Player") as Player).hero_roster != null, "player scene exposes its hero roster resource")
	# _check((main.get_node("Player") as Player).hero_roster.heroes.size() == 2, "player hero roster contains both heroes")
	_check((main as Node).get(&"world") != null, "main scene exposes its world resource")
	_check((main.get_node("Arena") as Arena).definition != null, "main scene exposes its arena resource")
	_check((main.get_node("RoamingMonster") as RoamingMonster).definition != null, "main scene exposes its roaming monster resource")
	_check((main.get_node("Hud/Root") as Hud).ui_theme != null, "main scene exposes its UI theme resource")
	var editor_hud: Hud = main.get_node("Hud/Root")
	var editor_pause: PauseMenu = main.get_node("PauseMenu")
	var editor_mobile: MobileControls = main.get_node("MobileControls/Root")
	editor_hud._ready()
	editor_pause._ready()
	editor_mobile._ready()
	editor_mobile._rebuild()
	_check(editor_hud._reborn_button != null, "HUD builds in the editor")
	_check(editor_pause._root != null and editor_pause._root.get_child_count() > 0, "pause menu builds in the editor")
	_check(editor_mobile._built and editor_mobile.get_child_count() > 0, "mobile controls build in the editor")
	main.free()
