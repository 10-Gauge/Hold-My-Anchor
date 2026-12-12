extends Node3D
## The barge crane: turret swing, telescoping boom, winch, and the hook.
##
## Only the host simulates it. The operator's keys arrive as an input vector
## (swing, boom, winch) and everyone else just sees the result through the
## world snapshot.
##
## The rope is a one-sided spring that only pulls when taut. Spring and
## damping are scaled by the mass on the end, so an empty hook and a hanging
## car both behave without the solver blowing up.
##
## That spring is all the load ever feels. The rope you see is a RopeSim as
## long as what's paid out: lower the hook onto something and keep going and
## the spare piles up on the ground, the block falls over, and the hook and
## its slings come down on the load. Every peer works that out for itself
## from the same boom, hook and rope length, so none of it goes over the wire.

const RopeSim := preload("res://scripts/rope_sim.gd")
const RopeEnv := preload("res://scripts/rope_env.gd")
const StressShader := preload("res://shaders/stress.gdshader")

const MAST_HEIGHT := 6.0
const BOOM_MIN := 4.0
const BOOM_MAX := 10.0  # standard boom; the bigger barge upgrades lengthen it
const ROPE_MIN := 0.8
const ROPE_MIN_EYE := 1.3  # hooked straight onto a load's eye
const ROPE_MAX := 18.5  # reaches the bottom at the deepest spots with the tide in
const SWING_SPEED := 0.55    # rad/s
const BOOM_SPEED := 2.0      # m/s
const WINCH_SPEED := 1.6     # m/s
const CAPACITY_KG := 2000.0  # the starter hand-winch crane
const ROPE_K_PER_KG := 88.0  # ~1.5 Hz bounce regardless of load
const ROPE_C_PER_KG := 10.0
const MAX_STRETCH := 1.5
const HOOK_MASS := 60.0
const HOOK_TOP := 0.95  # rope end above the hook's throat
const INPUT_TIMEOUT_MS := 300
const ROPE_SEG := 0.3     # between points of the hoist rope
const ROPE_POINTS := 92   # enough for the tower crane's drop as well
const ROPE_RADIUS := 0.035
const ROPE_BENDS := 4     # pieces a span is drawn in where it bends
const HOOK_REST := 0.2    # how high the hook's throat sits when it's let down onto something
# the hook block's own size, off crane_hook.glb, for sitting it on the ground
const HOOK_LOW := Vector3(-0.19, -0.085, -0.215)
const HOOK_HIGH := Vector3(0.23, 0.95, 0.215)

# Overloading. The winch stalls at the working load, but hold it in and it
# keeps grinding: the pull creeps up toward what the gear breaks at and the
# strain builds until something lets go.
const CABLE_BREAK_FACTOR := 1.5    # hoist cable parts at this many times the crane's capacity
const STRAIN_CLIMB_SECONDS := 6.0  # winch held in: working load to breaking load on a stuck load
const STRAIN_RATE_LOW := 0.07      # strain per second just over the working load
const STRAIN_RATE_HIGH := 0.5      # and right up at the breaking load
const STRAIN_SNAP_SECONDS := 0.35  # past the breaking load it goes almost at once
const STRAIN_DRAIN := 0.25         # per second, once it's eased off
const STRAIN_WARN := 0.6           # the dash starts shouting from here
const STRAIN_FEEL := 0.15          # seconds the pull is averaged over, so a jolt isn't an overload
const SWING_SPEED_FREE := 0.5   # m/s: a hanging load moving faster than this is swinging, not snagged
const STRAIN_KEPT := 0.3           # what's left on the meter after a sling goes
const SNAP_TRIP_SECONDS := 1.5     # winch cuts out after a sling goes
const BREAK_FREE_GRACE := 1.5      # the lurch as a load comes out of the mud doesn't count
const CABLE_OUT_SECONDS := 6.0     # crane's out of action while a new hook is reeved
const RESPOOL_ROPE := 2.5          # rope out once it's back
const CABLE_STUB := 1.8            # what's left dangling off the boom
const WHIP_POINTS := 8
const WHIP_SECONDS := 2.5
## Load chart: the crane takes its full rated load out to this radius, and
## past it only what gives the same turning moment about the mast (so twice
## as far out, half the load). One entry per counterweight tier.
const CHART_FULL_RADIUS := [11.5, 13.5, 16.0, 19.0]
## Counterweight on the tail (kg) and how far behind the mast its middle
## sits, per tier.
const CW_KG := [2000.0, 3500.0, 5500.0, 8000.0]
const CW_ARM := [1.5, 1.7, 1.9, 2.1]
## the boom's own weight per metre: about balances the standard block at mid reach
const BOOM_KG_PER_M := 94.0
const CW_SLAB := 0.3   # thickness of each extra cast slab bolted on behind
const CW_IRON := Color(0.2, 0.2, 0.22)

var yaw := 0.0
var boom_length := 8.0
var rope_length := 5.0

var operator_id := 0
var capacity_kg := CAPACITY_KG
var winch_speed := WINCH_SPEED
var attached: RigidBody3D = null  # salvage body clipped to the hook, if any
var tension_kg := 0.0
var stalled := false
## overloading can break things (the world turns this off for the old behaviour)
var snap_enabled := true
## 0..1: how close the overloaded gear is to letting go. Host works it out,
## everyone else gets it in the snapshot.
var strain := 0.0
## seconds until the parted cable's been replaced
var cable_out := 0.0
## the parted cable stays parted until a spare's reeved or the dock fits a new one
var cable_gone := false
## how many points can be rigged to the hook at once (Rigging upgrades)
var max_slings := 1
## what the slings on the current load can hold (set by the world each tick)
var sling_limit_kg := INF
var boom_max := BOOM_MAX
## the spreader bar keeps a properly rigged load riding level
var level_assist := false
## counterweight tier fitted (0 = the block she came with), see Upgrades
var counterweight := 0
## how far the barge is leaning under her loads just now, in degrees (set by
## the world on every peer), for the dash
var list_deg := 0.0
var _cw_root: Node3D
var _cw_base: Node3D
var _cw_shown := -1
var _custom := false

var turret: Node3D
var hook: RigidBody3D

## Vector3 -> float, set by the world: how high the ground or deck is under a
## point, for slack rope and rigging to land on.
var floor_at: Callable:
	set(v):
		floor_at = v
		_env.floor_at = v

## -> Vector4, set by the world: the hull as rope_env.gd's `hull`, or zero
## when there's no barge under the crane.
var hull_at: Callable

var _boom_mesh: MeshInstance3D
var _boom_tip: Node3D
var _ram: MeshInstance3D
var _c_booms: Array[Node3D] = []   # custom model: Boom2..Boom5, then Tip
var _c_boom_z: Array[float] = []
var _env: RopeEnv = RopeEnv.new()
var _rope: RopeSim = RopeSim.new()
var _rope_draw: MultiMeshInstance3D
## how much of the rope's length the block is taking up (the rope is
## measured to the top of an empty block, but to the hook itself once rigged)
var _block_take := 0.0
var _block_set := false
var _hook_visual: Node3D
var _hook_outline := PackedVector3Array()  # the steel's outermost points
var _swivel := Vector3.BACK
var _lie := Vector3.RIGHT
var _tilt := 0.0
var _hook_was := Vector3.ZERO
var _hook_speed := 0.0
var _hook_fall := Vector3.ZERO
var _sticks: Array[Node3D] = []
var _needles: Array[Node3D] = []
var _stall_lamp_mat: StandardMaterial3D
var _freshener: Node3D
var _go_lamp_mat: StandardMaterial3D
var _dial_tags: Array[Label3D] = []
var _screen: Label3D
var _screen_text := ""
var _rigging: Rigging
var _cab_seat: Marker3D
## The top crane upgrade stands the whole slewing crane on a lattice tower,
## with a platform round the top and a lift up the side to reach the cab.
const TOWER_H := 7.0
const LIFT_X := 3.3       # lift car centre, out to the side of the tower
const LIFT_SPEED := 1.4   # m/s
const DECK_R := 2.7       # the platform round the top of the tower
var tower := false
var lift_t := 0.0         # 0 at the deck, 1 at the top
var lift_target := 0.0
var _tower_root: Node3D
var _lift: AnimatableBody3D
var _cab_exit: Marker3D
var _input := Vector3.ZERO
var _input_time := 0
var _hook_collision_layer := 1
var _hook_collision_mask := 1
var _snapped := ""
var _felt_kg := 0.0
var _trip_t := 0.0
var _grace_t := 0.0
var _whip_pos := PackedVector3Array()
var _whip_prev := PackedVector3Array()
var _whip_seg := 0.3
var _whip_t := 0.0
var _whip_draw: MultiMeshInstance3D
## How hard the gear's being worked, for showing on the steel itself: 0 is
## comfortably inside the working load, about 0.25 right at it, and 1 is the
## moment before it parts. Worked out on every peer from the pull and the
## strain meter, both of which come over the wire.
var cable_heat := 0.0
var sling_heat := 0.0
## The same for each rigged sling, in the order the load lists them: the ones
## nearest the load's centre of mass carry the most, and the hottest is the
## one that goes.
var leg_heats := PackedFloat32Array()
var _heat_kg := 0.0
var _hook_coat: ShaderMaterial
var _hook_meshes: Array[MeshInstance3D] = []
var _hook_heat := -1.0
var _rope_heat_drawn := 0.0
var _screen_bar: MeshInstance3D
var _screen_bar_mat: StandardMaterial3D
var _screen_pips: Array[MeshInstance3D] = []
const CABLE_COAT_SPANS := 12  # the tight rope's drawn in this many when it's glowing
const SCREEN_BAR_W := 0.5


func _ready() -> void:
	var steel := Color(0.95, 0.7, 0.12)
	var dark := Color(0.18, 0.18, 0.2)

	add_child(Build.static_collider(Vector3(1.6, 0.6, 1.6), Vector3(0, 0.3, 0), "Base"))
	var plinth := Build.cylinder_mesh(0.95, 0.5, dark, 16)
	plinth.position.y = 0.25
	add_child(plinth)
	# hazard stripes round the plinth
	for i in 12:
		var a := TAU * i / 12.0
		var stripe := Build.box_mesh(Vector3(0.2, 0.18, 0.04), Color(0.98, 0.78, 0.15) if i % 2 == 0 else Color(0.1, 0.1, 0.1))
		stripe.position = Vector3(cos(a) * 0.96, 0.38, sin(a) * 0.96)
		stripe.rotation.y = -a + PI / 2
		add_child(stripe)

	turret = Node3D.new()
	turret.name = "Turret"
	turret.position = Vector3(0, 0.6, 0)
	add_child(turret)
	var turntable := Build.cylinder_mesh(0.85, 0.2, steel.darkened(0.2), 16)
	turntable.position.y = -0.05
	turret.add_child(turntable)

	# lattice mast: four chords with cross bracing
	var w := 0.32
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var chord := Build.box_mesh(Vector3(0.1, MAST_HEIGHT, 0.1), steel)
			chord.position = Vector3(cx * w, MAST_HEIGHT * 0.5, cz * w)
			turret.add_child(chord)
	var rungs := int(MAST_HEIGHT / 0.8)
	for i in rungs:
		var y := 0.4 + i * 0.8
		for face in 4:
			var brace := Build.box_mesh(Vector3(w * 2.0, 0.06, 0.06), steel.darkened(0.1))
			brace.position.y = y
			match face:
				0: brace.position.z = w
				1: brace.position.z = -w
				2:
					brace.position.x = w
					brace.rotation.y = PI / 2
				3:
					brace.position.x = -w
					brace.rotation.y = PI / 2
			brace.rotation.z = 0.6 if i % 2 == 0 else -0.6
			turret.add_child(brace)
	var head := Build.box_mesh(Vector3(0.9, 0.5, 0.9), steel)
	head.position.y = MAST_HEIGHT
	turret.add_child(head)
	var pulley := Build.cylinder_mesh(0.22, 0.12, dark, 12)
	pulley.rotation.z = PI / 2
	pulley.position = Vector3(0, MAST_HEIGHT + 0.45, 0)
	turret.add_child(pulley)

	_boom_mesh = Build.box_mesh(Vector3(0.5, 0.42, 1.0), steel, 0.6)
	turret.add_child(_boom_mesh)
	_boom_tip = Node3D.new()
	turret.add_child(_boom_tip)
	var tip_block := Build.box_mesh(Vector3(0.6, 0.5, 0.4), dark)
	_boom_tip.add_child(tip_block)
	var tip_sheave := Build.cylinder_mesh(0.2, 0.14, Color(0.6, 0.6, 0.6), 12)
	tip_sheave.rotation.z = PI / 2
	tip_sheave.position = Vector3(0, -0.15, -0.1)
	_boom_tip.add_child(tip_sheave)
	# hydraulic ram from the mast up under the boom
	_ram = Build.cylinder_mesh(0.09, 1.0, Color(0.75, 0.75, 0.78), 8)
	turret.add_child(_ram)

	_cw_base = _build_counterweight_base()
	turret.add_child(_cw_base)
	_cw_root = Node3D.new()
	_cw_root.name = "Counterweight"
	turret.add_child(_cw_root)
	var arm := Build.box_mesh(Vector3(0.35, 0.35, 1.5), steel)
	arm.position = Vector3(0, MAST_HEIGHT, 0.75)
	turret.add_child(arm)

	_build_cab(steel, dark)
	_use_custom_model()
	_fit_colliders()
	set_counterweight(counterweight)
	if tower:
		tower = false
		set_tower(true)

	_env.ceiling = global_position.y + 0.8
	_rope.env = _env
	_rope.setup(ROPE_POINTS)
	_rope.seg = ROPE_SEG
	_rope.radius = ROPE_RADIUS
	_rope.coil = 6.0
	_rope.stack = 1.5
	var strand := CylinderMesh.new()
	strand.top_radius = ROPE_RADIUS
	strand.bottom_radius = ROPE_RADIUS
	strand.height = 1.0
	strand.radial_segments = 6
	strand.rings = 1
	var spans := MultiMesh.new()
	spans.transform_format = MultiMesh.TRANSFORM_3D
	spans.mesh = strand
	spans.use_custom_data = true
	spans.instance_count = ROPE_POINTS * ROPE_BENDS
	spans.visible_instance_count = 0
	_rope_draw = MultiMeshInstance3D.new()
	_rope_draw.multimesh = spans
	_rope_draw.material_override = Build.mat(Color(0.15, 0.13, 0.1))
	var cable_coat := ShaderMaterial.new()
	cable_coat.shader = StressShader
	cable_coat.set_shader_parameter("per_instance", true)
	_rope_draw.material_overlay = cable_coat
	_rope_draw.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	_rope_draw.top_level = true
	add_child(_rope_draw)
	_rope_draw.global_transform = Transform3D.IDENTITY
	_build_whip()
	_rigging = Rigging.new()
	_rigging.use_env(_env)
	add_child(_rigging)

	hook = RigidBody3D.new()
	hook.name = "Hook"
	hook.top_level = true
	hook.mass = HOOK_MASS
	# it swings on the rope like a pendulum; the visual turns to follow the
	# rope instead of the body tumbling about
	hook.linear_damp = 0.04
	hook.lock_rotation = true
	hook.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_hook_visual = _build_hook_block()
	hook.add_child(_hook_visual)
	_hook_coat = ShaderMaterial.new()
	_hook_coat.shader = StressShader
	for part in _hook_visual.find_children("*", "MeshInstance3D", true, false):
		_hook_meshes.append(part as MeshInstance3D)
	_hook_outline = Solid.hulls(Solid.faces(_hook_visual))[0].points
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	shape.shape = sphere
	shape.position = Vector3(0, 0.45, 0)
	hook.add_child(shape)
	add_child(hook)

	_apply_turret()
	hook.global_position = tip_global() - Vector3(0, rope_length, 0)
	_hook_was = hook.global_position
	_swivel = turret.global_transform.basis.z


