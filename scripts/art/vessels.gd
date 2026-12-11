class_name Vessels
## The boats the crew work their way up through before the barge, and the
## props for the dock's odd jobs. Every builder returns a Node3D at the
## origin, bow (or front) towards +z, with the deck (or floor, or ground) at
## local y = 0. Built from simple shapes in the same chunky style as the barge.

const HULL_GREEN := Color(0.2, 0.42, 0.36)
const HULL_BLUE := Color(0.18, 0.32, 0.5)
const HULL_RED := Color(0.62, 0.2, 0.14)
const ANTIFOUL := Color(0.45, 0.14, 0.1)
const WOOD := Color(0.52, 0.36, 0.22)
const WOOD_DARK := Color(0.36, 0.25, 0.16)
const WOOD_LIGHT := Color(0.66, 0.5, 0.33)
const WHITE := Color(0.92, 0.9, 0.84)
const STEEL := Color(0.42, 0.43, 0.44)
const YELLOW := Color(0.95, 0.72, 0.12)
const BRASS := Color(0.78, 0.6, 0.25)
const BLACK := Color(0.12, 0.12, 0.13)


# --- The dinghy ------------------------------------------------------------------------

## A 4.2 m by 1.8 m open wooden boat: four thwarts to sit on, an outboard
## with a tiller on the transom, and a little bell on a post up in the bow.
static func dinghy() -> Node3D:
	var n := Node3D.new()
	n.name = "Dinghy"
	var hull := _hull(4.2, 1.8, 0.55, 0.42, HULL_GREEN, ANTIFOUL, 0.55)
	n.add_child(hull)
	# floorboards
	for i in 5:
		var board := Build.box_mesh(Vector3(0.16, 0.04, 2.9), WOOD_LIGHT)
		board.position = Vector3(-0.4 + i * 0.2, -0.02, -0.15)
		n.add_child(board)
	# four thwarts across, the stern one wider for whoever's steering
	for z in [-1.35, -0.55, 0.25, 1.0]:
		var w := _beam_at(4.2, 1.8, z) * 2.0 - 0.12
		var seat := Build.box_mesh(Vector3(w, 0.05, 0.3 if z > -1.0 else 0.4), WOOD)
		seat.position = Vector3(0, 0.36, z)
		n.add_child(seat)
		for sx in [-1, 1]:
			var knee := Build.box_mesh(Vector3(0.05, 0.36, 0.05), WOOD_DARK)
			knee.position = Vector3(sx * w * 0.3, 0.18, z)
			n.add_child(knee)
	# outboard on the transom, tiller reaching forward
	var motor := Node3D.new()
	motor.name = "Outboard"
	motor.position = Vector3(0, 0.45, -2.12)
	n.add_child(motor)
	var cowl := Build.box_mesh(Vector3(0.34, 0.36, 0.44), Color(0.16, 0.2, 0.24))
	cowl.position = Vector3(0, 0.22, -0.14)
	motor.add_child(cowl)
	var cap := Build.box_mesh(Vector3(0.3, 0.06, 0.4), Color(0.85, 0.3, 0.12))
	cap.position = Vector3(0, 0.43, -0.14)
	motor.add_child(cap)
	var leg := Build.box_mesh(Vector3(0.1, 0.95, 0.14), Color(0.2, 0.22, 0.24))
	leg.position = Vector3(0, -0.45, -0.2)
	motor.add_child(leg)
	var prop := Build.cylinder_mesh(0.13, 0.04, STEEL, 8)
	prop.rotation.x = PI / 2
	prop.position = Vector3(0, -0.88, -0.3)
	motor.add_child(prop)
	var clamp := Build.box_mesh(Vector3(0.2, 0.16, 0.12), STEEL)
	clamp.position = Vector3(0, 0.0, 0.04)
	motor.add_child(clamp)
	var tiller := Build.cylinder_mesh(0.025, 0.8, BLACK, 6)
	tiller.rotation.x = PI / 2 - 0.15
	tiller.position = Vector3(0, 0.26, 0.42)
	motor.add_child(tiller)
	var grip := Build.cylinder_mesh(0.035, 0.18, Color(0.85, 0.3, 0.12), 6)
	grip.rotation.x = PI / 2 - 0.15
	grip.position = Vector3(0, 0.31, 0.8)
	motor.add_child(grip)
	# the bell on its post in the bow
	var bell := ship_bell(0.9)
	bell.name = "Bell"
	bell.position = Vector3(0, 0.0, 1.45)
	n.add_child(bell)
	# a painter rope coiled up front and a pair of oars along the thwarts
	var coil := Props.rope_coil()
	coil.scale = Vector3.ONE * 0.6
	coil.position = Vector3(0.25, 0.02, 1.15)
	n.add_child(coil)
	for sx in [-1, 1]:
		var oar := Build.cylinder_mesh(0.03, 2.4, WOOD_LIGHT, 6)
		oar.rotation.x = PI / 2
		oar.position = Vector3(sx * 0.55, 0.42, -0.2)
		n.add_child(oar)
		var blade := Build.box_mesh(Vector3(0.14, 0.02, 0.5), WOOD_LIGHT)
		blade.position = Vector3(sx * 0.55, 0.42, -1.3)
		n.add_child(blade)
	return n


