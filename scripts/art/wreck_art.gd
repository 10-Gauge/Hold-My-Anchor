class_name WreckArt
## The Calloway: a 56 m steam coaster sunk upright on a sandy bed, listing a
## little. A shell burst a hole in her port side at number 2 hold, big enough
## to swim through, and every space inside can be walked: stairs between the
## tank tops, tween decks and main deck in each hold, doorways through the
## bulkheads, the engine room's platforms, stairs up the outside of the
## deckhouse to the boat deck and the bridge, and a companionway down into
## the fo'c'sle. Her foremast still breaks the surface.
##
## Ship space (see SeaAreas): x along her (bow +x), y up from the keel, z
## across (port +z).

const L := SeaAreas.SHIP_LEN
const DECK := SeaAreas.SHIP_DEPTH
const TT := SeaAreas.TANK_TOP
const TW := SeaAreas.TWEEN
const LV := SeaAreas.HOUSE_LEVELS

## the transverse bulkheads (x), aft to fore
const BULKHEADS := [-22.5, -10.5, 5.5, 19.0]
## hatch openings on deck and tween deck: [x from, x to], all 6 m wide
const HATCHES := [[-7.0, 2.0], [8.5, 16.0]]
const HATCH_HALF := 3.0
## every stair aboard: [from, to, width]. Decks leave a well over each.
const STAIRS := [
	[Vector3(-9.4, TT, -3.9), Vector3(-5.0, TW, -3.9), 1.0],  # number 2 hold, up to the tween deck
	[Vector3(4.4, TW, 3.9), Vector3(-0.6, DECK, 3.9), 1.0],  # and on up to the main deck
	[Vector3(6.6, TT, -3.9), Vector3(11.0, TW, -3.9), 1.0],  # number 1 hold
	[Vector3(17.9, TW, 3.9), Vector3(13.5, DECK, 3.9), 1.0],
	[Vector3(-11.6, 1.6, -2.15), Vector3(-15.6, TW, -2.15), 0.9],  # engine room floor to the platforms
	[Vector3(-21.8, TW, 3.3), Vector3(-17.6, DECK, 3.3), 0.9],  # platforms up into the deckhouse
	[Vector3(-10.2, DECK, 4.45), Vector3(-14.6, 10.8, 4.45), 0.9],  # outside, main deck to the boat deck
	[Vector3(-12.2, 10.8, -4.3), Vector3(-16.4, 13.6, -4.3), 0.9],  # boat deck to the bridge
	[Vector3(17.6, TW, 1.4), Vector3(19.4, 5.2, 1.4), 1.0],  # tween deck through into the fo'c'sle
	[Vector3(24.0, 5.2, -1.5), Vector3(22.0, DECK, -1.5), 0.9],  # fo'c'sle companionway
]

## the shell hole, port side: x and y (ship space)
const BREACH := Rect2(-7.5, 1.6, 7.0, 4.6)

static var _m := {}


static func beam(x: float) -> float:
	var half := SeaAreas.SHIP_BEAM * 0.5
	if x > 12.0:
		return maxf(half * sqrt(maxf(1.0 - pow((x - 12.0) / 16.2, 2.0), 0.0)), 0.12)
	if x < -20.0:
		return half * (1.0 - pow((-20.0 - x) / 8.0, 2.0) * 0.42)
	return half


static func _mat(key: String) -> Material:
	if _m.has(key):
		return _m[key]
	var m: Material
	match key:
		"hull": m = AreaArt.tex_mat("hullpaint", Color(0.42, 0.36, 0.33), 0.25, 0.85, 0.25)
		"plate": m = AreaArt.tex_mat("rust", Color(0.62, 0.5, 0.42), 0.4, 0.8, 0.45)
		"deck": m = AreaArt.tex_mat("wood", Color(0.42, 0.38, 0.32), 0.6, 0.95)
		"house": m = AreaArt.tex_mat("hullpaint", Color(0.72, 0.7, 0.64), 0.35, 0.85, 0.15)
		"tread": m = AreaArt.tex_mat("rust", Color(0.5, 0.46, 0.4), 1.0, 0.7, 0.6)
		"growth": m = AreaArt.rock_material("stone", Color(0.5, 0.56, 0.42))
		"brass":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.5, 0.42, 0.22)
			s.metallic = 0.8
			s.roughness = 0.45
			m = s
		_: m = Fort._mat(key)
	_m[key] = m
	return m


## Hides the shapes `ship` gained from child `first` on (not kit props or the
## lifeboat, which are models already) and, when `name` is given, adds that
## finished model in ship space. Colliders stay. False when the model isn't
## there, so the shapes keep showing.
static func _swap_from(ship: Node3D, first: int, name: String, extra: Array = []) -> bool:
	if not ResourceLoader.exists("res://models/custom/%s.glb" % name):
		return false
	var kids := ship.get_children()
	for i in range(first, kids.size()):
		var c: Node = kids[i]
		if c is GeometryInstance3D or c in extra:
			(c as Node3D).visible = false
	return true


static func _add_model(ship: Node3D, name: String) -> void:
	var made := Props.custom_model(name)
	if made != null:
		ship.add_child(made)


static func calloway(root: Node3D) -> void:
	var ship := Node3D.new()
	ship.name = "Calloway"
	ship.transform = SeaAreas.ship_xf()
	root.add_child(ship)
	var body := StaticBody3D.new()
	body.name = "SolidWreck"
	ship.add_child(body)
	_hull(ship, body)
	_decks(ship, body)
	for st: Array in STAIRS:
		stair(ship, body, st[0], st[1], float(st[2]))
	_bulkheads(ship, body)
	_hold_stairs(ship, body)
	_engine_room(ship, body)
	_deckhouse(ship, body)
	_forecastle(ship, body)
	_rig(ship, body)
	_cargo(ship, body)
	_growth(ship)
	# the hull, decks, bulkheads, rooms, stairs and rails as one finished
	# model; the walkable collision above is untouched
	Props.shell_swap(ship, ship, "shell_calloway")
	_seabed(root)


# --- Shell ----------------------------------------------------------------------------

