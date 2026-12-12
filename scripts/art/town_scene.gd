class_name TownScene
## The harbour town on the quay, the way the crew has rebuilt it so far.
## Rebuilt from scratch whenever a project finishes (see Town). Everything is
## placed in the dock's own space: quay edge at x 11.2, shop at x 17-29.

const DECK_Y := 2.0
## the project board, facing the barge
const BOARD_POS := Vector3(14.6, DECK_Y, 11.5)
## where each project's plaque sits on the board, in Town.PROJECTS order
const PLAQUE_COLS := 4
## the bell tower at the end of the quay, and its rope
const TOWER_POS := Vector3(16.5, DECK_Y, -24.5)
const ROPE_POS := Vector3(14.0, DECK_Y, -24.5)
const BELL_Y := 12.6
## the storm season sign beside the board, and the captain's log chalkboard
const STORM_SIGN_POS := Vector3(14.6, DECK_Y, 15.2)
const HAT_TOP := Vector3(-0.15, 4.1, 0.0)
const LOG_POS := Vector3(14.6, DECK_Y, 6.4)

const WARM := Color(1.0, 0.8, 0.5)
const PLASTER := [Color(0.88, 0.84, 0.74), Color(0.78, 0.82, 0.8), Color(0.86, 0.76, 0.66), Color(0.74, 0.8, 0.86)]
const SLATE := Color(0.27, 0.29, 0.32)


## A landmark as it's shown in town: the modelled one if it's there.
static func _landmark(kind: String, size: Vector3) -> Node3D:
	var m := Props.custom_model("landmark_" + kind)
	return m if m != null else LandmarkModels.make(kind, size)


static func plaque_pos(i: int) -> Vector3:
	var col := i % PLAQUE_COLS
	var row := i / PLAQUE_COLS
	return BOARD_POS + Vector3(-0.12, 2.05 - row * 1.0, -1.8 + col * 1.2)


## done: the ids of finished projects. funds/landed for the board's progress bars.
static func build(done: Array, funds: Dictionary, landed: Array, extras: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = "TownQuay"
	_board(root, done, funds, landed)
	_storm_sign(root, bool(extras.get("rung", false)), bool(extras.get("storm", false)))
	_chalkboard(root)
	_chandlery(root, done.has("chandlery"))
	_building(root, Vector3(36, DECK_Y, 15), 8.0, 6.0, 6.5, PLASTER[0], "THE BARNACLE", done.has("pub"), "pub")
	if done.has("pub"):
		for i in 3:
			_table(root, Vector3(31.3, DECK_Y, 12.0 + i * 2.6))
	_building(root, Vector3(36, DECK_Y, -15), 8.0, 7.0, 7.5, PLASTER[1], "SALTMERE MUSEUM", done.has("museum"), "museum")
	_office(root, done.has("office"))
	_square(root, done.has("square"))
	_building(root, Vector3(46, DECK_Y, 15), 7.0, 6.5, 7.0, PLASTER[2], "BANK OF SALTMERE", done.has("bank"), "bank")
	if done.has("bank"):
		# the old vault door, swung open in the bank's round doorway
		var vault := _landmark("vault", Vector3(2.5, 0.75, 2.5))
		var hinge := Vector3(42.45, DECK_Y + 1.45, 13.85)
		var swing := Basis(Vector3.UP, deg_to_rad(-100.0))
		var upright := Basis(Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0))
		vault.transform = Transform3D(swing * upright.scaled(Vector3.ONE * 0.84), hinge + swing * Vector3(-0.1, 0, 1.0))
		root.add_child(vault)
	_bandstand(root, done.has("bandstand"))
	_tower(root, done.has("tower"))
	return root


