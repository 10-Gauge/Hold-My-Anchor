extends Node3D
## The game world: the barge, its crane, the buried salvage, small finds,
## the tide, the shop, and the crew. Owns the shared game state and all the
## host-side rules, and pushes a snapshot of it to clients 20 times a second.

const CraneScript := preload("res://scripts/crane.gd")
const ExcavatorScript := preload("res://scripts/excavator.gd")
const WeatherScript := preload("res://scripts/weather.gd")
const SalvageScript := preload("res://scripts/salvage.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SceneryScript := preload("res://scripts/art/scenery.gd")
const FindsScript := preload("res://scripts/finds.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const ShopMenu := preload("res://scripts/ui/shop_menu.gd")
const CrewLobby := preload("res://scripts/ui/character_select.gd")
const ChartMenu := preload("res://scripts/ui/chart_menu.gd")
const LedgerMenu := preload("res://scripts/ui/ledger_menu.gd")
const NameBoat := preload("res://scripts/ui/name_boat.gd")
const DevPanel := preload("res://scripts/ui/dev_panel.gd")
const FinaleScript := preload("res://scripts/finale.gd")
const JunkHeap := preload("res://scripts/art/junk_heap.gd")
const StashCrate := preload("res://scripts/art/stash_crate.gd")
const RigBin := preload("res://scripts/art/rig_bin.gd")
const DronesScript := preload("res://scripts/drones.gd")
const WhaleScript := preload("res://scripts/whale.gd")
const GullsScript := preload("res://scripts/gulls.gd")
const CrittersScript := preload("res://scripts/art/critters.gd")

const DECK_Y := 2.0
const BARGE_SIZE := Vector3(10.0, 2.0, 16.0)
const DROP_Z := 3.3  # middle of the drop zone, clear of the wheelhouse front
const CRANE_POS := Vector3(0.0, DECK_Y, -5.0)
const BARGE_BELL := Vector3(-1.15, DECK_Y + 1.5, -1.64)
const BARGE_STASH := Vector3(3.95, DECK_Y + 0.02, -2.5)
# where these are on whatever boat the crew has now (see _apply_vessel)
var BELL_POS := BARGE_BELL
var STASH_POS := BARGE_STASH
const HEAP_POS := Vector3(0.2, DECK_Y + 0.05, 6.75)
const STASH_REACH := 2.4
const DOCK_POS := Vector3(-2.8, DECK_Y + 2.55, -1.2)  # drone pads on the wheelhouse roof
const HEAP_PER_HAUL := 3
const MAX_HEALTH := 100
const POOP_DAMAGE := 5
const KO_SECONDS := 4.5
const MEDKIT_POS := Vector3(-3.85, DECK_Y + 1.0, -0.02)  # on the front of the wheelhouse
const MEDKIT_REACH := 1.5
const MEDKIT_COST := 45
const RACK_POS := Vector3(-1.88, DECK_Y + 0.55, 0.0)  # under the window, right of the life ring
const RACK_REACH := 1.5
const BARGE_WHEEL := Vector3(-2.9, DECK_Y, -1.0)  # ship's wheel pedestal, inside the wheelhouse facing the bow (+z)
var WHEEL_POS := BARGE_WHEEL
const WHEEL_REACH := 1.9
## engine telegraph: astern, stop, slow, half, full ahead (m/s)
const THROTTLE_SPEEDS := [-2.5, 0.0, 3.5, 7.0, 11.0]
const THROTTLE_NAMES := ["ASTERN", "ALL STOP", "SLOW AHEAD", "HALF AHEAD", "FULL AHEAD"]
const BOAT_ACCEL := 1.2  # m/s per second
const TURN_RATE := 0.24  # rad/s at full rudder with way on
const ANCHOR_MAX_SPEED := 3.6
## how far from a spot's anchorage (x, z) the barge can be left on the mud:
## over the soft mud (DigField, 280 x 128 m), clear of the shore and the deep water
const SETTLE_AREA := Vector2(140.0, 64.0)
const MOOR_SECONDS := 5.0
const YAW_LAG := 0.9         # seconds for the turn to build or die away
const SLIDE_SECONDS := 0.6   # how long she keeps skidding the old way in a turn
const EXCAVATOR_KG := 2600.0
## the tide has to be this far in (water level, m) before she lifts off the mud
const FLOAT_FROM := 0.95
const FLOAT_FULL := 1.3
## diesel burnt per second at each telegraph setting (astern, stop, slow, half, full)
const FUEL_BURN := [0.9, 0.15, 0.6, 1.4, 3.8]
const FUEL_PRICE := 1.6  # $ per litre of marine diesel at the dock
const SAIL_SPEED := 1.0  # m/s under the jury-rigged tarp sail (about 2 knots)
const TOW_BASE := 9500  # the harbour tug's call-out fee...
const TOW_PER_M := 14.0  # ...plus this per metre from the dock
## what every haul pays in storm season
const STORM_SEASON_PAY := 1.5
## how close (m) to stand to the bell rope on the quay
const ROPE_REACH := 1.8
## the town's lost wages, still inside the bank vault door
const VAULT_WAGES := 50000
## Bumped whenever all the prices are rescaled, so older saves can catch up.
const PRICE_ERA := 2
## what the scrapyard really pays against a piece's listed value: big lifts
## are a few tides' work towards an upgrade, not several upgrades at once
const SALVAGE_PAY := 0.25
const FREE_FUEL := 250.0  # the dock never leaves a broke crew stranded
const HELM_STOOL := 0.42  # height of the step stool behind the wheel: the crew are too short to see over it
const BARGE_HELM := Vector3(-2.9, DECK_Y + HELM_STOOL + 0.02, -1.62)  # where the helmsman stands, on the stool behind the wheel
var HELM_STAND := BARGE_HELM
## Anchored out at sea, away from any salvage site (the host's, sent to the crew)
var sea_anchored := false
const LEVER_POS := Vector3(4.35, DECK_Y, 2.25)  # ramp lever, by the starboard gangway
const LEVER_REACH := 1.6
const RAMP_SPEED := 0.9  # rad/s
const STAND_REACH := 4.5
## display stands in the shop on the dock, one per upgrade track
const STAND_SPOTS := [
	Vector3(20.0, DECK_Y, -6.2), Vector3(20.0, DECK_Y, -3.9), Vector3(20.0, DECK_Y, 3.9), Vector3(20.0, DECK_Y, 6.2),
	Vector3(23.5, DECK_Y, -6.2), Vector3(23.5, DECK_Y, -3.7), Vector3(23.5, DECK_Y, -1.2), Vector3(23.5, DECK_Y, 1.2),
	Vector3(23.5, DECK_Y, 3.7), Vector3(23.5, DECK_Y, 6.2), Vector3(27.0, DECK_Y, -6.2), Vector3(27.0, DECK_Y, 6.2),
	Vector3(27.0, DECK_Y, -4.1), Vector3(27.0, DECK_Y, 4.1),
	Vector3(20.0, DECK_Y, -1.6), Vector3(20.0, DECK_Y, 1.6), Vector3(25.25, DECK_Y, 0.0),
	Vector3(25.25, DECK_Y, -2.45), Vector3(25.25, DECK_Y, 2.45), Vector3(28.2, DECK_Y, 0.0),
]
## sold off stands like the upgrades, but you can keep buying them
const STAND_EXTRAS := ["spare_sling", "spare_cable", "shells"]
const METAL_KINDS := ["car", "safe", "vending"]
const BARKS_PECKED := [
	"A gull just pecked %s right on the noggin!",
	"%s got a beak to the skull. Bloody birds.",
	"Ow! That gull's got it in for %s.",
]
const BARKS_POOPED := [
	"A gull crapped on %s. Right on the hat.",
	"Direct hit on %s! The gulls are cheering.",
	"%s has been christened by a seagull.",
]
const BARKS_KO := [
	"%s got done in by a seagull. Back on deck in a jiffy, nothing lost.",
	"%s is out cold. The gulls are doing a little dance.",
	"Man down! %s will be fine after a sit on the deck.",
]
const SNAPSHOT_RATE := 20.0
const DIG_COOLDOWN_MS := 300
## a dig within this long of the last one keeps the streak going
const DIG_REACH := 4.0
const HOOK_REACH := 2.5
const CLIP_REACH := 2.0
const RIG_REACH := 1.6     # hand to a rigging point to put a sling on it
const SLING_REACH := 5.0   # slings only stretch so far from the hook
const CRANE_GAUGE_NEAR := 16.0  # hands this close to the hook or the crane see its pocket gauge
const SLIP_SECONDS := 2.5  # how long a long load hangs off one end before it slides out
const LEVEL_BONUS := 0.2   # extra pay for setting a load down the right way up
## What overloading the crane costs when something lets go:
##   "repair"  a fee out of the crew's money (never below nothing)
##   "time"    nothing but the re-rigging
##   "lost"    a snapped sling's gone until it's replaced at the dock
##   "off"     nothing ever breaks, the winch just stalls
const BREAK_COST := "lost"
const SLING_REPAIR_FRAC := 0.1    # of what the rigging tier cost, per sling
const SLING_REPAIR_MIN := 150     # the bare hook that comes with the barge
const CABLE_REPAIR_FRAC := 0.2    # of what the crane tier cost
const CABLE_REPAIR_MIN := 400
const SLING_REPLACE_FRAC := 0.15  # "lost": buying one back at the dock
const SLING_REPLACE_MIN := 250
## spares for the rigging bin cost what a replacement does, bought ahead
const SPARE_CABLE_FRAC := 0.25
const SPARE_CABLE_MIN := 600
## boarding ladder down the port side, for whoever's ended up in the water
const BARGE_LADDER := Vector3(-BARGE_SIZE.x * 0.5, DECK_Y, SceneryScript.LADDER_Z)
var LADDER_POS := BARGE_LADDER
const BIN_POS := Vector3(-4.3, DECK_Y, 2.6)  # rigging bin, against the port rail abeam of the drop zone
const BIN_REACH := 1.35
const CAB_REACH := 2.2
const BELL_REACH := 2.3
const SALVAGE_SLOTS := 12  # room for a deck full of haul on top of what's buried
const SITE_PIECES := 4  # big pieces buried at a spot each tide
const AUTOSAVE_SECONDS := 120.0

# tide
const LOW_TIDE_SECONDS := 720.0
const DRAIN_SECONDS := 7.0
const FLOOD_SECONDS := 9.0
## water over the mud at the top of the tide (the far spots add Sites.deep)
const HIGH_WATER := 3.4
const LOW_WATER := -0.8
## once the tide's past this she's afloat and comes up with it, so from the
## deck the sea stops here and it's the bottom that drops away
const FLOAT_LEVEL := 1.35
## where the sea comes up her hull once she's afloat (scene y): the barge
## draws this much, keeping the stern board and her freeboard well clear
const BARGE_FLOAT := 0.8
## how far the tide has to be over the open sea's low-water level before it
## takes over from it (see _update_water)
const LOW_SEA_GAP := 0.25

## the best thing a lucky shovelful can turn up
const DIG_FIND_MOST := 1500
const BARKS_HOOKED := [
	"Hooked! Haul away, ya barnacles!",
	"She's clipped on. Don't you damn well drop her.",
	"Clipped! Hold my anchor...",
	"Hooked the bastard! Up she goes!",
]
const BARKS_FREE := [
	"SHLORRRP! The mud let go!",
	"She's loose! Bloody finally!",
	"Out she comes, stinkin' like hell!",
]
const BARKS_STALL := [
	"Winch is groaning! Dig the blasted thing out more!",
	"She won't budge. More shovels, less gawping, ya lazy arses!",
	"Bollocks, she's still stuck. Keep diggin'!",
]
const BARKS_TIDE_OUT := [
	"Tide's out! Go go go, ya mud-sucking layabouts!",
	"The sea's buggered off. Get diggin'!",
	"Low tide! Move yer arses!",
]

var crane: CraneScript
var excavator: ExcavatorScript
var weather
var salvage: Array[SalvageScript] = []
var finds: FindsScript
var players_root: Node3D
var hud: HudScript

var money := 0
var hauls := 0
var playtime := 0.0
var hook_holder := 0  # peer holding the hook to guide it, 0 = nobody
var upgrades: Dictionary = {}  # track id -> level
var finds_stashed := 0  # all-time small finds in the crate
var heap: JunkHeap
var stash_crate: StashCrate
var drones: DronesScript
var whale: WhaleScript
var whales_saved := 0
var gulls: GullsScript
var health: Dictionary = {}  # peer -> hp
var knocked: Dictionary = {}  # host: peer -> true while out cold
var has_shotgun := false
var shells := 0  # shared by the crew
## every kind of find the crew has ever picked up, for the curio cabinet
var curios: Array = []
## the wheelhouse radio: on or off, and which song
var radio_on := true
## Saltmere Ledger page numbers the crew has found
var ledger: Array = []
## money put into each Town Projects board project, by project id (Town)
var town_funds: Dictionary = {}
## the Saltmere Bell has been rung from the quay: the story's done
var saltmere_rung := false
## storm season, switched on at the projects board once the bell's rung
var storm_season := false
## whales put back in a row, one a tide, and the best run so far
var whale_streak := 0
var best_whale_streak := 0
var _whale_this_tide := false
var _finale: Node3D
var _log_t := 0.0
## the weather the harbour master's clock says is coming next tide, or -1
var forecast := -1
## one-off pieces of old Saltmere already landed (Sites.landmarks)
var landmarks_landed: Array = []
## Where each piece of old Saltmere lies, picked once at the start of a game and
## kept for good: kind -> {site, x, z, yaw, found}. A piece the crew have dug
## down to gets a marker pole, so they can come back once the crane can lift it.
var key_spots := {}
## found pieces the marker poles stand over: [kind, site, x, z] (everyone has it)
var _key_marks_list: Array = []
var _marks_site := -2
var _marks_pos := Vector2.ZERO
## host: spots on the chart the crew can already sail to, to announce new ones
var _open_spots: Array = []
var _ledger_ui: Control
var _page_digs := 0
var _page_due := 12
var _page_tide := -1
var radio_track := 0
var _radio_gap := -1.0
var _curio_spots: Array[Node3D] = []
var _curios_shown := -1
const CURIO_POS := Vector3(-3.7, DECK_Y, -3.4)  # in front of the wheelhouse shelves
const CURIO_REACH := 1.3
const CHEST_POS := Vector3(-4.21, DECK_Y + 0.09, -3.5)  # sea chest in the wheelhouse, against the port wall by the curio case
const CHEST_REACH := 1.4
const SHELLS_START := 12
const SHELL_PACK := 10
const SHELL_COST := 30
const SHELLS_MAX := 40
const SHOT_RANGE := 45.0
var gun_holder := 0
var _metal_hauls := 0
var _last_shot_ms: Dictionary = {}
var _rack_gun: Node3D

var scenery: Node3D
var barge_name := "The Optimist"
var _deck_extra := 0.0
## crane boom reach for each barge level
const BOOM_BY_BARGE := [10.0, 13.0, 16.0]
## chance that a tide turns up one of the huge pieces, once the deck can take it
const BIG_CHANCE := 0.35
## which salvage spot the barge is moored at (see Sites)
var site := 0
var sail_to := -1
## the barge on the open sea (see Sites.sea_pos): position, heading (0 = bow
## pointing +z) and speed. Host-authoritative, sent in the snapshot.
var boat_pos := Vector2.ZERO
var boat_yaw := 0.0
var boat_speed := 0.0
var throttle := 0  # index into THROTTLE_SPEEDS, minus one (so 0 is all stop)
var rudder := 0.0
var helm_id := 0  # who's at the wheel
var course_to := -1  # spot marked on the chart
var moor_t := -1.0  # 0..1 while letting go the anchor
var sail_speed_mult := 1.0  # for tests
## The sea's clock (seconds) and how big a sea is running out in open water
## (metres of amplitude, see Waves). Host-authoritative, sent in the snapshot,
## so every machine draws and floats on the same swell.
var sea_time := 0.0
var sea_state: float = Waves.AMP_BY_WEATHER[0]
## How the barge sits in the water (host), and how much of that she shows:
## 0 sat on the mud or tied up hard at the dock, 1 floating free.
var motion := BargeMotion.new()
var afloat := 0.0
## heave (m), pitch and roll (rad) as drawn on this machine, see BargeMotion
var attitude := Vector3.ZERO
var _net_attitude := Vector3.ZERO
var _gravity_dir := Vector3.DOWN
var _sea_frame_was := Transform3D()
var _sea_frame_ok := false
## degrees of steady list the loads are putting on her (not the waves' roll)
var load_list := 0.0
## turning and sliding carry on a moment after the helm's put over (host)
var _yaw_rate := 0.0
var _slide := 0.0
var _boat_accel := 0.0
var fuel := 600.0  # litres in the tank
var _fuel_warned := 0  # 1 = told them it's a quarter full, 2 = nearly empty, 3 = dry
var _fuel_gauges: Array[Node3D] = []
var _moor_site := 0
var _moor_from_pos := Vector2.ZERO
var _moor_from_yaw := 0.0
var _autopilot := -1
var _last_aground_ms := 0
var _stragglers_accum := 0.0
var _boat_ready := false
var _vis_pos := Vector2.ZERO
var _vis_yaw := 0.0
var _net_boat_pos := Vector2.ZERO
var _net_boat_yaw := 0.0
var _net_boat_ms := 0
var _site_salvage: Dictionary = {}  # site id (String) -> salvage left behind there
var _chart: Control
var _wheel: Node3D
var ramp_down := true
var _ramp_angle := -0.31
var _lever_handle: Node3D
var _store: Node3D  # the stock on display, only while moored at the dock
var _stands: Array = []  # [track id, position, price label]

var tide_state := "high"  # high, draining, low, flooding
var tide_time_left := 0.0
var tide_total := 1.0
var tide_number := 0

# local player's bag (from the host)
var my_bag_count := 0
var my_bag_worth := 0

var _tide_water: MeshInstance3D
var _water_level := HIGH_WATER
var _high_water := HIGH_WATER
var _snap_accum := 0.0
var _autosave_accum := 0.0
var _check_accum := 0.0
var _last_dig_ms: Dictionary = {}
## off in the screenshot run so it can show a load hanging off one end
var rig_slip := true
var _slip_t := 0.0
var _last_stall_bark_ms := 0
var break_cost := BREAK_COST
## slings snapped and not yet replaced ("lost" only)
var broken_slings := 0
## what's in the rigging bin
var spare_slings := 0
var spare_cables := 0
var rig_bin: RigBin
var _early_bell_ms := -100000  # host: when the bell was first rung to end low tide early
var _spare_reel_due := false  # host: the cable that's parted is being replaced out of the bin
var _creak_cd := 0.0
var _said_ms: Dictionary = {}  # host: peer -> when they last shouted something
var _chatter_t := 45.0
const BARK_GAP_MS := 3500
var _last_full_msg_ms: Dictionary = {}
var _delivering: Dictionary = {}  # salvage index -> true while paying out
## host: salvage index -> what it'll fetch at the harbour, for each piece
## that's been landed on deck and not sold yet
var _cargo: Dictionary = {}
var _bags: Dictionary = {}  # peer -> [count, worth]
var _finds_seed := 0
var _finds_count := 0
var _finds_extra: Array = []  # [kind, where] of each one a shovel turned up this tide
var _tide_start_money := 0
var _tide_start_hauls := 0
var _tide_finds := 0
var _known_peers: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _shop: Control
var _lobby: Control
var _earned_seen: Array = []  # cosmetics already announced
var _pick_cooldown := 0.0
var _waves_player: AudioStreamPlayer
var _winch_player: AudioStreamPlayer3D
var _engine_player: AudioStreamPlayer3D
var _last_rope := 0.0
var _groan_cd := 0.0
var _gull_cd := 4.0
var _heap_ready := false
var _shop_money := -1
var _board_t := 0.0

# client-side smoothing targets
var _net_hook_xf := Transform3D()
var _net_salvage_xf: Array[Transform3D] = []
var _has_snapshot := false


func _ready() -> void:
	_rng.randomize()
	scenery = SceneryScript.new()
	add_child(scenery)
	Sfx.radio_finished.connect(_on_radio_finished)
	if multiplayer.is_server():
		radio_track = _rng.randi() % Sfx.radio_tracks().size()
		Sfx.radio_play.call_deferred(radio_track, scenery.radio_spot)
	_build_tide_water()
	var under := Underwater.new()
	under.name = "Underwater"
	under.world = self
	add_child(under)
	var critters := CrittersScript.new()
	critters.name = "Critters"
	critters.world = self
	add_child(critters)
	add_child(preload("res://scripts/deck_inertia.gd").new())
	_build_bell_and_shop()
	_wheel = Props.ships_wheel()
	_wheel.name = "ShipsWheel"
	_wheel.position = WHEEL_POS
	_wheel.rotation.y = PI
	# the fuel gauge on the console in front of the helmsman
	_fuel_gauges.append(_build_fuel_gauge(Vector3(-2.25, DECK_Y + 1.17, -0.62), PI, 0.15))
	add_child(_wheel)
	add_child(Build.static_collider(Vector3(0.34, 1.0, 0.34), WHEEL_POS + Vector3(0, 0.5, 0), "WheelCollider"))
	var stool := Props.step_stool(HELM_STOOL)
	stool.name = "HelmStool"
	stool.position = Vector3(HELM_STAND.x, DECK_Y, HELM_STAND.z)
	add_child(stool)
	add_child(Build.static_collider(Vector3(0.6, HELM_STOOL, 0.46), Vector3(HELM_STAND.x, DECK_Y + HELM_STOOL * 0.5, HELM_STAND.z), "HelmStoolCollider"))
	_build_ramp_lever()
	stash_crate = StashCrate.new()
	stash_crate.name = "StashCrate"
	stash_crate.position = STASH_POS
	stash_crate.rotation.y = -PI / 2
	add_child(stash_crate)
	add_child(Build.static_collider(Vector3(1.0, 0.7, 1.1), STASH_POS + Vector3(0, 0.35, 0), "StashCollider"))
	_build_curio_shelves()
	_build_sea_chest()
	rig_bin = RigBin.new()
	rig_bin.name = "RigBin"
	rig_bin.position = BIN_POS
	rig_bin.rotation.y = -PI / 2  # front faces +x, into the deck
	add_child(rig_bin)
	add_child(Build.static_collider(Vector3(RigBin.SIZE.z, RigBin.SIZE.y, RigBin.SIZE.x), BIN_POS + Vector3(0, RigBin.SIZE.y * 0.5, 0), "RigBinCollider"))
	drones = DronesScript.new()
	drones.name = "Drones"
	drones.world = self
	drones.dock_pos = DOCK_POS
	drones.stash_pos = STASH_POS
	add_child(drones)
	whale = WhaleScript.new()
	whale.name = "Whale"
	whale.site_root = scenery.world_root
	add_child(whale)
	SalvageScript.carcass_source = whale._model
	gulls = GullsScript.new()
	gulls.name = "Gulls"
	gulls.world = self
	add_child(gulls)
	heap = JunkHeap.new()
	heap.name = "JunkHeap"
	heap.position = HEAP_POS
	add_child(heap)

	hud = HudScript.new()
	hud.name = "HUD"
	add_child(hud)

	crane = CraneScript.new()
	crane.name = "Crane"
	crane.position = CRANE_POS
	add_child(crane)
	crane.floor_at = rope_floor
	crane.hull_at = rope_hull
	weather = WeatherScript.new()
	weather.name = "Weather"
	weather.world = self
	add_child(weather)
	excavator = ExcavatorScript.new()
	excavator.name = "Excavator"
	excavator.world = self
	add_child(excavator)
	_ambience()

	for i in SALVAGE_SLOTS:
		var s: SalvageScript = SalvageScript.new()
		s.name = "Salvage%d" % i
		add_child(s)
		s.set_active(false)
		s.broke_free.connect(_on_salvage_broke_free.bind(i))
		salvage.append(s)
		_net_salvage_xf.append(Transform3D())

	finds = FindsScript.new()
	finds.name = "Finds"
	add_child(finds)

	players_root = Node3D.new()
	players_root.name = "Players"
	add_child(players_root)
	# everything aboard the barge is built by now: remember it, before any
	# splashes or effects get parented here
	_collect_barge_kit()

	if not multiplayer.is_server():
		# clients never simulate; they follow the host's snapshots
		crane.hook.freeze = true
		for s in salvage:
			s.freeze = true
	else:
		var loaded := false
		if not Saves.current_id.is_empty():
			var meta: Dictionary = Saves.read(Saves.current_id).get("meta", {})
			barge_name = str(meta.get("name", barge_name))
			scenery.set_barge_name(barge_name)
			loaded = _load_from_save()
		if not loaded and _starts_on_foot():
			# a new crew: no boat, no money, just the quay and some odd jobs
			upgrades["boat"] = VESSEL_NONE
			site = Sites.DOCK
			boat_pos = Sites.sea_pos(site)
			boat_yaw = 0.0
			scenery.build_site(site)
		elif not loaded:
			upgrades["boat"] = VESSEL_BARGE
			_refresh_salvage()
			hud.toast("Welcome aboard! Ring the tide bell on the wheelhouse when the crew's ready.")
		_apply_upgrades()
		if vessel == VESSEL_NONE:
			_lay_dock_jobs.call_deferred()
			hud.toast("No boat yet! Carry the fish crates and tidy the quay to the fish barrow. A dinghy at the store costs %s." % UIKit.cash(DINGHY_GOAL))

	Net.roster_changed.connect(_sync_players)
	Net.voyage_started.connect(_on_voyage_started)
	if dig_field() != null:
		dig_field().reset_done.connect(_on_field_reset)
		dig_field().changed.connect(func() -> void: finds.settle(dig_field()))
	if multiplayer.is_server():
		Net.unlock_stats = cosmetic_stats
		_earned_seen = _earned_cosmetics()
	Net.pick_refused.connect(func(reason: String) -> void: hud.toast(reason))
	_sync_players()
	if Net.my_character() < 0 and not Net.auto_pick:
		open_crew_lobby.call_deferred()


# --- World building ---------------------------------------------------------------

func _build_tide_water() -> void:
	var mat := Build.shader_mat("res://shaders/water.gdshader")
	mat.set_shader_parameter("wave_height", 0.06)
	# clear enough over the flats to see the mud and what stands in it; only
	# the deep holes and the open sea beyond go dark
	mat.set_shader_parameter("depth_fade", 14.0)
	mat.set_shader_parameter("clarity", 0.92)
	mat.set_shader_parameter("tint", 0.5)
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 420)
	# fine enough that the shortest swell (see Waves) keeps its shape, so the
	# water drawn against the hull is the water she's floating on
	plane.subdivide_width = 280
	plane.subdivide_depth = 168
	_tide_water = MeshInstance3D.new()
	_tide_water.name = "TideWater"
	_tide_water.mesh = plane
	_tide_water.material_override = mat
	scenery.water_mats.append(mat)
	_tide_water.position = Vector3(0, FLOAT_LEVEL, -20)
	_tide_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tide_water)
	# and the open sea from the edge of that out to the horizon, so far-off
	# islands and spots sit in water rather than floating over nothing
	_far_sea = MeshInstance3D.new()
	_far_sea.name = "FarSea"
	_far_sea.mesh = _ring_mesh(Rect2(-350.0, -210.0, 700.0, 420.0), 9000.0)
	# the same open-sea water as off the edge of the flats, so there's no seam;
	# while the tide's in it wears the tide water's instead (see _update_water)
	var far_mat := (scenery._sea_mat.duplicate() as ShaderMaterial) if scenery._sea_mat != null else null
	if far_mat != null:
		_far_sea_low_mat = far_mat
		_far_sea.material_override = far_mat
		scenery.water_mats.append(far_mat)
	_far_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far_sea)
	# and the underside of the surface, seen from below when you dive
	_tide_water.add_child(OpenSea.underside())
	# bubbles and a muddy stain over whatever's buried, for reading the sea
	var seeps: Node3D = preload("res://scripts/art/seeps.gd").new()
	seeps.name = "Seeps"
	seeps.world = self
	add_child(seeps)


func _build_bell_and_shop() -> void:
	# ship's bell on the wheelhouse wall, between the door and the fuel gauge
	var bell_root := Node3D.new()
	bell_root.name = "TideBell"
	bell_root.position = BELL_POS
	add_child(bell_root)
	var bracket := Build.box_mesh(Vector3(0.35, 0.06, 0.06), Color(0.2, 0.2, 0.2))
	bracket.position = Vector3(0.1, 0.35, 0)
	bell_root.add_child(bracket)
	var bell := Build.cylinder_mesh(0.13, 0.32, Color(0.85, 0.65, 0.25), 12, 0.07)
	bell.material_override = Build.mat(Color(0.85, 0.65, 0.25), 0.25, 0.85)
	bell.position = Vector3(0.22, 0.15, 0)
	bell_root.add_child(bell)
	var bell_label := Label3D.new()
	bell_label.text = "TIDE BELL"
	bell_label.font_size = 36
	bell_label.outline_size = 8
	bell_label.double_sided = false  # it read backwards through the glass
	bell_label.pixel_size = 0.0036
	bell_label.position = Vector3(0.24, 0.62, 0.0)
	bell_label.rotation.y = PI / 2
	bell_root.add_child(bell_label)


	# first-aid box on the front of the wheelhouse
	var kit := Props.medkit()
	kit.position = MEDKIT_POS
	kit.rotation.y = -PI / 2
	add_child(kit)
	var kit_label := Label3D.new()
	kit_label.text = UIKit.cash(MEDKIT_COST)
	kit_label.font_size = 40
	kit_label.outline_size = 8
	kit_label.double_sided = false  # it read backwards through the glass
	kit_label.pixel_size = 0.005
	kit_label.position = MEDKIT_POS + Vector3(0, 0.27, 0.08)
	add_child(kit_label)

	# gun rack with hooks, and the shotgun on them once somebody finds it
	var rack := Node3D.new()
	rack.name = "GunRack"
	rack.position = RACK_POS
	add_child(rack)
	var board2 := Props.custom_model("gun_rack")
	if board2 != null:
		board2.position.z = -0.065  # flat against the wheelhouse boards
		rack.add_child(board2)
	else:
		var plain := Build.box_mesh(Vector3(0.9, 0.26, 0.04), Props.WOOD_DARK)
		rack.add_child(plain)
	_rack_gun = Props.shotgun()
	_rack_gun.rotation.y = -PI / 2
	_rack_gun.position = Vector3(-0.25, 0.02, 0.055)
	_rack_gun.visible = false
	rack.add_child(_rack_gun)
	var rack_label := Label3D.new()
	rack_label.text = "GULL CONTROL"
	rack_label.font_size = 26
	rack_label.outline_size = 8
	rack_label.double_sided = false  # it read backwards through the glass
	rack_label.pixel_size = 0.005
	rack_label.position = Vector3(0, 0.22, 0.04)
	rack.add_child(rack_label)


func _in_drop_zone(p: Vector3) -> bool:
	if p.y < DECK_Y - 0.5 or p.y > DECK_Y + 4.0:
		return false
	if absf(p.x) < 3.6 and p.z > DROP_Z - 2.7 and p.z < DROP_Z + 2.7:
		return true
	# on a lengthened barge it's one zone from the wheelhouse right up to the bow
	if _deck_extra > 0.0 and absf(p.x) < 3.6 and p.z > DROP_Z - 2.7 \
			and p.z < BARGE_SIZE.z * 0.5 + _deck_extra - 0.4:
		return true
	# the heavy-lift zone on the bow extension
	return _deck_extra > 0.0 and absf(p.x) < 4.4 and p.z > BARGE_SIZE.z * 0.5 + 0.4 \
		and p.z < BARGE_SIZE.z * 0.5 + _deck_extra - 0.4


func on_deck(p: Vector3) -> bool:
	if vessel != VESSEL_BARGE:
		if not VESSELS.has(vessel):
			return false
		var b: Dictionary = VESSELS[vessel]
		return absf(p.x) < float(b["half_x"]) and p.z > float(b["z0"]) and p.z < float(b["z1"]) and p.y > DECK_Y - 0.3
	return absf(p.x) < BARGE_SIZE.x * 0.5 and p.z > -BARGE_SIZE.z * 0.5 \
		and p.z < BARGE_SIZE.z * 0.5 + _deck_extra and p.y > DECK_Y - 0.3


## Host: a toast for the whole crew.
func _toast_all(msg: String) -> void:
	_toast.rpc(msg)


## How many metres the barge has been lengthened by, at the bow.
func deck_extra() -> float:
	return _deck_extra


func spawn_point(peer_id: int) -> Vector3:
	var ids := Net.roster.keys()
	ids.sort()
	var index := maxi(ids.find(peer_id), 0)
	match vessel:
		VESSEL_NONE:
			# no boat yet: on the quay by the odd-jobs board
			return Vector3(SceneryScript.QUAY_EDGE + 2.0, DECK_Y + 0.1, -1.8 + index * 1.2)
		VESSEL_DINGHY:
			return Vector3(-0.4 + (index % 2) * 0.8, DECK_Y + 0.1, -0.5 + (index / 2) * 1.0)
		VESSEL_FISHING:
			return Vector3(-0.8 + (index % 2) * 1.6, DECK_Y + 0.1, -1.8 + (index / 2) * 1.2)
	return Vector3(-1.5 + index * 1.2, DECK_Y + 0.1, 1.0)


## How a level head is turned relative to the deck: the scene keeps the barge
## upright and leans the world, so an eye that stays level with the horizon
## leans by the same amount (see Player).
func horizon_basis() -> Basis:
	return scenery.rock.basis


## The ladder up the quay face at the dock (Scenery builds it).
const QUAY_LADDER := Vector3(SceneryScript.QUAY_EDGE, DECK_Y, SceneryScript.QUAY_LADDER_Z)


## Is this spot (a sailor's feet) at the foot of the boarding ladder, or on it?
func at_ladder(p: Vector3) -> bool:
	if vessel == VESSEL_NONE and not docked():
		return false
	return p.y < DECK_Y - 0.05 and p.y > -1.2 and absf(p.z - LADDER_POS.z) < 0.6 \
		and p.x < LADDER_POS.x + 0.2 and p.x > LADDER_POS.x - 1.1


## Where the ladder lands you: on deck, just inboard of the rail.
func ladder_top() -> Vector3:
	return LADDER_POS + Vector3(0.9, 0.06, 0.0)


## Height of the water in the scene, where the barge sits still: what anything
## aboard or over the side compares its own height against.
func water_level() -> float:
	return _water_level - tide_lift()


## The water level over a given spot: out past the flats the sea stays up at
## its own level when the tide has drained the mud below it.
func water_level_at(p: Vector3) -> float:
	if _water_level < scenery.SEA_FLOOR and scenery.past_shelf(p):
		return scenery.SEA_FLOOR - tide_lift()
	return water_level()


## Where the water comes up to on the boat we're in, in the scene: a small
## boat's deck sits much closer to the water than the barge's.
func _float_line() -> float:
	return float(VESSELS[vessel].get("float", FLOAT_LEVEL)) if VESSELS.has(vessel) else BARGE_FLOAT


## How far the tide has lifted the barge off the mud (m), see FLOAT_LEVEL.
func tide_lift() -> float:
	if VESSELS.has(vessel):
		# a small boat sits lower in the water, so the mud comes up closer
		# under her keel when the sea goes out
		var draft: float = VESSELS[vessel]["draft"]
		return maxf(_water_level - draft, 0.0) - (_float_line() - draft)
	# on foot nothing floats: the quay and the shore stay where they're built
	if vessel == VESSEL_NONE:
		return maxf(_water_level - FLOAT_LEVEL, 0.0)
	return maxf(_water_level - BARGE_FLOAT, 0.0)


## Metres of water over the untouched mud right now.
func water_depth() -> float:
	return maxf(_water_level, 0.0)


## Where the seabed is in the scene: it leans against the barge's rocking and
## drops away under her as the tide lifts her. Worked out fresh, because the
## scenery only catches up once a frame.
func seabed_frame() -> Transform3D:
	return BargeMotion.attitude(attitude + Vector3(tide_lift(), 0.0, 0.0)).affine_inverse()


func dig_allowed() -> bool:
	return tide_state == "low"


func bag_capacity() -> int:
	return int(Upgrades.value("bag", int(upgrades.get("bag", 0))))


func pickup_radius() -> float:
	return Upgrades.value("magnet", int(upgrades.get("magnet", 0)))


func low_tide_length() -> float:
	var secs := LOW_TIDE_SECONDS + Upgrades.value("tide", int(upgrades.get("tide", 0))) * 60.0
	if town_done("pub"):
		secs += Town.PUB_TIDE_SECONDS
	if bool(Settings.get_value("gameplay", "slack_tide")):
		secs *= 2.0
	return secs


