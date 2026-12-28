class_name TitleScreen
extends Control
## Minimalistic entry screen linking to the Sandbox arena and Fighter Creator scenes.

#region Constants
const SANDBOX_SCENE_PATH: String = "res://scenes/sandbox.tscn"
const FIGHTER_CREATOR_SCENE_PATH: String = "res://scenes/fighter_creator.tscn"
#endregion

#region Properties
@export_group("Scene References")
@export var sandbox_button: Button
@export var fighter_creator_button: Button
@export var quit_button: Button
#endregion

#region Lifecycle
func _ready() -> void:
	if not _validate_dependencies():
		return
	sandbox_button.pressed.connect(_on_sandbox_pressed)
	fighter_creator_button.pressed.connect(_on_fighter_creator_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(sandbox_button, "TitleScreen", "sandbox_button")
		and RequiredDependency.validate(fighter_creator_button, "TitleScreen", "fighter_creator_button")
		and RequiredDependency.validate(quit_button, "TitleScreen", "quit_button")
	)


func _exit_tree() -> void:
	if is_instance_valid(sandbox_button) and sandbox_button.pressed.is_connected(_on_sandbox_pressed):
		sandbox_button.pressed.disconnect(_on_sandbox_pressed)
	if is_instance_valid(fighter_creator_button) and fighter_creator_button.pressed.is_connected(_on_fighter_creator_pressed):
		fighter_creator_button.pressed.disconnect(_on_fighter_creator_pressed)
	if is_instance_valid(quit_button) and quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.disconnect(_on_quit_pressed)
#endregion

#region Navigation
func _on_sandbox_pressed() -> void:
	get_tree().change_scene_to_file(SANDBOX_SCENE_PATH)


func _on_fighter_creator_pressed() -> void:
	get_tree().change_scene_to_file(FIGHTER_CREATOR_SCENE_PATH)


func _on_quit_pressed() -> void:
	get_tree().quit()
#endregion