## A little brass bell hung under a crossbar on a post, about `height` tall.
static func ship_bell(height: float = 0.9) -> Node3D:
	var n := Node3D.new()
	var post := Build.cylinder_mesh(0.04, height, WOOD_DARK, 6)
	post.position = Vector3(0, height * 0.5, 0)
	n.add_child(post)
	var bar := Build.box_mesh(Vector3(0.34, 0.05, 0.05), WOOD_DARK)
	bar.position = Vector3(0.12, height - 0.02, 0)
	n.add_child(bar)
	var body := Build.cylinder_mesh(0.06, 0.16, BRASS, 10, 0.03)
	body.position = Vector3(0.22, height - 0.15, 0)
	n.add_child(body)
	var lip := Build.torus_mesh(0.045, 0.075, BRASS.darkened(0.15), 10)
	lip.position = Vector3(0.22, height - 0.23, 0)
	n.add_child(lip)
	var pull := Build.cylinder_mesh(0.008, 0.3, Props.ROPE, 4)
	pull.position = Vector3(0.22, height - 0.42, 0)
	n.add_child(pull)
	return n


# --- The fishing boat ------------------------------------------------------------------

## A 9 m by 3.2 m workboat: high bulwarks, a little wheelhouse up forward
## with its back open, and a flat working deck aft with a fish hold hatch.
## The cherry picker (see cherry_picker) is a separate piece to bolt on aft.
static func fishing_boat() -> Node3D:
	var n := Node3D.new()
	n.name = "FishingBoat"
	n.add_child(_hull(9.0, 3.2, 1.3, 0.75, HULL_BLUE, ANTIFOUL, 0.7))
	# deck planks over the whole length
	var deck_len := 8.0
	for i in 9:
		var x := -1.25 + i * 0.31
		var plank := Build.box_mesh(Vector3(0.28, 0.05, deck_len), WOOD)
		plank.position = Vector3(x, -0.025, -0.35)
		n.add_child(plank)
	# a rubbing strake and a white sheer stripe along each side
	for sx in [-1, 1]:
		var stripe := Build.box_mesh(Vector3(0.04, 0.12, 7.2), WHITE)
		stripe.position = Vector3(sx * 1.6, 0.5, -0.4)
		n.add_child(stripe)
	# fish hold hatch on the working deck
	var hatch := Build.box_mesh(Vector3(1.3, 0.22, 1.2), WOOD_DARK)
	hatch.position = Vector3(0, 0.11, -1.6)
	n.add_child(hatch)
	var lid := Build.box_mesh(Vector3(1.15, 0.05, 1.05), Color(0.62, 0.6, 0.55))
	lid.position = Vector3(0, 0.24, -1.6)
	n.add_child(lid)
	# the wheelhouse, forward of midships, back open to the deck
	var house := Node3D.new()
	house.name = "Wheelhouse"
	house.position = Vector3(0, 0, 1.6)
	n.add_child(house)
	var hw := 2.2
	var hd := 1.9
	var hh := 2.0
	var wall := WHITE
	for sx in [-1, 1]:
		var side := Build.box_mesh(Vector3(0.08, hh * 0.45, hd), wall)
		side.position = Vector3(sx * hw * 0.5, hh * 0.225, 0)
		house.add_child(side)
		var post := Build.box_mesh(Vector3(0.1, hh, 0.1), wall)
		post.position = Vector3(sx * hw * 0.5, hh * 0.5, -hd * 0.5)
		house.add_child(post)
		var fpost := Build.box_mesh(Vector3(0.1, hh, 0.1), wall)
		fpost.position = Vector3(sx * hw * 0.5, hh * 0.5, hd * 0.5)
		house.add_child(fpost)
		var pane := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.03, hh * 0.45, hd - 0.2)
		pane.mesh = pb
		pane.material_override = Build.glass()
		pane.position = Vector3(sx * hw * 0.5, hh * 0.7, 0)
		house.add_child(pane)
	var front := Build.box_mesh(Vector3(hw, hh * 0.45, 0.08), wall)
	front.position = Vector3(0, hh * 0.225, hd * 0.5)
	house.add_child(front)
	var screen := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(hw - 0.2, hh * 0.45, 0.03)
	screen.mesh = sb
	screen.material_override = Build.glass()
	screen.position = Vector3(0, hh * 0.7, hd * 0.5)
	screen.rotation.x = -0.12
	house.add_child(screen)
	var roof := Build.box_mesh(Vector3(hw + 0.3, 0.1, hd + 0.4), HULL_BLUE.darkened(0.2))
	roof.position = Vector3(0, hh + 0.05, 0.05)
	house.add_child(roof)
	var console := Build.box_mesh(Vector3(1.2, 0.9, 0.4), WOOD_DARK)
	console.position = Vector3(0, 0.45, hd * 0.5 - 0.3)
	house.add_child(console)
	var wheel := Props.ships_wheel()
	wheel.scale = Vector3.ONE * 0.55
	wheel.position = Vector3(0, 1.05, hd * 0.5 - 0.55)
	house.add_child(wheel)
	# mast and lights on the roof, a horn, a lifebuoy on the back post
	var mast := Build.cylinder_mesh(0.05, 1.6, WHITE, 6)
	mast.position = Vector3(0, hh + 0.85, -0.3)
	house.add_child(mast)
	var lamp := Build.sphere_mesh(0.08, Color(1.0, 0.95, 0.8), 8)
	lamp.material_override = Build.emissive(Color(1.0, 0.92, 0.7), 1.5)
	lamp.position = Vector3(0, hh + 1.68, -0.3)
	house.add_child(lamp)
	var horn := Build.cylinder_mesh(0.05, 0.3, BRASS, 8, 0.1)
	horn.rotation.x = PI / 2
	horn.position = Vector3(0.6, hh + 0.2, 0.6)
	house.add_child(horn)
	var buoy := Props.lifebuoy()
	buoy.scale = Vector3.ONE * 0.7
	buoy.rotation.y = PI / 2
	buoy.position = Vector3(hw * 0.5 + 0.06, 1.3, -hd * 0.5)
	house.add_child(buoy)
	# bow: a fairlead and a bollard; stern: two bollards and fenders
	var bow_bollard := Build.cylinder_mesh(0.1, 0.3, BLACK, 8)
	bow_bollard.position = Vector3(0, 0.15, 3.6)
	n.add_child(bow_bollard)
	for sx in [-1, 1]:
		var b := Build.cylinder_mesh(0.1, 0.3, BLACK, 8)
		b.position = Vector3(sx * 1.1, 0.15, -3.9)
		n.add_child(b)
		for z in [-2.5, 0.0, 2.2]:
			var fender := Build.capsule_mesh(0.13, 0.6, Color(0.9, 0.35, 0.12))
			fender.position = Vector3(sx * 1.72, 0.15, z)
			n.add_child(fender)
	# fish boxes and a net heap on the working deck
	var crate := fish_crate()
	crate.position = Vector3(-0.9, 0.0, -3.1)
	crate.rotation.y = 0.2
	n.add_child(crate)
	var crate2 := fish_crate(false)
	crate2.position = Vector3(-0.9, 0.3, -3.1)
	crate2.rotation.y = 0.35
	n.add_child(crate2)
	var net := Build.dome_mesh(0.6, 0.35, Color(0.25, 0.4, 0.3), 10)
	net.scale = Vector3(1.3, 1.0, 0.9)
	net.position = Vector3(0.9, 0.0, -0.4)
	n.add_child(net)
	for k in 3:
		var float_ball := Build.sphere_mesh(0.09, Color(0.95, 0.55, 0.1), 6)
		float_ball.position = Vector3(0.6 + k * 0.25, 0.3, -0.3 + (k % 2) * 0.2)
		n.add_child(float_ball)
	return n


