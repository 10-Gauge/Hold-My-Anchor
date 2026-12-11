extends RefCounted
## Little drawn icons for the HUD, all in one chunky style with a soft drop
## shadow, so readouts can be pictures and numbers instead of sentences.
## draw(ci, name, centre, size, colour) paints one onto any CanvasItem in its
## _draw(); `size` is roughly the icon's height in pixels.

const SHADOW := Color(0, 0, 0, 0.5)

const NAMES := ["coin", "crate", "wave", "shell", "hook", "weight", "fuel", "heart", "bag",
	"anchor", "arrow", "warn", "clock", "bank", "museum", "sun", "rain", "storm", "people",
	"sling", "cable", "medkit", "bell", "check", "lock", "swell", "gull", "star", "whale", "tug"]


static func draw(ci: CanvasItem, what: String, at: Vector2, size: float, col: Color, shadow := true) -> void:
	if shadow:
		_one(ci, what, at + Vector2(0, maxf(1.5, size * 0.07)), size, SHADOW)
	_one(ci, what, at, size, col)


static func _one(ci: CanvasItem, what: String, c: Vector2, s: float, col: Color) -> void:
	var u := s / 20.0  # drawn on a 20-unit grid
	var w := maxf(1.6, 2.2 * u)
	match what:
		"coin":
			ci.draw_circle(c, 9.0 * u, col)
			ci.draw_arc(c, 6.2 * u, 0.0, TAU, 20, col.darkened(0.35), w * 0.7, true)
		"crate":
			var r := Rect2(c + Vector2(-9, -7) * u, Vector2(18, 15) * u)
			ci.draw_rect(r, col)
			ci.draw_line(c + Vector2(-9, -2) * u, c + Vector2(9, -2) * u, col.darkened(0.4), w * 0.7)
			ci.draw_line(c + Vector2(-6, -7) * u, c + Vector2(6, 8) * u, col.darkened(0.4), w * 0.7)
		"wave", "swell":
			for row in 2 if what == "swell" else 1:
				var y := (row * 6.0 - (3.0 if what == "swell" else 0.0)) * u
				var pts := PackedVector2Array()
				for i in 17:
					var x := -9.0 + i * 18.0 / 16.0
					pts.append(c + Vector2(x * u, y + sin(x * 0.75) * 3.0 * u))
				ci.draw_polyline(pts, col, w * 1.2, true)
		"shell":
			var pts := PackedVector2Array([c + Vector2(0, 8) * u])
			for i in 9:
				var a := PI + PI * i / 8.0
				pts.append(c + Vector2(cos(a) * 9.0, sin(a) * 8.0 + 2.0) * u)
			ci.draw_colored_polygon(pts, col)
			for i in 4:
				var a := PI + PI * (i + 0.5) * 2.0 / 8.0 + PI / 8.0
				ci.draw_line(c + Vector2(0, 7) * u, c + Vector2(cos(a) * 8.0, sin(a) * 7.0 + 2.0) * u, col.darkened(0.35), w * 0.5, true)
		"hook":
			ci.draw_line(c + Vector2(1, -9) * u, c + Vector2(1, 3) * u, col, w * 1.1, true)
			ci.draw_arc(c + Vector2(-3, 3) * u, 4.0 * u, 0.0, PI, 12, col, w * 1.1, true)
			ci.draw_line(c + Vector2(-7, 3) * u, c + Vector2(-7, -1) * u, col, w * 1.1, true)
			ci.draw_arc(c + Vector2(1, -9) * u, 2.4 * u, 0.0, TAU, 10, col, w * 0.8, true)
		"weight":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, 8) * u, c + Vector2(9, 8) * u,
				c + Vector2(6, -4) * u, c + Vector2(-6, -4) * u]), col)
			ci.draw_arc(c + Vector2(0, -6) * u, 3.4 * u, PI, TAU, 10, col, w, true)
		"fuel":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -5) * u, c + Vector2(-3, -9) * u,
				c + Vector2(7, -9) * u, c + Vector2(7, 9) * u, c + Vector2(-7, 9) * u]), col)
			ci.draw_line(c + Vector2(-6, -9) * u, c + Vector2(-9, -6) * u, col, w * 1.2, true)
			ci.draw_line(c + Vector2(-3, -1) * u, c + Vector2(4, 6) * u, col.darkened(0.45), w * 0.6, true)
			ci.draw_line(c + Vector2(4, -1) * u, c + Vector2(-3, 6) * u, col.darkened(0.45), w * 0.6, true)
		"heart":
			ci.draw_circle(c + Vector2(-4, -3) * u, 5.0 * u, col)
			ci.draw_circle(c + Vector2(4, -3) * u, 5.0 * u, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8.8, -1.5) * u, c + Vector2(8.8, -1.5) * u, c + Vector2(0, 8) * u]), col)
		"bag":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -3) * u, c + Vector2(8, -3) * u,
				c + Vector2(9, 8) * u, c + Vector2(-9, 8) * u]), col)
			ci.draw_arc(c + Vector2(0, -4) * u, 4.5 * u, PI, TAU, 12, col, w, true)
		"anchor":
			ci.draw_line(c + Vector2(0, -6) * u, c + Vector2(0, 8) * u, col, w * 1.2, true)
			ci.draw_arc(c + Vector2(0, -8) * u, 2.4 * u, 0.0, TAU, 10, col, w * 0.8, true)
			ci.draw_line(c + Vector2(-5, -3) * u, c + Vector2(5, -3) * u, col, w, true)
			ci.draw_arc(c + Vector2(0, 2) * u, 8.0 * u, 0.15, PI - 0.15, 14, col, w * 1.1, true)
		"arrow_r":
			ci.draw_line(c + Vector2(-9, 0) * u, c + Vector2(6, 0) * u, col, w * 1.4, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0) * u, c + Vector2(3, -6) * u, c + Vector2(3, 6) * u]), col)
		"arrow":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9) * u, c + Vector2(8, 8) * u,
				c + Vector2(0, 4) * u, c + Vector2(-8, 8) * u]), col)
		"warn":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9) * u, c + Vector2(10, 8) * u, c + Vector2(-10, 8) * u]), col)
			ci.draw_line(c + Vector2(0, -3) * u, c + Vector2(0, 3) * u, col.darkened(0.7), w, true)
			ci.draw_circle(c + Vector2(0, 5.6) * u, w * 0.55, col.darkened(0.7))
		"clock":
			ci.draw_arc(c, 8.5 * u, 0.0, TAU, 20, col, w, true)
			ci.draw_line(c, c + Vector2(0, -5.5) * u, col, w, true)
			ci.draw_line(c, c + Vector2(4, 0) * u, col, w, true)
		"bank", "museum":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -4) * u, c + Vector2(0, -10) * u, c + Vector2(10, -4) * u]), col)
			for i in 4:
				var x := -7.0 + i * 14.0 / 3.0
				ci.draw_line(c + Vector2(x, -3) * u, c + Vector2(x, 6) * u, col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-10, 6) * u, Vector2(20, 3) * u), col)
			if what == "bank":
				ci.draw_circle(c + Vector2(0, -6) * u, 1.6 * u, col.darkened(0.5))
		"sun":
			ci.draw_circle(c, 5.0 * u, col)
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * 7.5 * u, c + Vector2(cos(a), sin(a)) * 10.0 * u, col, w * 0.8, true)
		"rain", "storm":
			ci.draw_circle(c + Vector2(-4, -3) * u, 5.0 * u, col)
			ci.draw_circle(c + Vector2(3, -5) * u, 6.0 * u, col)
			ci.draw_rect(Rect2(c + Vector2(-9, -3) * u, Vector2(18, 5) * u), col)
			if what == "rain":
				for i in 3:
					var x := -5.0 + i * 5.0
					ci.draw_line(c + Vector2(x, 5) * u, c + Vector2(x - 2, 9) * u, col, w * 0.8, true)
			else:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(1, 3) * u, c + Vector2(-3, 9) * u,
					c + Vector2(0, 8) * u, c + Vector2(-1, 12) * u, c + Vector2(4, 5) * u, c + Vector2(1, 6) * u]), col)
		"people":
			for dx in [-5.0, 5.0]:
				ci.draw_circle(c + Vector2(dx, -4) * u, 3.4 * u, col)
				ci.draw_arc(c + Vector2(dx, 8) * u, 6.0 * u, PI, TAU, 12, col, w * 1.6, true)
		"sling":
			# a lifting strap in a loop under its shackle
			ci.draw_arc(c + Vector2(0, -7) * u, 2.6 * u, 0.0, TAU, 10, col, w * 0.9, true)
			ci.draw_line(c + Vector2(-1.5, -5) * u, c + Vector2(-6, 4) * u, col, w * 1.5, true)
			ci.draw_line(c + Vector2(1.5, -5) * u, c + Vector2(6, 4) * u, col, w * 1.5, true)
			ci.draw_arc(c + Vector2(0, 4) * u, 6.0 * u, 0.0, PI, 12, col, w * 1.5, true)
		"cable":
			ci.draw_arc(c, 8.0 * u, 0.0, TAU, 20, col, w * 1.2, true)
			ci.draw_arc(c, 4.5 * u, 0.0, TAU, 16, col, w, true)
			ci.draw_circle(c, 1.6 * u, col)
		"medkit":
			ci.draw_rect(Rect2(c + Vector2(-9, -6) * u, Vector2(18, 14) * u), col)
			ci.draw_rect(Rect2(c + Vector2(-1.5, -3) * u, Vector2(3, 8) * u), col.darkened(0.6))
			ci.draw_rect(Rect2(c + Vector2(-4, -0.5) * u, Vector2(8, 3) * u), col.darkened(0.6))
		"bell":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 6) * u, c + Vector2(-5, -5) * u,
				c + Vector2(0, -8) * u, c + Vector2(5, -5) * u, c + Vector2(8, 6) * u]), col)
			ci.draw_circle(c + Vector2(0, 8) * u, 2.2 * u, col)
		"check":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-8, 0) * u, c + Vector2(-2, 6) * u, c + Vector2(9, -7) * u]), col, w * 1.5, true)
		"lock":
			ci.draw_rect(Rect2(c + Vector2(-7, -1) * u, Vector2(14, 10) * u), col)
			ci.draw_arc(c + Vector2(0, -2) * u, 5.0 * u, PI, TAU, 12, col, w, true)
		"gull":
			ci.draw_arc(c + Vector2(-5, 2) * u, 5.0 * u, PI * 1.1, PI * 1.9, 10, col, w * 1.1, true)
			ci.draw_arc(c + Vector2(5, 2) * u, 5.0 * u, PI * 1.1, PI * 1.9, 10, col, w * 1.1, true)
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + PI * i / 5.0
				var r := 9.5 if i % 2 == 0 else 4.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * u)
			ci.draw_colored_polygon(pts, col)
		"whale":
			ci.draw_circle(c + Vector2(-2, 1) * u, 7.0 * u, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(4, -2) * u, c + Vector2(10, -6) * u,
				c + Vector2(9, 0) * u, c + Vector2(10, 6) * u, c + Vector2(4, 4) * u]), col)
		"tug":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, 2) * u, c + Vector2(10, 2) * u,
				c + Vector2(7, 8) * u, c + Vector2(-8, 8) * u]), col)
			ci.draw_rect(Rect2(c + Vector2(-5, -4) * u, Vector2(8, 6) * u), col)
			ci.draw_rect(Rect2(c + Vector2(-2, -9) * u, Vector2(3, 5) * u), col)
		_:
			ci.draw_circle(c, 6.0 * u, col)