static func _hull(ship: Node3D, body: StaticBody3D) -> void:
	var shell := SeafloorArt._hull_shell(beam, -L * 0.5, L * 0.5, DECK, 1.6, -99.0, 99.0, BREACH, 64)
	SeafloorArt._add_shell(ship, body, shell, _mat("hull"))
	# the transom: a flat plate closing the stern
	var tb := beam(-L * 0.5)
	AreaArt.block(ship, Vector3(0.12, DECK - 1.0, tb * 2.0 - 0.4), Transform3D(Basis(), Vector3(-L * 0.5 + 0.05, (DECK + 1.0) * 0.5, 0)), _mat("hull"), body)
	AreaArt.block(ship, Vector3(0.14, 1.4, tb * 2.0 - 2.6), Transform3D(Basis(), Vector3(-L * 0.5 + 0.05, 0.9, 0)), _mat("hull"), body)
	# bent plates curling in round the breach and the scorched edge
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010
	for k in 16:
		var t := k / 16.0 * TAU
		var p := BREACH.get_center() + Vector2(cos(t) * BREACH.size.x * 0.52, sin(t) * BREACH.size.y * 0.52)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.3, 1.1), rng.randf_range(-0.5, 0.5)))
		var psz := Vector3(rng.randf_range(0.5, 1.2), rng.randf_range(0.4, 0.9), 0.05)
		var pxf := Transform3D(b, Vector3(p.x, p.y, beam(p.x) - 0.3))
		var bent := Props.custom_model("scrap_panel")
		if bent != null:
			# the panel lies flat along x and z; stand it on edge like the plate
			bent.transform = pxf * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
			bent.scale = Vector3(psz.x, 1.0, psz.y / 0.6)
			ArtKit.tint(bent, Color(0.6, 0.46, 0.38))
			ship.add_child(bent)
		else:
			AreaArt.block(ship, psz, pxf, _mat("plate"))
	# frames showing through the hole
	for k in 5:
		var x := BREACH.position.x + 0.9 + k * 1.3
		AreaArt.block(ship, Vector3(0.12, BREACH.size.y + 0.6, 0.3), Transform3D(Basis(), Vector3(x, BREACH.get_center().y, beam(x) - 0.2)), _mat("plate"))
	# rubbing strake, bulwark and rail along the sheer
	for s in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for k in 29:
			var x := -L * 0.5 + 0.5 + k * (L - 1.2) / 28.0
			pts.append(Vector3(x, DECK - 0.15, s * (beam(x) + 0.03)))
			rr.append(0.09)
		ship.add_child(ArtKit.tube(pts, rr, _mat("plate"), 5))
		var rail := PackedVector3Array()
		var rr2 := PackedFloat32Array()
		for k in 29:
			var x := -L * 0.5 + 0.5 + k * (L - 1.2) / 28.0
			rail.append(Vector3(x, DECK + 1.0, s * (beam(x) - 0.05)))
			rr2.append(0.04)
		ship.add_child(ArtKit.tube(rail, rr2, _mat("plate"), 5))
		for k in 40:
			var x := -L * 0.5 + 1.0 + k * (L - 2.5) / 39.0
			if k % 7 == 3:
				continue  # stanchions rusted away
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x, DECK, s * (beam(x) - 0.05)), Vector3(x, DECK + 1.0, s * (beam(x) - 0.05))]), PackedFloat32Array([0.025, 0.025]), _mat("plate"), 4))
	# her name, on both bows and across the stern
	for s in [-1.0, 1.0]:
		var nm := _name_label("CALLOWAY", 0.011)
		nm.position = Vector3(19.0, DECK - 1.0, s * (beam(19.0) + 0.05))
		nm.rotation.y = 0.0 if s > 0.0 else PI
		ship.add_child(nm)
	var stern_name := _name_label("CALLOWAY\nGLASGOW", 0.008)
	stern_name.position = Vector3(-L * 0.5 - 0.05, DECK - 1.6, 0)
	stern_name.rotation.y = -PI / 2
	ship.add_child(stern_name)
	# rudder and propeller
	var screw_from := ship.get_child_count()
	AreaArt.block(ship, Vector3(1.6, 3.6, 0.2), Transform3D(Basis(Vector3.UP, 0.4), Vector3(-L * 0.5 - 0.9, 2.2, 0)), _mat("plate"), body)
	var hub := ArtKit.lathe(PackedVector2Array([Vector2(0.0, -0.4), Vector2(0.35, -0.3), Vector2(0.35, 0.3), Vector2(0.0, 0.45)]), _mat("brass"), 10)
	hub.rotation.z = PI / 2
	hub.position = Vector3(-L * 0.5 + 0.1, 1.8, 0)
	ship.add_child(hub)
	for k in 4:
		var a := k * TAU / 4.0 + 0.3
		var blade := AreaArt.block(ship, Vector3(0.08, 1.1, 0.55), Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, 0.4), Vector3(-L * 0.5 + 0.1, 1.8, 0) + Vector3(0, cos(a), sin(a)) * 0.75), _mat("brass"))
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _swap_from(ship, screw_from, "cal_screw"):
		_add_model(ship, "cal_screw")


static func _name_label(text: String, px: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = px
	l.modulate = Color(0.85, 0.82, 0.7)
	l.outline_size = 0
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# --- Decks ----------------------------------------------------------------------------

## A deck at `y` from x0 to x1, plated in 1.5 m strips across the hull, leaving
## the hatches open (if `hatches`), openings over stairs (`cuts`: rects of
## x, z) and the odd strip rusted through.
static func _deck(ship: Node3D, body: StaticBody3D, y: float, x0: float, x1: float, hatches: bool, inset: float, mat: String, rot_seed: int, cuts: Array = []) -> void:
	var x := x0
	var step := 1.5
	while x < x1 - 0.01:
		var xe := minf(x + step, x1)
		var xm := (x + xe) * 0.5
		var half := minf(beam(x), beam(xe)) - inset
		if half <= 0.2:
			x = xe
			continue
		# the spans across that stay plated
		var holes: Array = []
		if hatches:
			for h: Array in HATCHES:
				if xm > float(h[0]) and xm < float(h[1]):
					holes.append(Vector2(-HATCH_HALF, HATCH_HALF))
		for c: Rect2 in cuts:
			if xe > c.position.x and x < c.end.x:
				holes.append(Vector2(c.position.y, c.end.y))
		if rot_seed > 0 and absf(sin(xm * 7.13 + rot_seed)) > 0.93:
			holes.append(Vector2(-half * 0.5, half * 0.5))  # rusted through
		holes.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var z := -half
		for hole: Vector2 in holes:
			if hole.x > z + 0.05:
				_plate(ship, body, x, xe, z, minf(hole.x, half), y, mat)
			z = maxf(z, hole.y)
		if half > z + 0.05:
			_plate(ship, body, x, xe, z, half, y, mat)
		x = xe


## Wells for every stair that comes up to a deck at height `y`.
static func _wells(y: float) -> Array:
	var out: Array = []
	for st: Array in STAIRS:
		var b: Vector3 = st[1]
		var a: Vector3 = st[0]
		if absf(maxf(a.y, b.y) - y) < 0.05:
			out.append(_well(a, b, float(st[2])))
	return out


static func _plate(ship: Node3D, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float, y: float, mat: String) -> void:
	AreaArt.block(ship, Vector3(x1 - x0, 0.12, z1 - z0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, y - 0.06, (z0 + z1) * 0.5)), _mat(mat), body)


