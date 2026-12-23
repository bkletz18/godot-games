class_name ItemData
extends Resource
## Something you wear. You can wear one of each kind.

@export var id: StringName
@export var title: String
@export var description: String
@export_enum("tool", "shoes", "outfit", "charm") var slot: String = "tool"
@export var price: int = 50
## The general store starts stocking it at this level.
@export var unlock_level: int = 1
## Bonuses while worn, like {"speed": 0.15}.
@export var effects: Dictionary[String, float] = {}
