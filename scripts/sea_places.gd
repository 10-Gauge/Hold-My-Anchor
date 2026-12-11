class_name SeaPlaces
extends Node3D
## The islands and sea-floor places out on the open sea, each at a fixed
## spot in the same frame as Sites.sea_pos. Lives under the scenery's
## world_root, so it moves with the sea; each place is built the first time
## the camera comes within reach and hidden again when it's far off.
##
## footprints() and loot_zones() are plain data for the rest of the game:
## what a hull should steer round, and what turns up where.

const PLACES := [
	{"id": "palm_key", "name": "Palm Key", "kind": "desert", "pos": Vector2(-720, 600), "depth": 0.0, "footprint": 44.0},
	{"id": "smoke_island", "name": "Smoke Island", "kind": "volcano", "pos": Vector2(760, 260), "depth": 0.0, "footprint": 82.0},
	{"id": "fort_brass", "name": "Fort Brass", "kind": "military", "pos": Vector2(-60, -430), "depth": 0.0, "footprint": 60.0},
	{"id": "coral_garden", "name": "Coral Garden", "kind": "reef", "pos": Vector2(-640, 490), "depth": 6.0},
	{"id": "galleons_grave", "name": "Galleon's Grave", "kind": "galleon", "pos": Vector2(-590, 430), "depth": 9.0},
	{"id": "gannet", "name": "Wreck of the Gannet", "kind": "freighter", "pos": Vector2(540, 760), "depth": 17.0},
	{"id": "the_gullet", "name": "The Gullet", "kind": "trench", "pos": Vector2(-820, -80), "depth": 10.0},
	{"id": "lost_trawler", "name": "The Lost Trawler", "kind": "trawler", "pos": Vector2(380, -560), "depth": 11.0},
]

## Built within this far of the camera, shown within SHOW of it.
const BUILD := 650.0
const SHOW := 600.0

## The deck-side water height (World.FLOAT_LEVEL): under way the world sits
## lower by the scenery's lift, so the sea is this far above its y = 0 plus that.
const FLOAT_LEVEL := 1.35

var scenery: Node3D
var _built: Dictionary = {}   # id -> Node3D


## Where a boat can't go, in sea coordinates: the islands' shorelines as
## circles (keep a margin, the coast wobbles by about a tenth).
static func footprints() -> Array:
	var out: Array = []
	for p: Dictionary in PLACES:
		if p.has("footprint"):
			out.append({"id": p["id"], "name": p["name"], "center": p["pos"], "radius": p["footprint"]})
	return out


## Where each kind of loot belongs: a circle in sea coordinates, how deep the
## bottom is there (metres below the surface), the theme and the model kinds
## LootModels draws for it. The harbour shallows are the rubbish tip; island
## beaches wash up shells, crates and bottles; each wreck has its own.
static func loot_zones() -> Array:
	var out: Array = []
	var dock := Sites.sea_pos(Sites.DOCK)
	out.append({"id": "harbour_shallows", "theme": "shallows", "center": dock, "radius": 140.0, "depth": [0.5, 4.0]})
	out.append({"id": "fort_brass_jetty", "theme": "shallows", "center": Vector2(-54, -380), "radius": 30.0, "depth": [0.5, 4.0]})
	for p: Dictionary in PLACES:
		var theme := ""
		var r := 40.0
		match p["kind"]:
			"desert", "volcano", "military":
				theme = "beach"
				r = float(p["footprint"]) + 25.0
			"reef":
				theme = "reef"
			"galleon":
				theme = "old_wreck"
				r = 28.0
			"freighter", "trawler":
				theme = "new_wreck"
				r = 30.0 if p["kind"] == "freighter" else 18.0
			"trench":
				theme = "trench"
				r = 75.0
		var depth: Array = [0.0, 3.0] if theme == "beach" else [float(p["depth"]), float(p["depth"]) + (26.0 if theme == "trench" else 2.0)]
		out.append({"id": p["id"], "theme": theme, "center": p["pos"], "radius": r, "depth": depth})
	for z: Dictionary in out:
		z["kinds"] = kinds_for(str(z["theme"]))
	return out


static func kinds_for(theme: String) -> Array:
	var out: Array = []
	for k: String in LootModels.KINDS:
		if LootModels.KINDS[k] == theme:
			out.append(k)
	return out


static func place(id: String) -> Dictionary:
	for p: Dictionary in PLACES:
		if p["id"] == id:
			return p
	return {}


func _ready() -> void:
	name = "SeaPlaces"


func _process(_delta: float) -> void:
	if scenery == null:
		return
	var site: int = scenery.get("site")
	if site < 0:
		return
	# world_root's origin is the spot the scenery was built for
	var here := Sites.sea_pos(site)
	var lift: float = scenery.get("_lift")
	position = Vector3(-here.x, FLOAT_LEVEL + lift, -here.y)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for p: Dictionary in PLACES:
		var at: Vector2 = p["pos"]
		var local := Vector3(at.x, -float(p["depth"]), at.y)
		var d := eye.distance_to(global_transform * local)
		var node: Node3D = _built.get(p["id"])
		if node == null:
			if d < BUILD:
				node = build(p)
				node.position = local
				add_child(node)
				_built[p["id"]] = node
			continue
		node.visible = d < SHOW


## One place's scenery, its sea level (or seabed) at y = 0.
static func build(p: Dictionary) -> Node3D:
	var n: Node3D
	match p["kind"]:
		"desert": n = Islands.desert()
		"volcano": n = Islands.volcano()
		"military": n = Islands.military()
		"reef": n = Seabed.reef()
		"galleon": n = Seabed.galleon()
		"trench": n = Seabed.trench()
		"trawler": n = Seabed.trawler_wreck()
		"freighter":
			n = Node3D.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = 7412
			n.add_child(Seabed.floor_patch(48.0, Color(0.55, 0.52, 0.42), rng, 0.5))
			n.add_child(Seabed.freighter())
		_: n = Node3D.new()
	n.name = str(p["id"]).to_pascal_case()
	n.set_meta("place", p["id"])
	return n
