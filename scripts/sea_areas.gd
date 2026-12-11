class_name SeaAreas
## The islands and dive spots out past the salvage grounds: the lie of the
## land and the seabed at each, what the water's like down there, where the
## air's trapped in the wreck, and what lies about in the shallows and the
## deeps. Everything is in the spot's own space: her anchorage at the origin,
## +z towards the land, and the sea standing at SEA_Y (out here she floats at
## her marks; the tide never leaves her on the mud).
##
## The scenery (AreaArt) and the host's loot both read the ground from here,
## so what you see is what the finds lie on.

const SEA_Y := 1.35  # World.FLOAT_LEVEL
const PIER_EDGE := 11.2  # Scenery.QUAY_EDGE: the jetty's face she ties up to

# --- The islands ----------------------------------------------------------------------

const PALM_C := Vector2(100.0, 40.0)
const PALM_R := Vector2(72.0, 56.0)
const OASIS := Vector2(106.0, 44.0)
const POND_Y := 2.75

const EMBER_C := Vector2(190.0, 40.0)
const EMBER_R := 150.0
const CRATER_Y := 66.0
const LAVA_Y := 67.0
const VILLAGE := Vector2(70.0, 22.0)
const SHRINE := Vector2(118.0, 36.0)
const SHRINE_Y := 23.5
## the stone stair from the village up to the shrine terrace, corner by corner
const STAIR_PATH := [Vector2(80.0, 26.0), Vector2(92.0, 12.0), Vector2(104.0, 18.0), Vector2(108.0, 34.0), Vector2(116.0, 36.0)]

const GANNET_C := Vector2(118.0, 34.0)
const GANNET_R := 80.0
const STORE_POS := Vector2(54.0, 9.0)  # Gannet Arms, at the head of the jetty
const STORE_Y := 2.9
const BUNKER_POS := Vector2(132.0, 40.0)

## how long each island's jetty runs in from her side (x from PIER_EDGE)
const PIER_END := {7: 54.0, 8: 48.0, 9: 44.0}

# --- The dive spots -------------------------------------------------------------------

## The Calloway lies on her starboard bilge off the anchorage. Ship space:
## x along her (bow +x), y up from the keel, z across (port +z).
const WRECK_POS := Vector3(4.0, -18.0, 52.0)
const WRECK_YAW := 0.32
const WRECK_LIST := 0.12
const SHIP_LEN := 56.0
const SHIP_BEAM := 10.0
const SHIP_DEPTH := 8.0
const TANK_TOP := 1.0   # hold floors
const TWEEN := 4.5      # the tween deck
const HOUSE_LEVELS := [8.0, 10.8, 13.6, 16.4]  # main deck, boat deck, bridge, roof

## The galleon on the reef's edge, in two pieces.
const GALLEON_POS := Vector3(-30.0, -13.6, 124.0)
const GALLEON_YAW := -0.55

const TRENCH_Z := 52.0

static var _noise := {}


static func _n(seed_value: int, x: float, z: float, freq: float) -> float:
	var n: FastNoiseLite = _noise.get(seed_value)
	if n == null:
		n = FastNoiseLite.new()
		n.seed = seed_value
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 4
		n.frequency = 1.0
		_noise[seed_value] = n
	return n.get_noise_2d(x * freq, z * freq)


# --- The ground ------------------------------------------------------------------------

## Height of the ground (land or seabed) at a point in the spot's space.
static func height(id: int, x: float, z: float) -> float:
	match id:
		7: return _palm(x, z)
		8: return _ember(x, z)
		9: return _gannet(x, z)
		10: return _wreck_bed(x, z)
		11: return _trench(x, z)
		12: return _reef(x, z)
	return -12.0


## The open seabed past an island's shelf: `o` metres out from the waterline.
static func _offshore(o: float, x: float, z: float, steep: float, floor_y: float) -> float:
	var h := SEA_Y - o * steep
	if h > -2.6:
		return h
	var past := o - (SEA_Y + 2.6) / steep
	# a sandy shelf, then down over the edge to the open floor
	var shelf := -2.6 - past * 0.05 + _n(5, x, z, 0.12) * 0.25
	var t := smoothstep(14.0, 48.0, past)
	return lerpf(shelf, floor_y + _n(6, x, z, 0.03) * 0.9, t)