## The block she comes with: three cast slabs in a cradle on the tail.
func _build_counterweight_base() -> Node3D:
	var root := Node3D.new()
	root.name = "CounterweightBase"
	var mid := Vector3(0, MAST_HEIGHT - 0.2, 1.5)
	# cradle: a tray under the slabs and a strap over the top
	var tray := Build.box_mesh(Vector3(1.42, 0.08, 1.04), Color(0.95, 0.7, 0.12).darkened(0.25))
	tray.position = mid + Vector3(0, -0.52, 0)
	root.add_child(tray)
	for sx: float in [-0.5, 0.5]:
		var strap := Build.box_mesh(Vector3(0.07, 0.03, 1.04), Color(0.14, 0.14, 0.15))
		strap.position = mid + Vector3(sx, 0.5, 0)
		root.add_child(strap)
	for i in 3:
		var slab := _cast_slab(0.3)
		slab.position = mid + Vector3(0, 0, -0.34 + i * 0.34)
		root.add_child(slab)
	return root


## One cast-iron counterweight slab, 1.3 wide and a metre high, `thick`
## through (along z), middle at the origin: chamfered corners, a foundry
## panel on the back, lifting lugs on top.
func _cast_slab(thick: float) -> Node3D:
	var slab := Node3D.new()
	var core := Build.box_mesh(Vector3(1.3, 0.84, thick), CW_IRON, 0.6)
	slab.add_child(core)
	# stepped top and bottom, so the stack reads as castings and not one box
	for sy: float in [-1.0, 1.0]:
		var cap := Build.box_mesh(Vector3(1.14, 0.08, thick), CW_IRON, 0.6)
		cap.position.y = sy * 0.46
		slab.add_child(cap)
	var panel := Build.box_mesh(Vector3(0.9, 0.5, 0.02), CW_IRON.lightened(0.06), 0.7)
	panel.position.z = thick * 0.5 + 0.005
	slab.add_child(panel)
	for sx: float in [-0.4, 0.4]:
		var lug := Build.torus_mesh(0.035, 0.07, Color(0.12, 0.12, 0.13), 10)
		lug.rotation.z = PI / 2
		lug.position = Vector3(sx, 0.55, 0)
		slab.add_child(lug)
	return slab


## Fits the counterweight for a tier: the extra slabs go on behind the block
## she came with, held by two long bolts, with the weight stencilled on the
## last one. A finished model named crane_counterweight_<tier> replaces the
## built slabs if there is one.
func set_counterweight(tier: int) -> void:
	counterweight = clampi(tier, 0, CW_KG.size() - 1)
	if _cw_root == null:
		return
	var tonnes := int(roundf(counterweight_kg() / 100.0))
	var key := counterweight * 100000 + tonnes
	if key == _cw_shown:
		return
	_cw_shown = key
	for c in _cw_root.get_children():
		_cw_root.remove_child(c)
		c.queue_free()
	var model := Props.custom_model("crane_counterweight_%d" % counterweight)
	if model != null:
		_cw_root.add_child(model)
		_cw_base.visible = false
		return
	_cw_base.visible = not _custom
	var back := 2.07 if _custom else 2.03  # behind the block she came with (modelled or built)
	var mid_y := MAST_HEIGHT - 0.2
	for i in counterweight:
		var slab := _cast_slab(CW_SLAB - 0.04)
		slab.position = Vector3(0, mid_y, back + CW_SLAB * (i + 0.5))
		_cw_root.add_child(slab)
	if counterweight > 0:
		var run := CW_SLAB * counterweight
		for sx: float in [-0.52, 0.52]:
			for sy: float in [-0.28, 0.28]:
				var bolt := Build.cylinder_mesh(0.03, run + 0.16, Color(0.55, 0.55, 0.57), 8)
				bolt.rotation.x = PI / 2
				bolt.position = Vector3(sx, mid_y + sy, back + run * 0.5 + 0.02)
				_cw_root.add_child(bolt)
				var nut := Build.cylinder_mesh(0.06, 0.05, Color(0.3, 0.3, 0.32), 6)
				nut.rotation.x = PI / 2
				nut.position = Vector3(sx, mid_y + sy, back + run + 0.03)
				_cw_root.add_child(nut)
		# hazard chevrons along the foot of the last slab
		for i in 6:
			var chev := Build.box_mesh(Vector3(0.16, 0.12, 0.015), Color(0.98, 0.78, 0.15) if i % 2 == 0 else Color(0.08, 0.08, 0.08))
			chev.position = Vector3(-0.45 + i * 0.18, mid_y - 0.34, back + run + 0.005)
			_cw_root.add_child(chev)
	if counterweight > 0 or not _custom:
		var cw_label := Label3D.new()
		cw_label.text = ("%dT" % int(roundf(tonnes / 10.0))) if tonnes % 10 == 0 else ("%.1fT" % (tonnes / 10.0))
		cw_label.font_size = 64
		cw_label.outline_size = 0
		cw_label.pixel_size = 0.006
		cw_label.modulate = Color(0.98, 0.78, 0.15)
		cw_label.position = Vector3(0, mid_y + 0.05, back + CW_SLAB * counterweight + (0.012 if counterweight > 0 else -0.005))
		_cw_root.add_child(cw_label)


func counterweight_kg() -> float:
	return float(CW_KG[counterweight])


## Safe working load at a boom radius (see CHART_FULL_RADIUS).
func rated_at(radius: float) -> float:
	var full: float = CHART_FULL_RADIUS[counterweight]
	return capacity_kg * minf(1.0, full / maxf(radius, 0.1))


## Safe working load where the boom is now.
func rated_kg() -> float:
	return rated_at(boom_length)


## The furthest out the boom can carry `kg`.
func radius_for(kg: float) -> float:
	var full: float = CHART_FULL_RADIUS[counterweight]
	return full * capacity_kg / maxf(kg, 1.0)


## What the crane puts on the barge to lean her, as [kg, x, z] weights in
## the scene's axes: the pull on the hoist rope at the boom tip, the boom's
## own weight half way along it, and the counterweight out behind. The barge
## is ballasted for the crane's weight standing at the mast, so the boom and
## counterweight only count for how far off the mast they are (each is paired
## with the same weight taken off at the mast).
func heel_loads() -> Array:
	var out: Array = []
	var here := global_position
	var aft := turret.global_transform.basis.z  # the tail's side of the mast
	var boom_kg := BOOM_KG_PER_M * boom_length
	var boom_at := here - aft * (boom_length * 0.5)
	out.append([boom_kg, boom_at.x, boom_at.z])
	var cw_at := here + aft * float(CW_ARM[counterweight])
	out.append([counterweight_kg(), cw_at.x, cw_at.z])
	out.append([-boom_kg - counterweight_kg(), here.x, here.z])
	if cable_out <= 0.0:
		var tip := tip_global()
		out.append([maxf(tension_kg, 0.0), tip.x, tip.z])
	return out


## How far up the winch can wind it. With a single eye the block and ring ride
## above the load, and need the room under the boom's tip.
func _rope_min() -> float:
	return ROPE_MIN_EYE if attached != null and (attached.get("rigged") as Array).size() == 1 else ROPE_MIN


## Where the rope meets the hook block (it hangs in line with the rope).
func hook_top() -> Vector3:
	return hook.global_position + _rope_dir() * HOOK_TOP


## Where the rope last leaves something on its way down to `p`: the boom tip,
## or the deck edge it's bent over.
func _rope_from(tip: Vector3, p: Vector3) -> Vector3:
	var e := _env.gunwale(tip, p)
	return e if e.is_finite() else tip


## How much rope it takes to reach `p`, round the deck edge if it has to.
func _rope_reach(tip: Vector3, p: Vector3) -> float:
	var from := _rope_from(tip, p)
	return from.distance_to(tip) + from.distance_to(p)


func _rope_dir() -> Vector3:
	var d := _rope_from(tip_global(), hook.global_position) - hook.global_position
	return d.normalized() if d.length() > 0.01 else Vector3.UP


## Lines the hook block up with the rope so it leans as it swings, turns it
## on its swivel so the slings fan out square to it, and with the rope slack
## lets it fall over and lie on whatever it's been set down on.
func _orient_hook(delta: float, pts: Array, eyes: Array, slack: float) -> void:
	var facing := turret.global_transform.basis.z
	var slung := attached != null and pts.size() >= 2
	if slung:
		facing = Rigging.long_way(pts)
		if facing.dot(_swivel) < 0.0:
			facing = -facing
	elif attached != null and eyes.size() == 1:
		# square to the eye, so the ring between them runs through its hole
		var hole: Vector3 = (eyes[0][0] as Transform3D).basis.z
		hole.y = 0.0
		if hole.length_squared() > 0.04:
			facing = hole.normalized()
			if facing.dot(_swivel) < 0.0:
				facing = -facing
	_swivel = _swivel.lerp(facing, 1.0 - exp(-8.0 * delta))
	_swivel = _swivel.normalized() if _swivel.length_squared() > 0.01 else facing

	var at := hook.global_position
	if _tilt < 0.05:
		# which way it'll topple: side on to the swivel, and away from the load
		var over := _swivel.cross(Vector3.UP)
		over.y = 0.0
		_lie = over.normalized() if over.length_squared() > 0.01 else turret.global_transform.basis.x
		if attached != null and _lie.dot(at - attached.global_position) < 0.0:
			_lie = -_lie
		_lie = _best_lie(at, _lie, eyes)
	# on a single eye the hook's held through it, and stays up
	var loose := attached == null or slung
	var over_by := _tilt_wanted(slack) if loose else 0.0
	if over_by > 0.0:
		# with an eye in the way it only goes as far as leaning on that
		for e: Array in eyes:
			var eye: Vector3 = (e[0] as Transform3D).origin
			if _in_the_way(eye - at, _lie):
				var rise := eye.y + 0.07 + HOOK_HIGH.z - _env.support_y(at) - HOOK_REST
				over_by = minf(over_by, atan2((eye - at).dot(_lie), maxf(rise, 0.0)))
	_tilt = lerpf(_tilt, over_by, 1.0 - exp(-5.0 * delta))

	# lying down, it's the ground it's square to and not the rope
	var y := _rope_dir().lerp(Vector3.UP, clampf(_tilt, 0.0, 1.0)).normalized()
	var x := y.cross(_swivel)
	if x.length_squared() < 0.0001:
		x = y.cross(Vector3.UP)
	x = x.normalized()
	var b := Basis(x, y, x.cross(y).normalized())
	if _tilt > 0.001:
		var hinge := y.cross(_lie)
		if hinge.length_squared() > 0.0001:
			b = Basis(hinge.normalized(), _tilt) * b
	# the body's collision ball is up in the block, not round the hook, so
	# set down it has to be sat on its own steel: lifted out of whatever a
	# corner's gone into, and let down as it rolls over
	var sat := clampf(slack / 0.15, 0.0, 1.0)
	if loose and sat > 0.0 and at.y + HOOK_LOW.y < _env.ceiling:
		var room := INF
		for p in Transform3D(b, at) * _hook_outline:
			# nothing this far up is what it's resting on
			if p.y - at.y < 0.3:
				room = minf(room, p.y - _env.support_y(p))
		if room < 0.0:
			at.y -= room * sat
		else:
			at.y -= minf(room, 0.3) * sat * clampf(_tilt / 0.5, 0.0, 1.0)
	if not loose and eyes.size() == 1:
		at = Rigging.hook_over(eyes[0], b)
	_hook_visual.global_transform = Transform3D(b, at)


