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
	var custom := Props.custom_model("dinghy")
	if custom != null:
		# the clinker-built model, with the outboard hung on its transom as a
		# piece of its own so it can swing and tilt
		n.add_child(custom)
		var hung := Node3D.new()
		hung.name = "Outboard"
		hung.position = Vector3(0, 0.45, -2.12)
		n.add_child(hung)
		var ob := Props.custom_model("dinghy_outboard")
		if ob != null:
			hung.add_child(ob)
		return n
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
	var custom := Props.custom_model("fishing_boat")
	if custom != null:
		# the finished model; its wheel is modelled flat round the hub and
		# tilted back here, so the game can spin it about its own z
		n.add_child(custom)
		var hw := custom.find_child("HelmWheel", true, false) as Node3D
		if hw != null:
			hw.rotation.x = -0.55
		return n
	var length := 9.0
	var beam := 3.2
	n.add_child(_hull(length, beam, 1.3, 0.75, HULL_BLUE, ANTIFOUL, 0.7))
	# deck planks over the whole length, a little narrower than the hull
	for i in 9:
		var x := -1.25 + i * 0.31
		var plank := Build.box_mesh(Vector3(0.28, 0.05, 8.0), WOOD)
		plank.position = Vector3(x, -0.025, -0.35)
		n.add_child(plank)
	# a white sheer stripe and a dark rubbing strake along each side, following
	# the hull as it narrows to the bow
	for sx in [-1.0, 1.0]:
		for k in 12:
			var z0 := -4.1 + k * 0.62
			var z1 := z0 + 0.62
			var a := Vector3(sx * (_beam_at(length, beam, z0) + 0.01), 0.5 + 0.18 * pow(maxf(z0 / 4.5, 0.0), 2.0), z0)
			var b := Vector3(sx * (_beam_at(length, beam, z1) + 0.01), 0.5 + 0.18 * pow(maxf(z1 / 4.5, 0.0), 2.0), z1)
			var stripe := Build.box_mesh(Vector3(0.12, 1.0, 0.04), WHITE)
			Build.stretch_between(stripe, a, b)
			n.add_child(stripe)
			var strake := Build.box_mesh(Vector3(0.07, 1.0, 0.07), BLACK)
			Build.stretch_between(strake, a + Vector3(sx * 0.02, 0.16, 0), b + Vector3(sx * 0.02, 0.16, 0))
			n.add_child(strake)
		# fenders hanging on short lines over the side
		for z in [-2.6, -0.4, 1.8]:
			var side_x := _beam_at(length, beam, z) + 0.13
			var fender := Build.capsule_mesh(0.12, 0.55, Color(0.9, 0.35, 0.12))
			fender.position = Vector3(sx * side_x, 0.3, z)
			n.add_child(fender)
			var line := Build.cylinder_mesh(0.012, 0.3, Color(0.85, 0.82, 0.7), 4)
			line.position = Vector3(sx * side_x, 0.72, z)
			n.add_child(line)
	# fish hold hatch on the working deck, with a coaming and a lid
	var hatch := Build.box_mesh(Vector3(1.3, 0.22, 1.2), WOOD_DARK)
	hatch.position = Vector3(0, 0.11, -1.6)
	n.add_child(hatch)
	var lid := Build.box_mesh(Vector3(1.15, 0.05, 1.05), Color(0.62, 0.6, 0.55))
	lid.position = Vector3(0, 0.24, -1.6)
	n.add_child(lid)
	for sx in [-1, 1]:
		var dog := Build.box_mesh(Vector3(0.06, 0.06, 0.16), STEEL)
		dog.position = Vector3(sx * 0.6, 0.26, -1.6)
		n.add_child(dog)
	n.add_child(_trawler_house(Vector3(0, 0, 1.6)))
	# bow: a stainless pulpit rail round the stem, the anchor on its roller
	var rail_col := Color(0.82, 0.84, 0.86)
	var pulpit: Array[Vector3] = []
	for k in 7:
		var z := 2.9 + k * 0.25
		pulpit.append(Vector3(_beam_at(length, beam, z) - 0.1, 1.55 + 0.18 * pow(z / 4.5, 2.0), z))
	for k in range(pulpit.size() - 1, -1, -1):
		var p := pulpit[k]
		pulpit.append(Vector3(-p.x, p.y, p.z))
	for i in pulpit.size() - 1:
		if absf(pulpit[i].z - pulpit[i + 1].z) < 0.01 and absf(pulpit[i].x) < 0.15:
			continue
		var bar := Build.cylinder_mesh(0.025, 1.0, rail_col, 6)
		Build.stretch_between(bar, pulpit[i], pulpit[i + 1])
		n.add_child(bar)
	for k in [0, 3, 6]:
		for sx in [-1.0, 1.0]:
			var p := pulpit[k]
			var stan := Build.cylinder_mesh(0.022, 1.0, rail_col, 6)
			Build.stretch_between(stan, Vector3(sx * p.x, p.y - 0.75, p.z), Vector3(sx * p.x, p.y, p.z))
			n.add_child(stan)
	var roller := Build.box_mesh(Vector3(0.22, 0.12, 0.6), STEEL)
	roller.position = Vector3(0, 0.96, 4.35)
	n.add_child(roller)
	var anchor := Props.anchor()
	if anchor != null:
		anchor.scale = Vector3.ONE * 0.35
		anchor.position = Vector3(0, 0.75, 4.55)
		n.add_child(anchor)
	var bow_bollard := Build.cylinder_mesh(0.1, 0.3, BLACK, 8)
	bow_bollard.position = Vector3(0, 0.15, 3.6)
	n.add_child(bow_bollard)
	# stern: a bollard each quarter
	for sx in [-1, 1]:
		var b := Build.cylinder_mesh(0.1, 0.3, BLACK, 8)
		b.position = Vector3(sx * 1.1, 0.15, -3.9)
		n.add_child(b)
	# fish boxes, a net heap with its floats, a coil of rope and a bait barrel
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
	var coil := Build.torus_mesh(0.12, 0.3, Color(0.82, 0.75, 0.55), 12)
	coil.scale = Vector3(1, 0.5, 1)
	coil.position = Vector3(1.0, 0.05, -3.2)
	n.add_child(coil)
	var barrel := Build.cylinder_mesh(0.25, 0.6, Color(0.2, 0.45, 0.65), 12)
	barrel.position = Vector3(-1.0, 0.3, -0.5)
	n.add_child(barrel)
	_working_gear(n, length, beam)
	return n


