class_name UiGlyph
extends RefCounted
## Small line icons drawn in code, so they stay sharp at every menu size. Each lives on a 24 x 24 grid.


static func draw(c: CanvasItem, id: String, r: Rect2, col: Color) -> void:
	var k := minf(r.size.x, r.size.y) / 24.0
	var o := r.position + (r.size - Vector2(24, 24) * k) * 0.5
	var w := maxf(1.4, 1.9 * k)
	var ln := func(a: Array, wide := 1.0) -> void:
		var p := PackedVector2Array()
		for i in range(0, a.size(), 2):
			p.append(o + Vector2(a[i], a[i + 1]) * k)
		c.draw_polyline(p, col, w * wide, true)
	var fill := func(a: Array) -> void:
		var p := PackedVector2Array()
		for i in range(0, a.size(), 2):
			p.append(o + Vector2(a[i], a[i + 1]) * k)
		c.draw_colored_polygon(p, col)
	var ring := func(x: float, y: float, rad: float) -> void: c.draw_arc(o + Vector2(x, y) * k, rad * k, 0, TAU, 28, col, w, true)
	var dot := func(x: float, y: float, rad: float) -> void: c.draw_circle(o + Vector2(x, y) * k, rad * k, col, true, -1.0, true)
	match id:
		"build", "mine":
			if id == "build":
				fill.call([4, 6, 14, 3, 18, 7, 15, 8, 14, 10, 11, 7, 5, 9])
				ln.call([12, 9, 20, 20], 1.7)
			else:
				ln.call([3, 9, 8, 5, 14, 4.5, 20, 8, 21.5, 12], 1.5)
				ln.call([13, 6, 5, 20], 1.6)
		"assets":
			for x: float in [4.0, 13.0]:
				for y: float in [4.0, 13.0]:
					ln.call([x, y, x + 7, y, x + 7, y + 7, x, y + 7, x, y], 1.6)
		"market":
			ln.call([8, 20, 8, 5, 4, 9])
			ln.call([8, 5, 12, 9])
			ln.call([16, 4, 16, 19, 12, 15])
			ln.call([16, 19, 20, 15])
		"bank":
			fill.call([12, 3, 21, 8.5, 3, 8.5])
			for x: float in [6.0, 12.0, 18.0]:
				ln.call([x, 11, x, 17], 1.4)
			ln.call([3, 20, 21, 20], 1.4)
		"stocks":
			ln.call([3, 4, 3, 20, 21, 20])
			ln.call([6, 16, 10, 11, 14, 14, 20, 5], 1.3)
			ln.call([15.5, 5, 20, 5, 20, 9.5], 1.2)
		"company":
			ln.call([5, 21, 5, 4, 14, 4, 14, 21])
			ln.call([14, 10, 20, 10, 20, 21])
			ln.call([2, 21, 22, 21])
			for y: float in [8.0, 12.0, 16.0]:
				ln.call([8, y, 11, y], 1.1)
		"gear", "melee":
			ln.call([20, 4, 9, 15], 1.7)
			ln.call([6, 12, 12, 18])
			ln.call([9, 15, 4, 20], 1.5)
		"skills":
			ln.call([12, 6, 6, 17])
			ln.call([12, 6, 18, 17])
			for p: Array in [[12, 5], [5.5, 18], [18.5, 18]]:
				dot.call(p[0], p[1], 3.2)
		"settings", "make":
			ring.call(12, 12, 5)
			for i in 8:
				var u := Vector2.from_angle(i * TAU / 8.0)
				ln.call([12 + u.x * 6, 12 + u.y * 6, 12 + u.x * 9.5, 12 + u.y * 9.5], 1.6)
		"menu":
			for y: float in [6.0, 12.0, 18.0]:
				ln.call([4, y, 20, y], 1.2)
		"close":
			ln.call([6, 6, 18, 18], 1.2)
			ln.call([18, 6, 6, 18], 1.2)
		"power":
			fill.call([14, 2, 5, 14, 11, 14, 9.5, 22, 19, 9.5, 12.6, 9.5])
		"anger":
			fill.call([12, 2, 15, 8, 18, 10, 19, 15, 16, 20, 12, 22, 8, 20, 5, 15, 7, 9, 10, 11])
		"locked":
			c.draw_arc(o + Vector2(12, 9) * k, 4 * k, PI, TAU, 14, col, w, true)
			fill.call([5, 10, 19, 10, 19, 20, 5, 20])
		"lock":
			ring.call(12, 12, 6.5)
			for u: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				ln.call([12 + u.x * 4, 12 + u.y * 4, 12 + u.x * 10.5, 12 + u.y * 10.5])
		"ok":
			ln.call([5, 12.5, 10, 18, 19, 6], 1.5)
		"no":
			ring.call(12, 12, 9)
			ln.call([6, 6, 18, 18])
		"warn":
			ln.call([12, 3, 22, 20.5, 2, 20.5, 12, 3])
			ln.call([12, 9, 12, 14.5], 1.2)
			dot.call(12, 17.6, 1.3)
		"info":
			ring.call(12, 12, 9.5)
			ln.call([12, 11, 12, 17], 1.2)
			dot.call(12, 7.4, 1.4)
		"up":
			fill.call([12, 5, 19, 17, 5, 17])
		"down":
			fill.call([12, 19, 5, 7, 19, 7])
		"same":
			ln.call([6, 12, 18, 12], 1.5)
		"land":
			ln.call([4, 5, 4, 20, 20, 20])
			ln.call([4, 5, 16, 5, 12.5, 9, 16, 13, 4, 13], 1.2)
		"farm":
			ln.call([12, 21, 12, 9])
			for y: float in [8.0, 12.5, 17.0]:
				ln.call([12, y + 2, 7, y - 1, 6.5, y - 4], 1.2)
				ln.call([12, y + 2, 17, y - 1, 17.5, y - 4], 1.2)
			dot.call(12, 5, 2)
		"defend", "armor":
			ln.call([12, 3, 20, 6, 19, 14, 12, 21, 5, 14, 4, 6, 12, 3], 1.2)
			if id == "defend":
				ln.call([8.5, 11.5, 11, 14, 15.5, 8.5], 1.2)
		"gun":
			fill.call([3, 7, 21, 7, 21, 11, 12, 11, 11, 14, 8, 14, 7, 20, 3, 20, 5, 11, 3, 11])
		"spells":
			fill.call([12, 2, 14.5, 9.5, 22, 12, 14.5, 14.5, 12, 22, 9.5, 14.5, 2, 12, 9.5, 9.5])
		"boss":
			ln.call([4, 4, 7, 10, 17, 10, 20, 4])
			ln.call([7, 10, 6, 15, 9, 20, 15, 20, 18, 15, 17, 10])
			dot.call(9.7, 14, 1.4)
			dot.call(14.3, 14, 1.4)
		"time":
			ring.call(12, 12, 9)
			ln.call([12, 6.5, 12, 12.5, 16, 14.5])
		"grave":
			ln.call([6, 21, 6, 9, 9, 4.5, 15, 4.5, 18, 9, 18, 21])
			ln.call([3, 21, 21, 21])
			ln.call([12, 8, 12, 15])
			ln.call([9.5, 10.5, 14.5, 10.5])
		"point":
			fill.call([22, 12, 6, 20, 10, 12, 6, 4])
		"play":
			fill.call([6, 4, 20, 12, 6, 20])
		"people":
			ring.call(9, 8, 3.4)
			c.draw_arc(o + Vector2(9, 21) * k, 7 * k, PI * 1.05, TAU - 0.16, 16, col, w, true)
			ring.call(17, 9, 2.6)
			ln.call([17, 14.5, 20.5, 16, 21.5, 20])
		"chapter":
			ln.call([5, 3, 19, 3, 19, 21, 12, 16.5, 5, 21, 5, 3], 1.2)
			ln.call([8.5, 8, 15.5, 8])
		"mail":
			ln.call([3, 5.5, 21, 5.5, 21, 18.5, 3, 18.5, 3, 5.5], 1.1)
			ln.call([3, 6, 12, 13, 21, 6], 1.1)
		"portal":
			ring.call(12, 12, 9.5)
			ring.call(12, 12, 5.5)
			dot.call(12, 12, 2)
		"todo":
			ring.call(12, 12, 8)
		"dot":
			dot.call(12, 12, 9)
		"truck":
			ln.call([2, 6, 14, 6, 14, 17, 2, 17, 2, 6], 1.1)
			ln.call([14, 9.5, 19, 9.5, 22, 13, 22, 17, 14, 17], 1.1)
			dot.call(7, 18, 2.6)
			dot.call(17.5, 18, 2.6)
		"home":
			ln.call([3, 12, 12, 4, 21, 12], 1.4)
			ln.call([6, 11, 6, 20, 18, 20, 18, 11], 1.2)
		"bag":
			ln.call([5, 9, 19, 9, 21, 20, 3, 20, 5, 9], 1.2)
			ln.call([8.5, 9, 9, 5, 15, 5, 15.5, 9], 1.1)
		"wave":                          # 5.9: a cutting wave, and what throws it
			c.draw_arc(o + Vector2(6, 12) * k, 13 * k, -1.0, 1.0, 20, col, w * 2.0, true)
			ln.call([3, 8, 9, 8], 1.0)
			ln.call([2, 12, 11, 12], 1.0)
			ln.call([3, 16, 9, 16], 1.0)
		"skip":                          # one shot from mark to mark
			ln.call([3, 19, 8, 7, 14, 16, 20, 5], 1.3)
			for p: Array in [[8, 7], [14, 16], [20, 5]]:
				dot.call(p[0], p[1], 2.6)
		"copy":
			ln.call([8, 8, 20, 8, 20, 20, 8, 20, 8, 8], 1.1)
			ln.call([16, 5, 4, 5, 4, 17], 1.1)
		"map":
			ln.call([3, 6, 9, 3.5, 15, 6, 21, 3.5, 21, 18, 15, 20.5, 9, 18, 3, 20.5, 3, 6], 1.1)
			ln.call([9, 3.5, 9, 18], 0.9)
			ln.call([15, 6, 15, 20.5], 0.9)
		"mark":
			ln.call([12, 22, 6, 13.5, 5, 9.5, 7, 5, 12, 3, 17, 5, 19, 9.5, 18, 13.5, 12, 22], 1.2)
			dot.call(12, 9.5, 2.4)
		"nest":
			ln.call([2.5, 19, 7, 14, 12, 12.5, 17, 14, 21.5, 19], 1.4)
			ln.call([5, 9, 8, 13], 1.2)
			ln.call([12, 5, 12, 12], 1.2)
			ln.call([19, 9, 16, 13], 1.2)
			dot.call(9.5, 18, 1.7)
			dot.call(14.5, 18, 1.7)
		"plus":
			ln.call([12, 5, 12, 19], 1.4)
			ln.call([5, 12, 19, 12], 1.4)
		"minus":
			ln.call([5, 12, 19, 12], 1.4)
		"quit":
			ln.call([13, 4, 5, 4, 5, 20, 13, 20])
			ln.call([10, 12, 20, 12])
			ln.call([16, 8, 20, 12, 16, 16])
		"blast":
			fill.call([12, 2, 14, 8, 20, 4.5, 16.5, 10.5, 22, 13, 16, 14.5, 18.5, 21, 12.5, 16.5, 8, 21.5, 8.5, 15, 2, 14, 7.5, 10.5, 4.5, 4.5, 10, 8])
		"warp_pad":
			ln.call([3, 18, 7, 15.5, 17, 15.5, 21, 18, 17, 20.5, 7, 20.5, 3, 18], 1.2)
			ln.call([12, 14, 12, 3])
			ln.call([8, 7, 12, 3, 16, 7])
		"camp":
			ln.call([3, 20, 12, 5, 21, 20, 3, 20], 1.2)
			ln.call([12, 20, 12, 13], 1.2)
			ln.call([12, 5, 12, 2, 16, 3.5, 12, 5])
		"anchor":
			ln.call([12, 3, 18, 9, 15, 21, 9, 21, 6, 9, 12, 3], 1.2)
			ln.call([12, 9, 12, 15])
			ln.call([9, 12, 15, 12])
		"f_bleed":
			fill.call([12, 2.5, 17.5, 11.5, 18, 15.5, 15.5, 19.5, 12, 21, 8.5, 19.5, 6, 15.5, 6.5, 11.5])
		"f_stun":
			fill.call([12, 6, 13.6, 10.4, 18, 12, 13.6, 13.6, 12, 18, 10.4, 13.6, 6, 12, 10.4, 10.4])
			for q: Vector2 in [Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				ln.call([12 + q.x * 5.5, 12 + q.y * 5.5, 12 + q.x * 8.5, 12 + q.y * 8.5], 1.3)
		"f_burn":
			fill.call([13, 2, 14.5, 7, 18.5, 11, 18.5, 16, 15.5, 20.5, 12, 21.5, 8, 20, 5.5, 16, 6.5, 11, 9, 12.5, 10, 7])
		"f_frost":
			for i in 3:
				var u := Vector2.from_angle(PI / 2 + i * PI / 3.0)
				var side := u.orthogonal()
				ln.call([12 - u.x * 9.5, 12 - u.y * 9.5, 12 + u.x * 9.5, 12 + u.y * 9.5], 1.2)
				for g: float in [-1.0, 1.0]:
					var tip := Vector2(12, 12) + u * 6.0 * g
					var out := tip + u * 2.6 * g
					ln.call([out.x + side.x * 2.6, out.y + side.y * 2.6, tip.x, tip.y, out.x - side.x * 2.6, out.y - side.y * 2.6])
		"f_drain":
			fill.call([12, 20.5, 4, 12, 3.5, 8, 6, 5, 9.5, 5, 12, 8, 14.5, 5, 18, 5, 20.5, 8, 20, 12])
		"f_knock":
			c.draw_arc(o + Vector2(3, 12) * k, 7 * k, -0.9, 0.9, 12, col, w * 1.3, true)
			c.draw_arc(o + Vector2(3, 12) * k, 11.5 * k, -0.7, 0.7, 14, col, w * 1.1, true)
			ln.call([15, 12, 21.5, 12], 1.4)
			ln.call([18, 8.5, 21.5, 12, 18, 15.5], 1.4)
		"f_reload":
			c.draw_arc(o + Vector2(12, 12.5) * k, 7.5 * k, -0.9, PI * 1.25, 24, col, w * 1.3, true)
			fill.call([13, 2.5, 20, 6.5, 13.5, 11])
		"f_mag":
			for x: float in [4.0, 10.0, 16.0]:
				fill.call([x, 10, x + 0.6, 6, x + 2, 4, x + 3.4, 6, x + 4, 10, x + 4, 20, x, 20])
		"f_pierce":
			ln.call([2, 12, 20, 12], 1.5)
			fill.call([22.5, 12, 16, 8, 16, 16])
			for x: float in [7.0, 12.0]:
				ln.call([x, 4.5, x, 9])
				ln.call([x, 15, x, 19.5])
		"f_reach":
			ln.call([4, 20, 20, 4], 1.6)
			ln.call([14, 4, 20, 4, 20, 10], 1.4)
			ln.call([4, 14, 4, 20, 10, 20], 1.4)
		"f_quick":
			for x: float in [4.0, 11.0]:
				ln.call([x, 5, x + 8, 12, x, 19], 1.6)
		_:
			ring.call(12, 12, 6)