static func _label(text: String, size: int, color: Color, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = color
	l.width = 900
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## The Town Projects board: a big painted noticeboard with a plaque per project.
static func _board(root: Node3D, done: Array, funds: Dictionary, landed: Array) -> void:
	var b := Node3D.new()
	b.name = "ProjectsBoard"
	root.add_child(b)
	var board_model := Props.custom_model("town_projects_board")
	if board_model != null:
		board_model.position = BOARD_POS
		b.add_child(board_model)
	else:
		var wood := Build.mat(Props.WOOD_DARK, 0.85, 0.0, Build.Pattern.WOOD)
		for z in [-2.6, 2.6]:
			var leg := Build.box_mesh(Vector3(0.2, 3.3, 0.2), Props.WOOD_DARK)
			leg.material_override = wood
			leg.position = BOARD_POS + Vector3(0, 1.65, z)
			b.add_child(leg)
		var panel := Build.box_mesh(Vector3(0.12, 2.3, 5.2), Color(0.2, 0.3, 0.26))
		panel.position = BOARD_POS + Vector3(0, 1.6, 0)
		b.add_child(panel)
		var top := Build.box_mesh(Vector3(0.4, 0.12, 5.6), Props.WOOD_DARK)
		top.material_override = wood
		top.position = BOARD_POS + Vector3(0, 3.3, 0)
		b.add_child(top)
		var title := _label("TOWN PROJECTS", 96, Color(0.98, 0.86, 0.45), 0.006)
		title.position = BOARD_POS + Vector3(-0.08, 2.95, 0)
		title.rotation.y = -PI / 2
		b.add_child(title)
	for i in Town.count():
		var p: Dictionary = Town.PROJECTS[i]
		var id: String = p["id"]
		var at := plaque_pos(i)
		var finished := done.has(id)
		var card := Build.box_mesh(Vector3(0.03, 0.85, 1.1), Color(0.93, 0.88, 0.74) if not finished else Color(0.86, 0.93, 0.76))
		card.position = at
		b.add_child(card)
		var name_l := _label(str(p["name"]).to_upper(), 40, Color(0.2, 0.12, 0.05), 0.0028)
		name_l.width = 360
		name_l.position = at + Vector3(-0.025, 0.24, 0)
		name_l.rotation.y = -PI / 2
		b.add_child(name_l)
		var put := int(funds.get(id, 0))
		var cost := int(p["cost"])
		var line := "DONE!" if finished else "%s / %s" % [UIKit.cash(put), UIKit.cash(cost)]
		var needs := str(p["needs"])
		if not finished and not needs.is_empty() and not landed.has(needs):
			line += "\nneeds " + Town.landmark_name(needs)
		var waiting := line.contains("\n")
		var cost_l := _label(line, 40 if finished else (28 if waiting else 34), Color(0.12, 0.3, 0.08) if finished else Color(0.35, 0.2, 0.1), 0.0028)
		cost_l.width = 380
		cost_l.position = at + Vector3(-0.025, -0.12, 0)
		if waiting:
			# up to three lines with the landmark it waits for: hang them from
			# just under the name so the last one clears the progress bar
			cost_l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			cost_l.position = at + Vector3(-0.025, 0.07, 0)
		cost_l.rotation.y = -PI / 2
		b.add_child(cost_l)
		# progress bar along the bottom of the card
		var frac := clampf(float(put) / float(cost), 0.0, 1.0)
		var bar_bg := Build.box_mesh(Vector3(0.02, 0.07, 0.9), Color(0.3, 0.25, 0.2))
		bar_bg.position = at + Vector3(-0.03, -0.34, 0)
		b.add_child(bar_bg)
		if frac > 0.0:
			var bar := Build.box_mesh(Vector3(0.025, 0.07, 0.9 * frac), Color(0.35, 0.75, 0.3))
			bar.position = at + Vector3(-0.035, -0.34, -0.45 + 0.45 * frac)
			b.add_child(bar)


## A little sign on a post by the board: storm season, for after the ending.
static func _storm_sign(root: Node3D, rung: bool, on: bool) -> void:
	var post := Build.box_mesh(Vector3(0.12, 2.0, 0.12), Props.WOOD_DARK)
	post.position = STORM_SIGN_POS + Vector3(0, 1.0, 0)
	root.add_child(post)
	var plate := Build.box_mesh(Vector3(0.06, 0.7, 1.1), Color(0.2, 0.22, 0.3) if rung else Color(0.35, 0.33, 0.3))
	plate.position = STORM_SIGN_POS + Vector3(-0.08, 1.75, 0)
	root.add_child(plate)
	var text := "STORM SEASON\n%s" % ("ON" if on else "OFF") if rung else "STORM SEASON\nafter the bell"
	var l := _label(text, 40, Color(0.95, 0.85, 0.4) if on else Color(0.85, 0.85, 0.85), 0.003)
	l.width = 360
	l.position = STORM_SIGN_POS + Vector3(-0.12, 1.75, 0)
	l.rotation.y = -PI / 2
	root.add_child(l)


## The captain's log: a framed slate on an A-frame easel, leaning back the
## way a real one does, with a chalk tray, chalk and a duster, and the crew's
## long goals written up in chalk.
static func _chalkboard(root: Node3D) -> void:
	var easel := Node3D.new()
	easel.name = "CaptainsLog"
	easel.position = LOG_POS
	root.add_child(easel)
	# the reader stands on the -x side; the board leans back away from them
	var lean := -0.16
	var wood := Build.mat(Props.WOOD, 0.8, 0.0, Build.Pattern.WOOD)
	var dark := Build.mat(Props.WOOD_DARK, 0.8, 0.0, Build.Pattern.WOOD)
	var face := Node3D.new()
	face.rotation.z = lean
	easel.add_child(face)
	# two front legs splayed a touch, carrying the board
	for side in [-1.0, 1.0]:
		var leg := Build.box_mesh(Vector3(0.07, 2.25, 0.08), Props.WOOD)
		leg.material_override = wood
		leg.position = Vector3(0.04, 1.1, side * 0.98)
		leg.rotation.x = side * -0.04
		face.add_child(leg)
		var foot := Build.box_mesh(Vector3(0.1, 0.04, 0.12), Props.WOOD_DARK)
		foot.position = Vector3(0.04, 0.02, side * 1.02)
		face.add_child(foot)
	# the back leg, hinged at the top
	var back := Build.box_mesh(Vector3(0.06, 2.25, 0.07), Props.WOOD)
	back.material_override = dark
	back.position = Vector3(0.42, 1.05, 0)
	back.rotation.z = -lean * 1.9
	easel.add_child(back)
	var hinge := Build.cylinder_mesh(0.04, 0.12, Color(0.3, 0.28, 0.25), 10)
	hinge.rotation.x = PI / 2
	hinge.position = Vector3(0.12, 2.18, 0)
	face.add_child(hinge)
	# the slate, with a little chalk dust worked into it
	var slate := Build.box_mesh(Vector3(0.04, 1.3, 1.9), Color(0.13, 0.16, 0.15))
	var slate_mat := StandardMaterial3D.new()
	slate_mat.albedo_color = Color(0.15, 0.18, 0.17)
	slate_mat.roughness = 0.97
	slate.material_override = slate_mat
	slate.position = Vector3(0, 1.45, 0)
	face.add_child(slate)
	for i in 5:
		var smudge := Build.box_mesh(Vector3(0.002, 0.18 + i * 0.03, 0.5 - i * 0.05), Color(0.3, 0.33, 0.32))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.85, 0.87, 0.85, 0.06)
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smudge.material_override = sm
		smudge.position = Vector3(-0.022, 1.0 + fmod(i * 0.37, 0.9), -0.7 + i * 0.33)
		smudge.rotation.x = 0.2 * (i - 2)
		face.add_child(smudge)
	# a chunky frame, mitred look from four rails and corner blocks
	for z in [-1.0, 1.0]:
		var stile := Build.box_mesh(Vector3(0.07, 1.48, 0.1), Props.WOOD)
		stile.material_override = wood
		stile.position = Vector3(-0.01, 1.45, z)
		face.add_child(stile)
	for y in [0.75, 2.15]:
		var rail := Build.box_mesh(Vector3(0.07, 0.1, 2.1), Props.WOOD)
		rail.material_override = wood
		rail.position = Vector3(-0.01, y, 0)
		face.add_child(rail)
	for y in [0.75, 2.15]:
		for z in [-1.0, 1.0]:
			var corner := Build.box_mesh(Vector3(0.09, 0.13, 0.13), Props.WOOD_DARK)
			corner.material_override = dark
			corner.position = Vector3(-0.02, y, z)
			face.add_child(corner)
	# the chalk tray, chalk and a duster
	var tray := Build.box_mesh(Vector3(0.16, 0.03, 1.9), Props.WOOD)
	tray.material_override = wood
	tray.position = Vector3(-0.09, 0.69, 0)
	face.add_child(tray)
	var lip := Build.box_mesh(Vector3(0.02, 0.05, 1.9), Props.WOOD)
	lip.position = Vector3(-0.16, 0.72, 0)
	face.add_child(lip)
	for k in 3:
		var chalk := Build.cylinder_mesh(0.011, 0.09 - k * 0.015, [Color(0.95, 0.95, 0.92), Color(0.95, 0.85, 0.4), Color(0.9, 0.55, 0.55)][k], 8)
		chalk.rotation = Vector3(PI / 2, 0.3 * k, 0)
		chalk.position = Vector3(-0.1, 0.72, 0.35 + k * 0.12)
		face.add_child(chalk)
	var duster := Build.box_mesh(Vector3(0.07, 0.05, 0.16), Color(0.5, 0.36, 0.22))
	duster.position = Vector3(-0.09, 0.735, -0.55)
	face.add_child(duster)
	var felt := Build.box_mesh(Vector3(0.072, 0.02, 0.162), Color(0.78, 0.78, 0.76))
	felt.position = Vector3(-0.09, 0.705, -0.55)
	face.add_child(felt)
	# the goals, in chalk
	var l := _label("CAPTAIN'S LOG", 46, Color(0.94, 0.94, 0.9), 0.0026)
	l.name = "LogText"
	l.font = load("res://fonts/Caveat.ttf")
	l.width = 680
	l.line_spacing = -6
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# left-aligned text starts at the label's own spot, so that goes at the
	# slate's left edge; hung off the slate so it leans back with it
	l.position = Vector3(-0.025, 0, -l.width * l.pixel_size * 0.5)
	l.rotation.y = -PI / 2
	slate.add_child(l)
	root.add_child(Build.static_collider(Vector3(0.6, 2.2, 2.1), LOG_POS + Vector3(0.2, 1.1, 0)))