## What makes her read as a working trawler rather than a launch: a wooden
## cap rail along the bulwarks with freeing ports, gallows on each quarter
## with the trawl doors hung off them, a net drum on the wheelhouse roof, a
## foremast with its light and a pennant, her name and port number on the
## bow, a pennant at the masthead, and rust weeping down from every fitting.
static func _working_gear(n: Node3D, length: float, beam: float) -> void:
	var rust := Color(0.45, 0.24, 0.12)
	var orange := Color(0.92, 0.45, 0.12)
	for sx in [-1.0, 1.0]:
		# the cap rail, wood, in short runs that follow the sheer
		for k in 11:
			var z0 := -4.05 + k * 0.66
			var z1 := minf(z0 + 0.66, 4.1)
			var a := Vector3(sx * (_beam_at(length, beam, z0) - 0.04), 0.7 + 0.18 * pow(maxf(z0 / 4.5, 0.0), 2.0), z0)
			var b := Vector3(sx * (_beam_at(length, beam, z1) - 0.04), 0.7 + 0.18 * pow(maxf(z1 / 4.5, 0.0), 2.0), z1)
			var cap := Build.box_mesh(Vector3(0.14, 1.0, 0.06), WOOD_DARK)
			Build.stretch_between(cap, a, b)
			n.add_child(cap)
		# freeing ports low in the bulwark, dark slots with a rust run under each
		for z in [-3.4, -2.6, -1.8, -1.0]:
			var x: float = sx * (_beam_at(length, beam, z) + 0.005)
			var port := Build.box_mesh(Vector3(0.03, 0.12, 0.34), BLACK)
			port.position = Vector3(x, 0.08, z)
			n.add_child(port)
			var weep := Build.box_mesh(Vector3(0.02, 0.38, 0.06), rust)
			weep.position = Vector3(x + sx * 0.005, -0.15, z + 0.05)
			n.add_child(weep)
		# gallows: an inverted U of pipe on the quarter, the door hung off it
		var gz := -3.15
		var gx: float = _beam_at(length, beam, gz) - 0.05
		var leg_a := Vector3(sx * gx, 0.7, gz - 0.35)
		var leg_b := Vector3(sx * gx, 0.7, gz + 0.35)
		var top_a := Vector3(sx * (gx + 0.15), 2.0, gz - 0.25)
		var top_b := Vector3(sx * (gx + 0.15), 2.0, gz + 0.25)
		for pair in [[leg_a, top_a], [leg_b, top_b], [top_a, top_b]]:
			var pipe := Build.cylinder_mesh(0.05, 1.0, orange, 8)
			Build.stretch_between(pipe, pair[0], pair[1])
			n.add_child(pipe)
		var block := Build.cylinder_mesh(0.1, 0.08, STEEL, 10)
		block.rotation.z = PI / 2
		block.position = Vector3(sx * (gx + 0.22), 1.88, gz)
		n.add_child(block)
		# the trawl door, a rusty steel board with a shoe along its bottom
		var door := Node3D.new()
		door.position = Vector3(sx * (gx + 0.32), 1.05, gz)
		door.rotation = Vector3(0.0, 0.0, sx * 0.08)
		n.add_child(door)
		var board := Build.box_mesh(Vector3(0.07, 0.62, 1.05), Color(0.36, 0.3, 0.27))
		Build.with_pattern(board, Build.Pattern.RUST)
		door.add_child(board)
		var shoe := Build.box_mesh(Vector3(0.1, 0.07, 1.1), BLACK)
		shoe.position.y = -0.33
		door.add_child(shoe)
		for zz in [-0.3, 0.3]:
			var brace := Build.box_mesh(Vector3(0.09, 0.6, 0.05), STEEL)
			brace.position = Vector3(sx * 0.04, 0.0, zz)
			door.add_child(brace)
		var warp := Build.cylinder_mesh(0.012, 1.0, BLACK, 4)
		Build.stretch_between(warp, Vector3(sx * (gx + 0.26), 1.85, gz), door.position + Vector3(0, 0.3, 0))
		n.add_child(warp)
		# her name and port number on the bow
		var bz := 3.0
		var name_l := Label3D.new()
		name_l.text = "SM 42"
		name_l.font = UIKit.heading_font()
		name_l.font_size = 72
		name_l.pixel_size = 0.0042
		name_l.outline_size = 0
		name_l.modulate = WHITE
		name_l.position = Vector3(sx * (_beam_at(length, beam, bz) + 0.03), 0.38, bz)
		name_l.rotation.y = PI / 2 * sx
		n.add_child(name_l)
		var boat_name := Label3D.new()
		boat_name.text = "MOLLY ANNE"
		boat_name.font = UIKit.heading_font()
		boat_name.font_size = 48
		boat_name.pixel_size = 0.0035
		boat_name.outline_size = 0
		boat_name.modulate = WHITE
		boat_name.position = Vector3(sx * (_beam_at(length, beam, -2.2) + 0.02), 0.32, -2.2)
		boat_name.rotation.y = PI / 2 * sx
		n.add_child(boat_name)
	# a pennant flying from the masthead
	var pennant := Build.extrude(PackedVector2Array([Vector2(0, 0), Vector2(0.55, -0.1), Vector2(0, -0.22)]), 0.01, Color(0.9, 0.15, 0.12))
	pennant.rotation.y = -PI / 2
	pennant.position = Vector3(0.05, 3.7, 1.25)
	n.add_child(pennant)
	# a dahn buoy and its flag lashed upright to the wheelhouse side
	var pole := Build.cylinder_mesh(0.02, 2.4, Color(0.85, 0.8, 0.6), 6)
	pole.position = Vector3(-1.25, 1.3, 0.75)
	n.add_child(pole)
	var dahn := Build.sphere_mesh(0.18, orange, 10)
	dahn.position = Vector3(-1.25, 0.75, 0.75)
	n.add_child(dahn)
	var flag := Build.box_mesh(Vector3(0.01, 0.25, 0.35), BLACK)
	flag.position = Vector3(-1.25, 2.35, 0.58)
	n.add_child(flag)