## A small knuckle-boom crane for the fishing boat, about 6 m of reach. Pose
## it through its parts: "Slew" turns about y, "Boom" pitches about x (up from
## level), "Knuckle" folds the outer arm about x, and "Tip" is where the hook
## hangs. At rest the boom is up and the outer arm folded back down beside it.
static func cherry_picker() -> Node3D:
	var n := Node3D.new()
	n.name = "CherryPicker"
	var pedestal := Build.cylinder_mesh(0.32, 0.7, YELLOW.darkened(0.1), 12)
	pedestal.position = Vector3(0, 0.35, 0)
	n.add_child(pedestal)
	var flange := Build.cylinder_mesh(0.42, 0.06, STEEL, 12)
	flange.position = Vector3(0, 0.03, 0)
	n.add_child(flange)
	var slew := Node3D.new()
	slew.name = "Slew"
	slew.position = Vector3(0, 0.7, 0)
	n.add_child(slew)
	var turret := Build.box_mesh(Vector3(0.6, 0.45, 0.7), YELLOW)
	turret.position = Vector3(0, 0.22, -0.05)
	slew.add_child(turret)
	var seat := Build.box_mesh(Vector3(0.4, 0.08, 0.35), BLACK)
	seat.position = Vector3(0.45, 0.2, -0.25)
	slew.add_child(seat)
	var levers := Build.box_mesh(Vector3(0.12, 0.3, 0.2), STEEL)
	levers.position = Vector3(0.45, 0.4, 0.0)
	slew.add_child(levers)
	var boom := Node3D.new()
	boom.name = "Boom"
	boom.position = Vector3(0, 0.45, 0.15)
	boom.rotation.x = -0.9
	slew.add_child(boom)
	var arm1 := 3.3
	var a1 := Build.box_mesh(Vector3(0.24, 0.28, arm1), YELLOW)
	a1.position = Vector3(0, 0, arm1 * 0.5)
	boom.add_child(a1)
	var ram := Build.cylinder_mesh(0.06, 1.5, STEEL, 8)
	ram.rotation.x = PI / 2 - 0.35
	ram.position = Vector3(0, -0.28, 0.75)
	boom.add_child(ram)
	var pin := Build.cylinder_mesh(0.09, 0.34, STEEL, 8)
	pin.rotation.z = PI / 2
	boom.add_child(pin)
	var knuckle := Node3D.new()
	knuckle.name = "Knuckle"
	knuckle.position = Vector3(0, 0, arm1)
	knuckle.rotation.x = 2.85
	boom.add_child(knuckle)
	var kpin := Build.cylinder_mesh(0.08, 0.32, STEEL, 8)
	kpin.rotation.z = PI / 2
	knuckle.add_child(kpin)
	var arm2 := 2.9
	var a2 := Build.box_mesh(Vector3(0.2, 0.22, arm2), YELLOW.lightened(0.05))
	a2.position = Vector3(0, 0, arm2 * 0.5)
	knuckle.add_child(a2)
	var head := Build.box_mesh(Vector3(0.26, 0.2, 0.2), STEEL)
	head.position = Vector3(0, 0, arm2)
	knuckle.add_child(head)
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = Vector3(0, -0.12, arm2 + 0.05)
	knuckle.add_child(tip)
	var sheave := Build.cylinder_mesh(0.07, 0.06, BLACK, 8)
	sheave.rotation.z = PI / 2
	tip.add_child(sheave)
	return n