## Nearest active, still-buried salvage within reach, or -1.
func nearest_buried(pos: Vector3, reach: float) -> int:
	var best := -1
	var best_d := reach
	for i in salvage.size():
		var s := salvage[i]
		if not s.active or not s.buried:
			continue
		var flat := s.global_position - pos
		flat.y = 0
		var d := flat.length() - maxf(s.size.x, s.size.z) * 0.35
		if d <= best_d:
			best_d = d
			best = i
	return best


func _player_nodes() -> Dictionary:
	var out := {}
	for id in Net.roster.keys():
		var p := player_node(id)
		if p != null and crane.operator_id != id:
			out[id] = p
	return out


func _whale_saved() -> void:
	var reward := 18000 + 2500 * tide_number
	money += reward
	whales_saved += 1
	_whale_this_tide = true
	_whale_event.rpc("saved", reward)
	save_now(false)


@rpc("authority", "call_local", "reliable")
func _whale_event(kind: String, amount: int) -> void:
	match kind:
		"saved":
			whale.spout()
			Sfx.play("whale", whale.global_position + Vector3(0, 2, 0), 4.0, 0.0)
			Sfx.play("fanfare", null, 0.0, 0.0)
			Fx.confetti(self, whale.global_position + Vector3(0, 3, 0))
			Fx.cash_text(self, whale.global_position + Vector3(0, 4, 0), amount)
			hud.money_from(whale.global_position + Vector3(0, 4, 0))
			hud.banner("WHALE SAVED!", "It left you a giant pearl (+%s) and a whale-tooth necklace for the crew" % UIKit.cash(amount))
			_shake_near(whale.global_position, 0.4)
		"splash":
			Fx.splash_water(self, whale.global_position + Vector3(0, 2.0, 0))
			Sfx.play("splash", whale.global_position, -4.0)


## Host: a drone snatched a find. Returns what it's worth (0 if gone).
func drone_grab(index: int) -> int:
	if not finds.is_available(index):
		return 0
	var v := finds.find_value(index)
	_find_taken.rpc(index)
	return v


## Host: a drone dropped its load in the crate.
func drone_deliver(from: Vector3, count: int, worth: int) -> void:
	money += worth
	_tide_finds += count
	finds_stashed += count
	_stashed.rpc(from, count, finds_stashed, worth)


func drones_state() -> Array:
	return drones.state()


func apply_drones_state(s: Array) -> void:
	drones.apply_state(s)


func near_stash(pos: Vector3) -> bool:
	var flat := pos - STASH_POS
	flat.y = 0
	return flat.length() < STASH_REACH and pos.y > DECK_Y - 0.3


func near_radio(pos: Vector3) -> bool:
	return scenery.radio_spot != null and pos.distance_to(scenery.radio_spot.global_position) < 0.9


## Everyone's radio follows the host's: on or off, and the song.
@rpc("authority", "call_local", "reliable")
func _radio_state(on: bool, track: int) -> void:
	radio_on = on
	radio_track = track
	Sfx.radio_play(track if on else -1, scenery.radio_spot)


func _on_radio_finished() -> void:
	if multiplayer.is_server() and radio_on:
		_radio_gap = 4.0  # a breath between songs


func _update_radio(delta: float) -> void:
	if _radio_gap > 0.0:
		_radio_gap -= delta
		if _radio_gap <= 0.0 and radio_on:
			radio_track = (radio_track + 1) % Sfx.radio_tracks().size()
			_radio_state.rpc(radio_on, radio_track)


func near_bell(pos: Vector3) -> bool:
	return pos.distance_to(BELL_POS) < BELL_REACH


func _build_ramp_lever() -> void:
	var base := Build.box_mesh(Vector3(0.3, 0.5, 0.3), Color(0.25, 0.3, 0.32))
	base.position = LEVER_POS + Vector3(0, 0.25, 0)
	add_child(base)
	var stripe := Build.box_mesh(Vector3(0.31, 0.08, 0.31), Color(0.98, 0.78, 0.15))
	stripe.position = LEVER_POS + Vector3(0, 0.42, 0)
	add_child(stripe)
	_lever_handle = Node3D.new()
	_lever_handle.position = LEVER_POS + Vector3(0, 0.5, 0)
	add_child(_lever_handle)
	var stick := Build.cylinder_mesh(0.03, 0.7, Color(0.7, 0.7, 0.72), 8)
	stick.position.y = 0.35
	_lever_handle.add_child(stick)
	var knob := Build.sphere_mesh(0.07, Color(0.85, 0.12, 0.08), 10)
	knob.position.y = 0.72
	_lever_handle.add_child(knob)
	var label := Label3D.new()
	label.text = "RAMP"
	label.font_size = 30
	label.outline_size = 8
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = LEVER_POS + Vector3(0, 1.45, 0)
	add_child(label)
	add_child(Build.static_collider(Vector3(0.3, 0.5, 0.3), LEVER_POS + Vector3(0, 0.25, 0)))


func near_lever(pos: Vector3) -> bool:
	return pos.distance_to(LEVER_POS + Vector3(0, 0.9, 0)) < LEVER_REACH


func docked() -> bool:
	return Sites.is_dock(site) and not sailing()


## Tied up or anchored at an island or a dive spot.
func at_area() -> bool:
	return Sites.is_area(site) and not sailing()


## Alongside a quay or a jetty, with somewhere to lay the gangplank.
func alongside() -> bool:
	return Sites.has_quay(site) and not sailing()


## Standing in a shop: the dock's store, or Gannet Arms.
func at_store() -> bool:
	return docked() or (at_area() and Sites.store(site) != "")


func _ramp_target() -> float:
	if not ramp_down:
		return SceneryScript.RAMP_UP
	return SceneryScript.RAMP_FLAT if alongside() else SceneryScript.RAMP_MUD


func _animate_ramp(delta: float) -> void:
	if scenery.ramp == null:
		return
	_ramp_angle = move_toward(_ramp_angle, _ramp_target(), RAMP_SPEED * delta)
	scenery.ramp.rotation.z = _ramp_angle
	_lever_handle.rotation.z = lerp_angle(_lever_handle.rotation.z, -0.6 if ramp_down else 0.6, 1.0 - exp(-10.0 * delta))


# --- Rebuilding the harbour town -----------------------------------------------------------

func town_done(id: String) -> bool:
	return Town.is_done(id, town_funds, landmarks_landed)


func town_done_ids() -> Array:
	var out: Array = []
	for p in Town.PROJECTS:
		if town_done(p["id"]):
			out.append(p["id"])
	return out


## Host: someone put money in at the Town Projects board.
func _fund_project(id: String, who_id: int) -> void:
	if id == "storm":
		if not saltmere_rung:
			return
		storm_season = not storm_season
		_banner.rpc("STORM SEASON %s" % ("ON" if storm_season else "OFF"), "Storms twice as often, hauls pay 50% more." if storm_season else "Back to the usual weather.")
		_town_state.rpc(town_funds, landmarks_landed, saltmere_rung, storm_season)
		save_now(false)
		return
	var p := Town.get_project(id)
	if p.is_empty():
		return
	var owed := Town.remaining(id, town_funds)
	if owed <= 0:
		if not town_done(id):
			_private_toast.rpc_id(who_id, "That's paid for. It just needs %s brought home." % Town.landmark_name(str(p["needs"])))
		return
	var give := mini(mini(owed, Town.CHUNK), money)
	if give <= 0:
		_private_toast.rpc_id(who_id, "The crew's skint. Go and dig something up.")
		return
	var was_done := town_done(id)
	money -= give
	town_funds[id] = int(town_funds.get(id, 0)) + give
	_fx.rpc("buy", _buyer_fx_pos())
	if not was_done and town_done(id):
		_project_finished(id)
	else:
		_toast.rpc("%s put %s towards %s (%s still to go)." % [Net.player_name(who_id), UIKit.cash(give), p["name"], UIKit.cash(Town.remaining(id, town_funds))])
	_town_state.rpc(town_funds, landmarks_landed, saltmere_rung, storm_season)
	save_now(false)


## Host: checks for projects that just finished because a landmark came home.
func _check_projects(before: Array) -> void:
	for id in town_done_ids():
		if not before.has(id):
			_project_finished(id)


func _project_finished(id: String) -> void:
	var p := Town.get_project(id)
	_banner.rpc("%s IS DONE!" % str(p["name"]).to_upper(), str(p["perk"]))
	_fx.rpc("confetti", TownScene.BOARD_POS + Vector3(-0.5, 2.0, 0))
	if id == "tower":
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			_toast.rpc("The Saltmere Bell is up in the tower. Go and pull the rope at the end of the quay."))


@rpc("authority", "call_local", "reliable")
func _town_state(funds: Dictionary, landed: Array, rung: bool = false, storms: bool = false) -> void:
	town_funds = funds
	landmarks_landed = landed
	if not multiplayer.is_server():
		saltmere_rung = rung
		storm_season = storms
	_apply_town()


## Puts the quay town and anything that depends on it in line with the funds.
func _apply_town() -> void:
	scenery.set_town(town_done_ids(), town_funds, landmarks_landed, {"rung": saltmere_rung, "storm": storm_season})
	_log_t = 0.0


func near_bell_rope(pos: Vector3) -> bool:
	if not docked() or not town_done("tower"):
		return false
	var rope: Vector3 = scenery.world_root.global_transform * TownScene.ROPE_POS
	return Vector2(pos.x - rope.x, pos.z - rope.z).length() < ROPE_REACH and absf(pos.y - rope.y) < 2.5


## Host: someone pulled the bell rope on the quay.
func _ring_bell(id: int) -> void:
	if ledger.size() < Story.PAGE_COUNT:
		_private_toast.rpc_id(id, "A note's pinned to the rope in Agnes's hand: \"Not till the whole story's told.\" Find the rest of the Ledger.")
		return
	if finale_playing():
		return
	if not saltmere_rung:
		saltmere_rung = true
		var names: Array = []
		for pid in Net.roster.keys():
			names.append(Net.player_name(pid))
		_finale_play.rpc([tide_number, hauls, money, curios.size(), whales_saved], names)
		_town_state.rpc(town_funds, landmarks_landed, saltmere_rung, storm_season)
		save_now(false)
		return
	_bell_rung.rpc(Net.player_name(id))


@rpc("authority", "call_local", "reliable")
func _finale_play(stats: Array, names: Array) -> void:
	if finale_playing():
		return
	hud.set_tooltip("")
	scenery.show_names = false
	_finale = FinaleScript.new()
	_finale.world = self
	_finale.stats = stats
	_finale.crew = names
	_finale.finished.connect(func() -> void:
		scenery.show_names = true
		var me := local_player()
		if me != null and me.camera != null:
			me.camera.make_current()
		hud.banner("SALTMERE RUNG", "The town's home. The tides keep coming."))
	add_child(_finale)


## The bell any time after the ending: a swing, a bong, a cheer and a few rockets.
@rpc("authority", "call_local", "reliable")
func _bell_rung(who: String) -> void:
	var pivot: Node3D = scenery.town_bell_pivot()
	var at: Vector3 = scenery.world_root.global_transform * (TownScene.TOWER_POS + Vector3(0, TownScene.BELL_Y, 0))
	Sfx.play("bell", at, 6.0, 0.0, "SFX", 0.62)
	hud.toast("%s rang the Saltmere Bell. The whole quay cheers." % who)
	if pivot != null:
		var tw: Tween = pivot.create_tween()
		for k in 3:
			tw.tween_property(pivot, "rotation:z", 0.45 - k * 0.12, 0.8).set_trans(Tween.TRANS_SINE)
			tw.tween_property(pivot, "rotation:z", -0.45 + k * 0.12, 0.8).set_trans(Tween.TRANS_SINE)
		tw.tween_property(pivot, "rotation:z", 0.0, 0.6)
	for k in 4:
		get_tree().create_timer(0.6 + k * 0.5).timeout.connect(func() -> void:
			Fx.firework(self, scenery.world_root.global_transform * Vector3(randf_range(-35, -5), randf_range(22, 34), randf_range(-25, 25)), Color.from_hsv(randf(), 0.6, 1.0)))


## The captain's log chalkboard on the quay: the long goals.
func captains_log() -> String:
	var hats := 0
	var stats := cosmetic_stats()
	for i in Cosmetics.HATS.size():
		if Cosmetics.unlocked("hat", i, stats):
			hats += 1
	var tick := func(done: bool) -> String: return "[x]" if done else "[  ]"
	var lines: Array = [
		"CAPTAIN'S LOG",
		"%s Every curio on the shelves  %d / %d" % [tick.call(curios.size() >= FindsScript.curio_count()), curios.size(), FindsScript.curio_count()],
		"%s Every hat in the sea chest  %d / %d" % [tick.call(hats >= Cosmetics.HATS.size()), hats, Cosmetics.HATS.size()],
		"%s 100 big lifts  %d / 100" % [tick.call(hauls >= 100), mini(hauls, 100)],
		"%s A whale saved 5 tides running  %d / 5" % [tick.call(best_whale_streak >= 5), mini(best_whale_streak, 5)],
		"%s Every Ledger page  %d / %d" % [tick.call(ledger.size() >= Story.PAGE_COUNT), ledger.size(), Story.PAGE_COUNT],
		"%s Ring the Saltmere Bell" % tick.call(saltmere_rung),
	]
	return "\n".join(PackedStringArray(lines))


## Host, at the end of a tide: what the town hands the crew.
## What the town paid out this tide, for the report: museum visitors for
## the curios on show, and the bank's interest.
func _town_payouts() -> Dictionary:
	var out := {}
	if town_done("museum") and curios.size() > 0:
		var visitors := curios.size() * Town.MUSEUM_PER_CURIO
		money += visitors
		out["museum"] = visitors
	if town_done("bank"):
		var interest := mini(int(money * Town.BANK_RATE), Town.BANK_CAP)
		if interest > 0:
			money += interest
			out["bank"] = interest
	return out


func _town_tooltip(id: String) -> void:
	if id == "storm":
		if not saltmere_rung:
			hud.set_tooltip("Storm season", "Ring the Saltmere Bell first. Then, for crews who fancy it rough: storms twice as often, and every big haul pays 50% more.", "Locked")
		else:
			hud.set_tooltip("Storm season", "Storms twice as often, and every big haul pays 50% more.", "[E] Turn it %s   (it's %s)" % ["off" if storm_season else "on", "on" if storm_season else "off"])
		return
	var p := Town.get_project(id)
	var put := int(town_funds.get(id, 0))
	var cost := int(p["cost"])
	var needs := str(p["needs"])
	var body := "%s\n\nPerk: %s\n\n%s of %s put in" % [p["blurb"], p["perk"], UIKit.cash(put), UIKit.cash(cost)]
	if not needs.is_empty():
		body += "\nAlso needs %s%s" % [Town.landmark_name(needs), " (home!)" if landmarks_landed.has(needs) else ""]
	var action := ""
	if town_done(id):
		action = "Finished"
	elif put >= cost:
		action = "Paid for · waiting on %s" % Town.landmark_name(needs)
	elif money <= 0:
		action = "The crew's skint"
	else:
		action = "[E] Put in %s" % UIKit.cash(mini(mini(cost - put, Town.CHUNK), money))
	hud.set_tooltip(str(p["name"]), body, action)


func _town_hint(id: String) -> String:
	if id == "storm":
		return ("[E] Turn storm season %s" % ("off" if storm_season else "on")) if saltmere_rung else "{lock|Storm season} {bell|Ring the Saltmere Bell first}"
	var p := Town.get_project(id)
	if town_done(id):
		return "{check|%s}" % p["name"]
	var owed := Town.remaining(id, town_funds)
	if owed <= 0:
		return "{check|%s} {lock|Needs %s}" % [p["name"], Town.landmark_name(str(p["needs"]))]
	return "[E] Put money towards %s {coin|%s}" % [p["name"], UIKit.cash(mini(mini(owed, Town.CHUNK), money))] if money > 0 else "{lock|%s} {coin|!$0}" % p["name"]


# --- The shop on the dock -------------------------------------------------------------

## Puts the stock out on its stands while we're at the dock, keeps the price
## tags right, and shows the card for whatever the local sailor is eyeing.
func _update_store() -> void:
	var shop := "dock" if scenery.site == Sites.DOCK else (Sites.store(scenery.site) if scenery.site >= 0 else "")
	var want := shop != ""
	if _store != null and str(_store.get_meta("shop", "")) != shop:
		_store.queue_free()
		_store = null
		_stands.clear()
	if want and _store == null:
		if shop == "dock":
			_build_store_stock()
		else:
			_build_area_stock(shop)
	elif not want and _store != null:
		_store.queue_free()
		_store = null
		_stands.clear()
	if _store == null:
		hud.set_tooltip("")
		return
	_store.transform = scenery.world_root.transform
	_log_t -= get_process_delta_time()
	if _log_t <= 0.0:
		_log_t = 1.0
		var chalk: Label3D = scenery.town_log_label()
		if chalk != null:
			chalk.text = captains_log()
	var me := local_player()
	if _jobs_board_tooltip(me):
		return
	var look := targeted_stand(me) if me != null and at_store() else ""
	if look == "":
		hud.set_tooltip("")
		return
	if look.begins_with("town:"):
		_town_tooltip(look.substr(5))
		return
	if look == "shells":
		var sbody := "A box of %d shells for the rusty shotgun on the gun rack. Keeps the gulls honest." % SHELL_PACK
		sbody += "\n\nThe crew has %d of %d." % [shells, shells_max()]
		if not has_shotgun:
			hud.set_tooltip("Shotgun Shells", sbody + "\nNo shotgun yet. Something in the metal junk might have one.", UIKit.cash(SHELL_COST))
		elif shells >= shells_max():
			hud.set_tooltip("Shotgun Shells", sbody, "Can't carry any more")
		else:
			hud.set_tooltip("Shotgun Shells", sbody, "[E] Buy   %s" % UIKit.cash(SHELL_COST) if money >= SHELL_COST else "%s   ·   %s short" % [UIKit.cash(SHELL_COST), UIKit.cash(SHELL_COST - money)])
		return
	if look == "spare_sling" or look == "spare_cable":
		var sling := look == "spare_sling"
		var what := "A spare sling for the rigging bin on the barge. When one snaps out on the mud, press E at the bin to fit it and carry on." if sling \
			else "A spare reel of hoist cable for the rigging bin. If the cable parts it goes straight on, with no repair bill. Heavier crane cable takes more room: this one takes %d space%s." % [spare_cable_size(), "" if spare_cable_size() == 1 else "s"]
		what += "\n\nIn the bin: %s." % bin_summary()
		var price := spare_cost(look)
		var why := spare_block_reason(look)
		var foot := "%s   ·   %s" % [UIKit.cash(price), why]
		if why.is_empty():
			foot = "[E] Buy   %s" % UIKit.cash(price) if money >= price else "%s   ·   %s short" % [UIKit.cash(price), UIKit.cash(price - money)]
		hud.set_tooltip("Spare Sling" if sling else "Spare Cable Reel", what, foot)
		return
	var t := Upgrades.track(look)
	var level := int(upgrades.get(look, 0))
	var cost := shop_cost(look, level)
	if bool(t.get("gun", false)) and not has_shotgun:
		hud.set_tooltip(str(t["name"]), str(t["desc"]), "No shotgun to fit it to yet. There's one in the metal junk somewhere.")
		return
	# one line on what it is, then what changes, then the price
	var desc := str(t["desc"])
	var stop := desc.find(". ")
	if stop > 0:
		desc = desc.substr(0, stop + 1)
	var now_v := Upgrades.format_value(look, Upgrades.value(look, level))
	var locked := Upgrades.locked_reason(look, upgrades)
	if look == "rig" and broken_slings > 0:
		var bill := sling_replace_cost()
		var gone := "%d snapped sling%s to replace before anything else.\nDown to %d until you do." % [broken_slings, "" if broken_slings == 1 else "s", crane.max_slings]
		hud.set_tooltip("Replace Slings", gone, "[E] Replace   %s" % UIKit.cash(bill) if money >= bill else "%s   ·   %s short" % [UIKit.cash(bill), UIKit.cash(bill - money)])
		return
	if cost < 0:
		hud.set_tooltip(str(t["name"]), "%s\n\n%s  ·  %s" % [desc, Upgrades.tier_name(look, level), now_v], "Sold out")
		return
	var next_v := Upgrades.format_value(look, Upgrades.value(look, level + 1))
	var body := "%s  →  %s\n%s  →  %s\n\n%s" % [Upgrades.tier_name(look, level), Upgrades.tier_name(look, level + 1), now_v, next_v, desc]
	if str(t.get("unit", "x")) == "":
		# nothing to measure (a boat, the digger): just what you've got and what's next
		body = "%s  →  %s\n\n%s" % [Upgrades.tier_name(look, level) if level > 0 else now_v.capitalize(), Upgrades.tier_name(look, level + 1), desc]
	if not locked.is_empty():
		hud.set_tooltip(str(t["name"]), body, "%s   ·   %s" % [UIKit.cash(cost), locked])
	elif money >= cost:
		hud.set_tooltip(str(t["name"]), body, "[E] %s   %s" % ["Upgrade" if level > 0 else "Buy", UIKit.cash(cost)])
	else:
		hud.set_tooltip(str(t["name"]), body, "%s   ·   %s short" % [UIKit.cash(cost), UIKit.cash(cost - money)])


func _build_store_stock() -> void:
	_store = Node3D.new()
	_store.name = "StoreStock"
	_store.set_meta("shop", "dock")
	add_child(_store)
	_stands.clear()
	var i := 0
	for t in Upgrades.TRACKS:
		if i >= STAND_SPOTS.size():
			break
		var id: String = t["id"]
		if Upgrades.store_of(id) != "":
			continue  # sold somewhere else
		var spot: Vector3 = STAND_SPOTS[i]
		i += 1
		_store.add_child(_shop_stand(spot))
		_store.add_child(Build.static_collider(Vector3(0.8, 0.9, 0.8), spot + Vector3(0, 0.45, 0)))
		var item := ShopItems.model(id, _stand_tier(id))
		item.set_meta("tier", _stand_tier(id))
		item.position = spot + Vector3(0, STAND_TOP, 0)
		item.rotation.y = -PI / 2 + 0.3
		item.name = "Item_" + id
		_store.add_child(item)
		var tag := _stand_tag(spot)
		_stands.append([id, spot, tag, item])
	# not upgrades: spares for the rigging bin and shotgun shells
	for extra: String in STAND_EXTRAS:
		if i >= STAND_SPOTS.size():
			break
		var spot: Vector3 = STAND_SPOTS[i]
		i += 1
		_store.add_child(_shop_stand(spot))
		_store.add_child(Build.static_collider(Vector3(0.8, 0.9, 0.8), spot + Vector3(0, 0.45, 0)))
		var box := ShopItems.model(extra)
		box.position = spot + Vector3(0, STAND_TOP, 0)
		box.rotation.y = -PI / 2 + 0.3
		box.name = "Item_" + extra
		_store.add_child(box)
		var tag := _stand_tag(spot)
		_stands.append([extra, spot, tag, box])
	# the Town Projects board's plaques work like stands: look and press E
	for k in Town.count():
		_stands.append(["town:" + str(Town.PROJECTS[k]["id"]), TownScene.plaque_pos(k) - Vector3(0, 1.15, 0), null, null])
	_stands.append(["town:storm", TownScene.STORM_SIGN_POS - Vector3(0, 1.15, 0), null, null])
	_refresh_price_tags()


const STAND_TOP := 0.93

func _shop_stand(spot: Vector3) -> Node3D:
	var stand := Props.custom_model("shop_stand")
	stand.position = spot
	stand.rotation.y = -PI / 2
	return stand


## Name and price, chalked on the slate on a stand's front.
func _stand_tag(spot: Vector3) -> Label3D:
	var tag := Label3D.new()
	tag.font_size = 46
	tag.outline_size = 6
	tag.pixel_size = 0.002
	tag.position = spot + Vector3(-0.415, 0.6, 0)
	tag.rotation.y = -PI / 2
	_store.add_child(tag)
	return tag


func _refresh_price_tags() -> void:
	for st in _stands:
		var id: String = st[0]
		if id.begins_with("town:"):
			continue
		var tag: Label3D = st[2]
		if id == "shells":
			tag.text = "Shells x%d\n%s" % [SHELL_PACK, UIKit.cash(SHELL_COST)]
			tag.modulate = Color(0.6, 1.0, 0.6) if money >= SHELL_COST and has_shotgun else Color(1.0, 0.95, 0.85)
			continue
		if id == "spare_sling" or id == "spare_cable":
			var price := spare_cost(id)
			tag.text = "%s\n%s" % ["Spare Sling" if id == "spare_sling" else "Spare Cable", UIKit.cash(price)]
			tag.modulate = Color(0.6, 1.0, 0.6) if money >= price and spare_block_reason(id).is_empty() else Color(1.0, 0.95, 0.85)
			continue
		var level := int(upgrades.get(id, 0))
		var cost := shop_cost(id, level)
		var name_text := str(Upgrades.track(id)["name"])
		var old_item: Node3D = st[3]
		if is_instance_valid(old_item) and int(old_item.get_meta("tier", 1)) != _stand_tier(id):
			# the stand shows whatever you'd buy next
			var fresh := ShopItems.model(id, _stand_tier(id))
			fresh.set_meta("tier", _stand_tier(id))
			fresh.transform = old_item.transform
			old_item.get_parent().add_child(fresh)
			old_item.queue_free()
			fresh.name = old_item.name
			st[3] = fresh
		if cost < 0:
			tag.text = "%s\nSOLD OUT" % name_text
			tag.modulate = Color(0.7, 0.7, 0.7)
		else:
			tag.text = "%s\n%s" % [name_text, UIKit.cash(cost)]
			tag.modulate = Color(0.6, 1.0, 0.6) if money >= cost else Color(1.0, 0.95, 0.85)


## What the next tier of an upgrade costs here, after any town discount.
func shop_cost(track_id: String, level: int) -> int:
	var cost := Upgrades.next_cost(track_id, level)
	if cost > 0 and multiplayer.is_server() and Settings.dev_mode():
		return 0
	if cost > 0 and town_done("chandlery"):
		cost = int(roundf(cost * Town.SHOP_DISCOUNT / 10.0)) * 10
	return cost


## Which tier's model goes on a stand: the next one to buy, or the top one
## once it's sold out.
func _stand_tier(id: String) -> int:
	return clampi(int(upgrades.get(id, 0)) + 1, 1, maxi(Upgrades.max_level(id), 1))


## The upgrade track whose stand the sailor is looking at (or standing at).
## Where the odd jobs board stands on the quay (until the crew has a boat).
const JOBS_BOARD_POS := Vector3(SceneryScript.QUAY_EDGE + 3.4, DECK_Y, -3.6)


## The odd jobs board's card, while the local sailor is reading it. True if shown.
func _jobs_board_tooltip(me: PlayerScript) -> bool:
	if me == null or vessel != VESSEL_NONE or me.camera == null:
		return false
	var eye: Vector3 = me.camera.global_position
	var to := JOBS_BOARD_POS + Vector3(0, 1.5, 0) - eye
	if to.length() > 4.5 or me.look_direction().dot(to.normalized()) < 0.8:
		return false
	var crate_pay := int(FindsScript.KINDS[FindsScript.kind_index("fishcrate")][1])
	var body := "\n".join(PackedStringArray([
		"FISH CRATES: the stack at the north end of the quay. Pick one up [E] and carry it to the fish barrow. %s a crate." % UIKit.cash(crate_pay),
		"LITTER: bottles, tins, old boots and the like lying about the quay. Pick it up and sell it at the barrow too.",
		"New crates come in a little while after the quay's cleared.",
		"",
		"Saving for the dinghy: %s of %s." % [UIKit.cash(mini(money, DINGHY_GOAL)), UIKit.cash(DINGHY_GOAL)],
	]))
	hud.set_tooltip("Odd Jobs", body, "Sell at the fish barrow")
	return true


func targeted_stand(me: PlayerScript) -> String:
	if me == null or _stands.is_empty():
		return ""
	var eye: Vector3 = me.camera.global_position if me.camera != null else me.global_position + Vector3(0, 1.6, 0)
	var dir := me.look_direction()
	var best := ""
	var best_score := 0.0
	for st in _stands:
		var item_pos: Vector3 = scenery.world_root.transform * (st[1] + Vector3(0, 1.15, 0))
		var to := item_pos - eye
		var dist := to.length()
		if dist > STAND_REACH:
			continue
		var facing := dir.dot(to / dist)
		var score := facing - dist * 0.04
		if facing > 0.9 and score > best_score:
			best_score = score
			best = st[0]
	return best


func wheel_hub() -> Vector3:
	return WHEEL_POS + Vector3(0, 1.15, 0.22)


## Standing inside the wheelhouse and reaching for the wheel (not reaching
## through the wall from the deck outside).
func at_wheel(p: Node3D) -> bool:
	if vessel == VESSEL_NONE:
		return false
	if vessel != VESSEL_BARGE:
		var off := p.global_position - HELM_STAND
		return Vector2(off.x, off.z).length() < 1.0 and p.global_position.y > DECK_Y - 0.5
	var c: Vector3 = SceneryScript.HOUSE_CENTER
	var h: Vector2 = SceneryScript.HOUSE_HALF
	var q := p.global_position
	var inside := absf(q.x - c.x) < h.x and absf(q.z - c.z) < h.y and q.y > DECK_Y - 0.5
	return inside and near_wheel(p.hand_position())


func near_wheel(pos: Vector3) -> bool:
	return pos.distance_to(wheel_hub()) < WHEEL_REACH


func sailing() -> bool:
	return sail_to >= 0


## Why the barge can't sail right now, or "" if it can.
func sail_block_reason() -> String:
	if sailing():
		return "We're under way to %s!" % Sites.site_name(sail_to)
	if tide_state != "high":
		return "The tide's out and we're sat on the mud. Sail at high tide."
	if crane.attached != null:
		return "Unhook the crane before we sail."
	return ""


# --- Players ----------------------------------------------------------------------

func _sync_players() -> void:
	var names := PackedStringArray()
	for id in Net.roster.keys():
		names.append(Net.roster[id]["name"])
	print("Crew aboard: ", ", ".join(names))
	for child in players_root.get_children():
		var cid := int(String(child.name))
		if not Net.roster.has(cid):
			if hook_holder == cid:
				hook_holder = 0
			if gun_holder == cid:
				gun_holder = 0
			if multiplayer.is_server() and crane.operator_id == cid:
				crane.operator_id = 0
			if multiplayer.is_server() and excavator.operator_id == cid:
				excavator.operator_id = 0
			child.queue_free()
	for id in Net.roster.keys():
		var node_name := str(id)
		if players_root.has_node(node_name):
			var existing := players_root.get_node(node_name) as PlayerScript
			if existing.character != Net.character_of(id) or existing.look != Net.look_of(id):
				existing.apply_character(Net.character_of(id), Net.look_of(id))
			continue
		var p: PlayerScript = PlayerScript.new()
		p.name = node_name
		p.peer_id = id
		p.display_name = Net.roster[id]["name"]
		p.crew_color = Net.roster[id]["color"]
		p.character = Net.character_of(id)
		p.look = Net.look_of(id).duplicate()
		p.world = self
		p.set_multiplayer_authority(id)
		p.position = spawn_point(id)
		players_root.add_child(p)
	if multiplayer.is_server():
		# bring anyone new up to speed on things the snapshot doesn't carry
		for id in Net.roster.keys():
			if id == 1 or _known_peers.has(id):
				continue
			_known_peers[id] = true
			_upgrades_state.rpc_id(id, upgrades)
			if broken_slings > 0 or spare_slings > 0 or spare_cables > 0:
				_rig_state.rpc_id(id, broken_slings, spare_slings, spare_cables)
				if crane.cable_gone:
					_set_cable_gone.rpc_id(id, true)
			_radio_state.rpc_id(id, radio_on, radio_track)
			_barge_name_is.rpc_id(id, barge_name)
			_ledger_state.rpc_id(id, ledger)
			_town_state.rpc_id(id, town_funds, landmarks_landed, saltmere_rung, storm_season)
			_key_marks.rpc_id(id, _key_mark_list())
			_send_site_tells()
			_finds_state.rpc_id(id, _finds_seed, _finds_count, _finds_extra, finds.taken_indices())
			_bag_update.rpc_id(id, 0, 0)
			if dig_field() != null:
				_field_full.rpc_id(id, dig_field().pack())


func player_node(id: int) -> PlayerScript:
	return players_root.get_node_or_null(str(id)) as PlayerScript


func local_player() -> PlayerScript:
	return player_node(multiplayer.get_unique_id())


# --- Host simulation ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_update_water(delta)
	if not multiplayer.is_server():
		sea_time += delta
		_apply_gravity()
		return
	playtime += delta
	_autosave_accum += delta
	if _autosave_accum >= AUTOSAVE_SECONDS:
		_autosave_accum = 0.0
		save_now(false)
		if not Saves.current_id.is_empty():
			hud.toast("Autosaved.")
	_server_tide(delta)
	_server_boat(delta)
	_tick_dock_jobs(delta)
	for s in salvage:
		s.server_step(delta)
	crane.sling_limit_kg = _sling_limit()
	crane.snap_enabled = break_cost != "off"
	crane.server_step(delta)
	_server_sea(delta)
	_server_check_snap()
	_server_excavator(delta)
	_server_field()
	_server_hook_guiding()
	_server_check_break_free()
	_server_check_slip(delta)
	drones.server_step(delta)
	_server_gulls(delta)
	_server_chatter(delta)
	if whale.server_step(delta, _player_nodes()):
		_whale_saved()
	_check_accum += delta
	if _check_accum >= 0.25:
		_check_accum = 0.0
		_server_check_delivery()
		_server_check_stash()
		_server_check_cosmetics()

	_snap_accum += delta
	if _snap_accum >= 1.0 / SNAPSHOT_RATE:
		_snap_accum = 0.0
		_send_snapshot()


## Amplitude of the swell where the barge is right now: the open sea's, less
## whatever the shallows over the flats take out of it.
func sea_amp() -> float:
	return sea_state * (1.0 if sailing() else Waves.shoaling(_water_level))


## Height of the sea's surface at a spot in the scene (x, z near the barge),
## as it is drawn on this machine.
func sea_surface_y(at: Vector3) -> float:
	var sea := Waves.to_sea(Vector2(at.x, at.z), _vis_pos, _vis_yaw)
	var up := _water_level + Waves.height(sea, sea_time, sea_amp())
	return (scenery.rock * Vector3(at.x, up, at.z)).y


## What a sailor would call the sea that's running.
func sea_name() -> String:
	var amp := sea_amp()
	if amp < 0.12:
		return "flat calm"
	if amp < 0.27:
		return "slight"
	if amp < 0.42:
		return "choppy"
	return "rough"


func deck_length() -> float:
	return BARGE_SIZE.z + _deck_extra


## Everything heavy enough to lean her: the crane's pull, boom and
## counterweight, salvage landed on deck, the excavator. [kg, x, z] each.
func _heel_loads() -> Array:
	var loads: Array = crane.heel_loads()
	for sv in salvage:
		if sv.active and sv != crane.attached and not sv.freeze and on_deck(sv.global_position):
			loads.append([sv.mass, sv.global_position.x, sv.global_position.z])
	if excavator.owned and excavator.on_deck(excavator.position):
		loads.append([EXCAVATOR_KG, excavator.position.x, excavator.position.z])
	return loads


## Host, every physics tick: the sea's clock and state, and the barge on it.
func _server_sea(delta: float) -> void:
	sea_time += delta
	sea_state = Waves.step_state(sea_state, Waves.wanted_amplitude(weather.kind, weather.k, sea_time), delta)
	var want := 1.0
	if not sailing():
		# tied up hard alongside at the dock; elsewhere she floats once the
		# tide's far enough in to lift her off the mud
		want = 0.0 if docked() else smoothstep(FLOAT_FROM, FLOAT_FULL, _water_level)
	afloat = maxf(want, afloat - delta) if want < afloat else minf(want, afloat + delta * 0.4)
	if afloat <= 0.0:
		motion.reset()
		attitude = Vector3.ZERO
		load_list = 0.0
	else:
		motion.step(delta, deck_length(), boat_pos, boat_yaw, sea_time, sea_amp(), _heel_loads(),
			boat_speed, _boat_accel, _yaw_rate)
		attitude = motion.shown(deck_length()) * afloat
		# what the loads alone would lean her to, steadied so a snatch on the
		# rope doesn't make the dash flicker
		var lean := rad_to_deg(BargeMotion.ROLL_LIMIT * tanh(motion.static_list / BargeMotion.ROLL_LIMIT)) * afloat
		load_list = lerpf(load_list, lean, 1.0 - exp(-delta / 0.8))
	_apply_gravity()
	_carry_seabed_salvage()