static func _palm(x: float, z: float) -> float:
	var p := Vector2(x, z) - PALM_C
	var a := p.angle()
	var warp := 1.0 + 0.11 * _n(71, cos(a) * 1.3, sin(a) * 1.3, 1.0) + 0.035 * _n(72, x, z, 0.05)
	var e := Vector2(p.x / PALM_R.x, p.y / PALM_R.y).length() / warp
	var s := (1.0 - e) * 62.0  # metres in from the waterline
	var h: float
	if s >= 0.0:
		# a long beach, then dunes
		h = SEA_Y + minf(s, 13.0) * 0.15
		var dune := (0.5 + 0.5 * _n(73, x, z, 0.035)) * 4.4 + 0.7 * _n(74, x, z, 0.11)
		h += smoothstep(13.0, 30.0, s) * maxf(dune, 0.3)
	else:
		h = _offshore(-s, x, z, 0.3, -13.5)
	# the oasis: a hollow with a spring in the bottom
	var r := Vector2(x, z).distance_to(OASIS)
	if r < 28.0:
		var bowl := 2.2 + pow(r / 20.0, 2.0) * 2.7 + _n(75, x, z, 0.2) * 0.15
		h = lerpf(h, minf(h, bowl), smoothstep(28.0, 13.0, r))
	return h


static func _ember(x: float, z: float) -> float:
	var p := Vector2(x, z) - EMBER_C
	var a := p.angle()
	var warp := 1.0 + 0.07 * _n(81, cos(a) * 1.5, sin(a) * 1.5, 1.0)
	var rr := p.length() / warp
	var h: float
	if rr < 19.0:
		h = CRATER_Y + _n(82, x, z, 0.2) * 0.4
	elif rr < 27.0:
		h = lerpf(CRATER_Y, 84.0 + _n(83, x, z, 0.1) * 2.5, smoothstep(19.0, 27.0, rr))
	elif rr < 106.0:
		var t := (rr - 27.0) / 79.0
		h = 7.0 + 77.0 * pow(1.0 - t, 1.6)
		# lava gullies running down the cone, and lumps of old flows
		var gully := _n(84, cos(a) * 7.0, sin(a) * 7.0, 1.0) + 0.5 * _n(85, x, z, 0.05)
		h += gully * 5.5 * t * (1.0 - t) * 4.0
	elif rr < 141.0:
		h = lerpf(7.0, 2.9, (rr - 106.0) / 35.0) + 0.8 * _n(86, x, z, 0.06)
	elif rr < 150.0:
		h = lerpf(2.9, SEA_Y, (rr - 141.0) / 9.0)
	else:
		h = _offshore(rr - 150.0, x, z, 0.42, -18.0)
	# the village clearing by the jetty
	var v := Vector2(x, z).distance_to(VILLAGE)
	if v < 26.0:
		h = lerpf(h, 3.9 + _n(87, x, z, 0.15) * 0.15, smoothstep(26.0, 15.0, v))
	# the shrine terrace, and the stair cut up to it
	var sd := Vector2(x, z).distance_to(SHRINE)
	if sd < 13.0:
		h = lerpf(h, SHRINE_Y, smoothstep(13.0, 7.5, sd))
	var on := stair_at(Vector2(x, z))
	if on.y < 4.5:
		h = lerpf(h, on.x - 0.05, smoothstep(4.5, 2.0, on.y))
	return h


