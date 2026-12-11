class_name LootModels
## Models for the things that turn up on the sea floor, by where they're
## found. Each is a Node3D about life size, resting on y = 0. LootModels.make(kind)
## hands one back by name, or null for a kind this file doesn't draw.
##
## Shallows near ports and towns: drink can, plastic bottle, crisp packet,
##   carrier bag, flip-flop, traffic cone.
## Island beaches: message in a bottle, conch, scallop, cowrie, old crate.
## Reef: oyster with a pearl, black pearl oyster, giant clam shell.
## Old wreck: gold bar, silver plate, spyglass, small sea chest, cannonball.
## Newer wreck: brass porthole, ship's clock, pressure gauge, sextant.
## Trench: amphora, ammonite fossil, whale tooth.

const KINDS := {
	"can": "shallows", "plastic_bottle": "shallows", "crisp_packet": "shallows", "carrier_bag": "shallows",
	"flipflop": "shallows", "traffic_cone": "shallows",
	"message_bottle": "beach", "conch": "beach", "scallop": "beach", "cowrie": "beach", "old_crate": "beach",
	"oyster": "reef", "black_pearl": "reef", "giant_clam": "reef",
	"gold_bar": "old_wreck", "silver_plate": "old_wreck", "spyglass": "old_wreck", "sea_chest": "old_wreck", "cannonball": "old_wreck",
	"porthole": "new_wreck", "ships_clock": "new_wreck", "gauge": "new_wreck", "sextant": "new_wreck",
	"amphora": "trench", "ammonite": "trench", "whale_tooth": "trench",
}

const GLASS_GREEN := Color(0.3, 0.6, 0.4, 0.55)
const PAPER := Color(0.93, 0.88, 0.72)
const GOLD := Color(1.0, 0.78, 0.25)
const SILVER := Color(0.82, 0.84, 0.86)
const BRASS := Color(0.78, 0.6, 0.28)
const WOOD := Color(0.45, 0.32, 0.2)


static func make(kind: String) -> Node3D:
	var n: Node3D
	match kind:
		"can": n = can()
		"plastic_bottle": n = plastic_bottle()
		"crisp_packet": n = crisp_packet()
		"carrier_bag": n = carrier_bag()
		"flipflop": n = flipflop()
		"traffic_cone": n = traffic_cone()
		"message_bottle": n = message_bottle()
		"conch": n = conch()
		"scallop": n = scallop()
		"cowrie": n = cowrie()
		"old_crate": n = old_crate()
		"oyster": n = oyster()
		"black_pearl": n = black_pearl()
		"giant_clam": n = giant_clam()
		"gold_bar": n = gold_bar()
		"silver_plate": n = silver_plate()
		"spyglass": n = spyglass()
		"sea_chest": n = sea_chest()
		"cannonball": n = cannonball()
		"porthole": n = porthole()
		"ships_clock": n = ships_clock()
		"gauge": n = gauge()
		"sextant": n = sextant()
		"amphora": n = amphora()
		"ammonite": n = ammonite()
		"whale_tooth": n = whale_tooth()
		_: return null
	n.name = kind.to_pascal_case()
	return n


static func has_method_for(kind: String) -> bool:
	return KINDS.has(kind)


# --- Shallows ----------------------------------------------------------------------------

static func can() -> Node3D:
	var n := Node3D.new()
	var body := Build.cylinder_mesh(0.033, 0.12, Color(0.8, 0.15, 0.12), 12)
	body.rotation.z = PI / 2
	body.position.y = 0.033
	n.add_child(body)
	var band := Build.cylinder_mesh(0.034, 0.03, Color(0.95, 0.95, 0.92), 12)
	band.rotation.z = PI / 2
	band.position = Vector3(0.01, 0.033, 0)
	n.add_child(band)
	for sx in [-1, 1]:
		var end := Build.cylinder_mesh(0.03, 0.004, Color(0.75, 0.75, 0.76), 12)
		end.rotation.z = PI / 2
		end.position = Vector3(sx * 0.061, 0.033, 0)
		n.add_child(end)
	var dent := Build.box_mesh(Vector3(0.04, 0.01, 0.03), Color(0.6, 0.1, 0.08))
	dent.position = Vector3(-0.02, 0.064, 0)
	n.add_child(dent)
	return n