## The barge stays level in the scene and the world leans instead, so "down"
## has to lean with it: a load on the hook hangs toward the low side, and
## loose gear on a listing deck feels the slope.
func _apply_gravity() -> void:
	var dir := (BargeMotion.attitude(attitude).basis.inverse() * Vector3.DOWN).normalized()
	if dir.distance_squared_to(_gravity_dir) < 1e-10:
		return
	_gravity_dir = dir
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, dir)


## Host: salvage lying out on the seabed belongs to the seabed, so when the
## sea and the spot move about the floating barge it goes with them.
func _carry_seabed_salvage() -> void:
	var frame: Transform3D = scenery.world_root.global_transform
	var steady: bool = not sailing() and scenery.site == site
	if steady and _sea_frame_ok and not frame.is_equal_approx(_sea_frame_was):
		var shift := frame * _sea_frame_was.affine_inverse()
		# only the gentle rocking at anchor: never the jump when a spot is rebuilt
		if shift.origin.length() < 0.5 and shift.basis.get_rotation_quaternion().get_angle() < 0.05:
			for i in salvage.size():
				var sv := salvage[i]
				if sv.active and sv != crane.attached and not _delivering.has(i) and not on_deck(sv.global_position):
					sv.global_transform = shift * sv.global_transform
	_sea_frame_was = frame
	_sea_frame_ok = steady


## How high the tide stands over the mud at a spot. Alongside the quay she's
## tied up hard and the dock was built to her deck, so nothing lifts there.
func high_water_at(id: int) -> float:
	return FLOAT_LEVEL if Sites.is_dock(id) or Sites.is_area(id) else HIGH_WATER + Sites.deep(id)


func _update_water(delta: float = 0.0) -> void:
	if sailing() and scenery != null and scenery.site >= 0:
		# under way the bottom shelves gently from one spot's depth to the next
		_high_water = move_toward(_high_water, high_water_at(scenery.site), delta)
	else:
		_high_water = high_water_at(site)
	var target := _high_water
	match tide_state:
		"low": target = LOW_WATER
		"draining": target = lerpf(LOW_WATER, _high_water, clampf(tide_time_left / DRAIN_SECONDS, 0.0, 1.0))
		"flooding": target = lerpf(_high_water, LOW_WATER, clampf(tide_time_left / FLOOD_SECONDS, 0.0, 1.0))
	_water_level = target
	if _tide_water != null and _tide_water.material_override is ShaderMaterial:
		# a few centimetres over the flats is all edge: thin the foam right down
		(_tide_water.material_override as ShaderMaterial).set_shader_parameter("shore_foam", lerpf(0.0, 1.0, smoothstep(0.05, 0.8, _water_level)))
	# the open sea past the shelf stays at its own level (Scenery.SEA_FLOOR)
	# while the tide's out; the tide's sheet only shows once it's well above
	# that, more than the two sets of waves together, or the two surfaces cut
	# through each other in patches that flicker with the waves. Below that
	# it's under the mud everywhere but the bottom of a deep hole.
	var low_sea := _low_sea_showing()
	_tide_water.visible = _water_level > LOW_WATER + 0.05 and not low_sea and not _tide_sheet_hidden
	scenery.set_low_sea(low_sea)
	# and the far sea carries on from whichever water's showing, in the same
	# colours, or the join shows as a line across the water
	if _far_sea != null and _far_sea_low_mat != null:
		var want: Material = _far_sea_low_mat if low_sea else _tide_water.material_override
		if _far_sea.material_override != want:
			_far_sea.material_override = want
	scenery.set_pools_dry(_water_level < 0.02)


func _low_sea_showing() -> bool:
	return _water_level < scenery.SEA_FLOOR + LOW_SEA_GAP


func _server_tide(delta: float) -> void:
	if tide_state == "high":
		return
	tide_time_left -= delta
	if tide_state == "low" and tide_time_left <= 60.0 and tide_time_left + delta > 60.0:
		_toast.rpc("One minute! The tide's turning!")
	if tide_time_left > 0.0:
		return
	match tide_state:
		"draining":
			_begin_low_tide()
		"low":
			tide_state = "flooding"
			_excavator_home("The sea's coming! The excavator trundled itself back aboard.")
			tide_time_left = FLOOD_SECONDS
			tide_total = FLOOD_SECONDS
			_toast.rpc("Here comes the sea! Everyone back aboard!")
			_fx.rpc("whistle", Vector3.ZERO)
			_banner.rpc("HERE COMES THE SEA!", "Everyone back aboard")
			bark(0, "tide_in")
		"flooding":
			_end_tide()


## Host: someone rang the bell.
func start_draining() -> void:
	if tide_state != "high" or sailing() or docked():
		return
	tide_state = "draining"
	tide_time_left = DRAIN_SECONDS
	tide_total = DRAIN_SECONDS
	_tide_start_money = money
	_tide_start_hauls = hauls
	_tide_finds = 0


func _begin_low_tide() -> void:
	tide_number += 1
	tide_state = "low"
	tide_total = low_tide_length()
	tide_time_left = tide_total
	_refresh_salvage()
	_finds_seed = _rng.randi()
	_finds_count = int(Upgrades.value("sonar", int(upgrades.get("sonar", 0))) * Sites.finds_mult(site))
	_spawn_finds.rpc(_finds_seed, _finds_count)
	_lay_curios()
	_toast.rpc(BARKS_TIDE_OUT.pick_random())
	bark(0, "tide_out")
	_fx.rpc("horn", Vector3.ZERO)
	weather.roll(tide_number, _rng, forecast, storm_season)
	forecast = -1
	gulls.spawn(mini(2 + tide_number / 2, 6))
	# now and then something big washes up
	if tide_number == 2 or (tide_number > 2 and _rng.randf() < 0.3):
		var spot := _site_to_world() * Vector3(_rng.randf_range(-22.0, 22.0), 0, _rng.randf_range(-52.0, -44.0))
		spot.y = 0.0
		whale.spawn(spot)
		_banner.rpc("A WHALE IS STRANDED!", "Push it back to the sea, and keep it wet")
		bark(0, "whale", 1.0, true)
		_toast.rpc("There's a whale beached out past the dig site! All hands, push it back to sea!")
	else:
		_banner.rpc("LOW TIDE!", "Dig, haul, grab everything")


func _end_tide() -> void:
	tide_state = "high"
	tide_time_left = 0.0
	# anyone still on the mud gets carried back aboard
	for id in Net.roster.keys():
		var p := player_node(id)
		if p != null and not on_deck(p.global_position) and crane.operator_id != id:
			_wash_aboard.rpc_id(id)
	for i in salvage.size():
		var c := salvage[i]
		if c.active and c.kind == "whale" and not on_deck(c.global_position) and not _delivering.has(i):
			if crane.attached == c:
				crane.detach()
			c.freeze = true
			c.set_active(false)
			c.global_position = Vector3(0, -30, 0)
	if whale.active and not whale.leaving:
		whale.release()
		_toast.rpc("The tide floated the whale off. Push it out yourselves next time for a reward!")
	gulls.clear()
	_refresh_salvage(true)
	_silt_up_field()
	var left := finds.remaining()
	_clear_finds.rpc()
	var earned := money - _tide_start_money
	var report := {"tide": tide_number, "earned": earned, "hauls": hauls - _tide_start_hauls,
		"finds": _tide_finds, "lost": left, "forecast": -1}
	report.merge(_town_payouts())
	whale_streak = whale_streak + 1 if _whale_this_tide else 0
	best_whale_streak = maxi(best_whale_streak, whale_streak)
	_whale_this_tide = false
	if town_done("office"):
		var roll := _rng.randf() * (0.5 if storm_season else 1.0)
		forecast = 2 if roll < 0.15 else (1 if roll < 0.45 else 0)
		report["forecast"] = forecast
	_tide_report.rpc(report)
	save_now(false)


## Buries a piece in the mud at a spot on the flats, wherever the tide has
## the flats sitting under the barge just now.
func _bury(s: SalvageScript, spot: Vector3, yaw: float) -> void:
	s.bury_at(spot, yaw)
	s.global_transform = seabed_frame() * s.global_transform
	s.pin_here()


## Puts something new in every empty salvage slot, anywhere on the spot's
## soft mud: not handed to the crane, it's up to the crew to settle her where
## she'll reach. With `rebury` (the sea's just come back in), ordinary salvage
## nobody has dug down to goes back under somewhere new; anything with a hook
## point showing stays put. The pieces of old Saltmere never move.
func _refresh_salvage(rebury := false) -> void:
	if Sites.is_dock(site) or Sites.is_area(site):
		return
	_update_water()
	if rebury:
		for i in salvage.size():
			var s := salvage[i]
			if s.active and s.buried and s.kind != "whale" and not _is_key_piece(s.kind) \
					and s.exposed_mask == 0 and s.dig < 0.02 and not _delivering.has(i) and not on_deck(s.global_position):
				# untouched ones get moved on; anything the crew's started digging stays put
				s.freeze = true
				s.set_active(false)
				s.global_position = Vector3(0, -30, 0)
	var used: Array[Vector3] = []
	var have_big := false
	for s in salvage:
		if s.active:
			used.append(s.global_position)
			if SalvageScript.BIG_KINDS.has(s.kind):
				have_big = true
	_bury_key_pieces(used)
	var out_there := 0
	for s in salvage:
		if s.active and not on_deck(s.global_position) and not _is_key_piece(s.kind) and s.kind != "whale":
			out_there += 1
	var big_kind := "" if have_big else _roll_big_kind()
	var to_world := _site_to_world()
	for i in salvage.size():
		var s := salvage[i]
		if s.active and not _delivering.has(i):
			continue
		if out_there >= SITE_PIECES:
			break
		var kind := big_kind if big_kind != "" else Sites.pick_kind(site, _rng, 0.7 if vessel < VESSEL_BARGE else 0.0)
		big_kind = ""
		var spot_site := _pick_field_spot(used, kind, to_world)
		if spot_site == Vector3.INF:
			continue
		var yaw := _rng.randf_range(-PI, PI)
		var xf := to_world * Transform3D(Basis(Vector3.UP, yaw), spot_site)
		var spot := Vector3(xf.origin.x, 0.0, xf.origin.z)
		out_there += 1
		_delivering.erase(i)
		s.set_kind(kind)
		used.append(spot)
		_bury(s, spot, xf.basis.get_euler().y)
	_send_site_tells()


func _roll_big_kind() -> String:
	var barge_lvl := int(upgrades.get("barge", 0))
	if barge_lvl >= 1 and _rng.randf() < BIG_CHANCE:
		return "bus" if barge_lvl >= 2 and _rng.randf() < 0.5 else "wheelhouse"
	return ""


## Somewhere on the spot's soft mud (in the spot's own space) for a piece of
## `kind`, clear of what's already buried (scene positions) and not under the
## barge where she sits. Vector3.INF if nowhere fits.
func _pick_field_spot(used: Array[Vector3], kind: String, to_world: Transform3D, avoid_barge := true) -> Vector3:
	var size: Vector3 = SalvageScript.KINDS[kind]["size"]
	var m := maxf(size.x, size.z) * 0.5 + 1.5
	var field := DigField.rect().grow(-m)
	var best := Vector3.INF
	var best_gap := -1.0
	for attempt in 60:
		var p := Vector3(_rng.randf_range(field.position.x, field.end.x), 0.0, _rng.randf_range(field.position.y, field.end.y))
		var w := to_world * p
		if avoid_barge and _under_barge(Vector3(w.x, 0.0, w.z), size + Vector3(2.0, 0, 2.0)):
			continue
		# spread out over the whole patch, so where she settles matters
		var gap := _gap_to(w, used)
		if gap >= 30.0:
			return p
		if gap > best_gap:
			best_gap = gap
			best = p
	return best if best_gap >= 4.0 else Vector3.INF


## Fresh salvage for a spot she hasn't worked yet, laid out (in the spot's own
## space) as soon as she comes near it, so the crew can see where it lies
## before they pick where to settle.
func _seed_site(id: int) -> void:
	if Sites.is_dock(id) or Sites.is_area(id) or _site_salvage.has(str(id)) or (id == site and not sailing()):
		return
	var list: Array = []
	var used: Array[Vector3] = []
	var big := _roll_big_kind()
	for n in SITE_PIECES:
		var kind := big if big != "" else Sites.pick_kind(id, _rng, 0.7 if vessel < VESSEL_BARGE else 0.0)
		big = ""
		var spot := _pick_field_spot(used, kind, Transform3D(), false)
		if spot == Vector3.INF:
			continue
		used.append(spot)
		list.append({"kind": kind, "spot": [spot.x, spot.z], "yaw": _rng.randf_range(-PI, PI), "fresh": true})
	_site_salvage[str(id)] = list
	_send_site_tells()


# --- Rusty bars over what's out at a spot, while she's afloat ------------------------

## spot id (as a string) -> [[x, z, yaw, size x, size z], ...] in the spot's own space
var _site_tells_list := {}
var _tells_key := ""


## Host: tells everyone where the rusty bars stick up over the salvage that's
## out at each spot while it isn't in the scene (she's afloat).
func _send_site_tells() -> void:
	if not multiplayer.is_server():
		return
	var out := {}
	for id in _site_salvage:
		var list: Array = []
		for d in _site_salvage[id]:
			var kind := str(d.get("kind", ""))
			if not SalvageScript.KINDS.has(kind) or kind == "whale":
				continue
			var size: Vector3 = SalvageScript.KINDS[kind]["size"]
			if d.has("spot"):
				list.append([float(d["spot"][0]), float(d["spot"][1]), float(d.get("yaw", 0.0)), size.x, size.z])
			elif bool(d.get("buried", true)) and int(d.get("mask", 0)) == 0:
				var pp: Array = d.get("pos", [0, 0, 0])
				var r: Array = d.get("rot", [0, 0, 0, 1])
				var yaw := Basis(Quaternion(float(r[0]), float(r[1]), float(r[2]), float(r[3])).normalized()).get_euler().y
				list.append([float(pp[0]), float(pp[2]), yaw, size.x, size.z])
		out[str(id)] = list
	# the pieces of old Saltmere that haven't been dug up yet
	for k in key_spots:
		var d: Dictionary = key_spots[k]
		if landmarks_landed.has(k) or (int(d["site"]) == site and not sailing()):
			continue
		var live := false
		for sv in salvage:
			if sv.active and sv.kind == k:
				live = true
		if live and not sailing():
			continue
		var size: Vector3 = SalvageScript.KINDS[k]["size"]
		var key := str(d["site"])
		if not out.has(key):
			out[key] = []
		var already := false
		for e in out[key]:
			if absf(float(e[0]) - float(d["x"])) < 0.05 and absf(float(e[1]) - float(d["z"])) < 0.05:
				already = true
		if not already:
			out[key].append([float(d["x"]), float(d["z"]), float(d["yaw"]), size.x, size.z])
	_site_tells.rpc(out)


@rpc("authority", "call_local", "reliable")
func _site_tells(list: Dictionary) -> void:
	_site_tells_list = list
	_tells_key = ""


## At high tide the mud's under a few metres of sea: buoys round the edge of
## the soft mud show the crew where to settle her. Nothing marks where the
## pieces are buried; that's for the crew to find.
func _show_site_tells() -> void:
	var entries: Array = []
	if sailing() or scenery.site != site:
		entries = _site_tells_list.get(str(scenery.site), [])
	else:
		var inv: Transform3D = scenery.world_root.global_transform.affine_inverse()
		for sv in salvage:
			if sv.active and sv.buried and sv.kind != "whale" and sv.exposed_mask == 0:
				var q: Vector3 = inv * sv.global_position
				var yaw: float = (inv.basis * sv.global_transform.basis).get_euler().y
				entries.append([snappedf(q.x, 0.5), snappedf(q.z, 0.5), snappedf(yaw, 0.1), sv.size.x, sv.size.z])
	var want := "%d|%d" % [scenery.site, entries.hash()]
	var root: Node3D = scenery.world_root.get_node_or_null("SiteTells")
	if want != _tells_key or root == null:
		_tells_key = want
		if root != null:
			root.free()
		root = Node3D.new()
		root.name = "SiteTells"
		scenery.world_root.add_child(root)
		if not Sites.is_dock(scenery.site) and not Sites.is_area(scenery.site):
			_edge_buoys(root)
	var depth := water_depth()
	root.visible = depth > 0.6
	root.position.y = depth + 0.03


## Marker buoys moored round the edge of the soft mud, every 12 m or so, so
## the crew can see at high water where she can settle and dig.
func _edge_buoys(root: Node3D) -> void:
	var r := DigField.rect()
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for c in 4:
		var a: Vector2 = corners[c]
		var b: Vector2 = corners[(c + 1) % 4]
		var n := maxi(int(round(a.distance_to(b) / 12.0)), 1)
		for i in n:
			var q := a.lerp(b, float(i) / n)
			root.add_child(_marker_buoy(Vector3(q.x, 0.0, q.y), c * 100 + i))


func _marker_buoy(at: Vector3, k: int) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation = Vector3(0.06 * sin(k * 1.7), k * 0.9, 0.06 * cos(k * 2.3))
	var body := Build.cylinder_mesh(0.42, 0.9, Color(1.0, 0.42, 0.05), 12, 0.2)
	body.position.y = 0.2
	n.add_child(body)
	var band := Build.cylinder_mesh(0.37, 0.16, Color(0.95, 0.95, 0.9), 12, 0.31)
	band.position.y = 0.28
	n.add_child(band)
	var mast := Build.cylinder_mesh(0.035, 1.0, Color(0.2, 0.2, 0.22), 6)
	mast.position.y = 1.1
	n.add_child(mast)
	var top := Build.sphere_mesh(0.14, Color(1.0, 0.85, 0.1), 8)
	top.position.y = 1.62
	n.add_child(top)
	return n


static func _is_key_piece(kind: String) -> bool:
	return SalvageScript.KINDS.has(kind) and SalvageScript.KINDS[kind].has("landmark")


## Every piece of old Saltmere still out at this spot lies where it was put at
## the start of the game, tide after tide, until the crew lift it.
func _bury_key_pieces(used: Array[Vector3]) -> void:
	_plan_key_spots()
	var present := {}
	for s in salvage:
		if s.active:
			present[s.kind] = true
	for k in Sites.landmarks(site):
		if landmarks_landed.has(k) or present.has(k) or not key_spots.has(k):
			continue
		var d: Dictionary = key_spots[k]
		if int(d["site"]) != site:
			continue
		for i in salvage.size():
			var s := salvage[i]
			if s.active and not _delivering.has(i):
				continue
			var xf := _site_to_world() * Transform3D(Basis(Vector3.UP, float(d["yaw"])), Vector3(float(d["x"]), 0.0, float(d["z"])))
			var spot := Vector3(xf.origin.x, 0.0, xf.origin.z)
			if _under_barge(spot, SalvageScript.KINDS[k]["size"]):
				break  # she's sat right on top of it this tide
			_delivering.erase(i)
			s.set_kind(k)
			used.append(spot)
			_bury(s, spot, xf.basis.get_euler().y)
			break


func _under_barge(p: Vector3, size: Vector3) -> bool:
	var r := maxf(size.x, size.z) * 0.5
	return absf(p.x) < BARGE_SIZE.x * 0.5 + r and p.z > -BARGE_SIZE.z * 0.5 - r \
		and p.z < BARGE_SIZE.z * 0.5 + _deck_extra + r


## Picks a resting place for every piece of old Saltmere that hasn't got one:
## anywhere on the spot's soft mud (in the spot's own space). The crew settle
## the barge near one to dig it out and lift it, once the crane's up to it.
func _plan_key_spots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.randi()
	for i in Sites.count():
		var used: Array[Vector3] = []
		for k in Sites.landmarks(i):
			if key_spots.has(k):
				used.append(Vector3(float(key_spots[k]["x"]), 0.0, float(key_spots[k]["z"])))
		for k in Sites.landmarks(i):
			if key_spots.has(k):
				continue
			var size: Vector3 = SalvageScript.KINDS[k]["size"]
			var m := maxf(size.x, size.z) * 0.5 + 2.0
			var field := DigField.rect().grow(-m)
			var best := Vector3(0, 0, -15)
			var best_gap := -1.0
			for attempt in 300:
				var p := Vector3(rng.randf_range(field.position.x, field.end.x), 0.0, rng.randf_range(field.position.y, field.end.y))
				# not right where she sits when she's brought in on autopilot
				if absf(p.x) < 8.0 + m and p.z > -11.0 - m and p.z < 11.0 + m:
					continue
				var gap := _gap_to(p, used)
				if gap > best_gap:
					best_gap = gap
					best = p
				if gap >= 30.0:
					break
			used.append(best)
			key_spots[k] = {"site": i, "x": snappedf(best.x, 0.01), "z": snappedf(best.z, 0.01),
				"yaw": PI / 2 if bool(SalvageScript.KINDS[k].get("long", false)) else snappedf(rng.randf_range(-0.4, 0.4), 0.01),
				"found": false}


## Somewhere off the stern or beside the barge (p in the scene), on the soft
## mud, clear of the hull and the gangplank, with `margin` metres of field all round.
func _burial_ground(p: Vector3, margin: float) -> bool:
	var r := DigField.rect()
	var q := _site_to_world().affine_inverse() * p
	if q.x < r.position.x + margin or q.x > r.end.x - margin or q.z < r.position.y + margin or q.z > r.end.y - margin:
		return false
	if absf(p.x) < 7.5 + margin * 0.5 and p.z > -10.5 - margin * 0.5:
		return false  # the barge itself
	if p.z > 1.0:
		return false  # the boom would swing over the wheelhouse to get there
	if p.x > 4.0 and p.x < 13.5 + margin * 0.5 and absf(p.z) < 3.0 + margin * 0.5:
		return false  # the gangplank
	return true


func _key_mark_list() -> Array:
	var out: Array = []
	for k in key_spots:
		var d: Dictionary = key_spots[k]
		if bool(d.get("found", false)) and not landmarks_landed.has(k):
			out.append([str(k), int(d["site"]), float(d["x"]), float(d["z"])])
	return out


@rpc("authority", "call_local", "reliable")
func _key_marks(list: Array) -> void:
	_key_marks_list = list
	_marks_site = -2


## Marker poles over the pieces of old Saltmere the crew have found here, with
## what each one is and what the crane still needs to lift it.
func _show_key_marks() -> void:
	if scenery == null or scenery.world_root == null:
		return
	_marks_site = scenery.site
	var old: Node = scenery.world_root.get_node_or_null("KeyMarks")
	if old != null:
		old.free()
	var root := Node3D.new()
	root.name = "KeyMarks"
	scenery.world_root.add_child(root)
	for m in _key_marks_list:
		var kind := str(m[0])
		if int(m[1]) != scenery.site or landmarks_landed.has(kind) or not SalvageScript.KINDS.has(kind):
			continue
		var info: Dictionary = SalvageScript.KINDS[kind]
		var size: Vector3 = info["size"]
		var at := Vector3(float(m[2]), 0.0, float(m[3]))
		var side := -1.0 if at.x > 0.0 else 1.0
		var pole_at := at + Vector3(side * (maxf(size.x, size.z) * 0.5 + 1.0), 0.0, 0.0)
		var pole := Build.cylinder_mesh(0.06, 3.4, Color(0.95, 0.95, 0.9), 8)
		pole.position = pole_at + Vector3(0, 1.5, 0)
		root.add_child(pole)
		for b in 3:
			var band := Build.cylinder_mesh(0.07, 0.3, Color(0.95, 0.45, 0.08), 8)
			band.position = pole_at + Vector3(0, 0.6 + b * 0.9, 0)
			root.add_child(band)
		var flag := Build.box_mesh(Vector3(0.03, 0.5, 0.8), Color(0.98, 0.78, 0.15))
		flag.position = pole_at + Vector3(0, 2.9, 0.42)
		root.add_child(flag)
		var label := Label3D.new()
		label.text = "%s\n%s" % [str(info["name"]).capitalize(), _key_reach_note(scenery.world_root.global_transform * at, float(info["mass"]))]
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 44
		label.outline_size = 10
		label.pixel_size = 0.008
		label.modulate = Color(1.0, 0.9, 0.55)
		label.position = pole_at + Vector3(0, 3.7, 0)
		root.add_child(label)


## What it'll take to lift it with her sat where she is (at: in the scene).
func _key_reach_note(at: Vector3, mass: float) -> String:
	var r := Vector2(at.x - CRANE_POS.x, at.z - CRANE_POS.z).length()
	if crane.capacity_kg < mass:
		return "Too heavy for the crane: needs more capacity"
	if r > crane.boom_max - 0.5:
		return "Out of reach: settle her closer next tide"
	if crane.rated_at(r) < mass:
		return "Too heavy this far out: settle her closer, or more counterweight"
	return "In reach of the crane"


## Keeps Sites.progress (what the far spots on the chart ask for) up to date.
func _sync_site_progress() -> void:
	Sites.progress["boat"] = int(upgrades.get("boat", VESSEL_BARGE))
	Sites.progress["tank"] = int(upgrades.get("tank", 0))
	Sites.progress["barge"] = int(upgrades.get("barge", 0))
	Sites.progress["pages"] = ledger.size()


func _spots_open_now() -> Array:
	var out: Array = []
	for i in Sites.count():
		if Sites.unlocked(i, hauls):
			out.append(i)
	return out


## Host: banners any spot that's just opened up on the chart.
func _check_new_spots() -> void:
	_sync_site_progress()
	var now := _spots_open_now()
	if _open_spots.is_empty():
		for i in Sites.count():
			if int(Sites.get_site(i)["unlock"]) == 0 and not Sites.get_site(i).has("needs"):
				_open_spots.append(i)
	for i in now:
		if not _open_spots.has(i):
			_banner.rpc("NEW SPOT ON THE CHART!", "%s. Take the wheel at high tide to sail there." % Sites.site_name(i))
			break
	_open_spots = now


## How far a spot is from the nearest thing already buried.
static func _gap_to(p: Vector3, used: Array[Vector3]) -> float:
	var gap := INF
	for u in used:
		gap = minf(gap, Vector2(p.x - u.x, p.z - u.z).length())
	return gap


## Ordinary salvage goes anywhere round the stern and sides the crane can
## reach as she is now, so a longer boom spreads it further out.
## Vector3.INF if there's no soft mud in reach (she's sat off the dig).
func _pick_burial_spot(used: Array[Vector3], strict := false) -> Vector3:
	var far := maxf(crane.boom_max - 0.5, 11.5)
	var best := Vector3.INF if strict else Vector3(0, 0, -13)
	var best_gap := -1.0
	for attempt in 60:
		var a := _rng.randf_range(-PI, PI)
		var reach := _rng.randf_range(5.5, far)
		var p := Vector3(CRANE_POS.x + sin(a) * reach, 0, CRANE_POS.z + cos(a) * reach)
		if not _burial_ground(p, 2.5):
			continue
		var gap := _gap_to(p, used)
		if gap >= 5.5:
			return p
		if gap > best_gap:
			best_gap = gap
			best = p
	return best


func _server_hook_guiding() -> void:
	if hook_holder == 0 or crane.attached != null:
		return
	var p := player_node(hook_holder)
	if p == null:
		hook_holder = 0
		return
	var to: Vector3 = p.hand_position() - crane.hook.global_position
	if to.length() > 4.0:
		var who := Net.player_name(hook_holder)
		hook_holder = 0
		_toast.rpc("%s lost their grip on the hook." % who)
		return
	var m: float = crane.hook.mass
	crane.hook.apply_central_force(to * m * 30.0 - crane.hook.linear_velocity * m * 8.0)


func _server_check_break_free() -> void:
	var s := crane.attached as SalvageScript
	if s == null or not s.buried:
		return
	var pull := minf(crane.tension_kg, minf(crane.capacity_kg, crane.sling_limit_kg))
	if pull >= s.required_pull_kg() and s.can_break_free():
		s.break_free()
	elif crane.stalled and Time.get_ticks_msec() - _last_stall_bark_ms > 5000:
		_last_stall_bark_ms = Time.get_ticks_msec()
		var why: String = crane.lift_status()["fix"]
		_toast_hands.rpc("The %s won't budge. %s" % [s.item_name, why.replace("\n", " ")] if not why.is_empty() else BARKS_STALL.pick_random())
		bark(crane.operator_id, "stall", 0.6)


## Host only. Something on the crane has been overloaded for too long and
## let go: a sling, or the hoist cable itself.
func _server_check_snap() -> void:
	var what := crane.take_snap()
	var s := crane.attached as SalvageScript
	if what.is_empty() or s == null:
		return
	var hook_at := crane.hook.global_position
	var who := crane.operator_id
	if what == "cable":
		crane.part_cable()
		hook_holder = 0
		# there's only the one cable, so it's a fee even when slings are lost for good
		var billed := break_cost == "repair" or break_cost == "lost"
		# the crane's dead until a spare reel out of the bin goes on, or the
		# dock fits a new one
		_spare_reel_due = billed and spare_cables > 0
		var cable_bill := "Crane's out while a new one's reeved."
		if billed:
			_set_cable_gone.rpc(true)
			if _spare_reel_due:
				cable_bill = "Crane's dead in the water. There's a spare reel in the rigging bin: someone get to it and press E."
			else:
				cable_bill = "No spare reel in the bin, so the crane's dead until the dock fits a new one (%s). Buy spares for next time." % UIKit.cash(_repair_fee("crane", CABLE_REPAIR_FRAC, CABLE_REPAIR_MIN))
		_crane_snap.rpc("cable", hook_at, false)
		_toast.rpc("The crane cable's parted! The %s %s. %s" % [s.item_name,
			"is still stuck fast" if s.buried else "dropped like a stone", cable_bill])
		bark(who, "snap_cable", 1.0, true)
		save_now(false)
		return
	var pt := _most_loaded_sling(s)
	var eye := s.point_global(pt)
	var legs := s.rigged.size()
	var left := legs - 1
	# if what's left can't hold it either, the lot goes
	var dropped := left <= 0 or (not s.buried and s.dry_mass + s.slop_kg > s.sling_break_kg(left))
	if dropped:
		crane.detach()
	else:
		s.rigged.erase(pt)
		s.refresh_visuals()
	crane.sling_parted()
	var fee := 0
	# the last hook can't be lost, so that one's a fee whatever
	var lost := break_cost == "lost" and crane.max_slings > 1
	var billed := not lost and (break_cost == "repair" or break_cost == "lost")
	if lost:
		broken_slings += 1
		_rig_state.rpc(broken_slings, spare_slings, spare_cables)
	elif billed:
		fee = _charge(_repair_fee("rig", SLING_REPAIR_FRAC, SLING_REPAIR_MIN))
	_crane_snap.rpc("sling", eye, legs >= 2 and not dropped)
	var after := "is holding on %d" % left
	if dropped and s.buried:
		after = "is still stuck fast"
	elif dropped:
		after = "came down with it"
	var bill := _break_bill(fee, billed, "A new sling", "Rig it again.")
	if lost:
		bill = "That sling's gone for good, %d left. %s" % [crane.max_slings,
			"Grab a spare from the rigging bin." if spare_slings > 0 else "Replace it at the dock."]
	_toast.rpc("A sling snapped! The %s %s. %s" % [s.item_name, after, bill])
	bark(who, "snap_sling", 1.0, true)
	save_now(false)


## The sling carrying the most: the one nearest over the load's weight.
func _most_loaded_sling(s: SalvageScript) -> int:
	var com := s.center_of_mass_global()
	var best := int(s.rigged[0])
	var best_d := INF
	for i in s.rigged:
		var off := s.point_global(int(i)) - com
		off.y = 0.0
		var d := off.length() + _rng.randf_range(0.0, 0.25)
		if d < best_d:
			best_d = d
			best = int(i)
	return best


## A share of what the crew paid for the gear that broke, to put it right.
func _repair_fee(track_id: String, frac: float, least: int) -> int:
	var level := int(upgrades.get(track_id, 0))
	if level <= 0:
		return least
	var tiers: Array = Upgrades.track(track_id)["tiers"]
	var paid := float(tiers[mini(level, tiers.size()) - 1][0])
	return maxi(least, int(roundf(paid * frac / 10.0)) * 10)


## Takes a fee out of the crew's money, as far as it goes. Returns what was paid.
func _charge(fee: int) -> int:
	var paid := clampi(fee, 0, maxi(money, 0))
	money -= paid
	return paid


func _break_bill(paid: int, billed: bool, what: String, otherwise: String) -> String:
	if paid > 0:
		return "%s: -%s." % [what, UIKit.cash(paid)]
	if billed:
		return "%s on tick: the crew's skint." % what
	return otherwise


## What it costs at the dock to replace the slings that have snapped.
func sling_replace_cost() -> int:
	return broken_slings * _repair_fee("rig", SLING_REPLACE_FRAC, SLING_REPLACE_MIN)


## How many spaces the rigging bin has, and how many are taken.
func bin_capacity() -> int:
	return int(Upgrades.value("bin", int(upgrades.get("bin", 0))))


func bin_load() -> int:
	return spare_slings * spare_sling_size() + spare_cables * spare_cable_size()


## Bigger gear takes more room in the bin: a spare matches what the crew rig
## with now, so a chain sling is one space and a spreader set three.
func spare_sling_size() -> int:
	return clampi(int(upgrades.get("rig", 0)), 1, 3)


## The same for hoist cable: the base cable's one space, twin-ram cable four.
func spare_cable_size() -> int:
	return 1 + int(upgrades.get("crane", 0))


func bin_summary() -> String:
	return "%d spare sling%s, %d cable reel%s (%d of %d spaces)" % [spare_slings, "" if spare_slings == 1 else "s",
		spare_cables, "" if spare_cables == 1 else "s", bin_load(), bin_capacity()]


func near_bin(pos: Vector3) -> bool:
	var flat := pos - BIN_POS
	flat.y = 0
	return flat.length() < BIN_REACH and pos.y > DECK_Y - 0.3 and pos.y < DECK_Y + 2.0


## What a spare for the bin costs at the dock ("spare_sling" or "spare_cable").
func spare_cost(kind: String) -> int:
	var cost := _repair_fee("rig", SLING_REPLACE_FRAC, SLING_REPLACE_MIN) if kind == "spare_sling" \
		else _repair_fee("crane", SPARE_CABLE_FRAC, SPARE_CABLE_MIN)
	if town_done("chandlery"):
		cost = int(roundf(cost * Town.SHOP_DISCOUNT / 10.0)) * 10
	return cost


## Why the shop won't sell a spare just now, money aside ("" if it will).
func spare_block_reason(kind: String) -> String:
	if kind == "spare_sling" and int(Upgrades.value("rig", int(upgrades.get("rig", 0)))) <= 1:
		return "Only the one hook aboard. Buy a sling set first"
	var room := bin_capacity() - bin_load()
	var need := spare_sling_size() if kind == "spare_sling" else spare_cable_size()
	if room <= 0:
		return "The rigging bin's full (%d of %d)" % [bin_load(), bin_capacity()]
	if room < need:
		return "Needs %d spaces in the bin, there's %d" % [need, room]
	return ""


## Host only: a sailor's gone to the rigging bin. A spare reel goes on if
## the cable's out, else a spare sling takes the place of a snapped one.
## False if there was nothing in it worth fitting.
func use_bin(id: int) -> bool:
	var who := Net.player_name(id)
	if crane.cable_out > 0.0 and _spare_reel_due:
		_fit_spare_cable(who)
		bark(id, "spare_fitted", 1.0, true)
		return true
	if broken_slings > 0 and spare_slings > 0:
		broken_slings -= 1
		spare_slings -= 1
		_rig_state.rpc(broken_slings, spare_slings, spare_cables)
		var left := "%d left in the bin" % spare_slings if spare_slings > 0 else "that was the last one"
		_toast.rpc("%s fitted a spare sling from the bin. %d sling%s to work with, %s." % [who, crane.max_slings, "" if crane.max_slings == 1 else "s", left])
		_fx.rpc("bin", BIN_POS + Vector3(0, 0.6, 0))
		bark(id, "spare_fitted", 1.0, true)
		save_now(false)
		return true
	return false


## Host only: tells a sailor poking about in the bin what's in there.
func _bin_report(id: int) -> void:
	if crane.cable_gone:
		_private_toast.rpc_id(id, "No spare cable reel in the bin. The crane's out until the dock fits a new one.")
	elif crane.cable_out > 0.0:
		_private_toast.rpc_id(id, "No spare cable reel in the bin. They're reeving a new one the slow way.")
	elif broken_slings > 0:
		_private_toast.rpc_id(id, "%d sling%s snapped and no spares in the bin. Harbour Supply Co. sells them." % [broken_slings, "" if broken_slings == 1 else "s"])
	else:
		_private_toast.rpc_id(id, "The rigging bin: %s. Nothing needs replacing." % bin_summary())


