extends SceneTree
## What drawing the spells costs the processor: every spell once, then all 24 at the same time, in milliseconds a frame. Without a picture:
## godot --headless --path . -s test/spells_cost.gd
## The slowest frame of a first cast is the one to watch: nothing may be loaded or made while playing.

class Stub extends Node3D:
	var fx: ViewFx
	var fighters := {}
	var foes := {}
	var _wants: Array[Dictionary] = []
	func flash(_a: Vector2, _h: float, _c: Color, _e: float, _r: float, _l: float) -> void: pass
	func shake(_n: float) -> void: pass
	func hitstop(_n: float) -> void: pass


func _init() -> void:
	var v := Stub.new()
	root.add_child(v)
	v.fx = ViewFx.new()
	v.add_child(v.fx)
	var s: Node3D = load("res://view/spells.gd").new(v)
	v.add_child(s)
	var ids: Array = Gear.SPELLS.keys().filter(func(id: String) -> bool: return id != "spikes")
	var bad := 0
	for set_: Array in ids.map(func(id: String) -> Array: return [id]) + [ids]:
		var zones := []
		var sum := 0.0
		var worst := 0.0
		var most := 0
		s.clear()
		for f in 150:
			v._wants.clear()
			var t := Time.get_ticks_usec()
			v.fx.begin()
			s.begin()
			if f == 5:
				for i in set_.size():
					var at := Vector2(100 + (i % 6) * 9, 100 + (i / 6) * 9)
					s.cast(set_[i], i, at, 0.3, at + Vector2(5, 0), false, 1.0)
					if set_[i] == "chain":
						s.chain([at, at + Vector2(3, 1), at + Vector2(6, 0), at + Vector2(8, 3), at + Vector2(9, 6), at + Vector2(5, 7)])
					elif set_[i] == "blink":
						s.blink(at, at + Vector2(5, 0))
					elif set_[i] == "ward":
						s.ward(i, at)
					elif set_[i] in ["heal", "frost", "void", "meteor", "blades", "verdict", "smoke", "crash", "mines", "coil", "barrier", "quarantine", "orb", "blizzard"]:
						for k in (3 if set_[i] == "mines" else 1):
							zones.append({"kind": set_[i], "x": at.x + 5 + k, "y": at.y, "r": 4.0, "left": 2.0, "life": 2.0, "cid": i, "power": 1.0, "dir": 0.3})
			for z: Dictionary in zones:
				z.left -= 1.0 / 60.0
				if z.left > 0.0:
					s.zone(z, 1.0 / 60.0)
				elif z.left > -1.0 / 60.0:
					s.boom(Vector2(z.x, z.y), z.r, 1.0)
			if "ward" in set_ and f > 5:
				s.shell(set_.find("ward"), Vector2(100, 100), 1.0, 1.0 / 60.0)
			v.fx.finish(1.0 / 60.0)
			s.finish(1.0 / 60.0)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			most = maxi(most, s._ink.visible_instance_count)
			if f >= 5:
				sum += ms
				worst = maxf(worst, ms)
		print("%-12s usual %.2f ms   slowest %.2f ms   %d cards" % [set_[0] if set_.size() == 1 else "ALL AT ONCE", sum / 145.0, worst, most])
		if worst > (4.0 if set_.size() == 1 else 16.0):
			bad += 1
	print("FAIL: %d too slow" % bad if bad else "OK")
	quit(1 if bad else 0)