## The opening a deck needs over a stair climbing from `a` to `b` (along x).
static func _well(a: Vector3, b: Vector3, w: float) -> Rect2:
	var xa := minf(a.x, b.x) - 0.2
	var xb := maxf(a.x, b.x) + 0.2
	return Rect2(xa, a.z - w * 0.5 - 0.1, xb - xa, w + 0.2)


static func _decks(ship: Node3D, body: StaticBody3D) -> void:
	# main deck, end to end, hatches open (their covers long gone)
	_deck(ship, body, DECK, -L * 0.5 + 0.2, 19.0, true, 0.05, "deck", 3, _wells(DECK))
	# hold floors and the tween decks: tween decks only round the hatch
	# opening, so you can see and swim straight down
	_deck(ship, body, TT, -10.5, 5.5, false, 0.6, "plate", 0)
	_deck(ship, body, TT, 5.5, 19.0, false, 0.6, "plate", 0)
	_deck(ship, body, TW, -10.5, 5.5, true, 0.05, "plate", 0, _wells(TW))
	_deck(ship, body, TW, 5.5, 19.0, true, 0.05, "plate", 0, _wells(TW))
	# hatch coamings on the main deck
	for h: Array in HATCHES:
		var xa: float = h[0]
		var xb: float = h[1]
		for s in [-1.0, 1.0]:
			AreaArt.block(ship, Vector3(xb - xa + 0.3, 0.7, 0.15), Transform3D(Basis(), Vector3((xa + xb) * 0.5, DECK + 0.35, s * HATCH_HALF)), _mat("plate"), body)
		for xx in [xa, xb]:
			AreaArt.block(ship, Vector3(0.15, 0.7, HATCH_HALF * 2.0), Transform3D(Basis(), Vector3(xx, DECK + 0.35, 0)), _mat("plate"), body)
		# a couple of hatch beams still across
		AreaArt.block(ship, Vector3(0.2, 0.3, HATCH_HALF * 2.0), Transform3D(Basis(), Vector3(xa + (xb - xa) * 0.35, DECK + 0.55, 0)), _mat("plate"), body)


# --- Bulkheads --------------------------------------------------------------------------

## Each bulkhead has a doorway at the hold floor and another on the tween deck,
## so you can walk the length of her inside.
static func _bulkheads(ship: Node3D, body: StaticBody3D) -> void:
	for i in BULKHEADS.size():
		var x: float = BULKHEADS[i]
		var half := beam(x) - 0.05
		var doors: Array = []
		if i < 3:
			doors.append([TT, 1.6 if i != 0 else 2.0])
		doors.append([TW, 1.4])
		if i == 3:
			doors = [[TW, 1.4]]
		_bulkhead(ship, body, x, half, doors)


## A bulkhead across at `x`, `half` wide each side, with doorways [floor y,
## z centre] 1.2 m wide and 2.1 m tall.
static func _bulkhead(ship: Node3D, body: StaticBody3D, x: float, half: float, doors: Array) -> void:
	var y := 0.4
	var spans: Array = []
	for d: Array in doors:
		spans.append([float(d[0]), float(d[0]) + 2.1, float(d[1])])
	spans.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for s: Array in spans:
		var y0: float = s[0]
		var y1: float = s[1]
		var zc: float = s[2]
		if y0 > y:
			AreaArt.block(ship, Vector3(0.1, y0 - y, half * 2.0), Transform3D(Basis(), Vector3(x, (y + y0) * 0.5, 0)), _mat("plate"), body)
		# either side of the door
		var zl := zc - 0.6
		var zr := zc + 0.6
		if zl > -half:
			AreaArt.block(ship, Vector3(0.1, y1 - y0, zl + half), Transform3D(Basis(), Vector3(x, (y0 + y1) * 0.5, (zl - half) * 0.5)), _mat("plate"), body)
		if zr < half:
			AreaArt.block(ship, Vector3(0.1, y1 - y0, half - zr), Transform3D(Basis(), Vector3(x, (y0 + y1) * 0.5, (zr + half) * 0.5)), _mat("plate"), body)
		# a heavy frame round the doorway
		for zz in [zl, zr]:
			AreaArt.block(ship, Vector3(0.18, 2.1, 0.1), Transform3D(Basis(), Vector3(x, (y0 + y1) * 0.5, zz)), _mat("tread"))
		AreaArt.block(ship, Vector3(0.18, 0.12, 1.3), Transform3D(Basis(), Vector3(x, y1, zc)), _mat("tread"))
		y = y1
	if y < DECK:
		AreaArt.block(ship, Vector3(0.1, DECK - y, half * 2.0), Transform3D(Basis(), Vector3(x, (y + DECK) * 0.5, 0)), _mat("plate"), body)
	# stiffeners up the face
	for k in 5:
		var z := -half + (k + 0.5) * half * 2.0 / 5.0
		AreaArt.block(ship, Vector3(0.22, DECK - 0.6, 0.08), Transform3D(Basis(), Vector3(x + 0.1, DECK * 0.5 + 0.2, z)), _mat("plate"))


# --- Stairs ---------------------------------------------------------------------------

