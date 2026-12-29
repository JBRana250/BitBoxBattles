# Phase 4 — ECA foundation & fighter state machine

## Structure

Following the Event → Action → Condition hierarchy:

- `EcaEvent` (`eca/data/eca_event.gd`): owns `event_id`, `enabled`, `origin` (`BUILT_IN` / `CUSTOM`), `priority`, and `actions: Array[EcaAction]`.
- `EcaAction` (`eca/data/eca_action.gd`): owns `action_id`, `enabled`, `conditions: Array[EcaCondition]`, and post-death safety via `allows_post_death()`.
- `EcaCondition` (`eca/data/eca_condition.gd`): pure predicate evaluated against typed `EcaContext`.

## Included

- **ECA core**:
  - `eca/data/eca_context.gd`: Typed live and post-death snapshot execution context.
  - `eca/events/eca_trigger_event.gd`: `BATTLE_START`, `COLLISION`, `DAMAGE_TAKEN`, `DEATH`.
  - `eca/events/eca_repeating_timer_event.gd`: Fixed-interval repeating timer event.
  - `eca/conditions/eca_state_condition.gd`: Checks fighter `ACTIVE` / `INACTIVE` state.
  - `eca/conditions/eca_health_condition.gd`: Flat or ratio HP comparison (supports post-death snapshot).
  - `eca/actions/eca_accel_dash_action.gd`: Accelerates along current velocity (with `max_speed` cap).
  - `eca/actions/eca_enemy_dash_action.gd`: Changes velocity toward (positive) or away from (negative) closest alive enemy.
  - `eca/actions/eca_contact_attack_action.gd`: Routes built-in contact attack through `FighterCollisionComponent`.
  - `eca/actions/eca_damage_action.gd`, `eca_heal_action.gd`, `eca_impulse_action.gd`, `eca_queue_delete_action.gd`, `eca_post_death_pulse_action.gd`.
  - `eca/eca_event_validator.gd`: Release-safe validation for `Event -> Action -> Condition` graphs.
  - `eca/eca_built_in_events.gd`: Default built-in `COLLISION` and `DEATH` events (`BUILT_IN` origin runs before `CUSTOM`).
  - `eca/eca_executor.gd`: Deterministic ordering, condition evaluation, post-death gating, and reentrancy guard (`MAX_EXECUTION_DEPTH = 8`).
  - `eca/eca_runner_component.gd`: Per-fighter runtime owner managing repeating timers, signal subscriptions, and cleanup.
- **State machine & hitbox-fitted appearance**:
  - `fighter/Components/FighterStateMachine/fighter_state_machine_component.gd`: `ACTIVE` when contact damage is off cooldown, `INACTIVE` when on cooldown.
  - `fighter/Components/FighterAppearance/fighter_appearance_component.gd`: Switches `appearance_texture` (idle) and `inactive_texture` (thinking) on state changes, and uniformly scales + centers sprites so opaque pixels remain inside the `CircleShape2D` hitbox.
- **Fighters**:
  - `fighter/profiles/past_bot.tres`: 0.0s cooldown (always `ACTIVE`), low damage (`6`), aggressive rushdown with a repeating timer event holding one `EcaAccelDashAction`.
  - `fighter/profiles/future_bot.tres`: 4.0s cooldown, high damage (`38`), calm tactical fighter with a repeating timer event holding two conditional `EcaEnemyDashAction`s (positive when `ACTIVE`, negative when `INACTIVE`).
- **Tests**:
  - `tests/eca_test_suite.gd`: 10 deterministic Phase 4 tests aggregated into `BattleTestSuite.run_all()` (19 total checks).

## Verification status

Note: Godot is not installed in the creation environment, so GDScript files, scenes, and `.tres` resources were statically verified for structure, references, and conventions. Run `scenes/battle_demo.tscn` (F5) and `tests/run_tests.tscn` (F6) locally in Godot 4.8 to confirm runtime behavior and physics tuning.