# --- Dock odd-job props -------------------------------------------------------------

## A blue plastic fish box, with a catch in it unless `full` is false.
static func fish_crate(full: bool = true) -> Node3D:
	var n := Node3D.new()
	n.name = "FishCrate"
	var blue := Color(0.2, 0.42, 0.68)
	var base := Build.box_mesh(Vector3(0.7, 0.04, 0.45), blue)
	base.position = Vector3(0, 0.02, 0)
	n.add_child(base)
	for sx in [-1, 1]:
		var side := Build.box_mesh(Vector3(0.04, 0.26, 0.45), blue)
		side.position = Vector3(sx * 0.33, 0.13, 0)
		n.add_child(side)
		var end := Build.box_mesh(Vector3(0.7, 0.26, 0.04), blue)
		end.position = Vector3(0, 0.13, sx * 0.205)
		n.add_child(end)
		var handle := Build.box_mesh(Vector3(0.05, 0.04, 0.14), blue.darkened(0.3))
		handle.position = Vector3(sx * 0.36, 0.2, 0)
		n.add_child(handle)
	if full:
		var ice := Build.box_mesh(Vector3(0.62, 0.1, 0.38), Color(0.72, 0.8, 0.84))
		ice.position = Vector3(0, 0.12, 0)
		n.add_child(ice)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for k in 5:
			var fish := Build.capsule_mesh(0.045, 0.34, Color(0.42, 0.5, 0.56).lerp(Color(0.55, 0.45, 0.28), rng.randf() * 0.6))
			fish.rotation = Vector3(PI / 2, rng.randf_range(-0.5, 0.5), 0.0)
			fish.position = Vector3(rng.randf_range(-0.18, 0.18), 0.21 + k * 0.012, rng.randf_range(-0.1, 0.1))
			fish.rotation.y += PI / 2 if k % 2 == 0 else 0.0
			n.add_child(fish)
			var tail := Build.box_mesh(Vector3(0.1, 0.01, 0.06), Color(0.5, 0.55, 0.6))
			tail.position = fish.position + fish.basis * Vector3(0, 0.2, 0)
			tail.rotation.y = fish.rotation.y
			n.add_child(tail)
	return n


