# Foundation usage

Open project.godot in Godot 4.8. F5 runs the Phase 2 fighter demonstration; `foundation.tscn` remains available as the original foundation smoke scene. The original project is not modified or included.

## Tests

Run `tests/run_tests.tscn` with F6, or from the project directory:

```
godot --headless --path . res://tests/run_tests.tscn
```

The runner exits with 0 on success and 1 on failure. This initial smoke test covers a valid dependency. Add focused tests as modules are implemented. Expected-error tests should be isolated or explicitly account for engine error output.

## Logging and validation

Use ProjectLog.info/warning/error with a subsystem name and contextual message. At initialization, call RequiredDependency.validate and return early on false; callers must not use an uninitialized component. Validation is ordinary runtime code, not assert-only. No global autoload is required.

## Export

Install matching Godot export templates, then use the Windows Desktop preset. Tests are excluded by the preset's file filters. After exporting, inspect the PCK or exported project to confirm no tests/ paths are present; also run the release executable. This verification requires Godot and export templates and has not yet been performed in the creation environment. Repeat for any new export preset. Debug tests remain available in the editor and debug project.

## Ownership and signals

Inject dependencies using exported references for editor-owned objects and explicit initialization for runtime-owned objects. Runtime resources must be created per owner unless intentionally shared. Disconnect subscriptions when their lifetime ends; do not depend on a freed node for post-death effects. See AGENTS.md for the full rules.