## A flight of steel stairs from `a` up to `b` (ship space), `w` wide, with
## handrails: treads to look at and a sloping ramp underneath to walk on.
static func stair(ship: Node3D, body: StaticBody3D, a: Vector3, b: Vector3, w: float = 1.0) -> void:
	var run := Vector2(b.x - a.x, b.z - a.z)
	var len := run.length()
	var rise := b.y - a.y
	var yaw := atan2(-run.y, run.x)
	var basis := Basis(Vector3.UP, yaw)
	var steps := maxi(2, int(rise / 0.24))
	for k in steps:
		var t := (k + 0.5) / steps
		var p := a.lerp(b, t)
		var txf := Transform3D(basis, Vector3(p.x, a.y + rise * (k + 1) / steps - 0.03, p.z))
		var tr := Props.custom_model("cal_tread")
		if tr != null:
			tr.transform = txf
			tr.scale = Vector3(len / steps + 0.06, 1.0, w)
			ship.add_child(tr)
		else:
			AreaArt.block(ship, Vector3(len / steps + 0.06, 0.05, w), txf, _mat("tread"))
	var mid := (a + b) * 0.5
	var slope := atan2(rise, len)
	var ramp := basis * Basis(Vector3.BACK, slope)
	AreaArt.add_box(body, Vector3(sqrt(len * len + rise * rise), 0.1, w), Transform3D(ramp, mid + Vector3(0, -0.08, 0)))
	# stringers and rails
	var side := basis * Vector3(0, 0, 1)
	for s in [-1.0, 1.0]:
		var o: Vector3 = side * s * (w * 0.5)
		ship.add_child(ArtKit.tube(PackedVector3Array([a + o + Vector3(0, -0.1, 0), b + o + Vector3(0, -0.1, 0)]), PackedFloat32Array([0.05, 0.05]), _mat("plate"), 4))
		ship.add_child(ArtKit.tube(PackedVector3Array([a + o + Vector3(0, 0.95, 0), b + o + Vector3(0, 0.95, 0)]), PackedFloat32Array([0.025, 0.025]), _mat("plate"), 4))
		for t in [0.0, 0.5, 1.0]:
			var p: Vector3 = a.lerp(b, t) + o
			ship.add_child(ArtKit.tube(PackedVector3Array([p, p + Vector3(0, 0.95, 0)]), PackedFloat32Array([0.02, 0.02]), _mat("plate"), 4))


## In each hold: a flight from the floor up to the tween deck along the
## starboard side, another from the tween deck to the main deck to port.
static func _hold_stairs(ship: Node3D, body: StaticBody3D) -> void:
	for h: Array in [[-10.0, 5.0], [6.0, 18.5]]:
		var xb: float = h[1]
		# hold ladders up the bulkhead as well, for the look of it
		var lx := xb - 0.2
		for s in [-0.25, 0.25]:
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(lx, TT, s), Vector3(lx, DECK, s)]), PackedFloat32Array([0.025, 0.025]), _mat("plate"), 4))
		for k in int((DECK - TT) / 0.35):
			var y := TT + 0.3 + k * 0.35
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(lx, y, -0.25), Vector3(lx, y, 0.25)]), PackedFloat32Array([0.018, 0.018]), _mat("plate"), 4))


# --- Engine room --------------------------------------------------------------------------

static func _engine_room(ship: Node3D, body: StaticBody3D) -> void:
	var x0 := -22.5
	var x1 := -10.5
	var floor_y := 1.6
	_deck(ship, body, floor_y, x0, x1, false, 0.9, "tread", 0)
	# side platforms at tween height, joined across the forward end
	for s in [-1.0, 1.0]:
		AreaArt.block(ship, Vector3(x1 - x0 - 0.2, 0.08, 2.0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, TW - 0.04, s * 3.6)), _mat("tread"), body)
		ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x0 + 0.2, TW + 1.0, s * 2.6), Vector3(x1 - 1.6, TW + 1.0, s * 2.6)]), PackedFloat32Array([0.025, 0.025]), _mat("plate"), 4))
	AreaArt.block(ship, Vector3(1.4, 0.08, 5.2), Transform3D(Basis(), Vector3(x1 - 0.8, TW - 0.04, 0)), _mat("tread"), body)
	# stairs: floor to starboard platform, port platform to the main deck
	# the engine: bedplate, three cylinders on columns, crankcase
	var machinery_from := ship.get_child_count()
	var eng := Node3D.new()
	eng.position = Vector3(-18.3, floor_y, 0)
	ship.add_child(eng)
	AreaArt.block(eng, Vector3(5.4, 0.6, 2.4), Transform3D(Basis(), Vector3(0, 0.3, 0)), _mat("olive"), body)
	for k in 3:
		var cx := -1.8 + k * 1.8
		for s in [-1.0, 1.0]:
			eng.add_child(ArtKit.tube(PackedVector3Array([Vector3(cx, 0.6, s * 0.8), Vector3(cx, 2.6, s * 0.7)]), PackedFloat32Array([0.12, 0.1]), _mat("olive"), 6))
		var r := 0.55 + k * 0.12
		var cyl := ArtKit.lathe(PackedVector2Array([Vector2(r, 2.6), Vector2(r, 4.6), Vector2(r * 0.8, 4.75), Vector2(0.0, 4.8)]), _mat("olive"), 14)
		cyl.position.x = cx
		eng.add_child(cyl)
		eng.add_child(ArtKit.tube(PackedVector3Array([Vector3(cx, 1.0, 0), Vector3(cx, 2.6, 0)]), PackedFloat32Array([0.08, 0.08]), _mat("brass"), 6))
	AreaArt.add_box(body, Vector3(5.4, 4.2, 2.0), Transform3D(Basis(), eng.position + Vector3(0, 2.7, 0)))
	# the boiler forward of it, and its uptake
	var boiler := ArtKit.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.6, 0.05), Vector2(1.7, 0.2), Vector2(1.7, 3.0), Vector2(1.6, 3.15), Vector2(0.0, 3.2)]), _mat("plate"), 18)
	boiler.rotation.z = -PI / 2
	boiler.position = Vector3(-14.1, floor_y + 1.85, 0)
	ship.add_child(boiler)
	AreaArt.add_box(body, Vector3(3.2, 3.3, 3.3), Transform3D(Basis(), Vector3(-12.5, floor_y + 1.85, 0)))
	for k in 3:
		var furnace := ArtKit.lathe(PackedVector2Array([Vector2(0.38, 0.0), Vector2(0.38, 0.05), Vector2(0.0, 0.06)]), _mat("darkconc"), 12)
		furnace.rotation.z = PI / 2
		furnace.position = Vector3(-10.88, floor_y + 1.0 + (k % 2) * 1.0, -0.9 + k * 0.9)
		ship.add_child(furnace)
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(-12.5, floor_y + 3.5, 0), Vector3(-12.8, DECK, 0), Vector3(-15.5, LV[2], 0)]), PackedFloat32Array([0.6, 0.6, 0.7]), _mat("plate"), 10))
	# gauges, pipes, a telegraph, the coal on the floor
	for k in 6:
		var g := ArtKit.lathe(PackedVector2Array([Vector2(0.12, 0), Vector2(0.12, 0.05), Vector2(0.0, 0.06)]), _mat("brass"), 10)
		g.rotation.x = PI / 2
		g.position = Vector3(-21.0 + k * 0.6, TW + 1.4, -4.55)
		ship.add_child(g)
	for k in 3:
		var y := TW + 0.4 + k * 0.5
		ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x0 + 0.3, y, -4.7), Vector3(x1 - 0.3, y, -4.7)]), PackedFloat32Array([0.07, 0.07]), _mat("plate"), 6))
	var tele := ArtKit.lathe(PackedVector2Array([Vector2(0.15, 0), Vector2(0.08, 0.1), Vector2(0.08, 1.0), Vector2(0.3, 1.1), Vector2(0.3, 1.3), Vector2(0.0, 1.35)]), _mat("brass"), 12)
	tele.position = Vector3(-20.0, TW, 3.2)
	ship.add_child(tele)
	if _swap_from(ship, machinery_from, "cal_engine_room", [eng]):
		_add_model(ship, "cal_engine_room")