static func plastic_bottle() -> Node3D:
	var n := Node3D.new()
	var body := Build.cylinder_mesh(0.035, 0.2, Color(0.7, 0.85, 0.95, 0.45), 12)
	body.rotation.z = PI / 2
	body.position.y = 0.035
	n.add_child(body)
	var neck := Build.cylinder_mesh(0.014, 0.05, Color(0.7, 0.85, 0.95, 0.45), 10, 0.035)
	neck.rotation.z = PI / 2
	neck.position = Vector3(0.12, 0.035, 0)
	n.add_child(neck)
	var cap := Build.cylinder_mesh(0.016, 0.02, Color(0.15, 0.4, 0.85), 10)
	cap.rotation.z = PI / 2
	cap.position = Vector3(0.155, 0.035, 0)
	n.add_child(cap)
	var label := Build.cylinder_mesh(0.036, 0.07, Color(0.2, 0.55, 0.9), 12)
	label.rotation.z = PI / 2
	label.position = Vector3(-0.01, 0.035, 0)
	n.add_child(label)
	return n


static func crisp_packet() -> Node3D:
	var n := Node3D.new()
	var bag := Build.box_mesh(Vector3(0.15, 0.025, 0.2), Color(0.95, 0.75, 0.1))
	bag.position.y = 0.013
	bag.rotation = Vector3(0.05, 0.3, 0.08)
	n.add_child(bag)
	var stripe := Build.box_mesh(Vector3(0.152, 0.027, 0.05), Color(0.85, 0.15, 0.1))
	stripe.position = Vector3(0, 0.014, 0.02)
	stripe.rotation = bag.rotation
	n.add_child(stripe)
	for z in [-0.1, 0.1]:
		var crimp := Build.box_mesh(Vector3(0.155, 0.012, 0.012), Color(0.8, 0.8, 0.78))
		crimp.position = Vector3(0, 0.015, z)
		crimp.rotation = bag.rotation
		n.add_child(crimp)
	return n


static func carrier_bag() -> Node3D:
	var n := Node3D.new()
	var col := Color(0.92, 0.92, 0.9, 0.8)
	for i in 4:
		var fold := Build.box_mesh(Vector3(0.28 - i * 0.04, 0.01, 0.2), col.darkened(i * 0.05))
		fold.position = Vector3(i * 0.02, 0.006 + i * 0.008, i * 0.015)
		fold.rotation = Vector3(0.1 * i, i * 0.4, 0.06 * i)
		n.add_child(fold)
	for sx in [-1, 1]:
		var handle := Build.torus_mesh(0.03, 0.04, col, 10)
		handle.position = Vector3(sx * 0.06, 0.02, 0.12)
		handle.scale = Vector3(1, 0.3, 1.5)
		n.add_child(handle)
	return n


static func flipflop() -> Node3D:
	var n := Node3D.new()
	var sole := Build.capsule_mesh(0.045, 0.26, Color(0.2, 0.65, 0.7))
	sole.rotation.x = PI / 2
	sole.scale = Vector3(1.0, 1.0, 0.25)
	sole.position.y = 0.012
	n.add_child(sole)
	var top := Build.capsule_mesh(0.042, 0.25, Color(0.98, 0.85, 0.2))
	top.rotation.x = PI / 2
	top.scale = Vector3(1.0, 1.0, 0.08)
	top.position.y = 0.025
	n.add_child(top)
	for sx in [-1, 1]:
		var strap := Build.cylinder_mesh(0.006, 1.0, Color(0.2, 0.65, 0.7), 5)
		Build.stretch_between(strap, Vector3(0, 0.03, 0.07), Vector3(sx * 0.045, 0.028, -0.01))
		n.add_child(strap)
	return n


static func traffic_cone() -> Node3D:
	var n := Node3D.new()
	var base := Build.box_mesh(Vector3(0.36, 0.03, 0.36), Color(0.2, 0.2, 0.2))
	n.add_child(base)
	var cone := Build.cylinder_mesh(0.03, 0.5, Color(1.0, 0.4, 0.05), 14, 0.14)
	cone.position.y = 0.27
	n.add_child(cone)
	var band := Build.cylinder_mesh(0.085, 0.08, Color(0.95, 0.95, 0.92), 14, 0.1)
	band.position.y = 0.3
	n.add_child(band)
	n.rotation.z = 1.3
	var holder := Node3D.new()
	n.position.y = 0.14
	holder.add_child(n)
	return holder


