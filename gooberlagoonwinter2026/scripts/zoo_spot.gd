extends Node3D
## A use-spot for Puddlewick Zoo exhibits (zoo_island.gd, aquarium_hall.gd):
## shows `prompt_text` within `interact_radius` and calls `on_use`.

var prompt_text := "Look"
var interact_radius := 2.6
var on_use: Callable
var exhibit := ""          # passport stamp id (tests look spots up by this)
var enabled := true


func _ready() -> void:
	add_to_group("interactable")


func can_interact() -> bool:
	return enabled


func get_prompt() -> String:
	return prompt_text


func interact() -> void:
	if on_use.is_valid():
		on_use.call()