## Which way to topple: side on if there's something there to lie on, or else
## whichever way has the most under it, so it doesn't hang out over an edge,
## and not on top of a lifting eye if there's anywhere else.
func _best_lie(at: Vector3, want: Vector3, eyes: Array) -> Vector3:
	var under := _env.support_y(at)
	if at.y - under > 1.0:
		return want
	var best := want
	var most := -100
	for k: int in [0, 4, 2, 6, 1, 7, 3, 5]:
		var dir := want.rotated(Vector3.UP, k * PI * 0.25)
		var held := 0
		for reach: float in [0.35, 0.6, 0.85]:
			if absf(_env.support_y(at + dir * reach) - under) < 0.3:
				held += 3
		for e: Array in eyes:
			if _in_the_way((e[0] as Transform3D).origin - at, dir):
				held -= 1
		if held > most:
			most = held
			best = dir
	return best


## Whether something this far off would be under the block if it fell along `dir`.
func _in_the_way(off: Vector3, dir: Vector3) -> bool:
	var along := off.dot(dir)
	return along > 0.3 and along < 1.0 and absf(off.dot(dir.cross(Vector3.UP))) < 0.3


## How far over the block wants to be lying, in radians from upright.
func _tilt_wanted(slack: float) -> float:
	if slack < 0.05 or _hook_speed > 0.6:
		return 0.0
	# only once it's down on something
	var at := hook.global_position
	if at.y - _env.support_y(at) > 0.45:
		return 0.0
	return clampf(slack / 0.5, 0.0, 1.0) * 1.45


## A proper crane hook: a yellow sheave block with the rope going over its
## pulley, a swivel, and a forged J hook with a safety latch. The origin is
## the throat of the hook, where a sling sits.
func _build_hook_block() -> Node3D:
	var custom := Props.custom_model("crane_hook")
	if custom != null:
		custom.name = "HookVisual"
		return custom
	var root := Node3D.new()
	root.name = "HookVisual"
	var yellow := Color(1.0, 0.76, 0.08)
	var steel := Color(0.3, 0.3, 0.32)
	var black := Color(0.08, 0.08, 0.08)
	for sx in [-0.13, 0.13]:
		var plate := Build.box_mesh(Vector3(0.05, 0.5, 0.42), yellow, 0.5)
		plate.position = Vector3(sx, 0.63, 0)
		root.add_child(plate)
		for k in 2:
			var stripe := Build.box_mesh(Vector3(0.052, 0.07, 0.5), black)
			stripe.position = Vector3(sx, 0.5 + k * 0.16, 0)
			stripe.rotation.x = 0.6
			stripe.scale = Vector3(1, 1, 0.82)
			root.add_child(stripe)
		var bolt := Build.cylinder_mesh(0.05, 0.03, Color(0.75, 0.6, 0.3), 10)
		bolt.rotation.z = PI / 2
		bolt.position = Vector3(sx * 1.2, 0.7, 0)
		root.add_child(bolt)
	var sheave := Build.cylinder_mesh(0.17, 0.16, steel, 18)
	sheave.rotation.z = PI / 2
	sheave.position = Vector3(0, 0.7, 0)
	root.add_child(sheave)
	var groove := Build.torus_mesh(0.14, 0.18, black, 18)
	groove.rotation.z = PI / 2
	groove.position = sheave.position
	root.add_child(groove)
	var top_bar := Build.box_mesh(Vector3(0.32, 0.07, 0.16), yellow.darkened(0.2))
	top_bar.position = Vector3(0, 0.9, 0)
	root.add_child(top_bar)
	var cross := Build.box_mesh(Vector3(0.34, 0.1, 0.24), yellow.darkened(0.3))
	cross.position = Vector3(0, 0.36, 0)
	root.add_child(cross)
	# swivel and nut
	var swivel := Build.cylinder_mesh(0.05, 0.14, steel, 10)
	swivel.position = Vector3(0, 0.25, 0)
	root.add_child(swivel)
	var nut := Build.cylinder_mesh(0.075, 0.05, steel.darkened(0.2), 6)
	nut.position = Vector3(0, 0.3, 0)
	root.add_child(nut)
	# the J: straight shank, then round the bottom and up to a blunt point
	var forged := steel.darkened(0.15)
	var pts := [Vector3(0, 0.2, 0), Vector3(0, 0.07, 0)]
	var c := Vector3(0.1, 0.07, 0)
	for k in range(1, 11):
		var a := PI + k * (PI * 1.3 / 10.0)
		pts.append(c + Vector3(cos(a), sin(a), 0) * 0.1)
	for k in pts.size() - 1:
		var r := lerpf(0.045, 0.024, float(k) / (pts.size() - 2))
		_hook_seg(root, pts[k], pts[k + 1], r, forged)
	var tip := Build.sphere_mesh(0.026, forged, 8)
	tip.position = pts[pts.size() - 1]
	root.add_child(tip)
	# spring latch across the mouth
	var latch := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.015, 1.0, 0.03)
	latch.mesh = lm
	latch.material_override = Build.mat(Color(0.75, 0.75, 0.78), 0.4, 0.6)
	var la: Vector3 = Vector3(0.0, 0.17, 0)
	var lb: Vector3 = pts[pts.size() - 1] + Vector3(-0.01, 0.01, 0)
	latch.transform = _seg_xf(la, lb, 1.0)
	root.add_child(latch)
	return root


func _hook_seg(parent: Node3D, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	var seg := Build.cylinder_mesh(r, 1.0, color, 8)
	seg.transform = _seg_xf(a, b, 1.0)
	parent.add_child(seg)
	var joint := Build.sphere_mesh(r, color, 8)
	joint.position = b
	parent.add_child(joint)


func _seg_xf(a: Vector3, b: Vector3, thickness: float) -> Transform3D:
	var d := b - a
	var y := d.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	return Transform3D(Basis(x * thickness, y * d.length(), z * thickness), (a + b) * 0.5)


## Swap the built base, mast, boom and cab shell for the finished model. The
## cab's seat, sticks and gauges, the rope and the hook stay as they are.
func _use_custom_model() -> void:
	var model := Props.custom_model("crane")
	if model == null:
		return
	var body := model.get_child(0) as Node3D
	var c_turret := body.find_child("Turret", true, false) as Node3D
	if c_turret == null:
		return
	var names := ["Boom2", "Boom3", "Boom4", "Boom5", "Tip"]
	for n in names:
		var b := c_turret.find_child(n, true, false) as Node3D
		if b == null:
			return
		_c_booms.append(b)
		_c_boom_z.append(b.position.z)
	# hide what the model replaces
	for c in get_children():
		if c is GeometryInstance3D and not (c as Node3D).top_level:
			(c as GeometryInstance3D).visible = false
	for c in turret.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visible = false
	for c in _boom_tip.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visible = false
	var cab := turret.get_node_or_null("Cab")
	if cab != null:
		for c in cab.get_children():
			if c.has_meta("shell") and c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = false
	# base stays on the deck, the upper works turn with our turret
	c_turret.owner = null
	c_turret.get_parent().remove_child(c_turret)
	c_turret.position = Vector3.ZERO
	turret.add_child(c_turret)
	model.name = "CraneModel"
	add_child(model)
	_custom = true
	_cw_base.visible = false
	_apply_turret()


## Colliders to match what's drawn: the round plinth and the mast, which the
## crew and a swinging load both ought to bump into.
func _fit_colliders() -> void:
	var base := get_node_or_null("Base") as StaticBody3D
	if base != null and _custom:
		# the modelled plinth is a drum a touch over a metre in radius
		for c in base.get_children():
			if c is CollisionShape3D:
				var drum := CylinderShape3D.new()
				drum.radius = 1.0
				drum.height = 0.56
				(c as CollisionShape3D).shape = drum
		base.position = Vector3(0, 0.28, 0)
	var mast := StaticBody3D.new()
	mast.name = "Mast"
	var shape := CollisionShape3D.new()
	var column := CylinderShape3D.new()
	column.radius = 0.42
	column.height = MAST_HEIGHT - 0.6
	shape.shape = column
	mast.add_child(shape)
	mast.position = Vector3(0, 0.6 + column.height * 0.5, 0)
	add_child(mast)
	# and the cab, which swings round with the jib
	var cab := turret.get_node("Cab") as Node3D
	var box := BoxShape3D.new()
	box.size = Vector3(1.44, 2.0, 1.7)
	Solid.moving(cab, [box]).position = Vector3(0, 1.04, 0)


func _build_cab(steel: Color, dark: Color) -> void:
	# Open-sided cab: roof, back wall and two front pillars. The pillars and
	# boom get in the way of the operator's view on purpose, that's the
	# spotter's job.
	var cab := Node3D.new()
	cab.name = "Cab"
	cab.position = Vector3(1.3, 0.0, 0.2)
	turret.add_child(cab)
	var floor_plate := Build.box_mesh(Vector3(1.4, 0.1, 1.6), dark)
	floor_plate.position = Vector3(0, 0.05, 0)
	floor_plate.set_meta("shell", true)
	cab.add_child(floor_plate)
	var roof := Build.box_mesh(Vector3(1.5, 0.12, 1.7), steel)
	roof.position = Vector3(0, 2.0, 0)
	roof.set_meta("shell", true)
	cab.add_child(roof)
	var back := Build.box_mesh(Vector3(1.4, 1.9, 0.1), steel.darkened(0.2))
	back.position = Vector3(0, 1.0, 0.8)
	back.set_meta("shell", true)
	cab.add_child(back)
	for px in [-0.68, 0.68]:
		var pillar := Build.box_mesh(Vector3(0.12, 1.9, 0.12), steel.darkened(0.2))
		pillar.position = Vector3(px, 1.0, -0.78)
		pillar.set_meta("shell", true)
		cab.add_child(pillar)
	var pane := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.24, 1.0, 0.03)
	pane.mesh = pm
	pane.material_override = Build.glass(Color(0.6, 0.8, 0.9, 0.18))
	pane.position = Vector3(0, 1.35, -0.78)
	pane.set_meta("shell", true)
	cab.add_child(pane)
	_build_cab_interior(cab, steel, dark)

	_cab_seat = Marker3D.new()
	_cab_seat.position = Vector3(0, 0.1, 0.25)
	cab.add_child(_cab_seat)
	_cab_exit = Marker3D.new()
	_cab_exit.position = Vector3(1.3, 0.2, 0.0)
	cab.add_child(_cab_exit)


