# Phase 7 — Presentation & Polish

## Implemented Scope

1. **White Hit Spark Sprite Sheets (`assets/vfx/`)**:
   - Generated `hit_white_spark.png` (from `hit_yellow_spark.png`) and `hit_white_spark2.png` (from `hit_yellow_spark2.png`) at original 4096×4096 4×4 RGBA resolution with preserved alpha masks so any `modulate` color tints cleanly.
2. **Animated Hit Spark VFX (`battle/effects/`)**:
   - `hit_spark_effect.gd` + `hit_spark_effect.tscn`: Plays both 4×4 white spark sheets skipping empty leading frames (`start_frame` `2` and `1`), defaults `spark_color` alpha to `0.5` (50% transparent), supports runtime color modulation, emits `finished` and frees itself cleanly.
   - Wired into `BattleEffectHost` via `BattleEventBus.hit_spark_requested`.
3. **ECA Hit Spark Trigger (`eca/`)**:
   - Added `EcaHitSparkAction` (`use_owner_fighter_color`, `spark_color`, `opacity`, `scale_multiplier`, `scale_with_damage`, `reference_damage`, `min_damage_scale`, `max_damage_scale`, `require_damage_dealt`) and extended `EcaContext` with `contact_point`, `contact_normal`, `has_contact_point`, `impact_speed`, `is_wall_contact`, `last_damage_dealt` and `last_knockback_applied`.
   - `EcaContactAttackAction` and `EcaDamageAction` record applied damage on `EcaContext.last_damage_dealt` so built-in `COLLISION` emits the hit spark tinted to the attacking fighter's `fighter_color` at 50% opacity, scaled by `clampf(sqrt(damage / reference_damage), min_damage_scale, max_damage_scale)` at the exact point of contact only when damage is actually dealt.
4. **Collision-Normal Squash & Stretch (`fighter/Components/FighterSquashStretch/`)**:
   - `fighter_squash_stretch_component.gd`: Added to `fighter/fighter.tscn`. Manipulates `Sprite2D.scale` relative to `FighterAppearanceComponent`'s fitted base scale (synced via `base_scale_changed`) using volume-preserving squash along the collision normal and smooth exponential recovery.
   - `Fighter._integrate_forces()` captures exact `PhysicsDirectBodyState2D` contact point, normal and relative impact speed into `FighterCollisionComponent`.
5. **Placeholder Battle SFX via ECA (`audio/sfx/`, `battle/audio/`)**:
   - Synthesized `collision.wav`, `hit.wav` and `big_hit.wav` (16-bit PCM, 44.1 kHz mono).
   - Added `BattleSfxHost` (pooled `AudioStreamPlayer`s, wired into `BattleController` and `battle_panel.tscn`) listening to `BattleEventBus.sfx_requested`.
   - Added `EcaPlaySfxAction` (`ANY`, `NO_DAMAGE_ONLY`, `NORMAL_HIT_ONLY`, `BIG_HIT_ONLY`, `big_hit_threshold = 20`) to built-in `COLLISION` and `WALL_COLLISION` events.
6. **Placeholder UI SFX (`audio/ui/`)**:
   - Synthesized `ui_click.wav`, `ui_confirm.wav`, `ui_back.wav` and `ui_hover.wav`.
   - Added reusable non-autoload `UiSfxPlayer` attached to `title_screen.tscn`, `sandbox.tscn`, `fighter_creator.tscn` and `asset_gallery.tscn`, automatically disconnecting all listeners on exit.
7. **Arena Wall Glow Segment via ECA (`battle/effects/wall_glow_effect.*`, `assets/vfx/wall_glow.svg`)**:
   - Added `WALL_COLLISION` to `EcaEvent.EventType` and `EcaTriggerEvent.TriggerKind`, marked `BattleArena/Walls` with group `arena_walls`, added `EcaWallGlowAction` (`use_owner_fighter_color = true`) and built-in `built_in_wall_collision` event that subtly lights up the collided wall section in the corresponding fighter's `fighter_color` (fading inward into the arena) plus soft collision SFX.
8. **Fighter Color, Killer Death Pulse, Speed Trail, Hitstop & Damage Variance**:
   - Renamed `FighterProfile.health_bar_color` (and runtime/serializer/inspector equivalents) to `fighter_color`, keeping a read fallback for legacy `"health_bar_color"` JSON saves.
   - Tracked the last attacker's `fighter_color` and ID on `FighterHealthComponent` / `FighterDeathSnapshot` so `PostDeathPulseEffect` modulates to the color of the fighter that dealt the finishing blow.
   - Added `EcaSpeedCondition` and `EcaSpeedTrailAction` with `SpeedTrailEffect` (rendered behind fighters and above the floor) triggered by built-in `built_in_speed_trail` repeating timer when speed exceeds threshold, scaling opacity, duration and scale with speed.
   - Added `EcaHitstopAction` and battle-scoped `BattleHitstopHost` scaling freeze duration by both damage dealt and knockback applied, always restoring `Engine.time_scale = 1.0` on pause, cleanup or exit.
   - Added `damage_variance` (`0.15` default, `±15%`) on `FighterProfile` / `FighterRuntimeState` (and optional `damage_variance` on `EcaDamageAction`) so battle outcomes vary naturally.
9. **Serialization, Creator Catalog & Tests**:
   - Extended `EcaJsonSerializer`, `EcaNodeCatalog` and `EcaGraphNodeView` for `WALL_COLLISION`, `EcaHitSparkAction`, `EcaWallGlowAction`, `EcaSpeedTrailAction`, `EcaHitstopAction`, `EcaSpeedCondition`, `EcaPlaySfxAction` and `damage_variance`.
   - Expanded `tests/presentation_test_suite.gd` (11 deterministic tests) aggregated into `BattleTestSuite.run_all()`.

## Verification Status

Godot is not installed in this container, so scripts, scenes, node paths, signal cleanups, static typing, tab indentation, asset dimensions, and WAV headers were verified statically. Open the project in Godot 4.8 to generate `.import`/`.uid` files, then run `scenes/title_screen.tscn` (F5) and `tests/run_tests.tscn` (F6) to verify live audio/VFX/squash-stretch and all tests.
