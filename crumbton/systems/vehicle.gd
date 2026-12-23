class_name Vehicle
extends RefCounted
## A delivery vehicle's state: where it is, what it carries and what it's doing.

enum State { LOADING, TO_BAKERY, TO_MARKET, GOING_HOME }

var x: float
var facing: int = 1
var state: State = State.LOADING
var wait: float = 0.0
## What gets dropped at the bakery. The rest of the cargo goes to market.
var for_bakery: Dictionary = {}
var cargo: Dictionary = {}


func _init(start_x: float) -> void:
	x = start_x


func drive_to(target: float, distance: float) -> bool:
	facing = 1 if target >= x else -1
	x = move_toward(x, target, distance)
	return is_equal_approx(x, target)


func park() -> void:
	state = State.LOADING
	wait = 0.0


func is_moving() -> bool:
	return state != State.LOADING


func load_size() -> int:
	return Economy.count(cargo) + Economy.count(for_bakery)


func to_dict() -> Dictionary:
	return {"x": x, "state": state, "for_bakery": for_bakery, "cargo": cargo}


func from_dict(d: Dictionary) -> void:
	if d.is_empty():
		return
	x = d.x
	state = int(d.state) as State
	for g: String in d.cargo:
		cargo[g] = int(d.cargo[g])
	if d.for_bakery is Dictionary:
		for g: String in d.for_bakery:
			for_bakery[g] = int(d.for_bakery[g])
	elif d.for_bakery > 0:           # saves from version 1
		for_bakery["wheat"] = int(d.for_bakery)
		cargo["wheat"] = maxi(0, cargo.get("wheat", 0) - int(d.for_bakery))
