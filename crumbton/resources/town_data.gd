class_name TownData
extends Resource
## A town you can run trucks to.

@export var id: StringName
@export var title: String
@export var contact: String
@export_multiline var about: String
@export var unlock_level: int = 1
## Seconds for one way.
@export var trip: float = 25.0
## What people there pay extra for, like {"bread": 1.3}.
@export var wants: Dictionary[String, float] = {}
## MegaLoaf's hold on the town when you first arrive, in percent.
@export var share: int = 60
@export var supply_title: String
@export var supply_text: String
## The lasting bonus from its supply line. Same stats as perks and items.
@export var supply: Dictionary[String, float] = {}
## The road on the map from Crumbton, as shares of its width and height.
@export var road: PackedVector2Array
