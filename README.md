# Mulan

A Godot 4 action game with procedural ink-wash stick-figure rigs and resource-driven heroes/moves/poses/motions.

## Resource-Only Architecture

All game data lives in `.tres` files under `resources/`. GDScript reads these resources at runtime — there are no hardcoded definition arrays, no `_legacy_defs()` fallbacks, and no generation/bake step.

| Directory | Contents | Loaded by |
|-----------|----------|-----------|
| `resources/moves/mulan/` | `MoveDef` per Mulan move + authored `MotionDef`s | `MulanMoves._load_defs()`, `MulanRig.MOTION_CLIPS` |
| `resources/moves/swordsman/` | `MoveDef` per Swordsman move | `Skills._load_defs()` |
| `resources/poses/mulan/` | `PoseDef` per Mulan rig pose | `MulanRig.MULAN_POSES` |
| `resources/poses/stickman/` | `PoseDef` per Swordsman rig pose | `StickmanRig.POSES` |
| `resources/heroes/` | `HeroDef` + `HeroRoster` | `HeroCatalog`, `HeroRegistry` |
| `resources/monsters/` | `MonsterDef` / `RoamingMonsterDef` | Monster scripts |
| `resources/worlds/` | `ArenaDef` + `WorldDef` | `Main`, `Arena` |
| `resources/ui/` | `UiThemeDef` + `UiLayout` | `Hud`, `PauseMenu`, `MobileControls` |

### Poses and motions are animations

`PoseDef` and `MotionDef` extend `RigAnim`, which extends Godot's `Animation`. **The animation tracks are the single source of truth** — there is no separate key/pose list to keep in sync.

- Each rig joint has one `TYPE_VALUE` track at `<joint path>:rotation`, storing Euler angles in radians.
- The hips offset is one `TYPE_POSITION_3D` track at `Rig/Spin/hips`.
- A `PoseDef` has a single keyframe at `t = 0`; a `MotionDef` has keyframes across its timeline plus an exported `impact_u` (the normalized progress where the hit lands).
- `RigAnim.sample(time)` converts the tracks back to the Euler degrees the rigs use.

### Editing resources

Edit `.tres` files directly in the Godot editor. Move/hero/monster/world/UI resources are edited in the Inspector; poses and motions are edited as animations in the Animation panel.

## Animation View Workflow

1. Open a preview scene: `scenes/heroes/mulan_light_preview.tscn`, `mulan_heavy_preview.tscn`, `swordsman_preview.tscn`, or `hero_showcase.tscn`.
2. Select `MotionAnim` (the `AnimationPlayer`) in the scene tree.
3. The Animation panel lists **one animation per move** for the active rig — 26 Mulan moves or 6 Swordsman moves. Authored `MotionDef`s (e.g. `leap_slash`) take precedence; the rest are built from the move's pose at runtime. Switch between them in the animation dropdown.
4. Play/scrub to preview the rig in the 3D viewport. The rig's procedural `_process()` is disabled (`_anim_driven = true`) while an AnimationPlayer drives it.
5. Edit keyframes in the Animation panel and save the animation resource.

`HeroPreview._populate_animations()` asks the active rig for `animation_moves()`, then adds each move's animation to the `AnimationPlayer` library. The preview scenes contain only a bare `AnimationPlayer` node — no hardcoded animation references. Switching heroes in `hero_showcase.tscn` rebuilds the library for the new rig.

### How the preview builds the rig

`HeroPreview._rebuild()` runs once (guarded by `_rebuilt`). It:

1. Creates a rig from `HeroDef.rig_script`, sets `_built = true` to prevent the deferred `_ready()` from double-building.
2. Calls `_build_mulan()` / `_build()` synchronously so joints exist before the AnimationPlayer tries to drive them.
3. Sets form and pose, copies `_target` → `_current`, and calls `_apply()`.
4. Populates the `MotionAnim` library with all pose and motion resources, sets `rig._anim_driven = true`, and plays the current pose animation.

## Adding Content

### New pose

1. Duplicate an existing `.tres` in `resources/poses/mulan/` (or `stickman/`).
2. Rename it, set `resource_name` to the pose id, and edit its keyframes in the Animation panel.
3. The pose appears automatically in `MULAN_POSES` / `POSES` and in the preview's Animation panel.

### New move

1. Create or duplicate a `MoveDef` `.tres` in `resources/moves/mulan/` (or `swordsman/`).
2. Add the move's id to `MulanMoves.MOVE_IDS` (or `Skills.MOVE_IDS`) in the corresponding GDScript file.
3. The move is loaded automatically at startup.

### New motion

1. Duplicate an existing `MotionDef` `.tres` in `resources/moves/mulan/` (e.g. `leap_slash.tres`).
2. Set `resource_name` to the motion id, edit keyframes in the Animation panel, and tune `impact_u`.
3. Point the `MoveDef`s that should use it at that `resource_name` via their `anim` field; `MulanRig._load_motion_clips()` auto-discovers every `MotionDef` in the directory.

### New hero

1. Create a `HeroDef` resource with `kit_script` and `rig_script` in `resources/heroes/`.
2. `HeroCatalog` auto-discovers every `HeroDef` in that directory (ordered by id); `hero_roster.tres` only holds `default_id`.
3. The hero appears in `PauseMenu` and `HeroShowcase` automatically.

## Testing

```bash
godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd
```

Editor validation (exit 124 is expected from the timeout):

```bash
godot --headless --fixed-fps 60 --editor --path . --quit
```

Grep for `SCRIPT ERROR|ERROR:|Parse Error` to confirm clean output.
