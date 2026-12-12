class_name Sites
## Salvage spots the barge can sail to at high tide. Each has its own mix of
## big salvage, pays more the further it is from the fuel dock (so the good
## stuff needs a bigger tank), and opens up once the crew has hauled enough
## big stuff aboard.

const SalvageScript := preload("res://scripts/salvage.gd")

const SITES := [
	{"id": 0, "name": "Mudlark Bay", "unlock": 0,
		"blurb": "Home waters, right off the harbour. A bit of everything.",
		"pool": ["car", "car", "piano", "piano", "safe", "vending", "rowboat", "rowboat", "bike", "trolley", "outboard", "lobsterpot", "lobsterpot"],
		"pay": 1.0, "finds": 1.0, "chart": Vector2(0.36, 0.64),
		"mud_dark": Color(0.32, 0.25, 0.18), "mud_light": Color(0.58, 0.48, 0.35)},
	{"id": 1, "name": "Bonehulk Shoal", "unlock": 3, "needs": {"boat": 2},
		"blurb": "A graveyard of old fishing boats. Rowboats galore, and pianos (nobody knows why).",
		"pool": ["rowboat", "rowboat", "rowboat", "rowboat", "piano", "piano", "car", "lobsterpot", "lobsterpot", "outboard"],
		"pay": 1.15, "finds": 1.2, "chart": Vector2(0.75, 0.42),
		"mud_dark": Color(0.38, 0.32, 0.23), "mud_light": Color(0.68, 0.59, 0.44)},
	{"id": 2, "name": "Rustbucket Reach", "unlock": 8, "needs": {"boat": 2},
		"blurb": "Where the scrapyard barge went down. Cars, safes and vending machines. Heavy metal.",
		"pool": ["car", "car", "car", "safe", "safe", "vending", "vending", "vending", "trolley", "trolley", "bike"],
		"pay": 1.3, "finds": 1.1, "chart": Vector2(0.2, 0.35),
		"mud_dark": Color(0.25, 0.22, 0.19), "mud_light": Color(0.46, 0.41, 0.34)},
	{"id": 3, "name": "Saltmere Edge", "unlock": 15, "needs": {"boat": 3, "tank": 1},
		"blurb": "The drowned edge of old Saltmere town. Posh junk, posher money.",
		"pool": ["piano", "piano", "safe", "safe", "safe", "vending", "car"],
		"pay": 1.6, "finds": 1.3, "deep": 0.8, "chart": Vector2(0.55, 0.08),
		"mud_dark": Color(0.27, 0.28, 0.2), "mud_light": Color(0.5, 0.5, 0.38)},
	{"id": 4, "name": "Harbour Dock", "unlock": 0, "dock": true,
		"blurb": "Tie up at the quay and shop at Harbour Supply Co. Nothing to dig here.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.64, 0.8),
		"mud_dark": Color(0.32, 0.25, 0.18), "mud_light": Color(0.58, 0.48, 0.35)},
	# the drowned town itself, far out past the edge (see Story for the pages)
	{"id": 5, "name": "Saltmere High Street", "unlock": 15, "needs": {"boat": 3, "tank": 2, "pages": 7},
		"blurb": "Cobbles, lamp posts and roofless shop fronts. Each visit there's one piece of the old town to raise.",
		"pool": ["piano", "piano", "safe", "safe", "vending", "car", "car"],
		"landmarks": ["clock", "statue", "vault", "bandstand"],
		"pay": 1.9, "finds": 1.5, "deep": 1.6, "chart": Vector2(0.86, 0.07),
		"mud_dark": Color(0.26, 0.26, 0.22), "mud_light": Color(0.52, 0.5, 0.42)},
	{"id": 6, "name": "Bell Tower Deeps", "unlock": 15, "needs": {"boat": 3, "tank": 3, "barge": 2, "pages": 11},
		"blurb": "The foot of the drowned church. Somewhere under the tower, the Saltmere Bell.",
		"pool": ["piano", "safe", "safe", "vending", "car", "car"],
		"landmarks": ["bell"],
		"pay": 2.1, "finds": 1.6, "deep": 2.4, "chart": Vector2(0.13, 0.05),
		"mud_dark": Color(0.22, 0.23, 0.21), "mud_light": Color(0.45, 0.45, 0.4)},
	# Out past the salvage grounds: islands to put in at and dive spots to
	# drop anchor over (see SeaAreas for what's there). No mud, no tide bell.
	{"id": 7, "name": "Palm Key", "unlock": 0, "needs": {"boat": 2}, "kind": "island", "quay": true,
		"blurb": "A sandbar with an oasis in the middle. Palms, dunes, an old jetty and nobody home.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.97, 0.25),
		"mud_dark": Color(0.55, 0.47, 0.33), "mud_light": Color(0.86, 0.78, 0.6)},
	{"id": 8, "name": "Ember Isle", "unlock": 0, "needs": {"boat": 3}, "kind": "island", "quay": true,
		"blurb": "A smoking volcano. Whoever carved the totems and lit the torches is long gone.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.05, 0.86),
		"mud_dark": Color(0.16, 0.15, 0.15), "mud_light": Color(0.3, 0.28, 0.27)},
	{"id": 9, "name": "Fort Gannet", "unlock": 0, "needs": {"boat": 2}, "kind": "island", "quay": true, "store": "gunsmith",
		"blurb": "An old coastal fort. Gannet Arms sells army surplus out of the guardhouse: shotgun gear and diving kit.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.5, 0.27),
		"mud_dark": Color(0.35, 0.33, 0.28), "mud_light": Color(0.6, 0.57, 0.5)},
	{"id": 10, "name": "Wreck of the Calloway", "unlock": 0, "needs": {"boat": 2}, "kind": "dive",
		"blurb": "A coaster that went down in a gale in '58. Her holds are open and her cabins are full of the crew's things.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.97, 0.95),
		"mud_dark": Color(0.45, 0.42, 0.34), "mud_light": Color(0.7, 0.66, 0.52)},
	{"id": 11, "name": "Blackwater Trench", "unlock": 0, "needs": {"boat": 3}, "kind": "dive",
		"blurb": "A crack in the seabed forty-odd metres deep. Ships have been dropping things down it for three hundred years.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.03, 0.5),
		"mud_dark": Color(0.28, 0.27, 0.25), "mud_light": Color(0.48, 0.46, 0.41)},
	{"id": 12, "name": "Parrotfish Reef", "unlock": 0, "needs": {"boat": 2}, "kind": "dive",
		"blurb": "Warm shallow coral, and on its edge the bones of a Spanish galleon nobody's ever found the gold from.",
		"pool": [], "pay": 1.0, "finds": 0.0, "chart": Vector2(0.99, 0.5),
		"mud_dark": Color(0.6, 0.55, 0.42), "mud_light": Color(0.9, 0.85, 0.7)},
]

