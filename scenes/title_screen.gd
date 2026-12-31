class_name TitleScreen
extends Control
## Minimalistic entry screen linking to the Sandbox arena and Fighter Creator scenes.

#region Constants
const PLAY_SCENE_PATH: String = "res://scenes/incremental.tscn"
const SANDBOX_SCENE_PATH: String = "res://scenes/sandbox.tscn"
const FIGHTER_CREATOR_SCENE_PATH: String = "res://scenes/fighter_creator.tscn"
const ASSET_GALLERY_SCENE_PATH: String = "res://scenes/asset_gallery.tscn"
#endregion

#region Properties
@export_group("Scene References")
@export var play_button: Button
@export var sandbox_button: Button
@export var fighter_creator_button: Button
@export var asset_gallery_button: Button
@export var quit_button: Button
#endregion

#region Lifecycle
func _ready() -> void:
	if not _validate_dependencies():
		return
	play_button.pressed.connect(_on_play_pressed)
	sandbox_button.pressed.connect(_on_sandbox_pressed)
	fighter_creator_button.pressed.connect(_on_fighter_creator_pressed)
	asset_gallery_button.pressed.connect(_on_asset_gallery_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(play_button, "TitleScreen", "play_button")
		and RequiredDependency.validate(sandbox_button, "TitleScreen", "sandbox_button")
		and RequiredDependency.validate(fighter_creator_button, "TitleScreen", "fighter_creator_button")
		and RequiredDependency.validate(asset_gallery_button, "TitleScreen", "asset_gallery_button")
		and RequiredDependency.validate(quit_button, "TitleScreen", "quit_button")
	)


func _exit_tree() -> void:
	if is_instance_valid(play_button) and play_button.pressed.is_connected(_on_play_pressed):
		play_button.pressed.disconnect(_on_play_pressed)
	if is_instance_valid(sandbox_button) and sandbox_button.pressed.is_connected(_on_sandbox_pressed):
		sandbox_button.pressed.disconnect(_on_sandbox_pressed)
	if is_instance_valid(fighter_creator_button) and fighter_creator_button.pressed.is_connected(_on_fighter_creator_pressed):
		fighter_creator_button.pressed.disconnect(_on_fighter_creator_pressed)
	if is_instance_valid(asset_gallery_button) and asset_gallery_button.pressed.is_connected(_on_asset_gallery_pressed):
		asset_gallery_button.pressed.disconnect(_on_asset_gallery_pressed)
	if is_instance_valid(quit_button) and quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.disconnect(_on_quit_pressed)
#endregion

#region Navigation
func _on_play_pressed() -> void:
	get_tree().change_scene_to_file(PLAY_SCENE_PATH)


func _on_sandbox_pressed() -> void:
	get_tree().change_scene_to_file(SANDBOX_SCENE_PATH)


func _on_fighter_creator_pressed() -> void:
	get_tree().change_scene_to_file(FIGHTER_CREATOR_SCENE_PATH)


func _on_asset_gallery_pressed() -> void:
	get_tree().change_scene_to_file(ASSET_GALLERY_SCENE_PATH)


func _on_quit_pressed() -> void:
	get_tree().quit()
#endregion