## Seat with joysticks on the armrests, a dashboard of gauges, and the clutter
## of someone who's spent far too long up here.
func _build_cab_interior(cab: Node3D, steel: Color, dark: Color) -> void:
	var first := cab.get_child_count()
	# chequer-plate floor with a yellow lip
	var tread := Build.box_mesh(Vector3(1.36, 0.02, 1.56), Color(0.32, 0.32, 0.34), 0.5)
	tread.position = Vector3(0, 0.11, 0)
	tread.set_meta("shell", true)
	cab.add_child(tread)
	for k in 7:
		var bump := Build.box_mesh(Vector3(1.3, 0.012, 0.03), Color(0.4, 0.4, 0.42), 0.4)
		bump.position = Vector3(0, 0.125, -0.65 + k * 0.21)
		cab.add_child(bump)
	var lip := Build.box_mesh(Vector3(1.42, 0.06, 0.06), Color(0.98, 0.78, 0.15))
	lip.position = Vector3(0, 0.12, -0.8)
	lip.set_meta("shell", true)
	cab.add_child(lip)
	# half-height side panels with glass above
	for sx in [-0.7, 0.7]:
		var panel := Build.box_mesh(Vector3(0.06, 0.8, 1.5), steel.darkened(0.2))
		panel.position = Vector3(sx, 0.5, 0)
		panel.set_meta("shell", true)
		cab.add_child(panel)
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.03, 0.95, 1.4)
		side.mesh = sm
		side.material_override = Build.glass(Color(0.6, 0.8, 0.9, 0.14))
		side.position = Vector3(sx, 1.4, 0)
		side.set_meta("shell", true)
		cab.add_child(side)
	# the operator's seat
	var cushion_col := Color(0.15, 0.15, 0.17)
	var post := Build.cylinder_mesh(0.05, 0.3, dark, 8)
	post.position = Vector3(0, 0.27, 0.3)
	cab.add_child(post)
	var cushion := Build.box_mesh(Vector3(0.52, 0.12, 0.5), cushion_col, 0.9)
	cushion.position = Vector3(0, 0.46, 0.3)
	cab.add_child(cushion)
	var backrest := Build.box_mesh(Vector3(0.52, 0.62, 0.1), cushion_col, 0.9)
	backrest.position = Vector3(0, 0.82, 0.58)
	backrest.rotation.x = -0.12
	cab.add_child(backrest)
	var patch := Build.box_mesh(Vector3(0.16, 0.12, 0.01), Color(0.75, 0.6, 0.35))
	patch.position = Vector3(0.12, 0.9, 0.52)
	patch.rotation = Vector3(-0.12, 0, 0.3)
	cab.add_child(patch)  # duct-tape repair
	_sticks.clear()
	for sx in [-0.34, 0.34]:
		var arm := Build.box_mesh(Vector3(0.12, 0.08, 0.46), cushion_col)
		arm.position = Vector3(sx, 0.66, 0.24)
		cab.add_child(arm)
		var base := Build.box_mesh(Vector3(0.14, 0.06, 0.14), dark)
		base.position = Vector3(sx, 0.72, 0.1)
		cab.add_child(base)
		var pivot := Node3D.new()
		pivot.position = Vector3(sx, 0.75, 0.1)
		cab.add_child(pivot)
		var stick := Build.cylinder_mesh(0.02, 0.24, Color(0.2, 0.2, 0.22), 8)
		stick.position.y = 0.12
		pivot.add_child(stick)
		var knob := Build.sphere_mesh(0.045, Color(0.8, 0.12, 0.08) if sx > 0 else Color(0.12, 0.12, 0.12), 10)
		knob.position.y = 0.25
		knob.scale = Vector3(1, 1.3, 1)
		pivot.add_child(knob)
		_sticks.append(pivot)
	# dashboard
	var desk := Build.box_mesh(Vector3(1.26, 0.06, 0.36), dark, 0.6)
	desk.position = Vector3(0, 0.98, -0.58)
	desk.rotation.x = 0.45
	cab.add_child(desk)
	var desk_front := Build.box_mesh(Vector3(1.26, 0.86, 0.06), steel.darkened(0.3))
	desk_front.position = Vector3(0, 0.55, -0.72)
	desk_front.set_meta("shell", true)
	cab.add_child(desk_front)
	# LOAD: pull on the rope against what the crane and slings can take.
	# STUCK: what it'll take to pull it free, same scale. SLINGS: rigged
	# against how many it needs.
	var dials := [[-0.38, "LOAD"], [0.0, "STUCK"], [0.38, "SLINGS"]]
	for d in dials:
		var face := Build.cylinder_mesh(0.085, 0.02, Color(0.95, 0.92, 0.82), 20)
		face.position = Vector3(d[0], 1.0, -0.57)
		face.rotation.x = 0.45
		cab.add_child(face)
		var bezel := Build.torus_mesh(0.08, 0.1, Color(0.75, 0.6, 0.3), 20)
		bezel.position = face.position
		bezel.rotation.x = face.rotation.x
		cab.add_child(bezel)
		var needle_pivot := Node3D.new()
		needle_pivot.position = face.position + Vector3(0, 0.012, 0.005)
		needle_pivot.rotation.x = 0.45
		cab.add_child(needle_pivot)
		var needle := Build.box_mesh(Vector3(0.008, 0.004, 0.07), Color(0.8, 0.1, 0.05))
		needle.position = Vector3(0, 0.0, -0.03)
		var spin := Node3D.new()
		needle_pivot.add_child(spin)
		spin.add_child(needle)
		_needles.append(spin)
		var tag := Label3D.new()
		tag.text = str(d[1])
		tag.font_size = 22
		tag.outline_size = 4
		tag.pixel_size = 0.0014
		tag.position = face.position + Vector3(0, 0.085, -0.045)
		tag.rotation.x = -0.45
		tag.modulate = Color(1.0, 0.95, 0.8)
		cab.add_child(tag)
		_dial_tags.append(tag)
	# red STALL lamp, lights up when the winch can't take any more
	_stall_lamp_mat = StandardMaterial3D.new()
	_stall_lamp_mat.albedo_color = Color(0.35, 0.05, 0.03)
	_stall_lamp_mat.emission_enabled = true
	_stall_lamp_mat.emission = Color(1.0, 0.1, 0.05)
	_stall_lamp_mat.emission_energy_multiplier = 0.0
	var lamp := MeshInstance3D.new()
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.03
	lamp_mesh.height = 0.04
	lamp.mesh = lamp_mesh
	lamp.material_override = _stall_lamp_mat
	lamp.position = Vector3(0.56, 1.04, -0.52)
	cab.add_child(lamp)
	var go_lamp := Build.sphere_mesh(0.025, Color(0.2, 0.9, 0.3), 8)
	_go_lamp_mat = StandardMaterial3D.new()
	_go_lamp_mat.albedo_color = Color(0.1, 0.3, 0.12)
	_go_lamp_mat.emission_enabled = true
	_go_lamp_mat.emission = Color(0.2, 0.9, 0.3)
	_go_lamp_mat.emission_energy_multiplier = 0.0
	go_lamp.material_override = _go_lamp_mat
	go_lamp.position = Vector3(-0.56, 1.04, -0.52)
	cab.add_child(go_lamp)
	# little green screen above the dials saying what's going on with the lift
	var bezel_box := Build.box_mesh(Vector3(0.56, 0.16, 0.03), Color(0.08, 0.08, 0.08))
	bezel_box.position = Vector3(0, 1.22, -0.66)
	bezel_box.rotation.x = -0.25
	cab.add_child(bezel_box)
	_screen = Label3D.new()
	_screen.font_size = 30
	_screen.outline_size = 0
	_screen.pixel_size = 0.0012
	_screen.modulate = Color(0.45, 1.0, 0.5)
	_screen.shaded = false
	_screen.position = bezel_box.position + Vector3(0, 0, 0.018)
	_screen.rotation.x = -0.25
	_screen.text = "NO LOAD"
	cab.add_child(_screen)
	# and under the words, the strain meter: a lit bar that fills toward a
	# red end stop, with a row of pips to read it against
	var lit := func(size: Vector3, color: Color, energy: float) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		mi.mesh = box
		# flat colour, like the lettering on the screen
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color * energy
		m.albedo_color.a = 1.0
		mi.material_override = m
		return mi
	var bar_home := Node3D.new()
	bar_home.position = bezel_box.position + Vector3(0, -0.105, 0.012)
	bar_home.rotation.x = -0.25
	cab.add_child(bar_home)
	var track := lit.call(Vector3(SCREEN_BAR_W + 0.02, 0.034, 0.012), Color(0.04, 0.05, 0.04), 1.0) as MeshInstance3D
	bar_home.add_child(track)
	_screen_bar = lit.call(Vector3(SCREEN_BAR_W, 0.02, 0.004), Color(0.45, 1.0, 0.5), 1.0) as MeshInstance3D
	_screen_bar.position = Vector3(0, 0, 0.008)
	_screen_bar_mat = _screen_bar.material_override
	bar_home.add_child(_screen_bar)
	for k in 11:
		var tall := 0.03 if k == 6 or k == 10 else 0.012
		var pip := lit.call(Vector3(0.004, tall, 0.004), Color(1.0, 0.35, 0.3) if k >= 6 else Color(0.45, 1.0, 0.5), 0.8) as MeshInstance3D
		pip.position = Vector3((k / 10.0 - 0.5) * SCREEN_BAR_W, 0.0, 0.011)
		bar_home.add_child(pip)
		_screen_pips.append(pip)
	# a mug of something, and a sign nobody obeys
	var mug := Build.cylinder_mesh(0.04, 0.09, Color(0.85, 0.85, 0.8), 10)
	mug.position = Vector3(0.52, 1.07, -0.45)
	cab.add_child(mug)
	var tea := Build.cylinder_mesh(0.036, 0.01, Color(0.35, 0.2, 0.1), 10)
	tea.position = mug.position + Vector3(0, 0.04, 0)
	cab.add_child(tea)
	var sign := Label3D.new()
	sign.text = "DAYS WITHOUT\nSWEARING: 0"
	sign.font_size = 26
	sign.outline_size = 0
	sign.modulate = Color(0.1, 0.1, 0.1)
	sign.pixel_size = 0.0025
	sign.position = Vector3(-0.66, 1.62, -0.05)
	sign.rotation.y = PI / 2
	cab.add_child(sign)
	var sign_back := Build.box_mesh(Vector3(0.01, 0.16, 0.3), Color(0.98, 0.85, 0.2))
	sign_back.position = Vector3(-0.665, 1.62, -0.05)
	cab.add_child(sign_back)
	# fish-shaped air freshener, dangling from the roof
	_freshener = Node3D.new()
	_freshener.position = Vector3(0.58, 1.95, -0.62)  # up in the corner, out of the sightline
	cab.add_child(_freshener)
	var string := Build.cylinder_mesh(0.003, 0.18, Color(0.9, 0.9, 0.9), 4)
	string.position.y = -0.09
	_freshener.add_child(string)
	var fish := Build.sphere_mesh(0.05, Color(0.2, 0.75, 0.4), 8)
	fish.scale = Vector3(1.6, 1.0, 0.25)
	fish.position.y = -0.21
	_freshener.add_child(fish)
	var tail := Build.box_mesh(Vector3(0.04, 0.06, 0.01), Color(0.2, 0.75, 0.4))
	tail.position = Vector3(0.09, -0.21, 0)
	tail.rotation.z = 0.785
	_freshener.add_child(tail)
	var cab_light := OmniLight3D.new()
	cab_light.light_color = Color(1.0, 0.85, 0.6)
	cab_light.light_energy = 0.6
	cab_light.omni_range = 2.2
	cab_light.position = Vector3(0, 1.85, 0)
	cab.add_child(cab_light)
	# the modelled cab has its own screen surround
	var keep: Array = [lamp, go_lamp, _screen, track, _screen_bar]
	keep.append_array(_dial_tags)
	keep.append_array(_screen_pips)
	_use_custom_cab(cab, first, keep)


## Swaps the built seat, desk, dials and clutter for the modelled cab, keeping
## the live needles, lamps and the dangling fish.
func _use_custom_cab(cab: Node3D, first: int, keep: Array) -> void:
	var model := Props.custom_model("crane_cab")
	if model == null:
		return
	for i in range(first, cab.get_child_count()):
		var c := cab.get_child(i)
		if c is GeometryInstance3D and not keep.has(c):
			(c as GeometryInstance3D).visible = false
	cab.add_child(model)
	var sticks: Array[Node3D] = []
	for n in ["StickL", "StickR"]:
		var stick := model.find_child(n, true, false) as Node3D
		if stick != null:
			sticks.append(stick)
	if sticks.size() == 2:
		for old in _sticks:
			old.visible = false
		_sticks = sticks


var _last_yaw := 0.0
var _last_boom := 8.0
var _last_rope_len := 5.0