# --- Beaches -----------------------------------------------------------------------------

## A green glass bottle with a cork, a rolled letter inside tied with string.
static func message_bottle() -> Node3D:
	var n := Node3D.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = GLASS_GREEN
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic = 0.2
	var body := Build.cylinder_mesh(0.045, 0.2, GLASS_GREEN, 14)
	body.material_override = glass
	body.rotation.z = PI / 2
	body.position.y = 0.045
	n.add_child(body)
	var shoulder := Build.cylinder_mesh(0.018, 0.06, GLASS_GREEN, 12, 0.045)
	shoulder.material_override = glass
	shoulder.rotation.z = -PI / 2
	shoulder.position = Vector3(0.13, 0.045, 0)
	n.add_child(shoulder)
	var neck := Build.cylinder_mesh(0.017, 0.05, GLASS_GREEN, 12)
	neck.material_override = glass
	neck.rotation.z = PI / 2
	neck.position = Vector3(0.185, 0.045, 0)
	n.add_child(neck)
	var cork := Build.cylinder_mesh(0.016, 0.035, Color(0.7, 0.55, 0.35), 10)
	cork.rotation.z = PI / 2
	cork.position = Vector3(0.22, 0.045, 0)
	n.add_child(cork)
	var scroll := Build.cylinder_mesh(0.022, 0.16, PAPER, 12)
	scroll.rotation.z = PI / 2
	scroll.position = Vector3(0.0, 0.04, 0)
	n.add_child(scroll)
	var string := Build.torus_mesh(0.021, 0.026, Color(0.65, 0.15, 0.1), 10)
	string.rotation.z = PI / 2
	string.position = Vector3(0.0, 0.04, 0)
	n.add_child(string)
	var seal := Build.cylinder_mesh(0.012, 0.006, Color(0.7, 0.1, 0.08), 8)
	seal.position = Vector3(0.0, 0.064, 0)
	n.add_child(seal)
	return n


## A big spiral shell, pink inside.
static func conch() -> Node3D:
	var n := Node3D.new()
	var outer := Color(0.93, 0.82, 0.66)
	for i in 6:
		var t := float(i) / 6.0
		var whorl := Build.sphere_mesh(0.09 * (1.0 - t * 0.7), outer.darkened(t * 0.15), 10)
		whorl.position = Vector3(-t * 0.18, 0.07 + t * 0.03, sin(t * 6.0) * 0.02)
		whorl.scale = Vector3(1.3, 0.9, 1.0)
		n.add_child(whorl)
		for k in 3:
			var spike := Build.cylinder_mesh(0.004, 0.03, outer.lightened(0.1), 5, 0.012)
			var a := TAU * k / 3.0 + i
			spike.position = whorl.position + Vector3(0, cos(a) * 0.07 * (1.0 - t * 0.7), sin(a) * 0.07 * (1.0 - t * 0.7))
			spike.rotation.x = a
			n.add_child(spike)
	var lip := Build.sphere_mesh(0.08, Color(0.98, 0.6, 0.6), 12)
	lip.scale = Vector3(1.4, 0.7, 0.4)
	lip.position = Vector3(0.08, 0.06, 0.05)
	n.add_child(lip)
	return n


## A ribbed fan shell.
static func scallop() -> Node3D:
	var n := Node3D.new()
	var col := Color(0.95, 0.6, 0.4)
	var dome := Build.dome_mesh(0.06, 0.02, col, 14)
	dome.scale = Vector3(1.0, 1.0, 0.9)
	n.add_child(dome)
	for k in 9:
		var rib := Build.box_mesh(Vector3(0.006, 0.006, 0.06), col.darkened(0.15))
		var holder := Node3D.new()
		holder.rotation.y = -0.9 + k * 0.225
		rib.position = Vector3(0, 0.017, 0.03)
		holder.add_child(rib)
		n.add_child(holder)
	for sx in [-1, 1]:
		var ear := Build.box_mesh(Vector3(0.025, 0.006, 0.015), col)
		ear.position = Vector3(sx * 0.015, 0.004, -0.004)
		n.add_child(ear)
	return n