## A wooden fishmonger's handcart: two big wheels, handles at the back, a
## striped canopy, crates of fish on the bed. Front is +z.
static func market_cart() -> Node3D:
	var n := Node3D.new()
	n.name = "MarketCart"
	var bed := Build.box_mesh(Vector3(1.3, 0.08, 2.0), WOOD)
	bed.position = Vector3(0, 0.7, 0)
	n.add_child(bed)
	for sx in [-1, 1]:
		var rail := Build.box_mesh(Vector3(0.05, 0.22, 2.0), WOOD_DARK)
		rail.position = Vector3(sx * 0.63, 0.85, 0)
		n.add_child(rail)
		var wheel := Build.torus_mesh(0.36, 0.44, WOOD_DARK, 14)
		wheel.rotation.z = PI / 2
		wheel.position = Vector3(sx * 0.75, 0.44, 0.2)
		n.add_child(wheel)
		for k in 4:
			var spoke := Build.box_mesh(Vector3(0.03, 0.74, 0.04), WOOD_DARK)
			spoke.rotation.x = k * PI / 4
			spoke.position = wheel.position
			n.add_child(spoke)
		var handle := Build.cylinder_mesh(0.03, 1.0, WOOD_LIGHT, 6)
		handle.rotation.x = PI / 2 - 0.25
		handle.position = Vector3(sx * 0.5, 0.82, -1.4)
		n.add_child(handle)
		var leg := Build.box_mesh(Vector3(0.05, 0.66, 0.05), WOOD_DARK)
		leg.position = Vector3(sx * 0.55, 0.35, -0.85)
		n.add_child(leg)
		var pole := Build.cylinder_mesh(0.025, 1.4, WOOD_LIGHT, 6)
		pole.position = Vector3(sx * 0.6, 1.45, -0.9)
		n.add_child(pole)
		var pole2 := Build.cylinder_mesh(0.025, 1.4, WOOD_LIGHT, 6)
		pole2.position = Vector3(sx * 0.6, 1.45, 0.9)
		n.add_child(pole2)
	var axle := Build.cylinder_mesh(0.035, 1.5, STEEL, 6)
	axle.rotation.z = PI / 2
	axle.position = Vector3(0, 0.44, 0.2)
	n.add_child(axle)
	# striped canopy
	for i in 6:
		var stripe := Build.box_mesh(Vector3(1.4, 0.03, 0.34), Color(0.85, 0.2, 0.16) if i % 2 == 0 else WHITE)
		stripe.position = Vector3(0, 2.16, -0.85 + i * 0.34)
		n.add_child(stripe)
	for k in 2:
		var crate := fish_crate()
		crate.position = Vector3(-0.3 + k * 0.6, 0.74, 0.45 - k * 0.8)
		crate.rotation.y = PI / 2 + 0.1 * k
		crate.scale = Vector3.ONE * 0.9
		n.add_child(crate)
	var sign_board := Build.box_mesh(Vector3(1.0, 0.28, 0.04), WOOD_LIGHT)
	sign_board.position = Vector3(0, 1.95, 1.0)
	n.add_child(sign_board)
	var label := Label3D.new()
	label.text = "FRESH FISH"
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 0
	label.modulate = Color(0.2, 0.15, 0.1)
	label.position = Vector3(0, 1.95, 1.025)
	n.add_child(label)
	return n


