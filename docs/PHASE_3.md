# Phase 3 — Battle infrastructure

## Included

- `battle/data/fighter_spawn_entry.gd`: Immutable spawn entry pairing a saved `FighterProfile` with arena position, rotation and initial velocity.
- `battle/data/fighter_death_snapshot.gd`: Immutable surviving snapshot captured from a `Fighter` before `queue_free()`.
- `battle/data/battle_result.gd`: Terminal outcome object (`VICTORY`, `DRAW`, `CANCELLED`) with winner info and eliminated snapshots.
- `battle/bus/battle_event_bus.gd`: Battle-scoped `Resource` event bus with explicit `clear_all_connections()` teardown (no autoloads).
- `battle/arena/battle_arena.gd` and `battle/battle_arena.tscn`: `@tool` walled arena rendering floor, dashed divider, center circle, border walls and high-bounce `PhysicsMaterial`, separating `Fighters` and `Effects` containers.
- `battle/spawning/battle_fighter_spawner.gd`: Validated runtime instantiation from `FighterSpawnEntry` configs with energetic arena speed floor.
- `battle/effects/battle_effect_host.gd` and `battle/effects/post_death_pulse_effect.gd`: Surviving double-ring post-death pulse owned by the arena and driven exclusively by `FighterDeathSnapshot`.
- `battle/battle_lifecycle.gd`: State machine (`IDLE` → `RUNNING` → `ENDED` → `CLEANED_UP`), explicit per-fighter subscription tracking, pause support, KO snapshot testing, deterministic death ordering and victory/draw evaluation.
- `battle/battle_controller.gd`: Top-level battle coordinator owning a per-battle `BattleEventBus` so separate battles never share mutable state.
- `battle/ui/battle_panel.gd` and `battle/ui/battle_panel.tscn`: Reusable panel hosting an isolated `SubViewport` (`own_world_2d = true`) with auto-fit `Camera2D`, Start/Rematch, Pause/Resume, KO Test and Clean controls, plus victory/draw and cleaned-up overlays.
- `battle/ui/battle_event_log_panel.gd`: Live color-coded `BattleEventBus` log panel with explicit disconnect cleanup and active listener count.
- `battle/Components/FighterSideHud/fighter_side_hud.gd` and `battle/Components/FighterSideHud/fighter_side_hud.tscn`: `@tool` `Node2D` side HUD placed inside the `SubViewport` on the left and right sides of the arena, displaying sprite, profile stats, live HP bar/readout, and KO state via explicit `BattleEventBus` subscriptions.
- `battle/ui/test_suite_panel.gd`: Debug-only panel dynamically loading `res://tests/battle_test_suite.gd` so release exports exclude `tests/` cleanly.
- `battle/ui/battle_demo_view.gd` and `scenes/battle_demo.tscn`: Full 1280×720 Phase 3 demo scene with header bar, Dual Arenas toggle, event log and live test runner.
- `fighter/Components/FighterHitFlash/fighter_hit_flash_component.gd`: Brief white flash overlay wired to `FighterHealthComponent.damaged`.
- `fighter/Components/FighterHealth/fighter_health_component.gd`: Headless health mutation and signal emitter (`health_changed`, `damaged`, `died`); UI display lives in `FighterSideHud`.
- `tests/battle_test_suite.gd` and `tests/test_runner.gd`: Shared deterministic Phase 2 & 3 tests (9 checks including parallel battle isolation and side HUD lifecycle).

## Death ordering

1. `FighterHealthComponent` emits `damaged` (triggering `FighterHitFlashComponent`) and `died` once when health reaches zero.
2. `FighterDeathComponent` disables collisions, defers body freeze, captures `FighterDeathSnapshot` (including profile accent color), emits `death_snapshot_ready(snapshot)` and `fighter_died(fighter)`, then queues deletion with `queue_free()`.
3. `BattleLifecycle` disconnects that fighter's listeners, removes it from the active roster, records the snapshot, emits `event_bus.fighter_died(snapshot)` (starting `BattleEffectHost`'s surviving double-ring post-death pulse), and then evaluates `VICTORY` / `DRAW`.

## Verification status

Open `project.godot` in Godot 4.8 and run `scenes/battle_demo.tscn` (F5) and `tests/run_tests.tscn` (F6). Note: the creation environment does not include a Godot executable, so editor/runtime checks should be confirmed locally.