## A quay building with a proper door, a hanging sign, and boards over the
## windows until the crew pays to open it up.
static func _building(root: Node3D, at: Vector3, w: float, d: float, h: float, wall: Color, sign_text: String, open: bool, key: String = "") -> void:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	var model := Props.custom_model("town_%s_%s" % [key, "open" if open else "closed"]) if not key.is_empty() else null
	if model != null:
		n.add_child(model)
		root.add_child(Build.static_collider(Vector3(d, h, w), at + Vector3(0, h * 0.5, 0)))
		if open:
			var lamp := OmniLight3D.new()
			lamp.light_color = WARM
			lamp.light_energy = 1.2
			lamp.omni_range = 8.0
			lamp.position = Vector3(-d * 0.5 - 1.5, 2.5, 0)
			n.add_child(lamp)
		# a closed one has its own CLOSED notice pinned to the door
		return
	var wall_mat := Build.mat(wall if open else wall.darkened(0.25), 0.9)
	var body := Build.box_mesh(Vector3(d, h, w), wall)
	body.material_override = wall_mat
	body.position.y = h * 0.5
	n.add_child(body)
	root.add_child(Build.static_collider(Vector3(d, h, w), at + Vector3(0, h * 0.5, 0)))
	var roof := Build.extrude(PackedVector2Array([Vector2(-d * 0.58, 0), Vector2(d * 0.58, 0), Vector2(0, d * 0.42)]), w * 1.06, SLATE)
	roof.rotation.y = PI / 2
	roof.position.y = h
	n.add_child(roof)
	var front := -d * 0.5 - 0.03
	var door := Build.box_mesh(Vector3(0.06, 2.2, 1.2), Color(0.25, 0.35, 0.3) if open else Color(0.3, 0.25, 0.2))
	door.position = Vector3(front, 1.1, 0)
	n.add_child(door)
	for side in [-1, 1]:
		for row in 2:
			var win := Build.box_mesh(Vector3(0.05, 1.1, 1.3), Color(0.95, 0.8, 0.5) if open else Color(0.18, 0.2, 0.22))
			if open:
				win.material_override = Build.emissive(Color(1.0, 0.78, 0.45), 1.2)
			win.position = Vector3(front, 1.6 + row * 2.6, side * w * 0.3)
			n.add_child(win)
			if not open:
				for k in 2:
					var plank := Build.box_mesh(Vector3(0.06, 0.16, 1.6), Props.WOOD)
					plank.position = win.position + Vector3(-0.03, -0.2 + k * 0.4, 0)
					plank.rotation.x = 0.35 if k == 0 else -0.3
					n.add_child(plank)
	var board := Build.box_mesh(Vector3(0.08, 0.7, w * 0.7), Color(0.18, 0.26, 0.22) if open else Color(0.3, 0.28, 0.25))
	board.position = Vector3(front - 0.02, h - 0.9, 0)
	n.add_child(board)
	var label := _label(sign_text, 72, Color(0.98, 0.85, 0.45) if open else Color(0.7, 0.66, 0.58), 0.006)
	label.position = Vector3(front - 0.07, h - 0.9, 0)
	label.rotation.y = -PI / 2
	n.add_child(label)
	if open:
		var glow := OmniLight3D.new()
		glow.light_color = WARM
		glow.light_energy = 1.2
		glow.omni_range = 8.0
		glow.position = Vector3(front - 1.5, 2.5, 0)
		n.add_child(glow)
	else:
		var notice := _label("CLOSED\nsee the Town Projects board", 40, Color(0.9, 0.9, 0.85), 0.004)
		notice.position = Vector3(front - 0.05, 1.3, 0)
		notice.rotation.y = -PI / 2
		n.add_child(notice)