## Joysticks lean with what the crane's doing, gauges follow the load.
func _animate_cab(delta: float) -> void:
	if _sticks.is_empty():
		return
	var d := maxf(delta, 0.0001)
	var swing := clampf(wrapf(yaw - _last_yaw, -PI, PI) / d / SWING_SPEED, -1, 1)
	var boom := clampf((boom_length - _last_boom) / d / BOOM_SPEED, -1, 1)
	var reel := clampf((_last_rope_len - rope_length) / d / maxf(winch_speed, 0.1), -1, 1)
	_last_yaw = yaw
	_last_boom = boom_length
	_last_rope_len = rope_length
	var t := 1.0 - exp(-12.0 * delta)
	_sticks[0].rotation.z = lerpf(_sticks[0].rotation.z, swing * 0.4, t)
	_sticks[0].rotation.x = lerpf(_sticks[0].rotation.x, -boom * 0.4, t)
	_sticks[1].rotation.x = lerpf(_sticks[1].rotation.x, -reel * 0.4, t)
	var st := lift_status()
	var gauge := func(k: float) -> float: return 2.2 - clampf(k, 0.0, 1.2) * 3.6
	# the load needle chatters against its pin as the gear's overworked
	var now := Time.get_ticks_msec() / 1000.0
	var chatter := (sin(now * 61.0) + sin(now * 37.0 + 1.3)) * 0.06 * clampf(strain * 1.5, 0.0, 1.0)
	_needles[0].rotation.y = lerpf(_needles[0].rotation.y, gauge.call(st["load_k"]), t) + chatter
	_needles[1].rotation.y = lerpf(_needles[1].rotation.y, gauge.call(st["stuck_k"]), t)
	_needles[2].rotation.y = lerpf(_needles[2].rotation.y, gauge.call(st["sling_k"]), t)
	# everything that flashes does it faster once it's about to go
	var about := strain >= STRAIN_WARN
	var blink := fmod(Time.get_ticks_msec() / (125.0 if about else 250.0), 2.0) < 1.0
	var level: int = st["level"]
	_stall_lamp_mat.emission_energy_multiplier = 3.0 if (level == 2 and blink) or (stalled and blink) else (4.0 if about and blink else 0.0)
	if _screen_bar != null:
		var fill := clampf(strain, 0.0, 1.0)
		_screen_bar.visible = fill > 0.01
		_screen_bar.scale.x = maxf(fill, 0.01)
		_screen_bar.position.x = (fill - 1.0) * SCREEN_BAR_W * 0.5
		var hue := Color(0.45, 1.0, 0.5).lerp(Color(1.0, 0.75, 0.25), smoothstep(0.15, 0.5, fill)).lerp(Color(1.0, 0.3, 0.25), smoothstep(0.5, 0.75, fill))
		_screen_bar_mat.albedo_color = hue if not about or blink else hue.darkened(0.45)
	_go_lamp_mat.emission = Color(0.2, 0.9, 0.3) if level == 0 else Color(1.0, 0.65, 0.1)
	_go_lamp_mat.emission_energy_multiplier = 0.0 if attached == null else (2.0 if level == 0 else (2.5 if blink else 0.3))
	if _screen != null and st["text"] != _screen_text:
		_screen_text = st["text"]
		_screen.text = _screen_text
		_screen.modulate = [Color(0.45, 1.0, 0.5), Color(1.0, 0.75, 0.25), Color(1.0, 0.35, 0.3)][level]
	if _screen != null:
		_screen.visible = blink or strain < STRAIN_WARN
	_freshener.rotation.z = sin(Time.get_ticks_msec() / 700.0) * 0.15 - swing * 0.3


## What the dashboard shows about the load on the hook: gauge readings
## (0..1, past 1 means over the limit), a lamp level (0 fine, 1 needs
## something doing, 2 can't lift), a short message for the screen and "fix",
## the same thing in full: what's wrong and what to do about it. "strain" is
## how close overloaded gear is to breaking.
func lift_status() -> Dictionary:
	var out := {"load_k": 0.0, "stuck_k": 0.0, "sling_k": 0.0, "level": 0, "text": "NO LOAD\nclip the hook on", "fix": "", "strain": 0.0}
	var s := attached
	if cable_out > 0.0:
		_say(out, 2, "CABLE PARTED\nreeving a new hook", "")
		return out
	if s == null or not s.has_method("required_pull_kg"):
		return out
	var consts: Dictionary = s.get_script().get_script_constant_map()
	var wll: float = consts.get("SLING_WLL_KG", 1400.0)
	var free_at: float = consts.get("FREE_AT", 0.35)
	var slings: int = maxi(s.get("rigged").size(), 1)
	var sling_cap: float = s.call("sling_limit_kg", slings)
	var rated := rated_kg()
	var limit := minf(rated, sling_cap)
	var need: float = s.call("required_pull_kg")
	var dry: float = s.get("dry_mass")
	var buried: bool = s.get("buried")
	var both_ends: bool = s.call("ends_rigged")
	var dug: float = s.get("dig")
	var needed := 1 if is_inf(sling_cap) else maxi(int(ceilf(need / wll)), 1)
	if not both_ends:
		needed = maxi(needed, 2)
	var more := needed - slings
	out["load_k"] = tension_kg / maxf(limit, 1.0)
	out["stuck_k"] = need / maxf(limit, 1.0)
	out["sling_k"] = float(slings) / float(needed)
	if dry > capacity_kg:
		_say(out, 2, "TOO HEAVY\n%.1f t, crane takes %.1f t" % [dry / 1000.0, capacity_kg / 1000.0],
			"Too heavy for this crane.\nBuy more crane capacity.")
	elif not both_ends:
		# hooked at one end it only tips up, so nothing the winch does counts
		if tension_kg > 1.0:
			out["load_k"] = 1.2
		if max_slings < 2:
			_say(out, 2, "NEEDS 2 SLINGS\nbuy better rigging", "Long loads need a sling at each end.\nBuy the two-leg sling.")
		elif not s.call("ends_exposed"):
			_say(out, 2, "OTHER END BURIED\ndig it out and hook it", "It only tips up on one end.\nDig out the other end and hook it.")
		else:
			_say(out, 2, "HOOK BOTH ENDS\nwon't lift on one", "It only tips up on one end.\nHook the other end too.")
	elif buried and not s.call("can_break_free"):
		out["stuck_k"] = maxf(out["stuck_k"], 1.1)
		_say(out, 2, "STILL BURIED\n%d%% dug, needs %d%%" % [int(dug * 100.0), int(free_at * 100.0)],
			"The mud's still got hold of it.\nDig round it to %d%%." % int(free_at * 100.0))
	elif buried and need > capacity_kg:
		_say(out, 2, "TOO STUCK\nneeds %.1f t: dig more" % (need / 1000.0),
			"Takes %.1f t to pull free, crane\nmanages %.1f t. Dig more mud away." % [need / 1000.0, capacity_kg / 1000.0])
	elif dry > rated:
		_say(out, 2, "TOO FAR OUT\n%.1f t at %.0f m, takes %.1f t" % [dry / 1000.0, boom_length, rated / 1000.0],
			"Off the load chart: at %.0f m she lifts %.1f t.\nBoom in to %.0f m, or fit a heavier counterweight." % [boom_length, rated / 1000.0, floorf(radius_for(dry))])
	elif buried and need > rated:
		_say(out, 2, "TOO FAR OUT\nneeds %.1f t, %.1f t at %.0f m" % [need / 1000.0, rated / 1000.0, boom_length],
			"Takes %.1f t to pull free, and at %.0f m she\nmanages %.1f t. Dig more, boom in, or fit a heavier counterweight." % [need / 1000.0, boom_length, rated / 1000.0])
	elif not buried and need > limit and dry <= limit:
		_say(out, 1, "FULL OF MUD\nhold still, let it drain", "Too heavy with the mud inside.\nHold still and let it drain.")
	elif need > sling_cap and needed > max_slings:
		if buried and int(ceilf((need - s.call("suction_kg")) / wll)) <= max_slings:
			_say(out, 2, "SLINGS TOO WEAK\ndig more: %.1f of %.1f t" % [sling_cap / 1000.0, need / 1000.0],
				"Slings hold %.1f t, it takes %.1f t.\nDig more or buy better rigging." % [sling_cap / 1000.0, need / 1000.0])
		else:
			_say(out, 2, "NEEDS %d SLINGS\nbuy better rigging" % needed, "Takes %d slings, we've got %d.\nBuy better rigging." % [needed, max_slings])
	elif need > sling_cap:
		if s.call("exposed_count") < needed:
			_say(out, 2, "NEEDS %d SLINGS\ndig out a hook point" % needed, "Wants %d more sling%s, but the hook\npoints are buried. Dig one out." % [more, "" if more == 1 else "s"])
		else:
			_say(out, 2, "RIG %d MORE SLING%s\n%.1f t on %d" % [more, "" if more == 1 else "S", need / 1000.0, slings],
				"Slings hold %.1f t, it takes %.1f t.\nHook %d more point%s." % [sling_cap / 1000.0, need / 1000.0, more, "" if more == 1 else "s"])
	elif buried:
		out["text"] = "READY\nhold R to pull free"
	else:
		out["text"] = "LIFTING %.1f t\n%s" % [tension_kg / 1000.0, "mud draining" if float(s.get("slop_kg")) > 1.0 else "steady"]
	if absf(list_deg) >= BargeMotion.LIST_CAUTION:
		var bad := absf(list_deg) >= BargeMotion.LIST_WARN
		var lvl := 2 if bad else 1
		var said: String = out["fix"]
		var note := "Barge listing %.0f°: swing it inboard or fit a heavier counterweight." % absf(list_deg)
		if int(out["level"]) < lvl:
			_say(out, lvl, "BARGE LISTING %.0f°\nswing it inboard" % absf(list_deg), note)
			if not said.is_empty():
				out["fix"] = "%s\n%s" % [note, said]
		elif said.is_empty():
			out["fix"] = note
	out["strain"] = strain
	if strain > 0.03:
		var sling := weak_link() == "sling"
		var was: String = out["fix"]
		if strain >= STRAIN_WARN:
			_say(out, 2, "ABOUT TO GO\nEASE OFF!",
				"The %s about to go! Ease off the winch!" % ("sling's" if sling else "cable's"))
		else:
			_say(out, maxi(int(out["level"]), 1), "STRAINED\n%s" % ("ease off or rig another sling" if sling else "ease off the winch"),
				"The %s past %s safe load. Ease off%s." % ["slings are" if sling else "cable's", "their" if sling else "its", " or rig another sling" if sling else ""])
		if not was.is_empty():
			out["fix"] = "%s\n%s" % [out["fix"], was]
	return out


## Everything the operator's instrument cluster draws (see CraneGauge), in
## one go: the pull against the working and breaking loads of whatever's
## weakest, the strain meter, the slings, the load chart and the barge's list.
func gauge_state() -> Dictionary:
	var st := lift_status()
	var work := rated_kg()
	var parts_at := capacity_kg * CABLE_BREAK_FACTOR
	var rigged := 0
	var needed := 0
	var points := 0
	var balance := -1.0
	var mud := 0.0
	var s := attached
	if s != null and s.has_method("sling_break_kg"):
		rigged = (s.get("rigged") as Array).size()
		points = (s.get("points") as Array).size()
		var n := maxi(rigged, 1)
		var wll: float = s.call("sling_limit_kg", n)
		if not is_inf(wll):
			work = minf(work, wll)
			parts_at = minf(parts_at, float(s.call("sling_break_kg", n)))
			needed = int(s.call("slings_needed"))
			if s.call("is_long"):
				needed = maxi(needed, 2)
		else:
			needed = 1
		balance = s.call("balance")
		mud = s.get("slop_kg")
	var head := ""
	if cable_out > 0.0:
		head = "CABLE PARTED"
	elif strain >= STRAIN_WARN:
		head = "EASE OFF!"
	elif stalled:
		head = "WINCH STALLED"
	elif not (st["fix"] as String).is_empty():
		head = "STRAINED" if strain > 0.03 else ("WON'T LIFT YET" if int(st["level"]) >= 2 else "STEADY NOW")
	return {
		"load_kg": maxf(tension_kg, 0.0), "work_kg": work, "break_kg": parts_at, "cap_kg": capacity_kg,
		"rated_kg": rated_kg(), "strain": strain, "warn": STRAIN_WARN, "stalled": stalled,
		"level": st["level"], "head": head, "fix": st["fix"], "weak": weak_link(),
		"attached": attached != null, "slings": max_slings, "rigged": rigged, "needed": needed, "points": points,
		"leg_heats": leg_heats, "sling_heat": sling_heat, "cable_heat": cable_heat,
		"list_deg": list_deg, "list_caution": BargeMotion.LIST_CAUTION, "list_warn": BargeMotion.LIST_WARN,
		"boom": boom_length, "boom_min": BOOM_MIN, "boom_max": boom_max, "rope": rope_length,
		"full_radius": float(CHART_FULL_RADIUS[counterweight]),
		"balance": balance, "mud_kg": mud, "cable_out": cable_out,
	}


func _say(out: Dictionary, level: int, text: String, fix: String) -> void:
	out["level"] = level
	out["text"] = text
	out["fix"] = fix


## Puts the turret and hook where the current yaw/boom/rope say (after a load).
func reset_hook() -> void:
	_apply_turret()
	hook.global_position = tip_global() - Vector3(0, rope_length + HOOK_TOP - 0.1, 0)
	hook.linear_velocity = Vector3.ZERO
	_hook_fall = Vector3.ZERO


## How much hoist rope there is: the tower crane carries more, for the drop.
func rope_max() -> float:
	return ROPE_MAX + (TOWER_H if tower else 0.0)


