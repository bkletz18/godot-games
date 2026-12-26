extends SceneTree
## What drawing the ultimates and the drawn attacks costs the processor: each once, then all of them at the same time, in milliseconds a frame:
## godot --headless --path . -s test/ults_cost.gd
## It calls view/ults.gd as moves.gd and six.gd do. The slowest frame is the one to watch: nothing may be loaded or made while playing.

class Man extends RefCounted:
	var at := Vector2(100, 100)
	var pid := 1

class Stub extends Node3D:
	var fx: ViewFx
	var spells: Node3D
	var _wants: Array[Dictionary] = []
	func flash(_a: Vector2, _h: float, _c: Color, _e: float, _r: float, _l: float) -> void: pass
	func shake(_n: float) -> void: pass
	func hitstop(_n: float) -> void: pass

const ALL := ["cuts", "dash", "storm", "marks", "carpet", "trail", "mech", "wire", "nobody", "rounds", "dragon", "spines"]
const DT := 1.0 / 60.0
var u: RefCounted
var v: Stub
var man := Man.new()
var pts := PackedVector2Array()


func _init() -> void:
	v = Stub.new()
	root.add_child(v)
	v.fx = ViewFx.new()
	v.add_child(v.fx)
	v.spells = load("res://view/spells.gd").new(v)
	v.add_child(v.spells)
	u = load("res://view/ults.gd").new(v)
	for i in 25:
		pts.append(Vector2(100 + i, 100 + sin(i * 0.3) * 2.0))
	var bad := 0
	for set_: Array in ALL.map(func(id: String) -> Array: return [id]) + [ALL]:
		var sum := 0.0
		var worst := 0.0
		var most := 0
		var least_left := 9999
		v.spells.clear()
		u.clear()
		for f in 150:
			v._wants.clear()
			var t := Time.get_ticks_usec()
			v.fx.begin()
			v.spells.begin()
			for id: String in set_:
				_one(id, f - 5)
			u.step()
			v.fx.finish(DT)
			v.spells.finish(DT)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			most = maxi(most, v.spells._ink.visible_instance_count)
			least_left = mini(least_left, v.spells.MOST - v.spells._plays.size())
			if f >= 5:
				sum += ms
				worst = maxf(worst, ms)
		print("%-12s usual %.2f ms   slowest %.2f ms   %d cards, room for %d more pieces" % [set_[0] if set_.size() == 1 else "ALL AT ONCE", sum / 145.0, worst, most, least_left])
		if worst > (5.0 if set_.size() == 1 else 16.0):
			bad += 1
	print("FAIL: %d too slow" % bad if bad else "OK")
	quit(1 if bad else 0)


func _one(id: String, f: int) -> void:
	if f < 0:
		return
	var at := Vector2(100, 100)
	match id:
		"cuts":
			if f == 0: u.cuts(1, at)
			if f < 100: u.cutting(man)
			if f < 100 and f % 13 == 5: u.cut(1, at + Vector2(f % 7, 0), at + Vector2(f % 5, f % 4), f)
			if f == 105: u.sheathe(1, at, 3)
		"dash":
			if f == 0: u.dash(pts)
			if f < 30: u.dashing(man, 0.2)
		"storm":
			if f == 0: u.storm(1, at)
			u.storming(man, 0.2, DT)
		"marks":
			if f < 40:
				for i in 4: u.mark(at + Vector2(i * 2, 2), 1.5, 1 + i % 2)
			if f in [42, 50, 58, 66]: u.bolt(at, at + Vector2(6, f * 0.05))
		"carpet":
			if f < 20: u.line("blast", pts, true)
			if f >= 20 and f < 80: u.bomber(at + Vector2(f * 0.4, 0), Vector2.RIGHT, 0.2, 3.0, DT)
			for i in 10:
				if f > 25 + i * 5 and f < 100 + i * 2:
					u.bomb({"x": 100.0 + i * 2.5, "y": 100.0, "r": 3.0, "left": 9.0, "cid": 1, "row": true, "carpet": 1})
				elif f == 100 + i * 2:
					u.boom(Vector2(100.0 + i * 2.5, 100.0), 3.0, 1.0)
		"trail":
			if f == 0: u.trail(pts)
			for i in 8:
				if f < 36 + i * 10:
					u.bomb({"x": 100.0 + i * 2.0, "y": 104.0, "r": 2.6, "left": 0.6, "cid": 2})
				elif f == 36 + i * 10:
					u.boom(Vector2(100.0 + i * 2.0, 104.0), 2.6, 1.0)
		"mech":
			if f == 0: u.mech(at, 0.9)
			if f < 54: u.pod(at, f / 54.0)
			if f == 54: u.landed(at)
			if f > 54: u.round_mech(at, 3.0, 1)
		"wire":
			u.wire(pts, 1.0)
			if f % 30 == 0:
				for i in 5: u.bite(at + Vector2(i, 0), 1.5)
		"nobody":
			if f == 0: u.nobody(at)
			for i in 6: u.saved(man)
		"rounds":
			if f == 0: u.rounds(pts)
			if f < 30: u.running(man, 0.2)
			if f == 30: u.cover(at, at + Vector2(3, 0))
			if f > 30: u.covered(man, 1.0)
		"dragon":
			if f == 0: u.dragon_comes(pts)
			var spots: Array[Vector3] = []
			for i in 14:
				spots.append(Vector3(100 + f * 0.15 - i * 0.7, 3.4, 100 + sin(i)))
			u.dragon(spots, Vector3.RIGHT, f > 20)
			for i in 8: u.frozen(at + Vector2(i, 1), 1.5, 0.7)
		"spines":
			if f < 20: u.line("mage", pts, false)
			if f >= 20 and f < 50 and f % 3 == 0: u.spine(at + Vector2(f - 20, 0) * 0.6, Vector2.RIGHT)
			if f == 70: u.shatters(at, 1.5, 3.0)
