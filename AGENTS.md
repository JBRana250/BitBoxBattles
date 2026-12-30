# BitBoxBattles — Agent Guidelines

## Documentation

* Always consult the documentation in `docs/` before designing or implementing features.
* In particular, adhere closely to `docs/ROADMAP.md` for project scope, vision, milestone definitions, core gameplay loops, and design constraints.
* When adding or updating system specifications and architectural plans, keep `docs/` synchronized and up-to-date.

## Project direction

* Build BitBoxBattles around the hybrid vision outlined in `docs/ROADMAP.md`: an incremental Barracks management loop combined with a physics-based auto-battler roguelike (Simulation Mode).
* Focus implementation strictly on active milestone goals (M1: Barracks & Incremental Base, followed by M2 and M3). Deliver small, testable modules without speculative early implementation of later phases.
* Preserve and migrate useful gameplay, systems, and assets from the original BitBoxBattles as needed; backward compatibility is not required.
* Discuss significant architectural changes before implementation; modify dependent systems when necessary, but avoid unrelated refactors.
* Do not create any additional files other than what is asked (for example, do not create files for a web preview).

## Architecture

* Prefer composition over inheritance. Use inheritance only for shared contracts or genuinely interchangeable implementations.
* Organise by feature. Place reusable scene components in `Components/<Name>/` with their script, scene and associated resources.
* Prefer editor-first `.tscn` composition and exported dependencies. Instantiate nodes at runtime only when their existence depends on runtime data.
* Use explicit `init()` or creation functions for runtime dependencies. Avoid reaching through `owner` or parents to find unrelated systems.
* Use specific component and service names; reserve managers for genuine coordination. Use `RefCounted` for non-tree helpers.
* Direct references for tightly coupled collaborators; signals for loosely coupled notifications. Scope event buses to their subsystem or battle; inject shared bus resources. Avoid unnecessary autoloads.
* Define subscription and cleanup lifecycles; do not leave orphaned connections.

## Resources and ownership

* Resources may hold configuration or mutable runtime state. Make ownership and sharing explicit.
* Create independent runtime state for each fighter from its saved profile. Never mutate saved profiles during battle or accidentally share mutable nested resources.
* Prefer explicit runtime creation over assuming a deep duplicate isolates every nested object. Intentionally shared services, such as a battle bus, remain shared within their scope.
* Resources should not depend on scene-tree nodes without a documented reason.

## Fighters and ECA

* Fighter identity comes from stats and ECA components, not a subclass per fighter.
* Keep fundamental behaviour common to all fighters. Where practical, express built-in behaviour through ECA so custom behaviours can integrate with it.
* Support player-authored graphs as freely as is reasonable within the game systems; validate connections and execution safely.
* Define event timing, ordering, context lifetime and cleanup explicitly. Death may trigger ECA before queued deletion; post-deletion behaviour must use surviving context or a surviving owner, not a freed node.
* Separate event/condition/action definitions from runtime execution where useful. Prefer typed execution context over string-keyed dictionaries.

## GDScript

* Always include a high-level comment at the top of each script about the responsibilities that each script holds
* Use code regions (#region, #endregion) to communicate what code blocks do at a high level
* Each script should only have maximum 2 responsibilities, if it turns out it has more then refactor by extracting responsibility onto other components / helper components
* Static typing by default: type variables, parameters and return values; use typed collections where practical.
* Avoid unnecessary `Variant` and unstructured dictionaries; use dedicated classes when clearer.
* Indent with tabs. Keep responsibilities focused and public interfaces explicit.

## Validation and logging

* Validate required dependencies and data at initialization boundaries. Report meaningful errors with subsystem and object context.
* Required validation must work in release builds; do not rely solely on assertions or silently continue with invalid state.
* Fail safely and predictably; distinguish optional dependencies from required ones.

## Persistence

* Store profiles as JSON-compatible primitives, arrays and dictionaries only; reconstruct resources on load.
* Store user images and audio separately, referenced by stable IDs rather than absolute paths.
* Separate serialization, profile file access and user asset storage. Validate paths and data; use safe replacement rather than deleting all saves before writing.
* Backward compatibility is not currently required; include a format version to support future changes.

## Testing and workflow

* Build automated tests alongside each module. Use practical TDD for stable logic and regression cases; use exploratory implementation and integration tests for uncertain editor/physics behaviour.
* Cover resource isolation, JSON round trips, ECA execution and ordering, lifecycle, validation and signal cleanup.
* Include tests in debug builds; exclude test code and assets from release exports. Verify release exports rather than assuming debug guards strip files.
* Run relevant tests after changes; report failures and anything not verified. Keep original assets intact in the reference project and migrate incrementally.

