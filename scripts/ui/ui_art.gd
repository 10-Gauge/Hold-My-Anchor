class_name UIArt
## Hand-made-looking UI textures, painted pixel by pixel at startup: wooden
## planks with grain and nails, parchment, brass knobs and toggles. Cached,
## so each one is only painted once.

static var _cache: Dictionary = {}


static func _noise(seed_value: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.fractal_octaves = 3
	return n


## Planks with grain, seams, a bevelled edge and nails in the corners.
static func wood(w: int, h: int, base: Color, seed_value: int = 1, plank := 28, nails := true, edge := 3) -> ImageTexture:
	var key := "wood%d|%d|%s|%d|%d|%s|%d" % [w, h, base.to_html(), seed_value, plank, nails, edge]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var grain := _noise(seed_value, 0.02)
	var fine := _noise(seed_value + 7, 0.3)
	for y in h:
		var row := y / plank
		var in_plank := y % plank
		for x in w:
			# long fibres: stretch the noise along x
			var g := grain.get_noise_2d(x * 0.25 + row * 137.0, y * 3.0)
			var lines := sin((y + g * 22.0) * 1.3) * 0.5 + 0.5
			var c := base * (0.86 + g * 0.28)
			c = c.lerp(base.darkened(0.3), lines * 0.22)
			c = c.lerp(c.darkened(0.15), (fine.get_noise_2d(x, y) * 0.5 + 0.5) * 0.25)
			# each plank a slightly different tone
			c = c.lightened(fmod(row * 0.37, 0.12) - 0.04)
			# seams between planks
			if in_plank == 0 or in_plank == plank - 1:
				c = c.darkened(0.45)
			elif in_plank == 1:
				c = c.lightened(0.08)
			# bevelled frame
			var d := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if d < edge:
				c = c.darkened(0.55) if d == 0 else (c.lightened(0.18) if (x < edge or y < edge) else c.darkened(0.3))
			c.a = 1.0
			img.set_pixel(x, y, c)
	if nails:
		for p in [Vector2i(10, 10), Vector2i(w - 11, 10), Vector2i(10, h - 11), Vector2i(w - 11, h - 11)]:
			_nail(img, p)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _nail(img: Image, c: Vector2i) -> void:
	for y in range(-4, 5):
		for x in range(-4, 5):
			var r := sqrt(x * x + y * y)
			if r > 3.6:
				continue
			var shade := 0.25 + 0.5 * clampf(1.0 - (x + y + 4) / 8.0, 0.0, 1.0)
			var col := Color(0.72, 0.6, 0.38).darkened(1.0 - shade)
			if r > 2.8:
				col = Color(0.12, 0.08, 0.05)
			img.set_pixel(c.x + x, c.y + y, col)


## Old paper: cream with blotches, burnt edges.
static func parchment(w: int, h: int, seed_value: int = 3) -> ImageTexture:
	var key := "parch%d|%d|%d" % [w, h, seed_value]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var blot := _noise(seed_value, 0.012)
	var fine := _noise(seed_value + 1, 0.25)
	var base := Color(0.93, 0.86, 0.68)
	for y in h:
		for x in w:
			var n := blot.get_noise_2d(x, y) * 0.5 + 0.5
			var c := base.lerp(Color(0.82, 0.7, 0.48), n * 0.5)
			c = c.darkened(fine.get_noise_2d(x, y) * 0.04 + 0.02)
			var d := float(mini(mini(x, y), mini(w - 1 - x, h - 1 - y)))
			var wobble := blot.get_noise_2d(x * 3.0, y * 3.0) * 6.0
			var burn := clampf(1.0 - (d + wobble) / 16.0, 0.0, 1.0)
			c = c.lerp(Color(0.45, 0.28, 0.12), burn * burn * 0.85)
			c.a = 1.0 if d + wobble > 1.0 else 0.0
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## A round brass knob (slider grabbers).
static func brass_knob(r: int) -> ImageTexture:
	var key := "knob%d" % r
	if _cache.has(key):
		return _cache[key]
	var s := r * 2 + 2
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var dx := x - r - 0.5
			var dy := y - r - 0.5
			var d := sqrt(dx * dx + dy * dy)
			if d > r:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var light := clampf(0.55 - (dx + dy) / (r * 2.2), 0.0, 1.0)
			var c := Color(0.55, 0.38, 0.12).lerp(Color(1.0, 0.86, 0.45), light)
			if d > r - 1.5:
				c = Color(0.22, 0.13, 0.04)
			elif d < r * 0.35:
				c = c.darkened(0.15)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## The printed card behind an instrument's needle: aged cream, darker toward
## the rim where the bezel shades it. `d` is how big it's drawn; it's painted
## at twice that so it stays sharp scaled up.
static func dial_face(d: int) -> ImageTexture:
	var key := "dial%d" % d
	if _cache.has(key):
		return _cache[key]
	var s := d * 2
	var r := s * 0.5
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var blot := _noise(41, 0.01)
	var fine := _noise(42, 0.2)
	var base := Color(0.96, 0.91, 0.77)
	for y in s:
		for x in s:
			var dx := x + 0.5 - r
			var dy := y + 0.5 - r
			var dist := sqrt(dx * dx + dy * dy)
			if dist > r:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var c := base.lerp(Color(0.86, 0.76, 0.55), (blot.get_noise_2d(x, y) * 0.5 + 0.5) * 0.45)
			c = c.darkened(fine.get_noise_2d(x, y) * 0.03 + 0.015)
			# the bezel's shadow, heavier at the top where the light's cut off
			var rim := clampf(1.0 - (r - dist) / (r * 0.16), 0.0, 1.0)
			c = c.darkened(rim * rim * (0.45 - 0.2 * dy / r))
			c.a = clampf(r - dist, 0.0, 1.0)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Toggle switch icons for check buttons.
static func toggle(on: bool) -> ImageTexture:
	var key := "toggle%s" % on
	if _cache.has(key):
		return _cache[key]
	var w := 52
	var h := 26
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track := Color(0.85, 0.62, 0.18) if on else Color(0.18, 0.13, 0.1)
	var knob_x := w - 13 if on else 13
	for y in h:
		for x in w:
			var c := Color(0, 0, 0, 0)
			# pill track
			var cx := clampi(x, 13, w - 13)
			var d := Vector2(x - cx, y - 12.5).length()
			if d < 12.5:
				c = track if d < 11.0 else Color(0.1, 0.06, 0.03)
			var kd := Vector2(x - knob_x, y - 12.5).length()
			if kd < 9.5:
				var light := clampf(0.6 - (x - knob_x + y - 12.5) / 20.0, 0.0, 1.0)
				c = Color(0.75, 0.7, 0.62).lerp(Color(1, 0.98, 0.92), light)
				if kd > 8.5:
					c = Color(0.2, 0.15, 0.1)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func box_from(tex: Texture2D, margin: int, content: Vector4 = Vector4(16, 10, 16, 10)) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margin
	sb.texture_margin_right = margin
	sb.texture_margin_top = margin
	sb.texture_margin_bottom = margin
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.content_margin_left = content.x
	sb.content_margin_top = content.y
	sb.content_margin_right = content.z
	sb.content_margin_bottom = content.w
	return sb
