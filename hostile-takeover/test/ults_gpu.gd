extends "ults_film.gd"
## What the graphics card needs for the ultimates and the drawn attacks: plays each one with real key presses and prints milliseconds a frame,
## each next to the same place with nothing going on. Needs a real graphics card and a window:
## godot --path . --disable-vsync --fixed-fps 60 --resolution 1920x1080 res://test/ults_gpu.tscn -- <empty folder> <id,id,...|all>
var _times: Array[float] = []
var _frames: Array[float] = []
var _of := {}                          # id -> [graphics card, whole frame]
var _then := 0


func _process(_d: float) -> void:
	var rid := get_viewport().get_viewport_rid()
	if tick == 0:
		RenderingServer.viewport_set_measure_render_time(rid, true)
	tick += 1
	var t := Time.get_ticks_usec()
	if film:
		_times.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		_frames.append((t - _then) / 1000.0)
	elif not _times.is_empty():
		_of[_name] = [_times.duplicate(), _frames.duplicate()]
		_times.clear()
		_frames.clear()
	_then = t
	if _of.size() > 0 and not _said:
		_said = true
		print("card: ", RenderingServer.get_video_adapter_name(), "   window: ", get_viewport().get_visible_rect().size)
	for id: String in _of.keys():
		var g: Array = _of[id][0]
		var f: Array = _of[id][1]
		g.sort()
		f.sort()
		print("%-8s card usual %.2f ms, slow %.2f ms   frame usual %.2f ms, slow %.2f ms   (%d frames)" % [id, g[g.size() / 2], g[int(g.size() * 0.99)], f[f.size() / 2], f[int(f.size() * 0.99)], g.size()])
		_of.erase(id)


var _said := false


## Before each move the same place with nothing going on, so what else the card does at that moment can be told apart
func _one(id: String, here: Vector2) -> void:
	S.state.zones.clear()
	await wait(1.5)
	_name = "nothing"
	film = true
	await wait(1.0)
	film = false
	await wait(0.2)
	await super._one(id, here)