# --- Deckhouse --------------------------------------------------------------------------

## Three tiers aft: the mess and galley on the main deck, cabins on the boat
## deck, the wheelhouse and chart room on the bridge, the funnel abaft it.
## Doorways at both ends of each tier; stairs up the outside.
static func _deckhouse(ship: Node3D, body: StaticBody3D) -> void:
	_room(ship, body, -23.0, -11.0, 3.9, LV[0], LV[1] - LV[0], [[-11.0, 0.0], [-23.0, 1.6], [-17.0, 3.9]], true)
	_deck(ship, body, LV[1], -24.5, -10.6, false, -0.0, "deck", 5, _wells(LV[1]))
	_room(ship, body, -23.0, -12.0, 3.6, LV[1], LV[2] - LV[1], [[-12.0, -1.0], [-23.0, -1.6], [-18.5, 3.6], [-15.5, -3.6]], false)
	_deck(ship, body, LV[2], -24.0, -11.4, false, -0.3, "deck", 9, _wells(LV[2]))
	_room(ship, body, -21.0, -14.0, 3.2, LV[2], LV[3] - LV[2], [[-21.0, 0.0], [-17.5, -3.2]], true)
	AreaArt.block(ship, Vector3(7.6, 0.16, 7.0), Transform3D(Basis(), Vector3(-17.5, LV[3] + 0.08, 0)), _mat("house"), body)
	# rails round the boat deck and bridge wings
	for lv in [LV[1], LV[2]]:
		for s in [-1.0, 1.0]:
			var z: float = s * (beam(-17.0) + (0.0 if lv == LV[1] else 0.3) - 0.1)
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(-24.0, lv + 1.0, z), Vector3(-11.0, lv + 1.0, z)]), PackedFloat32Array([0.03, 0.03]), _mat("plate"), 4))
			for k in 9:
				var x := -24.0 + k * 1.6
				ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x, lv, z), Vector3(x, lv + 1.0, z)]), PackedFloat32Array([0.02, 0.02]), _mat("plate"), 4))
	# outside stairs: main deck to boat deck to port, boat deck to bridge to starboard
	# the wheelhouse fittings: wheel, binnacle, telegraph, chart table
	var fittings_from := ship.get_child_count()
	var wheel := Node3D.new()
	wheel.position = Vector3(-15.0, LV[2] + 1.2, 0)
	wheel.rotation.y = PI / 2
	ship.add_child(wheel)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	rim.mesh = tm
	rim.material_override = _mat("deck")
	rim.rotation.x = PI / 2
	wheel.add_child(rim)
	for k in 8:
		var a := k * TAU / 8.0
		wheel.add_child(ArtKit.tube(PackedVector3Array([Vector3.ZERO, Vector3(cos(a), sin(a), 0) * 0.66]), PackedFloat32Array([0.03, 0.025]), _mat("deck"), 4))
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(-14.7, LV[2], 0), Vector3(-14.7, LV[2] + 1.2, 0)]), PackedFloat32Array([0.1, 0.08]), _mat("brass"), 8))
	var binn := ArtKit.lathe(PackedVector2Array([Vector2(0.25, 0), Vector2(0.18, 0.2), Vector2(0.18, 1.0), Vector2(0.3, 1.1), Vector2(0.22, 1.35), Vector2(0.0, 1.4)]), _mat("brass"), 12)
	binn.position = Vector3(-16.2, LV[2], 0)
	ship.add_child(binn)
	var tele := ArtKit.lathe(PackedVector2Array([Vector2(0.15, 0), Vector2(0.08, 0.1), Vector2(0.08, 1.0), Vector2(0.3, 1.1), Vector2(0.3, 1.3), Vector2(0.0, 1.35)]), _mat("brass"), 12)
	tele.position = Vector3(-14.8, LV[2], 2.2)
	ship.add_child(tele)
	AreaArt.block(ship, Vector3(1.4, 0.08, 1.0), Transform3D(Basis(), Vector3(-19.8, LV[2] + 0.95, 2.4)), _mat("deck"), body)
	# galley range and mess table on the main deck
	AreaArt.block(ship, Vector3(1.6, 0.9, 0.8), Transform3D(Basis(), Vector3(-21.0, LV[0] + 0.45, -3.2)), _mat("darkconc"), body)
	AreaArt.block(ship, Vector3(3.0, 0.08, 1.0), Transform3D(Basis(), Vector3(-15.5, LV[0] + 0.78, 0.6)), _mat("deck"), body)
	for s in [-1.0, 1.0]:
		AreaArt.block(ship, Vector3(3.0, 0.06, 0.35), Transform3D(Basis(), Vector3(-15.5, LV[0] + 0.45, 0.6 + s * 0.8)), _mat("deck"))
	# bunks in the cabins
	for k in 3:
		var x := -21.8 + k * 2.6
		for b in 2:
			AreaArt.block(ship, Vector3(1.9, 0.1, 0.8), Transform3D(Basis(), Vector3(x, LV[1] + 0.4 + b * 0.9, 3.0)), _mat("deck"), body)
	# the funnel, leaning, with its band
	var fun := Node3D.new()
	fun.position = Vector3(-22.4, LV[2], 0)
	fun.rotation.z = -0.08
	ship.add_child(fun)
	fun.add_child(ArtKit.lathe(PackedVector2Array([Vector2(1.05, 0.0), Vector2(1.05, 5.0), Vector2(1.1, 5.2), Vector2(0.95, 5.25)]), _mat("hull"), 16))
	fun.add_child(ArtKit.lathe(PackedVector2Array([Vector2(1.07, 3.6), Vector2(1.07, 4.5)]), _band(), 16))
	AreaArt.add_box(body, Vector3(2.0, 5.0, 2.0), Transform3D(Basis(), fun.position + Vector3(0, 2.5, 0)))
	# lifeboat davits, one boat still hanging, one fallen to the deck
	for s in [-1.0, 1.0]:
		for x in [-21.5, -16.5]:
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x, LV[2], s * 4.3), Vector3(x, LV[2] + 2.0, s * 4.6), Vector3(x, LV[2] + 2.4, s * 5.4)]), PackedFloat32Array([0.08, 0.07, 0.06]), _mat("plate"), 6))
	if _swap_from(ship, fittings_from, "cal_fittings", [wheel, fun]):
		_add_model(ship, "cal_fittings")
	var boat := Props.rowboat(Color(0.6, 0.55, 0.45))
	boat.position = Vector3(-19.0, LV[2] + 0.6, 5.2)
	boat.rotation = Vector3(0.0, PI / 2, 0.3)
	ship.add_child(boat)


