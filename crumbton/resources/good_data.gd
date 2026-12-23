class_name GoodData
extends Resource
## Something you can grow or bake, and sell.

@export var id: StringName
@export var title: String
@export var base_price: float = 1.0
## Your level when this becomes available.
@export var unlock_level: int = 1
@export var color: Color = Color.WHITE
@export_group("If it's a crop")
## Seconds from planting to ripe. 0 means it isn't a crop.
@export var grow_time: float = 0.0
@export_group("If it's baked")
## What goes into one of these, like {"wheat": 2}.
@export var ingredients: Dictionary[String, int] = {}
