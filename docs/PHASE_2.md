# Phase 2 — Fighter foundation

## Included

- `fighter/fighter.tscn` is the editor-composed `RigidBody2D` fighter scene.
- `fighter/data/fighter_profile.gd` is saved configuration only. It contains no spawn transform or mutable battle health.
- `fighter/data/fighter_runtime_state.gd` creates a new mutable runtime Resource for each fighter instance.
- `Components/FighterHealth` owns health operations and emits one death notification.
- `Components/FighterCollision` owns body-entered contact handling, contact damage, knockback and a per-fighter cooldown.
- `Components/FighterDeath` owns the fighter death lifecycle: disabling collision, emitting the death event and queueing the fighter for deletion.
- `fighter/profiles/` contains two example profiles; textures are shared immutable references.
- `scenes/fighter_demo.tscn` places two Fighter instances with separate profiles, transforms and initial velocities.

## Ownership and lifecycle

Each Fighter calls `FighterRuntimeState.create_from_profile()` during initialization. Runtime state is never written back to its profile. Position, rotation and initial velocity belong to the Fighter scene instance, not the profile. The health component owns health changes and emits a single death notification. The death component consumes that notification through a signal connection serialized in `fighter.tscn`, and owns collision shutdown, the `fighter_died` event and fighter deletion. The fighter scene also serializes the rigid body `body_entered` connection to the collision component, so both component subscriptions are visible and ready in the editor. The Fighter script keeps initialization high-level: it validates dependencies, initializes sub-components, then applies profile-derived properties. These stages are separated into named helpers and grouped with editor regions. Collision cooldown timers are children of their owning fighter, so they cannot leak across fighters.

## Editor verification

1. Open `project.godot` in Godot 4.8 and run the main scene.
2. Confirm the two fighters move together, collide, lose health, and are eventually removed when health reaches zero.
3. Open `scenes/fighter_demo.tscn`. Change one instance's profile, position, rotation or velocity and confirm these are scene-instance settings rather than profile fields.
4. Run `tests/run_tests.tscn`. The tests cover independent runtime state, saved-profile immutability, health bounds and single death notification.
5. Duplicate a Fighter instance and assign another profile. Confirm the duplicate has independent runtime health and cooldown state.

## Deliberate limits

No AI, player input, ECA, battle manager, death effects, hitstop, animation state machine, persistence, or fighter-creator integration is included. Those belong to later roadmap phases. The example collision response is intentionally small: contact damage plus a central impulse.

## Verification status

The implementation has been statically reviewed and packaged. Godot runtime/editor verification must be performed by the user because the creation environment does not have a Godot executable. Do not mark Phase 2 complete in the roadmap until the editor checks pass.