## A glossy spotted cowrie.
static func cowrie() -> Node3D:
	var n := Node3D.new()
	var shell := Build.sphere_mesh(0.03, Color(0.85, 0.7, 0.5), 12)
	shell.scale = Vector3(0.8, 0.6, 1.3)
	shell.position.y = 0.018
	n.add_child(shell)
	for k in 7:
		var spot := Build.sphere_mesh(0.004, Color(0.45, 0.3, 0.2), 5)
		spot.position = Vector3(sin(k * 1.7) * 0.012, 0.035, -0.025 + k * 0.008)
		n.add_child(spot)
	var slit := Build.box_mesh(Vector3(0.004, 0.003, 0.06), Color(0.3, 0.2, 0.15))
	slit.position.y = 0.001
	n.add_child(slit)
	return n


## A small wooden crate washed up, slats sprung, rope handles, stencilled.
static func old_crate() -> Node3D:
	var n := Node3D.new()
	var s := 0.5
	for i in 4:
		var slat := Build.box_mesh(Vector3(s, 0.1, 0.02), WOOD.darkened(0.05 * (i % 2)))
		slat.position = Vector3(0, 0.06 + i * 0.12, s * 0.5)
		n.add_child(slat)
		var back := slat.duplicate() as MeshInstance3D
		back.position.z = -s * 0.5
		n.add_child(back)
	for sx in [-1, 1]:
		var side := Build.box_mesh(Vector3(0.02, s * 0.95, s), WOOD.darkened(0.1))
		side.position = Vector3(sx * s * 0.5, s * 0.48, 0)
		n.add_child(side)
		var handle := Build.torus_mesh(0.03, 0.045, Color(0.75, 0.65, 0.45), 8)
		handle.rotation.z = PI / 2
		handle.position = Vector3(sx * (s * 0.5 + 0.02), s * 0.7, 0)
		n.add_child(handle)
	var lid := Build.box_mesh(Vector3(s, 0.03, s), WOOD.lightened(0.05))
	lid.position = Vector3(0.05, s, 0.03)
	lid.rotation = Vector3(0.0, 0.1, 0.18)
	n.add_child(lid)
	var stencil := Build.box_mesh(Vector3(0.2, 0.08, 0.005), Color(0.15, 0.12, 0.1))
	stencil.position = Vector3(0, 0.3, s * 0.5 + 0.012)
	n.add_child(stencil)
	return n


# --- Reef --------------------------------------------------------------------------------

static func oyster() -> Node3D:
	return _pearl_shell(Color(0.96, 0.94, 0.9))


static func black_pearl() -> Node3D:
	return _pearl_shell(Color(0.18, 0.2, 0.25))


static func _pearl_shell(pearl_col: Color) -> Node3D:
	var n := Node3D.new()
	var rough := Color(0.55, 0.52, 0.48)
	var lower := Build.dome_mesh(0.07, 0.025, rough, 12)
	lower.rotation.x = PI
	lower.position.y = 0.025
	n.add_child(lower)
	var inside := Build.cylinder_mesh(0.065, 0.004, Color(0.85, 0.88, 0.92), 14)
	inside.position.y = 0.026
	n.add_child(inside)
	var upper := Build.dome_mesh(0.07, 0.022, rough.darkened(0.1), 12)
	upper.position = Vector3(0, 0.03, -0.06)
	upper.rotation.x = -1.0
	n.add_child(upper)
	var pearl := Build.sphere_mesh(0.016, pearl_col, 12)
	var m := StandardMaterial3D.new()
	m.albedo_color = pearl_col
	m.roughness = 0.1
	m.metallic = 0.35
	m.clearcoat_enabled = true
	pearl.material_override = m
	pearl.position = Vector3(0, 0.044, 0.01)
	n.add_child(pearl)
	return n


