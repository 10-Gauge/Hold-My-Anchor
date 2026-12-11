class_name Upgrades
## Upgrade tracks sold at the shop board. Upgrades belong to the crew (the
## host's save), not to one sailor. Each tier is [cost, name, value]; the
## track's "base" is the value before you've bought anything.

## everything at the store costs this much more than the list below
const COST_SCALE := 2.5

const TRACKS := [
	{"id": "boat", "name": "Boats", "unit": "",
		"desc": "Your own boat. A dinghy with an outboard gets four of you out to the nearest mudflats with just enough fuel to get back. A fishing boat with a little cherry picker lifts the smallest buried salvage. The salvage barge, with a proper crane, lifts the big stuff.",
		"base": 0, "tiers": [[100, "Outboard dinghy", 1], [3000, "Fishing boat with cherry picker", 2], [15000, "Salvage barge", 3]]},
	{"id": "bag", "name": "Bigger Bag", "unit": "finds",
		"desc": "How many small finds each sailor can carry before stashing them aboard.",
		"base": 6, "tiers": [[400, "Duffel bag", 10], [1500, "Fish crate on a strap", 16], [4500, "Wheelbarrow", 30]]},
	{"id": "shovel", "name": "Better Shovels", "unit": "% per dig",
		"desc": "How much mud each shovelful shifts.",
		"base": 3.5, "tiers": [[800, "Sharpened spades", 5.0], [2600, "Steel spades", 7.0], [8000, "Water jet pump", 12.0]]},
	{"id": "winch", "name": "Faster Winch", "unit": "m/s",
		"desc": "How fast the crane raises and lowers the hook.",
		"base": 1.6, "requires": ["boat", 3, "the salvage barge"], "tiers": [[1200, "Greased gears", 2.3], [3800, "Diesel winch", 3.2], [10000, "Turbo winch", 5.5]]},
	{"id": "crane", "name": "Crane Capacity", "unit": "t",
		"desc": "The heaviest pull the crane can manage. Bigger means less digging.",
		"base": 2.0, "requires": ["boat", 3, "the salvage barge"], "tiers": [[2500, "Steel cable", 3.0], [7500, "Hydraulic boost", 4.5], [20000, "Twin rams", 8.0]]},
	{"id": "counterweight", "name": "Crane Counterweight", "unit": "m at full load",
		"desc": "Cast-iron slabs bolted on the crane's tail. The crane only takes its full load close in, and less the further out the boom reaches. More counterweight carries the full load further out, and stops the barge listing when a heavy lift goes over the side.",
		"base": 9.0, "requires": ["boat", 3, "the salvage barge"], "tiers": [[3000, "Extra cast slab", 11.5], [9000, "Double stack", 14.5], [22000, "Heavy-lift ballast", 18.0]]},
	{"id": "rig", "name": "Rigging", "unit": "slings",
		"desc": "How many rigging points you can hook up at once. Each sling holds about 1.4 t, so heavy loads need several, and long ones like cars and boats need hooking at both ends. More slings also break the mud's grip sooner and let you lift things level. The spreader bar keeps a load from swinging about.",
		"base": 1, "requires": ["boat", 3, "the salvage barge"], "tiers": [[1800, "Two-leg sling", 2], [5500, "Four-leg bridle", 4], [14000, "Spreader bar", 4]]},
	{"id": "bin", "name": "Rigging Bin", "unit": "spaces",
		"desc": "How much spare gear the rigging bin on deck holds. The base bin fits one small cable and one small sling. Heavier gear takes more room: upgraded cable and bigger sling sets take two or three spaces each, twin-ram cable four. Stock it at the dock, then when something snaps out on the mud press E at the bin to fit the spare and keep working.",
		"base": 2, "requires": ["boat", 3, "the salvage barge"], "tiers": [[1500, "Deeper locker", 5], [4000, "Double locker", 8], [9000, "Bosun's store", 12], [18000, "Rigger's loft", 16]]},
	{"id": "barge", "name": "Bigger Barge", "unit": "m of deck",
		"desc": "Lengthens the barge with a new bow section and its own big drop zone, and a longer crane boom to reach it. Opens up huge salvage: trawler wheelhouses, then whole buses.",
		"base": 16, "requires": ["boat", 3, "the salvage barge"], "tiers": [[15000, "Bow deck extension", 21], [45000, "Heavy-lift deck", 25]]},
	{"id": "excavator", "name": "Mini Excavator", "unit": "",
		"desc": "A little tracked digger that lives on the heavy-lift deck. Drive it off the bow ramp at low tide and it shifts more mud in one scoop than the whole crew can in a minute. Only fits on the biggest barge.",
		"base": 0, "requires": ["barge", 2, "the Heavy-lift deck"], "tiers": [[120000, "Tracked mini excavator", 1]]},
	{"id": "tank", "name": "Fuel Tank", "unit": "litres",
		"desc": "How much diesel the barge carries. The richer spots are a long way from the fuel dock, so a bigger tank means further out and bigger hauls.",
		"base": 600, "requires": ["boat", 3, "the salvage barge"], "tiers": [[4000, "Spare jerrycans", 1100], [12000, "Long-range tank", 1800], [30000, "Ocean bunker", 3000]]},
	{"id": "engine", "name": "Engine Tuning", "unit": "% top speed",
		"desc": "More speed from whatever boat you've got, so the trips out to the far spots and back to the harbour don't take all day. Burns the same diesel per mile.",
		"base": 100, "requires": ["boat", 1, "a boat"], "tiers": [[300, "Tuned up", 120], [1500, "Bigger prop", 145], [6000, "Rebuilt diesel", 175], [16000, "Twin turbo", 210]]},
	{"id": "tide", "name": "Longer Low Tide", "unit": "min",
		"desc": "Extra minutes before the sea comes back.",
		"base": 0.0, "tiers": [[2000, "Tide tables", 2.0], [6500, "Moon charts", 4.0], [16000, "Harbourmaster's favour", 7.0]]},
	{"id": "magnet", "name": "Magnet Rake", "unit": "m reach",
		"desc": "Grab small finds from further away.",
		"base": 1.4, "tiers": [[3000, "Magnet rake", 3.0], [9000, "Big magnet rake", 6.0]]},
	{"id": "luck", "name": "Lucky Charms", "unit": "% find chance",
		"desc": "Chance of turning up something while digging.",
		"base": 18.0, "tiers": [[1500, "Rabbit's foot", 28.0], [5000, "Mermaid's comb", 42.0]]},
	{"id": "sonar", "name": "Sonar Buoy", "unit": "finds per tide",
		"desc": "How many small finds turn up on the mud each low tide.",
		"base": 260, "tiers": [[2000, "Sonar buoy", 360], [6500, "Metal detector", 480], [15000, "Side-scan sonar", 650]]},
	{"id": "drone", "name": "Salvage Drones", "unit": "drones",
		"desc": "Little bucket-copters that fly out at low tide, grab small finds and drop them in the crate. Upgrades carry more and fly faster.",
		"base": 0, "requires": ["boat", 3, "the salvage barge"], "tiers": [[6500, "Bucket drone", 1], [15000, "Grabby claw (carries 3)", 1], [32000, "Second drone", 2], [65000, "Drone swarm", 4]]},
	# Gannet Arms on Fort Gannet sells these ("store"), not the dock. The
	# shotgun ones ("gun") need the shotgun found first.
	{"id": "air", "name": "Diving Kit", "unit": "s of air", "store": "gunsmith",
		"desc": "How long you can stay down. Navy surplus, all of it: a pony bottle on your belt, a frogman's rebreather, then twin tanks, long enough to get to the bottom of anything.",
		"base": 15.0, "tiers": [[1600, "Pony bottle", 35.0], [5200, "Frogman's rebreather", 75.0], [14000, "Twin-tank scuba", 150.0]]},
	{"id": "fins", "name": "Swim Fins", "unit": "m/s", "store": "gunsmith",
		"desc": "How fast you swim. Rubber frogman's fins, then the long free-diving blades.",
		"base": 2.6, "tiers": [[900, "Frogman's fins", 3.4], [3200, "Long blades", 4.3]]},
	{"id": "gun_barrel", "name": "Shotgun Barrel", "unit": "m reach", "store": "gunsmith", "gun": true,
		"desc": "How far the shotgun reaches. A longer barrel keeps the shot together further out.",
		"base": 45.0, "tiers": [[1500, "Field barrel", 60.0], [4800, "Long Tom", 80.0]]},
	{"id": "gun_shot", "name": "Heavier Shot", "unit": "x the spread", "store": "gunsmith", "gun": true,
		"desc": "Bigger loads throw a wider pattern, so you hit what you're aiming at more often, and sometimes the one next to it.",
		"base": 1.0, "tiers": [[1200, "Buckshot", 1.4], [4000, "Magnum buckshot", 1.9]]},
	{"id": "gun_action", "name": "Faster Action", "unit": "s between shots", "store": "gunsmith", "gun": true,
		"desc": "How soon you can fire again. A slicked-up pump, then a semi-auto conversion the sergeant swears is legal.",
		"base": 0.6, "tiers": [[2000, "Slick pump", 0.42], [6500, "Semi-auto conversion", 0.25]]},
	{"id": "gun_belt", "name": "Shell Belt", "unit": "shells", "store": "gunsmith", "gun": true,
		"desc": "How many shells the crew can carry between them.",
		"base": 40.0, "tiers": [[800, "Bandolier", 70.0], [2600, "Ammo crate", 120.0]]},
]