## What the two console screens show: a chart plotter (sea, a coast, the
## track and the boat) and an echo sounder (depth bands, the bottom line
## and a few fish marks). Drawn once into small pictures.
static func _screen_face(which: int) -> StandardMaterial3D:
	var w := 96
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	if which == 0:
		img.fill(Color(0.08, 0.22, 0.42))
		for x in w:
			var coast := int(h * 0.25 + sin(x * 0.11) * 6.0 + sin(x * 0.31) * 2.0)
			for y in coast:
				img.set_pixel(x, y, Color(0.75, 0.62, 0.3))
			if coast < h:
				img.set_pixel(x, coast, Color(0.95, 0.9, 0.6))
		for k in 40:
			var p := Vector2(20 + k * 1.2, 52 - k * 0.45)
			img.set_pixel(int(p.x), int(p.y), Color(1.0, 0.85, 0.2))
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				if absi(dx) + absi(dy) <= 2:
					img.set_pixel(68 + dx, 34 + dy, Color(1.0, 0.25, 0.2))
		for gx in range(0, w, 16):
			for y in range(0, h, 2):
				img.set_pixel(gx, y, img.get_pixel(gx, y).lightened(0.15))
	else:
		for y in h:
			var t := float(y) / h
			img.fill_rect(Rect2i(0, y, w, 1), Color(0.05, 0.1 + t * 0.15, 0.35 + t * 0.2))
		for x in w:
			var bottom := int(h * 0.7 + sin(x * 0.09) * 5.0 + sin(x * 0.37) * 1.5)
			for y in range(bottom, h):
				var t2 := float(y - bottom) / maxf(h - bottom, 1)
				img.set_pixel(x, y, Color(0.9, 0.25 + t2 * 0.4, 0.1))
			if bottom < h:
				img.set_pixel(x, bottom, Color(1.0, 0.9, 0.3))
		for f in [[20, 30], [26, 28], [55, 22], [60, 25], [74, 34]]:
			for dx in range(-2, 3):
				img.set_pixel(f[0] + dx, f[1], Color(0.3, 1.0, 0.4))
				img.set_pixel(f[0] + dx, f[1] + 1, Color(0.2, 0.8, 0.3))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	return m