## Ochre funnel band: one more material.
static func _band() -> Material:
	return AreaArt.tex_mat("hullpaint", Color(0.72, 0.42, 0.12), 0.35, 0.8, 0.2)


## A deckhouse tier from x0 to x1, `half` wide, floor at `y`, `h` tall, with
## doorways [x of the wall, z centre]. Ends are at x0/x1, sides at ±half.
## `windows` cuts a row of square ports along the sides.
static func _room(ship: Node3D, body: StaticBody3D, x0: float, x1: float, half: float, y: float, h: float, doors: Array, windows: bool) -> void:
	var t := 0.12
	var dw := 1.1
	var dh := 2.1
	# the ends: walls across at x0 and x1
	for xe in [x0, x1]:
		var zc := INF
		for d: Array in doors:
			if is_equal_approx(float(d[0]), xe):
				zc = float(d[1])
		if zc == INF:
			AreaArt.block(ship, Vector3(t, h, half * 2.0), Transform3D(Basis(), Vector3(xe, y + h * 0.5, 0)), _mat("house"), body)
		else:
			var zl := zc - dw * 0.5
			var zr := zc + dw * 0.5
			AreaArt.block(ship, Vector3(t, h, zl + half), Transform3D(Basis(), Vector3(xe, y + h * 0.5, (zl - half) * 0.5)), _mat("house"), body)
			AreaArt.block(ship, Vector3(t, h, half - zr), Transform3D(Basis(), Vector3(xe, y + h * 0.5, (zr + half) * 0.5)), _mat("house"), body)
			AreaArt.block(ship, Vector3(t, h - dh, dw), Transform3D(Basis(), Vector3(xe, y + (h + dh) * 0.5, zc)), _mat("house"), body)
	# the sides, with a door where one's asked for (keyed by its z)
	for s in [-1.0, 1.0]:
		var z: float = s * half
		var cuts: Array = []
		for d: Array in doors:
			if is_equal_approx(float(d[1]), z) and float(d[0]) > x0 and float(d[0]) < x1:
				cuts.append([float(d[0]) - dw * 0.5, float(d[0]) + dw * 0.5, 0.0, dh])
		if windows:
			var n := int((x1 - x0) / 2.2)
			for k in n:
				var wx := x0 + (k + 0.5) * (x1 - x0) / n
				var clash := false
				for c: Array in cuts:
					if absf(wx - (float(c[0]) + float(c[1])) * 0.5) < 1.4:
						clash = true
				if not clash:
					cuts.append([wx - 0.35, wx + 0.35, 1.1, 1.8])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		var x := x0
		for c: Array in cuts:
			var ca: float = c[0]
			var cb: float = c[1]
			var lo: float = c[2]
			var hi: float = c[3]
			if ca > x:
				AreaArt.block(ship, Vector3(ca - x, h, t), Transform3D(Basis(), Vector3((x + ca) * 0.5, y + h * 0.5, z)), _mat("house"), body)
			AreaArt.block(ship, Vector3(cb - ca, h - hi, t), Transform3D(Basis(), Vector3((ca + cb) * 0.5, y + (h + hi) * 0.5, z)), _mat("house"), body)
			if lo > 0.0:
				AreaArt.block(ship, Vector3(cb - ca, lo, t), Transform3D(Basis(), Vector3((ca + cb) * 0.5, y + lo * 0.5, z)), _mat("house"), body)
			x = cb
		if x < x1:
			AreaArt.block(ship, Vector3(x1 - x, h, t), Transform3D(Basis(), Vector3((x + x1) * 0.5, y + h * 0.5, z)), _mat("house"), body)


# --- Fo'c'sle ---------------------------------------------------------------------------

## The fo'c'sle: crew space under the main deck forward of number 1 hold,
## reached through the bulkhead door from the tween deck or down the
## companionway from the deck; the windlass and the bitts up top.
static func _forecastle(ship: Node3D, body: StaticBody3D) -> void:
	var fy := 5.2
	_deck(ship, body, fy, 19.0, 26.0, false, 0.35, "deck", 0, _wells(fy))
	# the step up from the tween deck to the fo'c'sle floor
	# main deck over it (with the companionway hatch), raised bulwark
	_deck(ship, body, DECK, 19.0, 27.6, false, 0.05, "deck", 0, _wells(DECK))
	# bunks and a table below
	var below_from := ship.get_child_count()
	for k in 2:
		for s in [-1.0, 1.0]:
			AreaArt.block(ship, Vector3(1.9, 0.1, 0.7), Transform3D(Basis(), Vector3(20.6 + k * 2.2, fy + 0.45 + 0.0, s * (beam(20.6 + k * 2.2) - 0.7))), _mat("deck"), body)
	AreaArt.block(ship, Vector3(1.2, 0.08, 0.8), Transform3D(Basis(), Vector3(22.6, fy + 0.75, 0.6)), _mat("deck"), body)
	# windlass, bitts and the chain running to the hawse pipes
	var windlass := ArtKit.lathe(PackedVector2Array([Vector2(0.4, -1.0), Vector2(0.4, 1.0)]), _mat("plate"), 12)
	windlass.rotation.x = PI / 2
	windlass.position = Vector3(25.0, DECK + 0.6, 0)
	ship.add_child(windlass)
	for s in [-1.0, 1.0]:
		ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(25.0, DECK + 0.6, s * 0.8), Vector3(26.5, DECK + 0.1, s * 1.1), Vector3(27.4, DECK - 0.5, s * 1.0)]), PackedFloat32Array([0.08, 0.08, 0.08]), _mat("plate"), 5))
		for x in [-6.0, 4.0, 17.0]:
			for dz in [0.0, 0.5]:
				ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(x, DECK, s * (beam(x) - 0.8) + dz), Vector3(x, DECK + 0.6, s * (beam(x) - 0.8) + dz)]), PackedFloat32Array([0.14, 0.14]), _mat("plate"), 8))
	AreaArt.add_box(body, Vector3(1.0, 1.2, 2.0), Transform3D(Basis(), Vector3(25.0, DECK + 0.6, 0)))
	_swap_from(ship, below_from, "cal_fittings")