## Host only: the spare reel out of the bin goes on the crane. With a sailor
## at the bin it's on right away; otherwise once the crew gets round to it.
func _fit_spare_cable(who: String) -> void:
	_spare_reel_due = false
	spare_cables = maxi(spare_cables - 1, 0)
	_rig_state.rpc(broken_slings, spare_slings, spare_cables)
	if true:
		crane.cable_fitted()
		_cable_back.rpc()
		_toast.rpc("%s reeved the spare cable from the bin. Crane's back in business (%d reel%s left)." % [who, spare_cables, "" if spare_cables == 1 else "s"])
	_fx.rpc("bin", BIN_POS + Vector3(0, 0.6, 0))
	save_now(false)


func _sling_limit() -> float:
	var s := crane.attached as SalvageScript
	if s == null:
		return INF
	if not s.ends_rigged():
		# a long load hooked at one end just tips up: nothing comes off the ground
		return 0.0
	return s.sling_limit_kg(s.rigged.size())


## Host only. A long load hung off one end tips up and slides out of the
## sling after a moment. Hook both ends to keep it.
func _server_check_slip(delta: float) -> void:
	var s := crane.attached as SalvageScript
	if not rig_slip or s == null or s.buried or s.ends_rigged():
		_slip_t = 0.0
		return
	_slip_t += delta
	if _slip_t == delta:
		_toast.rpc("She's tipping up on end! Hook the other end, quick!")
		bark(crane.operator_id, "tipping")
	if _slip_t < SLIP_SECONDS:
		return
	_slip_t = 0.0
	var at := s.attach_point_global()
	crane.detach()
	s.apply_central_impulse(Vector3.DOWN * s.mass * 0.5)
	_fx.rpc("clunk", at)
	_toast.rpc("The %s tipped and slid right out of the sling! Long loads need hooking at both ends." % s.item_name)
	bark(0, "slid", 1.0, true)


func _server_check_delivery() -> void:
	for i in salvage.size():
		var s := salvage[i]
		if not s.active or _delivering.has(i):
			continue
		if s.global_position.y < -15.0:
			_bury(s, _pick_burial_spot([]), 0.0)
			continue
		if s.buried or crane.attached == s:
			continue
		if not on_deck(s.global_position):
			# lifted back off the deck and lowered over the side: it's not cargo any more
			_cargo.erase(i)
			continue
		if _cargo.has(i) or s.linear_velocity.length() > 0.3 or not _in_drop_zone(s.global_position):
			continue
		var bonus := 0
		if s.kind == "safe":
			bonus = _rng.randi_range(600, 4800)
		elif s.kind == "vault" and not landmarks_landed.has("vault"):
			bonus = VAULT_WAGES
		bonus = int(roundf(bonus * SALVAGE_PAY))
		var worth := int(roundf(s.value * SALVAGE_PAY * Sites.pay_mult(site) * (Town.SQUARE_PAY if town_done("square") else 1.0) * (STORM_SEASON_PAY if storm_season else 1.0)))
		var level_pay := 0
		if s.uprightness() > 0.94:
			level_pay = int(roundf(worth * LEVEL_BONUS))
		# it rides home on deck and is sold at the harbour
		_cargo[i] = worth + bonus + level_pay
		s.freeze = true
		s.linear_velocity = Vector3.ZERO
		s.angular_velocity = Vector3.ZERO
		bark(crane.operator_id, "landed", 0.8)
		hauls += 1
		var msg := "Hauled the %s aboard! Worth %s at the harbour." % [s.item_name, UIKit.cash(worth)]
		if s.kind == "whale":
			var crew_name := Net.player_name(crane.operator_id) if crane.operator_id != 0 else "Somebody"
			get_tree().create_timer(1.2).timeout.connect(func() -> void:
				_banner.rpc("WELL. THAT'S ONE WAY TO DO IT.", "The fish market's going to have a field day. +%s" % UIKit.cash(worth)))
			msg = "%s landed a WHOLE WHALE on the barge. Nobody tell the harbourmaster. Worth %s at the harbour." % [crew_name, UIKit.cash(worth)]
		if level_pay > 0:
			msg += " Set down level: +%s tidy work bonus." % UIKit.cash(level_pay)
		if bonus > 0:
			msg += " ...and %s rattling about inside it!" % UIKit.cash(bonus)
		_toast.rpc(msg)
		if not has_shotgun and METAL_KINDS.has(s.kind):
			_metal_hauls += 1
			if _metal_hauls >= 2 or _rng.randf() < 0.45:
				has_shotgun = true
				shells = maxi(shells, SHELLS_START)
				var from := s.item_name
				get_tree().create_timer(2.8).timeout.connect(func() -> void:
					_banner.rpc("AN OLD RUSTY SHOTGUN!", "It was in the %s. It's on the gun rack by the wheelhouse." % from)
					_toast.rpc("Found a rusty old shotgun in the %s! Grab it off the rack and sort those bloody gulls out." % from)
					_fx.rpc("clunk", RACK_POS))
		_fx.rpc("confetti", s.global_position + Vector3(0, 1.0, 0))
		get_tree().create_timer(4.0).timeout.connect(_check_new_spots)
		if SalvageScript.KINDS[s.kind].has("landmark") and not landmarks_landed.has(s.kind):
			var done_before := town_done_ids()
			landmarks_landed.append(s.kind)
			_town_state.rpc(town_funds, landmarks_landed, saltmere_rung, storm_season)
			_key_marks.rpc(_key_mark_list())
			get_tree().create_timer(6.0).timeout.connect(_check_projects.bind(done_before))
			var what := s.item_name
			get_tree().create_timer(1.4).timeout.connect(func() -> void:
				_banner.rpc("A PIECE OF SALTMERE!", "The %s is coming home. Take it to the Town Projects board at the dock." % what))
		var page := Story.haul_page(site, s.kind, ledger)
		if page > 0:
			var at := s.global_position + Vector3(0, 1.0, 0)
			get_tree().create_timer(3.2).timeout.connect(_award_page.bind(page, at))
		save_now(false)


## Host: tied up at the harbour, the yard buys everything on deck.
func _sell_cargo() -> void:
	var total := 0
	var names: Array = []
	for i in _cargo.keys():
		var s := salvage[i]
		if not s.active or not on_deck(s.global_position) or crane.attached == s:
			_cargo.erase(i)
			continue
		total += int(_cargo[i])
		names.append(s.item_name)
		_fx.rpc("confetti", s.global_position + Vector3(0, 1.0, 0))
		_cash_pop.rpc(s.global_position + Vector3(0, 2.0, 0), int(_cargo[i]))
		_cargo.erase(i)
		_delivering[i] = true
		get_tree().create_timer(1.5 + names.size() * 0.4).timeout.connect(_stow_delivered.bind(i))
	if total <= 0:
		return
	money += total
	var what := str(names[0]) if names.size() == 1 else "%d pieces of salvage" % names.size()
	_banner.rpc("SOLD AT THE HARBOUR!", "The yard took %s for %s" % [what, UIKit.cash(total)])
	_toast.rpc("Sold: %s. +%s" % [", ".join(PackedStringArray(names)), UIKit.cash(total)])
	save_now(false)


## What's riding on deck waiting to be sold.
func cargo_value() -> int:
	var total := 0
	for v in _cargo.values():
		total += int(v)
	return total


func _stow_delivered(i: int) -> void:
	var s := salvage[i]
	_fx.rpc("stow", s.global_position)
	if crane.attached == s:
		crane.detach()
	s.freeze = true
	s.set_active(false)
	s.global_position = Vector3(0, -30, 0)
	_delivering.erase(i)


func _server_check_stash() -> void:
	for id in _bags.keys():
		var bag: Array = _bags[id]
		if int(bag[0]) == 0:
			continue
		var p := player_node(id)
		if p == null or not near_stash(p.global_position):
			continue
		money += int(bag[1])
		_tide_finds += int(bag[0])
		finds_stashed += int(bag[0])
		_toast.rpc("%s stashed %d finds in the crate (+%s)" % [Net.player_name(id), bag[0], UIKit.cash(bag[1])])
		_stashed.rpc(p.global_position + Vector3(0, 1.2, 0), int(bag[0]), finds_stashed, int(bag[1]))
		_bags[id] = [0, 0]
		_bag_update.rpc_id(id, 0, 0)


func _on_salvage_broke_free(i: int) -> void:
	var s := salvage[i]
	if dig_field() != null and s.kind != "whale":
		# where it lay is a hole now
		dig_field().vacate(s)
		_field_dirty = true
	crane.ease_strain()
	_toast.rpc(BARKS_FREE.pick_random())
	bark(0, "free", 0.8)
	_fx.rpc("splash", s.global_position + Vector3(0, -0.3, 0))
	if s.max_slop > 0.0:
		get_tree().create_timer(1.6).timeout.connect(func() -> void:
			_toast.rpc("The %s is full of mud! Hold her up a minute and let it pour out." % s.item_name))
	if s.rigged.size() == 1 and s.balance() < 0.5 and not s.is_long():
		get_tree().create_timer(3.2).timeout.connect(func() -> void:
			if crane.attached == s and s.rigged.size() == 1:
				_toast.rpc("She's hanging off one end! Rig another point to level her out."))


func _apply_upgrades() -> void:
	_apply_vessel()
	_marks_site = -2  # the marker poles say what the crane still needs
	crane.capacity_kg = Upgrades.value("crane", int(upgrades.get("crane", 0))) * 1000.0
	crane.set_counterweight(int(upgrades.get("counterweight", 0)))
	crane.winch_speed = Upgrades.value("winch", int(upgrades.get("winch", 0)))
	crane.max_slings = maxi(int(Upgrades.value("rig", int(upgrades.get("rig", 0)))) - broken_slings, 1)
	crane.level_assist = int(upgrades.get("rig", 0)) >= 3
	# the top capacity upgrade is a proper tower crane, with a lift to the cab
	crane.set_tower(int(upgrades.get("crane", 0)) >= Upgrades.max_level("crane"))
	if int(upgrades.get("boat", VESSEL_BARGE)) == VESSEL_FISHING:
		# the cherry picker: one sling, light loads, a slow little winch
		crane.capacity_kg = PICKER_KG
		crane.max_slings = 1
		crane.winch_speed = 1.1
		crane.set_tower(false)
	drones.set_level(int(upgrades.get("drone", 0)))
	if rig_bin != null:
		rig_bin.set_contents(spare_slings, spare_cables, bin_load(), bin_capacity())
	var barge_lvl := clampi(int(upgrades.get("barge", 0)), 0, BOOM_BY_BARGE.size() - 1)
	crane.boom_max = BOOM_BY_BARGE[barge_lvl]
	var extra := float(Upgrades.value("barge", barge_lvl)) - BARGE_SIZE.z
	if not is_equal_approx(extra, _deck_extra):
		_deck_extra = extra
		scenery.set_extension(extra)
	excavator.set_deck(BARGE_SIZE.x * 0.5, -BARGE_SIZE.z * 0.5, BARGE_SIZE.z * 0.5 + _deck_extra)
	excavator.set_owned(int(upgrades.get("excavator", 0)) >= 1)
	if _shop != null and is_instance_valid(_shop):
		_shop.refresh(money, upgrades)


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


# --- Requests from players (run on the host) ----------------------------------------

@rpc("any_peer", "call_local", "unreliable_ordered")
func crane_input(v: Vector3) -> void:
	if not multiplayer.is_server():
		return
	if _sender() == crane.operator_id:
		crane.set_operator_input(v)


## Called by the local player when they press E. Some things (the shop) are
## purely local; the rest goes to the host.
func local_interact() -> void:
	var me := local_player()
	if me == null:
		return
	if helm_id != me.peer_id and crane.operator_id != me.peer_id and near_chest(me.global_position):
		open_crew_lobby(true)
		return
	if helm_id == me.peer_id:
		rpc_id(1, "request_interact")
		return
	if crane.operator_id != me.peer_id and at_store():
		var stand := targeted_stand(me)
		if stand != "":
			rpc_id(1, "request_buy", stand)
			return
	if crane.operator_id != me.peer_id and _try_pick_up(me):
		return
	rpc_id(1, "request_interact")


## Host: the tower crane's lift sets off. Every peer runs the car the same way.
@rpc("authority", "call_local", "reliable")
func _lift_go(target: float) -> void:
	crane.lift_target = clampf(target, 0.0, 1.0)
	Sfx.play("chain", crane.global_position + Vector3(crane.LIFT_X, 1.0, 0), -10.0, 0.1)


@rpc("any_peer", "call_local", "reliable")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var p := player_node(id)
	if p == null:
		return
	var who := Net.player_name(id)

	if crane.operator_id == id:
		crane.operator_id = 0
		_toast.rpc("%s climbed out of the cab." % who)
		return

	if helm_id == id:
		helm_id = 0
		rudder = 0.0
		_toast.rpc("%s let go of the wheel." % who)
		return

	if excavator.operator_id == id:
		excavator.operator_id = 0
		excavator.set_operator_input(Vector2.ZERO)
		_toast.rpc("%s climbed out of the excavator." % who)
		return

	if excavator.near(p.global_position) and crane.operator_id != id:
		if excavator.operator_id != 0:
			_private_toast.rpc_id(id, "%s's driving the excavator." % Net.player_name(excavator.operator_id))
			return
		excavator.operator_id = id
		if hook_holder == id:
			hook_holder = 0
		_toast.rpc("%s climbed into the mini excavator. Stand well back!" % who)
		return

	if at_wheel(p) and crane.operator_id != id and not Net.crew_ready:
		_private_toast.rpc_id(id, "Not yet! The crew's still picking sailors. Press [C] for the crew lobby.")
		return

	if at_wheel(p) and crane.operator_id != id:
		if helm_id != 0:
			_private_toast.rpc_id(id, "%s has the wheel." % Net.player_name(helm_id))
			return
		helm_id = id
		if hook_holder == id:
			hook_holder = 0
		_toast.rpc("%s took the wheel. Hold on to something." % who)
		return

	var big := vessel == VESSEL_BARGE
	if vessel == VESSEL_FISHING and crane.operator_id == 0 and p.global_position.distance_to(crane.picker_stand) < 1.4:
		crane.operator_id = id
		if hook_holder == id:
			hook_holder = 0
		_toast.rpc("%s is on the picker winch." % who)
		return
	if big and crane.near_lift(p.global_position) and crane.operator_id != id:
		_lift_go.rpc(crane.call_lift(p.global_position))
		return

	if big and crane.operator_id == 0 and p.global_position.distance_to(crane.cab_seat_global()) < CAB_REACH:
		crane.operator_id = id
		if hook_holder == id:
			hook_holder = 0
		_toast.rpc("%s is on the crane. God help us." % who)
		return

	if big and (near_lever(p.hand_position()) or near_lever(p.global_position + Vector3(0, 0.9, 0))):
		if sailing():
			_private_toast.rpc_id(id, "Not while we're under way!")
			return
		ramp_down = not ramp_down
		_toast.rpc("%s %s the ramp." % [who, "lowered" if ramp_down else "raised"])
		_fx.rpc("ramp", LEVER_POS + Vector3(0, 1.0, 0))
		return

	if big and (p.hand_position().distance_to(MEDKIT_POS) < MEDKIT_REACH or p.global_position.distance_to(MEDKIT_POS) < MEDKIT_REACH):
		_use_medkit(id)
		return

	if big and near_bin(p.global_position) and use_bin(id):
		return

	if big and (p.hand_position().distance_to(RACK_POS) < RACK_REACH or p.global_position.distance_to(RACK_POS) < RACK_REACH):
		if not has_shotgun:
			_private_toast.rpc_id(id, "An empty gun rack. Somebody must've lost a gun in the metal junk out there...")
		elif gun_holder == id:
			gun_holder = 0
			_toast.rpc("%s put the shotgun back on the rack." % who)
			_fx.rpc("clunk", RACK_POS)
		elif gun_holder == 0:
			gun_holder = id
			_toast.rpc("%s grabbed the shotgun. Gulls, you've been warned." % who)
			_fx.rpc("clunk", RACK_POS)
		else:
			_private_toast.rpc_id(id, "%s has the shotgun." % Net.player_name(gun_holder))
		return

	if near_bell_rope(p.global_position):
		_ring_bell(id)
		return

	if big and near_radio(p.hand_position()):
		radio_on = not radio_on
		if radio_on:
			radio_track = (radio_track + 1) % Sfx.radio_tracks().size()
		_radio_state.rpc(radio_on, radio_track)
		return

	if near_bell(p.hand_position()):
		if not Net.crew_ready:
			_private_toast.rpc_id(id, "Not yet! The crew's still picking sailors. Press [C] for the crew lobby.")
		elif sailing():
			var why := _settle_block_reason()
			if not why.is_empty():
				_private_toast.rpc_id(id, why)
			else:
				_settle_here()
				start_draining()
				_toast.rpc("%s rang the tide bell! The sea's going out and she'll settle right here." % who)
				_fx.rpc("bell", BELL_POS + Vector3(0.22, 0.1, 0))
		elif docked():
			_private_toast.rpc_id(id, "We're tied up at the dock. Nothing to dig here, sail out to a salvage spot first.")
		elif at_area():
			_private_toast.rpc_id(id, "No mud to dig out here, and the tide doesn't run this far out. %s" % _area_hint(site))
		elif tide_state == "high":
			start_draining()
			_toast.rpc("%s rang the tide bell! DING DING DING" % who)
			_fx.rpc("bell", BELL_POS + Vector3(0.22, 0.1, 0))
		elif tide_state == "low":
			# twice in a few seconds calls the sea back in early
			var now := Time.get_ticks_msec()
			if now - _early_bell_ms < 5000:
				_early_bell_ms = 0
				tide_time_left = 0.01
				_toast.rpc("%s rang the bell again: calling the tide in early!" % who)
				_fx.rpc("bell", BELL_POS + Vector3(0.22, 0.1, 0))
			else:
				_early_bell_ms = now
				_private_toast.rpc_id(id, "Done out here? Ring it again to bring the tide in early.")
		return

	if whale.active and not whale.leaving and whale._skin_distance(p.global_position) < 2.5:
		whale.splash()
		_whale_event.rpc("splash", 0)
		return

	if not big and vessel != VESSEL_FISHING:
		return
	var hand: Vector3 = p.hand_position()
	if _try_rig(id, hand):
		return
	if hand.distance_to(crane.hook.global_position) > HOOK_REACH:
		if near_bin(p.global_position):
			_bin_report(id)
		return
	if crane.cable_out > 0.0:
		_private_toast.rpc_id(id, "That hook's not on anything. Give them a moment to reeve the new cable.")
		return
	if crane.attached != null:
		crane.detach()
		_toast.rpc("%s unclipped the hook." % who)
		_fx.rpc("clunk", crane.hook.global_position)
		return
	for s in salvage:
		if not s.active:
			continue
		var pt := s.nearest_exposed_point(crane.hook.global_position, CLIP_REACH)
		if pt >= 0:
			hook_holder = 0
			s.rigged = [pt]
			crane.attach(s)
			s.refresh_visuals()
			_toast.rpc("%s: %s" % [who, BARKS_HOOKED.pick_random()])
			bark(id, "hooked", 0.6)
			_fx.rpc("clunk", crane.hook.global_position)
			if crane.max_slings > 1 and s.exposed_count() > 1:
				_private_toast.rpc_id(id, "Walk to another hook point and press E to rig a sling to it (%d slings max)." % crane.max_slings)
			return
	hook_holder = 0 if hook_holder == id else id


## Host only. A sailor's hand at a rigging point on the load that's on the
## hook: put a sling on it, or take one off. Returns true if it handled the press.
func _try_rig(id: int, hand: Vector3) -> bool:
	var s := crane.attached as SalvageScript
	if s == null:
		return false
	var who := Net.player_name(id)
	var free_pt := s.nearest_exposed_point(hand, RIG_REACH, false)
	var rigged_pt := s.nearest_exposed_point(hand, RIG_REACH, true)
	if free_pt >= 0 and (rigged_pt < 0 or hand.distance_to(s.point_global(free_pt)) <= hand.distance_to(s.point_global(rigged_pt))):
		if s.rigged.size() >= crane.max_slings:
			if crane.max_slings <= 1:
				_private_toast.rpc_id(id, "Only got the one hook. A sling set from the shop would let you rig more points.")
			else:
				_private_toast.rpc_id(id, "All %d slings are in use. Better rigging from the shop gets you more." % crane.max_slings)
			return true
		if s.point_global(free_pt).distance_to(crane.hook.global_position) > SLING_REACH:
			_private_toast.rpc_id(id, "The slings won't stretch that far from the hook.")
			return true
		s.rigged.append(free_pt)
		s.refresh_visuals()
		_toast.rpc("%s rigged a sling on the %s (%d of %d). %s" % [who, s.item_name, s.rigged.size(), s.points.size(),
			"Nice and balanced!" if s.balance() > 0.8 else "Still a bit lopsided."])
		_fx.rpc("rig", s.point_global(free_pt))
		return true
	if rigged_pt >= 0 and s.rigged.size() > 1:
		s.rigged.erase(rigged_pt)
		s.refresh_visuals()
		_toast.rpc("%s took a sling off the %s." % [who, s.item_name])
		_fx.rpc("clunk", s.point_global(rigged_pt))
		return true
	return false


@rpc("any_peer", "call_local", "reliable")
func request_let_go() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if id == crane.operator_id and crane.attached != null:
		crane.detach()
		_toast.rpc("%s let go of the load. Stand clear!" % Net.player_name(id))
		_fx.rpc("clunk", crane.hook.global_position)


## A shovelful at `at` (where the blade hit the mud, from the digger's view).
@rpc("any_peer", "call_local", "reliable")
func request_dig(at: Vector3) -> void:
	if not multiplayer.is_server() or not dig_allowed():
		return
	var id := _sender()
	var now := Time.get_ticks_msec()
	if now - int(_last_dig_ms.get(id, 0)) < DIG_COOLDOWN_MS:
		return
	_last_dig_ms[id] = now
	var p := player_node(id)
	var f := dig_field()
	if p == null or f == null or on_deck(p.global_position):
		return
	var flat := at - p.global_position
	flat.y = 0.0
	if flat.length() > DIG_REACH or not f.contains(at):
		return
	var who := Net.player_name(id)
	var bite := shovel_bite()
	var res := f.dig(at, bite.x, bite.y)
	var taken: float = res[0]
	if taken < 0.003:
		# the blade's hit something solid under the mud (or bedrock)
		_fx.rpc("clank", at)
		p.spade_bounced.rpc_id(id)
		return
	_send_field_patch(res[1])
	_send_field_patch(f.dump(_spoil_spot(p, at), taken * 0.85))
	_measure_salvage_near(at, who)
	_dig_for_pages(at)
	# loose mud: once in a while there's something in it, left lying there to pick up
	if _rng.randf() < 0.02 + Upgrades.value("luck", int(upgrades.get("luck", 0))) / 600.0:
		_turn_up_find(at)


func _turn_up_find(at: Vector3) -> void:
	_find_turned_up.rpc(FindsScript.pick_kind(_rng, mini(DIG_FIND_MOST, FindsScript.CURIO_VALUE - 1)), at + Vector3(_rng.randf_range(-0.15, 0.15), 0.0, _rng.randf_range(-0.15, 0.15)))


@rpc("authority", "call_local", "reliable")
func _find_turned_up(kind_index: int, at: Vector3) -> void:
	_finds_extra.append([kind_index, at])
	finds.add_dug_up(kind_index, at)
	finds.settle(dig_field())
	Fx.sparkle(self, at + Vector3(0, 0.25, 0))
	Sfx.play("pop", at, -4.0, 0.15, "SFX", 1.25)


## Upgrade levels of the gear that shows on a sailor: shovel, bag, rake.
func tool_tiers() -> Vector3i:
	return Vector3i(int(upgrades.get("shovel", 0)), int(upgrades.get("bag", 0)), int(upgrades.get("magnet", 0)))


## How wide and deep one shovelful is with the crew's spades: [radius, depth].
func shovel_bite() -> Vector2:
	var k := Upgrades.value("shovel", int(upgrades.get("shovel", 0))) / 3.5
	return Vector2(0.6 * pow(k, 0.35), 0.34 * pow(k, 0.3))


## Where a shovelful gets slung: behind the digger and a bit to the left,
## and never back onto something that's being dug out.
func _spoil_spot(p: Node3D, at: Vector3) -> Vector3:
	var back := p.global_position - at
	back.y = 0.0
	back = back.normalized() if back.length() > 0.1 else p.global_transform.basis.z
	var left := Vector3(-back.z, 0.0, back.x)
	var spot := p.global_position + back * randf_range(1.1, 1.6) + left * randf_range(0.3, 1.1)
	for s in salvage:
		if not s.active or not s.buried:
			continue
		var reach := Vector2(s.size.x, s.size.z).length() * 0.5 + 2.2
		var away := Vector3(spot.x - s.global_position.x, 0.0, spot.z - s.global_position.z)
		if away.length() < reach:
			spot = s.global_position + away.normalized() * reach
			spot.y = 0.0
	# not on anyone's head
	for id in Net.roster.keys():
		var other := player_node(id)
		if other != null and Vector2(other.global_position.x - spot.x, other.global_position.z - spot.z).length() < 0.9:
			spot += left * 1.2
			break
	return spot


## Host: re-reads how dug out anything near a dig is and calls out new hook points.
func _measure_salvage_near(at: Vector3, who: String, machine := false) -> void:
	var f := dig_field()
	for s in salvage:
		if not s.active or not s.buried:
			continue
		var reach := Vector2(s.size.x, s.size.z).length() * 0.5 + 3.0
		if Vector2(s.global_position.x - at.x, s.global_position.z - at.z).length() > reach:
			continue
		var was := s.exposed_count()
		if not s.measure(f):
			continue
		var now_exposed := s.exposed_count()
		if now_exposed <= was:
			continue
		if was == 0 and key_spots.has(s.kind) and not bool(key_spots[s.kind].get("found", false)):
			key_spots[s.kind]["found"] = true
			_key_marks.rpc(_key_mark_list())
			_banner.rpc("A PIECE OF OLD SALTMERE!", "The %s. It isn't going anywhere: there's a marker on it now." % s.item_name)
			_toast.rpc("%s: %s" % [s.item_name.capitalize(), _key_reach_note(s.global_position, float(SalvageScript.KINDS[s.kind]["mass"]))])
		if machine:
			_toast.rpc("The excavator's uncovered a hook point on the %s (%d of %d)!" % [s.item_name, now_exposed, s.points.size()])
		elif was == 0:
			_toast.rpc("%s found a hook point on the %s! Get the crane over!" % [who, s.item_name])
		else:
			_toast.rpc("%s dug out another hook point on the %s (%d of %d)." % [who, s.item_name, now_exposed, s.points.size()])


# --- The diggable mud -------------------------------------------------------------------

var _field_marks := PackedStringArray()
var _field_gen := -1
var _field_dirty := false


func dig_field() -> DigField:
	return scenery.dig_field if scenery != null else null


## What slack crane rope and rigging come down on under a point: the deck if
## it's over the barge and not already below it, otherwise the mud.
func rope_floor(p: Vector3) -> float:
	if p.y > DECK_Y - 0.6 and absf(p.x) < BARGE_SIZE.x * 0.5 and p.z > -BARGE_SIZE.z * 0.5 \
			and p.z < BARGE_SIZE.z * 0.5 + _deck_extra:
		return DECK_Y
	var f := dig_field()
	return f.height_at(p) if f != null else -tide_lift()


## The barge's hull for the crane rope to bend round: half beam, stern z,
## bow z, deck height. Zero on the small boats.
func rope_hull() -> Vector4:
	if vessel != VESSEL_BARGE:
		return Vector4.ZERO
	return Vector4(BARGE_SIZE.x * 0.5, -BARGE_SIZE.z * 0.5 - 0.25, BARGE_SIZE.z * 0.5 + 0.3 + _deck_extra, DECK_Y)


## Host, every tick: shapes the mud round anything newly buried and keeps the
## clients' copy of the field in step.
func _server_field() -> void:
	var f := dig_field()
	if f == null:
		return
	var regen := f.generation != _field_gen
	_field_gen = f.generation
	if _field_marks.size() != salvage.size():
		_field_marks.resize(salvage.size())
		regen = true
	var fresh: Array[SalvageScript] = []
	var changed := regen
	for i in salvage.size():
		var s := salvage[i]
		var mark := ""
		# only a piece that's really down in the mud shapes it; one hanging in
		# the air for a moment (being placed, or settling) mustn't
		# measured in the spot's own space: afloat, the whole seabed rocks
		# about the barge with the swell, and a mark taken in the scene would
		# change every tick and rebuild and resend the whole field each time
		if _in_mud(s):
			var at := _spot_pos(s)
			mark = "%s|%.1f|%.1f|%.1f" % [s.kind, at.x, at.y, at.z]
		# the mud's only reshaped round a piece when it's newly buried (or the
		# field's been wiped); it shifting a hair in the physics never heaps
		# the dug mud back over it
		if mark != "" and (s.needs_carve or regen):
			s.needs_carve = false
			fresh.append(s)
		if mark == _field_marks[i] and fresh.find(s) < 0:
			continue
		_field_marks[i] = mark
		changed = true
	if changed:
		f.set_floors(_buried_salvage())
		for s in fresh:
			f.bury(s)
			# something just buried gets measured; a half-dug one keeps its
			# progress until somebody digs next to it
			if s.dig <= 0.0:
				s.measure(f)
		_field_dirty = true
	if _field_dirty:
		_field_dirty = false
		_field_full.rpc(f.pack())


func _buried_salvage() -> Array[SalvageScript]:
	var out: Array[SalvageScript] = []
	for s in salvage:
		if _in_mud(s):
			out.append(s)
	return out


## Where a piece is in the spot's own space, which keeps still while the sea
## and the spot rock about the floating barge.
func _spot_pos(s: SalvageScript) -> Vector3:
	var root: Node3D = scenery.world_root if scenery != null else null
	if root == null or not root.is_inside_tree():
		return s.global_position
	return root.to_local(s.global_position)


## Is a piece really down in the mud? One hanging in the air for a moment
## (being placed, or settling) doesn't count.
func _in_mud(s: SalvageScript) -> bool:
	if not s.active or not s.buried or s.kind == "whale":
		return false
	return _spot_pos(s).y + s.center_y + s.size.y * 0.5 < 0.3


func _send_field_patch(area: Rect2i) -> void:
	var f := dig_field()
	area = f.clip(area)
	if area.size.x <= 0 or area.size.y <= 0:
		return
	_field_patch.rpc(area, f.patch(area))


## Host: has a sailor shout something about what just happened. id 0 picks
## someone at random. chance lets common events only sometimes get a line.
func bark(id: int, event: String, chance := 1.0, force := false) -> void:
	if not multiplayer.is_server() or Barks.count(event) == 0 or randf() > chance:
		return
	if id == 0:
		var crew: Array = Net.roster.keys().filter(func(k: int) -> bool: return not knocked.has(k))
		if crew.is_empty():
			return
		id = crew.pick_random()
	var now := Time.get_ticks_msec()
	if not force and now - int(_said_ms.get(id, -100000)) < BARK_GAP_MS:
		return
	_said_ms[id] = now
	_say.rpc(id, event, _rng.randi_range(0, Barks.count(event) - 1))


## A client asking to shout about something only it noticed.
@rpc("any_peer", "call_remote", "reliable")
func ask_bark(event: String) -> void:
	if multiplayer.is_server() and event in ["packed"]:
		bark(_sender(), event, 0.5)


@rpc("authority", "call_local", "reliable")
func _say(id: int, event: String, index: int) -> void:
	var p := player_node(id)
	if p == null:
		return
	var sailor := ""
	if p.character >= 0 and p.character < Crew.CHARACTERS.size():
		sailor = str(Crew.CHARACTERS[p.character]["name"]).to_lower().replace(" ", "_")
	p.say(Settings.filter_salty(Barks.line(event, index)), Barks.voice_path(sailor, event, index, Settings.is_salty()))


func _server_chatter(delta: float) -> void:
	_chatter_t -= delta
	if _chatter_t > 0.0:
		return
	_chatter_t = _rng.randf_range(50.0, 110.0)
	if Net.roster.size() > 1 or tide_state == "low":
		bark(0, "idle")


@rpc("authority", "call_remote", "reliable")
func _barge_name_is(n: String) -> void:
	barge_name = n.left(32)
	scenery.set_barge_name(barge_name)


@rpc("authority", "call_remote", "reliable")
func _field_patch(area: Rect2i, heights: PackedFloat32Array) -> void:
	var f := dig_field()
	if f != null:
		f.apply_patch(area, heights)


@rpc("authority", "call_remote", "reliable")
func _field_full(data: PackedByteArray) -> void:
	var f := dig_field()
	if f != null:
		f.unpack(data)


## A client's field was just wiped (new spot): ask the host for the real one.
@rpc("any_peer", "call_remote", "reliable")
func request_field() -> void:
	if multiplayer.is_server() and dig_field() != null:
		_field_full.rpc_id(_sender(), dig_field().pack())


func _on_field_reset() -> void:
	if not multiplayer.is_server():
		request_field.rpc_id(1)


## Host: the sea's been in. Holes fill up, apart from round things still buried.
func _silt_up_field() -> void:
	var f := dig_field()
	if f == null:
		return
	var keep: Array = []
	for s in _buried_salvage():
		keep.append([s.global_position, s.global_transform.basis.get_euler().y, Vector2(s.size.x * 0.5, s.size.z * 0.5), 3.0])
	f.silt_up(keep)
	f.set_floors(_buried_salvage())
	_field_dirty = true


@rpc("any_peer", "call_local", "reliable")
func request_pick(index: int) -> void:
	if not multiplayer.is_server() or not finds_open():
		return
	var id := _sender()
	var p := player_node(id)
	if p == null or not finds.is_available(index):
		return
	var flat := finds.position_of(index) - p.global_position
	flat.y = 0
	if flat.length() > pickup_radius() + 1.0:
		return
	var bag: Array = _bags.get(id, [0, 0])
	if int(bag[0]) >= bag_capacity():
		var now := Time.get_ticks_msec()
		if now - int(_last_full_msg_ms.get(id, 0)) > 4000:
			_last_full_msg_ms[id] = now
			_private_toast.rpc_id(id, "Your arms are full! Take it all to the fish barrow." if vessel == VESSEL_NONE else "Your bag's full! Empty it into the finds crate on deck.")
		return
	var v := finds.find_value(index)
	_bags[id] = [int(bag[0]) + 1, int(bag[1]) + v]
	_picked.rpc_id(id, index)
	_find_taken.rpc(index)
	_bag_update.rpc_id(id, _bags[id][0], _bags[id][1])
	var where := finds.position_of(index) + Vector3(0, 0.3, 0)
	var who := Net.player_name(id)
	match finds.tier_of(index):
		1:
			_fx.rpc("sparkle", where)
		2:
			_toast.rpc("%s found %s! A rare one! (%s)" % [who, finds.find_name(index), UIKit.cash(v)])
			bark(id, "rare", 0.7)
			_fx.rpc("rare", where)
		3:
			_banner.rpc("LEGENDARY FIND!", "%s dug up %s! (%s)" % [who, finds.find_name(index), UIKit.cash(v)])
			bark(id, "legendary", 1.0, true)
			_fx.rpc("legendary", where)
	var kid := finds.kind_id(index)
	if FindsScript.is_curio(kid) and not curios.has(kid):
		curios.append(kid)
		var bonus := maxi(50, v * 2)
		money += bonus
		_curio_new.rpc(kid, finds.find_name(index), curios.size(), FindsScript.curio_count(), bonus, where)


## Just for the one who picked it up: the find hops up into their face and
## goes on the tally by the crosshair.
@rpc("authority", "call_local", "reliable")
func _picked(index: int) -> void:
	if hud == null or index < 0 or index >= finds.count():
		return
	var tier := finds.tier_of(index)
	var col: Color = [Color(1, 0.95, 0.85), Color(0.7, 1.0, 0.75), Color(0.65, 0.8, 1.0), Color(1.0, 0.8, 0.3)][clampi(tier, 0, 3)]
	hud.picked_up(finds.find_name(index), finds.find_value(index), col)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var m := FindsScript.model(finds.kind_id(index))
	add_child(m)
	var from := finds.position_of(index) + Vector3(0, 0.15, 0)
	m.global_position = from
	var tw := m.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(cam):
			return
		var to := cam.global_position - cam.global_basis.z * 0.55 + cam.global_basis.x * 0.12 - cam.global_basis.y * 0.12
		var mid := from.lerp(to, 0.5) + Vector3(0, 0.7, 0)
		m.global_position = from.lerp(mid, t).lerp(mid.lerp(to, t), t)
		m.rotation.y = t * 5.0
		m.scale = Vector3.ONE * lerpf(1.0, 0.35, t * t), 0.0, 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)
	Sfx.play("pop", null, -4.0, 0.05, "SFX", 1.0 + tier * 0.1)