## The fishing boat's wheelhouse, its back open to the working deck: white
## lower walls with a blue band, framed windows all round (the windscreen
## raked forward), a console across the front with a small wheel tilted back
## at hand height, so whoever's driving looks over it and out of the
## windscreen. Up top, a mast with a radar and steaming light, side lights,
## a searchlight, a horn and an exhaust stack. "HelmWheel" turns about its
## local z for the rudder.
static func _trawler_house(at: Vector3) -> Node3D:
	var house := Node3D.new()
	house.name = "Wheelhouse"
	house.position = at
	var hw := 2.2
	var hd := 1.9
	var hh := 2.05
	var low := 1.0  # top of the lower walls, the bottom of the windows
	var band := HULL_BLUE.darkened(0.1)
	var frame := Color(0.78, 0.8, 0.8)
	# lower walls: both sides, the front, and the back either side of the door
	for sx in [-1, 1]:
		var side := Build.box_mesh(Vector3(0.08, low, hd), WHITE)
		side.position = Vector3(sx * hw * 0.5, low * 0.5, 0)
		house.add_child(side)
		var back := Build.box_mesh(Vector3(0.65, hh, 0.08), WHITE)
		back.position = Vector3(sx * (hw * 0.5 - 0.325), hh * 0.5, -hd * 0.5)
		house.add_child(back)
	var front := Build.box_mesh(Vector3(hw, low, 0.08), WHITE)
	front.position = Vector3(0, low * 0.5, hd * 0.5)
	house.add_child(front)
	var header := Build.box_mesh(Vector3(hw - 1.3, 0.25, 0.08), WHITE)
	header.position = Vector3(0, hh - 0.125, -hd * 0.5)
	house.add_child(header)
	# the blue band round the top of the lower walls
	for sx in [-1, 1]:
		var b := Build.box_mesh(Vector3(0.1, 0.12, hd + 0.02), band)
		b.position = Vector3(sx * hw * 0.5, low - 0.06, 0)
		house.add_child(b)
	var fb := Build.box_mesh(Vector3(hw + 0.02, 0.12, 0.1), band)
	fb.position = Vector3(0, low - 0.06, hd * 0.5)
	house.add_child(fb)
	# side windows, two panes a side with frames between
	var win_h := hh - low - 0.12
	for sx in [-1, 1]:
		var pane := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.03, win_h, hd - 0.12)
		pane.mesh = pb
		pane.material_override = Build.glass()
		pane.position = Vector3(sx * hw * 0.5, low + win_h * 0.5, 0)
		house.add_child(pane)
		for z in [-hd * 0.5 + 0.04, 0.0, hd * 0.5 - 0.04]:
			var post := Build.box_mesh(Vector3(0.06, win_h, 0.05), frame)
			post.position = Vector3(sx * hw * 0.5, low + win_h * 0.5, z)
			house.add_child(post)
	# the windscreen: three panes raked forward, framed
	var screen := Node3D.new()
	screen.position = Vector3(0, low, hd * 0.5)
	screen.rotation.x = 0.16
	house.add_child(screen)
	var glass := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(hw - 0.08, win_h, 0.03)
	glass.mesh = gb
	glass.material_override = Build.glass()
	glass.position = Vector3(0, win_h * 0.5, 0)
	screen.add_child(glass)
	for x in [-hw * 0.5 + 0.04, -hw / 6.0, hw / 6.0, hw * 0.5 - 0.04]:
		var mullion := Build.box_mesh(Vector3(0.045, win_h, 0.05), frame)
		mullion.position = Vector3(x, win_h * 0.5, 0)
		screen.add_child(mullion)
	var sill := Build.box_mesh(Vector3(hw, 0.07, 0.1), frame)
	sill.position = Vector3(0, 0.03, 0)
	screen.add_child(sill)
	var wiper := Build.box_mesh(Vector3(0.025, 0.5, 0.02), BLACK)
	wiper.position = Vector3(0.35, 0.3, 0.05)
	wiper.rotation.z = 0.5
	screen.add_child(wiper)
	# the roof, overhanging, with a lip and a rail round it
	var roof := Build.box_mesh(Vector3(hw + 0.3, 0.1, hd + 0.5), band)
	roof.position = Vector3(0, hh + 0.05, 0.1)
	house.add_child(roof)
	# a white lined ceiling inside, with a dome light and the radio overhead
	var ceiling := Build.box_mesh(Vector3(hw - 0.1, 0.02, hd - 0.06), WHITE)
	ceiling.position = Vector3(0, hh - 0.01, 0)
	house.add_child(ceiling)
	var dome := Build.dome_mesh(0.09, 0.04, Color(1.0, 0.97, 0.88), 10)
	dome.material_override = Build.emissive(Color(1.0, 0.95, 0.85), 0.5)
	dome.rotation.x = PI
	dome.position = Vector3(0, hh - 0.02, -0.3)
	house.add_child(dome)
	var radio := Build.box_mesh(Vector3(0.24, 0.08, 0.16), BLACK)
	radio.position = Vector3(-0.85, hh - 0.06, hd * 0.5 - 0.45)
	house.add_child(radio)
	var dial := Build.box_mesh(Vector3(0.12, 0.04, 0.01), Color(0.95, 0.55, 0.1))
	dial.material_override = Build.emissive(Color(0.95, 0.55, 0.1), 0.8)
	dial.position = Vector3(-0.85, hh - 0.06, hd * 0.5 - 0.365)
	house.add_child(dial)
	var mic := Build.box_mesh(Vector3(0.05, 0.09, 0.03), BLACK)
	mic.position = Vector3(-0.98, hh - 0.18, hd * 0.5 - 0.4)
	house.add_child(mic)
	# the net drum on the roof aft, wound with green net and a few floats
	var drum_z := -hd * 0.5 + 0.25
	for sx in [-1, 1]:
		var cheek := Build.cylinder_mesh(0.38, 0.04, Color(0.92, 0.45, 0.12), 16)
		cheek.rotation.z = PI / 2
		cheek.position = Vector3(sx * 0.62, hh + 0.5, drum_z)
		house.add_child(cheek)
		var stand := Build.box_mesh(Vector3(0.06, 0.45, 0.5), Color(0.92, 0.45, 0.12))
		stand.position = Vector3(sx * 0.62, hh + 0.25, drum_z)
		house.add_child(stand)
	var wound := Build.cylinder_mesh(0.3, 1.2, Color(0.22, 0.38, 0.28), 16)
	wound.rotation.z = PI / 2
	wound.position = Vector3(0, hh + 0.5, drum_z)
	house.add_child(wound)
	for k in 5:
		var fl := Build.sphere_mesh(0.06, Color(0.95, 0.55, 0.1), 6)
		var ang := k * 1.3
		fl.position = Vector3(-0.45 + k * 0.22, hh + 0.5 + sin(ang) * 0.3, drum_z + cos(ang) * 0.3)
		house.add_child(fl)
	var lip := Build.box_mesh(Vector3(hw + 0.34, 0.05, 0.08), WHITE)
	lip.position = Vector3(0, hh + 0.02, hd * 0.5 + 0.35)
	house.add_child(lip)
	var rail_col := Color(0.82, 0.84, 0.86)
	for sx in [-1, 1]:
		var r := Build.cylinder_mesh(0.02, hd + 0.3, rail_col, 6)
		r.rotation.x = PI / 2
		r.position = Vector3(sx * (hw * 0.5 + 0.05), hh + 0.4, 0.1)
		house.add_child(r)
		for z in [-hd * 0.5 + 0.0, 0.1, hd * 0.5 + 0.2]:
			var stan := Build.cylinder_mesh(0.018, 0.32, rail_col, 6)
			stan.position = Vector3(sx * (hw * 0.5 + 0.05), hh + 0.26, z)
			house.add_child(stan)
	# mast with a crossbar, a radar scanner and the steaming light
	var mast := Build.cylinder_mesh(0.05, 1.7, WHITE, 8)
	mast.position = Vector3(0, hh + 0.95, -0.35)
	house.add_child(mast)
	var cross := Build.box_mesh(Vector3(0.9, 0.05, 0.05), WHITE)
	cross.position = Vector3(0, hh + 1.35, -0.35)
	house.add_child(cross)
	var radar_base := Build.cylinder_mesh(0.1, 0.12, WHITE, 10)
	radar_base.position = Vector3(0, hh + 0.75, -0.35)
	house.add_child(radar_base)
	var radar := Build.box_mesh(Vector3(0.9, 0.08, 0.12), WHITE)
	radar.position = Vector3(0, hh + 0.85, -0.35)
	radar.rotation.y = 0.6
	house.add_child(radar)
	var lamp := Build.sphere_mesh(0.07, Color(1.0, 0.95, 0.8), 8)
	lamp.material_override = Build.emissive(Color(1.0, 0.92, 0.7), 1.5)
	lamp.position = Vector3(0, hh + 1.84, -0.35)
	house.add_child(lamp)
	var whip := Build.cylinder_mesh(0.01, 1.2, BLACK, 4)
	whip.position = Vector3(0.4, hh + 1.95, -0.35)
	house.add_child(whip)
	# side lights: red to port (+x, facing the bow), green to starboard
	for sx in [-1, 1]:
		var box := Build.box_mesh(Vector3(0.12, 0.14, 0.24), BLACK)
		box.position = Vector3(sx * (hw * 0.5 + 0.08), hh - 0.25, hd * 0.5 - 0.2)
		house.add_child(box)
		var col := Color(0.95, 0.15, 0.1) if sx > 0 else Color(0.15, 0.95, 0.3)
		var lens := Build.box_mesh(Vector3(0.03, 0.09, 0.14), col)
		lens.material_override = Build.emissive(col, 1.8)
		lens.position = Vector3(sx * (hw * 0.5 + 0.15), hh - 0.25, hd * 0.5 - 0.17)
		house.add_child(lens)
	# a searchlight and the horn on the roof
	var light := Build.cylinder_mesh(0.1, 0.18, STEEL, 10)
	light.rotation.x = PI / 2
	light.position = Vector3(-0.55, hh + 0.22, hd * 0.5 + 0.05)
	house.add_child(light)
	var face := Build.cylinder_mesh(0.085, 0.02, Color(1, 0.97, 0.85), 10)
	face.material_override = Build.emissive(Color(1, 0.95, 0.8), 0.6)
	face.rotation.x = PI / 2
	face.position = Vector3(-0.55, hh + 0.22, hd * 0.5 + 0.15)
	house.add_child(face)
	var horn := Build.cylinder_mesh(0.05, 0.3, BRASS, 8, 0.1)
	horn.rotation.x = PI / 2
	horn.position = Vector3(0.6, hh + 0.2, 0.6)
	house.add_child(horn)
	# the exhaust stack up the back corner, black-topped
	var stack := Build.cylinder_mesh(0.09, hh + 0.7, Color(0.75, 0.2, 0.15), 10)
	stack.position = Vector3(hw * 0.5 - 0.2, (hh + 0.7) * 0.5, -hd * 0.5 - 0.15)
	house.add_child(stack)
	var soot := Build.cylinder_mesh(0.095, 0.2, BLACK, 10)
	soot.position = Vector3(hw * 0.5 - 0.2, hh + 0.62, -hd * 0.5 - 0.15)
	house.add_child(soot)
	var buoy := Props.lifebuoy()
	buoy.scale = Vector3.ONE * 0.7
	buoy.rotation.y = PI / 2
	buoy.position = Vector3(hw * 0.5 + 0.06, 1.3, -hd * 0.5 + 0.35)
	house.add_child(buoy)
	# the console across the front: a dark cabinet with a sloping top, two
	# glowing screens, a compass and the throttle lever
	var console := Build.box_mesh(Vector3(1.6, 0.85, 0.42), Color(0.24, 0.25, 0.27))
	console.position = Vector3(0, 0.425, hd * 0.5 - 0.3)
	house.add_child(console)
	var top := Build.box_mesh(Vector3(1.6, 0.05, 0.5), Color(0.18, 0.19, 0.2))
	top.position = Vector3(0, 0.88, hd * 0.5 - 0.32)
	top.rotation.x = -0.35
	house.add_child(top)
	for k in 2:
		var scr := Build.box_mesh(Vector3(0.34, 0.24, 0.03), BLACK)
		scr.position = Vector3(-0.55 + k * 1.1, 1.02, hd * 0.5 - 0.2)
		scr.rotation.x = -0.35
		house.add_child(scr)
		var glow := Build.box_mesh(Vector3(0.3, 0.2, 0.01), Color(0.1, 0.5, 0.4))
		glow.material_override = _screen_face(k)
		glow.position = Vector3(-0.55 + k * 1.1, 1.02, hd * 0.5 - 0.218)
		glow.rotation.x = -0.35
		house.add_child(glow)
	var compass := Build.dome_mesh(0.09, 0.08, Color(0.2, 0.2, 0.2), 10)
	compass.position = Vector3(0.0, 0.95, hd * 0.5 - 0.2)
	house.add_child(compass)
	var lever := Build.box_mesh(Vector3(0.03, 0.2, 0.03), STEEL)
	lever.position = Vector3(0.42, 0.98, hd * 0.5 - 0.42)
	lever.rotation.x = -0.4
	house.add_child(lever)
	var knob := Build.sphere_mesh(0.04, Color(0.85, 0.15, 0.1), 8)
	knob.position = Vector3(0.42, 1.08, hd * 0.5 - 0.46)
	house.add_child(knob)
	# the wheel, small, on a shaft out of the console, tilted back to the driver
	var shaft := Build.cylinder_mesh(0.03, 0.2, STEEL, 8)
	shaft.rotation.x = PI / 2 - 0.55
	shaft.position = Vector3(0, 0.95, hd * 0.5 - 0.5)
	house.add_child(shaft)
	var wheel := Node3D.new()
	wheel.name = "HelmWheel"
	wheel.position = Vector3(0, 0.98, hd * 0.5 - 0.6)
	wheel.rotation.x = -0.55
	house.add_child(wheel)
	var rim := Build.torus_mesh(0.2, 0.24, WOOD, 20)
	rim.rotation.x = PI / 2
	wheel.add_child(rim)
	var hub := Build.cylinder_mesh(0.05, 0.08, BRASS, 10)
	hub.rotation.x = PI / 2
	wheel.add_child(hub)
	for k in 6:
		var a := TAU * k / 6.0
		var spoke := Build.box_mesh(Vector3(0.025, 0.3, 0.025), WOOD_DARK)
		spoke.position = Vector3(cos(a), sin(a), 0) * 0.15
		spoke.rotation.z = a - PI / 2
		wheel.add_child(spoke)
		var handle := Build.cylinder_mesh(0.018, 0.08, WOOD_DARK, 6)
		handle.position = Vector3(cos(a), sin(a), 0) * 0.29
		handle.rotation.z = a - PI / 2
		wheel.add_child(handle)
	# a bench seat each side of the back, and the bell bracket's spot
	for sx in [-1, 1]:
		var bench := Build.box_mesh(Vector3(0.45, 0.08, 0.9), WOOD_LIGHT)
		bench.position = Vector3(sx * (hw * 0.5 - 0.3), 0.5, -0.25)
		house.add_child(bench)
	return house