## A boat hauled out on the slipway, sat upright in a timber cradle, its
## bottom crusted with barnacles. Each patch is a MeshInstance3D named
## "Barnacles<n>" so a job can scrape them off one by one.
static func slipway_hull() -> Node3D:
	var n := Node3D.new()
	n.name = "SlipwayHull"
	var lift := 0.75
	var hull := _hull(7.0, 2.6, 1.2, 0.6, HULL_RED, ANTIFOUL, 0.65)
	hull.position = Vector3(0, lift + 1.2, 0)
	hull.rotation.x = 0.04
	n.add_child(hull)
	# the cradle: sleepers and shores either side
	for z in [-2.2, 0.0, 2.0]:
		var sleeper := Build.box_mesh(Vector3(3.2, 0.25, 0.3), WOOD_DARK)
		sleeper.position = Vector3(0, 0.12, z)
		n.add_child(sleeper)
		var block := Build.box_mesh(Vector3(0.4, lift + 0.4, 0.4), WOOD)
		block.position = Vector3(0, (lift + 0.4) * 0.5 + 0.2, z)
		n.add_child(block)
		for sx in [-1, 1]:
			var shore := Build.box_mesh(Vector3(0.12, 1.6, 0.12), WOOD)
			shore.position = Vector3(sx * 1.35, 0.95, z)
			shore.rotation.z = sx * 0.35
			n.add_child(shore)
	# barnacle patches down the bottom
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var k := 0
	for z in [-2.4, -1.2, 0.0, 1.2, 2.2]:
		for sx in [-1, 1]:
			var patch := MeshInstance3D.new()
			patch.name = "Barnacles%d" % k
			k += 1
			patch.mesh = _barnacle_patch(rng)
			patch.material_override = Build.mat(Color(0.78, 0.76, 0.68), 0.95)
			var on := _hull_point(7.0, 2.6, 1.2, 0.6, z, sx * 0.62)
			var up := _hull_point(7.0, 2.6, 1.2, 0.6, z, sx * 0.72) - on
			patch.position = on + Vector3(0, lift + 1.2, 0)
			patch.scale = Vector3(1.5, 1.2, 1.6)
			var out: Vector2 = Vector2(up.y, -up.x) * sx
			patch.rotation = Vector3(0, 0, atan2(-out.x, out.y))
			n.add_child(patch)
	# a ladder up the side and a bucket and scraper at the foot of it
	var ladder := Node3D.new()
	ladder.position = Vector3(1.55, 0, -0.8)
	ladder.rotation.z = 0.28
	n.add_child(ladder)
	for sz in [-0.22, 0.22]:
		var rail := Build.box_mesh(Vector3(0.06, 2.8, 0.06), WOOD_LIGHT)
		rail.position = Vector3(0, 1.4, sz)
		ladder.add_child(rail)
	for i in 8:
		var rung := Build.box_mesh(Vector3(0.05, 0.04, 0.44), WOOD_LIGHT)
		rung.position = Vector3(0, 0.3 + i * 0.32, 0)
		ladder.add_child(rung)
	var bucket := Props.bucket()
	bucket.position = Vector3(2.3, 0, 0.3)
	n.add_child(bucket)
	return n