@rpc("authority", "call_local", "reliable")
func _curio_new(kind: String, item: String, have: int, total: int, bonus: int, pos: Vector3) -> void:
	Fx.small_cash(self, pos + Vector3(0, 2.1, 0), "NEW CURIO! +%s" % UIKit.cash(bonus), Color(0.75, 0.6, 1.0))
	hud.money_from(pos + Vector3(0, 2.1, 0))
	Sfx.play("coin", pos, -2.0, 0.0, "SFX", 1.3)
	hud.discovery(kind, item, have, total, bonus)
	if have == total:
		hud.banner("COLLECTION COMPLETE!", "Every last curio on the flats. You absolute magpies.")


func _buyer_fx_pos() -> Vector3:
	var p := player_node(_sender())
	return p.global_position + Vector3(0, 1.4, 0) if p != null else Vector3(0, DECK_Y + 1.5, 0)


@rpc("any_peer", "call_local", "reliable")
func request_buy(track_id: String) -> void:
	if not multiplayer.is_server():
		return
	if not at_store():
		_private_toast.rpc_id(_sender(), "The shop's at the harbour dock. Sail there at high tide.")
		return
	if Upgrades.store_of(track_id) != "" and Upgrades.store_of(track_id) != Sites.store(site):
		return
	if bool(Upgrades.track(track_id).get("gun", false)) and not has_shotgun:
		_private_toast.rpc_id(_sender(), "No shotgun to fit it to yet. There's one in the metal junk somewhere.")
		return
	if track_id.begins_with("town:"):
		_fund_project(track_id.substr(5), _sender())
		return
	if track_id == "shells":
		if not has_shotgun or shells >= shells_max() or money < SHELL_COST:
			return
		money -= SHELL_COST
		shells = mini(shells + SHELL_PACK, shells_max())
		_toast.rpc("%s bought a box of shotgun shells (%d now)." % [Net.player_name(_sender()), shells])
		_fx.rpc("buy", _buyer_fx_pos())
		save_now(false)
		return
	if track_id == "spare_sling" or track_id == "spare_cable":
		var why := spare_block_reason(track_id)
		if not why.is_empty():
			_private_toast.rpc_id(_sender(), why + ".")
			return
		var price := spare_cost(track_id)
		if money < price:
			return
		money -= price
		if track_id == "spare_sling":
			spare_slings += 1
		else:
			spare_cables += 1
		_rig_state.rpc(broken_slings, spare_slings, spare_cables)
		_toast.rpc("%s bought a spare %s for the rigging bin (%d of %d spaces). -%s" % [Net.player_name(_sender()),
			"sling" if track_id == "spare_sling" else "cable reel", bin_load(), bin_capacity(), UIKit.cash(price)])
		_fx.rpc("buy", _buyer_fx_pos())
		save_now(false)
		return
	if track_id == "rig" and broken_slings > 0:
		# snapped slings get replaced before there's any talk of better ones
		var bill := sling_replace_cost()
		if money < bill:
			return
		money -= bill
		_toast.rpc("%s replaced %d snapped sling%s. -%s" % [Net.player_name(_sender()), broken_slings, "" if broken_slings == 1 else "s", UIKit.cash(bill)])
		broken_slings = 0
		_rig_state.rpc(broken_slings, spare_slings, spare_cables)
		_fx.rpc("buy", _buyer_fx_pos())
		save_now(false)
		return
	var level := int(upgrades.get(track_id, 0))
	var cost := shop_cost(track_id, level)
	var locked := Upgrades.locked_reason(track_id, upgrades)
	if not locked.is_empty():
		_private_toast.rpc_id(_sender(), "%s: %s." % [Upgrades.track(track_id).get("name", ""), locked])
		return
	if cost < 0 or money < cost:
		return
	money -= cost
	upgrades[track_id] = level + 1
	if track_id == "tank" or track_id == "barge" or track_id == "boat":
		get_tree().create_timer(2.0).timeout.connect(_check_new_spots)
	_upgrades_state.rpc(upgrades)
	if (track_id == "tank" or track_id == "boat") and docked():
		_refuel("The dockhand")
	if track_id == "boat" and level + 1 >= VESSEL_FISHING:
		_ask_boat_name.rpc_id(_sender(), level + 1)
	var t := Upgrades.track(track_id)
	_toast.rpc("%s bought %s! (%s)" % [Net.player_name(_sender()), Upgrades.tier_name(track_id, level + 1), t.get("name", "")])
	_fx.rpc("buy", _buyer_fx_pos())
	_bought.rpc(track_id, Upgrades.tier_name(track_id, level + 1))
	save_now(false)


## The stand jumps when something comes off it, so everyone on the dock
## sees what just got bought.
@rpc("authority", "call_local", "reliable")
func _bought(track_id: String, tier: String) -> void:
	for st in _stands:
		if st[0] != track_id:
			continue
		var item: Node3D = st[3]
		if not is_instance_valid(item):
			continue
		var base := item.scale
		item.scale = base * 0.2
		var tw := item.create_tween()
		tw.tween_property(item, "scale", base * 1.35, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(item, "scale", base, 0.25).set_trans(Tween.TRANS_SINE)
		Fx.confetti(self, item.global_position + Vector3(0, 0.4, 0))
		Fx.small_cash(self, item.global_position + Vector3(0, 1.0, 0), "UPGRADED!  " + tier, Color(0.55, 1.0, 0.6))


# --- Messages from the host (run everywhere) ------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_shoot(origin: Vector3, dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if gun_holder != id or knocked.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_shot_ms.get(id, 0)) < int(gun_cooldown() * 1000.0) - 50:
		return
	_last_shot_ms[id] = now
	if shells <= 0:
		_private_toast.rpc_id(id, "*click* Out of shells! Buy more at the harbour dock.")
		return
	shells -= 1
	if shells == 0:
		_private_toast.rpc_id(id, "That was your last shell. More at the harbour dock.")
	_shot.rpc(id)
	var whale_at := whale.ray_hit(origin, dir, gun_range())
	if whale_at != Vector3.INF:
		whale.toughness -= 1
		if whale.toughness <= 0:
			_kill_whale()
		else:
			_whale_flinch.rpc()
	var before := gulls.alive_count()
	var hits := gulls.shoot(origin, dir, gun_range(), gun_spread())
	for h in hits:
		_gull_fx.rpc("killed", h, id)
	if not hits.is_empty():
		if gulls.alive_count() == 0 and before > 0:
			_banner.rpc("SKY'S CLEAR!", "%s saw off every gull. Peace and quiet till next tide." % Net.player_name(id))
		elif hits.size() > 1:
			_toast.rpc("%s got %d gulls with one shot!" % [Net.player_name(id), hits.size()])


@rpc("authority", "call_local", "unreliable")
func _whale_flinch() -> void:
	whale.flinch()


## Host: the whale's had enough. It stops being a whale to save and becomes a
## very large piece of cargo lying on the mud.
func _kill_whale() -> void:
	var xf := whale.global_transform
	var slot := -1
	for i in salvage.size():
		if not salvage[i].active and not _delivering.has(i):
			slot = i
			break
	if slot < 0:
		# bump whichever piece has been dug the least (and isn't on the hook)
		var least := 2.0
		for i in salvage.size():
			var s := salvage[i]
			if _delivering.has(i) or crane.attached == s or not s.buried:
				continue
			if s.dig < least:
				least = s.dig
				slot = i
	if slot < 0:
		whale.toughness = 1  # nowhere to put it right now; try again next shot
		return
	whale.active = false
	whale.visible = false
	var carcass := salvage[slot]
	carcass.set_kind("whale")
	carcass.bury_at(Vector3(xf.origin.x, 0, xf.origin.z), xf.basis.get_euler().y)
	carcass.buried = false
	carcass.dig = 1.0
	carcass.global_transform = Transform3D(xf.basis, Vector3(xf.origin.x, 1.25, xf.origin.z))
	carcass.freeze = false
	carcass.refresh_visuals()
	_whale_down.rpc(xf.origin)


@rpc("authority", "call_local", "reliable")
func _whale_down(pos: Vector3) -> void:
	Sfx.play("whale", pos + Vector3(0, 2, 0), 2.0, 0.0, "SFX", 0.6)
	Fx.dust(self, pos + Vector3(0, 0.5, 0))
	_shake_near(pos, 0.5)


@rpc("authority", "call_local", "reliable")
func _shot(shooter: int) -> void:
	if shooter == multiplayer.get_unique_id():
		return  # already played it locally the moment they clicked
	var p := player_node(shooter)
	if p != null:
		p.play_shot()


## Host: which sailors the gulls can bother right now.
func _server_gulls(delta: float) -> void:
	if gulls.total() == 0:
		return
	var targets := {}
	var everyone := {}
	for id in Net.roster.keys():
		var p := player_node(id)
		if p == null or knocked.has(id) or crane.operator_id == id:
			continue
		everyone[id] = p
		if tide_state == "low" and not on_deck(p.global_position):
			targets[id] = p
	if tide_state != "low":
		everyone = {}
	gulls.server_step(delta, targets, everyone)


## Host: called by the gulls when one connects.
func gull_peck(id: int, pos: Vector3) -> void:
	if knocked.has(id):
		return
	_hurt(id, GullsScript.DAMAGE, pos, "peck")


func gull_poop_hit(id: int, pos: Vector3) -> void:
	if knocked.has(id):
		return
	var p := player_node(id)
	var dmg := 0 if p == null or on_deck(p.global_position) else POOP_DAMAGE
	_hurt(id, dmg, pos, "poop")


## Host: screeches, misses and splats, for everyone to hear.
func gull_event(kind: String, pos: Vector3, id: int) -> void:
	_gull_fx.rpc(kind, pos, id)


func _hurt(id: int, amount: int, pos: Vector3, kind: String) -> void:
	var hp := maxi(int(health.get(id, MAX_HEALTH)) - amount, 0)
	health[id] = hp
	_ouch.rpc(id, pos, kind)
	var who := Net.player_name(id)
	if hp <= 0:
		_knock_out(id)
	elif kind == "peck":
		_toast.rpc(BARKS_PECKED.pick_random() % who)
		bark(id, "peck", 0.7)
	elif kind == "poop":
		_toast.rpc(BARKS_POOPED.pick_random() % who)
		bark(id, "poop", 0.9)


func _knock_out(id: int) -> void:
	knocked[id] = true
	if hook_holder == id:
		hook_holder = 0
	_knocked.rpc(id, true)
	_toast.rpc(BARKS_KO.pick_random() % Net.player_name(id))
	bark(id, "ko", 1.0, true)
	get_tree().create_timer(KO_SECONDS).timeout.connect(func() -> void:
		knocked.erase(id)
		health[id] = MAX_HEALTH
		_knocked.rpc(id, false)
		if Net.roster.has(id):
			_revived.rpc_id(id)
			bark(id, "up_again", 0.6, true))


func _use_medkit(id: int) -> void:
	var hp := int(health.get(id, MAX_HEALTH))
	if hp >= MAX_HEALTH:
		_private_toast.rpc_id(id, "You're fit as a fiddle. Save the plasters.")
		return
	var cost := MEDKIT_COST if money >= MEDKIT_COST else 0
	money -= cost
	health[id] = MAX_HEALTH
	var who := Net.player_name(id)
	_toast.rpc("%s patched themselves up%s." % [who, " (-%s)" % UIKit.cash(cost) if cost > 0 else " (on the house, we're skint)"])
	_fx.rpc("heal", MEDKIT_POS + Vector3(0, 0.2, 0.4))


@rpc("authority", "call_local", "reliable")
func _ouch(id: int, pos: Vector3, kind: String) -> void:
	var p := player_node(id)
	var local := id == multiplayer.get_unique_id()
	match kind:
		"peck":
			Sfx.play("peck", pos, 2.0)
			Sfx.play("squawk", pos, 0.0, 0.15)
			Sfx.play("grunt", pos, -2.0, 0.25, "Voice")
			Fx.feathers(self, pos)
			if local:
				hud.hurt()
				if p != null:
					p.add_shake(0.45)
		"poop":
			Sfx.play("splat", pos, 2.0)
			if p != null:
				p.add_splat()
			if local:
				hud.splat()


@rpc("authority", "call_local", "reliable")
func _gull_fx(kind: String, pos: Vector3, id: int) -> void:
	match kind:
		"screech":
			Sfx.play("squawk", pos, 6.0, 0.1)
		"miss":
			Sfx.play("squawk", pos, 0.0, 0.2)
			if id == multiplayer.get_unique_id():
				hud.toast("Dodged it!")
		"poop":
			Sfx.play("gull", pos, -2.0, 0.2)
		"splat":
			Sfx.play("splat", pos, -6.0)
			Fx.pickup(self, pos)
		"killed":
			Fx.feathers(self, pos)
			Sfx.play("squawk", pos, 2.0, 0.3)


@rpc("authority", "call_local", "reliable")
func _knocked(id: int, on: bool) -> void:
	var p := player_node(id)
	if p != null:
		p.set_knocked(on)
	if id == multiplayer.get_unique_id():
		hud.knocked(on)
	if on and p != null:
		Sfx.play("groan", p.global_position, 0.0, 0.2)


@rpc("authority", "call_local", "reliable")
func _revived() -> void:
	var me := local_player()
	if me != null:
		me.global_position = spawn_point(me.peer_id)
		me.velocity = Vector3.ZERO
	hud.toast("You come round on deck with a sore head. Nothing lost.")


## A toast for everyone but whoever's in the crane, who has it on the gauges.
@rpc("authority", "call_local", "reliable")
func _toast_hands(text: String) -> void:
	if crane.operator_id != multiplayer.get_unique_id():
		_toast(text)


@rpc("authority", "call_local", "reliable")
func _toast(text: String) -> void:
	hud.toast(text)
	Sfx.play_ui("toast", -14.0)


@rpc("authority", "call_local", "reliable")
func _banner(title: String, subtitle: String) -> void:
	hud.banner(title, subtitle)


@rpc("authority", "call_local", "reliable")
func _cash_pop(pos: Vector3, amount: int) -> void:
	Fx.cash_text(self, pos, amount)
	hud.money_from(pos)


@rpc("authority", "call_local", "reliable")
func _private_toast(text: String) -> void:
	hud.toast(text)


@rpc("authority", "call_local", "reliable")
func _fx(kind: String, pos: Vector3) -> void:
	match kind:
		"splash":
			Fx.splash(self, pos)
			Sfx.play("schlorp", pos)
			Sfx.play("splash", pos, -3.0)
			_shake_near(pos, 0.55)
		"sparkle":
			Fx.sparkle(self, pos)
			Sfx.play("coin", pos, -4.0)
		"confetti":
			Fx.confetti(self, pos)
			Fx.coins(self, pos, 24)
			Sfx.play("clunk", pos)
			Sfx.play("cash", pos, 0.0, 0.0)
			_shake_near(pos, 0.35)
			# the whole crew has a little celebration
			for p in players_root.get_children():
				if p.has_method("cheer"):
					p.cheer()
		"rare":
			Fx.sparkle(self, pos)
			Fx.coins(self, pos, 8)
			Sfx.play("fanfare", pos, -8.0, 0.0, "SFX", 1.25)
			_shake_near(pos, 0.15)
		"legendary":
			Fx.confetti(self, pos)
			Fx.coins(self, pos, 30)
			Fx.sparkle(self, pos + Vector3(0, 0.6, 0))
			Sfx.play("fanfare", null, -2.0, 0.0)
			Sfx.play("cash", pos, 0.0, 0.0)
			_shake_near(pos, 0.4)
		"dig_big":
			Fx.mud_chunks(self, pos)
			Fx.mud(self, pos + Vector3(0, 0.3, 0))
			Sfx.play("dig", pos, -2.0, 0.15, "SFX", 0.7)
			Sfx.play("thud", pos, -8.0, 0.2)
			_shake_near(pos, 0.25)
		"dust":
			Fx.dust(self, pos)
		"bell":
			Fx.sparkle(self, pos)
			Sfx.play("bell", pos, 2.0, 0.0)
		"clunk":
			Sfx.play("clunk", pos, -2.0)
		"bin":
			# rummaging in the rigging bin
			Sfx.play("clunk", pos, -3.0, 0.05, "SFX", 0.8)
			Sfx.play("chain", pos, -4.0, 0.1, "SFX", 1.2)
			if rig_bin != null:
				rig_bin.rattle()
		"clank":
			# a spade on rusty metal
			Sfx.play("clunk", pos, -4.0, 0.1, "SFX", 1.7)
			Fx.sparkle(self, pos + Vector3(0, 0.1, 0))
		"horn":
			Sfx.play("horn", null, -2.0, 0.0)
		"whistle":
			Sfx.play("whistle", null, -4.0, 0.0)
		"buy":
			Fx.sparkle(self, pos)
			Sfx.play("buy", null, -2.0, 0.0)
			Sfx.play("cash", pos, -4.0)
		"stow":
			Fx.dust(self, pos)
			Sfx.play("thud", pos, -2.0)
		"heal":
			Fx.heal(self, pos)
			Sfx.play("heal", pos, 0.0, 0.0)
		"rig":
			Fx.rig(self, pos)
			Sfx.play("chain", pos, -2.0)
		"sputter":
			Sfx.play("groan", pos, -6.0, 0.05, "SFX", 1.8)
			Sfx.play("thud", pos, -10.0, 0.1, "SFX", 1.5)
		"telegraph":
			Sfx.play("bell", pos, -8.0, 0.02, "SFX", 1.6)
			Sfx.play("clunk", pos, -6.0)
		"anchor":
			Sfx.play("chain", Vector3(0, DECK_Y, 8.0), 0.0)
			Sfx.play("splash", Vector3(0, 0.5, 10.0), -2.0)
		"aground":
			Sfx.play("groan", pos, 0.0, 0.05, "SFX", 0.7)
			Sfx.play("thud", pos, 0.0)
			_shake_near(pos, 0.6)
		"ramp":
			Sfx.play("lever", pos, -1.0, 0.04)
			get_tree().create_timer(0.25).timeout.connect(func() -> void:
				Sfx.play("ramp_motor", Vector3(BARGE_SIZE.x * 0.5 + 1.0, DECK_Y + 0.5, 0), 0.0, 0.03))


@rpc("authority", "call_local", "reliable")
func _stashed(from: Vector3, count: int, total: int, worth: int) -> void:
	stash_crate.receive(from, count, total)
	Fx.cash_text(self, STASH_POS + Vector3(0, 1.6, 0), worth)
	hud.money_from(STASH_POS + Vector3(0, 1.6, 0))


## Shelves built into the wheelhouse, with a spot for every kind of find. The
## spots are the Curio00, Curio01... nodes in the wheelhouse model.
const CURIO_SLOT := Vector3(0.24, 0.28, 0.2)  # room in each spot


func _build_curio_shelves() -> void:
	for i in FindsScript.curio_count():
		var spot := scenery.find_child("Curio%02d" % i, true, false) as Node3D
		if spot != null:
			_curio_spots.append(spot)
	for at in [Vector3(-3.45, DECK_Y + 1.75, -3.75)]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.88, 0.68)
		light.light_energy = 0.45
		light.omni_range = 1.8
		light.position = at
		add_child(light)


func _refresh_curios() -> void:
	_curios_shown = curios.size()
	for i in _curio_spots.size():
		var spot := _curio_spots[i]
		for c in spot.get_children():
			c.queue_free()
		var k: Array = FindsScript.KINDS[FindsScript.kind_index(FindsScript.curio_kinds()[i])]
		if curios.has(str(k[3])):
			var holder := Node3D.new()
			spot.add_child(holder)
			var m := FindsScript.model(str(k[3]))
			m.rotation.y = 0.35
			holder.add_child(m)
			# as big as the spot allows, stood on the shelf; flat things lean back
			# so they can be seen from below
			var box := _bounds(holder)
			if box.size.y < box.size.x * 0.4:
				m.rotation = Vector3(1.05, 0.0, 0.3)
				box = _bounds(holder)
			var s := minf(2.2, minf(CURIO_SLOT.x / maxf(box.size.x, 0.01), minf(CURIO_SLOT.y / maxf(box.size.y, 0.01), CURIO_SLOT.z / maxf(box.size.z, 0.01))))
			holder.scale = Vector3.ONE * s
			var mid := box.get_center()
			holder.position = -Vector3(mid.x, box.position.y, mid.z) * s
		else:
			var q := Label3D.new()
			q.text = "?"
			q.font = UIKit.heading_font()
			q.font_size = 64
			q.outline_size = 0
			q.pixel_size = 0.0026
			q.modulate = Color(0.9, 0.8, 0.6, 0.35)
			q.position = Vector3(0, 0.17, 0)
			spot.add_child(q)