## Which shop sells a track: "" for the dock's store, or the one named.
static func store_of(id: String) -> String:
	return str(track(id).get("store", ""))


static func track(id: String) -> Dictionary:
	for t in TRACKS:
		if t["id"] == id:
			return t
	return {}


static func max_level(id: String) -> int:
	var t := track(id)
	return t["tiers"].size() if not t.is_empty() else 0


## Effect value at a given level (0 = nothing bought).
static func value(id: String, level: int) -> float:
	var t := track(id)
	if t.is_empty():
		return 0.0
	if level <= 0:
		return float(t["base"])
	var tiers: Array = t["tiers"]
	return float(tiers[mini(level, tiers.size()) - 1][2])


static func tier_name(id: String, level: int) -> String:
	var t := track(id)
	if t.is_empty() or level <= 0:
		return "Standard issue"
	var tiers: Array = t["tiers"]
	return str(tiers[mini(level, tiers.size()) - 1][1])


## Why a track can't be bought yet ("" if it can), e.g. it needs a bigger barge.
static func locked_reason(id: String, levels: Dictionary) -> String:
	var t := track(id)
	if not t.has("requires"):
		return ""
	var req: Array = t["requires"]
	if int(levels.get(str(req[0]), 0)) >= int(req[1]):
		return ""
	return "Needs %s first" % str(req[2])


## Cost of the next tier, or -1 if maxed out.
static func next_cost(id: String, level: int) -> int:
	var t := track(id)
	if t.is_empty():
		return -1
	var tiers: Array = t["tiers"]
	if level >= tiers.size():
		return -1
	if id == "boat":
		return int(tiers[level][0])
	return int(roundf(float(tiers[level][0]) * COST_SCALE / 10.0)) * 10


static func format_value(id: String, v: float) -> String:
	var t := track(id)
	if id == "excavator":
		return "on the deck" if v >= 1.0 else "none yet"
	if id == "boat":
		return ["no boat", "a dinghy", "a fishing boat", "the barge"][clampi(int(v), 0, 3)]
	var unit: String = t.get("unit", "")
	if absf(v - roundf(v)) < 0.01:
		return "%d %s" % [int(roundf(v)), unit]
	if absf(v * 10.0 - roundf(v * 10.0)) > 0.01:
		return "%.2f %s" % [v, unit]
	return "%.1f %s" % [v, unit]