static func _barnacle_patch(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 14:
		var c := Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.4, 0.4))
		var r := rng.randf_range(0.04, 0.08)
		var h := r * rng.randf_range(0.8, 1.4)
		# a little cone with its top cut off
		var sides := 6
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
			var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
			var q0 := c + Vector3(cos(a0) * r * 0.45, h, sin(a0) * r * 0.45)
			var q1 := c + Vector3(cos(a1) * r * 0.45, h, sin(a1) * r * 0.45)
			for v in [p0, q0, p1, p1, q0, q1]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## The Odd Jobs board on the quay: a roofed noticeboard on two posts with
## job cards pinned to it. Faces +z.
static func odd_jobs_board() -> Node3D:
	var n := Node3D.new()
	n.name = "OddJobsBoard"
	for sx in [-1, 1]:
		var post := Build.box_mesh(Vector3(0.14, 2.5, 0.14), WOOD_DARK)
		post.position = Vector3(sx * 1.05, 1.25, 0)
		n.add_child(post)
	var board := Build.box_mesh(Vector3(2.0, 1.2, 0.08), WOOD)
	board.position = Vector3(0, 1.5, 0)
	n.add_child(board)
	var frame_top := Build.box_mesh(Vector3(2.1, 0.08, 0.12), WOOD_DARK)
	frame_top.position = Vector3(0, 2.12, 0)
	n.add_child(frame_top)
	var roof_l := Build.box_mesh(Vector3(1.25, 0.05, 0.5), HULL_RED.darkened(0.2))
	roof_l.position = Vector3(-0.55, 2.42, 0.02)
	roof_l.rotation.z = 0.35
	n.add_child(roof_l)
	var roof_r := Build.box_mesh(Vector3(1.25, 0.05, 0.5), HULL_RED.darkened(0.2))
	roof_r.position = Vector3(0.55, 2.42, 0.02)
	roof_r.rotation.z = -0.35
	n.add_child(roof_r)
	var title := Build.box_mesh(Vector3(1.3, 0.24, 0.04), WHITE)
	title.position = Vector3(0, 2.0, 0.05)
	n.add_child(title)
	var label := Label3D.new()
	label.name = "Title"
	label.text = "ODD JOBS"
	label.font_size = 64
	label.pixel_size = 0.0045
	label.outline_size = 0
	label.modulate = Color(0.25, 0.12, 0.08)
	label.position = Vector3(0, 2.0, 0.075)
	n.add_child(label)
	var cards := Node3D.new()
	cards.name = "Cards"
	n.add_child(cards)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var spots := [Vector2(-0.6, 1.62), Vector2(0.05, 1.66), Vector2(0.65, 1.6), Vector2(-0.35, 1.2), Vector2(0.4, 1.18)]
	for i in spots.size():
		var card := Build.box_mesh(Vector3(0.42, 0.32, 0.01), Color(0.95, 0.92, 0.8).darkened(rng.randf() * 0.12))
		card.name = "Card%d" % i
		card.position = Vector3(spots[i].x, spots[i].y, 0.05)
		card.rotation.z = rng.randf_range(-0.08, 0.08)
		cards.add_child(card)
		var pin := Build.sphere_mesh(0.02, Color(0.85, 0.15, 0.1), 6)
		pin.position = card.position + Vector3(0, 0.13, 0.015)
		cards.add_child(pin)
		for l in 3:
			var line := Build.box_mesh(Vector3(0.3 - l * 0.06, 0.015, 0.005), Color(0.3, 0.28, 0.25))
			line.position = card.position + Vector3(-0.03 * l, 0.05 - l * 0.06, 0.008)
			cards.add_child(line)
	var lamp := Build.sphere_mesh(0.07, Color(1.0, 0.92, 0.7), 8)
	lamp.material_override = Build.emissive(Color(1.0, 0.9, 0.6), 1.2)
	lamp.position = Vector3(0, 2.3, 0.25)
	n.add_child(lamp)
	return n


