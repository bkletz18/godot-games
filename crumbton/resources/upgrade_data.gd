class_name UpgradeData
extends Resource
## One upgrade track. Each entry in the lists is one level.

@export var id: StringName
@export var title: String
@export_enum("farm", "bakery", "you", "home", "routes") var group: String = "farm"
@export var costs: Array[int] = []
@export var descriptions: Array[String] = []
## Cost per day once you own that level. Leave empty for upgrades that are free to run.
@export var upkeep: Array[int] = []
## True when level 1 is a person. Solar panels don't make wages cheaper.
@export var first_level_is_wage: bool = false
## Bonuses per level owned, like {"xp": 0.1}.
@export var effects: Dictionary[String, float] = {}
## For furniture: how big your home has to be first.
@export var home_level: int = 0
