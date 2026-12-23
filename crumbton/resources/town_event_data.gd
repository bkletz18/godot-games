class_name TownEventData
extends Resource
## A one-day event, announced ahead of time on the phone.

@export var id: StringName
@export var title: String
@export var text: String
## The good whose price changes. Leave empty for none.
@export var good: StringName
@export var price_multiplier: float = 1.0
@export var growth_multiplier: float = 1.0