## Stands the crane on its tower (the top capacity upgrade) or back on the deck.
func set_tower(on: bool) -> void:
	if on == tower:
		return
	tower = on
	if not is_node_ready():
		return
	if _tower_root != null:
		_tower_root.queue_free()
		_tower_root = null
		_lift = null
	var lift_by := TOWER_H if on else 0.0
	turret.position.y = 0.6 + lift_by
	var mast := get_node_or_null("Mast") as Node3D
	if mast != null:
		mast.position.y = 0.6 + (MAST_HEIGHT - 0.6) * 0.5 + lift_by
	# step out beside the cab, onto the platform, not off into thin air
	_cab_exit.position = Vector3(0.95, 0.2, 0.0) if on else Vector3(1.3, 0.2, 0.0)
	rope_length = minf(rope_length + lift_by, rope_max())
	if on:
		_build_tower()


func _build_tower() -> void:
	var steel := Color(0.95, 0.7, 0.12)
	var dark := Color(0.18, 0.18, 0.2)
	var rail_col := Color(0.98, 0.78, 0.15)
	_tower_root = Node3D.new()
	_tower_root.name = "Tower"
	add_child(_tower_root)
	var top := 0.6 + TOWER_H
	# lattice tower: four chords, a girt every metre and a diagonal in each bay
	var w := 0.72
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var chord := Build.box_mesh(Vector3(0.16, TOWER_H, 0.16), steel)
			chord.position = Vector3(cx * w, 0.6 + TOWER_H * 0.5, cz * w)
			_tower_root.add_child(chord)
	var bays := int(TOWER_H)
	var bay_h := TOWER_H / bays
	var diag := sqrt(w * 2.0 * w * 2.0 + bay_h * bay_h)
	for i in bays + 1:
		var y := 0.6 + i * bay_h
		for face in 4:
			var girt := Build.box_mesh(Vector3(w * 2.0, 0.08, 0.08), steel.darkened(0.1))
			var brace := Build.box_mesh(Vector3(0.06, diag, 0.06), steel.darkened(0.15))
			var out := Vector3(0, 0, w) if face < 2 else Vector3(w, 0, 0)
			if face % 2 == 1:
				out = -out
			girt.position = out + Vector3(0, y, 0)
			brace.position = out + Vector3(0, y + bay_h * 0.5, 0)
			brace.rotation.z = atan2(w * 2.0, bay_h) * (1.0 if i % 2 == 0 else -1.0)
			if face >= 2:
				girt.rotation.y = PI / 2
				brace.rotation = Vector3(brace.rotation.z, 0, 0)
			_tower_root.add_child(girt)
			if i < bays:
				_tower_root.add_child(brace)
	var tower_body := StaticBody3D.new()
	tower_body.name = "TowerSolid"
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w * 2.0 + 0.16, TOWER_H, w * 2.0 + 0.16)
	col.shape = box
	tower_body.add_child(col)
	tower_body.position = Vector3(0, 0.6 + TOWER_H * 0.5, 0)
	_tower_root.add_child(tower_body)
	# the platform round the top, with a handrail open where the lift arrives
	var deck_plate := Build.cylinder_mesh(DECK_R, 0.12, dark, 32)
	deck_plate.position.y = top - 0.06
	_tower_root.add_child(deck_plate)
	var tread := Build.cylinder_mesh(DECK_R - 0.05, 0.02, Color(0.34, 0.34, 0.36), 32)
	tread.position.y = top + 0.005
	_tower_root.add_child(tread)
	var deck_body := StaticBody3D.new()
	deck_body.name = "PlatformSolid"
	var dcol := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = DECK_R
	disc.height = 0.12
	dcol.shape = disc
	deck_body.add_child(dcol)
	deck_body.position.y = top - 0.06
	_tower_root.add_child(deck_body)
	var segs := 28
	var rail_r := DECK_R - 0.06
	var seg_len := TAU * rail_r / segs + 0.02
	for k in segs:
		var a := TAU * (k + 0.5) / segs
		var mid := Vector3(cos(a), 0, sin(a)) * rail_r
		if mid.x > 0.0 and absf(mid.z) < 0.75:
			continue  # the gate to the lift
		for h in [0.55, 1.05]:
			var rail := Build.box_mesh(Vector3(0.05, 0.05, seg_len), rail_col)
			rail.position = mid + Vector3(0, top + h, 0)
			rail.rotation.y = -a
			_tower_root.add_child(rail)
		var post := Build.box_mesh(Vector3(0.05, 1.08, 0.05), rail_col.darkened(0.2))
		var pa := TAU * k / segs
		post.position = Vector3(cos(pa) * rail_r, top + 0.54, sin(pa) * rail_r)
		_tower_root.add_child(post)
		var guard := StaticBody3D.new()
		var gcol := CollisionShape3D.new()
		var gbox := BoxShape3D.new()
		gbox.size = Vector3(0.08, 1.1, seg_len)
		gcol.shape = gbox
		guard.add_child(gcol)
		guard.position = mid + Vector3(0, top + 0.55, 0)
		guard.rotation.y = -a
		_tower_root.add_child(guard)
	# the lift shaft: two guide columns, a head beam and a winding drum up top
	for gz in [-0.62, 0.62]:
		var guide := Build.box_mesh(Vector3(0.12, top + 2.5, 0.12), steel.darkened(0.25))
		guide.position = Vector3(LIFT_X + 0.62, (top + 2.5) * 0.5, gz)
		_tower_root.add_child(guide)
	var head := Build.box_mesh(Vector3(0.2, 0.2, 1.4), steel.darkened(0.25))
	head.position = Vector3(LIFT_X + 0.62, top + 2.5, 0)
	_tower_root.add_child(head)
	var drum := Build.cylinder_mesh(0.18, 0.5, dark, 12)
	drum.rotation.x = PI / 2
	drum.position = Vector3(LIFT_X + 0.62, top + 2.3, 0)
	_tower_root.add_child(drum)
	# the car: a floor and a cage on three sides, open to the tower
	_lift = AnimatableBody3D.new()
	_lift.name = "Lift"
	_lift.sync_to_physics = true
	_tower_root.add_child(_lift)
	var parts := [
		[Vector3(1.1, 0.1, 1.15), Vector3(0, -0.05, 0), dark],
		[Vector3(0.06, 1.15, 1.15), Vector3(0.53, 0.575, 0), steel],
		[Vector3(1.1, 1.15, 0.06), Vector3(0, 0.575, -0.55), steel],
		[Vector3(1.1, 1.15, 0.06), Vector3(0, 0.575, 0.55), steel],
	]
	for part in parts:
		var m := Build.box_mesh(part[0], part[2])
		m.position = part[1]
		_lift.add_child(m)
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = part[0]
		c.shape = b
		c.position = part[1]
		_lift.add_child(c)
	for k in 3:
		var bar := Build.box_mesh(Vector3(0.04, 1.2, 0.04), rail_col)
		bar.position = Vector3(0.53, 1.75, -0.4 + k * 0.4)
		_lift.add_child(bar)
	var roof := Build.box_mesh(Vector3(1.1, 0.06, 1.15), steel.darkened(0.2))
	roof.position = Vector3(0, 2.35, 0)
	_lift.add_child(roof)
	var lamp := Build.box_mesh(Vector3(0.1, 0.1, 0.1), Color(1.0, 0.6, 0.1))
	lamp.position = Vector3(0.3, 2.43, 0)
	_lift.add_child(lamp)
	_place_lift()


func _lift_floor_y(t: float) -> float:
	return lerpf(0.1, 0.6 + TOWER_H, t)


func _place_lift() -> void:
	if _lift != null:
		_lift.position = Vector3(LIFT_X, _lift_floor_y(lift_t), 0)


func _move_lift(delta: float) -> void:
	if _lift == null or is_equal_approx(lift_t, lift_target):
		return
	lift_t = move_toward(lift_t, lift_target, LIFT_SPEED / (0.5 + TOWER_H) * delta)
	_place_lift()
	if is_equal_approx(lift_t, lift_target):
		Sfx.play("clunk", _lift.global_position, -8.0, 0.1)


## Somebody's at the lift's landings or standing in the car.
func near_lift(p: Vector3) -> bool:
	if not tower or _lift == null:
		return false
	var local := to_local(p)
	var car := _lift.position
	var bottom := Vector3(LIFT_X, 0.1, 0)
	var at_top := Vector3(LIFT_X, 0.6 + TOWER_H, 0)
	for spot in [car, bottom, at_top]:
		var d: Vector3 = local - spot
		if Vector2(d.x, d.z).length() < 1.3 and d.y > -0.6 and d.y < 2.4:
			return true
	return false


## Sends the car the other way (it carries whoever's standing in it).
func call_lift(p: Vector3) -> float:
	var local := to_local(p)
	var in_car := Vector2(local.x - LIFT_X, local.z).length() < 0.6 and absf(local.y - _lift.position.y - 0.9) < 1.0
	if in_car:
		return 1.0 - lift_target if absf(lift_t - lift_target) < 0.001 else lift_target
	# from a landing, it comes to you
	return 1.0 if local.y > 0.6 + TOWER_H * 0.5 else 0.0


func tip_global() -> Vector3:
	if picker_tip != null:
		return picker_tip.global_position
	return turret.to_global(Vector3(0, MAST_HEIGHT, -boom_length))


func cab_seat_global() -> Vector3:
	if picker_tip != null:
		return picker_stand
	return _cab_seat.global_position


# --- Cherry picker mode -----------------------------------------------------------------
# On the fishing boat the crane's own tower, boom and cab are put away and the
# rope hangs from the tip of a little fixed picker off the stern instead. No
# swinging, no booming out: just the winch.

## where the rope comes off the picker (null: the crane's own boom)
var picker_tip: Node3D
## where the winch man stands
var picker_stand := Vector3.ZERO


func set_picker(tip: Node3D, stand: Vector3) -> void:
	picker_tip = tip
	picker_stand = stand
	var keep: Array[Node] = [_rope_draw, _rigging, hook, _whip_draw]
	for c in get_children():
		if keep.has(c):
			continue
		if c is Node3D:
			if not c.has_meta("picker_shown"):
				c.set_meta("picker_shown", (c as Node3D).visible)
				c.set_meta("picker_mode", c.process_mode)
			if tip != null:
				(c as Node3D).visible = false
				c.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				(c as Node3D).visible = c.get_meta("picker_shown")
				c.process_mode = c.get_meta("picker_mode")
	if tip != null:
		rope_length = clampf(rope_length, ROPE_MIN, rope_max())
		reset_hook()


func cab_exit_global() -> Vector3:
	return _cab_exit.global_position


func load_kg() -> float:
	return tension_kg


## Called by the world when an operator's input arrives (host only).
func set_operator_input(v: Vector3) -> void:
	_input = v.clamp(Vector3(-1, -1, -1), Vector3(1, 1, 1))
	_input_time = Time.get_ticks_msec()


func attach(body: RigidBody3D) -> void:
	attached = body
	hook.freeze = true
	_hook_collision_layer = hook.collision_layer
	_hook_collision_mask = hook.collision_mask
	hook.collision_layer = 0
	hook.collision_mask = 0
	if multiplayer.is_server() and body.has_method("hook_position_global"):
		# bare, the rope's measured to the top of the block, but rigged it's to
		# the hook: let out the difference so the load isn't snatched up
		rope_length = clampf(maxf(rope_length, tip_global().distance_to(body.call("hook_position_global"))), ROPE_MIN, rope_max())


func detach() -> void:
	if attached == null:
		return
	if "rigged" in attached:
		attached.set("rigged", [])
		attached.call("refresh_visuals")
	attached = null
	strain = 0.0
	_felt_kg = 0.0
	hook.collision_layer = _hook_collision_layer
	hook.collision_mask = _hook_collision_mask
	if multiplayer.is_server():
		hook.freeze = false
		hook.linear_velocity = Vector3.ZERO