static func giant_clam() -> Node3D:
	var n := Node3D.new()
	var col := Color(0.85, 0.82, 0.72)
	for side in [-1, 1]:
		var half := Build.dome_mesh(0.28, 0.12, col, 16)
		half.rotation = Vector3(0, 0, side * (PI / 2 - 0.35))
		half.position = Vector3(side * 0.04, 0.14, 0)
		n.add_child(half)
		for k in 5:
			var ridge := Build.box_mesh(Vector3(0.02, 0.04, 0.5), col.darkened(0.12))
			ridge.position = Vector3(side * (0.05 + k * 0.025), 0.06 + k * 0.05, 0)
			ridge.rotation.z = side * (PI / 2 - 0.35)
			n.add_child(ridge)
	var mantle := Build.box_mesh(Vector3(0.08, 0.05, 0.42), Color(0.2, 0.5, 0.75))
	mantle.position.y = 0.26
	n.add_child(mantle)
	return n


# --- Old wreck ---------------------------------------------------------------------------

static func gold_bar() -> Node3D:
	var n := Node3D.new()
	var bar := Build.cylinder_mesh(0.06, 0.045, GOLD, 4, 0.045)
	bar.rotation.y = PI / 4
	bar.scale = Vector3(1.0, 1.0, 2.2)
	bar.position.y = 0.023
	var m := StandardMaterial3D.new()
	m.albedo_color = GOLD
	m.metallic = 0.9
	m.roughness = 0.3
	bar.material_override = m
	n.add_child(bar)
	var stamp := Build.box_mesh(Vector3(0.03, 0.003, 0.05), GOLD.darkened(0.3))
	stamp.position.y = 0.046
	n.add_child(stamp)
	return n


static func silver_plate() -> Node3D:
	var n := Node3D.new()
	var plate := Build.cylinder_mesh(0.13, 0.012, SILVER.darkened(0.25), 20, 0.1)
	plate.position.y = 0.006
	n.add_child(plate)
	var rim := Build.torus_mesh(0.115, 0.13, SILVER.darkened(0.15), 20)
	rim.position.y = 0.012
	n.add_child(rim)
	var crest := Build.cylinder_mesh(0.035, 0.004, Color(0.25, 0.3, 0.25), 10)
	crest.position.y = 0.013
	n.add_child(crest)
	return n


static func spyglass() -> Node3D:
	var n := Node3D.new()
	for i in 3:
		var tube := Build.cylinder_mesh(0.025 - i * 0.004, 0.14, BRASS.darkened(0.2 + i * 0.05), 12)
		tube.rotation.z = PI / 2
		tube.position = Vector3(-0.12 + i * 0.12, 0.026, 0)
		n.add_child(tube)
		var ring := Build.torus_mesh(0.022 - i * 0.004, 0.028 - i * 0.004, BRASS.darkened(0.4), 10)
		ring.rotation.z = PI / 2
		ring.position = Vector3(-0.05 + i * 0.12, 0.026, 0)
		n.add_child(ring)
	var grip := Build.cylinder_mesh(0.027, 0.08, Color(0.3, 0.18, 0.1), 12)
	grip.rotation.z = PI / 2
	grip.position = Vector3(-0.12, 0.026, 0)
	n.add_child(grip)
	return n


static func sea_chest() -> Node3D:
	var n := Node3D.new()
	var body := Build.box_mesh(Vector3(0.5, 0.3, 0.32), WOOD.darkened(0.15))
	body.position.y = 0.15
	n.add_child(body)
	var lid := Build.cylinder_mesh(0.16, 0.5, WOOD.darkened(0.1), 12)
	lid.rotation.z = PI / 2
	lid.scale = Vector3(1.0, 1.0, 1.0)
	lid.position.y = 0.3
	n.add_child(lid)
	for x in [-0.2, 0.0, 0.2]:
		var band := Build.box_mesh(Vector3(0.04, 0.32, 0.33), Color(0.3, 0.3, 0.28))
		band.position = Vector3(x, 0.16, 0)
		n.add_child(band)
		var arc := Build.torus_mesh(0.155, 0.17, Color(0.3, 0.3, 0.28), 12)
		arc.rotation.z = PI / 2
		arc.position = Vector3(x, 0.3, 0)
		n.add_child(arc)
	var lock := Build.box_mesh(Vector3(0.06, 0.08, 0.03), BRASS.darkened(0.3))
	lock.position = Vector3(0, 0.27, 0.17)
	n.add_child(lock)
	return n