# --- Masts and rigging ------------------------------------------------------------------

## The foremast still stands, its top out of the water as a mark; the main
## snapped at the crosstrees and lies across the deck and over the side.
static func _rig(ship: Node3D, body: StaticBody3D) -> void:
	var fx := 17.0
	var rig_from := ship.get_child_count()
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(fx, DECK, 0), Vector3(fx, DECK + 22.0, 0)]), PackedFloat32Array([0.3, 0.18]), _mat("plate"), 10))
	AreaArt.add_box(body, Vector3(0.6, 22.0, 0.6), Transform3D(Basis(), Vector3(fx, DECK + 11.0, 0)))
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(fx, DECK + 14.0, -2.2), Vector3(fx, DECK + 14.0, 2.2)]), PackedFloat32Array([0.1, 0.1]), _mat("plate"), 6))
	# derrick booms off the masts
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(fx - 0.4, DECK + 1.2, 0), Vector3(fx - 6.0, DECK + 1.0, 0.8)]), PackedFloat32Array([0.15, 0.12]), _mat("plate"), 6))
	# shrouds down to the rails
	for s in [-1.0, 1.0]:
		for k in 3:
			var x := fx - 1.0 + k * 1.0
			ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(fx, DECK + 14.0, 0), Vector3(x, DECK + 0.8, s * (beam(x) - 0.1))]), PackedFloat32Array([0.03, 0.03]), _mat("wire"), 3))
	# the main stump and its fallen top
	var mx := 3.5
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(mx, DECK, 0), Vector3(mx, DECK + 9.5, 0)]), PackedFloat32Array([0.3, 0.26]), _mat("plate"), 10))
	AreaArt.add_box(body, Vector3(0.6, 9.5, 0.6), Transform3D(Basis(), Vector3(mx, DECK + 4.75, 0)))
	for k in 6:
		var a := k * TAU / 6.0
		AreaArt.block(ship, Vector3(0.05, 0.6, 0.3), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.5), Vector3(mx + cos(a) * 0.25, DECK + 9.6, sin(a) * 0.25)), _mat("plate"))
	ship.add_child(ArtKit.tube(PackedVector3Array([Vector3(mx + 1.0, DECK + 0.3, -1.0), Vector3(mx - 4.0, DECK + 0.4, -4.6), Vector3(mx - 8.0, DECK - 2.0, -9.0), Vector3(mx - 9.0, -0.5, -13.0)]), PackedFloat32Array([0.24, 0.22, 0.2, 0.17]), _mat("plate"), 8))
	if _swap_from(ship, rig_from, "cal_rig"):
		_add_model(ship, "cal_rig")


# --- Cargo ------------------------------------------------------------------------------

## What she was carrying: crates and drums in number 1, a lorry and coal in
## number 2.
static func _cargo(ship: Node3D, body: StaticBody3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1077
	for k in 10:
		var p := Vector3(rng.randf_range(7.5, 17.5), TT, rng.randf_range(-3.6, 3.6))
		if absf(p.z) > 2.6 and p.x < 12.0:
			continue  # keep the stair clear
		var crate := Kit.make(Props.PH + "wooden_crate_01/wooden_crate_01.gltf", rng.randf_range(0.8, 1.2))
		crate.position = p
		crate.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		ship.add_child(crate)
		AreaArt.add_box(body, Vector3(0.9, 0.9, 0.9), Transform3D(Basis(), p + Vector3(0, 0.45, 0)))
	for k in 6:
		var drum := Kit.make(Props.PH + "wooden_barrels_01/wooden_barrels_01.gltf", 0.95, Kit.HEIGHT)
		drum.position = Vector3(9.0 + k * 0.9, TW, -3.8 - (k % 2) * 0.6)
		drum.rotation.y = k * 1.1
		ship.add_child(drum)
	# a motor car in number 2, shifted over against the side
	var truck := Kit.make(Kit.ROOT + "city/car_stationwagon.gltf", 4.6)
	if truck.get_child_count() > 0:
		truck.position = Vector3(-2.0, TT, -0.4)
		truck.rotation = Vector3(0, 0.15, 0.06)
		ship.add_child(truck)
		AreaArt.add_box(body, Vector3(4.6, 1.7, 2.0), Transform3D(Basis(Vector3.UP, 0.15), Vector3(-2.0, TT + 0.85, -0.4)))
	# coal heaped in the after end of number 2
	var coal := AreaArt.rock_material("stone", Color(0.12, 0.12, 0.13))
	for k in 7:
		AreaArt.boulder(ship, Vector3(-8.6 + rng.randf_range(-1.0, 1.0), TT + 0.1, rng.randf_range(-3.0, 3.0)), Vector3(2.4, 1.2, 2.0), 7000 + k, coal)


# --- Growth -------------------------------------------------------------------------------

## Thirty years on the bottom: weed and anemones on the rails and the deck
## edges, coral crusting the upper works, a curtain of kelp off the foremast.
static func _growth(ship: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1099
	var mat := SeafloorArt.coral_material()
	var spots: Array[Transform3D] = []
	for k in 120:
		var x := rng.randf_range(-27.0, 27.0)
		var s := -1.0 if rng.randf() < 0.5 else 1.0
		var y := DECK + 0.02
		var z := s * (beam(x) - rng.randf_range(0.1, 1.0))
		if rng.randf() < 0.3:
			# up on the deckhouse roofs
			x = rng.randf_range(-23.0, -11.5)
			y = [LV[1], LV[2], LV[3] + 0.16][rng.randi() % 3]
			z = rng.randf_range(-3.0, 3.0)
		spots.append(Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(0.4, 0.9)), Vector3(x, y, z)))
	var meshes := [SeafloorArt.anemone(1, Color(0.9, 0.5, 0.6)), SeafloorArt.brain(2, Color(0.7, 0.62, 0.5)), SeafloorArt.sponge(3, Color(0.85, 0.6, 0.3)), SeafloorArt.fan(2, Color(0.8, 0.35, 0.4))]
	var mats := [mat, mat, mat, mat]
	var kinds := [["anemone", 1, Color(0.9, 0.5, 0.6)], ["brain", 2, Color(0.7, 0.62, 0.5)], ["sponge", 3, Color(0.85, 0.6, 0.3)], ["fan", 2, Color(0.8, 0.35, 0.4)]]
	for m in kinds.size():
		var made := SeafloorArt.coral_model(kinds[m][0], kinds[m][1], kinds[m][2])
		if not made.is_empty():
			meshes[m] = made[0]
			mats[m] = made[1]
	for m in meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[m]
		var mine: Array[Transform3D] = []
		for i in spots.size():
			if i % meshes.size() == m:
				mine.append(spots[i])
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, mine[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[m]
		ship.add_child(mmi)
	# weed on the hull sides: a carpet of tufts
	var tuft := ArtKit.tuft_mesh(1101, 0.35, Color(0.32, 0.4, 0.18), 10)
	var tm := MultiMesh.new()
	tm.transform_format = MultiMesh.TRANSFORM_3D
	tm.mesh = tuft
	tm.instance_count = 260
	for i in 260:
		var x := rng.randf_range(-26.0, 26.0)
		var s := -1.0 if i % 2 else 1.0
		var y := rng.randf_range(2.0, DECK - 0.3)
		var b := Basis(Vector3.RIGHT, -s * PI / 2) * Basis(Vector3.UP, rng.randf() * TAU)
		tm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), Vector3(x, y, s * (beam(x) + 0.02))))
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tm
	tmi.material_override = SeafloorArt._sway_material()
	ship.add_child(tmi)