## Host only, every physics tick.
func server_step(delta: float) -> void:
	var inp := Vector3.ZERO
	if operator_id != 0 and Time.get_ticks_msec() - _input_time < INPUT_TIMEOUT_MS:
		inp = _input

	if cable_out > 0.0:
		# no cable: the block lies where it fell until the new one's on
		if not cable_gone:
			cable_out -= delta
		stalled = false
		tension_kg = 0.0
		strain = 0.0
		_apply_turret()
		_update_env()
		if cable_out <= 0.0:
			cable_out = 0.0
			rope_length = clampf(RESPOOL_ROPE, ROPE_MIN, rope_max())
			reset_hook()
		return

	if picker_tip != null:
		inp.x = 0.0
		inp.y = 0.0
	yaw = wrapf(yaw + inp.x * SWING_SPEED * delta, -PI, PI)
	var boom_in := inp.y
	if boom_in > 0.0 and attached != null and _felt_kg > rated_at(boom_length + 0.25):
		# the load moment limiter: she won't boom out past the chart with this on
		boom_in = 0.0
	boom_length = clampf(boom_length + boom_in * BOOM_SPEED * delta, BOOM_MIN, boom_max)

	var reel := inp.z  # +1 raises the hook, -1 lowers it
	if _trip_t > 0.0:
		_trip_t -= delta
		reel = minf(reel, 0.0)
	# wound right up, there's nothing left for the winch to pull
	var pulling := reel > 0.0 and rope_length > _rope_min() + 0.01
	stalled = pulling and tension_kg > minf(rated_kg(), sling_limit_kg)
	if stalled:
		if tension_kg > minf(capacity_kg, sling_limit_kg):
			# past the working load it only creeps, and the gear starts to suffer
			reel = _strain_creep() if snap_enabled else 0.0
		else:
			# inside what the gear takes but off the load chart this far out:
			# the limiter just holds the winch
			reel = 0.0
	rope_length = clampf(rope_length - reel * winch_speed * delta, _rope_min(), rope_max())

	_apply_turret()
	_update_env()
	_apply_rope(delta)
	_step_strain(delta, pulling)


## How far each link is into the gap between its working load and what it
## breaks at, under a given pull: x the hoist cable, y the slings. 0 or less
## is within the working load, 1 is breaking.
func _overload(kg: float) -> Vector2:
	var over := Vector2((kg - capacity_kg) / maxf(capacity_kg * (CABLE_BREAK_FACTOR - 1.0), 1.0), -1.0)
	if attached != null and attached.has_method("sling_break_kg"):
		var slings: int = maxi((attached.get("rigged") as Array).size(), 1)
		var wll: float = attached.call("sling_limit_kg", slings)
		var parts_at: float = attached.call("sling_break_kg", slings)
		if not is_inf(wll):
			over.y = (kg - wll) / maxf(parts_at - wll, 1.0)
	return over


## Which will go first as things stand: "sling" or "cable".
func weak_link() -> String:
	var over := _overload(maxf(tension_kg, 1.0))
	return "sling" if over.y > over.x else "cable"


## Heat of a piece of gear (see cable_heat) from its share of its working
## load, how far it is toward breaking (0..1), and how much of the strain
## meter is its doing.
static func _heat_of(load_k: float, over: float, strained: float) -> float:
	return clampf(smoothstep(0.85, 1.0, load_k) * 0.22 + clampf(over, 0.0, 1.0) * 0.3 + strained * 0.5, 0.0, 1.0)


## Every peer, every frame: how hot the cable, the slings and each leg are.
func _update_heat(delta: float) -> void:
	var kg := maxf(tension_kg, 0.0) if cable_out <= 0.0 else 0.0
	# the pull bounces about; the glow follows a steadier idea of it
	_heat_kg = lerpf(_heat_kg, kg, 1.0 - exp(-delta / 0.25))
	kg = _heat_kg
	var worn := strain if cable_out <= 0.0 else 0.0
	var over := _overload(kg)
	var sling_first := over.y > over.x
	cable_heat = _heat_of(kg / maxf(capacity_kg, 1.0), over.x, worn * (0.2 if sling_first else 1.0))
	sling_heat = 0.0
	leg_heats.resize(0)
	if attached == null or not attached.has_method("sling_break_kg"):
		return
	var pts: Array = attached.call("rig_points_global")
	var n := maxi(pts.size(), 1)
	var wll: float = attached.call("sling_limit_kg", n)
	if is_inf(wll):
		return
	var gap := maxf(float(attached.call("sling_break_kg", n)) - wll, 1.0)
	sling_heat = _heat_of(kg / wll, over.y, worn * (1.0 if sling_first else 0.2))
	# each leg's share: more the nearer it is to being straight over the
	# centre of mass, and more again the flatter it runs
	var com: Vector3 = attached.call("center_of_mass_global")
	var top := hook.global_position
	var shares := PackedFloat32Array()
	var mean := 0.0
	for p: Vector3 in pts:
		var off := p - com
		off.y = 0.0
		var run := top - p
		var upright := clampf(run.y / maxf(run.length(), 0.01), 0.45, 1.0)
		var share := 1.0 / ((off.length() + 0.35) * upright)
		shares.append(share)
		mean += share / n
	var most := 0
	for i in shares.size():
		shares[i] = clampf(shares[i] / maxf(mean, 0.0001), 0.7, 1.4)
		if shares[i] > shares[most]:
			most = i
	for i in shares.size():
		var leg_kg := kg * shares[i]
		var mine := 1.0 if i == most else 0.35
		leg_heats.append(_heat_of(leg_kg / wll, (leg_kg - wll) / gap, worn * mine * (1.0 if sling_first else 0.2)))


## Hands the heat on to whatever draws the gear.
func _show_heat() -> void:
	for i in Rigging.MAX_LEGS + 2:
		_rigging.leg_heat[i] = leg_heats[i] if i < mini(leg_heats.size(), Rigging.MAX_LEGS) else (sling_heat if i >= Rigging.MAX_LEGS else 0.0)
	_rigging.ring_heat = sling_heat
	# the block takes the cable's pull, and with one sling it is the sling
	# (a big lump of iron: it only ever gets to a dull red)
	var block := minf(maxf(cable_heat, sling_heat if leg_heats.size() < 2 else sling_heat * 0.6) * 0.7, 0.46)
	if absf(block - _hook_heat) > 0.004:
		_hook_heat = block
		_hook_coat.set_shader_parameter("heat", block)
		for part in _hook_meshes:
			part.material_overlay = _hook_coat if block > 0.01 else null


## Heat `u` of the way up the hoist cable from the block to the boom tip:
## worst where it turns into the block and over the sheave.
func _cable_heat_at(u: float, length: float) -> float:
	return cable_heat * (0.7 + 0.3 * maxf(exp(-u * length / 1.0), exp(-(1.0 - u) * length / 0.7)))


## Winch speed (as a share of full) while it's hauling past the working load:
## slow enough that the pull on a stuck load takes a few seconds to climb to
## breaking.
func _strain_creep() -> float:
	var over := _overload(tension_kg)
	var gap := capacity_kg * (CABLE_BREAK_FACTOR - 1.0)
	if attached != null and attached.has_method("sling_break_kg"):
		var slings: int = maxi((attached.get("rigged") as Array).size(), 1)
		var wll: float = attached.call("sling_limit_kg", slings)
		if not is_inf(wll):
			gap = minf(gap, float(attached.call("sling_break_kg", slings)) - wll)
	var m := attached.mass if attached != null else HOOK_MASS
	var speed := maxf(gap, 1.0) / STRAIN_CLIMB_SECONDS * 9.8 / (ROPE_K_PER_KG * maxf(m, 1.0))
	if maxf(over.x, over.y) <= 0.0:
		# stalled for some other reason, with the gear still inside its rating
		speed *= 4.0
	return clampf(speed / maxf(winch_speed, 0.01), 0.0, 1.0)


func _step_strain(delta: float, pulling: bool) -> void:
	_felt_kg = lerpf(_felt_kg, tension_kg, 1.0 - exp(-delta / STRAIN_FEEL))
	if _grace_t > 0.0:
		_grace_t -= delta
	# a load still pouring mud is over the odds through no fault of the
	# operator's: the stall's enough, it doesn't wear the gear
	var draining := attached != null and "slop_kg" in attached and float(attached.get("slop_kg")) > 1.0
	# nor does a load the gear's good for, swinging about: only its weight, or a
	# snag, counts against it
	var swinging := attached != null and not attached.freeze and attached.linear_velocity.length() > SWING_SPEED_FREE \
		and attached.mass <= minf(capacity_kg, sling_limit_kg)
	var over := _overload(_felt_kg)
	var worst := maxf(over.x, over.y)
	if not snap_enabled or attached == null or _grace_t > 0.0 or draining or swinging or not pulling or worst <= 0.0:
		strain = move_toward(strain, 0.0, STRAIN_DRAIN * delta)
		return
	if worst >= 1.0 and attached.freeze:
		strain += delta / STRAIN_SNAP_SECONDS
	else:
		# a hanging load jammed on something (the rail, a wreck) builds up at
		# the steady rate, so there's time to see the dash and ease off
		strain += delta * lerpf(STRAIN_RATE_LOW, STRAIN_RATE_HIGH, minf(worst, 1.0))
	if strain >= 1.0:
		strain = 1.0
		_snapped = "sling" if over.y > over.x else "cable"


## Host: what's just broken ("sling", "cable" or nothing), once. The world
## decides what that does to the load and the crew's money.
func take_snap() -> String:
	var what := _snapped
	_snapped = ""
	return what


## Host: a load's just lurched out of the mud; don't count the jolt.
func ease_strain() -> void:
	_grace_t = BREAK_FREE_GRACE


## Host, after the world's taken a snapped sling off the load (or dropped the
## load): the winch cuts out and backs off so what's left isn't snatched.
func sling_parted() -> void:
	strain = STRAIN_KEPT if attached != null else 0.0
	_trip_t = SNAP_TRIP_SECONDS
	_felt_kg = 0.0
	if attached != null and attached.has_method("hook_position_global"):
		rope_length = clampf(maxf(rope_length, tip_global().distance_to(attached.call("hook_position_global"))), _rope_min(), rope_max())
	else:
		# nothing on it any more: the hook jumps
		hook.linear_velocity = Vector3(randf_range(-1.5, 1.5), 4.0, randf_range(-1.5, 1.5))


## Host: the hoist cable's gone. Whatever was on the hook is dropped, the
## block falls, and the crane's out until a new one's reeved.
func part_cable() -> void:
	detach()
	strain = 0.0
	tension_kg = 0.0
	stalled = false
	_trip_t = 0.0
	hook.freeze = false
	hook.linear_velocity = Vector3(randf_range(-1.0, 1.0), 2.0, randf_range(-1.0, 1.0))
	show_cable_out()


## Host: a new cable's gone on ahead of time; the hook's back next tick.
func cable_fitted() -> void:
	cable_gone = false
	if cable_out > 0.0:
		cable_out = 0.001


## Every peer: the rope's drawn as a stub off the boom for the time it's out.
func show_cable_out() -> void:
	cable_out = CABLE_OUT_SECONDS


func _build_whip() -> void:
	_whip_pos.resize(WHIP_POINTS)
	_whip_prev.resize(WHIP_POINTS)
	var strand := CylinderMesh.new()
	strand.top_radius = 0.022
	strand.bottom_radius = 0.022
	strand.height = 1.0
	strand.radial_segments = 5
	strand.rings = 1
	var spans := MultiMesh.new()
	spans.transform_format = MultiMesh.TRANSFORM_3D
	spans.mesh = strand
	spans.instance_count = WHIP_POINTS - 1
	_whip_draw = MultiMeshInstance3D.new()
	_whip_draw.multimesh = spans
	_whip_draw.material_override = Build.mat(Color(0.2, 0.19, 0.18))
	_whip_draw.custom_aabb = AABB(Vector3.ONE * -200.0, Vector3.ONE * 400.0)
	_whip_draw.top_level = true
	_whip_draw.visible = false
	add_child(_whip_draw)
	_whip_draw.global_transform = Transform3D.IDENTITY


## Every peer: a sling that's just let go at `eye` lashes back off the hook
## and hangs there a moment.
func whip(eye: Vector3) -> void:
	var top := hook.global_position
	var run := eye - top
	var reach := run.length()
	if reach < 0.4:
		return
	var along := run / reach
	var side := along.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	if randf() < 0.5:
		side = -side
	var kick := (side * 7.0 + Vector3.UP * 9.0 - along * 5.0) / 60.0
	_whip_seg = reach / (WHIP_POINTS - 1)
	for i in WHIP_POINTS:
		var k := float(i) / (WHIP_POINTS - 1)
		_whip_pos[i] = top + run * k
		_whip_prev[i] = _whip_pos[i] - kick * k * k
	_whip_t = WHIP_SECONDS
	_whip_draw.visible = true


func _step_whip(delta: float) -> void:
	if _whip_t <= 0.0:
		return
	_whip_t -= delta
	if _whip_t <= 0.0:
		_whip_draw.visible = false
		return
	var dt := clampf(delta, 1.0 / 240.0, 1.0 / 30.0)
	var last := WHIP_POINTS - 1
	for i in range(1, WHIP_POINTS):
		var p := _whip_pos[i]
		_whip_pos[i] = p + (p - _whip_prev[i]) * 0.985 + Vector3.DOWN * 9.8 * dt * dt
		_whip_prev[i] = p
	_whip_pos[0] = hook.global_position
	for it in 4:
		for i in last:
			var a := _whip_pos[i]
			var b := _whip_pos[i + 1]
			var d := b - a
			var dist := d.length()
			if dist < 0.0001:
				continue
			var fix := d * ((dist - _whip_seg) / dist)
			if i == 0:
				_whip_pos[1] = b - fix
			else:
				_whip_pos[i] = a + fix * 0.5
				_whip_pos[i + 1] = b - fix * 0.5
	for i in range(1, WHIP_POINTS):
		var p := _whip_pos[i]
		var under := _env.support_y(p) + 0.03
		if p.y < under:
			# lands and drags
			_whip_pos[i] = Vector3(p.x, under, p.z)
			_whip_prev[i] = _whip_prev[i].lerp(_whip_pos[i], 0.5)
	var mm := _whip_draw.multimesh
	for i in last:
		mm.set_instance_transform(i, _span_xf(_whip_pos[i], _whip_pos[i + 1]))