## Box round everything visible under a node, in that node's own space.
static func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n in root.find_children("*", "VisualInstance3D", true, false):
		if not n is GeometryInstance3D:
			continue
		var t := Transform3D.IDENTITY
		var p: Node = n
		while p != root:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		var b: AABB = t * (n as VisualInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Camera shake for the local sailor, stronger the closer they are.
func _shake_near(pos: Vector3, strength: float) -> void:
	var me := local_player()
	if me == null:
		return
	var d := me.global_position.distance_to(pos)
	me.add_shake(strength * clampf(1.0 - d / 25.0, 0.0, 1.0))


func _ambience() -> void:
	var waves := AudioStreamPlayer.new()
	waves.stream = Sfx.stream("waves")
	waves.bus = "SFX"
	waves.volume_db = -16.0
	add_child(waves)
	_waves_player = waves
	waves.play()
	_winch_player = Sfx.attach_loop("winch", crane, -8.0)
	# the barge's diesel lives down in the engine room under the crane
	var engine_room := Node3D.new()
	engine_room.name = "EngineRoom"
	engine_room.position = Vector3(0.0, DECK_Y - 0.8, CRANE_POS.z)
	add_child(engine_room)
	_engine_player = Sfx.attach_loop("barge_engine", engine_room, -60.0)
	_engine_player.unit_size = 10.0
	_engine_player.max_distance = 90.0


@rpc("authority", "call_local", "reliable")
func _spawn_finds(seed_value: int, count: int) -> void:
	_finds_seed = seed_value
	_finds_count = count
	_finds_extra.clear()
	finds.field = dig_field()
	finds.spawn(seed_value, count)
	finds.settle(dig_field())


@rpc("authority", "call_remote", "reliable")
func _finds_state(seed_value: int, count: int, extra: Array, taken: PackedInt32Array) -> void:
	if count <= 0 and extra.is_empty():
		return
	finds.field = dig_field() if count > 0 else null
	finds.spawn(seed_value, maxi(count, 0))
	for e in extra:
		finds.add_dug_up(int(e[0]), e[1])
	for i in taken:
		finds.take(i)


@rpc("authority", "call_local", "reliable")
func _clear_finds() -> void:
	finds.clear()


@rpc("authority", "call_local", "reliable")
func _find_taken(index: int) -> void:
	if finds.is_available(index):
		var at := finds.position_of(index)
		Sfx.play("pop", at, -6.0, 0.15)
		Fx.pickup(self, at + Vector3(0, 0.2, 0))
	finds.take(index)


@rpc("authority", "call_local", "reliable")
func _bag_update(count: int, worth: int) -> void:
	my_bag_count = count
	my_bag_worth = worth


@rpc("authority", "call_local", "reliable")
func _upgrades_state(levels: Dictionary) -> void:
	upgrades = levels.duplicate()
	_apply_upgrades()


@rpc("authority", "call_local", "reliable")
func _rig_state(broken: int, slings: int, cables: int) -> void:
	broken_slings = broken
	spare_slings = slings
	spare_cables = cables
	_apply_upgrades()


## The new cable went on early: joiners stop drawing the frayed end.
@rpc("authority", "call_remote", "reliable")
func _cable_back() -> void:
	crane.cable_gone = false
	crane.cable_out = 0.0


@rpc("authority", "call_local", "reliable")
func _set_cable_gone(on: bool) -> void:
	crane.cable_gone = on
	if on:
		crane.show_cable_out()


## A sling or the hoist cable letting go, for everyone to see and hear.
@rpc("authority", "call_local", "reliable")
func _crane_snap(what: String, at: Vector3, whip: bool) -> void:
	var cable := what == "cable"
	# a sharp metal crack, then the weight of it going slack
	Sfx.play("clunk", at, 5.0, 0.05, "SFX", 1.7 if cable else 2.2)
	Sfx.play("clunk", at, 4.0, 0.05, "SFX", 0.6 if cable else 0.85)
	Sfx.play("chain", at, 0.0)
	Fx.sparkle(self, at)
	Fx.dust(self, at)
	_shake_near(at, 0.8 if cable else 0.55)
	if cable:
		crane.show_cable_out()
	elif whip:
		crane.whip(at)


@rpc("authority", "call_local", "reliable")
func _wash_aboard() -> void:
	var me := local_player()
	if me != null:
		me.global_position = spawn_point(me.peer_id)
		me.velocity = Vector3.ZERO
	hud.toast("A wave plonked you back on deck.")


@rpc("authority", "call_local", "reliable")
func _tide_report(report: Dictionary) -> void:
	hud.show_report(report)
	Sfx.play("fanfare", null, -2.0, 0.0)


func on_hand_signal(who: String, text: String) -> void:
	hud.show_signal(who, text)


# --- Shop -----------------------------------------------------------------------------

func open_shop() -> void:
	if _shop != null and is_instance_valid(_shop):
		return
	_shop = ShopMenu.new()
	_shop.refresh(money, upgrades)
	_shop.buy_requested.connect(func(id: String) -> void: rpc_id(1, "request_buy", id))
	_shop.closed.connect(func() -> void:
		_shop = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(_shop)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Chalks the next upgrade of each track and its price on the board.
func shop_open() -> bool:
	return (_shop != null and is_instance_valid(_shop)) or chart_open() or lobby_open() or ledger_open() or finale_playing() \
		or (_name_ui != null and is_instance_valid(_name_ui)) or (_dev_ui != null and is_instance_valid(_dev_ui))


func finale_playing() -> bool:
	return _finale != null and is_instance_valid(_finale)


func lobby_open() -> bool:
	return _lobby != null and is_instance_valid(_lobby)


# --- Crew lobby and sea chest -------------------------------------------------------

## The character picker. Opens by itself when you come aboard, and again from
## the sea chest or with [C] whenever you fancy being someone else.
func open_crew_lobby(wardrobe: bool = false) -> void:
	if lobby_open() or not is_inside_tree():
		return
	if _shop != null and is_instance_valid(_shop):
		_shop.close()
	if chart_open():
		_chart.close()
	_lobby = CrewLobby.new()
	_lobby.world = self
	_lobby.start_tab = "wardrobe" if wardrobe and Crew.valid(Net.my_character()) else "sailors"
	_lobby.closed.connect(func() -> void:
		_lobby = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(_lobby)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Mini excavator ----------------------------------------------------------------------

@rpc("any_peer", "call_local", "unreliable_ordered")
func excavator_input(v: Vector2) -> void:
	if multiplayer.is_server() and _sender() == excavator.operator_id:
		excavator.set_operator_input(v)


@rpc("any_peer", "call_local", "reliable")
func request_excavate() -> void:
	if not multiplayer.is_server() or _sender() != excavator.operator_id:
		return
	if excavator.on_deck(excavator.position):
		_private_toast.rpc_id(_sender(), "Not on the deck! Drive it down onto the mud first.")
		return
	if not dig_allowed():
		return
	excavator.start_scoop()


func _server_excavator(delta: float) -> void:
	excavator.server_step(delta, tide_state == "low")
	weather.server_step(delta, tide_state == "low")
	if not excavator.scoop_bites():
		return
	var who := Net.player_name(excavator.operator_id)
	var f := dig_field()
	var at := excavator.dig_point()
	_fx.rpc("dig_big", at)
	if f == null or not f.contains(at):
		return
	var res := f.dig(at, ExcavatorScript.SCOOP_RADIUS, ExcavatorScript.SCOOP_DEPTH)
	var taken: float = res[0]
	if taken < 0.01:
		return
	_send_field_patch(res[1])
	# the bucket swings round and drops it off to the side
	_send_field_patch(f.dump(excavator.dump_point(), taken * 0.9, 1.3))
	_measure_salvage_near(at, who, true)
	if _rng.randf() < 0.08:
		_turn_up_find(at)


## Host: puts the excavator back on its deck spot (tide's turning, or we're off).
func _excavator_home(message: String) -> void:
	if not excavator.owned:
		return
	var was_ashore := excavator.ashore()
	excavator.operator_id = 0
	excavator.set_operator_input(Vector2.ZERO)
	excavator.park()
	if was_ashore and not message.is_empty():
		_toast.rpc(message)


## The crew's progress, for the sea chest's earned-only wardrobe.
func cosmetic_stats() -> Dictionary:
	return {"hauls": hauls, "tides": tide_number, "curios": curios.size(), "whales": whales_saved,
		"bandstand": 1 if town_done("bandstand") else 0}


func _earned_cosmetics() -> Array:
	var out: Array = []
	var stats := cosmetic_stats()
	for slot in ["hat", "pet", "face"]:
		var items := Cosmetics.slot_items(slot)
		for i in items.size():
			if not str(items[i]["stat"]).is_empty() and Cosmetics.unlocked(slot, i, stats):
				out.append(str(items[i]["name"]))
	return out


## Host: shouts about anything new the crew's earned for the sea chest.
func _server_check_cosmetics() -> void:
	var now := _earned_cosmetics()
	if now.size() == _earned_seen.size():
		return
	for item_name in now:
		if not _earned_seen.has(item_name):
			_banner.rpc("NEW IN THE SEA CHEST", "%s! Try it on at the chest in the wheelhouse" % item_name)
			_fx.rpc("rare", CHEST_POS + Vector3(0, 1.0, 0))
	_earned_seen = now


func _on_voyage_started() -> void:
	if lobby_open():
		_lobby.close()
	hud.banner("ALL HANDS ON DECK", "Ring the tide bell, or take the wheel and sail")
	Sfx.play_ui("bell", -6.0)


func near_chest(pos: Vector3) -> bool:
	if vessel != VESSEL_BARGE:
		return false  # it's on the barge's deck
	var flat := pos - CHEST_POS
	flat.y = 0
	return flat.length() < CHEST_REACH and pos.y > DECK_Y - 0.3


## A battered sea chest with a cracked shaving mirror propped on it. This is
## where you change sailor (and, soon, try on the hats you've earned).
func _build_sea_chest() -> void:
	var root := Node3D.new()
	root.name = "SeaChest"
	root.position = CHEST_POS
	root.rotation.y = -PI / 2  # front faces +x, into the wheelhouse
	add_child(root)
	var chest := Props.custom_model("sea_chest")
	if chest != null:
		chest.rotation.y = PI  # modelled facing +z
		root.add_child(chest)
		add_child(Build.static_collider(Vector3(0.64, 0.74, 1.08), CHEST_POS + Vector3(0, 0.37, 0)))
		return
	var wood := Build.mat(Color(0.42, 0.24, 0.13), 0.75, 0.0, Build.Pattern.WOOD)
	var brass := Build.mat(Color(0.8, 0.6, 0.25), 0.35, 0.85)
	var w := 1.1
	var d := 0.62
	var h := 0.5
	var body := Build.box_mesh(Vector3(w, h, d), Color(0.42, 0.24, 0.13))
	body.material_override = wood
	body.position.y = h * 0.5 + 0.04
	root.add_child(body)
	# curved lid, tipped open a crack
	var hinge := Node3D.new()
	hinge.position = Vector3(0, h + 0.04, d * 0.5)
	hinge.rotation.x = -0.22
	root.add_child(hinge)
	var lid := Build.cylinder_mesh(d * 0.5, w, Color(0.42, 0.24, 0.13), 14)
	lid.material_override = wood
	lid.rotation.z = PI / 2
	lid.scale = Vector3(1.0, 1.0, 0.55)
	lid.position = Vector3(0, 0.0, -d * 0.5)
	hinge.add_child(lid)
	# warm glow spilling out of the gap
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.8, 0.45)
	glow.light_energy = 0.6
	glow.omni_range = 1.4
	glow.position = Vector3(0, h + 0.1, -0.05)
	root.add_child(glow)
	for sx in [-0.38, 0.38]:
		var band := Build.box_mesh(Vector3(0.07, h + 0.02, d + 0.03), Color(0.8, 0.6, 0.25))
		band.material_override = brass
		band.position = Vector3(sx, h * 0.5 + 0.04, 0)
		root.add_child(band)
		var lid_band := Build.torus_mesh(d * 0.5 - 0.02, d * 0.5 + 0.02, Color(0.8, 0.6, 0.25), 14)
		lid_band.material_override = brass
		lid_band.rotation.z = PI / 2
		lid_band.scale = Vector3(1.0, 1.0, 0.55)
		lid_band.position = Vector3(sx, 0.0, -d * 0.5)
		hinge.add_child(lid_band)
	var lock := Build.box_mesh(Vector3(0.12, 0.14, 0.04), Color(0.8, 0.6, 0.25))
	lock.material_override = brass
	lock.position = Vector3(0, h - 0.02, -d * 0.5 - 0.02)
	root.add_child(lock)
	for sx in [-1, 1]:
		var handle := Build.torus_mesh(0.04, 0.07, Color(0.25, 0.25, 0.26), 10)
		handle.position = Vector3(sx * (w * 0.5 + 0.03), h * 0.6, 0)
		handle.rotation.z = PI / 2
		root.add_child(handle)
	var label := Label3D.new()
	label.text = "SEA CHEST"
	label.font_size = 34
	label.outline_size = 8
	label.pixel_size = 0.005
	label.position = Vector3(0, h + 0.03, -d * 0.5 - 0.06)
	label.rotation.x = -0.15
	label.rotation.y = PI
	root.add_child(label)
	add_child(Build.static_collider(Vector3(d, h + 0.1, w), CHEST_POS + Vector3(0, (h + 0.1) * 0.5, 0)))


func ledger_open() -> bool:
	return _ledger_ui != null and is_instance_valid(_ledger_ui)


func open_ledger() -> void:
	if ledger_open():
		return
	_ledger_ui = LedgerMenu.new()
	_ledger_ui.pages = ledger.duplicate()
	_ledger_ui.closed.connect(func() -> void:
		_ledger_ui = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(_ledger_ui)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Host only. Hands the crew a Ledger page, once.
func _award_page(n: int, pos: Vector3) -> void:
	if n <= 0 or ledger.has(n):
		return
	ledger.append(n)
	ledger.sort()
	_ledger_new.rpc(n, ledger, pos)
	_sync_site_progress()
	get_tree().create_timer(4.5).timeout.connect(_check_new_spots)
	save_now(false)


@rpc("authority", "call_local", "reliable")
func _ledger_new(n: int, all: Array, pos: Vector3) -> void:
	ledger = all
	Fx.sparkle(self, pos)
	Fx.small_cash(self, pos + Vector3(0, 1.2, 0), "LEDGER PAGE!", Color(0.95, 0.85, 0.55))
	Sfx.play("cash", pos, -3.0, 0.0, "SFX", 0.8)
	hud.ledger_card(n, ledger.size(), Story.PAGE_COUNT)


@rpc("authority", "call_local", "reliable")
func _ledger_state(all: Array) -> void:
	ledger = all


## Pages hiding in the mud: near big salvage, every so many shovelfuls, one
## a tide. Host only.
func _dig_for_pages(at: Vector3) -> void:
	var want := Story.next_dig_page(site, ledger)
	if want == 0 or _page_tide == tide_number:
		return
	var near_big := false
	for sv in salvage:
		if sv.active and sv.buried and Vector2(sv.global_position.x - at.x, sv.global_position.z - at.z).length() < maxf(sv.size.x, sv.size.z) * 0.5 + 3.0:
			near_big = true
			break
	if not near_big:
		return
	_page_digs += 1
	if _page_digs >= _page_due:
		_page_digs = 0
		_page_due = _rng.randi_range(8, 20)
		_page_tide = tide_number
		_award_page(want, at + Vector3(0, 0.3, 0))


func chart_open() -> bool:
	return _chart != null and is_instance_valid(_chart)


func open_chart() -> void:
	if chart_open():
		return
	_chart = ChartMenu.new()
	_chart.refresh(-1 if sailing() else site, hauls, "")
	_chart.set_boat(_vis_pos, _vis_yaw, course_to)
	_chart.sail_requested.connect(func(id: int) -> void: rpc_id(1, "request_sail", id))
	_chart.closed.connect(func() -> void:
		_chart = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(_chart)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Sailing the barge ------------------------------------------------------------------
# The barge sails for real: someone takes the wheel, rings the engine telegraph
# up with W, steers with A and D, and drops the hook with X once they're over
# an anchorage. The barge itself never moves in the scene; the sea, the spots
# and the sun slide and turn round it instead (see Scenery.set_boat), so the
# crew can walk about the deck without riding a moving platform.

## The chart at the wheel only marks a course now. Host only.
@rpc("any_peer", "call_local", "reliable")
func request_sail(to: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if to < 0 or to >= Sites.count():
		return
	if not Sites.unlocked(to, hauls):
		_private_toast.rpc_id(id, "We don't know the way there yet. Haul more big stuff first.")
		return
	course_to = to
	_toast.rpc("%s marked a course for %s on the chart." % [Net.player_name(id), Sites.site_name(to)])


## Host only. Puts the barge on autopilot for `to` and casts off if moored.
## The crew can always grab the wheel back.
func start_sail(to: int, who: String) -> void:
	sea_anchored = false
	if not Sites.unlocked(to, hauls) and who != "Autotest":
		return
	course_to = to
	_autopilot = to
	_ap_best = INF
	_ap_stall = 0.0
	_ap_ghost_t = 0.0
	if not sailing():
		_cast_off(who)
	throttle = THROTTLE_SPEEDS.size() - 2


## Host only. Leaves the current spot: whatever's still out on the mud waits
## for us to come back.
func _cast_off(who: String) -> void:
	sea_anchored = false
	_excavator_home("")
	sail_to = site
	moor_t = -1.0
	hook_holder = 0
	ramp_down = false
	var left: Array = []
	for i in salvage.size():
		var s := salvage[i]
		if not s.active or _delivering.has(i) or on_deck(s.global_position) or crane.attached == s:
			continue
		left.append(_dict_to_site(_salvage_to_dict(s)))
		s.freeze = true
		s.set_active(false)
		s.global_position = Vector3(0, -30, 0)
	_site_salvage[str(site)] = left
	_send_site_tells()
	if Sites.is_area(site):
		_clear_finds.rpc()
	_wash_stragglers()
	_toast.rpc("%s weighed anchor. We're under way!" % who)
	_banner.rpc("UNDER WAY", "Steer with [A] [D], speed with [W] [S], [M] for the chart")
	_fx.rpc("horn", Vector3.ZERO)


func _wash_stragglers() -> void:
	for pid in Net.roster.keys():
		var p := player_node(pid)
		if p != null and not on_deck(p.global_position) and crane.operator_id != pid:
			_wash_aboard.rpc_id(pid)


@rpc("any_peer", "call_local", "unreliable_ordered")
func helm_input(steer: float) -> void:
	if not multiplayer.is_server() or _sender() != helm_id:
		return
	if steer != 0.0:
		_autopilot = -1
	if _autopilot < 0:
		rudder = clampf(steer, -1.0, 1.0)


## Telegraph clicks and the anchor: these mustn't get lost, so they're reliable.
@rpc("any_peer", "call_local", "reliable")
func helm_order(telegraph: int, anchor: bool) -> void:
	if not multiplayer.is_server() or _sender() != helm_id:
		return
	if telegraph != 0 and sea_anchored:
		_weigh_sea_anchor()
	if telegraph != 0:
		_autopilot = -1
		var want := clampi(throttle + telegraph, -1, THROTTLE_SPEEDS.size() - 2)
		if want != throttle:
			if not sailing():
				var why := sail_block_reason()
				if not why.is_empty():
					_private_toast.rpc_id(helm_id, why)
					return
				if want <= 0:
					return
				_cast_off(Net.player_name(helm_id))
			throttle = want
			_fx.rpc("telegraph", WHEEL_POS + Vector3(0, 1.2, 0))
	if anchor:
		_try_anchor(helm_id)


## Host only: up comes the open-water anchor.
func _weigh_sea_anchor() -> void:
	sea_anchored = false
	_wash_stragglers()
	_fx.rpc("telegraph", WHEEL_POS + Vector3(0, 1.2, 0))
	_toast.rpc("Anchor's up.")


## Host only.
func _try_anchor(id: int) -> void:
	if not sailing():
		return
	if moor_t >= 0.0:
		return
	var near := Sites.nearest(boat_pos)
	var d := boat_pos.distance_to(Sites.sea_pos(near))
	if sea_anchored:
		_weigh_sea_anchor()
		return
	if absf(boat_speed) > ANCHOR_MAX_SPEED:
		_private_toast.rpc_id(id, "Too fast to drop the hook! Slow her down first [S].")
		return
	if d > Sites.ANCHOR_RADIUS or not (Sites.is_dock(near) or Sites.is_area(near)):
		# she just stops and rides to her chain; over a spot's flats the
		# tide bell leaves her on the mud wherever she is
		if d <= Sites.ANCHOR_RADIUS or _settle_block_reason().is_empty():
			sea_anchored = true
			throttle = 0
			_autopilot = -1
			_fx.rpc("anchor", WHEEL_POS)
			_toast.rpc("Hook's down over the flats at %s. Ring the tide bell and she'll settle right here." % Sites.site_name(near))
			return
		# open water: she just stops and rides to her chain
		sea_anchored = true
		throttle = 0
		_autopilot = -1
		_fx.rpc("anchor", WHEEL_POS)
		_toast.rpc("Anchor down in open water. Nothing to dig here; %s is %d m off. [X] or [W] to weigh anchor." % [Sites.site_name(near), int(d)])
		return
	if absf(boat_speed) > ANCHOR_MAX_SPEED:
		_private_toast.rpc_id(id, "Too fast to drop the hook! Slow her down first [S].")
		return
	_start_mooring(near)


func _start_mooring(id: int) -> void:
	moor_t = 0.0
	_moor_site = id
	_moor_from_pos = boat_pos
	_moor_from_yaw = boat_yaw
	throttle = 0
	_autopilot = -1
	_ap_ghost_t = 0.0
	_toast.rpc("Letting go the anchor at %s..." % Sites.site_name(id))
	_fx.rpc("anchor", WHEEL_POS)


func _server_boat(delta: float) -> void:
	if helm_id != 0 and (player_node(helm_id) == null or knocked.has(helm_id)):
		helm_id = 0
	if not sailing():
		boat_speed = 0.0
		_yaw_rate = 0.0
		_slide = 0.0
		_boat_accel = 0.0
		return
	var steps := maxi(1, int(round(sail_speed_mult)))
	for k in steps:
		_boat_step(delta)
		if not sailing():
			break
	_stragglers_accum += delta
	# riding to her anchor she's not going anywhere: swimmers may scout about
	if _stragglers_accum > 1.0 and not sea_anchored:
		_stragglers_accum = 0.0
		_wash_stragglers()


func _boat_step(delta: float) -> void:
	if moor_t >= 0.0:
		moor_t = minf(moor_t + delta / MOOR_SECONDS, 1.0)
		var s := smoothstep(0.0, 1.0, moor_t)
		boat_pos = _moor_from_pos.lerp(Sites.sea_pos(_moor_site), s)
		boat_yaw = lerp_angle(_moor_from_yaw, 0.0, s)
		boat_speed = lerpf(boat_speed, 0.0, s)
		_yaw_rate = 0.0
		_slide = 0.0
		_boat_accel = 0.0
		if moor_t >= 1.0:
			_arrive_at(_moor_site)
		return
	if sea_anchored:
		# riding to her anchor: the way comes off and she stays put
		throttle = 0
		boat_speed = move_toward(boat_speed, 0.0, BOAT_ACCEL * 2.0 * delta)
		_yaw_rate = lerpf(_yaw_rate, 0.0, 1.0 - exp(-delta))
		_slide *= exp(-delta)
		_boat_accel = 0.0
		boat_yaw = wrapf(boat_yaw + _yaw_rate * delta, -PI, PI)
		boat_pos += Vector2(sin(boat_yaw), cos(boat_yaw)) * boat_speed * delta
		return
	if _autopilot >= 0:
		_ap_dt = delta
		if _backing > 0.0:
			_backing -= delta
			throttle = -1
			rudder = 0.0
		else:
			_steer_autopilot()
	var tune := engine_mult()
	var target: float = THROTTLE_SPEEDS[throttle + 1] * tune
	if Settings.dev_mode():
		fuel = fuel_max()
	if fuel > 0.0:
		if VESSELS.has(vessel):
			fuel = maxf(fuel - (absf(boat_speed) * float(VESSELS[vessel]["per_m"]) + 0.002) * delta, 0.0)
		else:
			# a tuned engine burns faster but covers the miles quicker
			fuel = maxf(fuel - float(FUEL_BURN[throttle + 1]) * tune * delta, 0.0)
		_check_fuel_warnings()
	else:
		target = SAIL_SPEED if throttle > 0 else 0.0  # the tarp sail only goes forwards
	var speed_was := boat_speed
	boat_speed = move_toward(boat_speed, target, BOAT_ACCEL * sqrt(tune) * delta)
	_boat_accel = lerpf(_boat_accel, (boat_speed - speed_was) / maxf(delta, 0.0001), 1.0 - exp(-delta * 3.0))
	# she answers the helm better with way on, but can still pivot slowly
	var bite := clampf(absf(boat_speed) / 4.0, 0.35, 1.0) * (-1.0 if boat_speed < -0.2 else 1.0)
	# a barge has a lot of weight to swing: the turn builds and dies away
	# rather than starting and stopping with the wheel
	_yaw_rate = lerpf(_yaw_rate, -rudder * TURN_RATE * bite, 1.0 - exp(-delta / YAW_LAG))
	var heading_was := Vector2(sin(boat_yaw), cos(boat_yaw))
	var yaw_was := boat_yaw
	boat_yaw = wrapf(boat_yaw + _yaw_rate * delta, -PI, PI)
	var ahead := Vector2(sin(boat_yaw), cos(boat_yaw))
	var abeam := Vector2(ahead.y, -ahead.x)
	# and she keeps sliding the way she was going for a moment, bows swung
	# into the turn before the hull follows
	_slide = (_slide + heading_was.dot(abeam) * boat_speed) * exp(-delta / SLIDE_SECONDS)
	var next := boat_pos + (ahead * boat_speed + abeam * _slide) * delta
	var near := Sites.nearest(next)
	if next.length() > Sites.SEA_RADIUS:
		boat_yaw = yaw_was
		boat_speed = 0.0
		_yaw_rate = 0.0
		_slide = 0.0
		throttle = 0
		if Time.get_ticks_msec() - _last_aground_ms > 3000:
			_last_aground_ms = Time.get_ticks_msec()
			_toast.rpc("That's the edge of the chart. Here be sea monsters. Turn her round!")
		return
	var vel := (next - boat_pos) / maxf(delta, 0.0001)
	var way_was := boat_speed
	var struck := Vector3.ZERO
	var struck_n := Vector2.ZERO
	# shove her back out of whatever she's run into, and take away the way
	# she had on into it: she stops dead hitting it square, scrapes along it
	# hitting it glancing
	for k in 3:
		var hit := _hull_push(next, boat_yaw)
		var push: Vector2 = hit[0]
		if push == Vector2.ZERO:
			break
		next += push
		var n := push.normalized()
		var into := vel.dot(n)
		if into < 0.0:
			vel -= n * into
			if struck == Vector3.ZERO:
				var l: Vector2 = hit[1]
				struck = Vector3(l.x, DECK_Y, l.y)
				struck_n = n
	if struck != Vector3.ZERO:
		var ahead_now := Vector2(sin(boat_yaw), cos(boat_yaw))
		boat_speed = vel.dot(ahead_now)
		_slide = vel.dot(Vector2(ahead_now.y, -ahead_now.x))
		_yaw_rate *= 0.5
		var lost := way_was - boat_speed
		if absf(lost) > 0.4:
			hull_impact.emit(lost, struck)
		if absf(lost) > 1.0:
			throttle = 0
			if _autopilot >= 0:
				# the autopilot backs off and has another go
				_backing = 3.0
			if Time.get_ticks_msec() - _last_aground_ms > 3000:
				_last_aground_ms = Time.get_ticks_msec()
				_toast.rpc("%s %s" % ["CRUNCH!" if _hit_buoy else "AGROUND!", "Brace!" if absf(lost) > 2.0 else "Gently does it."])
				_fx.rpc("aground", struck)
	boat_pos = next
	sail_to = near


## Host only. Simple autopilot: line up a little to seaward of the spot, run
## in slowly and anchor, going round any land in the way.
func _steer_autopilot() -> void:
	var anchor := Sites.sea_pos(_autopilot)
	var local := boat_pos - anchor
	# not getting any closer (wrecks in the way): close in, let go and warp
	# the last bit in on the chain, or back off and come at it again
	var dist := local.length()
	if dist < _ap_best - 2.0:
		_ap_best = dist
		_ap_stall = 0.0
	else:
		_ap_stall += _ap_dt
	if _ap_stall > 6.0:
		_ap_stall = 0.0
		_ap_best = dist
		if dist > 90.0:
			# boxed in among the wrecks: the pilot knows the channel through
			# them, so for a little while she threads past instead of hitting
			_ap_ghost_t = 8.0
		else:
			dist = 0.0
	if dist <= 40.0:
		throttle = 0
		rudder = 0.0
		if absf(boat_speed) <= ANCHOR_MAX_SPEED or dist == 0.0:
			_start_mooring(_autopilot)
		return
	var aim := anchor
	if local.y > -50.0 and absf(local.x) > 20.0:
		aim = anchor + Vector2(0.0, -70.0)
	if _ap_ghost_t > 0.0:
		_ap_ghost_t -= _ap_dt
	var blocker := _land_between(boat_pos, aim)
	if blocker >= 0:
		aim = _round_land(blocker, boat_pos, aim)
	var to := aim - boat_pos
	var want := atan2(to.x, to.y)
	var err := wrapf(want - boat_yaw, -PI, PI)
	rudder = clampf(-err * 2.0 + _dodge_rudder(), -1.0, 1.0)
	dist = local.length()
	var full := THROTTLE_SPEEDS.size() - 2
	throttle = full if dist > 160.0 and absf(err) < 0.8 else (2 if dist > 70.0 else 1)
	if absf(err) > 1.6:
		throttle = 1
	if absf(err) > 2.2 and _dodge_rudder() != 0.0:
		# pointing the wrong way with wrecks ahead: back her round instead
		# (going astern the rudder swings her the other way)
		throttle = -1
		rudder = clampf(err * 2.0, -1.0, 1.0)


## The first spot whose land lies across the straight line a to b, or -1.
func _land_between(a: Vector2, b: Vector2) -> int:
	var n := maxi(8, int(a.distance_to(b) / 8.0))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		for id in Sites.count():
			if Sites.on_land(id, p):
				return id
	return -1


## A corner of that spot's land (with sea room) to steer for on the way to b.
func _round_land(id: int, from: Vector2, to: Vector2) -> Vector2:
	var o := Sites.sea_pos(id)
	var box := Sites.land_box(id)
	var lo := box.position - Vector2(55.0, 55.0)
	var hi := box.end + Vector2(55.0, 55.0)
	var best := to
	var best_cost := INF
	for c in [Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(lo.x, hi.y), Vector2(hi.x, hi.y)]:
		var corner: Vector2 = o + c
		if from.distance_to(corner) < 20.0:
			continue
		var cost := from.distance_to(corner) + corner.distance_to(to)
		if _land_between(from, corner) >= 0:
			cost += 5000.0
		if cost < best_cost:
			best_cost = cost
			best = corner
	return best


func fuel_max() -> float:
	if vessel != VESSEL_BARGE:
		return float(VESSELS[vessel]["tank"]) if VESSELS.has(vessel) else 0.0
	return float(Upgrades.value("tank", int(upgrades.get("tank", 0))))


## Host only. Warns the whole crew as the tank runs down.
func _check_fuel_warnings() -> void:
	var frac := fuel / maxf(fuel_max(), 1.0)
	if fuel <= 0.0 and _fuel_warned < 3:
		_fuel_warned = 3
		_banner.rpc("OUT OF FUEL", "Tarp sail's up. Crawl home, or radio the tug [R] for %s" % UIKit.cash(tow_fee()))
		_toast.rpc("The engine coughs and dies. Somebody rigged a tarp on the boom: we're sailing at a walking pace now.")
		bark(0, "no_fuel", 1.0, true)
		_fx.rpc("sputter", WHEEL_POS)
	elif frac < 0.1 and _fuel_warned < 2:
		_fuel_warned = 2
		_toast.rpc("Fuel's nearly gone (%d L)! Head for the dock or we'll be rowing." % int(fuel))
		_fx.rpc("sputter", WHEEL_POS)
	elif frac < 0.25 and _fuel_warned < 1:
		_fuel_warned = 1
		_toast.rpc("Quarter tank left (%d L). Keep an eye on the gauge." % int(fuel))


func tow_fee() -> int:
	var d := boat_pos.distance_to(Sites.sea_pos(Sites.DOCK))
	return int(round(TOW_BASE + d * TOW_PER_M))


## Host only. Fills the tank at the dock as far as the crew can pay, and
## tops a broke crew up to enough to get going for nothing.
func _refuel(who: String) -> void:
	var want := fuel_max() - fuel
	if want < 0.5:
		return
	var afford := minf(want, floorf(money / FUEL_PRICE))
	var cost := int(ceil(afford * FUEL_PRICE))
	money -= cost
	fuel += afford
	_fuel_warned = 0
	var free_fill := minf(FREE_FUEL, fuel_max())
	if fuel < free_fill:
		var gift := free_fill - fuel
		fuel = free_fill
		_toast.rpc("The dockhand took pity and slung in %d L for free. \"Don't make a habit of it.\"" % int(gift))
	if afford > 0.5:
		_toast.rpc("%s filled her up: %d L of diesel for %s." % [who, int(afford), UIKit.cash(cost)])
		_fx.rpc("buy", WHEEL_POS)


@rpc("any_peer", "call_local", "reliable")
func request_tow() -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if id != helm_id:
		return
	if not sailing() or moor_t >= 0.0:
		return
	if fuel > 0.5:
		_private_toast.rpc_id(id, "The tug skipper laughs down the radio. \"You've got fuel, mate. Use it.\"")
		return
	var fee := tow_fee()
	var paid := mini(fee, money)
	money -= paid
	var note := "" if paid == fee else " That's all we had, and he still grumbled."
	_banner.rpc("TOWED HOME", "The harbour tug charged %s.%s" % [UIKit.cash(paid), note])
	_toast.rpc("%s radioed the tug. %s, gone, just like that." % [Net.player_name(id), UIKit.cash(paid)])
	_fx.rpc("horn", Vector3.ZERO)
	_arrive_at(Sites.DOCK)


## Host only. Can she be left on the mud right where she's floating?
## "" if so, otherwise what's stopping her.
func _settle_block_reason() -> String:
	if moor_t >= 0.0:
		return "Hold on, she's still coming round."
	var near := Sites.nearest(boat_pos)
	var local := boat_pos - Sites.sea_pos(near)
	if Sites.is_dock(near):
		return "Not in the harbour! Sail out to a salvage spot, or [X] at the quay to tie up."
	if Sites.is_area(near):
		return "No mud to settle on out here. %s" % _area_hint(near)
	if absf(local.x) > SETTLE_AREA.x or local.y < -SETTLE_AREA.y or local.y > SETTLE_AREA.y:
		return "Too deep here: the tide won't leave her on the mud. Bring her in over the flats at %s (%d m off)." % [Sites.site_name(near), int(local.length())]
	if not Sites.unlocked(near, hauls):
		return "We can't work %s yet: %s." % [Sites.site_name(near), Sites.gate_reason(near, hauls)]
	if absf(boat_speed) > ANCHOR_MAX_SPEED:
		return "She's still making way! Slow her right down [S] and then ring it."
	if crane.attached != null:
		return "Unhook the crane first."
	return ""


## Host only. The sea's going out from under her: she stops where she is and
## the spot's flats are laid out round her.
func _settle_here() -> void:
	throttle = 0
	_autopilot = -1
	rudder = 0.0
	_arrive_at(Sites.nearest(boat_pos), true)


## Site space (the spot's own layout, its anchorage at the origin) to the
## scene, with the barge sat where she is. Leaves out the swell.
func _site_to_world() -> Transform3D:
	var here := Sites.sea_pos(site)
	var boat := Transform3D(Basis(Vector3.UP, boat_yaw), Vector3(boat_pos.x, 0.0, boat_pos.y))
	return boat.affine_inverse() * Transform3D(Basis(), Vector3(here.x, 0.0, here.y))


func _arrive_at(id: int, keep_pose := false) -> void:
	sea_anchored = false
	if Sites.is_dock(id):
		_sell_cargo.call_deferred()
		_sell_off_small_boat.call_deferred()
	if crane.cable_gone and Sites.is_dock(id):
		var fee := _charge(_repair_fee("crane", CABLE_REPAIR_FRAC, CABLE_REPAIR_MIN))
		_spare_reel_due = false
		crane.cable_fitted()
		_cable_back.rpc()
		_toast.rpc("The dock reeved a new crane cable%s." % (": -%s" % UIKit.cash(fee) if fee > 0 else ", on tick"))
	site = id
	sail_to = -1
	moor_t = -1.0
	if not keep_pose:
		boat_pos = Sites.sea_pos(id) + Vector2(dock_offset() if Sites.has_quay(id) else 0.0, 0.0)
		boat_yaw = 0.0
	boat_speed = 0.0
	throttle = 0
	_autopilot = -1
	if course_to == id:
		course_to = -1
	if scenery.site != site:
		scenery.build_site(site)
	var waiting: Array = _site_salvage.get(str(site), [])
	_site_salvage.erase(str(site))
	var slot := 0
	for d in waiting:
		while slot < salvage.size() and salvage[slot].active:
			slot += 1
		if slot >= salvage.size():
			break
		if d.has("spot"):
			var xf := _site_to_world() * Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0.0))), Vector3(float(d["spot"][0]), 0.0, float(d["spot"][1])))
			var at := Vector3(xf.origin.x, 0.0, xf.origin.z)
			if _under_barge(at, SalvageScript.KINDS[str(d["kind"])]["size"]):
				continue  # she's settled right on top of it
			salvage[slot].set_kind(str(d["kind"]))
			_bury(salvage[slot], at, xf.basis.get_euler().y)
		else:
			_salvage_from_dict(salvage[slot], _dict_from_site(d))
	_refresh_salvage()
	_fx.rpc("horn", Vector3.ZERO)
	var info := Sites.get_site(site)
	var sub := str(info["blurb"])
	if not waiting.is_empty():
		sub = "Your half-dug salvage is right where you left it."
	var title := "SETTLING ON THE MUD" if keep_pose else "DROPPED ANCHOR"
	if Sites.has_quay(site) and not Sites.is_dock(site):
		title = "TIED UP"
	_banner.rpc(title, "%s. %s" % [info["name"], sub])
	if Sites.is_area(site):
		_arrive_at_area()
	elif Sites.is_dock(site):
		_refuel("The dockhand")
		_toast.rpc("Tied up at the dock. Lower the ramp with the lever by the gangway and go shopping!" if vessel == VESSEL_BARGE else "Tied up at the quay. Step ashore and go shopping!")
	elif not keep_pose:
		_toast.rpc("Stopped at %s. Lower the ramp and ring the bell when you're ready." % info["name"])
	save_now(false)


## Where the barge is drawn this frame. The host has the real state; clients
## run it forward from the last snapshot and ease towards it.
func _update_boat_visual(delta: float) -> void:
	if multiplayer.is_server():
		_vis_pos = boat_pos
		_vis_yaw = boat_yaw
	else:
		var age := (Time.get_ticks_msec() - _net_boat_ms) / 1000.0
		var guess := _net_boat_pos + Vector2(sin(_net_boat_yaw), cos(_net_boat_yaw)) * boat_speed * minf(age, 0.5)
		var k := 1.0 - exp(-8.0 * delta)
		if _vis_pos.distance_to(guess) > 30.0:
			_vis_pos = guess
		else:
			_vis_pos = _vis_pos.lerp(guess, k)
		_vis_yaw = lerp_angle(_vis_yaw, _net_boat_yaw, k)
	var built: int = scenery.site
	if sailing():
		# rebuild the scenery once we're clearly nearer another spot
		var near := Sites.nearest(_vis_pos)
		if near != built and _vis_pos.distance_to(Sites.sea_pos(near)) + 40.0 < _vis_pos.distance_to(Sites.sea_pos(built)):
			scenery.build_site(near)
			if multiplayer.is_server():
				_seed_site(near)
	elif built != site:
		scenery.build_site(site)
	scenery.marked = course_to
	# the barge's mooring lines only while she's alongside the quay
	scenery.show_moor_lines(vessel == VESSEL_BARGE and not sailing() and Sites.is_dock(site))
	if not multiplayer.is_server():
		attitude = attitude.lerp(_net_attitude, 1.0 - exp(-10.0 * delta))
	var amp := sea_amp()
	scenery.set_sea(sea_time, amp, attitude,
		float(throttle) / float(THROTTLE_SPEEDS.size() - 2) if sailing() and fuel > 0.0 else 0.0, tide_lift())
	scenery.set_boat(_vis_pos, _vis_yaw, boat_speed, sailing() and moor_t < 0.0 and not sea_anchored, _water_level, delta)
	crane.list_deg = load_list
	_tide_water.transform = scenery.rock * Transform3D(Basis(), Vector3(0.0, _water_level, -20.0))
	if _far_sea != null:
		# level with whichever water it carries on from
		var far_y: float = scenery.SEA_FLOOR if _low_sea_showing() else _water_level
		_far_sea.transform = scenery.rock * Transform3D(Basis(), Vector3(0.0, far_y - 0.03, -20.0))
	_wheel.get_node("Wheel").rotation.z = lerpf(_wheel.get_node("Wheel").rotation.z, rudder * 2.6, 1.0 - exp(-4.0 * delta))
	# the fishing boat's own little wheel on its console turns too
	if _small_boat != null:
		var hw := _small_boat.find_child("HelmWheel", true, false) as Node3D
		if hw != null:
			hw.rotation.z = lerpf(hw.rotation.z, rudder * 2.6, 1.0 - exp(-4.0 * delta))


## A round dial gauge: E to F, a red band low down, a needle and a readout.
## Faces local +z; `yaw` turns it to face its spot.
func _build_fuel_gauge(pos: Vector3, yaw: float, r: float) -> Node3D:
	var g := Node3D.new()
	g.name = "FuelGauge"
	g.position = pos
	g.rotation.y = yaw
	add_child(g)
	var brass := Build.mat(Color(0.82, 0.62, 0.28), 0.3, 0.9)
	if r > 0.25:
		# the big one stands up on the wheelhouse roof on a painted board
		var board := Build.box_mesh(Vector3(r * 2.7, r * 2.7, 0.06), Color(0.12, 0.25, 0.55))
		board.material_override = Build.mat(Color(0.12, 0.25, 0.55), 0.7, 0.0, Build.Pattern.WOOD)
		board.position = Vector3(0, 0, -0.06)
		g.add_child(board)
		for sx in [-1.0, 1.0]:
			var leg := Build.box_mesh(Vector3(0.07, 0.22, 0.07), Color(0.2, 0.2, 0.2))
			leg.position = Vector3(sx * r * 0.9, -r * 1.35 - 0.06, -0.08)
			g.add_child(leg)
	var bezel := Build.cylinder_mesh(r * 1.15, r * 0.25, Color.WHITE, 28)
	bezel.material_override = brass
	bezel.rotation.x = PI / 2
	g.add_child(bezel)
	var face := Build.cylinder_mesh(r, r * 0.26, Color(0.96, 0.94, 0.86), 28)
	face.rotation.x = PI / 2
	face.position.z = 0.006
	g.add_child(face)
	# ticks round 270 degrees, the low quarter in red
	for k in 11:
		var a := lerpf(-2.35, 2.35, k / 10.0)
		var tick := Build.box_mesh(Vector3(r * 0.04, r * (0.2 if k % 5 == 0 else 0.12), 0.01), Color(0.75, 0.1, 0.08) if k < 3 else Color(0.1, 0.08, 0.06))
		tick.rotation.z = -a
		tick.position = Vector3(sin(a), cos(a), 0) * r * 0.78 + Vector3(0, 0, r * 0.14)
		g.add_child(tick)
	for e in [["E", -2.35], ["F", 2.35]]:
		var l := Label3D.new()
		l.text = e[0]
		l.font = UIKit.heading_font()
		l.font_size = 64
		l.outline_size = 0
		l.modulate = Color(0.1, 0.08, 0.06)
		l.pixel_size = r * 0.0028
		var ea: float = e[1]
		l.position = Vector3(sin(ea), cos(ea), 0) * r * 0.55 + Vector3(0, 0, r * 0.15 + 0.006)
		g.add_child(l)
	var title := Label3D.new()
	title.name = "Readout"
	title.font = UIKit.heading_font()
	title.font_size = 64
	title.outline_size = 0
	title.modulate = Color(0.1, 0.08, 0.06)
	title.pixel_size = r * 0.0019
	title.position = Vector3(0, -r * 0.68, r * 0.15 + 0.006)  # clear of the E and F
	title.text = "FUEL"
	g.add_child(title)
	var pivot := Node3D.new()
	pivot.name = "Needle"
	pivot.position.z = r * 0.16
	g.add_child(pivot)
	var needle := Build.box_mesh(Vector3(r * 0.06, r * 0.72, 0.01), Color(0.8, 0.1, 0.08))
	needle.position.y = r * 0.3
	pivot.add_child(needle)
	var hub := Build.cylinder_mesh(r * 0.09, 0.02, Color.WHITE, 12)
	hub.material_override = brass
	hub.rotation.x = PI / 2
	hub.position.z = r * 0.16
	g.add_child(hub)
	var glass := Build.cylinder_mesh(r * 1.02, 0.01, Color.WHITE, 28)
	glass.material_override = Build.glass(Color(0.85, 0.92, 1.0, 0.15))
	glass.rotation.x = PI / 2
	glass.position.z = r * 0.2 + 0.008
	g.add_child(glass)
	return g


func _update_fuel_gauges(delta: float) -> void:
	var frac := clampf(fuel / maxf(fuel_max(), 1.0), 0.0, 1.0)
	var low := frac < 0.25
	for g in _fuel_gauges:
		var pivot := g.get_node("Needle") as Node3D
		var want := -lerpf(-2.35, 2.35, frac)
		# a little shiver from the engine while she's running
		if sailing() and fuel > 0.0:
			want += sin(Time.get_ticks_msec() * 0.03) * 0.015
		pivot.rotation.z = lerp_angle(pivot.rotation.z, want, 1.0 - exp(-4.0 * delta))
		var readout := g.get_node("Readout") as Label3D
		readout.text = "FUEL %d L" % int(fuel)
		readout.modulate = Color(0.8, 0.1, 0.05) if low and int(Time.get_ticks_msec() / 400) % 2 == 0 else Color(0.1, 0.08, 0.06)


## Compass bearing (degrees, 0 = north) of a direction on the sea.
static func bearing_deg(dir: Vector2) -> int:
	return int(round(fposmod(rad_to_deg(atan2(dir.x, -dir.y)), 360.0)))


## What the helm card shows (see HUD.set_helm): kept short, one thing a line.
func helm_state() -> Dictionary:
	var heading := bearing_deg(Vector2(sin(_vis_yaw), cos(_vis_yaw)))
	var knots := absf(boat_speed) * 1.944
	var telegraph: String = THROTTLE_NAMES[throttle + 1]
	if fuel <= 0.0 and sailing():
		telegraph = "TARP SAIL" if throttle > 0 else "BECALMED"
	if sea_anchored:
		telegraph = "AT ANCHOR"
	var info := PackedStringArray()
	var fuel_line := "Fuel %d / %d L" % [int(fuel), int(fuel_max())]
	if sea_amp() > 0.02:
		fuel_line += "   ·   %s, %.1f m swell" % [sea_name(), sea_amp() * 2.0]
	info.append(fuel_line)
	var state := {
		"order": telegraph,
		"speed": "%.0f kn   %03d°" % [knots, heading],
		"info": info,
		"keys": "[A][D] steer [W][S] speed [X] anchor [M] chart [F] view [E] leave",
		"layout": {
			"cluster": {"W": "Ahead", "S": "Astern", "A": "Port", "D": "Stbd"},
			"extra": [["X", "Anchor"]] if fuel > 0.0 or not sailing() else [["X", "Anchor"], ["R", "Call the tug"]],
			"secondary": [["M", "Chart"], ["F", "Outside view"], ["E", "Leave"]],
			"shift": 90.0,
		},
	}
	# the same again as numbers and pictures, for the helm's instruments
	state["throttle"] = throttle
	state["knots"] = knots
	state["heading"] = float(heading)
	state["fuel"] = fuel
	state["fuel_max"] = fuel_max()
	state["swell"] = sea_amp() * 2.0 if sea_amp() > 0.02 else 0.0
	if fuel <= 0.0 and sailing():
		state["alert"] = "Out of fuel: [W] sail slowly or [R] call the tug (%s)" % UIKit.cash(tow_fee())
		state["alert_chip"] = {"icon": "fuel", "bad": true, "text": "Out of fuel   ·   tug " + UIKit.cash(tow_fee())}
	if not sailing():
		var why := sail_block_reason()
		state["course"] = why if not why.is_empty() else "Moored at %s. [W] to cast off." % Sites.site_name(site)
		state["status"] = Sites.site_name(site)
		state["status_icon"] = "anchor"
		if tide_state != "high":
			state["alert_chip"] = {"icon": "wave", "text": "Tide's out: sail at high tide"}
		elif crane.attached != null:
			state["alert_chip"] = {"icon": "hook", "bad": true, "text": "Unhook the crane first"}
		else:
			state["alert_chip"] = {"icon": "anchor", "keys": [["W", "Cast off"]]}
		return state
	if moor_t >= 0.0:
		state["course"] = "Dropping anchor..."
		state["status"] = "Dropping anchor"
		state["status_icon"] = "anchor"
		return state
	var target := course_to if course_to >= 0 else Sites.nearest(_vis_pos)
	var to := Sites.sea_pos(target) - _vis_pos
	var dist := int(to.length())
	var rel := wrapi(bearing_deg(to) - heading, -180, 180)
	var steer := "dead ahead" if absi(rel) < 8 else ("%d° stbd" % rel if rel > 0 else "%d° port" % -rel)
	var mark := "To" if course_to >= 0 else "Nearest:"
	state["course"] = "%s %s  ·  %d m  ·  %s" % [mark, Sites.site_name(target), dist, steer]
	state["target"] = {"name": Sites.site_name(target), "dist": dist, "rel": rel, "to": course_to >= 0}
	var near := Sites.nearest(_vis_pos)
	var near_local := _vis_pos - Sites.sea_pos(near)
	if Sites.is_dock(near) and near_local.length() <= Sites.ANCHOR_RADIUS:
		state["alert"] = "At the quay! " + ("[X] tie up" if absf(boat_speed) <= ANCHOR_MAX_SPEED else "Slow down [S] to tie up")
		state["alert_chip"] = {"icon": "anchor", "keys": [["X", "Tie up"]]} if absf(boat_speed) <= ANCHOR_MAX_SPEED \
			else {"icon": "anchor", "text": "At the quay", "keys": [["S", "Slow down"]]}
	elif Sites.is_area(near) and near_local.length() <= Sites.ANCHOR_RADIUS:
		var verb := "tie up at the jetty" if Sites.has_quay(near) else "drop anchor"
		state["alert"] = "%s! " % Sites.site_name(near) + ("[X] %s" % verb if absf(boat_speed) <= ANCHOR_MAX_SPEED else "Slow down [S] to %s" % verb)
		state["alert_chip"] = {"icon": "anchor", "keys": [["X", "Tie up" if Sites.has_quay(near) else "Drop anchor"]]} if absf(boat_speed) <= ANCHOR_MAX_SPEED \
			else {"icon": "anchor", "text": Sites.site_name(near), "keys": [["S", "Slow down"]]}
	elif not Sites.is_dock(near) and absf(near_local.x) <= SETTLE_AREA.x and absf(near_local.y) <= SETTLE_AREA.y:
		state["alert"] = "Over the flats! " + ("Ring the tide bell to settle here" if absf(boat_speed) <= ANCHOR_MAX_SPEED else "Slow down [S], then ring the tide bell")
		state["alert_chip"] = {"icon": "bell", "text": "Ring the bell to settle here"} if absf(boat_speed) <= ANCHOR_MAX_SPEED \
			else {"icon": "bell", "text": "Over the flats", "keys": [["S", "Slow down"]]}
	elif _autopilot >= 0:
		state["alert"] = "Autopilot engaged"
		state["alert_chip"] = {"icon": "check", "text": "Autopilot"}
	return state


## Salvage left out at a spot is kept in the spot's own space, so it's still
## in the same place in the mud wherever she settles next time.
func _dict_to_site(d: Dictionary) -> Dictionary:
	return _move_dict(d, _site_to_world().affine_inverse())


func _dict_from_site(d: Dictionary) -> Dictionary:
	return _move_dict(d, _site_to_world())


static func _move_dict(d: Dictionary, by: Transform3D) -> Dictionary:
	var out := d.duplicate()
	var p: Array = d.get("pos", [0, 0, -13])
	var r: Array = d.get("rot", [0, 0, 0, 1])
	var xf := by * Transform3D(Basis(Quaternion(float(r[0]), float(r[1]), float(r[2]), float(r[3])).normalized()),
		Vector3(float(p[0]), float(p[1]), float(p[2])))
	var q := xf.basis.get_rotation_quaternion()
	out["pos"] = [xf.origin.x, xf.origin.y, xf.origin.z]
	out["rot"] = [q.x, q.y, q.z, q.w]
	return out


func _salvage_to_dict(s: SalvageScript) -> Dictionary:
	var xf := s.global_transform
	if not on_deck(xf.origin):
		# out on the seabed: kept as it lies there, not as it looks from a
		# barge that's riding the swell
		xf = seabed_frame().affine_inverse() * xf
	var q := xf.basis.get_rotation_quaternion()
	return {
		"kind": s.kind,
		"pos": [xf.origin.x, xf.origin.y, xf.origin.z],
		"rot": [q.x, q.y, q.z, q.w],
		"dig": s.dig,
		"mask": s.exposed_mask,
		"buried": s.buried,
		"slop": s.slop_kg,
	}


func _salvage_from_dict(s: SalvageScript, d: Dictionary) -> void:
	s.set_kind(str(d.get("kind", "car")))
	var p: Array = d.get("pos", [0, 0, -13])
	var r: Array = d.get("rot", [0, 0, 0, 1])
	s.set_active(true)
	s.global_transform = Transform3D(
		Basis(Quaternion(float(r[0]), float(r[1]), float(r[2]), float(r[3])).normalized()),
		Vector3(float(p[0]), float(p[1]), float(p[2])))
	s.buried = bool(d.get("buried", true))
	s.preset_dig(float(d.get("dig", 0.0)), int(d.get("mask", -1)))
	s.slop_kg = 0.0 if s.buried else float(d.get("slop", 0.0))
	s.weigh(s.dry_mass + s.slop_kg)
	s.freeze = s.buried
	if not on_deck(s.global_position):
		_update_water()
		s.global_transform = seabed_frame() * s.global_transform
	s.linear_velocity = Vector3.ZERO
	s.angular_velocity = Vector3.ZERO
	s.pin_here()
	s.refresh_visuals()


# --- Saving ---------------------------------------------------------------------------

func get_save_data() -> Dictionary:
	var items: Array = []
	for i in salvage.size():
		var s := salvage[i]
		if not s.active or _delivering.has(i):
			items.append({})
			continue
		var d := _salvage_to_dict(s)
		if _cargo.has(i):
			d["cargo"] = int(_cargo[i])
		items.append(d)
	return {
		"money": money,
		"prices": PRICE_ERA,
		"hauls": hauls,
		"finds_stashed": finds_stashed,
		"whales_saved": whales_saved,
		"has_shotgun": has_shotgun,
		"shells": shells,
		"fuel": fuel,
		"curios": curios,
		"ledger": ledger,
		"landmarks": landmarks_landed,
		"key_spots": key_spots,
		"curio_spots": curio_spots,
		"town": town_funds,
		"rung": saltmere_rung,
		"storm_season": storm_season,
		"best_whale_streak": best_whale_streak,
		"whale_streak": whale_streak,
		"metal_hauls": _metal_hauls,
		"tide_number": tide_number,
		"upgrades": upgrades,
		"broken_slings": broken_slings,
		"spare_slings": spare_slings,
		"spare_cables": spare_cables,
		"cable_gone": crane.cable_gone,
		"crane": {"yaw": crane.yaw, "boom": crane.boom_length, "rope": crane.rope_length},
		"salvage": items,
		"site": sail_to if sailing() else site,
		"rest": [] if sailing() else [boat_pos.x - Sites.sea_pos(site).x, boat_pos.y - Sites.sea_pos(site).y, boat_yaw],
		"site_salvage": _site_salvage,
	}


## Host only. Writes to the current save, if this session has one.
func save_now(announce: bool) -> void:
	if not multiplayer.is_server() or Saves.current_id.is_empty():
		return
	var ok := Saves.write_world(Saves.current_id, get_save_data(), playtime)
	if not ok:
		hud.toast("Couldn't save the game! Check your disk space.")
	elif announce:
		hud.toast("Game saved.")


## Returns true if there was a world to load.
func _load_from_save() -> bool:
	var data := Saves.read(Saves.current_id)
	if data.is_empty():
		return false
	var meta: Dictionary = data.get("meta", {})
	playtime = float(meta.get("playtime", 0.0))
	var w: Dictionary = data.get("world", {})
	if w.is_empty():
		return false
	money = int(w.get("money", 0))
	# barges saved before prices went up keep the same buying power
	if int(w.get("prices", 1)) < PRICE_ERA:
		money *= 10
	hauls = int(w.get("hauls", 0))
	finds_stashed = int(w.get("finds_stashed", 0))
	whales_saved = int(w.get("whales_saved", 0))
	has_shotgun = bool(w.get("has_shotgun", false))
	shells = int(w.get("shells", SHELLS_START if has_shotgun else 0))
	# only the rare ones count as curios (older saves counted every kind)
	curios = Array(w.get("curios", [])).filter(func(k: Variant) -> bool: return FindsScript.is_curio(str(k)))
	curio_spots = {}
	var saved_curios: Dictionary = w.get("curio_spots", {})
	for k in saved_curios:
		var d: Dictionary = saved_curios[k]
		curio_spots[str(k)] = {"site": int(d.get("site", 0)), "x": float(d.get("x", 0.0)), "z": float(d.get("z", -20.0))}
	ledger = []
	for n in w.get("ledger", []):
		ledger.append(int(n))
	landmarks_landed = []
	for k in w.get("landmarks", []):
		landmarks_landed.append(str(k))
		# each is only raised once, so never leave its page behind if the crew
		# quit before it was handed over
		var page := Story.haul_page(0, str(k), ledger)
		if page > 0:
			ledger.append(page)
	ledger.sort()
	key_spots = {}
	var saved_spots: Dictionary = w.get("key_spots", {})
	for k in saved_spots:
		var d: Dictionary = saved_spots[k]
		key_spots[str(k)] = {"site": int(d.get("site", 0)), "x": float(d.get("x", 0.0)), "z": float(d.get("z", -15.0)),
			"yaw": float(d.get("yaw", 0.0)), "found": bool(d.get("found", false))}
	_key_marks_list = _key_mark_list()
	_marks_site = -2
	saltmere_rung = bool(w.get("rung", false))
	storm_season = bool(w.get("storm_season", false))
	best_whale_streak = int(w.get("best_whale_streak", 0))
	whale_streak = int(w.get("whale_streak", 0))
	town_funds = {}
	var saved_town: Dictionary = w.get("town", {})
	for k in saved_town:
		town_funds[str(k)] = int(saved_town[k])
	_apply_town()
	_sync_site_progress()
	_open_spots = _spots_open_now()
	_metal_hauls = int(w.get("metal_hauls", 0))
	stash_crate.set_total(finds_stashed)
	tide_number = int(w.get("tide_number", 0))
	var saved_upgrades: Dictionary = w.get("upgrades", {})
	upgrades = {}
	for k in saved_upgrades.keys():
		upgrades[str(k)] = int(saved_upgrades[k])
	if not upgrades.has("boat"):
		upgrades["boat"] = VESSEL_BARGE  # saved before there were smaller boats
	broken_slings = maxi(int(w.get("broken_slings", 0)), 0)
	spare_slings = maxi(int(w.get("spare_slings", 0)), 0)
	spare_cables = maxi(int(w.get("spare_cables", 0)), 0)
	if bool(w.get("cable_gone", false)):
		_spare_reel_due = spare_cables > 0
		_set_cable_gone.rpc(true)

	var c: Dictionary = w.get("crane", {})
	if not c.is_empty():
		crane.yaw = float(c.get("yaw", 0.0))
		crane.boom_length = float(c.get("boom", 8.0))
		crane.rope_length = float(c.get("rope", 5.0))
		crane.reset_hook()

	site = clampi(int(w.get("site", 0)), 0, Sites.count() - 1)
	scenery.build_site(site)
	boat_pos = Sites.sea_pos(site)
	boat_yaw = 0.0
	var rest: Array = w.get("rest", [])
	if Sites.has_quay(site) and not Sites.is_dock(site):
		boat_pos += Vector2(dock_offset(), 0.0)
	if rest.size() == 3 and not Sites.is_dock(site) and not Sites.is_area(site) and int(w.get("site", 0)) == site:
		var off := Vector2(float(rest[0]), float(rest[1]))
		if absf(off.x) <= SETTLE_AREA.x + 1.0 and absf(off.y) <= SETTLE_AREA.y + 1.0:
			boat_pos += off
			boat_yaw = float(rest[2])
	_vis_pos = boat_pos
	_boat_ready = true
	var saved_fuel := float(w.get("fuel", fuel_max()))
	if int(w.get("prices", 1)) < PRICE_ERA:
		saved_fuel *= 10.0
	fuel = clampf(saved_fuel, 0.0, fuel_max())
	_site_salvage = w.get("site_salvage", {})
	var items: Array = w.get("salvage", [])
	for i in mini(items.size(), salvage.size()):
		var d: Dictionary = items[i]
		if d.is_empty() or not d.has("pos"):
			continue
		_salvage_from_dict(salvage[i], d)
		if d.has("cargo"):
			_cargo[i] = int(d["cargo"])
			salvage[i].freeze = true
	_refresh_salvage()
	hud.toast("Welcome back to %s." % str(meta.get("name", "the barge")))
	return true


# --- Snapshot -------------------------------------------------------------------------

func _send_snapshot() -> void:
	var items: Array = []
	for s in salvage:
		items.append([s.kind, s.global_transform, s.dig, s.buried, s.active, s.rigged, s.slop_kg, s.exposed_mask])
	var attached_index := -1
	if crane.attached != null:
		attached_index = salvage.find(crane.attached as SalvageScript)
	var args := [
		crane.yaw, crane.boom_length, crane.rope_length, crane.hook.global_transform,
		items, attached_index, crane.operator_id, hook_holder, crane.tension_kg, crane.stalled,
		money, hauls, tide_state, tide_time_left, tide_total, tide_number,
		finds_stashed, drones_state(), whale.state(), whales_saved,
		health, has_shotgun, gun_holder, gulls.state(),
		site, sail_to, snappedf(crane.strain, 0.01), ramp_down, shells, curios,
		boat_pos, boat_yaw, boat_speed, throttle, helm_id, rudder, course_to, moor_t,
		fuel, excavator.state(), weather.state(),
		sea_time, sea_state, attitude, snappedf(load_list, 0.01), sea_anchored,
	]
	for id in Net.roster.keys():
		if id == 1:
			continue
		_snapshot.rpc_id(id, args)


@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(s: Array) -> void:
	crane.apply_snapshot(s[0], s[1], s[2])
	_net_hook_xf = s[3]
	var items: Array = s[4]
	for i in mini(items.size(), salvage.size()):
		var e: Array = items[i]
		var sv := salvage[i]
		if sv.kind != str(e[0]):
			sv.set_kind(str(e[0]))
		_net_salvage_xf[i] = e[1]
		sv.dig = e[2]
		sv.buried = e[3]
		sv.rigged = e[5]
		sv.slop_kg = e[6]
		sv.exposed_mask = e[7]
		var is_active: bool = e[4]
		if is_active != sv.active:
			sv.set_active(is_active)
			sv.global_transform = _net_salvage_xf[i]
		sv.refresh_visuals()
	var attached_index: int = s[5]
	var want: SalvageScript = null
	if attached_index >= 0 and attached_index < salvage.size():
		want = salvage[attached_index]
	if want != crane.attached:
		if crane.attached != null:
			crane.detach()
		if want != null:
			crane.attach(want)
	crane.operator_id = s[6]
	hook_holder = s[7]
	crane.tension_kg = s[8]
	crane.stalled = s[9]
	money = s[10]
	hauls = s[11]
	tide_state = s[12]
	tide_time_left = s[13]
	tide_total = s[14]
	tide_number = s[15]
	if s[16] != finds_stashed:
		finds_stashed = s[16]
		if stash_crate.total() == 0 or absi(stash_crate.total() - finds_stashed) > 12:
			stash_crate.set_total(finds_stashed)
	apply_drones_state(s[17])
	whale.apply_state(s[18])
	whales_saved = s[19]
	health = s[20]
	has_shotgun = s[21]
	gun_holder = s[22]
	gulls.apply_state(s[23])
	site = s[24]
	sail_to = s[25]
	crane.strain = s[26]
	ramp_down = s[27]
	shells = s[28]
	curios = s[29]
	_net_boat_pos = s[30]
	_net_boat_yaw = s[31]
	_net_boat_ms = Time.get_ticks_msec()
	boat_pos = _net_boat_pos
	boat_yaw = _net_boat_yaw
	boat_speed = s[32]
	throttle = s[33]
	helm_id = s[34]
	rudder = s[35]
	course_to = s[36]
	moor_t = s[37]
	fuel = s[38]
	excavator.apply_state(s[39])
	weather.apply_state(s[40])
	if s.size() > 44:
		var sea_now: float = s[41]
		# our own clock runs between snapshots; only step it if it's strayed
		sea_time = sea_now if absf(sea_now - sea_time) > 0.25 else lerpf(sea_time, sea_now, 0.1)
		sea_state = s[42]
		_net_attitude = s[43]
		load_list = s[44]
	if s.size() > 45:
		sea_anchored = s[45]
	if not _boat_ready:
		_boat_ready = true
		_vis_pos = boat_pos
		_vis_yaw = boat_yaw
	if not _has_snapshot:
		_has_snapshot = true
		crane.hook.global_transform = _net_hook_xf
		for i in salvage.size():
			salvage[i].global_transform = _net_salvage_xf[i]
	if _shop != null and is_instance_valid(_shop):
		_shop.refresh(money, upgrades)


# --- Presentation (all peers) ---------------------------------------------------------

func _process(delta: float) -> void:
	_sync_site_progress()
	if scenery != null:
		_show_site_tells()
		_size_wake()
	if scenery != null and (scenery.site != _marks_site or _vis_pos.distance_to(_marks_pos) > 0.5):
		_marks_pos = _vis_pos
		_show_key_marks()
	if _curios_shown != curios.size():
		_refresh_curios()
	if not multiplayer.is_server() and _has_snapshot:
		var t := 1.0 - exp(-15.0 * delta)
		crane.hook.global_transform = crane.hook.global_transform.interpolate_with(_net_hook_xf, t)
		for i in salvage.size():
			if salvage[i].active:
				salvage[i].global_transform = salvage[i].global_transform.interpolate_with(_net_salvage_xf[i], t)
	if not _boat_ready:
		# until the host says otherwise, we're at anchor wherever we are
		boat_pos = Sites.sea_pos(site)
		boat_yaw = 0.0
		_net_boat_pos = boat_pos
		_net_boat_yaw = 0.0
		_vis_pos = boat_pos
		_boat_ready = multiplayer.is_server()
	_update_boat_visual(delta)
	_update_fuel_gauges(delta)
	_update_radio(delta)
	_animate_ramp(delta)
	_update_store()
	# finds at an island or dive spot, and the odd jobs on the quay, lie in
	# the spot's own space and stay put when the boat moves off
	var fixed: bool = at_area() or (scenery.site >= 0 and Sites.is_dock(scenery.site))
	finds.transform = scenery.world_root.transform if fixed else Transform3D.IDENTITY
	var rects := PackedVector4Array()
	var lid_info := PackedVector4Array()
	for sv in salvage:
		var l := sv.lid()
		if (l[0] as Vector4).z <= 0.0 or rects.size() >= 4:
			continue
		rects.append(l[0])
		lid_info.append(l[1])
	scenery.set_lids(rects, lid_info)
	_board_t -= delta
	if _board_t <= 0.0:
		_board_t = 1.0
		_refresh_price_tags()
	_local_pickups(delta)
	_update_hud()
	_update_heap()
	_update_audio(delta)
	for p in players_root.get_children():
		if p is PlayerScript:
			var ps := p as PlayerScript
			ps.set_gun(gun_holder == ps.peer_id)
			ps.set_health_fraction(float(health.get(ps.peer_id, MAX_HEALTH)) / MAX_HEALTH)
	_rack_gun.visible = has_shotgun and gun_holder == 0
	if whales_saved > 0:
		for p in players_root.get_children():
			if p is PlayerScript and not (p as PlayerScript).has_necklace():
				(p as PlayerScript).add_necklace()


func _update_heap() -> void:
	# the haul stays on deck as it really is now, so no stand-in pile
	heap.visible = false
	return
	@warning_ignore("unreachable_code")
	var target := hauls * HEAP_PER_HAUL
	if not _heap_ready:
		if multiplayer.is_server() or _has_snapshot:
			heap.set_count(target)
			_heap_ready = true
		return
	if target > heap.count():
		heap.grow_to(target)


func _update_audio(delta: float) -> void:
	# winch whine follows the rope moving; groans when it's straining
	var rope_speed := absf(crane.rope_length - _last_rope) / maxf(delta, 0.0001)
	_last_rope = crane.rope_length
	if _winch_player != null:
		var on := rope_speed > 0.15 or (crane.operator_id != 0 and crane.stalled)
		if on and not _winch_player.playing:
			_winch_player.play()
		elif not on and _winch_player.playing:
			_winch_player.stop()
		var strain := clampf(crane.tension_kg / maxf(crane.capacity_kg, 1.0), 0.0, 1.0)
		_winch_player.pitch_scale = lerpf(1.15, 0.75, strain)
	if _engine_player != null:
		# idles while under way, opens up with the telegraph
		var k := clampf(absf(boat_speed) / float(THROTTLE_SPEEDS[THROTTLE_SPEEDS.size() - 1]), 0.0, 1.0)
		var want := -14.0 + k * 9.0 if sailing() else -60.0
		_engine_player.volume_db = move_toward(_engine_player.volume_db, want, delta * 30.0)
		_engine_player.pitch_scale = lerpf(_engine_player.pitch_scale, 0.8 + k * 0.45, 1.0 - exp(-2.0 * delta))
		if sailing() and not _engine_player.playing:
			_engine_player.play()
		elif not sailing() and _engine_player.playing and _engine_player.volume_db <= -59.0:
			_engine_player.stop()
	_groan_cd -= delta
	if crane.stalled and _groan_cd <= 0.0:
		_groan_cd = 2.2
		Sfx.play("groan", crane.hook.global_position, -2.0)
	# overloaded gear creaks, faster and higher the nearer it is to going
	_creak_cd -= delta
	if crane.strain > 0.05 and _creak_cd <= 0.0:
		_creak_cd = lerpf(1.5, 0.4, crane.strain)
		Sfx.play("groan", crane.tip_global(), lerpf(-8.0, 0.0, crane.strain), 0.12, "SFX", lerpf(1.3, 1.9, crane.strain))
		if crane.strain >= CraneScript.STRAIN_WARN:
			Sfx.play("chain", crane.hook.global_position, -6.0, 0.15, "SFX", 1.4)
	elif crane.strain <= 0.05 and _creak_cd <= 0.0 and maxf(crane.cable_heat, crane.sling_heat) > 0.15:
		# right up at its working load it's already talking, quietly
		_creak_cd = 2.6
		Sfx.play("groan", crane.tip_global(), -15.0, 0.12, "SFX", 1.15)
	# gulls overhead now and then
	_gull_cd -= delta
	if _gull_cd <= 0.0:
		_gull_cd = randf_range(6.0, 16.0)
		var me := local_player()
		var around := me.global_position if me != null else Vector3.ZERO
		Sfx.play("gull", around + Vector3(randf_range(-25, 25), 14, randf_range(-25, 25)), -6.0, 0.2)
	# something a bit more frantic for the last minute of a tide
	Sfx.music_mode("hurry" if tide_state == "low" and tide_time_left < 60.0 else "game")


## The local sailor hoovers up finds they walk over (the host has the final say).
func _local_pickups(delta: float) -> void:
	_pick_cooldown -= delta


## How close a find has to be to grab it with E.
func grab_reach() -> float:
	return maxf(1.7, pickup_radius())


## The find the local sailor would pick up with E, or -1.
func targeted_find(me: PlayerScript) -> int:
	if not finds_open() or me.knocked:
		return -1
	if me.hand_position().distance_to(crane.hook.global_position) <= HOOK_REACH:
		return -1
	return finds.nearest(me.hand_position(), grab_reach())


## E on a find: pick it up (with the magnet rake, everything in reach).
func _try_pick_up(me: PlayerScript) -> bool:
	var idx := targeted_find(me)
	if idx < 0 or _pick_cooldown > 0.0:
		return false
	_pick_cooldown = 0.2
	if my_bag_count >= bag_capacity():
		hud.toast("Your bag's full! Empty it into the FINDS crate on deck.")
		return true
	rpc_id(1, "request_pick", idx)
	me.play_pick_up.rpc()
	if pickup_radius() > 1.7:
		var room := bag_capacity() - my_bag_count - 1
		for i in finds.count():
			if room <= 0:
				break
			if i != idx and finds.is_available(i) and finds.position_of(i).distance_to(me.hand_position()) < pickup_radius():
				rpc_id(1, "request_pick", i)
				room -= 1
	return true


func _update_hud() -> void:
	var crew := PackedStringArray()
	for id in Net.roster.keys():
		crew.append(Net.roster[id]["name"])
	hud.set_info(money, hauls, tide_number, crew)
	if _shop != null and is_instance_valid(_shop) and money != _shop_money:
		_shop_money = money
		_shop.refresh(money, upgrades)
	if at_area():
		hud.set_place(Sites.site_name(site), Sites.kind(site) == "island")
	else:
		hud.set_tide(tide_state, tide_time_left, tide_total)
	hud.set_bag(my_bag_count, bag_capacity(), my_bag_worth)
	var big := 0
	for sv in salvage:
		if sv.active:
			big += 1
	hud.set_left(finds.remaining(), big, tide_state == "low")
	hud.set_health(int(health.get(multiplayer.get_unique_id(), MAX_HEALTH)), MAX_HEALTH)

	var me := local_player()
	if me == null:
		hud.set_hint("")
		hud.set_salvage({})
		hud.set_controls({})
		hud.set_crane("", false)
		hud.set_helm({})
		hud.set_crane_gauge({})
		hud.set_danger(0.0)
		return
	var my_id := me.peer_id
	var helm := helm_state() if helm_id == my_id else {}
	hud.set_helm(helm)
	hud.set_crane("", false)
	if helm_id == my_id:
		hud.set_controls(helm.get("layout", {}))
	elif crane.operator_id == my_id:
		# just the sticks down here: everything about the lift is on the gauges
		hud.set_controls({
			"cluster": {"W": "Boom out", "S": "Boom in", "A": "Swing left", "D": "Swing right"},
			"extra": [["R", "Raise hook"], ["F", "Lower hook"]],
			"secondary": [["X", "Let go"], ["E", "Climb out"]],
			"shift": -250.0,
		})
	elif excavator.operator_id == my_id:
		hud.set_controls({
			"cluster": {"W": "Forward", "S": "Reverse", "A": "Turn left", "D": "Turn right"},
			"extra": [["LMB", "Scoop"]],
			"secondary": [["F", "View"], ["E", "Get out"]],
		})
	else:
		hud.set_controls({})
	_update_crane_gauge(me, my_id)
	hud.set_hint(_context_hint(me, my_id) if Settings.show_hints() else "")
	hud.set_salvage(_hint_salvage)


## The operator gets the whole instrument cluster; hands near a lift that's
## working the gear hard get the pocket one, so they know to stand clear or
## get another sling on. The operator's screen reddens at the edges and
## trembles when it's about to go.
func _update_crane_gauge(me: PlayerScript, my_id: int) -> void:
	var operating := crane.operator_id == my_id
	var about := crane.strain >= CraneScript.STRAIN_WARN
	if operating:
		var state := crane.gauge_state()
		var notes := PackedStringArray()
		var hauling := crane.attached as SalvageScript
		if hauling != null and hauling.slop_kg > 1.0:
			notes.append("%d kg of mud still inside." % int(hauling.slop_kg))
		if crane.cable_out > 0.0 and spare_cables > 0:
			notes.append("Spare reel in the bin: press E there to fit it now.")
		if broken_slings > 0:
			notes.append("%d sling%s lost: %s." % [broken_slings, "" if broken_slings == 1 else "s",
				"there's a spare in the rigging bin" if spare_slings > 0 else "replace at the dock"])
		state["lost"] = broken_slings
		state["notes"] = notes
		hud.set_crane_gauge(state)
		var k := inverse_lerp(CraneScript.STRAIN_WARN, 1.0, crane.strain) if about else 0.0
		hud.set_danger(lerpf(0.55, 1.0, k) if about else 0.0)
		if about:
			me.hold_shake(lerpf(0.16, 0.3, k))
		return
	hud.set_danger(0.0)
	var near := me.global_position.distance_to(crane.hook.global_position) < CRANE_GAUGE_NEAR \
		or me.global_position.distance_to(crane.global_position) < CRANE_GAUGE_NEAR
	var working := crane.attached != null and crane.operator_id != 0 \
		and (crane.strain > 0.03 or crane.stalled or crane.cable_heat > 0.05)
	if near and working and helm_id != my_id:
		var state := crane.gauge_state()
		state["lost"] = broken_slings
		hud.set_crane_gauge(state, true)
	else:
		hud.set_crane_gauge({})


## The buried piece the last prompt was about, for the meter by the crosshair.
var _hint_salvage: Dictionary = {}


func _context_hint(me: PlayerScript, my_id: int) -> String:
	_hint_salvage = {}
	if crane.operator_id == my_id or shop_open():
		return ""
	var pos := me.global_position
	if excavator.operator_id == my_id:
		return "{wave|Down the bow ramp at low tide}" if excavator.on_deck(excavator.position) else ""
	if excavator.near(pos) and helm_id != my_id and crane.operator_id != my_id:
		if excavator.operator_id != 0:
			return "%s's driving the excavator." % Net.player_name(excavator.operator_id)
		return "[E] Climb into the mini excavator"
	if at_ladder(pos):
		return "[W] or [E] Climb the ladder back aboard"
	if helm_id != my_id and near_chest(pos):
		return "[E] Open the sea chest"
	if not Net.crew_ready:
		if multiplayer.is_server():
			return "The crew's still picking sailors. [C] crew lobby, then Start the voyage."
		return "Waiting for the skipper to start the voyage.   [C] crew lobby"
	if helm_id == my_id:
		return ""
	if sailing():
		if helm_id == 0 and at_wheel(me):
			return "[E] Take the wheel {warn|!Nobody's steering}"
		return "{people|%s at the wheel}" % (Net.player_name(helm_id) if helm_id != 0 else "Nobody")
	if docked():
		var stand := targeted_stand(me)
		if stand.begins_with("town:"):
			return _town_hint(stand.substr(5))
		if stand == "shells":
			if not has_shotgun:
				return "{lock|Find the shotgun first}"
			if shells >= shells_max():
				return "{shell|%d} {check|Full}" % shells
			return "[E] Buy %d shells {coin|%s} {shell|%d}" % [SHELL_PACK, UIKit.cash(SHELL_COST), shells] if money >= SHELL_COST else "{lock|Shells} {coin|!%s}" % UIKit.cash(SHELL_COST)
		if stand == "spare_sling" or stand == "spare_cable":
			var spare := "spare sling" if stand == "spare_sling" else "spare cable reel"
			var why := spare_block_reason(stand)
			if not why.is_empty():
				return why + "."
			var price := spare_cost(stand)
			return "[E] Buy a %s {coin|%s}" % [spare, UIKit.cash(price)] if money >= price else "{lock|%s} {coin|!%s}" % [spare.capitalize(), UIKit.cash(price)]
		if stand != "":
			var level := int(upgrades.get(stand, 0))
			var cost := shop_cost(stand, level)
			if cost < 0:
				return "{check|You've got the best there is}"
			return "[E] Buy %s {coin|%s}" % [Upgrades.tier_name(stand, level + 1), UIKit.cash(cost)] if money >= cost else "{lock|%s} {coin|!%s}" % [Upgrades.tier_name(stand, level + 1), UIKit.cash(cost)]
	if near_lever(me.hand_position()):
		return "[E] %s the ramp" % ("Raise" if ramp_down else "Lower")
	if at_wheel(me):
		if helm_id != 0:
			return "%s has the wheel." % Net.player_name(helm_id)
		return "[E] Take the wheel   ·   [M] Sea chart {anchor|%s}" % Sites.site_name(site)
	var hand0 := me.hand_position()
	if hand0.distance_to(MEDKIT_POS) < MEDKIT_REACH or pos.distance_to(MEDKIT_POS) < MEDKIT_REACH:
		if int(health.get(my_id, MAX_HEALTH)) >= MAX_HEALTH:
			return "{heart|} {check|Fit as a fiddle}"
		return "[E] Patch yourself up {coin|%s}" % UIKit.cash(MEDKIT_COST)
	if near_bin(pos):
		if crane.cable_out > 0.0 and spare_cables > 0:
			return "[E] Reeve the spare cable reel onto the crane now"
		if broken_slings > 0 and spare_slings > 0:
			return "[E] Fit a spare sling {sling|!%d snapped} {sling|%d spare}" % [broken_slings, spare_slings]
	if vessel == VESSEL_BARGE and (hand0.distance_to(RACK_POS) < RACK_REACH or pos.distance_to(RACK_POS) < RACK_REACH):
		if not has_shotgun:
			# only when looking at it: the crew spawns a step from the rack
			var eye := pos + Vector3(0, PlayerScript.EYE_HEIGHT, 0)
			if (RACK_POS - eye).normalized().dot(me.look_direction()) > 0.85:
				return "{lock|Empty gun rack} · Something in the metal junk might fit"
		elif gun_holder == my_id:
			return "[E] Put the shotgun back"
		elif gun_holder == 0:
			return "[E] Take the rusty shotgun {shell|%d}" % shells
		else:
			return "%s has the shotgun." % Net.player_name(gun_holder)
	if me.has_gun():
		if shells <= 0:
			return "{shell|!0} {anchor|More at the harbour} · Rack it to dig"
		return "[Click] Shoot the gulls {gull|%d} {shell|%d} · Rack it to dig" % [gulls.alive_count(), shells]
	if whale.active and not whale.leaving and whale._skin_distance(pos) < 4.0:
		return "[E] Splash it with water {people|%d pushing} {wave|%d%% wet} · Walk into it to push it to the sea" % [whale.pushers, int(whale.wetness * 100.0)]
	if pos.distance_to(CURIO_POS) < CURIO_REACH:
		return "{star|%d / %d curios} · Nothing marks a find: look for it" % [curios.size(), FindsScript.curio_count()]
	if near_stash(pos) and my_bag_count == 0:
		return "{crate|Finds crate} · Walk up with a full bag to empty it"
	var big := vessel == VESSEL_BARGE
	if big and crane.near_lift(pos):
		if crane.lift_t != crane.lift_target:
			return "The lift's on its way..."
		return "[E] Ride the lift up to the crane cab" if crane.call_lift(pos) > 0.5 else "[E] Ride the lift down to the deck"
	if big and crane.operator_id == 0 and pos.distance_to(crane.cab_seat_global()) < CAB_REACH:
		return "[E] Climb into the crane cab"
	var hand := me.hand_position()
	var on_hook := crane.attached as SalvageScript
	if on_hook != null:
		var free_pt := on_hook.nearest_exposed_point(hand, RIG_REACH, false)
		if free_pt >= 0:
			if on_hook.rigged.size() >= crane.max_slings:
				return "{lock|Spare hook point} {sling|!%d / %d} · Better rigging uses it" % [on_hook.rigged.size(), crane.max_slings]
			return "[E] Rig a sling here {sling|%d / %d}" % [on_hook.rigged.size(), crane.max_slings]
		if on_hook.rigged.size() > 1 and on_hook.nearest_exposed_point(hand, RIG_REACH, true) >= 0:
			return "[E] Take this sling off"
	if near_bell_rope(me.global_position):
		if ledger.size() < Story.PAGE_COUNT:
			return "The bell rope. Agnes's note says to find the rest of the Ledger first."
		return "[E] Ring the Saltmere Bell" if saltmere_rung else "[E] Pull the rope. Ring the Saltmere Bell."
	if near_radio(hand):
		if radio_on:
			# kept to one line: the long version wrapped across the crosshair
			return "[E] Radio off · %s" % Sfx.radio_song_name(radio_track)
		return "[E] Radio on"
	if near_bell(hand):
		if tide_state == "high" and sailing():
			return "[E] Ring the tide bell (she settles on the mud right here)"
		if tide_state == "high":
			return "[E] Ring the tide bell (start low tide)"
		if tide_state == "low":
			return "[E] Ring the tide bell twice to bring the tide in early"
		return "The tide bell. Ring it at high tide to send the sea out."
	if hand.distance_to(crane.hook.global_position) <= HOOK_REACH:
		if crane.attached != null:
			return "[E] Unclip the hook"
		for s in salvage:
			if s.active and s.nearest_exposed_point(crane.hook.global_position, CLIP_REACH) >= 0:
				return "[E] Clip the hook onto the %s" % s.item_name
		if hook_holder == my_id:
			return "Guiding the hook. Walk it to a hook point.   [E] Let go"
		return "[E] Grab the hook and guide it"
	if near_bin(pos):
		if broken_slings > 0:
			return "{sling|!%d snapped} {lock|No spares} {anchor|Buy at the harbour}" % broken_slings
		return "{sling|%d} {cable|%d} {crate|%d / %d}" % [spare_slings, spare_cables, bin_load(), bin_capacity()]
	var grab := targeted_find(me)
	if grab >= 0:
		if my_bag_count >= bag_capacity():
			return "{bag|!Full} {arrow_r|} {crate|Finds crate}"
		return "[E] Pick up %s {coin|%s}" % [finds.find_name(grab), UIKit.cash(finds.find_value(grab))]
	var idx := nearest_buried(pos, 3.6)
	if idx >= 0:
		var s := salvage[idx]
		if not dig_allowed():
			return "{wave|%s: underwater till low tide}" % s.item_name.capitalize()
		var slings := mini(crane.max_slings, maxi(s.exposed_count(), 1))
		var need := s.required_pull_with(slings)
		var limit := minf(crane.capacity_kg, s.sling_limit_kg(slings))
		_hint_salvage = {
			"name": s.item_name, "dig": s.dig, "points": s.points.size(), "exposed": s.exposed_count(),
			"slings": slings, "max_slings": crane.max_slings, "needed": s.slings_needed(),
			"need_kg": need, "limit_kg": limit, "long": s.is_long(), "ends": s.ends_exposed(),
		}
		return "[Hold click] Dig"

	if my_bag_count >= bag_capacity() and tide_state == "low":
		return ""  # the bag-full chip at the bottom says it
	return ""


func _exit_tree() -> void:
	# the lean we put on gravity belongs to this voyage, not the next scene
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)
	Sfx.radio_play(-1, null)


