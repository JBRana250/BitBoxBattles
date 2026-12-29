# Phase 6 — Persistence & User Assets

## Structure

Following strict separation of safe file I/O, JSON serialization, profile storage, user asset management and minimalistic UI:

- **Persistence (`persistence/`)**:
  - `safe_file_io.gd`: Validates relative/storage paths (blocking traversal, absolute/backslash paths and control chars), reads files safely, and performs atomic temp-file + backup-rename writes so failed writes never destroy existing saves.
  - `user_asset_record.gd`: Typed metadata model (`asset_id`, `display_name`, `kind`, `relative_path`, `extension`, `byte_size`, `created_unix`) with validation and JSON dictionary conversion.
  - `user_asset_repository.gd`: Manages `user://assets/` (`images/`, `audio/`, versioned `manifest.json`), validates image/audio payloads from raw bytes before importing, assigns stable IDs, protects corrupt manifests, and resolves IDs into `Texture2D` (PNG, JPG, WebP, SVG) and `AudioStream` (WAV, OGG, MP3).
  - `eca_json_serializer.gd`: Serializes and validates the full `EcaEvent -> EcaAction -> EcaCondition` hierarchy (all 5 event types, 8 actions, 2 conditions, `Vector2` values and enums) using JSON primitives only.
  - `eca_graph_json_serializer.gd`: Versioned JSON serializer/validator for Fighter Creator `EcaGraphData` layouts.
  - `fighter_profile_json_serializer.gd`: Versioned JSON serializer/validator for `FighterProfile` referencing user images strictly by stable asset ID (never OS absolute paths), with graceful fallback texture + missing-asset warnings when an asset is missing.
- **Profile model & storage**:
  - `fighter/data/fighter_profile.gd`: Added optional `appearance_asset_id` and `inactive_asset_id`.
  - `fighter_creator/storage/fighter_profile_store.gd`: Migrated custom profiles and companion graphs to `.json` (`user://fighters/<id>.json` and `user://fighters/graphs/<id>.json`) while preserving built-in `.tres` discovery.
- **Minimalistic User Asset Gallery UI**:
  - `fighter_creator/Components/AssetGalleryItem/asset_gallery_item.{gd,tscn}`: Card showing image thumbnail or audio badge, format/size metadata, optional `Use` button, `Play/Stop` audio preview button, and `Delete` button.
  - `fighter_creator/Components/AssetGalleryPanel/asset_gallery_panel.{gd,tscn}`: Filterable (`All`, `Images`, `Audio`) `HFlowContainer` card grid with `+ Image`, `+ Audio`, `Refresh`, embedded `AudioStreamPlayer` preview, empty-state hint and status bar.
  - `fighter_creator/asset_gallery_view.gd` + `scenes/asset_gallery.tscn`: Standalone screen linked from the Title Screen (`Asset Gallery` button).
  - `fighter_creator/Components/FighterProfileInspector/fighter_profile_inspector.gd`: Lists imported user images right in Idle/Inactive dropdowns (`[User]`), imports disk-browsed images straight into `UserAssetRepository` so only stable IDs are saved, and emits `assets_imported`.
  - `fighter_creator/fighter_creator_view.gd` + `scenes/fighter_creator.tscn`: Added `Assets` header button opening an in-place dark modal overlay of `AssetGalleryPanel` without losing unsaved edits, plus missing-asset warning display on load.
- **Tests (`tests/`)**:
  - `persistence_test_suite.gd`: 11 deterministic tests covering profile JSON round trip, stable asset IDs (no absolute paths), graph JSON round trip, asset repository import/restart/resolve/delete, missing asset fallback, invalid JSON/version rejection, failed-save preservation, invalid asset import preserving manifest, reconstruction isolation, path traversal guards, and gallery item signal cleanup. Aggregated into `BattleTestSuite.run_all()` (36 total checks).

## Verification status

Note: Godot is not installed in this environment, so all new and modified `.gd` scripts, `.tscn` scenes, node paths, signal cleanups, typing, tab indentation, and `AGENTS.md` compliance were verified statically. Run `scenes/title_screen.tscn` (F5) and `tests/run_tests.tscn` (F6) locally in Godot 4.8 to verify runtime behavior, audio decoding, and layout.