static func _table(root: Node3D, at: Vector3) -> void:
	var top := Build.cylinder_mesh(0.55, 0.06, Props.WOOD, 14)
	top.position = at + Vector3(0, 0.75, 0)
	root.add_child(top)
	var leg := Build.cylinder_mesh(0.06, 0.75, Color(0.15, 0.15, 0.15), 8)
	leg.position = at + Vector3(0, 0.37, 0)
	root.add_child(leg)
	var pint := Build.cylinder_mesh(0.05, 0.16, Color(0.55, 0.32, 0.1), 8)
	pint.position = at + Vector3(0.15, 0.86, 0.1)
	root.add_child(pint)
	var foam := Build.cylinder_mesh(0.05, 0.03, Color(0.96, 0.93, 0.85), 8)
	foam.position = pint.position + Vector3(0, 0.095, 0)
	root.add_child(foam)
	for a in [0.0, PI]:
		var stool := Build.cylinder_mesh(0.2, 0.45, Props.WOOD_DARK, 10)
		stool.position = at + Vector3(cos(a) * 0.9, 0.22, sin(a) * 0.9)
		root.add_child(stool)


## Bunting and lit windows on Harbour Supply Co. once it's been done up.
static func _chandlery(root: Node3D, open: bool) -> void:
	if not open:
		return
	var colors := [Color(0.85, 0.2, 0.15), Color(0.95, 0.8, 0.2), Color(0.2, 0.45, 0.8), Color(0.95, 0.95, 0.9)]
	for side in [-1, 1]:
		for i in 14:
			var t := i / 13.0
			var flag := Build.cylinder_mesh(0.22, 0.02, colors[i % colors.size()], 3)
			flag.rotation = Vector3(0, 0, PI / 2)
			flag.position = Vector3(16.8, DECK_Y + 4.6 - sin(t * PI) * 0.6, side * (1.0 + t * 6.5))
			root.add_child(flag)
	var glow := OmniLight3D.new()
	glow.light_color = WARM
	glow.light_energy = 1.5
	glow.omni_range = 10.0
	glow.position = Vector3(19.0, DECK_Y + 3.0, 0)
	root.add_child(glow)


