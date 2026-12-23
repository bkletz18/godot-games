class_name Guard
extends Character
## A MegaLoaf guard: walks a round, looks into noises, and chases you when it sees you.

enum Mood { PATROL, LOOK, CHASE, OUT, STUNNED }

const SIGHT := 92.0
const HALF_ANGLE := 0.56
const TURN := 5.0

var raid: Raid
var mood: Mood = Mood.PATROL
var round_points: Array[Vector2] = []
var suspicion := 0.0                   # 1 means you've been seen
var aim := Vector2.DOWN
var fast := 0.0                        # extra speed once the alarm is on
var eating := false

var _path: PackedVector2Array = []
var _next := 0
var _timer := 0.0
var _repath := 0.0
var _lost := 0.0


func _init(of: Raid, at: Vector2, tough: bool) -> void:
	raid = of
	position = at
	who = "guard_big" if tough else "guard"
	collision_layer = 0
	collision_mask = 0
	fast = 8.0 if tough else 0.0


func go_look(at: Vector2, food := false) -> void:
	if mood in [Mood.CHASE, Mood.OUT]:
		return
	mood = Mood.LOOK
	eating = food
	_path = raid.route(position, at)
	_timer = 3.8 if food else 2.2


func knock_out() -> void:
	mood = Mood.OUT
	suspicion = 0.0
	_timer = 9.0


func stun() -> void:
	mood = Mood.STUNNED
	_timer = 1.3


func sees(target: Vector2) -> bool:
	var off := target - position
	if off.length() < 15.0:
		return true
	return off.length() < SIGHT and absf(aim.angle_to(off)) < HALF_ANGLE and raid.clear_line(position, target)


func _physics_process(delta: float) -> void:
	if raid.over:
		animate(Vector2.ZERO, delta)
		return
	var hero := raid.hero.position
	var seen := mood not in [Mood.OUT, Mood.STUNNED] and not raid.hero.safe() and sees(hero)
	if seen and mood != Mood.CHASE:
		suspicion += delta * (1.1 + 3.4 * (1.0 - position.distance_to(hero) / SIGHT))
		if suspicion >= 1.0:
			mood = Mood.CHASE
			_lost = 0.0
			_repath = 0.0
			raid.spotted()
	elif not seen and mood != Mood.CHASE:
		suspicion = maxf(0.0, suspicion - delta * 0.6)
	var speed := 0.0
	match mood:
		Mood.PATROL:
			speed = 36.0 + fast
			if _path.is_empty():
				_timer -= delta
				speed = 0.0
				aim = aim.rotated(sin(Time.get_ticks_msec() / 700.0) * delta * 0.9)
				if _timer <= 0.0:
					_next = (_next + 1) % round_points.size()
					_path = raid.route(position, round_points[_next])
					_timer = randf_range(0.8, 2.0)
		Mood.LOOK:
			speed = 62.0 + fast
			if _path.is_empty():
				speed = 0.0
				_timer -= delta
				if not eating:
					aim = aim.rotated(delta * 2.0)
				if _timer <= 0.0:
					mood = Mood.PATROL
					eating = false
		Mood.CHASE:
			speed = 80.0 + fast + raid.level * 2.0
			_repath -= delta
			if _repath <= 0.0:
				_repath = 0.22
				_path = raid.route(position, hero)
			_lost = 0.0 if seen else _lost + delta
			if _lost > 2.6:
				mood = Mood.PATROL
				suspicion = 0.5
				go_look(hero)
			elif position.distance_to(hero) < 13.0:
				raid.hero.hurt(position)
				stun()
		Mood.OUT, Mood.STUNNED:
			_timer -= delta
			if _timer <= 0.0:
				mood = Mood.LOOK if mood == Mood.OUT else Mood.CHASE
				_lost = 0.0
				_path = []
				_timer = 1.5
	var step := Vector2.ZERO
	if speed > 0.0 and not _path.is_empty():
		step = (_path[0] - position).limit_length(speed * delta)
		position += step
		if position.distance_to(_path[0]) < 2.0:
			_path.remove_at(0)
	if step.length() > 0.01:
		aim = aim.slerp(step.normalized(), minf(1.0, TURN * delta)).normalized() if absf(aim.angle_to(step)) < 3.0 else step.normalized()
	_sprite.rotation = -PI / 2.0 if mood == Mood.OUT else 0.0
	animate(step / maxf(delta, 0.001), delta)
	if step == Vector2.ZERO and mood != Mood.OUT:
		facing = ("right" if aim.x > 0.0 else "left") if absf(aim.x) > absf(aim.y) else ("down" if aim.y > 0.0 else "up")
		_sprite.texture = _frames[facing][0]
