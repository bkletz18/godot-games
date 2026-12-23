class_name Interactable
extends Marker2D
## A spot the player can use. The owner decides what the prompt says and what happens.

@export var radius: float = 26.0
## Keeps going while the key is held down (harvesting, selling).
@export var repeats: bool = false

## Returns the prompt, or "" when there is nothing to do here.
var prompt: Callable = func() -> String: return ""
## What is stored here: {"title": String, "store": Dictionary}, or {} for nothing to look at.
var contents: Callable = func() -> Dictionary: return {}
## Opens the full window, when there is one.
var look := Callable()
var look_text := "Open"
## Lets anything else close by win, for the field that surrounds you.
var steps_aside := false
## Does the thing. Return false to stop a held key from repeating.
var action: Callable = func() -> bool: return false


func _init(at := Vector2.ZERO, reach := 26.0, hold := false) -> void:
	position = at
	radius = reach
	repeats = hold
	add_to_group(&"interactables")