## The harbour master's office, with a clock tower that's empty until the
## old town clock face is hung in it.
static func _office(root: Node3D, done: bool) -> void:
	var model := Props.custom_model("town_office_%s" % ("open" if done else "closed"))
	if model != null:
		model.position = Vector3(46, DECK_Y, -1)
		root.add_child(model)
		root.add_child(Build.static_collider(Vector3(6.0, 5.5, 7.0), Vector3(46, DECK_Y + 2.75, -1)))
		if done:
			var hung := _landmark("clock", Vector3(2.7, 0.55, 2.7))
			hung.rotation = Vector3(0, 0, PI / 2)
			hung.scale = Vector3.ONE * 0.95
			hung.position = Vector3(44.35, DECK_Y + 8.8, -1)
			root.add_child(hung)
		return
	_building(root, Vector3(46, DECK_Y, -1), 7.0, 6.0, 5.5, PLASTER[3], "HARBOUR MASTER", true)
	var tower := Build.box_mesh(Vector3(3.2, 6.0, 3.2), PLASTER[3].darkened(0.1))
	tower.position = Vector3(46, DECK_Y + 8.5, -1)
	root.add_child(tower)
	var cap := Build.cylinder_mesh(2.4, 2.4, SLATE, 4, 0.05)
	cap.rotation.y = PI / 4
	cap.position = Vector3(46, DECK_Y + 12.7, -1)
	root.add_child(cap)
	if done:
		var face := _landmark("clock", Vector3(2.7, 0.55, 2.7))
		face.rotation = Vector3(0, 0, PI / 2)
		face.scale = Vector3.ONE * 0.95
		face.position = Vector3(44.1, DECK_Y + 8.8, -1)
		root.add_child(face)
	else:
		var hole := Build.cylinder_mesh(1.2, 0.1, Color(0.1, 0.1, 0.1), 20)
		hole.rotation.z = PI / 2
		hole.position = Vector3(44.38, DECK_Y + 8.8, -1)
		root.add_child(hole)