# --- Boats ----------------------------------------------------------------------------
# A new crew starts on foot at the dock. The dinghy and the fishing boat come
# before the salvage barge; while the crew has one of those, the barge and all
# her gear are put away and the small boat sits where the barge would.

const VESSEL_NONE := 0
const VESSEL_DINGHY := 1
const VESSEL_FISHING := 2
const VESSEL_BARGE := 3
## half beam, stern and bow z, draft (m of water she floats in), tank (L), fuel
## per metre run (the dinghy's tank sees her to Mudlark Bay and back, no
## further; the fishing boat's reaches the near spots), and where her bell, tiller/wheel, helmsman, stash
## and boarding ladder are
const VESSELS := {
	VESSEL_DINGHY: {"name": "dinghy", "half_x": 0.9, "z0": -2.1, "z1": 2.1, "draft": 0.22, "float": 1.79, "tank": 48.0, "per_m": 0.031,
		"bell": Vector3(0.2, DECK_Y + 0.75, 1.45), "wheel": Vector3(0.0, DECK_Y, -1.7),
		"helm": Vector3(0.0, DECK_Y + 0.02, -1.25), "stash": Vector3(0.0, DECK_Y + 0.02, 0.62),
		"ladder": Vector3(-0.9, DECK_Y, -0.4)},
	VESSEL_FISHING: {"name": "fishing boat", "half_x": 1.6, "z0": -4.5, "z1": 4.5, "draft": 0.33, "float": 1.78, "tank": 220.0, "per_m": 0.08,
		"bell": Vector3(-1.0, DECK_Y + 1.4, 0.6), "wheel": Vector3(0.0, DECK_Y - 0.17, 1.73),
		"helm": Vector3(0.0, DECK_Y + 0.02, 1.4), "stash": Vector3(0.9, DECK_Y + 0.02, -0.3),
		"ladder": Vector3(-1.6, DECK_Y, -1.0)},
}
## nothing of the barge is aboard while the crew has a smaller boat, apart from these
const KIT_KEEP := ["Scenery", "TideWater", "Critters", "Drones", "Whale", "Gulls", "HUD", "Weather",
	"Finds", "Players", "TideBell", "StashCrate", "StoreStock", "SmallBoat"]
