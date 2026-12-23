class_name PerkData
extends Resource
## A permanent bonus you can pick when you level up.

@export var id: StringName
@export var title: String
@export var description: String
## Bonuses, like {"grow": 0.15}. See the list of stats in systems/economy.gd.
@export var effects: Dictionary[String, float] = {}
## How many times you can pick it.
@export var max_picks: int = 3
