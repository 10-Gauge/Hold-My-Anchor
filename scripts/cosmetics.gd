class_name Cosmetics
## Things to wear, kept in the sea chest in the wheelhouse. None of it is for sale:
## every piece is earned by the crew (hauls landed, tides worked, curios in
## the shelves, whales put back), and once it's earned anyone aboard can
## wear it.
##
## A look is a Dictionary: {"hat": int, "pet": int, "face": int}. Hat -1 means
## the sailor's own hat; pet and face 0 mean none.

## Hats 0-4 are the ones sailors turn up in, so they're always in the chest.
const HATS := [
	{"name": "Woolly beanie", "stat": "", "need": 0},
	{"name": "Captain's cap", "stat": "", "need": 0},
	{"name": "Sou'wester", "stat": "", "need": 0},
	{"name": "Bandana", "stat": "", "need": 0},
	{"name": "Tiny bowler", "stat": "", "need": 0},
	{"name": "Traffic cone", "stat": "hauls", "need": 3},
	{"name": "Rusty bucket", "stat": "tides", "need": 5},
	{"name": "Tricorn", "stat": "hauls", "need": 10},
	{"name": "Admiral's bicorne", "stat": "hauls", "need": 25},
	{"name": "Diving helmet", "stat": "curios", "need": 9},
	{"name": "Bandmaster's cap", "stat": "bandstand", "need": 1},
]
const PETS := [
	{"name": "No pet", "stat": "", "need": 0},
	{"name": "Parrot", "stat": "curios", "need": 6},
	{"name": "Pet gull", "stat": "tides", "need": 10},
	{"name": "Crab (hat-mounted)", "stat": "whales", "need": 1},
]
const FACES := [
	{"name": "Nothing", "stat": "", "need": 0},
	{"name": "Eyepatch", "stat": "tides", "need": 2},
	{"name": "Monocle", "stat": "curios", "need": 3},
	{"name": "Gold hoop & tooth", "stat": "hauls", "need": 15},
]
const STAT_WORDS := {
	"hauls": "Land %d big hauls",
	"tides": "Work %d tides",
	"curios": "Put %d curios on the shelves",
	"whales": "Save %d whale",
	"bandstand": "Rebuild the bandstand on the quay",
}


static func slot_items(slot: String) -> Array:
	match slot:
		"hat": return HATS
		"pet": return PETS
		"face": return FACES
	return []


static func unlocked(slot: String, idx: int, stats: Dictionary) -> bool:
	var items := slot_items(slot)
	if slot == "hat" and idx == -1:
		return true
	if idx < 0 or idx >= items.size():
		return false
	var item: Dictionary = items[idx]
	if str(item["stat"]).is_empty():
		return true
	return int(stats.get(item["stat"], 0)) >= int(item["need"])


## "Land 10 big hauls (4/10)" for something still locked.
static func how_to_earn(slot: String, idx: int, stats: Dictionary) -> String:
	var item: Dictionary = slot_items(slot)[idx]
	var stat := str(item["stat"])
	if stat.is_empty():
		return ""
	var words: String = STAT_WORDS[stat]
	if words.contains("%d"):
		words = words % int(item["need"])
	return "%s (%d/%d)" % [words, mini(int(stats.get(stat, 0)), int(item["need"])), int(item["need"])]


## Drops anything not (yet) earned, so a stale look can't sneak past the host.
static func clean(look: Dictionary, stats: Dictionary) -> Dictionary:
	var out := {"hat": int(look.get("hat", -1)), "pet": int(look.get("pet", 0)), "face": int(look.get("face", 0))}
	if not unlocked("hat", out["hat"], stats):
		out["hat"] = -1
	if not unlocked("pet", out["pet"], stats):
		out["pet"] = 0
	if not unlocked("face", out["face"], stats):
		out["face"] = 0
	return out


static func earned_count(stats: Dictionary) -> int:
	var n := 0
	for slot in ["hat", "pet", "face"]:
		var items := slot_items(slot)
		for i in items.size():
			if not str(items[i]["stat"]).is_empty() and unlocked(slot, i, stats):
				n += 1
	return n