## Round her on the bed: scattered plates, coal spilled from the breach, a
## lost anchor, and the stern of her other lifeboat.
static func _seabed(root: Node3D) -> void:
	var id := 10
	var dress := Node3D.new()
	dress.name = "Dressing"
	root.add_child(dress)
	var solid := AreaArt.solid_body(dress, "SolidWreckBed")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1111
	var rust := _mat("plate")
	for k in 40:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, 30.0)
		var p := Vector2(SeaAreas.WRECK_POS.x, SeaAreas.WRECK_POS.z) + Vector2(cos(a) * r * 1.6, sin(a) * r)
		var y := SeaAreas.height(id, p.x, p.y)
		var psz := Vector3(rng.randf_range(0.8, 2.2), 0.05, rng.randf_range(0.6, 1.6))
		var pxf := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))), Vector3(p.x, y + 0.05, p.y))
		var lying := Props.custom_model("scrap_panel")
		if lying != null:
			lying.transform = pxf
			lying.scale = Vector3(psz.x, 1.0, psz.z / 0.6)
			ArtKit.tint(lying, Color(0.6, 0.46, 0.38))
			dress.add_child(lying)
		else:
			AreaArt.block(dress, psz, pxf, rust)
	var coal := AreaArt.rock_material("stone", Color(0.12, 0.12, 0.13))
	var breach_site := SeaAreas.ship_to_site(Vector3(BREACH.get_center().x, 0.0, 6.5))
	for k in 14:
		var p := breach_site + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(0.0, 4.0))
		AreaArt.boulder(dress, Vector3(p.x, SeaAreas.height(id, p.x, p.z), p.z), Vector3(1.2, 0.5, 1.0), 7100 + k, coal)
	var anchor := Kit.make("res://models/custom/anchor.glb", 2.0, Kit.HEIGHT)
	var ap := SeaAreas.ship_to_site(Vector3(30.0, 0.0, 6.0))
	anchor.position = Vector3(ap.x, SeaAreas.height(id, ap.x, ap.z) - 0.3, ap.z)
	anchor.rotation = Vector3(1.3, 0.4, 0.0)
	dress.add_child(anchor)
	var boat := Props.rowboat(Color(0.5, 0.48, 0.4))
	var bp := SeaAreas.ship_to_site(Vector3(-24.0, 0.0, -10.0))
	boat.position = Vector3(bp.x, SeaAreas.height(id, bp.x, bp.z) + 0.2, bp.z)
	boat.rotation = Vector3(0.0, 1.0, 2.6)
	dress.add_child(boat)
	# sand ripples, weed and a scatter of rock round about
	SeafloorArt.coral_garden(dress, id, Rect2(-110, -70, 230, 210), 60, 10101,
		func(x: float, z: float, y: float) -> bool: return Vector2(x, z).distance_to(Vector2(SeaAreas.WRECK_POS.x, SeaAreas.WRECK_POS.z)) > 30.0, true)
	SeafloorArt.kelp_forest(dress, id, Rect2(-110, -70, 230, 210), 120, 10201, -16.0, -10.0)
	var stone := AreaArt.rock_material("stone", Color(0.6, 0.58, 0.52))
	for k in 30:
		var x := rng.randf_range(-110.0, 120.0)
		var z := rng.randf_range(-70.0, 140.0)
		if Vector2(x, z).distance_to(Vector2(SeaAreas.WRECK_POS.x, SeaAreas.WRECK_POS.z)) < 34.0 or Vector2(x, z).length() < 14.0:
			continue
		var sz := rng.randf_range(1.2, 4.0)
		AreaArt.boulder(dress, Vector3(x, SeaAreas.height(id, x, z) - sz * 0.3, z), Vector3(sz * 1.3, sz * 0.7, sz), rng.randi(), stone, solid if sz > 2.0 else null)
	# a marker buoy over her
	var buoy := Kit.make(Props.PH + "ocean_buoy/ocean_buoy.gltf", 1.6, Kit.HEIGHT)
	var mp := SeaAreas.ship_to_site(Vector3(-2.0, 0, -9.0))
	buoy.position = Vector3(mp.x, SeaAreas.SEA_Y - 0.6, mp.z)
	dress.add_child(buoy)