## Gullet Square: a fountain, and once the statue's home, the mayor in the middle
## of it with a gull sat on his hat.
static func _square(root: Node3D, done: bool) -> void:
	var at := Vector3(24, DECK_Y, 16)
	# a stone rim round a shallow pool, so you can see the water
	var stone := Build.mat(Color(0.66, 0.64, 0.6), 0.85, 0.0, Build.Pattern.STONE)
	var floor_disc := Build.cylinder_mesh(2.6, 0.12, Color(0.5, 0.48, 0.45), 24)
	floor_disc.position = at + Vector3(0, 0.06, 0)
	root.add_child(floor_disc)
	for k in 16:
		var a := TAU * k / 16.0
		var block := Build.box_mesh(Vector3(1.05, 0.6, 0.35), Color(0.66, 0.64, 0.6))
		block.material_override = stone
		block.position = at + Vector3(sin(a) * 2.45, 0.3, cos(a) * 2.45)
		block.rotation.y = a
		root.add_child(block)
	var water := Build.cylinder_mesh(2.3, 0.04, Color(0.25, 0.45, 0.5), 24)
	water.material_override = Build.glass(Color(0.3, 0.55, 0.6, 0.75))
	water.position = at + Vector3(0, 0.42, 0)
	root.add_child(water)
	if not done:
		return
	var statue := _landmark("statue", Vector3(1.4, 1.1, 3.8))
	statue.rotation = Vector3(-PI / 2, PI / 2, 0)
	statue.position = at + Vector3(0, 2.05, 0)
	root.add_child(statue)
	var gull := Props.gull()
	gull.position = at + Vector3(HAT_TOP.x, HAT_TOP.y, HAT_TOP.z)
	gull.rotation.y = 0.6
	gull.scale = Vector3.ONE * 1.4
	for wing in ["WingL", "WingR"]:
		(gull.get_node(wing) as Node3D).scale = Vector3(0.22, 1.0, 1.5)  # folded
	root.add_child(gull)
	var plaque := _label("GULLET SQUARE", 64, Color(0.9, 0.85, 0.6), 0.005)
	plaque.position = at + Vector3(-2.65, 0.4, 0)
	plaque.rotation.y = -PI / 2
	root.add_child(plaque)


