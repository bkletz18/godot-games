extends SceneTree
## Makes every sound, prints how long it took and saves them as one wav to listen to: -s test/view_audio.gd -- <folder>
func _initialize() -> void:
	var a := Audio.new()
	root.add_child(a)
	var t := Time.get_ticks_msec()
	await process_frame
	while not a._wav.has("m:" + Audio.LAYERS[-1]) or not a._wav.has(Audio.NAMES[-1]):
		if Time.get_ticks_msec() - t > 60000:
			break
		await process_frame
	print("sounds ready after ms ", Time.get_ticks_msec() - t, "  count ", a._wav.size())
	a.set_mood(90, true, true)
	a.on_event({"kind": "fx", "what": "clash", "at": Vector2.ZERO})
	a.on_event({"kind": "boss", "what": "wake"})
	Audio.cue("cue", Vector2(3, 0))
	for i in 5:
		await process_frame
	print("music playing ", a._music != null and a._music.playing)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		for id: String in a._wav:
			(a._wav[id] as AudioStreamWAV).save_to_wav(args[0] + "/" + id.replace(":", "_") + ".wav")
	a.queue_free()
	await process_frame
	quit()
