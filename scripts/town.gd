class_name Town
## The harbour town the crew rebuilds. Projects are funded at the board on
## the quay, bit by bit if need be. Some need a piece of old Saltmere landed
## first. Each finished project changes the quay for good and gives the
## crew a perk. The bell tower is the last one, and the end of the story.

const PROJECTS := [
	{"id": "chandlery", "name": "Fix up the chandlery", "cost": 5000, "needs": "",
		"perk": "Everything in the shop costs 10% less.",
		"blurb": "A new sign, lights in the windows and some bunting for Harbour Supply Co."},
	{"id": "pub", "name": "Reopen the Barnacle", "cost": 9000, "needs": "",
		"perk": "Low tide lasts a minute longer (the harbourmaster drinks here).",
		"blurb": "The old pub on the quay, with tables outside and a shanty on the go."},
	{"id": "museum", "name": "Saltmere Museum", "cost": 18000, "needs": "",
		"perk": "Every curio on the shelves earns $50 a tide from visitors.",
		"blurb": "Somewhere to put all that old tat where people will pay to look at it."},
	{"id": "office", "name": "Harbour master's clock", "cost": 15000, "needs": "clock",
		"perk": "The sea chart shows the next tide's weather.",
		"blurb": "Hang the old town clock face on the harbour master's office and get it ticking."},
	{"id": "square", "name": "Gullet Square", "cost": 10000, "needs": "statue",
		"perk": "Big hauls pay 5% more.",
		"blurb": "Mayor Gullet's statue, turned into a fountain. A gull on his head, forever."},
	{"id": "bank", "name": "Bank of Saltmere", "cost": 20000, "needs": "vault",
		"perk": "2% interest on the crew's money every tide, up to $4,000.",
		"blurb": "Reopen the bank with the old vault door on show in the window."},
	{"id": "bandstand", "name": "The bandstand", "cost": 12000, "needs": "bandstand",
		"perk": "A brass band on the quay, and the Bandmaster's cap in the sea chest.",
		"blurb": "Put the old roof back up on new posts and get the band back together."},
	{"id": "tower", "name": "The bell tower", "cost": 30000, "needs": "bell",
		"perk": "Hang the Saltmere Bell and ring it.",
		"blurb": "A new tower at the end of the quay for the old bell. Ring it when we're home."},
]

const SHOP_DISCOUNT := 0.9
const PUB_TIDE_SECONDS := 60.0
const MUSEUM_PER_CURIO := 50
const SQUARE_PAY := 1.05
const BANK_RATE := 0.02
const BANK_CAP := 4000
## What the board asks for in one go when someone puts money in.
const CHUNK := 5000


static func get_project(id: String) -> Dictionary:
	for p in PROJECTS:
		if p["id"] == id:
			return p
	return {}


static func count() -> int:
	return PROJECTS.size()


## What one landmark kind is called, for "needs the ..." lines.
static func landmark_name(kind: String) -> String:
	match kind:
		"clock": return "the town clock face"
		"statue": return "Mayor Gullet's statue"
		"vault": return "the bank vault door"
		"bandstand": return "the bandstand roof"
		"bell": return "the Saltmere Bell"
	return kind


## Is this project finished? `funds` is project id -> money put in, `landed`
## is the landmark kinds brought home.
static func is_done(id: String, funds: Dictionary, landed: Array) -> bool:
	var p := get_project(id)
	if p.is_empty():
		return false
	if int(funds.get(id, 0)) < int(p["cost"]):
		return false
	return str(p["needs"]).is_empty() or landed.has(p["needs"])


static func done_count(funds: Dictionary, landed: Array) -> int:
	var n := 0
	for p in PROJECTS:
		if is_done(p["id"], funds, landed):
			n += 1
	return n


## What's still owed on a project.
static func remaining(id: String, funds: Dictionary) -> int:
	var p := get_project(id)
	return maxi(int(p.get("cost", 0)) - int(funds.get(id, 0)), 0)
