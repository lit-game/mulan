extends SceneTree


func _init() -> void:
	_generate_moves()
	_generate_motions()
	_generate_heroes()
	_generate_monsters()
	_generate_world()
	_generate_ui()
	quit()


func _generate_moves() -> void:
	for id in MulanMoves.MOVE_IDS:
		_save_move(_from_mulan_move(MulanMoves._legacy_defs()[id]), "res://resources/moves/mulan/%s.tres" % String(id))
	for id in Skills.MOVE_IDS:
		_save_move(_from_skill_move(Skills._legacy_defs()[id]), "res://resources/moves/swordsman/%s.tres" % String(id))


func _save_move(source: MoveDef, path: String) -> void:
	var asset := MoveDef.new()
	for property in source.get_property_list():
		var name := String(property.name)
		if (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and source.get(name) != null:
			asset.set(name, source.get(name))
	ResourceSaver.save(asset, path)


func _from_mulan_move(source: RefCounted) -> MoveDef:
	var asset := MoveDef.new()
	asset.id = source.id
	asset.display_name = source.display_name
	asset.kind = 0
	asset.form = source.form
	asset.anim = source.anim
	asset.damage_type = source.damage_type
	asset.damage = source.damage
	for t in source.hit_times:
		asset.hit_times.append(float(t))
	asset.hit_range = source.hit_range
	asset.hit_arc = source.hit_arc
	asset.duration = source.duration
	asset.windup = source.windup
	asset.roll_from = source.roll_from
	asset.chain_from = source.chain_from
	asset.chain_to = source.chain_to
	asset.lunge_distance = source.lunge_distance
	asset.lunge_time = source.lunge_time
	asset.vertical_impulse = source.vertical_impulse
	asset.knockback = source.knockback
	asset.hover_from = source.hover_from
	asset.hover_to = source.hover_to
	asset.hover_min_vy = source.hover_min_vy
	asset.shake = source.shake
	asset.hit_stop = source.hit_stop
	asset.resolve_gain = source.resolve_gain
	asset.petals_per_hit = source.petals_per_hit
	asset.spawn_at = source.spawn_at
	asset.iframe_from = source.iframe_from
	asset.iframe_to = source.iframe_to
	asset.defense_from = source.defense_from
	asset.defense_to = source.defense_to
	asset.defense_kind = source.defense_kind
	asset.super_armor = source.super_armor
	asset.reduction = source.reduction
	asset.reduction_from = source.reduction_from
	asset.reduction_to = source.reduction_to
	return asset


func _from_skill_move(source: RefCounted) -> MoveDef:
	var asset := MoveDef.new()
	asset.id = source.id
	asset.display_name = source.display_name
	asset.kind = source.kind
	asset.anim = source.anim
	for damage in source.damage:
		asset.damage_levels.append(int(damage))
	asset.windup = source.windup
	asset.duration = source.duration
	asset.chain_from = source.chain_from
	asset.chain_to = source.chain_to
	asset.roll_from = source.roll_from
	asset.lunge_distance = source.lunge_distance
	asset.lunge_time = source.lunge_time
	asset.stamina_cost = source.stamina_cost
	asset.hit_range = source.hit_range
	asset.hit_arc = source.hit_arc
	asset.shake = source.shake
	asset.hit_stop = source.hit_stop
	asset.iframe_from = source.iframe_start
	asset.iframe_to = source.iframe_end
	return asset


func _generate_motions() -> void:
	for motion in MulanRig.MOTION_CLIPS:
		var asset := MotionDef.new()
		asset.id = StringName(String(motion))
		asset.impact_u = MulanRig.MOTION_IMPACT_U
		var source: MotionDef = MulanRig.MOTION_CLIPS[motion]
		asset.impact_u = source.impact_u
		asset.keys = source.keys.duplicate()
		ResourceSaver.save(asset, "res://resources/motions/mulan/%s.tres" % String(motion))


func _generate_heroes() -> void:
	var mulan_moves: Array[MoveDef] = []
	for id in MulanMoves.MOVE_IDS:
		mulan_moves.append(load("res://resources/moves/mulan/%s.tres" % String(id)) as MoveDef)
	var mulan := HeroDef.new()
	mulan.id = &"mulan"
	mulan.display_name = "HUA MULAN"
	mulan.accent_color = MulanHero.GOLD
	mulan.kit_script = load("res://scripts/heroes/mulan_hero.gd")
	mulan.rig_script = load("res://scripts/characters/mulan_rig.gd")
	mulan.summary = "Dual light blades and a heavy great sword."
	mulan.moves = mulan_moves

	var sword_moves: Array[MoveDef] = []
	for id in Skills.MOVE_IDS:
		sword_moves.append(load("res://resources/moves/swordsman/%s.tres" % String(id)) as MoveDef)
	var swordsman := HeroDef.new()
	swordsman.id = &"swordsman"
	swordsman.display_name = "INK SWORDSMAN"
	swordsman.accent_color = Color(0.78, 0.14, 0.10)
	swordsman.kit_script = load("res://scripts/heroes/swordsman_hero.gd")
	swordsman.rig_script = load("res://scripts/characters/stickman_rig.gd")
	swordsman.summary = "Great sword charge skills and tackle."
	swordsman.moves = sword_moves

	ResourceSaver.save(mulan, "res://resources/heroes/mulan.tres")
	ResourceSaver.save(swordsman, "res://resources/heroes/swordsman.tres")
	var roster := HeroRoster.new()
	roster.heroes = [
		load("res://resources/heroes/mulan.tres") as HeroDef,
		load("res://resources/heroes/swordsman.tres") as HeroDef,
	]
	roster.default_id = &"mulan"
	ResourceSaver.save(roster, "res://resources/heroes/hero_roster.tres")


func _generate_monsters() -> void:
	var training := MonsterDef.new()
	training.id = &"training"
	training.display_name = TrainingMonster.DISPLAY_NAME
	training.max_health = TrainingMonster.MAX_HEALTH
	training.hit_radius = TrainingMonster.HIT_RADIUS
	training.revive_delay = TrainingMonster.REVIVE_DELAY
	training.attack_radius = TrainingMonster.ATTACK_RADIUS
	training.attack_windup = TrainingMonster.ATTACK_WINDUP
	training.attack_recover = TrainingMonster.ATTACK_RECOVER
	training.attack_cooldown = TrainingMonster.ATTACK_COOLDOWN
	training.attack_first_delay = TrainingMonster.ATTACK_FIRST_DELAY
	training.attack_trigger_range = TrainingMonster.ATTACK_TRIGGER_RANGE
	training.body_color = TrainingMonster.BODY_COLOR
	training.paper_color = TrainingMonster.PAPER_COLOR
	training.seal_color = TrainingMonster.SEAL_COLOR

	var roaming := RoamingMonsterDef.new()
	roaming.id = &"roaming"
	roaming.display_name = "INK STALKER"
	roaming.max_health = TrainingMonster.MAX_HEALTH
	roaming.hit_radius = TrainingMonster.HIT_RADIUS
	roaming.revive_delay = TrainingMonster.REVIVE_DELAY
	roaming.attack_radius = TrainingMonster.ATTACK_RADIUS
	roaming.attack_windup = TrainingMonster.ATTACK_WINDUP
	roaming.attack_recover = TrainingMonster.ATTACK_RECOVER
	roaming.attack_cooldown = TrainingMonster.ATTACK_COOLDOWN
	roaming.attack_first_delay = TrainingMonster.ATTACK_FIRST_DELAY
	roaming.attack_trigger_range = TrainingMonster.ATTACK_TRIGGER_RANGE
	roaming.body_color = TrainingMonster.BODY_COLOR
	roaming.paper_color = TrainingMonster.PAPER_COLOR
	roaming.seal_color = TrainingMonster.SEAL_COLOR
	roaming.roam_speed = RoamingMonster.ROAM_SPEED
	roaming.roam_turn_speed = RoamingMonster.ROAM_TURN_SPEED
	roaming.roam_preferred_range = RoamingMonster.ROAM_PREFERRED_RANGE
	roaming.lunge_windup = RoamingMonster.LUNGE_WINDUP
	roaming.slam_windup = RoamingMonster.SLAM_WINDUP
	roaming.lunge_recover = RoamingMonster.LUNGE_RECOVER
	roaming.slam_recover = RoamingMonster.SLAM_RECOVER
	roaming.lunge_range = RoamingMonster.LUNGE_RANGE
	roaming.lunge_dash = RoamingMonster.LUNGE_DASH
	roaming.lunge_hit_range = RoamingMonster.LUNGE_HIT_RANGE
	roaming.slam_radius = RoamingMonster.SLAM_RADIUS
	ResourceSaver.save(training, "res://resources/monsters/training_monster.tres")
	ResourceSaver.save(roaming, "res://resources/monsters/roaming_monster.tres")


func _generate_world() -> void:
	var arena := ArenaDef.new()
	arena.id = &"ink_arena"
	arena.floor_size = 80.0
	arena.ink_color = Arena.INK
	arena.floor_color = Arena.FLOOR_COLOR
	arena.sun_color = Arena.SUN_COLOR
	arena.world_layer = Arena.WORLD_LAYER
	arena.ring_radii = PackedFloat32Array([1.55, 5.8, 10.2])
	arena.sun_radius = 4.6
	arena.sun_position = Vector3(3.4, 7.0, -27.0)
	var pillars: Array = [
		[Vector3(-8.6, 0.0, -8.0), Vector3(0.95, 4.4, 0.95), -2.0],
		[Vector3(8.4, 0.0, -9.5), Vector3(0.80, 5.6, 0.80), 2.4],
		[Vector3(-13.5, 0.0, -15.0), Vector3(1.20, 6.8, 1.20), -1.2],
		[Vector3(12.8, 0.0, -16.5), Vector3(1.05, 5.2, 1.05), 1.6],
		[Vector3(-6.6, 0.0, -20.0), Vector3(0.90, 7.4, 0.90), -0.8],
		[Vector3(16.5, 0.0, -4.0), Vector3(1.10, 3.8, 1.10), 2.0],
		[Vector3(-16.0, 0.0, -2.0), Vector3(0.85, 3.4, 0.85), -2.6],
	]
	var pillar_defs: Array[ArenaPillarDef] = []
	for entry in pillars:
		var pillar := ArenaPillarDef.new()
		pillar.position = entry[0]
		pillar.size = entry[1]
		pillar.rotation_z = entry[2]
		pillar_defs.append(pillar)
	arena.pillars = pillar_defs

	var main_script: Script = load("res://scripts/main.gd")
	var world := WorldDef.new()
	world.id = &"paper_dawn"
	world.sun_max_elevation = main_script.SUN_MAX_ELEVATION
	world.sun_noon_azimuth = main_script.SUN_NOON_AZIMUTH
	world.sun_azimuth_degrees_per_hour = main_script.SUN_AZIMUTH_DEGREES_PER_HOUR
	world.sun_max_energy = main_script.SUN_MAX_ENERGY
	world.sun_noon_color = main_script.SUN_NOON_COLOR
	world.sun_horizon_color = main_script.SUN_HORIZON_COLOR
	world.day_background_color = main_script.DAY_BACKGROUND_COLOR
	world.night_background_color = main_script.NIGHT_BACKGROUND_COLOR
	world.day_ambient_color = main_script.DAY_AMBIENT_COLOR
	world.night_ambient_color = main_script.NIGHT_AMBIENT_COLOR
	world.day_ambient_energy = main_script.DAY_AMBIENT_ENERGY
	world.dusk_brightness = main_script.DUSK_BRIGHTNESS
	world.night_brightness = main_script.NIGHT_BRIGHTNESS
	ResourceSaver.save(arena, "res://resources/worlds/ink_arena.tres")
	ResourceSaver.save(world, "res://resources/worlds/paper_dawn.tres")


func _generate_ui() -> void:
	var theme := UiThemeDef.new()
	theme.id = &"ink"
	theme.ink = Hud.INK
	theme.paper = Hud.PAPER
	theme.dim = PauseMenu.DIM
	theme.accent = PauseMenu.ACCENT
	theme.target_fill = Hud.TARGET_FILL
	theme.perfect_color = Hud.PERFECT_COLOR
	theme.callback_gold = Hud.CALLBACK_GOLD
	theme.stamina_blue = Hud.STAMINA_BLUE
	theme.stamina_track = Hud.STAMINA_TRACK
	theme.hero_health_fill = Hud.HERO_HEALTH_FILL
	theme.joystick_size = MobileControls.JOYSTICK_SIZE
	theme.joystick_knob = MobileControls.JOYSTICK_KNOB
	theme.attack_size = MobileControls.ATTACK_SIZE
	theme.button_size = MobileControls.BUTTON_SIZE
	theme.small_size = MobileControls.SMALL_SIZE
	theme.medium_size = MobileControls.MEDIUM_SIZE
	theme.tiny_size = MobileControls.TINY_SIZE
	theme.gap = MobileControls.GAP
	theme.edge = MobileControls.EDGE
	theme.xedge = MobileControls.XEDGE
	theme.deadzone = MobileControls.DEADZONE
	theme.darken_with_lit = MobileControls.DARKEN_WITH_LIT
	ResourceSaver.save(theme, "res://resources/ui/ink_theme.tres")
	ResourceSaver.save(UiLayout.new(), "res://resources/ui/hud_layout.tres")
	ResourceSaver.save(UiLayout.new(), "res://resources/ui/pause_menu_layout.tres")
	ResourceSaver.save(UiLayout.new(), "res://resources/ui/mobile_controls_layout.tres")