## Where a point is against the volcano's stair: [the stair's height there,
## how far off it the point is].
static func stair_at(p: Vector2) -> Vector2:
	var total := 0.0
	for i in STAIR_PATH.size() - 1:
		total += (STAIR_PATH[i + 1] as Vector2).distance_to(STAIR_PATH[i])
	var best := Vector2(0.0, INF)
	var run := 0.0
	var y0 := 3.95
	for i in STAIR_PATH.size() - 1:
		var a: Vector2 = STAIR_PATH[i]
		var b: Vector2 = STAIR_PATH[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best.y:
			best = Vector2(lerpf(y0, SHRINE_Y, (run + ab.length() * t) / total), d)
		run += ab.length()
	return best


static func _gannet(x: float, z: float) -> float:
	var p := Vector2(x, z) - GANNET_C
	var a := p.angle()
	var warp := 1.0 + 0.13 * _n(91, cos(a) * 1.6, sin(a) * 1.6, 1.0) + 0.04 * _n(92, x, z, 0.06)
	var s := GANNET_R - p.length() / warp
	# a cove on the west side where the jetty comes in, and cliffs all round
	var cove := smoothstep(0.62, 0.32, absf(angle_difference(a, PI - 0.12)))
	var h: float
	if s >= 0.0:
		var top := 14.0 + 2.6 * _n(93, x, z, 0.03) + 3.0 * smoothstep(40.0, 70.0, s)
		var cliff := lerpf(SEA_Y + 0.5, top, smoothstep(0.0, 6.5, s))
		cliff += _n(94, x, z, 0.25) * 0.7 * smoothstep(0.0, 3.0, s)
		var beach := SEA_Y + minf(s, 11.0) * 0.13 + maxf(s - 11.0, 0.0) * 0.32
		h = lerpf(cliff, minf(beach, top), cove)
	else:
		h = _offshore(-s, x, z, lerpf(0.7, 0.28, cove), -15.0)
	# a level pad for Gannet Arms
	var g := Vector2(x, z).distance_to(STORE_POS)
	if g < 16.0:
		h = lerpf(h, STORE_Y - 0.05, smoothstep(16.0, 10.0, g))
	return h


static func _wreck_bed(x: float, z: float) -> float:
	var h := -11.0 - smoothstep(-10.0, 55.0, z) * 6.0
	h += _n(101, x, z, 0.02) * 1.1 + _n(102, x * 0.4, z * 1.6, 0.35) * 0.12
	# the scour round her hull
	var w := Vector2(x, z) - Vector2(WRECK_POS.x, WRECK_POS.z)
	var along := w.rotated(WRECK_YAW)
	var hull := Vector2(maxf(absf(along.x) - SHIP_LEN * 0.5, 0.0), maxf(absf(along.y) - SHIP_BEAM * 0.5, 0.0)).length()
	h -= smoothstep(9.0, 0.0, hull) * 0.8
	return h


static func trench_line(x: float) -> float:
	return TRENCH_Z + 16.0 * sin(x / 60.0) + 6.0 * _n(113, x, 0.0, 0.01)


static func _trench(x: float, z: float) -> float:
	var rim := -10.5 + _n(111, x, z, 0.03) * 0.9 + maxf(_n(112, x, z, 0.06), 0.0) * 2.2
	var hw := 15.0 + 5.0 * _n(114, x, 0.0, 0.02)
	var d := absf(z - trench_line(x))
	var floor_y := -46.0 + 2.5 * _n(116, x, z, 0.03)
	floor_y = lerpf(floor_y, -13.0, smoothstep(140.0, 210.0, absf(x)))
	var t := smoothstep(hw + 7.0, hw - 4.0, d)
	# steep walls with ledges stepped down them
	var stepped := t + 0.07 * sin(t * PI * 6.0)
	var h := lerpf(rim, floor_y, clampf(stepped, 0.0, 1.0))
	h += _n(115, x, z, 0.09) * 2.4 * t * (1.0 - t) * 4.0
	return h


static func _reef(x: float, z: float) -> float:
	var lagoon := -7.5 + _n(121, x, z, 0.04) * 0.4
	var reef := -3.0 + 1.6 * _n(122, x, z, 0.025) + 0.5 * _n(123, x, z, 0.12)
	# sand channels winding through the coral
	var chan := smoothstep(0.18, 0.42, _n(124, x, z, 0.035))
	reef = lerpf(reef, -6.8 + _n(125, x, z, 0.1) * 0.3, chan)
	var edge := 128.0 + 10.0 * _n(126, x, 0.0, 0.015)
	var on_reef := smoothstep(14.0, 34.0, z) * (1.0 - smoothstep(edge - 16.0, edge, z))
	var h := lerpf(lagoon, reef, on_reef)
	if z > edge - 16.0:
		var down := lerpf(-9.0, -25.0, smoothstep(edge - 16.0, edge + 40.0, z)) + _n(127, x, z, 0.05) * 1.4
		h = minf(h, down)
	# a bed for the galleon on the slope
	var g := Vector2(x, z).distance_to(Vector2(GALLEON_POS.x, GALLEON_POS.z))
	if g < 26.0:
		h = lerpf(h, GALLEON_POS.y + 0.2 + _n(128, x, z, 0.2) * 0.3, smoothstep(26.0, 14.0, g))
	return h


## Roughly how steep the ground is at a point (rise over run).
static func slope(id: int, x: float, z: float) -> float:
	var e := 0.6
	var dx := height(id, x + e, z) - height(id, x - e, z)
	var dz := height(id, x, z + e) - height(id, x, z - e)
	return Vector2(dx, dz).length() / (2.0 * e)


# --- Where she can't sail -------------------------------------------------------------

static func land_rects(id: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	match id:
		7: _ellipse_rects(out, PALM_C, PALM_R * 0.9)
		8: _ellipse_rects(out, EMBER_C, Vector2(EMBER_R, EMBER_R) * 0.93)
		9: _ellipse_rects(out, GANNET_C, Vector2(GANNET_R, GANNET_R) * 0.86)
	if PIER_END.has(id):
		# the jetty she ties up beside goes last
		out.append(Rect2(Vector2(PIER_EDGE, -4.0), Vector2(float(PIER_END[id]) - PIER_EDGE, 8.0)))
	return out


static func _ellipse_rects(out: Array[Rect2], c: Vector2, r: Vector2) -> void:
	for k in [[1.0, 0.5], [0.5, 1.0], [0.85, 0.8]]:
		var half := Vector2(r.x * float(k[0]), r.y * float(k[1]))
		out.append(Rect2(c - half, half * 2.0))


# --- The water ------------------------------------------------------------------------

## What it's like under the surface here: [fog colour, how far you can see (m),
## how quickly the light goes with depth].
static func water_look(id: int) -> Array:
	match id:
		7, 12: return [Color(0.1, 0.55, 0.6), 46.0, 0.028]
		8: return [Color(0.06, 0.32, 0.42), 30.0, 0.04]
		9: return [Color(0.08, 0.36, 0.42), 30.0, 0.04]
		10: return [Color(0.07, 0.32, 0.36), 26.0, 0.045]
		11: return [Color(0.03, 0.18, 0.32), 24.0, 0.055]
	return [Color(0.12, 0.3, 0.28), 14.0, 0.06]


## Pockets of air trapped in the wreck: [centre, radius] in the spot's space.
## Get your head in one and you can breathe.
static func air_pockets(id: int) -> Array:
	if id != 10:
		return []
	return [
		[ship_to_site(Vector3(-17.5, 15.2, 0.0)), 2.2],  # the top of the wheelhouse
		[ship_to_site(Vector3(21.0, 7.4, 0.0)), 1.9],  # under the fo'c'sle head
		[ship_to_site(Vector3(-4.0, 7.3, 3.6)), 1.5],  # up under the main deck, aft end of number 2
	]


static func ship_xf() -> Transform3D:
	var b := Basis(Vector3.UP, WRECK_YAW) * Basis(Vector3.RIGHT, WRECK_LIST)
	return Transform3D(b, WRECK_POS)


static func ship_to_site(p: Vector3) -> Vector3:
	return ship_xf() * p


static func galleon_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, GALLEON_YAW) * Basis(Vector3.BACK, 0.18), GALLEON_POS)


