# BitBoxBattles — Development Roadmap

## Approach

Rebuild incrementally in a new project, using the original as a reference. Preserve working mechanics where useful, not necessarily their implementation. Each module should have a small scope, tests, an editor-visible demonstration where appropriate, and an acceptance check before the next module. The phases below are ordered milestones, not a requirement to implement every feature up front.

## 1\. Foundation

* Create the Godot project, feature-based folders, version control and export presets.
* Add AGENTS.md, logging and release-safe validation conventions.
* Establish a test harness and debug/release separation; verify release export excludes tests.
* Define resource ownership, dependency injection and signal lifecycle conventions.

**Done when:** A minimal scene runs, a test runs in debug, and a release export excludes test assets and code.

## 2\. Fighter foundation

* Build an editor-first Fighter scene with focused components.
* Define saved profile data and explicit per-fighter runtime resource creation.
* Implement basic physics, collision, health, appearance and lifecycle.
* Keep spawn-specific position and rotation separate from saved profiles.

**Implementation prepared:** See `docs/PHASE\\\_2.md`. Editor/runtime acceptance is pending user verification; do not treat this phase as complete until the checks pass.

**Done when:** Two manually configured fighters can interact; changing one fighter's runtime state does not affect the other or its saved profile.

## 3\. Battle infrastructure

* Create arena, spawning, battle-scoped event bus and battle lifecycle.
* Implement battle start, victory, reset and cleanup.
* Define death ordering and a safe mechanism for effects that continue after fighter deletion.

**Implementation prepared:** See `docs/PHASE_3.md`. Godot editor/runtime acceptance is pending local verification; do not treat this phase as complete until the checks pass.

**Done when:** Battles can run repeatedly without stale state or subscriptions, and separate battles do not share mutable state accidentally.

## 4\. ECA foundation

* Define event, condition and action resources plus typed execution context.
* Implement execution, validation, subscription and cleanup.
* Start with battle start, collision, damage and death events; health checks, damage, healing, impulse and queued deletion actions.
* Express suitable built-in behaviour as ECA and define ordering between built-in and custom behaviour.
* Define how post-death actions receive a safe snapshot or surviving context.

**Done when:** A fighter's behaviour can be configured without fighter-specific code; tests cover ordering, invalid graphs, reentrancy and deletion.

## 5\. Fighter configuration

* Define stats, appearance and ECA behaviour configuration.
* Build profile validation and runtime creation from configuration.
* Establish how ECA components and stats determine fighter identity.

**Done when:** Different fighters can be assembled from configuration and produce distinct, repeatable behaviour.

## 6\. Persistence and user assets

* Implement profile serialization to JSON-compatible data and reconstruction into resources.
* Implement per-profile safe saves, load validation and format versioning.
* Import and store user images and audio separately with stable IDs and an asset repository.
* Handle missing assets, invalid files and failed writes without destroying existing saves.

**Done when:** Profiles round-trip correctly, user assets resolve after restart, and failure tests preserve existing data.

## 7\. Fighter creator

* Build appearance and stat editing, then the ECA graph editor.
* Separate graph data from visual nodes; validate connections and compile to runtime definitions.
* Support flexible player-authored graphs within explicit system constraints.
* Integrate save, load and battle preview.

**Done when:** A player can create, save, load and battle with a custom fighter entirely through the UI.

## 8\. Presentation and polish

* Add health displays, damage feedback, audio, effects and animation.
* Build navigation, battle results and clear validation feedback.
* Migrate original assets incrementally as needed.

**Done when:** The core create–battle–review loop is understandable and playable.

## 9\. Expansion and maintenance

* Add more events, conditions, actions, arenas and mechanics incrementally.
* Profile performance and address measured bottlenecks.
* Expand regression coverage and verify debug/release export separation.

## Testing strategy

Use practical TDD for deterministic rules, serialization, resource isolation, ECA ordering and bug fixes: write a failing test, implement the smallest change, then refactor. For physics, scene wiring and UI, use small exploratory scenes and integration or smoke tests; avoid brittle tests of exact physics trajectories. Test release exports separately to verify runtime validation and test exclusion.

## Module completion checklist

* Scope and public interfaces agreed.
* Scene dependencies and resource ownership explicit.
* Relevant automated tests pass; manual checks documented.
* Error paths and cleanup verified.
* Debug and release behaviour checked where relevant.
* Roadmap updated with discoveries before starting the next module.

