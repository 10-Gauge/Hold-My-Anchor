class_name Props
## Low-poly props built from primitives. Each returns a Node3D with its
## origin at the bottom centre so it can be dropped straight onto the ground.

const PH := "res://models/polyhaven/"
const RUST := Color(0.55, 0.28, 0.14)
const RUST_DARK := Color(0.36, 0.18, 0.1)
const WOOD := Color(0.52, 0.36, 0.22)
const WOOD_DARK := Color(0.36, 0.25, 0.16)
const ROPE := Color(0.78, 0.66, 0.45)
const WHITE_PAINT := Color(0.92, 0.9, 0.84)
const SEAWEED := Color(0.22, 0.36, 0.16)


static func barrel(color: Color = Color(0.2, 0.42, 0.55)) -> Node3D:
	# the finished drums come in four paints; take the nearest
	var paints := {"blue": Color(0.2, 0.42, 0.55), "red": Color(0.6, 0.2, 0.15), "green": Color(0.3, 0.45, 0.25), "grey": Color(0.5, 0.45, 0.4)}
	var best := "blue"
	var gap := INF
	for k: String in paints:
		var c: Color = paints[k]
		var d := Vector3(c.r - color.r, c.g - color.g, c.b - color.b).length()
		if d < gap:
			gap = d
			best = k
	var custom := custom_model("barrel_" + best)
	if custom != null:
		return custom
	var n := Node3D.new()
	var body := Build.cylinder_mesh(0.32, 0.9, color, 12)
	body.position.y = 0.45
	n.add_child(body)
	for y in [0.12, 0.45, 0.78]:
		var hoop := Build.cylinder_mesh(0.335, 0.06, color.darkened(0.45), 12)
		hoop.position.y = y
		n.add_child(hoop)
	var lid := Build.cylinder_mesh(0.27, 0.02, color.lightened(0.15), 12)
	lid.position.y = 0.91
	n.add_child(lid)
	return n


static func crate(size: float = 0.8, color: Color = WOOD) -> Node3D:
	# one of the finished 0.8 m cargo crates, scaled to size
	var custom := custom_model(["deck_crate_a", "deck_crate_b", "deck_crate_c"][int(size * 1000.0) % 3])
	if custom != null:
		custom.scale = Vector3.ONE * (size / 0.8)
		return custom
	var n := Node3D.new()
	var body := Build.box_mesh(Vector3(size, size, size), color)
	body.position.y = size * 0.5
	n.add_child(body)
	var trim := color.darkened(0.3)
	var t := 0.07
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			var corner := Build.box_mesh(Vector3(t, size + 0.01, t), trim)
			corner.position = Vector3(cx * size * 0.5, size * 0.5, cz * size * 0.5)
			n.add_child(corner)
	for y in [t * 0.5, size - t * 0.5]:
		var band := Build.box_mesh(Vector3(size + 0.02, t, size + 0.02), trim)
		band.position.y = y
		n.add_child(band)
	return n


## A battered wooden step stool, top at the given height, for the helmsman.
static func step_stool(height: float = 0.42) -> Node3D:
	var custom := custom_model("step_stool")
	if custom != null:
		custom.scale = Vector3(1.0, height / 0.42, 1.0)
		return custom
	var n := Node3D.new()
	var top_t := 0.06
	var top := Build.box_mesh(Vector3(0.62, top_t, 0.48), WOOD)
	top.position.y = height - top_t * 0.5
	n.add_child(top)
	# grip slot worn dark in the middle of the top
	var slot := Build.box_mesh(Vector3(0.2, 0.012, 0.06), WOOD_DARK.darkened(0.4))
	slot.position.y = height + 0.002
	n.add_child(slot)
	var leg_h := height - top_t
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var leg := Build.box_mesh(Vector3(0.06, leg_h, 0.06), WOOD_DARK)
			# splayed out a touch at the feet
			leg.position = Vector3(sx * 0.25, leg_h * 0.5, sz * 0.18)
			leg.rotation = Vector3(sz * 0.08, 0.0, -sx * 0.08)
			n.add_child(leg)
		var rail := Build.box_mesh(Vector3(0.05, 0.05, 0.38), WOOD_DARK)
		rail.position = Vector3(sx * 0.25, leg_h * 0.35, 0.0)
		n.add_child(rail)
	var front := Build.box_mesh(Vector3(0.5, 0.05, 0.05), WOOD_DARK)
	front.position = Vector3(0.0, leg_h * 0.35, 0.2)
	n.add_child(front)
	return n