# --- What lies about -------------------------------------------------------------------

## What turns up where, by kind of place: [find id, how common].
const TABLES := {
	# off a beach: shells and whatever the sea brings in
	"beach": [["scallop", 10], ["cowrie", 7], ["conch", 4], ["seaglass", 6], ["bottlemsg", 2], ["driftcrate", 3], ["coconut", 6], ["plasticbottle", 2]],
	"volcanic": [["obsidian", 8], ["cowrie", 5], ["scallop", 5], ["tiki", 2], ["bottlemsg", 1], ["coconut", 4], ["conch", 2]],
	# the old garrison's leavings
	"military": [["casings", 10], ["dogtag", 3], ["ammotin", 4], ["helmet", 2], ["can", 6], ["bottle", 4], ["bolt", 4]],
	# litter near anywhere people live or work
	"trash": [["can", 10], ["plasticbottle", 8], ["bleach", 4], ["flipflop", 5], ["bottle", 5], ["boot", 4], ["tin", 3]],
	"reef": [["cowrie", 8], ["conch", 5], ["pearl", 3], ["seaglass", 5], ["coins", 3], ["blackpearl", 1], ["lure", 3]],
	"galleon": [["cannonball", 10], ["doubloon", 6], ["skull", 3], ["goblet", 2], ["flintlock", 2], ["spyglass", 2], ["goldbar", 1], ["coins", 6]],
	# the Calloway's holds and cabins
	"steamer": [["porthole", 4], ["rum", 6], ["biscuits", 6], ["sextant", 2], ["watch", 2], ["compass", 3], ["lantern", 3], ["captcap", 2], ["bottle", 4]],
	"steamer_bed": [["coal", 10], ["bolt", 6], ["chain", 5], ["porthole", 2], ["bottle", 4], ["rum", 2]],
	"trench_rim": [["chain", 6], ["bolt", 4], ["cannonball", 4], ["bottle", 3], ["key", 3], ["lantern", 1]],
	"trench_ledge": [["cannonball", 5], ["doubloon", 3], ["spyglass", 2], ["flintlock", 2], ["skull", 2], ["porthole", 2]],
	# the trawler that went down by the trench rim not so long ago
	"trawler": [["phone", 4], ["sunglasses", 4], ["reel", 3], ["can", 5], ["flipflop", 2], ["lure", 4], ["plasticbottle", 3]],
	"trench_deep": [["divehelmet", 3], ["goldbar", 2], ["blackpearl", 2], ["astrolabe", 1], ["goblet", 2], ["doubloon", 4], ["crown", 1]],
}

