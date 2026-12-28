# Phase 5 — Fighter Creator & Base Game Flow

## Structure

Following the separation of graph data, compilation, storage and editor UI:

- **Graph model & compiler (`fighter_creator/graph/`)**:
  - `eca_node_definition.gd`: Pure `Resource` representing one node (`node_id`, `category`, `kind`, `position_offset`, `eca_resource`).
  - `eca_graph_connection.gd`: Typed edge (`from_node_id`, `from_port`, `to_node_id`, `to_port`) using port index `0` for the single slot port and port types `0` (`Action Flow`) / `1` (`Condition Gate`) for `GraphEdit` compatibility.
  - `eca_graph_data.gd`: Serializable graph container kept strictly separate from visual `GraphNode`s.
  - `eca_node_catalog.gd`: Registry of all 5 event kinds, 8 action kinds and 2 condition kinds with factory creation and resource-to-kind inference.
  - `eca_graph_compiler.gd`: Connection validator, deterministic vertical-order compiler (`EcaGraphData -> Array[EcaEvent]`), decompiler (`Array[EcaEvent] -> EcaGraphData`) and auto-layout.
- **Storage (`fighter_creator/storage/`)**:
  - `fighter_profile_store.gd`: Lists built-in (`res://fighter/profiles/`) and custom (`user://fighters/`) profiles, safely writes `.tres` files via temp-file replacement, and stores companion graph layouts under `user://fighters/graphs/`.
- **Components (`fighter_creator/Components/`)**:
  - `EcaGraphNodeView/eca_graph_node_view.gd`: Native Godot `GraphNode` rendering typed inline controls for every ECA Event, Action and Condition property.
  - `EcaGraphWorkspace/eca_graph_workspace.{gd,tscn}`: Toolbar (`+ Event`, `+ Action`, `+ Condition`, `Arrange`, `Validate`, `Clear`), native `GraphEdit`, and live validation status bar.
  - `FighterProfileInspector/fighter_profile_inspector.{gd,tscn}`: Editable form for every non-ECA `FighterProfile` field (ID, name, max HP, mass, contact damage, knockback, cooldown, accent color, health bar color, idle/inactive textures with built-in picker, disk browse and previews).
- **Screens & game flow (`scenes/`, `fighter_creator/`, `battle/ui/`)**:
  - `scenes/title_screen.{gd,tscn}`: Minimalistic entry screen linking to `Sandbox`, `Fighter Creator` and `Quit` (now `run/main_scene` in `project.godot`).
  - `scenes/sandbox.tscn` + `battle/ui/sandbox_view.gd`: Renamed from `scenes/battle_demo.tscn` / `battle_demo_view.gd`. Adds `< Title`, `Fighter Creator`, and Left/Right fighter `OptionButton` pickers listing built-in and player-saved fighters.
  - `scenes/fighter_creator.tscn` + `fighter_creator/fighter_creator_view.gd`: Wires profile CRUD, inspector, `GraphEdit` workspace, and a live embedded `BattlePanel` preview drawer.
- **Tests (`tests/`)**:
  - `fighter_creator_test_suite.gd`: 6 deterministic tests covering graph compile & vertical ordering, synthetic test graph round trips, invalid wiring & post-death safety, compiled resource isolation, and `FighterProfileStore` save/load/delete/discovery. Aggregated into `BattleTestSuite.run_all()` (25 total checks).

## Verification status

Note: Godot is not installed in the creation environment, so all new and modified `.gd` scripts, `.tscn` scenes, and references were statically verified for syntax, typing, tabs, node paths, signal cleanup, and `AGENTS.md` compliance. Run `scenes/title_screen.tscn` (F5) and `tests/run_tests.tscn` (F6) locally in Godot 4.8 to confirm runtime behavior and layout.