## What the crew has that the far spots ask for. World keeps this up to date:
## tank and barge upgrade levels, and Ledger pages found.
static var progress := {"boat": 3, "tank": 0, "barge": 0, "pages": 0}

const NEED_NAMES := {"boat": ["", "a dinghy", "the fishing boat", "the salvage barge"],
	"tank": ["", "Spare jerrycans", "the Long-range tank", "the Ocean bunker"],
	"barge": ["", "the Bow deck extension", "the Heavy-lift deck"]}

const DOCK := 4


static func count() -> int:
	return SITES.size()


static func get_site(id: int) -> Dictionary:
	return SITES[clampi(id, 0, SITES.size() - 1)]


static func site_name(id: int) -> String:
	return str(get_site(id)["name"])


static func unlocked(id: int, hauls: int) -> bool:
	return gate_reason(id, hauls).is_empty()


## Why the crew can't sail somewhere yet, or "" if they can.
static func gate_reason(id: int, hauls: int) -> String:
	if Settings.dev_mode():
		return ""
	var site := get_site(id)
	if hauls < int(site["unlock"]):
		return "Haul %d big lifts first" % int(site["unlock"])
	var needs: Dictionary = site.get("needs", {})
	for key in ["boat", "tank", "barge"]:
		if int(progress.get(key, 0)) < int(needs.get(key, 0)):
			return "Needs %s" % NEED_NAMES[key][int(needs[key])]
	var pages := int(needs.get("pages", 0))
	if int(progress.get("pages", 0)) < pages:
		return "Needs %d Ledger pages (got %d)" % [pages, int(progress.get("pages", 0))]
	return ""


## One-off pieces of the old town still waiting at a spot, in the order they turn up.
static func landmarks(id: int) -> Array:
	return get_site(id).get("landmarks", [])


static func pay_mult(id: int) -> float:
	return float(get_site(id)["pay"])


static func finds_mult(id: int) -> float:
	return float(get_site(id)["finds"])


## Extra metres of water over the mud at high tide: the far spots lie further
## down the shelf, so the tide stands deeper over them.
static func deep(id: int) -> float:
	return float(get_site(id).get("deep", 0.0))


static func is_dock(id: int) -> bool:
	return bool(get_site(id).get("dock", false))


## "dig" for the salvage spots, "dock", "island" or "dive".
static func kind(id: int) -> String:
	var site := get_site(id)
	if bool(site.get("dock", false)):
		return "dock"
	return str(site.get("kind", "dig"))


## An island or a dive spot: somewhere to put in at, with no mud to dig and no
## tide to ring for.
static func is_area(id: int) -> bool:
	var k := kind(id)
	return k == "island" or k == "dive"


## Somewhere she ties up alongside (the dock, an island's jetty) rather than
## anchoring off.
static func has_quay(id: int) -> bool:
	return is_dock(id) or bool(get_site(id).get("quay", false))