## The bandstand: bare posts until the roof is home, then the roof and a band.
static func _bandstand(root: Node3D, done: bool) -> void:
	var at := Vector3(24, DECK_Y, -17)
	var floor_mesh := Build.cylinder_mesh(3.0, 0.5, PLASTER[0], 8)
	floor_mesh.position = at + Vector3(0, 0.25, 0)
	root.add_child(floor_mesh)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var post := Build.cylinder_mesh(0.07, 2.8, Color(0.18, 0.3, 0.22), 8)
		post.position = at + Vector3(sin(a) * 2.6, 1.9, cos(a) * 2.6)
		root.add_child(post)
	if not done:
		return
	var roof := _landmark("bandstand", Vector3(3.4, 1.5, 4.8))
	roof.scale = Vector3(1.65, 1.0, 1.17)
	roof.position = at + Vector3(0, 4.05, 0)
	root.add_child(roof)
	var brass := Build.mat(Color(0.85, 0.65, 0.25), 0.3, 0.9)
	for i in 3:
		var player := Node3D.new()
		player.position = at + Vector3(-0.8 + i * 0.8, 0.5, 0.3 * (i - 1))
		root.add_child(player)
		var body := Build.capsule_mesh(0.22, 1.0, Color(0.6, 0.12, 0.1))
		body.position.y = 0.55
		player.add_child(body)
		var head := Build.sphere_mesh(0.16, Color(0.9, 0.72, 0.6), 10)
		head.position.y = 1.2
		player.add_child(head)
		var hat := Build.cylinder_mesh(0.17, 0.12, Color(0.1, 0.1, 0.2), 10)
		hat.position.y = 1.34
		player.add_child(hat)
		var horn := Build.cylinder_mesh(0.05, 0.4, Color(0.85, 0.65, 0.25), 8, 0.14)
		horn.material_override = brass
		horn.rotation.z = PI / 2 + 0.3
		horn.position = Vector3(-0.3, 1.0, 0)
		player.add_child(horn)