static func cannonball() -> Node3D:
	var n := Node3D.new()
	var ball := Build.sphere_mesh(0.07, Color(0.16, 0.16, 0.16), 12)
	ball.position.y = 0.07
	n.add_child(ball)
	var crust := Build.sphere_mesh(0.03, Color(0.45, 0.25, 0.12), 6)
	crust.position = Vector3(0.04, 0.11, 0.02)
	n.add_child(crust)
	return n


# --- Newer wreck -------------------------------------------------------------------------

static func porthole() -> Node3D:
	var n := Node3D.new()
	var rim := Build.torus_mesh(0.13, 0.19, BRASS, 18)
	rim.position.y = 0.025
	n.add_child(rim)
	var glass := Build.cylinder_mesh(0.13, 0.015, Color(0.5, 0.7, 0.75, 0.5), 18)
	glass.position.y = 0.025
	n.add_child(glass)
	for k in 3:
		var dog := Build.box_mesh(Vector3(0.04, 0.04, 0.07), BRASS.darkened(0.2))
		var a := TAU * k / 3.0
		dog.position = Vector3(cos(a) * 0.21, 0.03, sin(a) * 0.21)
		dog.rotation.y = -a
		n.add_child(dog)
	var hinge := Build.cylinder_mesh(0.02, 0.08, BRASS.darkened(0.3), 8)
	hinge.rotation.x = PI / 2
	hinge.position = Vector3(-0.2, 0.03, 0)
	n.add_child(hinge)
	return n


static func ships_clock() -> Node3D:
	var n := Node3D.new()
	var case_ := Build.cylinder_mesh(0.1, 0.06, BRASS, 18)
	case_.position.y = 0.03
	n.add_child(case_)
	var face := Build.cylinder_mesh(0.085, 0.062, Color(0.95, 0.93, 0.86), 18)
	face.position.y = 0.032
	n.add_child(face)
	for k in 12:
		var tick := Build.box_mesh(Vector3(0.004, 0.002, 0.012), Color(0.1, 0.1, 0.1))
		var a := TAU * k / 12.0
		tick.position = Vector3(cos(a) * 0.072, 0.064, sin(a) * 0.072)
		tick.rotation.y = -a + PI / 2
		n.add_child(tick)
	for hand in [[0.05, 0.6], [0.065, 2.4]]:
		var h := Build.box_mesh(Vector3(0.004, 0.002, hand[0]), Color(0.1, 0.1, 0.1))
		h.position = Vector3(sin(hand[1]) * hand[0] * 0.5, 0.066, cos(hand[1]) * hand[0] * 0.5)
		h.rotation.y = hand[1]
		n.add_child(h)
	return n


static func gauge() -> Node3D:
	var n := Node3D.new()
	var case_ := Build.cylinder_mesh(0.06, 0.035, BRASS.darkened(0.1), 16)
	case_.position.y = 0.018
	n.add_child(case_)
	var face := Build.cylinder_mesh(0.05, 0.037, Color(0.95, 0.95, 0.9), 16)
	face.position.y = 0.019
	n.add_child(face)
	var red := Build.box_mesh(Vector3(0.03, 0.002, 0.008), Color(0.85, 0.15, 0.1))
	red.position = Vector3(0.025, 0.038, -0.02)
	red.rotation.y = 0.8
	n.add_child(red)
	var needle := Build.box_mesh(Vector3(0.003, 0.002, 0.04), Color(0.1, 0.1, 0.1))
	needle.position = Vector3(0.008, 0.039, 0.0)
	needle.rotation.y = 0.5
	n.add_child(needle)
	var stem := Build.cylinder_mesh(0.01, 0.05, BRASS.darkened(0.2), 8)
	stem.rotation.x = PI / 2
	stem.position = Vector3(0, 0.018, 0.08)
	n.add_child(stem)
	return n


