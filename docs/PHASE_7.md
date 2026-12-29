# Phase 7 — Presentation & Polish

## Implemented Scope

1. **White Hit Spark Sprite Sheets (`assets/vfx/`)**:
   - Generated `hit_white_spark.png` (from `hit_yellow_spark.png`) and `hit_white_spark2.png` (from `hit_yellow_spark2.png`) at original 4096×4096 4×4 RGBA resolution with preserved alpha masks so any `modulate` color tints cleanly.
2. **Animated Hit Spark VFX (`battle/effects/`)**:
   - `hit_spark_effect.gd` + `hit_spark_effect.tscn`: Plays both 4×4 white spark sheets skipping empty leading frames (`start_frame` `2` and `1`), defaults `spark_color` to red (`Color(1.0, 0.2, 0.2, 1.0)`), supports runtime color modulation, emits `finished` and frees itself cleanly.
   - Wired into `BattleEffectHost` via `BattleEventBus.hit_spark_requested`.
3. **ECA Hit Spark Trigger (`eca/`)**:
   - Added `EcaHitSparkAction` (`spark_color`, `scale_multiplier`, `require_damage_dealt`) and extended `EcaContext` with `contact_point`, `contact_normal`, `has_contact_point`, `impact_speed`, `is_wall_contact` and `last_damage_dealt`.
   - `EcaContactAttackAction` and `EcaDamageAction` record applied damage on `EcaContext.last_damage_dealt` so built-in `COLLISION` emits the red hit spark at the exact point of contact only when damage is actually dealt.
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
7. **Arena Wall Dust Particles via ECA (`battle/effects/wall_dust_effect.*`)**:
   - Added `WALL_COLLISION` to `EcaEvent.EventType` and `EcaTriggerEvent.TriggerKind`, marked `BattleArena/Walls` with group `arena_walls`, added `EcaWallDustAction` and built-in `built_in_wall_collision` event emitting subtle one-shot `CPUParticles2D` dust puffs along the inward wall normal plus soft collision SFX.
8. **Serialization, Creator Catalog & Tests**:
   - Extended `EcaJsonSerializer`, `EcaNodeCatalog` and `EcaGraphNodeView` for `WALL_COLLISION`, `EcaHitSparkAction` (with color picker), `EcaWallDustAction` and `EcaPlaySfxAction`.
   - Added `tests/presentation_test_suite.gd` (7 deterministic tests) aggregated into `BattleTestSuite.run_all()`.

## Verification Status

Godot is not installed in this container, so scripts, scenes, node paths, signal cleanups, static typing, tab indentation, asset dimensions, and WAV headers were verified statically. Open the project in Godot 4.8 to generate `.import`/`.uid` files, then run `scenes/title_screen.tscn` (F5) and `tests/run_tests.tscn` (F6) to verify live audio/VFX/squash-stretch and all tests.