## The bell tower at the end of the quay: scaffolding and a collection tin
## until it's paid for, then a proper tower with the Saltmere Bell in the top.
static func _tower(root: Node3D, done: bool) -> void:
	var at := TOWER_POS
	var stone := Build.mat(Color(0.72, 0.68, 0.6), 0.9, 0.0, Build.Pattern.STONE)
	var tower := Node3D.new()
	tower.name = "BellTower"
	tower.position = at
	root.add_child(tower)
	root.add_child(Build.static_collider(Vector3(4.4, 10.0, 4.4), at + Vector3(0, 5.0, 0)))
	var model := Props.custom_model("town_belltower_%s" % ("open" if done else "closed"))
	if model != null:
		tower.add_child(model)
		if done:
			_hang_bell(tower)
		return
	var base_h := 10.0 if done else 4.0
	var body := Build.box_mesh(Vector3(4.4, base_h, 4.4), Color(0.72, 0.68, 0.6))
	body.material_override = stone
	body.position.y = base_h * 0.5
	tower.add_child(body)
	if not done:
		# scaffold poles and a sign
		for x in [-2.6, 2.6]:
			for z in [-2.6, 2.6]:
				var pole := Build.cylinder_mesh(0.06, 9.0, Color(0.45, 0.45, 0.45), 6)
				pole.position = Vector3(x, 4.5, z)
				tower.add_child(pole)
		for y in [3.0, 6.0, 9.0]:
			for side in [-2.6, 2.6]:
				var bar := Build.cylinder_mesh(0.05, 5.3, Color(0.45, 0.45, 0.45), 6)
				bar.rotation.x = PI / 2
				bar.position = Vector3(side, y, 0)
				tower.add_child(bar)
		var sign_l := _label("THE BELL TOWER\n(one day)", 64, Color(0.95, 0.9, 0.8), 0.006)
		sign_l.position = Vector3(-2.25, 2.4, 0)
		sign_l.rotation.y = -PI / 2
		tower.add_child(sign_l)
		return
	for x in [-1, 1]:
		for z in [-1, 1]:
			var corner := Build.box_mesh(Vector3(0.9, 4.0, 0.9), Color(0.72, 0.68, 0.6))
			corner.material_override = stone
			corner.position = Vector3(x * 1.75, 12.0, z * 1.75)
			tower.add_child(corner)
	var lid := Build.box_mesh(Vector3(4.8, 0.5, 4.8), Color(0.6, 0.57, 0.5))
	lid.position.y = 14.2
	tower.add_child(lid)
	var spire := Build.cylinder_mesh(3.2, 4.5, SLATE, 4, 0.04)
	spire.rotation.y = PI / 4
	spire.position.y = 16.7
	tower.add_child(spire)
	var beam := Build.box_mesh(Vector3(0.4, 0.4, 4.0), Props.WOOD_DARK)
	beam.position.y = 13.7
	tower.add_child(beam)
	_hang_bell(tower)
	var sign2 := _label("THE SALTMERE BELL", 72, Color(0.98, 0.85, 0.45), 0.006)
	sign2.position = Vector3(-2.25, 3.0, 0)
	sign2.rotation.y = -PI / 2
	tower.add_child(sign2)


## The Saltmere Bell in the top of the quay tower, mouth down on a pivot that
## swings for the finale, with its rope down the outside to the quay.
static func _hang_bell(tower: Node3D) -> void:
	var at := TOWER_POS
	var pivot := Node3D.new()
	pivot.name = "BellPivot"
	pivot.position.y = 13.5
	tower.add_child(pivot)
	var bell := _landmark("bell", Vector3(2.1, 2.1, 2.6))
	bell.rotation.x = PI / 2
	bell.scale = Vector3.ONE * 0.85
	bell.position.y = -1.2
	pivot.add_child(bell)
	var clapper := bell.find_child("Clapper", true, false) as Node3D
	if clapper != null:
		clapper.rotation.x = -0.374
	# the rope comes down the outside to a cleat by the quay edge
	var rope := Build.cylinder_mesh(0.03, 12.0, Props.ROPE, 6)
	rope.position = Vector3(ROPE_POS.x - at.x, 6.4, 0)
	rope.rotation.z = -0.2
	tower.add_child(rope)
	var sally := Build.cylinder_mesh(0.07, 0.6, Color(0.7, 0.15, 0.15), 8)
	sally.position = Vector3(ROPE_POS.x - at.x + 0.1, 1.2, 0)
	tower.add_child(sally)