static func sextant() -> Node3D:
	var n := Node3D.new()
	var arc := Build.torus_mesh(0.14, 0.16, BRASS, 20)
	arc.scale = Vector3(1, 1, 0.5)
	arc.position = Vector3(0, 0.01, 0.06)
	n.add_child(arc)
	for a in [-0.5, 0.5]:
		var arm := Build.box_mesh(Vector3(0.012, 0.008, 0.18), BRASS.darkened(0.2))
		arm.position = Vector3(sin(a) * 0.08, 0.01, -0.02 + cos(a) * 0.02)
		arm.rotation.y = a
		n.add_child(arm)
	var scope := Build.cylinder_mesh(0.012, 0.09, Color(0.15, 0.15, 0.15), 10)
	scope.rotation.z = PI / 2
	scope.position = Vector3(0, 0.025, -0.04)
	n.add_child(scope)
	var handle := Build.box_mesh(Vector3(0.025, 0.02, 0.07), WOOD)
	handle.position = Vector3(0, 0.012, -0.09)
	n.add_child(handle)
	return n


# --- Trench ------------------------------------------------------------------------------

static func amphora() -> Node3D:
	var n := Node3D.new()
	var clay := Color(0.68, 0.4, 0.25)
	var body := Build.sphere_mesh(0.14, clay, 14)
	body.scale = Vector3(1.0, 1.0, 1.8)
	body.position = Vector3(0, 0.14, 0)
	n.add_child(body)
	var neck := Build.cylinder_mesh(0.05, 0.18, clay, 12)
	neck.rotation.x = PI / 2
	neck.position = Vector3(0, 0.14, 0.32)
	n.add_child(neck)
	var lip := Build.torus_mesh(0.045, 0.065, clay.darkened(0.1), 12)
	lip.rotation.x = PI / 2
	lip.position = Vector3(0, 0.14, 0.41)
	n.add_child(lip)
	for sx in [-1, 1]:
		var handle := Build.torus_mesh(0.04, 0.055, clay, 10)
		handle.rotation.z = PI / 2
		handle.position = Vector3(sx * 0.06, 0.18, 0.28)
		n.add_child(handle)
	var toe := Build.cylinder_mesh(0.02, 0.1, clay, 8, 0.05)
	toe.rotation.x = -PI / 2
	toe.position = Vector3(0, 0.14, -0.3)
	n.add_child(toe)
	var crust := Build.sphere_mesh(0.05, Color(0.85, 0.82, 0.74), 6)
	crust.position = Vector3(0.08, 0.24, -0.05)
	crust.scale = Vector3(1, 0.4, 1.4)
	n.add_child(crust)
	return n


static func ammonite() -> Node3D:
	var n := Node3D.new()
	var stone := Color(0.62, 0.55, 0.45)
	var disc := Build.cylinder_mesh(0.09, 0.04, stone, 18)
	disc.position.y = 0.02
	n.add_child(disc)
	for k in 6:
		var whorl := Build.torus_mesh(0.012 + k * 0.013, 0.018 + k * 0.013, stone.darkened(0.12 + k * 0.02), 16)
		whorl.position = Vector3(-k * 0.003, 0.041, 0)
		whorl.scale = Vector3(1, 0.4, 1)
		n.add_child(whorl)
	for k in 14:
		var rib := Build.box_mesh(Vector3(0.004, 0.006, 0.02), stone.lightened(0.08))
		var a := TAU * k / 14.0
		rib.position = Vector3(cos(a) * 0.078, 0.042, sin(a) * 0.078)
		rib.rotation.y = -a
		n.add_child(rib)
	return n


static func whale_tooth() -> Node3D:
	var n := Node3D.new()
	var ivory := Color(0.93, 0.9, 0.8)
	var tooth := Build.cylinder_mesh(0.005, 0.18, ivory, 12, 0.04)
	tooth.rotation = Vector3(0, 0, PI / 2 + 0.15)
	tooth.position = Vector3(0, 0.035, 0)
	n.add_child(tooth)
	var root := Build.sphere_mesh(0.04, ivory.darkened(0.08), 10)
	root.scale = Vector3(0.8, 1.0, 1.0)
	root.position = Vector3(-0.09, 0.04, 0)
	n.add_child(root)
	# scrimshaw: a little ship scratched into the side
	var hull := Build.box_mesh(Vector3(0.05, 0.002, 0.012), Color(0.15, 0.15, 0.18))
	hull.position = Vector3(0.0, 0.058, 0.0)
	n.add_child(hull)
	var mast := Build.box_mesh(Vector3(0.002, 0.002, 0.025), Color(0.15, 0.15, 0.18))
	mast.position = Vector3(0.0, 0.059, -0.015)
	n.add_child(mast)
	return n