static func tire(radius: float = 0.45) -> Node3D:
	# a real scanned tyre, laid flat (the model stands on its tread)
	var n := Node3D.new()
	var t := Kit.make_centered(PH + "old_tyre/old_tyre.gltf", radius * 2.0)
	t.rotation.x = PI / 2
	n.add_child(t)
	return n


static func lifebuoy() -> Node3D:
	return Kit.make_centered(PH + "lifebuoy/lifebuoy.gltf", 0.74)


static func rope_coil() -> Node3D:
	var custom := custom_model("deck_rope")
	if custom != null:
		return custom
	var n := Node3D.new()
	for i in 3:
		var loop := Build.torus_mesh(0.18 - i * 0.02, 0.32 - i * 0.03, ROPE, 14)
		loop.position.y = 0.05 + i * 0.07
		n.add_child(loop)
	return n


static func bucket() -> Node3D:
	var custom := custom_model("deck_bucket")
	if custom != null:
		custom.scale = Vector3.ONE * 0.84
		return custom
	var n := Node3D.new()
	var b := Build.cylinder_mesh(0.16, 0.32, Color(0.35, 0.45, 0.5), 10, 0.2)
	b.position.y = 0.16
	n.add_child(b)
	return n


static func shovel() -> Node3D:
	# blade tip at y -0.24, grip at the top, like the old built one
	var n := Node3D.new()
	var s := Kit.make(PH + "rusted_spade_01/rusted_spade_01.gltf", 1.34, Kit.HEIGHT)
	s.position.y = -0.24
	n.add_child(s)
	return n


## What the crew's shovels look like at an upgrade level, laid out like shovel().
static func held_shovel(tier: int) -> Node3D:
	var s := _best_tier("held_shovel_%d", tier)
	if s == null:
		return shovel()
	s.position.y = -0.24
	var n := Node3D.new()
	n.add_child(s)
	return n


## A bag or rake to hang on a sailor's back ("bag", "rake"), or null when
## they've only got what they came aboard with.
static func worn(kind: String, tier: int) -> Node3D:
	return _best_tier("worn_" + kind + "_%d", tier)


static func _best_tier(pattern: String, tier: int) -> Node3D:
	for t in range(tier, 0, -1):
		var m := custom_model(pattern % t)
		if m != null:
			return m
	return null


static func rock(size: Vector3, color: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var outline := PackedVector2Array()
	var sides := rng.randi_range(5, 8)
	for i in sides:
		var a := TAU * i / sides + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(0.7, 1.0)
		outline.append(Vector2(cos(a) * r, sin(a) * r))
	var m := Build.extrude(outline, 1.0, color, 0.95)
	m.scale = Vector3(size.x * 0.5, size.z * 0.5, size.y)
	m.rotation = Vector3(PI / 2 + rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))
	m.position.y = size.y * 0.15
	n.add_child(m)
	# the finished rocks: the dice above are still thrown so everything placed
	# after a rock lands where it always did
	var custom := custom_model("rock_%d" % (sides % 3 + 1))
	if custom != null:
		custom.scale = Vector3(size.x / 1.3, size.y / 1.03, size.z / 1.3)
		custom.rotation.y = m.rotation.y
		m.queue_free()
		return custom
	return n