## Where the finds lie at each spot: table, how many, then where:
##   "ring": [centre, inner r, outer r], with "depth": [lowest, highest] ground
##   "points": fixed spots (in the spot's space) for the wreck's insides
static func loot_zones(id: int) -> Array:
	match id:
		7:
			return [
				{"table": "beach", "count": 18, "ring": [PALM_C, 50.0, 100.0], "depth": [-3.2, 0.9]},
				{"table": "reef", "count": 6, "ring": [PALM_C, 70.0, 130.0], "depth": [-13.0, -5.0]},
			]
		8:
			return [
				{"table": "volcanic", "count": 16, "ring": [EMBER_C, 135.0, 185.0], "depth": [-3.5, 0.9]},
				{"table": "trash", "count": 4, "ring": [Vector2(30.0, 0.0), 0.0, 30.0], "depth": [-12.0, 0.9]},
				{"table": "reef", "count": 5, "ring": [EMBER_C, 160.0, 210.0], "depth": [-17.0, -6.0]},
			]
		9:
			return [
				{"table": "military", "count": 15, "ring": [Vector2(38.0, 4.0), 0.0, 48.0], "depth": [-8.0, 0.9]},
				{"table": "trash", "count": 6, "ring": [GANNET_C, 60.0, 115.0], "depth": [-14.0, 0.9]},
			]
		10:
			var pts: Array = []
			for p in SHIP_LOOT:
				pts.append(ship_to_site(p))
			return [
				{"table": "steamer", "count": SHIP_LOOT.size(), "points": pts},
				{"table": "steamer_bed", "count": 12, "ring": [Vector2(WRECK_POS.x, WRECK_POS.z), 14.0, 44.0], "depth": [-20.0, -10.0]},
				{"table": "trash", "count": 4, "ring": [Vector2.ZERO, 6.0, 28.0], "depth": [-20.0, -9.0]},
			]
		11:
			return [
				{"table": "trench_rim", "count": 10, "ring": [Vector2(0.0, TRENCH_Z), 10.0, 80.0], "depth": [-13.0, -8.0]},
				{"table": "trench_ledge", "count": 9, "ring": [Vector2(0.0, TRENCH_Z), 0.0, 120.0], "depth": [-34.0, -16.0], "flat": 0.45},
				{"table": "trench_deep", "count": 11, "ring": [Vector2(0.0, TRENCH_Z), 0.0, 130.0], "depth": [-60.0, -40.0]},
				{"table": "trawler", "count": 6, "ring": [Vector2(-96.0, trench_line(-96.0) - 30.0), 2.0, 14.0], "depth": [-16.0, -6.0]},
			]
		12:
			var gal: Array = []
			for p in GALLEON_LOOT:
				gal.append(galleon_xf() * p)
			return [
				{"table": "reef", "count": 16, "ring": [Vector2(0.0, 70.0), 0.0, 90.0], "depth": [-6.0, -1.2]},
				{"table": "galleon", "count": GALLEON_LOOT.size(), "points": gal},
				{"table": "galleon", "count": 7, "ring": [Vector2(GALLEON_POS.x, GALLEON_POS.z), 8.0, 26.0], "depth": [-18.0, -10.0]},
			]
	return []