## The fishing boat's stern davit: a fixed yellow post and boom reaching out
## astern (towards +z here; she mounts it turned round), a winch drum with
## its cable on the post, the cable running up the boom to a sheave at the
## end. Nothing slews or folds: the winch hauls up and pays out, so the
## driver has to put the boat over what's to be lifted. "Tip" is where the
## hook hangs.
static func cherry_picker() -> Node3D:
	var n := Node3D.new()
	n.name = "CherryPicker"
	var custom := Props.custom_model("stern_davit")
	if custom != null:
		n.add_child(custom)
		return n
	var post_h := 2.1
	var flange := Build.box_mesh(Vector3(0.6, 0.06, 0.6), STEEL)
	flange.position = Vector3(0, 0.03, 0)
	n.add_child(flange)
	var post := Build.box_mesh(Vector3(0.24, post_h, 0.24), YELLOW)
	post.position = Vector3(0, post_h * 0.5, 0)
	n.add_child(post)
	var cap := Build.box_mesh(Vector3(0.3, 0.12, 0.3), YELLOW.darkened(0.15))
	cap.position = Vector3(0, post_h, 0)
	n.add_child(cap)
	# the boom, angled up and out over the stern, with a brace under it
	var root_pt := Vector3(0, post_h, 0.05)
	var end_pt := Vector3(0, post_h + 0.45, 1.75)
	var boom := Build.box_mesh(Vector3(0.22, 1.0, 0.2), YELLOW)
	Build.stretch_between(boom, root_pt, end_pt)
	boom.name = "Boom"
	n.add_child(boom)
	var brace := Build.box_mesh(Vector3(0.12, 1.0, 0.12), YELLOW.darkened(0.1))
	Build.stretch_between(brace, Vector3(0, post_h - 0.85, 0.1), root_pt.lerp(end_pt, 0.62) + Vector3(0, -0.1, 0))
	n.add_child(brace)
	# the sheave block at the end, and the hook point under it
	var block := Build.box_mesh(Vector3(0.16, 0.26, 0.22), STEEL)
	block.position = end_pt + Vector3(0, -0.12, 0.02)
	n.add_child(block)
	var sheave := Build.cylinder_mesh(0.1, 0.06, BLACK, 10)
	sheave.rotation.z = PI / 2
	sheave.position = end_pt + Vector3(0, -0.08, 0.02)
	n.add_child(sheave)
	# the winch: a drum on the post's inboard side with the cable wound on,
	# its motor beside it, and the cable running from the drum to the sheave
	var winch_at := Vector3(0, 0.75, -0.32)
	var frame_col := STEEL.darkened(0.2)
	for sx in [-1, 1]:
		var cheek := Build.box_mesh(Vector3(0.05, 0.42, 0.42), frame_col)
		cheek.position = winch_at + Vector3(sx * 0.24, 0, 0)
		n.add_child(cheek)
	var drum := Build.cylinder_mesh(0.14, 0.42, Color(0.3, 0.3, 0.32), 14)
	drum.rotation.z = PI / 2
	drum.position = winch_at
	n.add_child(drum)
	var wound := Build.cylinder_mesh(0.165, 0.36, Color(0.55, 0.53, 0.48), 14)
	wound.rotation.z = PI / 2
	wound.position = winch_at
	n.add_child(wound)
	var motor := Build.cylinder_mesh(0.11, 0.24, Color(0.2, 0.35, 0.6), 12)
	motor.rotation.z = PI / 2
	motor.position = winch_at + Vector3(0.39, 0, 0)
	n.add_child(motor)
	var cable := Build.cylinder_mesh(0.012, 1.0, Color(0.3, 0.3, 0.3), 4)
	Build.stretch_between(cable, winch_at + Vector3(0, 0.16, 0), root_pt + Vector3(0, 0.15, -0.05))
	n.add_child(cable)
	var run := Build.cylinder_mesh(0.012, 1.0, Color(0.3, 0.3, 0.3), 4)
	Build.stretch_between(run, root_pt + Vector3(0, 0.15, -0.05), end_pt + Vector3(0, 0.02, 0))
	n.add_child(run)
	# warning stripes on the post
	for k in 3:
		var stripe := Build.box_mesh(Vector3(0.25, 0.06, 0.25), BLACK)
		stripe.position = Vector3(0, 1.3 + k * 0.16, 0)
		stripe.rotation.y = 0.0
		n.add_child(stripe)
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position = end_pt + Vector3(0, -0.2, 0.02)
	n.add_child(tip)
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
	var custom := Props.custom_model("market_cart")
	if custom != null:
		n.add_child(custom)
		return n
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
	var custom := Props.custom_model("odd_jobs_board")
	if custom != null:
		# the model has the board, roof, title and cards; the lamp still glows
		n.add_child(custom)
		var glow := Build.sphere_mesh(0.045, Color(1.0, 0.92, 0.7), 8)
		glow.material_override = Build.emissive(Color(1.0, 0.9, 0.6), 1.2)
		glow.position = Vector3(0, 2.33, 0.25)
		n.add_child(glow)
		return n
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