static func seaweed_clump(rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.set_meta("soft", true)
	var blades := rng.randi_range(3, 6)
	var tallest := 0.0
	for i in blades:
		var h := rng.randf_range(0.25, 0.7)
		tallest = maxf(tallest, h)
		var blade := Build.box_mesh(Vector3(0.06, h, 0.02), SEAWEED.lightened(rng.randf() * 0.2))
		blade.position = Vector3(rng.randf_range(-0.2, 0.2), h * 0.4, rng.randf_range(-0.2, 0.2))
		blade.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		n.add_child(blade)
	var custom := custom_model("seaweed_%d" % (blades % 3 + 1))
	if custom != null:
		for c in n.get_children():
			c.queue_free()
		custom.scale = Vector3.ONE * clampf(tallest / 0.6, 0.6, 1.3)
		custom.rotation.y = tallest * 17.0
		n.add_child(custom)
	return n


static func post(height: float, radius: float = 0.15, color: Color = WOOD_DARK) -> Node3D:
	var custom := custom_model("post")
	if custom != null:
		custom.scale = Vector3(radius / 0.15, height / 2.0, radius / 0.15)
		return custom
	var n := Node3D.new()
	var p := Build.cylinder_mesh(radius, height, color, 8)
	p.position.y = height * 0.5
	n.add_child(p)
	return n


## A small clinker rowboat, half sunk in the mud if you lower it a bit.
static func rowboat(color: Color = Color(0.25, 0.45, 0.4)) -> Node3D:
	var custom := custom_model("rowboat")
	if custom != null:
		return custom
	var n := Node3D.new()
	var side := PackedVector2Array([
		Vector2(-1.8, 0.55), Vector2(-1.5, 0.1), Vector2(-0.8, 0.0), Vector2(0.9, 0.0),
		Vector2(1.6, 0.2), Vector2(2.0, 0.7), Vector2(1.7, 0.65), Vector2(-1.6, 0.6),
	])
	var hull := Build.extrude(side, 1.1, color)
	hull.rotation.y = PI / 2
	n.add_child(hull)
	var inside := Build.box_mesh(Vector3(0.9, 0.1, 3.0), WOOD)
	inside.position = Vector3(0, 0.55, 0)
	n.add_child(inside)
	for z in [-0.6, 0.5]:
		var seat := Build.box_mesh(Vector3(1.05, 0.06, 0.25), WOOD_DARK)
		seat.position = Vector3(0, 0.62, z)
		n.add_child(seat)
	var stripe := Build.box_mesh(Vector3(1.12, 0.06, 3.0), WHITE_PAINT)
	stripe.position = Vector3(0, 0.5, -0.1)
	n.add_child(stripe)
	return n


## Ribs of an old wreck sticking out of the mud.
static func wreck_ribs(length: float, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	var count := int(length / 1.1)
	for i in count:
		var z := -length * 0.5 + i * 1.1
		var h := rng.randf_range(1.2, 2.6) * (1.0 - absf(z) / length)
		for sx in [-1, 1]:
			var rib := Build.box_mesh(Vector3(0.22, h, 0.25), WOOD_DARK.darkened(0.2))
			rib.position = Vector3(sx * 1.4, h * 0.45, z)
			rib.rotation.z = sx * -0.35
			n.add_child(rib)
	var keel := Build.box_mesh(Vector3(0.35, 0.3, length), WOOD_DARK.darkened(0.3))
	keel.position.y = 0.1
	n.add_child(keel)
	# the finished wreck (the dice above are still thrown, so what comes after
	# lands where it did)
	var custom := custom_model("wreck_ribs")
	if custom != null:
		for c in n.get_children():
			c.queue_free()
		custom.scale = Vector3(1.0, 1.0, length / 12.0)
		n.add_child(custom)
	return n


static func anchor() -> Node3D:
	var custom := custom_model("anchor")
	if custom != null:
		return custom
	var n := Node3D.new()
	var dark := Color(0.2, 0.18, 0.17)
	var shank := Build.box_mesh(Vector3(0.18, 1.8, 0.18), dark)
	shank.position.y = 0.9
	n.add_child(shank)
	var stock := Build.box_mesh(Vector3(1.2, 0.14, 0.14), dark)
	stock.position.y = 1.6
	n.add_child(stock)
	var ring := Build.torus_mesh(0.1, 0.2, dark)
	ring.position.y = 1.9
	ring.rotation.x = PI / 2
	n.add_child(ring)
	var arms := PackedVector2Array([
		Vector2(-0.9, 0.5), Vector2(-0.75, 0.1), Vector2(0, -0.05), Vector2(0.75, 0.1),
		Vector2(0.9, 0.5), Vector2(0.7, 0.3), Vector2(0, 0.15), Vector2(-0.7, 0.3),
	])
	var a := Build.extrude(arms, 0.16, dark)
	a.position.y = 0.05
	n.add_child(a)
	return n


## Seaside cottage with a pitched roof.
static func house(w: float, h: float, d: float, wall: Color, roof: Color) -> Node3D:
	# the finished cottage in the nearest wall colour, stretched to size; the
	# big ones are the boat shed
	var pick := "boat_shed"
	var base := Vector3(14.0, 7.0, 10.0)
	if w < 12.0:
		base = Vector3(6.0, 5.0, 6.0)
		var walls := {"cream": Color(0.85, 0.8, 0.7), "grey": Color(0.7, 0.72, 0.7), "tan": Color(0.8, 0.7, 0.6), "white": Color(0.88, 0.86, 0.8), "wood": Color(0.55, 0.42, 0.3)}
		var gap := INF
		for k: String in walls:
			var c: Color = walls[k]
			var dd := Vector3(c.r - wall.r, c.g - wall.g, c.b - wall.b).length()
			if dd < gap:
				gap = dd
				pick = "house_" + k
	var custom := custom_model(pick)
	if custom != null:
		custom.scale = Vector3(w / base.x, h / base.y, d / base.z)
		return custom
	var n := Node3D.new()
	var body := Build.box_mesh(Vector3(w, h, d), wall)
	body.position.y = h * 0.5
	n.add_child(body)
	var roof_outline := PackedVector2Array([
		Vector2(-w * 0.58, 0), Vector2(w * 0.58, 0), Vector2(0, w * 0.45),
	])
	var r := Build.extrude(roof_outline, d * 1.1, roof)
	r.position.y = h
	n.add_child(r)
	# windows and a door on the front (+z)
	var glass := Color(0.25, 0.35, 0.45)
	var rows := maxi(1, int(h / 1.6))
	for row in rows:
		for col in [-1, 1]:
			var win := Build.box_mesh(Vector3(w * 0.18, 0.5, 0.05), glass)
			win.position = Vector3(col * w * 0.25, 1.0 + row * 1.5, d * 0.5 + 0.02)
			n.add_child(win)
	var door := Build.box_mesh(Vector3(w * 0.18, 1.0, 0.05), wall.darkened(0.45))
	door.position = Vector3(0, 0.5, d * 0.5 + 0.02)
	n.add_child(door)
	var chimney := Build.box_mesh(Vector3(0.4, 1.0, 0.4), wall.darkened(0.2))
	chimney.position = Vector3(w * 0.25, h + w * 0.3, 0)
	n.add_child(chimney)
	return n


static func lighthouse() -> Node3D:
	var n := Node3D.new()
	for i in 6:
		var band := Build.cylinder_mesh(1.6 - i * 0.12, 2.0, Color(0.92, 0.9, 0.85) if i % 2 == 0 else Color(0.8, 0.2, 0.15), 14, 1.6 - (i + 1) * 0.12)
		band.position.y = 1.0 + i * 2.0
		n.add_child(band)
	var gallery := Build.cylinder_mesh(1.25, 0.2, Color(0.15, 0.15, 0.15), 14)
	gallery.position.y = 12.1
	n.add_child(gallery)
	var lamp := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.6
	lm.bottom_radius = 0.6
	lm.height = 1.2
	lamp.mesh = lm
	lamp.material_override = Build.emissive(Color(1.0, 0.85, 0.5), 3.0)
	lamp.position.y = 12.8
	n.add_child(lamp)
	var cap := Build.cylinder_mesh(0.8, 0.9, Color(0.15, 0.15, 0.15), 14, 0.1)
	cap.position.y = 13.85
	n.add_child(cap)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.55)
	light.light_energy = 3.0
	light.omni_range = 18.0
	light.position.y = 12.8
	n.add_child(light)
	# the finished tower keeps the glowing lamp and its light
	var custom := custom_model("lighthouse")
	if custom != null:
		for c in n.get_children():
			if c != lamp and c != light:
				(c as Node3D).visible = false
		lamp.scale = Vector3(0.95, 0.9, 0.95)
		n.add_child(custom)
	return n


static func gull() -> Node3D:
	var custom := custom_model("gull")
	if custom != null:
		return _gull_rigged(custom)
	var n := Node3D.new()
	var body := Build.capsule_mesh(0.09, 0.4, WHITE_PAINT)
	body.rotation.x = PI / 2
	n.add_child(body)
	for sx in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if sx < 0 else "WingR"
		pivot.position = Vector3(sx * 0.06, 0.02, 0)
		# inner wing, then an outer joint so the tips whip through each beat
		var wing := Build.box_mesh(Vector3(0.28, 0.022, 0.17), Color(0.85, 0.85, 0.85))
		wing.position = Vector3(sx * 0.14, 0, 0)
		pivot.add_child(wing)
		var outer := Node3D.new()
		outer.name = "Outer"
		outer.position = Vector3(sx * 0.27, 0, 0)
		pivot.add_child(outer)
		var hand := Build.box_mesh(Vector3(0.18, 0.018, 0.14), Color(0.82, 0.82, 0.83))
		hand.position = Vector3(sx * 0.09, 0, 0.01)
		outer.add_child(hand)
		var tip := Build.box_mesh(Vector3(0.1, 0.02, 0.11), Color(0.15, 0.15, 0.15))
		tip.position = Vector3(sx * 0.21, 0, 0.025)
		outer.add_child(tip)
		n.add_child(pivot)
	var tail := Build.box_mesh(Vector3(0.12, 0.015, 0.1), Color(0.9, 0.9, 0.9))
	tail.name = "Tail"
	tail.position = Vector3(0, 0.01, 0.24)
	n.add_child(tail)
	var beak := Build.box_mesh(Vector3(0.04, 0.04, 0.1), Color(0.95, 0.7, 0.1))
	beak.position = Vector3(0, 0.02, -0.25)
	n.add_child(beak)
	for sx in [-1, 1]:
		var foot := Build.box_mesh(Vector3(0.025, 0.02, 0.07), Color(0.95, 0.65, 0.2))
		foot.position = Vector3(sx * 0.035, -0.08, 0.14)
		n.add_child(foot)
	return n


## The finished gull with its moving parts lifted up to the top, where the
## flapping code looks for them: WingL and WingR, each with an Outer hand,
## and the Tail.
static func _gull_rigged(custom: Node3D) -> Node3D:
	var n := Node3D.new()
	n.add_child(custom)
	for nm: String in ["WingL", "WingR", "Tail"]:
		var part := custom.find_child(nm, true, false) as Node3D
		if part == null:
			continue
		var to_top := Transform3D.IDENTITY
		var up := part.get_parent()
		while up != null and up != n:
			if up is Node3D:
				to_top = (up as Node3D).transform * to_top
			up = up.get_parent()
		for sub in part.find_children("*", "", true, false):
			sub.owner = null
		part.owner = null
		part.get_parent().remove_child(part)
		part.transform = to_top * part.transform
		n.add_child(part)
	for side: String in ["L", "R"]:
		var hand := n.get_node_or_null("Wing%s/Outer%s" % [side, side])
		if hand != null:
			hand.name = "Outer"
	return n


## An old double-barrelled shotgun, rusty as anything. Points down -z.
## A finished model from models/custom (origin as the README says), wrapped
## in a holder. Null if it isn't there.
static func custom_model(file: String) -> Node3D:
	var path := "res://models/custom/%s.glb" % file
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var holder := Node3D.new()
	holder.add_child(ps.instantiate())
	return holder


## The plain shapes under `root` that a finished shell model stands in for:
## every visible mesh instance that isn't part of a model already, in build
## order. `skip` and everything under it is left out.
static func shell_meshes(root: Node, skip: Node = null, out: Array = []) -> Array:
	for c in root.get_children():
		if c == skip or c.scene_file_path != "":
			continue
		if c is Node3D and not (c as Node3D).visible:
			continue
		if c is MeshInstance3D:
			out.append(c)
		shell_meshes(c, skip, out)
	return out


static var _vc_mats := {}


## Swaps the plain shapes under `root` (see shell_meshes) for the finished
## model `file`, which goes in `frame`'s space. The model was built from that
## same list: its surfaces named m0, m1... take the materials of the shapes in
## the order the list first meets them, so the tiling textures stay as sharp
## as before, with the model's vertex colours for wear and grime. Colliders are
## left alone. False when the model isn't there, so the shapes keep showing.
static func shell_swap(frame: Node3D, root: Node, file: String, skip: Node = null) -> bool:
	var made := custom_model(file)
	if made == null:
		return false
	var mats: Array = []
	for mi: MeshInstance3D in shell_meshes(root, skip):
		if not mats.has(mi.material_override):
			mats.append(mi.material_override)
		mi.visible = false
	_shell_mats(made, mats)
	frame.add_child(made)
	return true


static func _shell_mats(n: Node, mats: Array) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var own := mi.mesh.surface_get_material(i)
			if own == null:
				continue
			var tag := own.resource_name
			if not (tag.begins_with("m") and tag.substr(1).is_valid_int()):
				continue
			var k := int(tag.substr(1))
			if k >= mats.size() or mats[k] == null:
				continue
			if not (mats[k] is BaseMaterial3D):
				mi.set_surface_override_material(i, mats[k])  # a shader of the game's own
				continue
			var src: BaseMaterial3D = mats[k]
			if not _vc_mats.has(src):
				var m := src.duplicate() as BaseMaterial3D
				m.vertex_color_use_as_albedo = true
				_vc_mats[src] = m
			mi.set_surface_override_material(i, _vc_mats[src])
	for c in n.get_children():
		_shell_mats(c, mats)


static func shotgun() -> Node3D:
	var custom := custom_model("shotgun")
	if custom != null:
		return custom
	# held at the grip (origin), muzzle pointing down -z
	var n := Node3D.new()
	var ps := Kit.scene("res://models/quaternius/shotgun.gltf")
	if ps == null:
		return n
	var gun := ps.instantiate() as Node3D
	gun.rotation.y = -PI / 2
	gun.scale = Vector3.ONE * 0.75
	n.add_child(gun)
	return n


## A first-aid box screwed to the wall: white with a red cross.
static func medkit() -> Node3D:
	# a proper first-aid tin hung on the wall, lid facing +x
	var n := Node3D.new()
	var box := Kit.make_centered(PH + "medical_box/medical_box.gltf", 0.52)
	box.rotation = Vector3(-PI / 2, 0, -PI / 2)  # lid out, lettering level
	n.add_child(box)
	return n


## Ship's wheel on a wooden pedestal. The wheel itself is the "Wheel" child,
## spinning about its local z.
static func ships_wheel() -> Node3D:
	var custom := custom_model("ships_wheel")
	if custom != null:
		# the model's helmsman stands at +z, ours at -z; and keep "Wheel" a
		# direct child so callers can spin it
		var model := custom.get_child(0) as Node3D
		model.rotation.y = PI
		var spin := model.find_child("Wheel", true, false) as Node3D
		if spin != null:
			var to_model := Transform3D.IDENTITY
			var n: Node = spin
			while n != model and n != null:
				to_model = (n as Node3D).transform * to_model
				n = n.get_parent()
			var pivot := Node3D.new()
			pivot.name = "Wheel"
			pivot.transform = model.transform * to_model
			spin.owner = null
			spin.get_parent().remove_child(spin)
			spin.transform = Transform3D.IDENTITY
			pivot.add_child(spin)
			custom.add_child(pivot)
			return custom
		model.rotation.y = 0.0
	var root := Node3D.new()
	var stand := Build.box_mesh(Vector3(0.32, 1.0, 0.32), WOOD_DARK)
	stand.position.y = 0.5
	root.add_child(stand)
	var cap := Build.box_mesh(Vector3(0.4, 0.08, 0.4), WOOD)
	cap.position.y = 1.02
	root.add_child(cap)
	var wheel := Node3D.new()
	wheel.name = "Wheel"
	wheel.position = Vector3(0, 1.15, -0.22)
	root.add_child(wheel)
	var rim := Build.torus_mesh(0.4, 0.47, WOOD, 24)
	rim.rotation.x = PI / 2
	wheel.add_child(rim)
	var hub := Build.cylinder_mesh(0.09, 0.14, Color(0.75, 0.6, 0.3), 12)
	hub.rotation.x = PI / 2
	wheel.add_child(hub)
	for i in 8:
		var a := TAU * i / 8.0
		var spoke := Build.cylinder_mesh(0.025, 0.86, WOOD_DARK, 6)
		spoke.rotation.z = a
		wheel.add_child(spoke)
		var handle := Build.cylinder_mesh(0.035, 0.22, WOOD, 6, 0.025)
		handle.rotation.z = a
		handle.position = Vector3(-sin(a), cos(a), 0) * 0.56
		wheel.add_child(handle)
	return root