## Spots inside the Calloway where something's lying (ship space).
const SHIP_LOOT := [
	# number 1 hold, on the tank top and the tween deck
	Vector3(15.0, TANK_TOP, -2.5), Vector3(11.0, TANK_TOP, 3.0), Vector3(17.5, TWEEN, 3.6), Vector3(10.0, TWEEN, -3.7),
	# number 2 hold
	Vector3(2.0, TANK_TOP, 2.0), Vector3(-6.0, TANK_TOP, -2.8), Vector3(-1.0, TWEEN, -3.7), Vector3(-7.5, TWEEN, 3.7),
	# engine room
	Vector3(-14.0, 1.6, -3.0), Vector3(-19.0, TWEEN, 3.4),
	# the deckhouse: mess, galley, cabins, wheelhouse, chart room
	Vector3(-14.5, 8.0, -2.5), Vector3(-20.0, 8.0, 2.5), Vector3(-16.0, 10.8, -2.6), Vector3(-21.0, 10.8, 2.4),
	Vector3(-17.0, 13.6, 2.6), Vector3(-19.5, 13.6, -1.0),
	# under the fo'c'sle
	Vector3(22.0, 5.2, 1.5),
]

## Spots in and round the galleon's two halves (galleon space: x along her).
const GALLEON_LOOT := [
	Vector3(-9.0, 1.3, 1.0), Vector3(-11.0, 3.5, -1.2), Vector3(-6.5, 1.4, -1.6), Vector3(-13.0, 6.0, 0.4),
	Vector3(8.0, 0.9, 1.4), Vector3(11.5, 1.1, -0.6), Vector3(4.0, 0.7, 2.5),
]


## The host's spread of finds for a visit: [[find id, spot], ...].
static func roll_loot(id: int, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for zone: Dictionary in loot_zones(id):
		var table: Array = TABLES[str(zone["table"])]
		var count := int(zone["count"])
		if zone.has("points"):
			var pts: Array = zone["points"]
			for p: Vector3 in pts:
				# not every spot every time
				if rng.randf() < 0.8:
					out.append([_pick(table, rng), p])
			continue
		var ring: Array = zone["ring"]
		var c: Vector2 = ring[0]
		var lo := float(ring[1])
		var hi := float(ring[2])
		var depth: Array = zone["depth"]
		var flat := float(zone.get("flat", 99.0))
		var placed := 0
		var tries := 0
		while placed < count and tries < count * 60:
			tries += 1
			var a := rng.randf() * TAU
			var r := sqrt(lerpf(lo * lo, hi * hi, rng.randf()))
			var p := c + Vector2(cos(a), sin(a)) * r
			var h := height(id, p.x, p.y)
			if h < float(depth[0]) or h > float(depth[1]) or h > SEA_Y - 0.25:
				continue
			if flat < 90.0 and slope(id, p.x, p.y) > flat:
				continue
			if _clear_of_boat(p):
				out.append([_pick(table, rng), Vector3(p.x, h, p.y)])
				placed += 1
	return out


static func _clear_of_boat(p: Vector2) -> bool:
	return not (absf(p.x) < 7.0 and absf(p.y) < 11.0)


static func _pick(table: Array, rng: RandomNumberGenerator) -> String:
	var total := 0
	for e: Array in table:
		total += int(e[1])
	var roll := rng.randi() % maxi(total, 1)
	for e: Array in table:
		roll -= int(e[1])
		if roll < 0:
			return str(e[0])
	return str(table[0][0])
