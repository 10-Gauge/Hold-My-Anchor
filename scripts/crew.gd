class_name Crew
## The sailors you can play as. Each one is a fixed look (the seed rolls their
## face, hair, beard and hat in SailorModel), a jumper colour, and whether
## they stump about on a peg leg. Maritime law, as everyone knows, says no
## barge leaves harbour without at least one peg leg aboard.

const CHARACTERS := [
	{"name": "Old Pete", "seed": 11, "color": Color(0.85, 0.33, 0.25), "peg": true,
		"bio": "Lost the leg to a conger eel. Tells it differently every time."},
	{"name": "Mad Mags", "seed": 7, "color": Color(0.25, 0.55, 0.85), "peg": false,
		"bio": "Digs like a terrier. Has never once read the instructions."},
	{"name": "Barnacle Bill", "seed": 23, "color": Color(0.35, 0.7, 0.35), "peg": false,
		"bio": "Hasn't had a proper wash since the old king died."},
	{"name": "Salty Sue", "seed": 42, "color": Color(0.95, 0.75, 0.2), "peg": true,
		"bio": "Swapped her leg for a barrel of rum. Regrets nothing."},
	{"name": "Gus Gutsby", "seed": 5, "color": Color(0.62, 0.36, 0.7), "peg": false,
		"bio": "Built like a bollard. Eats the bait."},
	{"name": "One-Eyed Ned", "seed": 31, "color": Color(0.2, 0.62, 0.62), "peg": true,
		"bio": "Lost the eye AND the leg. Very careless with both."},
	{"name": "Dot", "seed": 58, "color": Color(0.92, 0.5, 0.62), "peg": false,
		"bio": "Smallest on the crew. Loudest on the crew."},
	{"name": "Captain Crumbs", "seed": 77, "color": Color(0.9, 0.55, 0.2), "peg": false,
		"bio": "Not actually a captain. Nobody's had the heart to tell him."},
]


static func count() -> int:
	return CHARACTERS.size()


static func valid(idx: int) -> bool:
	return idx >= 0 and idx < CHARACTERS.size()


static func info(idx: int) -> Dictionary:
	return CHARACTERS[idx] if valid(idx) else {}


static func has_peg(idx: int) -> bool:
	return valid(idx) and bool(CHARACTERS[idx]["peg"])


static func display(idx: int) -> String:
	return str(CHARACTERS[idx]["name"]) if valid(idx) else "nobody yet"