# --- Hull building --------------------------------------------------------------------

## A point on the hull's skin at `z` along it, `u` from -1 (port gunwale)
## through 0 (the keel) to 1 (starboard gunwale).
static func _hull_point(length: float, beam: float, depth: float, freeboard: float, z: float, u: float) -> Vector3:
	var t := z / (length * 0.5)
	var w := maxf(_beam_at(length, beam, z), 0.03)
	var sheer := freeboard + 0.18 * pow(maxf(t, 0.0), 2.0)
	var keel := freeboard - depth * (1.0 - pow(maxf(t, 0.0), 3.0) * 0.55)
	return Vector3(w * signf(u) * pow(absf(u), 0.55), keel + (sheer - keel) * pow(absf(u), 2.4), z)


## Half the beam at z along a hull `length` long and `beam` wide: full width
## aft of midships, drawing in to a fine bow.
static func _beam_at(length: float, beam: float, z: float) -> float:
	var t := clampf(z / (length * 0.5), -1.0, 1.0)
	var fwd := maxf(t, 0.0)
	var aft := maxf(-t, 0.0)
	return beam * 0.5 * (1.0 - pow(fwd, 2.2) * 0.93) * (1.0 - pow(aft, 4.0) * 0.18)


## An open hull lofted from cross-sections: `depth` from the gunwale down to
## the keel, gunwale `freeboard` above y = 0 (the floor/deck), topsides in
## `color` and the bottom below the waterline in `bottom`. Seen from inside
## too (double-sided), with a capping rail along the gunwale and a transom.
static func _hull(length: float, beam: float, depth: float, freeboard: float, color: Color, bottom: Color, waterline: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Hull"
	const SECTIONS := 16
	const AROUND := 9
	var rings: Array = []
	for k in SECTIONS + 1:
		var z := lerpf(-length * 0.5, length * 0.5, float(k) / SECTIONS)
		var ring: Array[Vector3] = []
		for i in AROUND:
			ring.append(_hull_point(length, beam, depth, freeboard, z, lerpf(-1.0, 1.0, float(i) / (AROUND - 1))))
		rings.append(ring)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := SurfaceTool.new()
	low.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wl := freeboard - waterline
	for k in SECTIONS:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		for i in AROUND - 1:
			var quad := [a[i], b[i], b[i + 1], a[i + 1]]
			var mid_y: float = (a[i].y + b[i + 1].y) * 0.5
			var st: SurfaceTool = low if mid_y < wl else top
			for v in [quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]]:
				st.add_vertex(v)
	top.generate_normals()
	low.generate_normals()
	for e in [[top, color], [low, bottom]]:
		var mi := MeshInstance3D.new()
		mi.mesh = (e[0] as SurfaceTool).commit()
		var m := StandardMaterial3D.new()
		m.albedo_color = e[1]
		m.roughness = 0.8
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		n.add_child(mi)
	# the transom across the stern
	var stern: Array = rings[0]
	var outline := PackedVector2Array()
	for p in stern:
		outline.append(Vector2(p.x, p.y))
	var transom := Build.extrude(outline, 0.06, color.darkened(0.15))
	transom.position = Vector3(0, 0, -length * 0.5 + 0.03)
	n.add_child(transom)
	# capping rail along each gunwale
	for side in [0, AROUND - 1]:
		for k in SECTIONS:
			var p: Vector3 = rings[k][side]
			var q: Vector3 = rings[k + 1][side]
			var rail := Build.box_mesh(Vector3(0.08, 0.06, 1.0), WOOD_DARK)
			var along := q - p
			var zb := along.normalized()
			var xb := Vector3.UP.cross(zb).normalized()
			rail.transform = Transform3D(Basis(xb, zb.cross(xb), zb * along.length()), (p + q) * 0.5 + Vector3(0, 0.03, 0))
			n.add_child(rail)
	return n