func _apply_rope(delta: float) -> void:
	var tip := tip_global()
	var body: RigidBody3D
	var point: Vector3
	var pulls: Array = []
	if attached != null:
		body = attached
		point = attached.call("hook_position_global")
		pulls = attached.call("rig_points_global")
		if pulls.is_empty():
			pulls = [point]
		hook.global_position = _settle_hook(point, pulls, tip, delta)
	else:
		body = hook
		point = hook_top()
		pulls = [point]

	tension_kg = 0.0
	# hanging off the side from a boom over the deck, it bends over the gunwale
	var from := _rope_from(tip, point)
	var d := point - from
	var dist := d.length() + from.distance_to(tip)
	if attached != null and not body.freeze and level_assist and pulls.size() >= 2:
		_hold_level(body)
	if dist <= rope_length or d.length() < 0.001:
		return
	var dir := d.normalized()
	var stretch := minf(dist - rope_length, MAX_STRETCH)
	var m := body.mass

	if body.freeze:
		# Stuck in the mud: nothing moves, but the winch can still feel how
		# hard it's pulling.
		tension_kg = ROPE_K_PER_KG * m * stretch / 9.8
		return

	# Damp on the velocity where the slings meet, then share the pull out
	# between the rigged points. Off-centre rigging tips the load over.
	var centre := Vector3.ZERO
	for p in pulls:
		centre += p
	centre /= pulls.size()
	var offset := centre - body.global_position
	var v := body.linear_velocity + body.angular_velocity.cross(offset)
	var f := ROPE_K_PER_KG * m * stretch + ROPE_C_PER_KG * m * v.dot(dir)
	if f <= 0.0:
		return
	for p in pulls:
		body.apply_force(-dir * f / pulls.size(), p - body.global_position)
	tension_kg = f / 9.8


## Spreader bar: nudges the load back toward level and soaks up the wobble.
func _hold_level(body: RigidBody3D) -> void:
	var up := body.global_transform.basis.y.normalized()
	var axis := up.cross(Vector3.UP)
	var m := body.mass
	body.apply_torque(axis * m * 18.0 - body.angular_velocity * m * 5.0)


## Where the hook is while it's rigged to a load. `apex` is where the slings
## hold it when the rope is tight, and where the rope pulls from whatever the
## hook does. Give it slack and the hook comes down as far as the rope lets
## it, onto the load or the ground, with the slings going loose; reel in and
## the rope picks it back up to the apex before any weight comes on.
func _settle_hook(apex: Vector3, pulls: Array, tip: Vector3, delta: float) -> Vector3:
	var h := hook.global_position
	if pulls.size() < 2 or h.distance_squared_to(apex) > 36.0:
		# a bare hook is through the eye itself
		_hook_fall = Vector3.ZERO
		return apex
	if tip.distance_to(apex) >= rope_length:
		_hook_fall = Vector3.ZERO
		return h.move_toward(apex, 8.0 * delta)
	var was := h
	_hook_fall.y -= 9.8 * delta
	h += _hook_fall * delta
	for it in 3:
		for p: Vector3 in pulls:
			var reach := apex.distance_to(p)
			var d := h - p
			if d.length_squared() > reach * reach:
				h = p + d.normalized() * reach
		var from_tip := h - tip
		if from_tip.length_squared() > rope_length * rope_length:
			h = tip + from_tip.normalized() * rope_length
		var fy := _env.support_y(h) + HOOK_REST
		if h.y < fy:
			h.y = fy
		if _env.box_on:
			# beside the load, not in its flank: the block's ball needs the
			# room when it's let go
			var out := _env.push_out(h, 0.35)
			if _env.hit and out.y <= h.y + 0.001:
				h = out
	_hook_fall = (h - was) / maxf(delta, 0.0001) * 0.9
	return h


## What slack rope and rigging can land on besides the ground: the load.
func _update_env() -> void:
	_env.ceiling = global_position.y + 0.8
	_env.hull = hull_at.call() if hull_at.is_valid() and picker_tip == null else Vector4.ZERO
	_env.box_on = false
	if attached == null or not ("size" in attached and "center_y" in attached):
		return
	var size: Vector3 = attached.get("size")
	var centre_y: float = attached.get("center_y")
	if "top_heights" in attached:
		_env.set_box(attached.global_transform, Vector3(0, centre_y, 0), size * 0.5, attached.get("top_heights"), attached.get("top_cells"), attached.get("top_spread"))
	else:
		_env.set_box(attached.global_transform, Vector3(0, centre_y, 0), size * 0.5)
	_env.ceiling = maxf(_env.ceiling, attached.global_position.y + size.length() + 1.0)


## One span of the hoist rope, as a transform for a metre of cylinder.
func _span_xf(a: Vector3, b: Vector3) -> Transform3D:
	var d := b - a
	var dist := d.length()
	if dist < 0.0005:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), a)
	var y := d / dist
	var x := y.cross(Vector3.RIGHT)
	if x.length_squared() < 0.01:
		x = y.cross(Vector3.FORWARD)
	x = x.normalized()
	# a touch over length, so there's no daylight at the bends
	return Transform3D(Basis(x, y * (dist + ROPE_RADIUS), x.cross(y)), (a + b) * 0.5)


func _draw_rope(a: Vector3, b: Vector3) -> void:
	var mm := _rope_draw.multimesh
	var reach := a.distance_to(b)
	if _rope.taut or _rope.count < 3:
		if cable_heat < 0.01:
			mm.set_instance_transform(0, _span_xf(a, b))
			mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
			mm.visible_instance_count = 1
			return
		# glowing: in pieces, so the heat can pool at the block and the sheave
		for k in CABLE_COAT_SPANS:
			var u0 := float(k) / CABLE_COAT_SPANS
			var u1 := float(k + 1) / CABLE_COAT_SPANS
			mm.set_instance_transform(k, _span_xf(a.lerp(b, u0), a.lerp(b, u1)))
			mm.set_instance_custom_data(k, Color(_cable_heat_at(u0, reach), _cable_heat_at(u1, reach), fposmod(k * 0.618, 1.0), 1.0))
		mm.visible_instance_count = CABLE_COAT_SPANS
		_rope_heat_drawn = cable_heat
		return
	if _rope.asleep() and mm.visible_instance_count > 1 and absf(cable_heat - _rope_heat_drawn) < 0.01:
		return
	_rope_heat_drawn = cable_heat
	var at := _rope.pos
	var last := _rope.count - 1
	var n := 0
	for i in last:
		var p := at[i]
		var q := at[i + 1]
		var before := at[i - 1] if i > 0 else p * 2.0 - q
		var after := at[i + 2] if i + 1 < last else q * 2.0 - p
		var warm := _cable_heat_at((i + 0.5) / last, reach)
		var coat := Color(warm, warm, fposmod(i * 0.618, 1.0), 0.0)
		# how far it'd bow out from a straight span between these two
		var bow := (p + q - before - after) * 0.0625
		if bow.length_squared() < 0.00001:
			mm.set_instance_transform(n, _span_xf(p, q))
			mm.set_instance_custom_data(n, coat)
			n += 1
			continue
		var from := p
		for k in range(1, ROPE_BENDS + 1):
			var to := p.cubic_interpolate(q, before, after, float(k) / ROPE_BENDS)
			mm.set_instance_transform(n, _span_xf(from, to))
			mm.set_instance_custom_data(n, coat)
			from = to
			n += 1
	mm.visible_instance_count = n


func _apply_turret() -> void:
	turret.rotation.y = yaw
	if not _c_booms.is_empty():
		# telescoping sections: each slides out its share of the extra length
		var d := maxf(boom_length - 4.0, 0.0)
		var shares := [0.25, 0.5, 0.75, 1.0, 1.0]
		for i in _c_booms.size():
			_c_booms[i].position.z = _c_boom_z[i] - d * float(shares[i])
	_boom_mesh.scale = Vector3(1, 1, boom_length)
	_boom_mesh.position = Vector3(0, MAST_HEIGHT, -boom_length * 0.5)
	_boom_tip.position = Vector3(0, MAST_HEIGHT, -boom_length)
	# ram from low on the mast to a third of the way along the boom
	var a := Vector3(0, MAST_HEIGHT * 0.45, -0.35)
	var b := Vector3(0, MAST_HEIGHT - 0.2, -boom_length * 0.33)
	_ram.position = (a + b) * 0.5
	_ram.scale = Vector3(1, a.distance_to(b), 1)
	_ram.rotation = Vector3(atan2(b.z - a.z, b.y - a.y), 0, 0)


## Clients: take the latest snapshot values (smoothing happens in _process).
var _net_yaw := 0.0
var _net_boom := 8.0


func apply_snapshot(snap_yaw: float, snap_boom: float, snap_rope: float) -> void:
	_net_yaw = snap_yaw
	_net_boom = snap_boom
	rope_length = snap_rope


func _physics_process(delta: float) -> void:
	_move_lift(delta)


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		var t := 1.0 - exp(-15.0 * delta)
		yaw = lerp_angle(yaw, _net_yaw, t)
		boom_length = lerpf(boom_length, _net_boom, t)
		_apply_turret()
	var tip := tip_global()
	_update_env()
	var pts: Array = []
	var eyes: Array = []
	var apex := Vector3.INF
	# rope left over once it's reached the hook
	var slack := rope_length - _rope_reach(tip, hook_top())
	if attached != null and attached.has_method("rig_eyes_global"):
		pts = attached.call("rig_points_global")
		eyes = attached.call("rig_eyes_global")
		var held: Vector3 = attached.call("hook_position_global")
		if not multiplayer.is_server() and tip.distance_to(held) >= rope_length - 0.1 \
				and hook.global_position.distance_squared_to(held) < 0.0625:
			# hook and load arrive separately; with the rope tight they're one thing
			hook.global_position = held
		slack = rope_length - tip.distance_to(hook.global_position)
		if slack > 0.02:
			apex = held
	var moved := hook.global_position.distance_to(_hook_was) / maxf(delta, 0.0001)
	_hook_was = hook.global_position
	_hook_speed = lerpf(_hook_speed, moved, 0.3)
	_orient_hook(delta, pts, eyes, 1.0 if cable_out > 0.0 else slack)

	# easing the block's share of the length in and out keeps the rope from
	# jumping the moment a load goes on or comes off
	var take := HOOK_TOP if attached != null else 0.0
	if eyes.size() == 1:
		take += (_hook_visual.global_position - hook.global_position).dot(_rope_dir())
	_block_take = move_toward(_block_take, take, 2.5 * delta) if _block_set else take
	_block_set = true
	_step_whip(delta)
	_update_heat(delta)
	_show_heat()
	if cable_out > 0.0:
		# parted: a frayed end swinging off the boom, and nothing to the block
		if not multiplayer.is_server() and not cable_gone:
			cable_out = maxf(cable_out - delta, 0.0)
		var sway := (CABLE_OUT_SECONDS - cable_out) * 2.6
		var swing := 0.35 * exp(-(CABLE_OUT_SECONDS - cable_out) * 0.6)
		var loose := tip + Vector3(sin(sway) * swing, -CABLE_STUB, cos(sway * 0.8) * swing)
		_rope_draw.multimesh.set_instance_transform(0, _span_xf(loose, tip))
		_rope_draw.multimesh.set_instance_custom_data(0, Color(0, 0, 0, 0))
		_rope_draw.multimesh.visible_instance_count = 1
		_rope.fresh = true
		_animate_cab(delta)
		_rigging.string_up(_hook_visual.global_transform, [], max_slings > 2, level_assist, Vector3.INF, delta)
		return
	var top := _hook_visual.global_transform * Vector3(0, HOOK_TOP, 0)
	_rope.pay_out(maxf(rope_length - _block_take, 0.1))
	# the block's something for the slack to land beside
	_rope.lump_r = 0.27 * clampf((slack - 0.1) / 0.4, 0.0, 1.0)
	_rope.lump_a = _hook_visual.global_transform * Vector3(0, 0.1, 0)
	_rope.lump_b = _hook_visual.global_transform * Vector3(0, HOOK_TOP - 0.2, 0)
	_rope.step(top, tip, clampf(delta, 1.0 / 240.0, 1.0 / 30.0))
	_draw_rope(top, tip)
	_animate_cab(delta)
	_rigging.string_up(_hook_visual.global_transform, eyes, max_slings > 2, level_assist, apex, delta)