## Which shop is ashore here, if any ("gunsmith" at the fort).
static func store(id: int) -> String:
	return str(get_site(id).get("store", ""))


## A kind from the spot's pool. `small_bias` (0..1) is the chance of only
## drawing the small stuff a cherry picker can lift, for crews on small boats.
static func pick_kind(id: int, rng: RandomNumberGenerator, small_bias: float = 0.0) -> String:
	var pool: Array = get_site(id)["pool"]
	if small_bias > 0.0 and rng.randf() < small_bias:
		var small := pool.filter(func(k: String) -> bool: return bool(SalvageScript.KINDS.get(k, {}).get("small", false)))
		if not small.is_empty():
			return str(small[rng.randi() % small.size()])
	return str(pool[rng.randi() % pool.size()])


# --- Where everything is on the open sea ---------------------------------------------
# The barge really sails between spots now. Each spot has an anchorage on one
# big sea, laid out like the chart: north is -z, the home coast is south (+z).
# At anchor the barge faces +z, bow towards that spot's shore, and the spot's
# scenery is built around it.

## metres of sea per chart unit
const SEA_SCALE := 1800.0
## how close (m) the barge has to be to its anchorage to drop the hook there
const ANCHOR_RADIUS := 45.0
## the shore and the land behind it, relative to the anchorage: no sailing in here
## (the box round all of it; the autopilot steers round this)
const LAND_MIN := Vector2(-160.0, 60.0)
const LAND_MAX := Vector2(160.0, 215.0)
## how far the hull reaches past her middle when she noses into something
const HULL_REACH := 8.0
## the edge of the known world
const SEA_RADIUS := 1500.0


static func sea_pos(id: int) -> Vector2:
	var c: Vector2 = get_site(id)["chart"]
	return Vector2((c.x - 0.5) * SEA_SCALE, (c.y - 0.5) * SEA_SCALE)


## The spot whose anchorage is nearest to a point on the sea.
static func nearest(pos: Vector2) -> int:
	var best := 0
	var best_d := INF
	for i in count():
		var d := pos.distance_to(sea_pos(i))
		if d < best_d:
			best_d = d
			best = i
	return best


## The solid ground at each spot, in the spot's own space (x across, y = z
## toward the coast), measured off the shore the scenery actually builds (see
## scenery.gd _build_far_shores), so nothing stops the boat that you can't see.
static var _land: Dictionary = {}
## the box round each spot's land, so far-off spots are skipped quickly
static var _land_box: Dictionary = {}


static func set_land(id: int, rects: Array[Rect2]) -> void:
	_land[id] = rects
	if rects.is_empty():
		_land_box.erase(id)
		return
	var box := rects[0]
	for r in rects:
		box = box.merge(r)
	_land_box[id] = box


## The land at a spot; a rough guess until the scenery has measured it.
static func land_rects(id: int) -> Array[Rect2]:
	if _land.has(id):
		return _land[id]
	var out: Array[Rect2] = []
	if is_area(id):
		return SeaAreas.land_rects(id)
	match id:
		1, 2, 3, 5, 6:
			out.append(Rect2(Vector2(-150.0, 66.0), Vector2(304.0, 144.0)))
		_:
			out.append(Rect2(Vector2(-145.0, 72.0), Vector2(260.0, 98.0)))
	if is_dock(id):
		out.append(Rect2(Vector2(11.2, -30.0), Vector2(40.0, 60.0)))
	return out


## The box round all of a spot's land, in its own space.
static func land_box(id: int) -> Rect2:
	if _land_box.has(id):
		return _land_box[id]
	if is_area(id):
		# the islands' land is known up front (SeaAreas)
		var rects := SeaAreas.land_rects(id)
		var box := Rect2()
		for i in rects.size():
			box = rects[i] if i == 0 else box.merge(rects[i])
		_land_box[id] = box
		return box
	return Rect2(LAND_MIN, LAND_MAX - LAND_MIN)


## True if this point (barge centre) would put her hull on the land at spot `id`.
static func on_land(id: int, pos: Vector2, reach: float = HULL_REACH) -> bool:
	var local := pos - sea_pos(id)
	if not land_box(id).grow(reach + 1.0).has_point(local):
		return false
	var rects := land_rects(id)
	for i in rects.size():
		# the quay or jetty is the last one: she ties up right alongside it
		var grow := minf(0.5, reach) if has_quay(id) and i == rects.size() - 1 else reach
		if rects[i].grow(grow).has_point(local):
			return true
	return false


## The land at a spot within `radius` of a sea position, as sea-space rects.
static func land_near(id: int, pos: Vector2, radius: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var here := sea_pos(id)
	var local := pos - here
	if not land_box(id).grow(radius).has_point(local):
		return out
	for r in land_rects(id):
		if r.grow(radius).has_point(local):
			out.append(Rect2(r.position + here, r.size))
	return out
