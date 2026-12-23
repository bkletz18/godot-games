class_name BuildingData
extends Resource
## Something you can place in the world view.

@export var id: StringName
@export var title: String
@export var description: String
@export_enum("homes", "shops", "farm", "nature") var category: String = "homes"
@export var cost: int = 100
## Each one you build makes the next this much pricier.
@export var cost_growth: float = 1.0
@export var unlock_level: int = 1
## 0 means as many as you like.
@export var most: int = 0
## How much ground it covers, measured from the bottom middle.
@export var footprint: Vector2 = Vector2(32, 16)
## How many people can live here.
@export var people: int = 0
## Charm raises every price a little.
@export var charm: int = 0
## Bonuses, like {"grow": 0.12}. Same stats as perks and items.
@export var effects: Dictionary[String, float] = {}
## You can walk over it.
@export var flat: bool = false
## How many different looks it has.
@export var looks: int = 1
## Sprite file name, without the look number. Empty means "b_" and the id.
@export var sprite: String = ""