const FAR_AWAY := Vector3(0.0, -500.0, 0.0)
## the fish market's barrow on the quay, where dock work gets paid for
const PICKER_KG := 400.0
const MARKET_POS := Vector3(SceneryScript.QUAY_EDGE + 1.6, DECK_Y + 0.02, -17.0)
const DINGHY_GOAL := 100
## odd jobs on the quay for a crew with no boat: [kind, x, z] in the dock's space
const DOCK_JOBS := [
	["fishcrate", 12.2, -21.0], ["fishcrate", 12.3, -21.8], ["fishcrate", 12.9, -21.4], ["fishcrate", 12.2, -22.7],
	["fishcrate", 12.8, -23.3], ["fishcrate", 12.3, -24.1], ["fishcrate", 13.0, -24.6], ["fishcrate", 12.4, -25.5],
	["fishcrate", 12.9, -26.3], ["fishcrate", 12.3, -27.2],
	["bottle", 14.2, 22.5], ["tin", 13.1, 9.0], ["boot", 15.8, -6.0], ["spoon", 12.6, 2.0],
	["seaglass", 13.4, 26.0], ["bolt", 16.2, 12.6],
]

var vessel := VESSEL_BARGE


## The wake comes off whichever boat she's in: the barge's own, or a dinghy's
## or fishing boat's, scaled to its hull.
func _size_wake() -> void:
	scenery.hull_mask = not VESSELS.has(vessel)
	if VESSELS.has(vessel):
		var b: Dictionary = VESSELS[vessel]
		scenery.set_hull(float(b["half_x"]), float(b["z0"]), float(b["z1"]))
	else:
		scenery.set_hull(4.9, -8.1, 7.6)
var _vessel_built := false
var _small_boat: Node3D
var _barge_kit: Array[Node] = []


## Test runs and screenshot runs start with the barge, like old saves.
func _starts_on_foot() -> bool:
	for a in OS.get_cmdline_user_args():
		if a in ["--autotest", "--shots", "--walk", "--strain", "--city", "--boot-test", "--with-barge"] or a.begins_with("--shots"):
			return false
	return true


var _name_ui: Control

## Whoever bought her gets to name her.
@rpc("authority", "call_local", "reliable")
func _ask_boat_name(level: int) -> void:
	if _name_ui != null and is_instance_valid(_name_ui):
		return
	_name_ui = NameBoat.new()
	_name_ui.kind = "barge" if level >= VESSEL_BARGE else "fishing boat"
	_name_ui.suggestion = barge_name
	_name_ui.named.connect(func(n: String) -> void:
		_name_ui = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		request_boat_name.rpc_id(1, n))
	hud.add_child(_name_ui)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


@rpc("any_peer", "call_local", "reliable")
func request_boat_name(n: String) -> void:
	if not multiplayer.is_server():
		return
	var clean := n.strip_edges().left(32)
	if clean.is_empty() or vessel < VESSEL_FISHING:
		return
	barge_name = clean
	scenery.set_barge_name(barge_name)
	_barge_name_is.rpc(barge_name)
	if not Saves.current_id.is_empty():
		Saves.rename(Saves.current_id, barge_name)
	_toast.rpc("The signwriter painted \"%s\" on her stern." % barge_name)
	save_now(false)


## Small finds can be picked up at low tide, and on the quay any time while
## the crew is still working off their first boat.
func finds_open() -> bool:
	return tide_state == "low" or (vessel == VESSEL_NONE and docked()) or at_area()


## How far her hull reaches from her middle when she noses into the shore.
func hull_reach() -> float:
	return float(VESSELS[vessel]["z1"]) if VESSELS.has(vessel) else Sites.HULL_REACH


# --- Dev mode (playtests) -------------------------------------------------------------

var _dev_ui: Control


func open_dev_panel() -> void:
	if not multiplayer.is_server():
		hud.toast("Only the host can use the dev panel.")
		return
	if not Settings.dev_mode():
		hud.toast("Turn on dev mode in Settings > Gameplay first.")
		return
	if _dev_ui != null and is_instance_valid(_dev_ui):
		return
	_dev_ui = DevPanel.new()
	_dev_ui.world = self
	_dev_ui.closed.connect(func() -> void:
		_dev_ui = null
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	hud.add_child(_dev_ui)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _dev_upgrades_changed() -> void:
	_upgrades_state.rpc(upgrades)
	_check_new_spots()
	fuel = fuel_max()
	for id in Net.roster.keys():
		var p := player_node(id)
		if p != null:
			p.global_position = spawn_point(id)
			p.velocity = Vector3.ZERO
	save_now(false)


func dev_set_boat(v: int) -> void:
	upgrades["boat"] = v
	_dev_upgrades_changed()
	_toast.rpc("Dev: now on %s." % ("foot" if v == VESSEL_NONE else "the " + vessel_name()))


func dev_set_track(track_id: String, level: int) -> void:
	if track_id == "barge" and int(upgrades.get("boat", VESSEL_BARGE)) != VESSEL_BARGE:
		upgrades["boat"] = VESSEL_BARGE
	upgrades[track_id] = level
	_dev_upgrades_changed()
	_toast.rpc("Dev: %s set to %s." % [Upgrades.track(track_id).get("name", track_id), Upgrades.tier_name(track_id, level)])


func dev_max_upgrades() -> void:
	for t in Upgrades.TRACKS:
		upgrades[str(t["id"])] = Upgrades.max_level(str(t["id"]))
	_dev_upgrades_changed()
	_toast.rpc("Dev: every upgrade maxed out.")


func dev_reset_upgrades() -> void:
	var boat := int(upgrades.get("boat", VESSEL_BARGE))
	upgrades = {"boat": boat}
	_dev_upgrades_changed()
	_toast.rpc("Dev: upgrades back to standard issue.")


func dev_add_money(amount: int) -> void:
	money += amount
	_toast.rpc("Dev: +%s." % UIKit.cash(amount))


func dev_refuel() -> void:
	fuel = fuel_max()
	_toast.rpc("Dev: tank's full.")


func dev_go_to(id: int) -> void:
	if tide_state != "high":
		dev_tide("high")
	sea_anchored = false
	_arrive_at(id)
	for pid in Net.roster.keys():
		var p := player_node(pid)
		if p != null:
			p.global_position = spawn_point(pid)
			p.velocity = Vector3.ZERO
	_toast.rpc("Dev: jumped to %s." % Sites.site_name(id))


func dev_tide(state: String) -> void:
	if state == "low":
		if docked():
			_toast.rpc("Dev: no tide at the dock. Go to a salvage spot first.")
			return
		if tide_state == "high":
			start_draining()
		tide_time_left = 0.01
	elif tide_state == "low" or tide_state == "draining":
		tide_time_left = 0.01


func vessel_name() -> String:
	return "barge" if vessel == VESSEL_BARGE else str(VESSELS.get(vessel, {}).get("name", "boat"))


## How far along the quay's face a small boat ties up, so she lies right
## alongside instead of out where the barge's gangway reaches.
func dock_offset() -> float:
	if not VESSELS.has(vessel):
		return 0.0
	return SceneryScript.QUAY_EDGE - float(VESSELS[vessel]["half_x"]) - 0.25


func _collect_barge_kit() -> void:
	_barge_kit.clear()
	var hull := scenery.get_node_or_null("Barge")
	if hull != null:
		_barge_kit.append(hull)
	for c in get_children():
		if c == scenery or KIT_KEEP.has(String(c.name)) or String(c.name).begins_with("Salvage") \
				or String(c.name) == "StashCollider":
			continue
		if c is Node3D:
			_barge_kit.append(c)


func _respawn_swimmers() -> void:
	var me := local_player()
	if me != null and me.global_position.y < DECK_Y - 0.6:
		me.global_position = spawn_point(me.peer_id)
		me.velocity = Vector3.ZERO


## Puts out the boat the crew owns now (upgrades "boat"; saves from before
## there were small boats have the barge).
func _apply_vessel() -> void:
	var v := int(upgrades.get("boat", VESSEL_BARGE))
	if v == vessel and _vessel_built:
		return
	var was := vessel
	vessel = v
	_vessel_built = true
	if was != v:
		# a sailor who joined before the boat was known may have been put where
		# the barge would be; out of the water and onto the right deck or quay
		_respawn_swimmers.call_deferred()
	var big := vessel == VESSEL_BARGE
	for n in _barge_kit:
		if not is_instance_valid(n):
			continue
		if not n.has_meta("kit_mode"):
			n.set_meta("kit_mode", n.process_mode)
			n.set_meta("kit_shown", (n as Node3D).visible)
		if big or (n == crane and vessel == VESSEL_FISHING):
			n.process_mode = n.get_meta("kit_mode")
			(n as Node3D).visible = n.get_meta("kit_shown")
		else:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			(n as Node3D).visible = false
	if _small_boat != null:
		remove_child(_small_boat)
		_small_boat.queue_free()
		_small_boat = null
	var b: Dictionary = VESSELS.get(vessel, {})
	if not b.is_empty():
		_small_boat = _build_small_boat(vessel)
		add_child(_small_boat)
	_fit_picker()
	var none := vessel == VESSEL_NONE
	BELL_POS = FAR_AWAY if none else b.get("bell", BARGE_BELL)
	WHEEL_POS = FAR_AWAY if none else b.get("wheel", BARGE_WHEEL)
	HELM_STAND = FAR_AWAY if none else b.get("helm", BARGE_HELM)
	STASH_POS = MARKET_POS if none else b.get("stash", BARGE_STASH)
	# with no boat, the iron ladder up the quay face is the way out of the water
	LADDER_POS = QUAY_LADDER if none else b.get("ladder", BARGE_LADDER)
	var bell := get_node_or_null("TideBell") as Node3D
	if bell != null:
		bell.position = BELL_POS
		# the dinghy's bell is on a post in her bow, part of the boat
		bell.visible = not none and vessel != VESSEL_DINGHY
	var dock_props := get_node_or_null("DockJobs")
	if none and dock_props == null:
		dock_props = Node3D.new()
		dock_props.name = "DockJobs"
		var cart := Vessels.market_cart()
		cart.position = MARKET_POS
		cart.rotation.y = -PI / 2
		dock_props.add_child(cart)
		var board := Vessels.odd_jobs_board()
		board.position = JOBS_BOARD_POS
		board.rotation.y = -PI / 2
		dock_props.add_child(board)
		add_child(dock_props)
	elif not none and dock_props != null:
		remove_child(dock_props)
		dock_props.queue_free()
		# the odd jobs are done with once the crew has a boat
		if multiplayer.is_server() and docked():
			_dock_jobs.rpc([])
	if stash_crate != null:
		stash_crate.visible = not none
		stash_crate.position = STASH_POS
		# in the dinghy a little one sits square between the two bow thwarts
		stash_crate.scale = Vector3.ONE * (0.5 if vessel == VESSEL_DINGHY else 1.0)
		stash_crate.rotation.y = 0.0 if vessel == VESSEL_DINGHY else -PI / 2
	var stash_col := get_node_or_null("StashCollider") as Node3D
	if stash_col != null:
		stash_col.position = STASH_POS + Vector3(0, 0.35, 0)
		stash_col.process_mode = Node.PROCESS_MODE_INHERIT if big else Node.PROCESS_MODE_DISABLED
	if drones != null:
		drones.stash_pos = STASH_POS
	if multiplayer.is_server() and docked():
		boat_pos = Sites.sea_pos(site) + Vector2(dock_offset(), 0.0)
		boat_yaw = 0.0
	if fuel > fuel_max():
		fuel = fuel_max()


## The fishing boat's cherry picker: bolted on the stern, jib out over the
## water astern. The crane's rope and hook hang off its tip.
func _fit_picker() -> void:
	if crane == null:
		return
	if vessel != VESSEL_FISHING or _small_boat == null:
		if crane.picker_tip != null:
			crane.set_picker(null, Vector3.ZERO)
		return
	var b: Dictionary = VESSELS[vessel]
	var picker := Vessels.cherry_picker()
	picker.name = "CherryPicker"
	picker.position = Vector3(0, DECK_Y, float(b["z0"]) + 0.7)
	picker.rotation.y = PI
	_small_boat.add_child(picker)
	var tip := picker.find_child("Tip", true, false) as Node3D
	if tip == null:
		tip = Node3D.new()
		tip.position = Vector3(0, 2.4, 2.0)
		picker.add_child(tip)
	# the hook has to hang clear of her transom
	var over := tip.global_position.z - (float(b["z0"]) - 0.7)
	if over > 0.0:
		picker.position.z -= over
	crane.set_picker(tip, Vector3(0.6, DECK_Y + 0.02, float(b["z0"]) + 1.2))


## Host: at the quay, whatever's hanging off the picker (or lying in her) is
## sold straight off the boat.
func _sell_off_small_boat() -> void:
	if vessel != VESSEL_FISHING:
		return
	var total := 0
	var names: Array = []
	for i in salvage.size():
		var s := salvage[i]
		if not s.active or _delivering.has(i) or s.buried:
			continue
		if crane.attached != s and not on_deck(s.global_position):
			continue
		var worth := int(roundf(s.value * SALVAGE_PAY * (Town.SQUARE_PAY if town_done("square") else 1.0) * (STORM_SEASON_PAY if storm_season else 1.0)))
		if crane.attached == s:
			crane.detach()
		total += worth
		names.append(s.item_name)
		hauls += 1
		_fx.rpc("confetti", s.global_position + Vector3(0, 1.0, 0))
		_cash_pop.rpc(s.global_position + Vector3(0, 2.0, 0), worth)
		_delivering[i] = true
		get_tree().create_timer(1.5 + names.size() * 0.4).timeout.connect(_stow_delivered.bind(i))
	if total <= 0:
		return
	money += total
	var what := str(names[0]) if names.size() == 1 else "%d pieces of salvage" % names.size()
	_banner.rpc("SOLD AT THE HARBOUR!", "The yard took %s for %s" % [what, UIKit.cash(total)])
	save_now(false)


## A plain small boat: a hull you can stand in, low sides, a seat or two, the
## outboard or the wheelhouse. Swapped for the finished models when they're in.
## Host: crates off the morning's catch and litter along the quay for a crew
## with no boat to earn their first dinghy.
func _lay_dock_jobs() -> void:
	var jobs: Array = []
	for j in DOCK_JOBS:
		var k := FindsScript.kind_index(str(j[0]))
		if k >= 0:
			jobs.append([k, Vector3(float(j[1]), DECK_Y, float(j[2]))])
	_dock_jobs.rpc(jobs)


@rpc("authority", "call_local", "reliable")
func _dock_jobs(jobs: Array) -> void:
	_finds_seed = 0
	_finds_count = 0
	finds.field = null
	finds.spawn(0, 0)
	_finds_extra = jobs.duplicate()
	for e in jobs:
		finds.add_dug_up(int(e[0]), e[1])


var _jobs_wait := 0.0

## Host, every frame: another catch comes in once the quay's been cleared,
## for as long as the crew still has no boat.
func _tick_dock_jobs(delta: float) -> void:
	if vessel != VESSEL_NONE or not docked() or finds.remaining() > 0:
		_jobs_wait = 0.0
		return
	_jobs_wait += delta
	if _jobs_wait > 20.0:
		_jobs_wait = 0.0
		_lay_dock_jobs()
		_toast.rpc("Another boat's in with a catch. Crates on the quay, cash at the fish barrow!")


func _build_small_boat(v: int) -> Node3D:
	var b: Dictionary = VESSELS[v]
	var hx: float = b["half_x"]
	var z0: float = b["z0"]
	var z1: float = b["z1"]
	var length := z1 - z0
	var mid := (z0 + z1) * 0.5
	var keel: float = float(b.get("float", FLOAT_LEVEL)) - float(b["draft"])
	var root := Node3D.new()
	root.name = "SmallBoat"
	var made: Node3D = Vessels.dinghy() if v == VESSEL_DINGHY else Vessels.fishing_boat()
	var hull_col := Color(0.2, 0.42, 0.6) if v == VESSEL_DINGHY else Color(0.86, 0.84, 0.78)
	var wood := Color(0.55, 0.4, 0.26)
	var side_h := 0.45 if v == VESSEL_DINGHY else 0.8
	if made != null:
		made.position = Vector3(0, DECK_Y, 0)
		root.add_child(made)
	else:
		var hull := Build.box_mesh(Vector3(hx * 2.0, DECK_Y - keel, length), hull_col)
		hull.position = Vector3(0, (DECK_Y + keel) * 0.5, mid)
		root.add_child(hull)
		var floor_mesh := Build.box_mesh(Vector3(hx * 2.0 - 0.16, 0.05, length - 0.16), wood)
		floor_mesh.position = Vector3(0, DECK_Y + 0.025, mid)
		root.add_child(floor_mesh)
		for sx in [-1.0, 1.0]:
			var side := Build.box_mesh(Vector3(0.08, side_h, length), hull_col)
			side.position = Vector3(sx * (hx - 0.04), DECK_Y + side_h * 0.5, mid)
			root.add_child(side)
		for sz in [z0 + 0.04, z1 - 0.04]:
			var end := Build.box_mesh(Vector3(hx * 2.0, side_h, 0.08), hull_col)
			end.position = Vector3(0, DECK_Y + side_h * 0.5, sz)
			root.add_child(end)
		if v == VESSEL_DINGHY:
			for z in [-0.9, 0.3]:
				var bench := Build.box_mesh(Vector3(hx * 2.0 - 0.16, 0.06, 0.32), wood)
				bench.position = Vector3(0, DECK_Y + 0.3, z)
				root.add_child(bench)
			var motor := Build.box_mesh(Vector3(0.32, 0.5, 0.36), Color(0.15, 0.15, 0.17))
			motor.position = Vector3(0, DECK_Y + 0.35, z0 - 0.15)
			root.add_child(motor)
			var tiller := Build.box_mesh(Vector3(0.05, 0.05, 0.6), Color(0.1, 0.1, 0.1))
			tiller.position = Vector3(0, DECK_Y + 0.55, z0 + 0.2)
			root.add_child(tiller)
			var post := Build.box_mesh(Vector3(0.06, 0.75, 0.06), wood)
			post.position = Vector3(0, DECK_Y + 0.375, z1 - 0.3)
			root.add_child(post)
		else:
			var house := Build.box_mesh(Vector3(hx * 2.0 - 0.3, 2.1, 1.9), Color(0.92, 0.92, 0.88))
			house.position = Vector3(0, DECK_Y + 1.05, z1 - 1.25)
			root.add_child(house)
			var wheel := Props.ships_wheel()
			wheel.position = b["wheel"]
			wheel.rotation.y = PI
			root.add_child(wheel)
	# a floor to stand on, the hull for anything outside to bump into, and
	# low sides so nobody steps straight off
	root.add_child(Build.static_collider(Vector3(hx * 2.0, DECK_Y - keel, length), Vector3(0, (DECK_Y + keel) * 0.5, mid), "SmallHull"))
	for sx in [-1.0, 1.0]:
		root.add_child(Build.static_collider(Vector3(0.12, 0.7, length), Vector3(sx * (hx - 0.06), DECK_Y + 0.35, mid)))
	for sz in [z0 + 0.06, z1 - 0.06]:
		root.add_child(Build.static_collider(Vector3(hx * 2.0, 0.7, 0.12), Vector3(0, DECK_Y + 0.35, sz)))
	if v == VESSEL_FISHING:
		var house_col := Vector3(hx * 2.0 - 0.3, 2.1, 0.12)
		root.add_child(Build.static_collider(house_col, Vector3(0, DECK_Y + 1.05, z1 - 0.2)))
	return root


## How much faster than standard the engine's been tuned to go.
func engine_mult() -> float:
	return Upgrades.value("engine", int(upgrades.get("engine", 0))) / 100.0


# --- What the hull hits at sea ---------------------------------------------------------

## Host only: the hull hit something under way. How much speed she lost in
## that instant (m/s, negative going astern) and where on the hull.
signal hull_impact(speed_lost: float, at_local: Vector3)

## last contact was a buoy rather than land
var _hit_buoy := false
## seconds the autopilot's going astern after bumping something
var _backing := 0.0
## the autopilot's best distance to where it's going, and how long since it
## last got closer
var _ap_best := INF
var _ap_stall := 0.0
## seconds the autopilot's threading through wrecks it got boxed in by
var _ap_ghost_t := 0.0
var _ap_dt := 0.0


## The bow (or stern) end of the hull, for where a blind bump lands.
func hull_box_z(bow: bool) -> float:
	var hb: Vector3 = scenery.hull_box()
	return hb.z if bow else hb.y


## What the hull has run into with her middle at `pos` heading `yaw`, and
## the shove (sea space) that gets her clear of the worst of it, with where on
## the hull it was (x across, y along her own frame): [push, point]. Land and
## quays from Sites, the spots' buoys, and wrecks or masts standing up off the
## bottom past her keel.
func _hull_push(pos: Vector2, yaw: float) -> Array:
	_hit_buoy = false
	var hb: Vector3 = scenery.hull_box()
	var hx := hb.x
	var z0 := hb.y
	var z1 := hb.z
	var c := cos(yaw)
	var sn := sin(yaw)
	var radius := maxf(hx, maxf(-z0, z1)) + 2.0
	var best := Vector2.ZERO
	var best_at := Vector2.ZERO
	# the outline, every metre and a half
	var ring := PackedVector2Array()
	var nx := maxi(2, ceili(hx * 2.0 / 1.5))
	var nz := maxi(2, ceili((z1 - z0) / 1.5))
	for i in nx + 1:
		var x := lerpf(-hx, hx, float(i) / nx)
		ring.append(Vector2(x, z0))
		ring.append(Vector2(x, z1))
	for i in range(1, nz):
		var z := lerpf(z0, z1, float(i) / nz)
		ring.append(Vector2(-hx, z))
		ring.append(Vector2(hx, z))
	var solid: Array[Rect2] = Sites.land_near(Sites.nearest(pos), pos, radius + 1.0)
	if scenery.site >= 0 and not scenery.obstacles.is_empty() and (_autopilot < 0 or _ap_ghost_t <= 0.0):
		var here := Sites.sea_pos(scenery.site)
		var keel := _keel_height()
		var lift := tide_lift()
		for o in scenery.obstacles:
			if float(o[1]) - lift <= keel:
				continue
			var r: Rect2 = o[0]
			r.position += here
			if r.get_center().distance_to(pos) <= radius + r.size.length() * 0.5:
				solid.append(r)
	for r in solid:
		# her outline inside it: out by the nearest side of it
		for l in ring:
			var p := pos + Vector2(l.x * c + l.y * sn, -l.x * sn + l.y * c)
			if not r.has_point(p):
				continue
			var outs := [Vector2(r.position.x - p.x, 0.0), Vector2(r.end.x - p.x, 0.0),
				Vector2(0.0, r.position.y - p.y), Vector2(0.0, r.end.y - p.y)]
			var o: Vector2 = outs[0]
			for v: Vector2 in outs:
				if v.length() < o.length():
					o = v
			if o.length() > best.length():
				best = o
				best_at = l
		# a corner of it inside her: she moves off it by the nearest side of her
		for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			var shove := _off_point(corner, pos, c, sn, hx, z0, z1)
			if shove.length() > best.length():
				best = shove
				best_at = _to_hull(corner, pos, c, sn)
	# the spots' marker buoys, a metre across
	for i in Sites.count():
		var b: Vector2 = Sites.sea_pos(i) + SceneryScript.MARK_OFFSET
		if b.distance_to(pos) > radius + 1.0:
			continue
		var shove := _off_point(b, pos, c, sn, hx + 0.9, z0 - 0.9, z1 + 0.9)
		if shove != Vector2.ZERO:
			_hit_buoy = true
			if shove.length() > best.length():
				best = shove
				var l := _to_hull(b, pos, c, sn)
				best_at = Vector2(clampf(l.x, -hx, hx), clampf(l.y, z0, z1))
	return [best, best_at]


## How far (sea space) the hull has to move so a point is outside it, or zero.
static func _off_point(p: Vector2, pos: Vector2, c: float, sn: float, hx: float, z0: float, z1: float) -> Vector2:
	var l := _to_hull(p, pos, c, sn)
	if absf(l.x) >= hx or l.y <= z0 or l.y >= z1:
		return Vector2.ZERO
	# the move in her own frame that puts that edge of her past the point
	var moves := [Vector2(l.x - hx, 0.0), Vector2(l.x + hx, 0.0), Vector2(0.0, l.y - z1), Vector2(0.0, l.y - z0)]
	var m: Vector2 = moves[0]
	for v: Vector2 in moves:
		if v.length() < m.length():
			m = v
	return Vector2(m.x * c + m.y * sn, -m.x * sn + m.y * c)


## How high her keel sits in the scene when she's afloat.
func _keel_height() -> float:
	var draft: float = float(VESSELS[vessel]["draft"]) if VESSELS.has(vessel) else BARGE_FLOAT
	return _float_line() - draft + 0.1


## The rudder to add so the autopilot steers round wrecks and masts in her way.
func _dodge_rudder() -> float:
	if scenery.site < 0 or scenery.obstacles.is_empty():
		return 0.0
	var hb: Vector3 = scenery.hull_box()
	var c := cos(boat_yaw)
	var sn := sin(boat_yaw)
	var here := Sites.sea_pos(scenery.site)
	var keel := _keel_height()
	var lift := tide_lift()
	var push := 0.0
	for o in scenery.obstacles:
		if float(o[1]) - lift <= keel:
			continue
		var r: Rect2 = o[0]
		var l := _to_hull(r.get_center() + here, boat_pos, c, sn)
		var half := r.size.length() * 0.5
		if l.y < hb.y or l.y > hb.z + 40.0 or absf(l.x) > hb.x + half + 4.0:
			continue
		# nearer and more square-on pushes harder; turn away from its side
		var side := 1.0 if l.x >= 0.0 else -1.0
		push += side * (1.0 - clampf((l.y - hb.z) / 40.0, 0.0, 1.0)) * 1.5
	return push


static func _to_hull(p: Vector2, pos: Vector2, c: float, sn: float) -> Vector2:
	var d := p - pos
	return Vector2(d.x * c - d.y * sn, d.x * sn + d.y * c)


var _far_sea: MeshInstance3D
var _far_sea_low_mat: Material


## A flat square `half` metres out each way with a rectangular hole in it.
static func _ring_mesh(hole: Rect2, half: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var quads := [
		Rect2(-half, -half, half * 2.0, hole.position.y + half),
		Rect2(-half, hole.end.y, half * 2.0, half - hole.end.y),
		Rect2(-half, hole.position.y, hole.position.x + half, hole.size.y),
		Rect2(hole.end.x, hole.position.y, half - hole.end.x, hole.size.y),
	]
	# in cells, so the swell can still move it a little
	for q: Rect2 in quads:
		var nx := maxi(1, ceili(q.size.x / 150.0))
		var nz := maxi(1, ceili(q.size.y / 150.0))
		for i in nx:
			for j in nz:
				var x0 := q.position.x + q.size.x * i / nx
				var x1 := q.position.x + q.size.x * (i + 1) / nx
				var z0 := q.position.y + q.size.y * j / nz
				var z1 := q.position.y + q.size.y * (j + 1) / nz
				var a := Vector3(x0, 0, z0)
				var b := Vector3(x1, 0, z0)
				var c := Vector3(x1, 0, z1)
				var d := Vector3(x0, 0, z1)
				for v in [a, b, c, a, c, d]:
					st.add_vertex(v)
	return st.commit()


# --- Curios: one of each, somewhere out there -----------------------------------------

## Where each curio lies for this whole game: kind -> {"site", "x", "z"} in
## the spot's own space. Picked once, at random, and kept in the save.
var curio_spots := {}
## the spots with soft mud to hide things in
const CURIO_SITES := [0, 1, 2, 3, 5, 6]


## Gives every curio that hasn't got one a resting place on some spot's mud.
## The priciest ones only lie out past the first couple of spots.
func _plan_curio_spots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.randi()
	var field := DigField.rect().grow(-4.0)
	for k in FindsScript.curio_kinds():
		if curio_spots.has(k):
			continue
		var worth := int(FindsScript.KINDS[FindsScript.kind_index(k)][1])
		var pool: Array = CURIO_SITES if worth < 700 else [2, 3, 5, 6]
		var id: int = pool[rng.randi() % pool.size()]
		var best := Vector2(0.0, -20.0)
		var best_gap := -1.0
		for attempt in 60:
			var p := Vector2(rng.randf_range(field.position.x, field.end.x), rng.randf_range(field.position.y, field.end.y))
			if absf(p.x) < 9.0 and absf(p.y) < 12.0:
				continue  # not under where she'd sit on autopilot
			var gap := 1000.0
			for other in curio_spots.values():
				if int(other["site"]) == id:
					gap = minf(gap, p.distance_to(Vector2(float(other["x"]), float(other["z"]))))
			if gap > best_gap:
				best_gap = gap
				best = p
			if gap > 25.0:
				break
		curio_spots[k] = {"site": id, "x": snappedf(best.x, 0.01), "z": snappedf(best.y, 0.01)}


## Host only, as the tide goes out: the curios still lying at this spot go
## down on the mud where they've always been.
func _lay_curios() -> void:
	if Sites.is_dock(site):
		return
	_plan_curio_spots()
	var laid: Array = []
	var xf := _site_to_world()
	for k in curio_spots:
		var d: Dictionary = curio_spots[k]
		if int(d["site"]) != site or curios.has(k):
			continue
		var at := xf * Vector3(float(d["x"]), 0.0, float(d["z"]))
		laid.append([FindsScript.kind_index(k), Vector3(at.x, 0.0, at.z)])
	if not laid.is_empty():
		_curios_laid.rpc(laid)


@rpc("authority", "call_local", "reliable")
func _curios_laid(laid: Array) -> void:
	for e in laid:
		_finds_extra.append(e)
		finds.add_dug_up(int(e[0]), e[1])
	finds.settle(dig_field())


# --- Islands and dive spots -----------------------------------------------------------

var _area_visits := 0


## What to do at an island or a dive spot, for the toasts.
func _area_hint(id: int) -> String:
	if Sites.kind(id) == "island":
		return "Tie up at %s's jetty with [X], lower the gangplank and go ashore." % Sites.site_name(id)
	return "Drop the hook over %s with [X], then over the side: [Ctrl] dives where you look." % Sites.site_name(id)


## Host: she's tied up or anchored at an island or a dive spot. The shallows
## and the deeps get their finds for this visit.
func _arrive_at_area() -> void:
	_area_visits += 1
	var loot := SeaAreas.roll_loot(site, hash([site, tide_number, _area_visits, _rng.randi()]))
	var list: Array = []
	for e: Array in loot:
		var k := FindsScript.kind_index(str(e[0]))
		if k >= 0:
			list.append([k, e[1]])
	_area_loot.rpc(list)
	if Sites.kind(site) == "island":
		_toast.rpc("Tied up at %s. Lower the gangplank with the lever and step ashore. The shallows round the beach are worth a swim." % Sites.site_name(site))
	else:
		_toast.rpc("Anchored over %s. Over the side and dive [Ctrl]: the deeper you go, the better it gets. Mind your air!" % Sites.site_name(site))


@rpc("authority", "call_local", "reliable")
func _area_loot(list: Array) -> void:
	_finds_seed = 0
	_finds_count = 0
	finds.field = null
	finds.spawn(0, 0)
	_finds_extra = list.duplicate()
	for e in list:
		finds.add_dug_up(int(e[0]), e[1])


## Height of the sea's surface (with the swell) over a point in the scene.
func water_surface_at(p: Vector3) -> float:
	if scenery == null:
		return water_level()
	var wl := _water_level
	if wl < scenery.SEA_FLOOR and scenery.past_shelf(p):
		wl = scenery.SEA_FLOOR
	return scenery.water_at(p.x, p.z, _vis_pos, _vis_yaw, wl)


## Hides the tide's own sheet of water (for a diver out past the shelf).
var _tide_sheet_hidden := false


func hide_tide_sheet(on: bool) -> void:
	_tide_sheet_hidden = on


func water_underside_material() -> Material:
	var u := _tide_water.get_node_or_null("Underside") as MeshInstance3D
	return u.material_override if u != null else null


## Is this point (a sailor's head) in a pocket of air trapped in a wreck?
func in_air_pocket(p: Vector3) -> bool:
	if not at_area():
		return false
	var local: Vector3 = scenery.world_root.transform.affine_inverse() * p
	for pocket: Array in SeaAreas.air_pockets(site):
		if local.distance_to(pocket[0]) < float(pocket[1]):
			return true
	return false


## How long a lungful lasts underwater (s), with the crew's diving kit.
func breath_seconds() -> float:
	return Upgrades.value("air", int(upgrades.get("air", 0)))


## How fast a sailor swims (m/s), with fins.
func swim_speed() -> float:
	return Upgrades.value("fins", int(upgrades.get("fins", 0)))


# --- Gannet Arms ----------------------------------------------------------------------

## Where the stands go in an island shop (the spot's space): [where, which way it faces].
const GUN_STANDS := [Vector3(52.6, SeaAreas.STORE_Y, 6.0), Vector3(52.6, SeaAreas.STORE_Y, 12.0),
	Vector3(55.4, SeaAreas.STORE_Y, 6.0), Vector3(55.4, SeaAreas.STORE_Y, 12.0),
	Vector3(58.0, SeaAreas.STORE_Y, 6.7), Vector3(58.0, SeaAreas.STORE_Y, 9.0), Vector3(58.0, SeaAreas.STORE_Y, 11.3)]


## The stock on the stands at an island's shop: whatever tracks it sells, and
## shells.
func _build_area_stock(shop: String) -> void:
	_store = Node3D.new()
	_store.name = "StoreStock"
	_store.set_meta("shop", shop)
	add_child(_store)
	_stands.clear()
	var ids: Array[String] = []
	for t in Upgrades.TRACKS:
		if Upgrades.store_of(str(t["id"])) == shop:
			ids.append(str(t["id"]))
	if shop == "gunsmith":
		ids.append("shells")
	for i in mini(ids.size(), GUN_STANDS.size()):
		var id := ids[i]
		var spot: Vector3 = GUN_STANDS[i]
		_store.add_child(_shop_stand(spot))
		_store.add_child(Build.static_collider(Vector3(0.8, 0.9, 0.8), spot + Vector3(0, 0.45, 0)))
		var tier := 1 if id == "shells" else _stand_tier(id)
		var item := ShopItems.model(id, tier)
		item.set_meta("tier", tier)
		item.position = spot + Vector3(0, STAND_TOP, 0)
		item.rotation.y = -PI / 2 + 0.3
		item.name = "Item_" + id
		_store.add_child(item)
		_stands.append([id, spot, _stand_tag(spot), item])
	_refresh_price_tags()


func gun_range() -> float:
	return Upgrades.value("gun_barrel", int(upgrades.get("gun_barrel", 0)))


func gun_spread() -> float:
	return Upgrades.value("gun_shot", int(upgrades.get("gun_shot", 0)))


func gun_cooldown() -> float:
	return Upgrades.value("gun_action", int(upgrades.get("gun_action", 0)))


func shells_max() -> int:
	return int(Upgrades.value("gun_belt", int(upgrades.get("gun_belt", 0))))

