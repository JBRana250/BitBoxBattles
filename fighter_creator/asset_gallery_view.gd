class_name AssetGalleryView
extends Control
## Standalone coordinator for scenes/asset_gallery.tscn.
## Wires navigation back to the Title Screen and Fighter Creator around AssetGalleryPanel.

#region Constants
const TITLE_SCENE_PATH: String = "res://scenes/title_screen.tscn"
const FIGHTER_CREATOR_SCENE_PATH: String = "res://scenes/fighter_creator.tscn"
#endregion

#region Properties
@export_group("Scene References")
@export var back_button: Button
@export var fighter_creator_button: Button
@export var gallery_panel: AssetGalleryPanel
#endregion

#region Lifecycle
func _ready() -> void:
	if not _validate_dependencies():
		return
	back_button.pressed.connect(_on_back_pressed)
	fighter_creator_button.pressed.connect(_on_fighter_creator_pressed)
	gallery_panel.set_picker_mode(false, AssetGalleryPanel.FILTER_ALL)
	gallery_panel.initialize()


func _validate_dependencies() -> bool:
	return (
		RequiredDependency.validate(back_button, "AssetGalleryView", "back_button")
		and RequiredDependency.validate(fighter_creator_button, "AssetGalleryView", "fighter_creator_button")
		and RequiredDependency.validate(gallery_panel, "AssetGalleryView", "gallery_panel")
	)


func _exit_tree() -> void:
	if is_instance_valid(back_button) and back_button.pressed.is_connected(_on_back_pressed):
		back_button.pressed.disconnect(_on_back_pressed)
	if is_instance_valid(fighter_creator_button) and fighter_creator_button.pressed.is_connected(_on_fighter_creator_pressed):
		fighter_creator_button.pressed.disconnect(_on_fighter_creator_pressed)
#endregion

#region Navigation
func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(TITLE_SCENE_PATH)


func _on_fighter_creator_pressed() -> void:
	get_tree().change_scene_to_file(FIGHTER_CREATOR_SCENE_PATH)
#endregion
