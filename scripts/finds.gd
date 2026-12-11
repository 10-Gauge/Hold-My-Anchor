extends Node3D
## Small finds lying in the mud at low tide: bolts, bottles, boots, coins,
## the odd gold ring. Each kind has its own model so you can tell what you're
## looking at; walk up and press E to pick one up. Every peer spawns the same
## set from a seed the host picks, then the host says which have been taken.

## name, value, weight (how common), builder
const KINDS := [
	["a rusty bolt", 10, 16, "bolt"],
	["a bent spoon", 10, 11, "spoon"],
	["a bit of sea glass", 20, 12, "seaglass"],
	["a length of chain", 30, 10, "chain"],
	["a bit of copper pipe", 45, 9, "pipe"],
	["a brass button", 30, 7, "button"],
	["a fishing lure", 40, 5, "lure"],
	["an old padlock", 50, 4, "padlock"],
	["a bottle", 20, 10, "bottle"],
	["a soggy boot", 10, 10, "boot"],
	["a tin of mystery fish", 25, 8, "tin"],
	["a handful of coins", 85, 7, "coins"],
	["a confused crab", 40, 6, "crab"],
	["a rubber duck", 60, 5, "duck"],
	["a china teapot", 120, 4, "teapot"],
	["a brass compass", 240, 3, "compass"],
	["a pocket watch", 380, 2, "watch"],
	["a gold ring", 750, 1, "ring"],
	["a pirate doubloon", 1400, 2, "doubloon"],
	["a jewelled goblet", 2800, 1, "goblet"],
	["a sunken king's crown", 15000, 1, "crown"],
	["an old iron key", 55, 6, "key"],
	["a ship's lantern", 160, 3, "lantern"],
	["a pirate's skull", 450, 2, "skull"],
	# dock work, not salvage: never turns up in the mud and isn't a curio
	["a crate of fish", 6, 0, "fishcrate"],
]
const JOB_KINDS := 1

## Kinds drawn from the ready-made model library: [model, size in metres]
const KIT_MODELS := {
	"bottle": ["dungeon/bottle_A_labeled_green.gltf.glb", 0.3],
	"coins": ["dungeon/coin_stack_small.gltf.glb", 0.14],
	"key": ["dungeon/key.gltf.glb", 0.17],
	"lantern": ["halloween/lantern_hanging.gltf", 0.34],
	"skull": ["halloween/skull.gltf", 0.22],
	"tin": ["res://models/polyhaven/can_rusted/can_rusted.gltf", 0.13],
	"duck": ["res://models/polyhaven/rubber_duck_toy/rubber_duck_toy.gltf", 0.17],
	"compass": ["res://models/polyhaven/seadogs_compass/seadogs_compass.gltf", 0.13],
	"teapot": ["res://models/polyhaven/tea_set_01/teapot.gltf", 0.27],
	"watch": ["res://models/polyhaven/vintage_pocket_watch/vintage_pocket_watch.gltf", 0.1],
}

## rarity by value: common, uncommon, rare, legendary
const TIER_NAMES := ["common", "uncommon", "rare", "legendary"]
const TIER_COLORS := [Color(1.0, 0.95, 0.7), Color(0.5, 1.0, 0.5), Color(0.35, 0.65, 1.0), Color(1.0, 0.75, 0.15)]


static func tier_of_value(v: int) -> int:
	if v >= 700:
		return 3
	if v >= 200:
		return 2
	if v >= 80:
		return 1
	return 0


## How many kinds there are to collect (the dock-job ones at the end don't count).
static func kind_count() -> int:
	return KINDS.size() - JOB_KINDS


## Index of a kind by its id, or -1.
static func kind_index(id: String) -> int:
	for i in KINDS.size():
		if str(KINDS[i][3]) == id:
			return i
	return -1

const AREA_MIN_R := 9.0
const AREA_MAX_R := 130.0

var _items: Array[Node3D] = []
var _info: Array = []  # [kind index] per item
## how far under the mud each find starts (0 = lying on top); cleared once dug up
var _buried: Array[float] = []
## a find this far down shows once the mud over it is gone
const BURIED_CHANCE := 0.4
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	for i in _items.size():
		var n := _items[i]
		if n != null and n.visible:
			var tier := tier_of(i)
			# now and then the sun catches it; the good stuff twinkles constantly
			var tw := maxf(0.0, sin(_t * (1.3 + tier) + i * 1.7)) ** (12 - tier * 3)
			(n.get_child(1) as Node3D).scale = Vector3.ONE * (tw * (1.4 + tier * 0.6) + (0.4 if tier >= 2 else 0.0))
			if n.get_child_count() > 2:
				# light beam: breathes in and out, and the holder bobs a touch
				var beam := n.get_child(2) as Node3D
				beam.scale = Vector3(1.0 + sin(_t * 3.0 + i) * 0.15, 1.0, 1.0 + sin(_t * 3.0 + i) * 0.15)
				beam.rotation.y += delta * 0.6
				(n.get_child(0) as Node3D).position.y = 0.05 + sin(_t * 2.0 + i) * 0.03


func tier_of(index: int) -> int:
	return tier_of_value(int(KINDS[_info[index]][1]))


func kind_id(index: int) -> String:
	return str(KINDS[_info[index]][3])


func clear() -> void:
	for n in _items:
		if n != null:
			n.queue_free()
	_items.clear()
	_info.clear()
	_buried.clear()


## the soft mud, wherever the barge has settled: finds on it can be under the mud
var field: DigField


func spawn(seed_value: int, count: int) -> void:
	clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var placed := 0
	var tries := 0
	var cluster_centre := Vector3.ZERO
	var cluster_left := 0
	var centres: Array[Vector3] = []
	while placed < count and tries < count * 20:
		tries += 1
		# finds come in little patches (a spilled toolbox, a burst bag) plus strays
		if cluster_left <= 0:
			# of a few likely places, the one furthest from the patches already
			# laid (closer together near the barge), so no stretch of beach is bare
			var best_gap := -1.0
			for attempt in 10:
				var a := rng.randf() * TAU
				var r := lerpf(AREA_MIN_R, AREA_MAX_R, pow(rng.randf(), 0.75))
				var c := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.8 - 6.0)
				if _blocked(c):
					continue
				# the far ones only out on the soft mud, not off into the sea
				if r > 80.0 and field != null and not field.contains(c):
					continue
				var gap := 1000.0
				for o in centres:
					gap = minf(gap, o.distance_to(c))
				gap /= 14.0 + r
				if gap > best_gap:
					best_gap = gap
					cluster_centre = c
			centres.append(cluster_centre)
			cluster_left = rng.randi_range(1, 3)
		var pos := cluster_centre
		if placed > 0 and cluster_left > 0:
			pos += Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-2.2, 2.2))
		cluster_left -= 1
		if _blocked(pos):
			continue
		var kind_index := pick_kind(rng)
		# on the dig patch plenty are under the mud, and turn up as it's dug
		var depth := 0.0
		if field != null and field.contains(pos) and rng.randf() < BURIED_CHANCE:
			depth = rng.randf_range(0.15, 0.55)
		_place(kind_index, pos, depth, rng)
		placed += 1


func _place(kind_index: int, pos: Vector3, depth: float, rng: RandomNumberGenerator) -> void:
	var node := Node3D.new()
	node.name = "Find%d" % _items.size()
	node.position = pos
	node.visible = depth <= 0.0
	node.rotation.y = rng.randf() * TAU
	var holder := Node3D.new()
	# lying in the mud at an angle, a little sunk in, big enough to spot
	holder.position.y = 0.02
	holder.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0.0, rng.randf_range(-0.35, 0.35))
	holder.scale = Vector3.ONE * 1.5
	holder.add_child(model(str(KINDS[kind_index][3])))
	node.add_child(holder)
	var tier := tier_of_value(int(KINDS[kind_index][1]))
	node.add_child(_glint(tier))
	if tier >= 2:
		node.add_child(_beam(tier))
	add_child(node)
	_items.append(node)
	_info.append(kind_index)
	_buried.append(depth)


## Something a shovel's just turned up, lying there to be picked up like any other.
func add_dug_up(kind_index: int, pos: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pos)
	_place(clampi(kind_index, 0, KINDS.size() - 1), pos, 0.0, rng)


## A kind at random, common ones most often, worth `most` at the outside.
## How much more often each tier turns up than its listed weight says: the
## junk is everywhere, the good stuff takes many tides to collect.
const TIER_PLENTY := [40, 12, 2, 1]


static func _weight(k: Array) -> int:
	return int(k[2]) * int(TIER_PLENTY[tier_of_value(int(k[1]))])


static func pick_kind(rng: RandomNumberGenerator, most: int = 1000000) -> int:
	var total := 0
	for k in KINDS:
		if int(k[1]) <= most:
			total += _weight(k)
	var pick := rng.randi() % total
	for ki in KINDS.size():
		if int(KINDS[ki][1]) > most:
			continue
		pick -= _weight(KINDS[ki])
		if pick < 0:
			return ki
	return 0


## Sits every find on whatever mud is under it now (holes get dug under them,
## spoil gets thrown over them).
func settle(field: DigField) -> void:
	if field == null:
		return
	for i in _items.size():
		var item := _items[i]
		if item == null or not field.contains(item.global_position):
			continue
		var h := field.height_at(item.global_position)
		var depth: float = _buried[i] if i < _buried.size() else 0.0
		if depth > 0.0:
			# measured from the untouched flats, wherever the tide has them
			if h - field.to_global(Vector3.ZERO).y > -depth + 0.04:
				continue  # still under the mud
			# the mud's come off it: there it is, in the bottom of the hole
			_buried[i] = 0.0
			item.visible = true
			if is_inside_tree():
				Fx.sparkle(get_parent(), item.global_position + Vector3(0, 0.25, 0))
				Sfx.play("pop", item.global_position, -4.0, 0.15, "SFX", 1.25)
		item.global_position.y = h


func count() -> int:
	return _items.size()


func is_available(index: int) -> bool:
	return index >= 0 and index < _items.size() and _items[index] != null and _items[index].visible


func position_of(index: int) -> Vector3:
	return _items[index].global_position


func remaining() -> int:
	var n := 0
	for i in _items.size():
		if is_available(i):
			n += 1
	return n


func find_name(index: int) -> String:
	return str(KINDS[_info[index]][0])


func find_value(index: int) -> int:
	return int(KINDS[_info[index]][1])


func take(index: int) -> void:
	if index >= 0 and index < _items.size() and _items[index] != null:
		_items[index].visible = false


func taken_indices() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _items.size():
		if not is_available(i):
			out.append(i)
	return out


## Nearest available find within `radius` of `pos`, or -1.
func nearest(pos: Vector3, radius: float) -> int:
	var best := -1
	var best_d := radius
	for i in _items.size():
		if not is_available(i):
			continue
		var d := Vector2(pos.x - _items[i].global_position.x, pos.z - _items[i].global_position.z).length()
		if d <= best_d and absf(pos.y - _items[i].global_position.y) < 2.5:
			best_d = d
			best = i
	return best


func _blocked(p: Vector3) -> bool:
	# the barge, its ramp, and the patch right where the big items get buried
	if absf(p.x) < 6.5 and p.z > -9.0 and p.z < 9.5:
		return true
	if p.x > 4.5 and p.x < 12.5 and absf(p.z) < 2.5:
		return true
	return false


func _glint(tier: int = 0) -> MeshInstance3D:
	# a little twinkle above each find so they catch your eye across the mud
	var col: Color = TIER_COLORS[tier]
	var g := Build.sphere_mesh(0.035 + tier * 0.012, col, 6)
	g.material_override = Build.emissive(col, 4.0 + tier * 2.0)
	g.position.y = 0.16 + tier * 0.04
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## A tall soft column of light so rare finds can be spotted across the flats.
func _beam(tier: int) -> Node3D:
	var col: Color = TIER_COLORS[tier]
	var root := Node3D.new()
	var height := 6.0 if tier == 2 else 11.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(col.r, col.g, col.b, 0.22 if tier == 2 else 0.32)
	mat.no_depth_test = false
	for k in 2:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.16 + k * 0.14
		cm.height = height
		cm.radial_segments = 10
		cm.cap_top = false
		cm.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = mat
		mi.position.y = height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	if tier == 3:
		var sparks := CPUParticles3D.new()
		sparks.amount = 14
		sparks.lifetime = 1.6
		sparks.mesh = Build.sphere_mesh(0.03, col, 4).mesh
		sparks.material_override = Build.emissive(col, 5.0)
		sparks.direction = Vector3.UP
		sparks.spread = 25.0
		sparks.gravity = Vector3(0, 0.6, 0)
		sparks.initial_velocity_min = 0.6
		sparks.initial_velocity_max = 1.4
		sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		sparks.emission_sphere_radius = 0.25
		root.add_child(sparks)
	return root


## The little model for one kind of find. Also used for the pile in the finds
## crate and the curio cabinet. Each one is built to read as the real thing at
## a glance: a hex bolt with its nut, a sardine tin rolled open, a pocket watch
## on its chain.
static func model(kind: String) -> Node3D:
	var custom := Props.custom_model("find_" + kind)
	if custom != null:
		return custom
	if KIT_MODELS.has(kind):
		var km: Array = KIT_MODELS[kind]
		var holder := Node3D.new()
		var m := Kit.make(str(km[0]), float(km[1]))
		if kind == "bottle" or kind == "key":
			# lying on its side in the mud
			m.rotation.z = PI / 2
			m.position.y = Kit.size_of(m).x * 0.5
		elif kind == "watch":
			# face up
			m.rotation.x = -PI / 2
			m.position = Vector3(0, Kit.size_of(m).z * 0.5, -Kit.size_of(m).y * 0.5)
		holder.add_child(m)
		return holder
	var n := Node3D.new()
	var rust := Build.mat(Props.RUST, 0.8, 0.3, Build.Pattern.RUST)
	var rust_dark := Build.mat(Props.RUST_DARK, 0.85, 0.3, Build.Pattern.RUST)
	var steel := Build.mat(Color(0.74, 0.75, 0.78), 0.28, 0.9)
	var brass := Build.mat(Color(0.86, 0.66, 0.28), 0.3, 0.9)
	var gold := Build.mat(Color(1.0, 0.8, 0.3), 0.18, 1.0)
	var dark := Build.mat(Color(0.06, 0.05, 0.05), 0.9)
	match kind:
		"fishcrate":
			# a slatted fish box with ice and a tail sticking out
			var box := Build.box_mesh(Vector3(0.6, 0.26, 0.42), Color(0.62, 0.45, 0.28))
			box.position.y = 0.13
			n.add_child(box)
			var ice := Build.box_mesh(Vector3(0.54, 0.04, 0.36), Color(0.88, 0.94, 1.0), 0.2)
			ice.position.y = 0.25
			n.add_child(ice)
			for i in 3:
				var fish := Build.box_mesh(Vector3(0.36, 0.06, 0.09), Color(0.55, 0.6, 0.66), 0.3)
				fish.position = Vector3(-0.04 + i * 0.03, 0.29, -0.11 + i * 0.11)
				fish.rotation.y = 0.2 - i * 0.2
				n.add_child(fish)
			return n
		"bolt":
			# hex bolt with a washer under the head and a nut run halfway up
			var b := Node3D.new()
			b.position.y = 0.03
			n.add_child(b)
			b.add_child(_rod(Vector3(-0.095, 0, 0), Vector3(0.06, 0, 0), 0.015, rust, 8))
			for i in 8:
				var th := Build.torus_mesh(0.012, 0.0185, Props.RUST, 8)
				th.material_override = rust
				th.rotation.z = PI / 2
				th.position.x = -0.09 + i * 0.011
				b.add_child(th)
			b.add_child(_rod(Vector3(0.062, 0, 0), Vector3(0.088, 0, 0), 0.031, rust_dark, 6))
			b.add_child(_rod(Vector3(0.088, 0, 0), Vector3(0.093, 0, 0), 0.027, rust_dark, 6))
			var washer := Build.torus_mesh(0.016, 0.036, Props.RUST, 14)
			washer.material_override = rust
			washer.rotation.z = PI / 2
			washer.scale.y = 0.5
			washer.position.x = 0.058
			b.add_child(washer)
			b.add_child(_rod(Vector3(-0.05, 0, 0), Vector3(-0.026, 0, 0), 0.029, rust_dark, 6))
		"spoon":
			# a tarnished teaspoon: tapered handle, oval bowl, a slight bend
			var silver := Build.mat(Color(0.8, 0.8, 0.83), 0.22, 0.95)
			var s := Node3D.new()
			s.position.y = 0.006
			s.rotation.z = -0.1
			n.add_child(s)
			var top := [Vector2(-0.03, 0.0045), Vector2(-0.07, 0.0055), Vector2(-0.12, 0.009), Vector2(-0.155, 0.013), Vector2(-0.168, 0.012), Vector2(-0.176, 0.007), Vector2(-0.178, 0.0)]
			var outline := PackedVector2Array()
			for p in top:
				outline.append(p)
			for i in range(top.size() - 2, -1, -1):
				var q: Vector2 = top[i]
				outline.append(Vector2(q.x, -q.y))
			var handle := Build.extrude(outline, 0.005, Color(0.8, 0.8, 0.83))
			handle.material_override = silver
			handle.rotation.x = -PI / 2
			s.add_child(handle)
			var bowl := Build.sphere_mesh(0.04, Color(0.8, 0.8, 0.83), 16)
			bowl.material_override = silver
			bowl.scale = Vector3(1.2, 0.26, 0.8)
			bowl.position = Vector3(0.012, 0.002, 0)
			s.add_child(bowl)
			var hollow := Build.sphere_mesh(0.034, Color(0.55, 0.55, 0.58), 14)
			hollow.material_override = Build.mat(Color(0.6, 0.6, 0.63), 0.3, 0.9)
			hollow.scale = Vector3(1.2, 0.12, 0.78)
			hollow.position = Vector3(0.014, 0.008, 0)
			s.add_child(hollow)
		"seaglass":
			# frosted, tumbled pebbles: bottle green, beer brown, clear, the odd blue
			var cols := [Color(0.45, 0.78, 0.55, 0.82), Color(0.62, 0.42, 0.2, 0.85), Color(0.88, 0.94, 0.92, 0.75), Color(0.25, 0.45, 0.88, 0.85)]
			var spots := [Vector3(-0.05, 0.01, 0.0), Vector3(0.035, 0.01, -0.03), Vector3(0.04, 0.01, 0.045), Vector3(-0.01, 0.01, 0.055)]
			for i in 4:
				var c: Color = cols[i]
				var g := Build.sphere_mesh(0.03, c, 6)
				g.material_override = Build.mat(c, 0.6)
				g.scale = Vector3(1.4 - i * 0.12, 0.4, 1.0 + i * 0.08)
				g.rotation.y = i * 1.3
				g.position = spots[i]
				n.add_child(g)
		"chain":
			# proper oval links, each one threaded through the last
			for i in 5:
				var link := Build.torus_mesh(0.016, 0.03, Props.RUST, 14)
				link.material_override = rust
				link.scale = Vector3(1.55, 1.0, 1.0)
				var x := i * 0.07 - 0.14
				var flat := i % 2 == 0
				link.position = Vector3(x, 0.02 if flat else 0.03, sin(i * 0.9) * 0.02)
				link.rotation = Vector3(0.0 if flat else PI / 2, sin(i * 0.9) * 0.35, 0.0)
				n.add_child(link)
		"pipe":
			# offcut of copper pipe with an elbow fitting and green verdigris
			var copper := Build.mat(Color(0.8, 0.45, 0.27), 0.32, 0.85)
			var green := Build.mat(Color(0.32, 0.62, 0.52), 0.9)
			var r := 0.021
			var y := r
			n.add_child(_rod(Vector3(-0.17, y, 0), Vector3(0.05, y, 0), r, copper, 12))
			n.add_child(_rod(Vector3(0.078, y, -0.03), Vector3(0.078, y, -0.13), r, copper, 12))
			n.add_child(_rod(Vector3(0.04, y, 0), Vector3(0.078, y, 0), r * 1.22, copper, 12))
			n.add_child(_rod(Vector3(0.078, y, 0), Vector3(0.078, y, -0.04), r * 1.22, copper, 12))
			var corner := Build.sphere_mesh(r * 1.22, Color.WHITE, 12)
			corner.material_override = copper
			corner.position = Vector3(0.078, y, 0)
			n.add_child(corner)
			n.add_child(_rod(Vector3(-0.172, y, 0), Vector3(-0.168, y, 0), r * 0.78, dark, 12))
			n.add_child(_rod(Vector3(0.078, y, -0.128), Vector3(0.078, y, -0.132), r * 0.78, dark, 12))
			for k in 4:
				var v := Build.sphere_mesh(0.016, Color.WHITE, 8)
				v.material_override = green
				v.scale = Vector3(1.7, 0.45, 1.1)
				v.position = Vector3(-0.14 + k * 0.05, y + r * 0.75, (k % 2) * 0.008 - 0.004)
				v.rotation.y = k * 0.8
				n.add_child(v)
		"button":
			# four-hole brass coat button, raised rim, a few threads still in it
			n.add_child(_lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.04, 0), Vector2(0.043, 0.006), Vector2(0.04, 0.012), Vector2(0.032, 0.011), Vector2(0.026, 0.008), Vector2(0, 0.009)]), 20, brass))
			for hx in [-1, 1]:
				for hz in [-1, 1]:
					var hole := Build.cylinder_mesh(0.0055, 0.004, Color(0.08, 0.06, 0.04), 8)
					hole.position = Vector3(hx * 0.01, 0.009, hz * 0.01)
					n.add_child(hole)
			for a in [PI / 4, -PI / 4]:
				var thread := Build.box_mesh(Vector3(0.03, 0.003, 0.003), Color(0.9, 0.85, 0.7))
				thread.rotation.y = a
				thread.position.y = 0.0105
				n.add_child(thread)
		"lure":
			# crankbait: painted body, glass eyes, clear diving lip, two trebles
			var l := Node3D.new()
			l.position.y = 0.07
			n.add_child(l)
			var body := Build.sphere_mesh(0.03, Color(1.0, 0.55, 0.1), 14)
			body.scale = Vector3(2.2, 0.95, 0.75)
			l.add_child(body)
			var back := Build.sphere_mesh(0.03, Color(0.15, 0.42, 0.25), 14)
			back.scale = Vector3(2.0, 0.62, 0.6)
			back.position.y = 0.012
			l.add_child(back)
			for sz in [-1, 1]:
				var eye := Build.sphere_mesh(0.009, Color(1.0, 0.95, 0.55), 8)
				eye.position = Vector3(-0.045, 0.006, sz * 0.019)
				l.add_child(eye)
				var pupil := Build.sphere_mesh(0.005, Color(0.02, 0.02, 0.02), 6)
				pupil.position = Vector3(-0.047, 0.006, sz * 0.025)
				l.add_child(pupil)
			var lip := Build.box_mesh(Vector3(0.04, 0.003, 0.03), Color(0.85, 0.9, 0.95, 0.55), 0.1)
			lip.position = Vector3(-0.078, -0.01, 0)
			lip.rotation.z = 0.6
			l.add_child(lip)
			var tow := Build.torus_mesh(0.002, 0.006, Color(0.75, 0.75, 0.78), 8)
			tow.material_override = steel
			tow.rotation.x = PI / 2
			tow.position = Vector3(-0.07, 0.0, 0)
			l.add_child(tow)
			for hx in [-0.015, 0.07]:
				var top_y := -0.028 if hx < 0.0 else 0.0
				var ring := Build.torus_mesh(0.002, 0.006, Color(0.75, 0.75, 0.78), 8)
				ring.material_override = steel
				ring.rotation.x = PI / 2
				ring.position = Vector3(hx, top_y - 0.004, 0)
				l.add_child(ring)
				var bottom := Vector3(hx, top_y - 0.036, 0)
				l.add_child(_rod(Vector3(hx, top_y - 0.009, 0), bottom, 0.0022, steel, 5))
				for k in 3:
					var a := k * TAU / 3.0
					var out := bottom + Vector3(cos(a) * 0.011, -0.004, sin(a) * 0.011)
					l.add_child(_rod(bottom, out, 0.002, steel, 5))
					l.add_child(_rod(out, out + Vector3(cos(a) * 0.003, 0.014, sin(a) * 0.003), 0.002, steel, 5, 0.0004))
		"padlock":
			# brass padlock on its back: rounded body, steel shackle, keyhole
			var p := Node3D.new()
			p.rotation.x = -PI / 2 + 0.15
			p.position.y = 0.022
			n.add_child(p)
			var body := Build.extrude(_round_rect(0.08, 0.07, 0.014), 0.034, Color(0.86, 0.66, 0.28))
			body.material_override = brass
			p.add_child(body)
			for sx in [-1, 1]:
				p.add_child(_rod(Vector3(sx * 0.025, 0.03, 0), Vector3(sx * 0.025, 0.06, 0), 0.0075, steel, 8))
			_arc(p, Vector3(0, 0.06, 0), Vector3.RIGHT, Vector3.UP, 0.025, 0.0, PI, 7, 0.0075, steel)
			var hole := Build.cylinder_mesh(0.007, 0.002, Color.WHITE, 10)
			hole.material_override = dark
			hole.rotation.x = PI / 2
			hole.position = Vector3(0, 0.004, 0.0175)
			p.add_child(hole)
			var slot := Build.box_mesh(Vector3(0.005, 0.014, 0.002), Color(0.06, 0.05, 0.05))
			slot.position = Vector3(0, -0.006, 0.0175)
			p.add_child(slot)
		"bottle":
			# green glass bottle on its side, corked, a rolled-up message inside
			var b := Node3D.new()
			b.rotation.z = PI / 2
			b.position = Vector3(0.115, 0.038, 0)
			n.add_child(b)
			var glass := Build.mat(Color(0.22, 0.52, 0.32, 0.55), 0.08)
			b.add_child(_lathe(PackedVector2Array([Vector2(0, 0.004), Vector2(0.03, 0.0), Vector2(0.038, 0.006), Vector2(0.038, 0.13), Vector2(0.032, 0.16), Vector2(0.017, 0.19), Vector2(0.013, 0.215), Vector2(0.017, 0.222), Vector2(0.016, 0.232), Vector2(0.012, 0.233)]), 16, glass))
			b.add_child(_rod(Vector3(0, 0.218, 0), Vector3(0, 0.248, 0), 0.0125, Build.mat(Color(0.72, 0.56, 0.36), 0.9), 10, 0.0135))
			var scroll := _rod(Vector3(-0.016, 0.03, 0), Vector3(-0.016, 0.13, 0), 0.014, Build.mat(Color(0.93, 0.87, 0.7), 0.95), 10)
			b.add_child(scroll)
			var twine := Build.torus_mesh(0.013, 0.017, Color(0.75, 0.2, 0.15), 10)
			twine.position = Vector3(-0.016, 0.08, 0)
			b.add_child(twine)
		"boot":
			# a lost green wellington lying on its side
			var rubber := Build.mat(Color(0.18, 0.3, 0.18), 0.5)
			var sole := Build.mat(Color(0.08, 0.07, 0.06), 0.9)
			var bt := Node3D.new()
			bt.rotation = Vector3(0.0, 0.0, PI / 2)
			bt.position = Vector3(0.13, 0.055, 0)
			n.add_child(bt)
			var shaft := Build.cylinder_mesh(0.052, 0.25, Color.WHITE, 16, 0.058)
			shaft.material_override = rubber
			shaft.scale = Vector3(1.0, 1.0, 1.2)
			shaft.position = Vector3(0, 0.17, 0.03)
			bt.add_child(shaft)
			var foot := Build.capsule_mesh(0.048, 0.2, Color.WHITE)
			foot.material_override = rubber
			foot.rotation.x = PI / 2
			foot.scale = Vector3(1.1, 1.0, 0.9)
			foot.position = Vector3(0, 0.05, -0.04)
			bt.add_child(foot)
			var sole_box := Build.box_mesh(Vector3(0.105, 0.018, 0.21), Color.WHITE)
			sole_box.material_override = sole
			sole_box.position = Vector3(0, 0.006, -0.045)
			bt.add_child(sole_box)
			var heel := Build.box_mesh(Vector3(0.09, 0.03, 0.06), Color.WHITE)
			heel.material_override = sole
			heel.position = Vector3(0, 0.012, 0.045)
			bt.add_child(heel)
			var band := Build.cylinder_mesh(0.0585, 0.02, Color(0.75, 0.2, 0.15), 16)
			band.scale = Vector3(1.0, 1.0, 1.2)
			band.position = Vector3(0, 0.27, 0.03)
			bt.add_child(band)
			var rim := Build.torus_mesh(0.05, 0.062, Color.WHITE, 16)
			rim.material_override = rubber
			rim.scale = Vector3(1.0, 1.0, 1.2)
			rim.position = Vector3(0, 0.295, 0.03)
			bt.add_child(rim)
			var opening := Build.cylinder_mesh(0.051, 0.004, Color.WHITE, 16)
			opening.material_override = dark
			opening.scale = Vector3(1.0, 1.0, 1.2)
			opening.position = Vector3(0, 0.29, 0.03)
			bt.add_child(opening)
		"tin":
			# sardine tin, lid rolled back on its key, three fish in oil
			var outline := _round_rect(0.15, 0.09, 0.022)
			var base := Build.extrude(outline, 0.03, Color.WHITE)
			base.material_override = steel
			base.rotation.x = -PI / 2
			base.position.y = 0.015
			n.add_child(base)
			var band := Build.extrude(outline, 0.016, Color(0.8, 0.2, 0.15))
			band.rotation.x = -PI / 2
			band.scale = Vector3(1.015, 1.02, 1.0)
			band.position.y = 0.013
			n.add_child(band)
			var oil := Build.extrude(outline, 0.002, Color(0.62, 0.5, 0.22))
			oil.material_override = Build.mat(Color(0.62, 0.5, 0.22), 0.15)
			oil.rotation.x = -PI / 2
			oil.scale = Vector3(0.92, 0.88, 1.0)
			oil.position.y = 0.03
			n.add_child(oil)
			var fish_m := Build.mat(Color(0.62, 0.66, 0.72), 0.3, 0.5)
			for k in 3:
				var fish := Build.capsule_mesh(0.011, 0.11, Color.WHITE)
				fish.material_override = fish_m
				fish.rotation.z = PI / 2
				fish.scale = Vector3(1.0, 1.0, 0.75)
				fish.position = Vector3(0.0, 0.033, (k - 1) * 0.023)
				n.add_child(fish)
				var stripe := Build.capsule_mesh(0.006, 0.09, Color(0.2, 0.28, 0.35))
				stripe.rotation.z = PI / 2
				stripe.position = Vector3(0.0, 0.04, (k - 1) * 0.023)
				n.add_child(stripe)
			n.add_child(_rod(Vector3(-0.078, 0.042, -0.047), Vector3(-0.078, 0.042, 0.047), 0.013, steel, 12))
			n.add_child(_rod(Vector3(-0.078, 0.042, 0.047), Vector3(-0.078, 0.042, 0.075), 0.003, steel, 6))
			var key_loop := Build.torus_mesh(0.007, 0.012, Color.WHITE, 10)
			key_loop.material_override = steel
			key_loop.rotation.z = PI / 2
			key_loop.position = Vector3(-0.078, 0.042, 0.087)
			n.add_child(key_loop)
		"coins":
			# loose change: coppers, silvers and an old brass one, each with a rim and a head
			var mats := [Build.mat(Color(0.78, 0.45, 0.25), 0.35, 0.85), Build.mat(Color(0.82, 0.82, 0.84), 0.3, 0.9), Build.mat(Color(0.9, 0.72, 0.3), 0.3, 0.9)]
			var spots := [Vector3(0, 0.005, 0), Vector3(0.004, 0.014, 0.004), Vector3(-0.004, 0.023, -0.002), Vector3(0.07, 0.008, 0.03), Vector3(-0.06, 0.01, 0.05), Vector3(0.02, 0.008, -0.07)]
			var tilts := [0.0, 0.06, -0.08, 0.25, -0.3, 0.2]
			for i in 6:
				var cm: Material = mats[i % 3]
				var tilt: float = tilts[i]
				var coin := Node3D.new()
				coin.position = spots[i]
				coin.rotation = Vector3(tilt, i * 1.1, tilt * 0.5)
				n.add_child(coin)
				var face := Build.cylinder_mesh(0.032, 0.007, Color.WHITE, 20)
				face.material_override = cm
				coin.add_child(face)
				var rim := Build.torus_mesh(0.029, 0.034, Color.WHITE, 20)
				rim.material_override = cm
				rim.scale.y = 0.7
				rim.position.y = 0.0015
				coin.add_child(rim)
				var head := Build.sphere_mesh(0.012, Color.WHITE, 10)
				head.material_override = cm
				head.scale = Vector3(0.85, 0.22, 1.0)
				head.position.y = 0.0035
				coin.add_child(head)
		"crab":
			# shore crab: ridged shell, eight jointed legs, two proper pincers
			var shell := Build.mat(Color(0.86, 0.36, 0.16), 0.55)
			var belly := Build.mat(Color(0.98, 0.82, 0.62), 0.7)
			var c := Node3D.new()
			c.position.y = 0.04
			n.add_child(c)
			var cara := Build.sphere_mesh(0.07, Color.WHITE, 16)
			cara.material_override = shell
			cara.scale = Vector3(1.35, 0.5, 1.0)
			c.add_child(cara)
			var under := Build.sphere_mesh(0.066, Color.WHITE, 12)
			under.material_override = belly
			under.scale = Vector3(1.25, 0.35, 0.92)
			under.position.y = -0.01
			c.add_child(under)
			for k in 5:
				var a := PI * 1.2 + k * PI * 0.15
				var bump := Build.sphere_mesh(0.011, Color.WHITE, 6)
				bump.material_override = shell
				bump.position = Vector3(cos(a) * 0.085, 0.012, sin(a) * 0.062)
				c.add_child(bump)
			for sx in [-1.0, 1.0]:
				for j in 4:
					var root := Vector3(sx * 0.07, -0.005, -0.025 + j * 0.022)
					var knee := root + Vector3(sx * 0.05, 0.03, (j - 1.5) * 0.012)
					var foot := knee + Vector3(sx * 0.035, -0.066, (j - 1.5) * 0.02)
					c.add_child(_rod(root, knee, 0.008, shell, 5, 0.007))
					c.add_child(_rod(knee, foot, 0.007, shell, 5, 0.002))
				var sh := Vector3(sx * 0.06, 0.0, -0.05)
				var el := Vector3(sx * 0.09, 0.015, -0.09)
				c.add_child(_rod(sh, el, 0.011, shell, 6, 0.012))
				var palm := Build.sphere_mesh(0.026, Color.WHITE, 10)
				palm.material_override = shell
				palm.scale = Vector3(0.8, 0.7, 1.4)
				palm.rotation.y = sx * 0.4
				palm.position = el + Vector3(-sx * 0.01, 0.005, -0.03)
				c.add_child(palm)
				c.add_child(_rod(el + Vector3(-sx * 0.014, 0.0, -0.05), el + Vector3(-sx * 0.036, -0.002, -0.086), 0.009, shell, 5, 0.002))
				c.add_child(_rod(el + Vector3(-sx * 0.004, 0.013, -0.05), el + Vector3(-sx * 0.022, 0.018, -0.088), 0.008, shell, 5, 0.002))
				c.add_child(_rod(Vector3(sx * 0.018, 0.025, -0.06), Vector3(sx * 0.022, 0.05, -0.065), 0.004, shell, 5))
				var eye := Build.sphere_mesh(0.0075, Color(0.03, 0.03, 0.03), 8)
				eye.position = Vector3(sx * 0.022, 0.054, -0.066)
				c.add_child(eye)
		"duck":
			# classic yellow rubber duck: tail up, orange bill, painted eyes
			var yellow := Build.mat(Color(1.0, 0.84, 0.12), 0.35)
			var orange := Build.mat(Color(1.0, 0.45, 0.08), 0.4)
			var d := Node3D.new()
			d.scale = Vector3.ONE * 0.85
			n.add_child(d)
			var body := Build.sphere_mesh(0.09, Color.WHITE, 16)
			body.material_override = yellow
			body.scale = Vector3(0.95, 0.7, 1.25)
			body.position.y = 0.06
			d.add_child(body)
			var tail := Build.cylinder_mesh(0.04, 0.06, Color.WHITE, 12, 0.0)
			tail.material_override = yellow
			tail.rotation.x = 0.9
			tail.position = Vector3(0, 0.1, 0.1)
			d.add_child(tail)
			var head := Build.sphere_mesh(0.055, Color.WHITE, 16)
			head.material_override = yellow
			head.position = Vector3(0, 0.15, -0.06)
			d.add_child(head)
			var bill := Build.sphere_mesh(0.03, Color.WHITE, 10)
			bill.material_override = orange
			bill.scale = Vector3(1.2, 0.36, 1.3)
			bill.position = Vector3(0, 0.138, -0.115)
			d.add_child(bill)
			var lower := Build.sphere_mesh(0.026, Color.WHITE, 10)
			lower.material_override = orange
			lower.scale = Vector3(1.05, 0.3, 1.2)
			lower.position = Vector3(0, 0.127, -0.108)
			d.add_child(lower)
			for sx in [-1.0, 1.0]:
				var eye := Build.sphere_mesh(0.012, Color(1, 1, 1), 8)
				eye.position = Vector3(sx * 0.03, 0.168, -0.098)
				d.add_child(eye)
				var pupil := Build.sphere_mesh(0.0075, Color(0.02, 0.02, 0.02), 6)
				pupil.position = Vector3(sx * 0.034, 0.17, -0.106)
				d.add_child(pupil)
				var wing := Build.sphere_mesh(0.045, Color.WHITE, 10)
				wing.material_override = Build.mat(Color(0.97, 0.78, 0.1), 0.35)
				wing.scale = Vector3(0.35, 0.6, 1.1)
				wing.rotation.x = 0.25
				wing.position = Vector3(sx * 0.08, 0.075, 0.015)
				d.add_child(wing)
		"teapot":
			# willow-pattern china teapot: lid and knob, curved spout, loop handle
			var china := Build.mat(Color(0.95, 0.95, 0.97), 0.18)
			var blue := Build.mat(Color(0.18, 0.32, 0.7), 0.25)
			n.add_child(_lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.055, 0), Vector2(0.062, 0.006), Vector2(0.085, 0.035), Vector2(0.092, 0.06), Vector2(0.087, 0.085), Vector2(0.07, 0.105), Vector2(0.048, 0.114), Vector2(0, 0.114)]), 24, china))
			var band := Build.cylinder_mesh(0.0935, 0.012, Color.WHITE, 24)
			band.material_override = blue
			band.position.y = 0.06
			n.add_child(band)
			var foot_band := Build.cylinder_mesh(0.063, 0.008, Color.WHITE, 24)
			foot_band.material_override = blue
			foot_band.position.y = 0.004
			n.add_child(foot_band)
			n.add_child(_lathe(PackedVector2Array([Vector2(0.05, 0.112), Vector2(0.053, 0.118), Vector2(0.04, 0.128), Vector2(0.012, 0.134), Vector2(0, 0.134)]), 20, china))
			var lid_rim := Build.torus_mesh(0.046, 0.054, Color.WHITE, 20)
			lid_rim.material_override = blue
			lid_rim.scale.y = 0.6
			lid_rim.position.y = 0.116
			n.add_child(lid_rim)
			var knob := Build.sphere_mesh(0.014, Color.WHITE, 10)
			knob.material_override = blue
			knob.position.y = 0.142
			n.add_child(knob)
			n.add_child(_rod(Vector3(0.078, 0.035, 0), Vector3(0.112, 0.07, 0), 0.022, china, 10, 0.014))
			n.add_child(_rod(Vector3(0.11, 0.068, 0), Vector3(0.136, 0.112, 0), 0.014, china, 10, 0.009))
			_arc(n, Vector3(-0.088, 0.062, 0), Vector3.RIGHT, Vector3.UP, 0.034, PI * 0.5, PI * 1.5, 8, 0.009, china)
		"compass":
			# brass pocket compass, lid flipped open, needle swinging north
			var housing := Build.cylinder_mesh(0.068, 0.028, Color.WHITE, 24)
			housing.material_override = brass
			housing.position.y = 0.014
			n.add_child(housing)
			var rim := Build.torus_mesh(0.058, 0.07, Color.WHITE, 24)
			rim.material_override = brass
			rim.scale.y = 0.6
			rim.position.y = 0.028
			n.add_child(rim)
			var face := Build.cylinder_mesh(0.059, 0.002, Color(0.95, 0.92, 0.82), 24)
			face.position.y = 0.028
			n.add_child(face)
			for k in 16:
				var a := k * TAU / 16.0
				var long := k % 4 == 0
				var tick := Build.box_mesh(Vector3(0.0025, 0.002, 0.012 if long else 0.006), Color(0.15, 0.12, 0.1))
				var rr := 0.05 if long else 0.053
				tick.position = Vector3(sin(a) * rr, 0.0295, -cos(a) * rr)
				tick.rotation.y = -a
				n.add_child(tick)
			var red := Color(0.8, 0.12, 0.1)
			var north := Build.extrude(PackedVector2Array([Vector2(0, 0.042), Vector2(-0.007, 0), Vector2(0.007, 0)]), 0.002, red)
			north.rotation.x = -PI / 2
			north.position.y = 0.031
			n.add_child(north)
			var south := Build.extrude(PackedVector2Array([Vector2(0.007, 0), Vector2(-0.007, 0), Vector2(0, -0.042)]), 0.002, Color(0.92, 0.92, 0.9))
			south.rotation.x = -PI / 2
			south.position.y = 0.031
			n.add_child(south)
			var pin := Build.sphere_mesh(0.004, Color.WHITE, 8)
			pin.material_override = brass
			pin.position.y = 0.033
			n.add_child(pin)
			# a little red N at twelve o'clock
			for seg in [[Vector3(-0.004, 0, -0.04), Vector3(-0.004, 0, -0.028)], [Vector3(0.004, 0, -0.04), Vector3(0.004, 0, -0.028)], [Vector3(-0.004, 0, -0.04), Vector3(0.004, 0, -0.028)]]:
				var s0: Vector3 = seg[0]
				var s1: Vector3 = seg[1]
				n.add_child(_rod(s0 + Vector3(0, 0.0305, 0), s1 + Vector3(0, 0.0305, 0), 0.0012, Build.mat(red, 0.6), 4))
			var lens := Build.cylinder_mesh(0.059, 0.002, Color.WHITE, 24)
			lens.material_override = Build.glass(Color(0.8, 0.9, 1.0, 0.18))
			lens.position.y = 0.034
			n.add_child(lens)
			var hinge := Node3D.new()
			hinge.position = Vector3(0, 0.028, 0.068)
			hinge.rotation.x = 1.85
			n.add_child(hinge)
			var lid := Build.cylinder_mesh(0.068, 0.008, Color.WHITE, 24)
			lid.material_override = brass
			lid.position = Vector3(0, 0.004, -0.068)
			hinge.add_child(lid)
		"watch":
			# gold pocket watch face up: Roman-ish ticks, hands, crown, bow and chain
			n.add_child(_lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.056, 0.006), Vector2(0.057, 0.012), Vector2(0.053, 0.017), Vector2(0, 0.017)]), 24, gold))
			var face := Build.cylinder_mesh(0.047, 0.002, Color(0.97, 0.95, 0.88), 24)
			face.position.y = 0.0175
			n.add_child(face)
			var bezel := Build.torus_mesh(0.046, 0.054, Color.WHITE, 24)
			bezel.material_override = gold
			bezel.scale.y = 0.6
			bezel.position.y = 0.018
			n.add_child(bezel)
			for k in 12:
				var a := k * TAU / 12.0
				var tick := Build.box_mesh(Vector3(0.0025, 0.002, 0.009 if k % 3 == 0 else 0.005), Color(0.1, 0.08, 0.06))
				tick.position = Vector3(sin(a) * 0.039, 0.019, -cos(a) * 0.039)
				tick.rotation.y = -a
				n.add_child(tick)
			for h in [[0.026, 0.0035, 2.1], [0.036, 0.0025, -0.6]]:
				var hand_len: float = h[0]
				var hand_w: float = h[1]
				var pivot := Node3D.new()
				pivot.position.y = 0.0195
				pivot.rotation.y = h[2]
				n.add_child(pivot)
				var hand := Build.box_mesh(Vector3(hand_w, 0.0015, hand_len), Color(0.05, 0.05, 0.08))
				hand.position.z = -hand_len * 0.5
				pivot.add_child(hand)
			n.add_child(_rod(Vector3(0, 0.009, -0.054), Vector3(0, 0.009, -0.064), 0.005, gold, 8))
			n.add_child(_rod(Vector3(0, 0.009, -0.063), Vector3(0, 0.009, -0.072), 0.008, gold, 10))
			var bow := Build.torus_mesh(0.009, 0.014, Color.WHITE, 12)
			bow.material_override = gold
			bow.position = Vector3(0, 0.006, -0.084)
			n.add_child(bow)
			for k in 10:
				var link := Build.torus_mesh(0.0035, 0.0075, Color.WHITE, 8)
				link.material_override = gold
				link.scale = Vector3(1.0, 1.0, 1.4)
				link.position = Vector3(0.045 * (1.0 - cos(k * 0.3)), 0.004 if k % 2 == 0 else 0.007, -0.1 - k * 0.0115)
				link.rotation = Vector3(0.0, k * 0.15, PI / 2 if k % 2 == 1 else 0.0)
				n.add_child(link)
		"ring":
			# gold ring stood up in the mud, a cut stone in a four-claw setting
			var r := Node3D.new()
			r.position.y = 0.046
			r.rotation.z = 0.2
			n.add_child(r)
			var band := Build.torus_mesh(0.039, 0.05, Color.WHITE, 24)
			band.material_override = gold
			band.scale = Vector3(1.0, 1.6, 1.0)
			band.rotation.x = PI / 2
			r.add_child(band)
			var collet := Build.cylinder_mesh(0.011, 0.014, Color.WHITE, 12, 0.016)
			collet.material_override = gold
			collet.position.y = 0.054
			r.add_child(collet)
			for k in 4:
				var a := PI / 4 + k * PI / 2
				r.add_child(_rod(Vector3(cos(a) * 0.012, 0.055, sin(a) * 0.012), Vector3(cos(a) * 0.015, 0.076, sin(a) * 0.015), 0.0022, gold, 5))
			var gem_m := Build.emissive(Color(0.3, 0.8, 0.95), 1.5)
			var pavilion := Build.cylinder_mesh(0.0, 0.014, Color.WHITE, 8, 0.017)
			pavilion.material_override = gem_m
			pavilion.position.y = 0.064
			r.add_child(pavilion)
			var crown_cut := Build.cylinder_mesh(0.017, 0.008, Color.WHITE, 8, 0.01)
			crown_cut.material_override = gem_m
			crown_cut.position.y = 0.075
			r.add_child(crown_cut)
		"doubloon":
			# hand-struck cob: lumpy edge, rim and a cross on the face
			var d := Node3D.new()
			d.scale = Vector3(1.0, 1.0, 0.9)
			d.rotation = Vector3(0.12, 0.0, -0.08)
			d.position.y = 0.008
			n.add_child(d)
			var disc := Build.cylinder_mesh(0.06, 0.012, Color.WHITE, 11)
			disc.material_override = gold
			d.add_child(disc)
			var rim := Build.torus_mesh(0.052, 0.062, Color.WHITE, 11)
			rim.material_override = gold
			rim.scale.y = 0.55
			rim.position.y = 0.004
			d.add_child(rim)
			var deep := Build.mat(Color(0.82, 0.6, 0.18), 0.3, 1.0)
			for a in 2:
				var bar := Build.box_mesh(Vector3(0.068, 0.016, 0.012), Color.WHITE)
				bar.material_override = deep
				bar.rotation.y = a * PI / 2
				bar.position.y = 0.002
				d.add_child(bar)
			for k in 4:
				var a2 := k * PI / 2
				var cap := Build.box_mesh(Vector3(0.006, 0.016, 0.022), Color.WHITE)
				cap.material_override = deep
				cap.rotation.y = a2
				cap.position = Vector3(cos(a2) * 0.034, 0.002, -sin(a2) * 0.034)
				d.add_child(cap)
		"goblet":
			# jewelled gold goblet: stepped foot, knopped stem, deep bowl
			n.add_child(_lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.052, 0.005), Vector2(0.04, 0.011), Vector2(0.014, 0.02), Vector2(0.01, 0.045), Vector2(0.019, 0.055), Vector2(0.01, 0.065), Vector2(0.012, 0.075), Vector2(0.03, 0.085), Vector2(0.048, 0.11), Vector2(0.055, 0.15), Vector2(0.05, 0.152), Vector2(0.044, 0.114), Vector2(0.0, 0.092)]), 24, gold))
			for k in 6:
				var a := k * TAU / 6.0
				var gem := Build.sphere_mesh(0.01, Color.WHITE, 8)
				var gem_col: Color = [Color(0.9, 0.15, 0.25), Color(0.2, 0.5, 1.0), Color(0.2, 0.85, 0.4)][k % 3]
				gem.material_override = Build.emissive(gem_col, 1.2)
				gem.position = Vector3(cos(a) * 0.05, 0.122, sin(a) * 0.05)
				n.add_child(gem)
		"crown":
			# king's crown: ermine trim, jewelled band, pearl-tipped points, velvet cap
			var cr := Node3D.new()
			cr.rotation.z = 0.3
			cr.position.y = 0.012
			n.add_child(cr)
			var fur := Build.torus_mesh(0.072, 0.092, Color(0.97, 0.96, 0.92), 20)
			fur.scale.y = 0.6
			fur.position.y = 0.006
			cr.add_child(fur)
			for k in 8:
				var a := k * TAU / 8.0 + 0.2
				var spot := Build.box_mesh(Vector3(0.006, 0.006, 0.01), Color(0.05, 0.05, 0.05))
				spot.position = Vector3(cos(a) * 0.091, 0.008, sin(a) * 0.091)
				spot.rotation.y = -a
				cr.add_child(spot)
			cr.add_child(_lathe(PackedVector2Array([Vector2(0.075, 0.0), Vector2(0.08, 0.004), Vector2(0.082, 0.055), Vector2(0.078, 0.057), Vector2(0.073, 0.055), Vector2(0.071, 0.004), Vector2(0.075, 0.0)]), 24, gold))
			var velvet := Build.sphere_mesh(0.072, Color(0.6, 0.08, 0.12), 16)
			velvet.scale = Vector3(1.0, 0.75, 1.0)
			velvet.position.y = 0.04
			cr.add_child(velvet)
			var orb := Build.sphere_mesh(0.012, Color.WHITE, 10)
			orb.material_override = gold
			orb.position.y = 0.1
			cr.add_child(orb)
			cr.add_child(_rod(Vector3(0, 0.108, 0), Vector3(0, 0.135, 0), 0.0035, gold, 6))
			cr.add_child(_rod(Vector3(-0.01, 0.124, 0), Vector3(0.01, 0.124, 0), 0.0035, gold, 6))
			var pearl := Build.mat(Color(0.97, 0.95, 0.9), 0.25)
			for k in 8:
				var a2 := k * TAU / 8.0
				var tall := k % 2 == 0
				var h := 0.06 if tall else 0.035
				var spike := Build.cylinder_mesh(0.016, h, Color.WHITE, 6, 0.004)
				spike.material_override = gold
				spike.position = Vector3(cos(a2) * 0.077, 0.055 + h * 0.5, sin(a2) * 0.077)
				cr.add_child(spike)
				var ball := Build.sphere_mesh(0.009 if tall else 0.007, Color.WHITE, 8)
				ball.material_override = pearl
				ball.position = Vector3(cos(a2) * 0.077, 0.057 + h, sin(a2) * 0.077)
				cr.add_child(ball)
				var gem2 := Build.sphere_mesh(0.011, Color.WHITE, 8)
				var gem_col2: Color = [Color(0.9, 0.15, 0.25), Color(0.2, 0.5, 1.0), Color(0.2, 0.85, 0.4)][k % 3]
				gem2.material_override = Build.emissive(gem_col2, 1.5)
				gem2.scale = Vector3(1.0, 1.0, 0.5)
				gem2.position = Vector3(cos(a2 + 0.39) * 0.083, 0.03, sin(a2 + 0.39) * 0.083)
				gem2.rotation.y = -(a2 + 0.39) + PI / 2
				cr.add_child(gem2)
	return n


## A cylinder from a to b in the parent's space (radius r at a, r_end at b).
static func _rod(a: Vector3, b: Vector3, r: float, m: Material, sides: int = 6, r_end: float = -1.0) -> MeshInstance3D:
	var d := b - a
	var mi := Build.cylinder_mesh(r, maxf(d.length(), 0.0005), Color.WHITE, sides, r_end)
	mi.material_override = m
	var y := d.normalized() if d.length() > 0.0001 else Vector3.UP
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := y.cross(ref).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	return mi


## A bent bar along part of a circle (centre, two axes of its plane), with
## round joints so it reads as one smooth bend.
static func _arc(parent: Node3D, centre: Vector3, u: Vector3, v: Vector3, radius: float, a0: float, a1: float, steps: int, r: float, m: Material) -> void:
	var prev := centre + (u * cos(a0) + v * sin(a0)) * radius
	for s in steps:
		var a := lerpf(a0, a1, float(s + 1) / float(steps))
		var p := centre + (u * cos(a) + v * sin(a)) * radius
		parent.add_child(_rod(prev, p, r, m, 8))
		var joint := Build.sphere_mesh(r, Color.WHITE, 8)
		joint.material_override = m
		joint.position = p
		parent.add_child(joint)
		prev = p


## Rounded rectangle outline, counter-clockwise, centred on the origin.
static func _round_rect(w: float, h: float, r: float, steps: int = 3) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [Vector2(w * 0.5 - r, h * 0.5 - r), Vector2(-w * 0.5 + r, h * 0.5 - r), Vector2(-w * 0.5 + r, -h * 0.5 + r), Vector2(w * 0.5 - r, -h * 0.5 + r)]
	for c in 4:
		var centre: Vector2 = corners[c]
		for s in steps + 1:
			var a := c * PI * 0.5 + s * PI * 0.5 / steps
			pts.append(centre + Vector2(cos(a), sin(a)) * r)
	return pts


## Spins a (radius, height) profile, listed bottom to top, round the y axis.
## Smooth where the profile bends gently, creased where it turns sharply.
## Both faces are built, so glass and open rims look right from either side.
static func _lathe(profile: PackedVector2Array, sides: int, m: Material) -> MeshInstance3D:
	var seg_n: Array[Vector2] = []
	for i in profile.size() - 1:
		var t := profile[i + 1] - profile[i]
		t = t.normalized() if t.length() > 0.00001 else Vector2.UP
		seg_n.append(Vector2(t.y, -t.x))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg_n.size():
		var n0 := seg_n[i]
		var n1 := seg_n[i]
		if i > 0 and seg_n[i - 1].dot(seg_n[i]) > 0.5:
			n0 = (seg_n[i - 1] + seg_n[i]).normalized()
		if i < seg_n.size() - 1 and seg_n[i + 1].dot(seg_n[i]) > 0.5:
			n1 = (seg_n[i + 1] + seg_n[i]).normalized()
		var p0 := profile[i]
		var p1 := profile[i + 1]
		for s in sides:
			var a0 := TAU * float(s) / float(sides)
			var a1 := TAU * float(s + 1) / float(sides)
			var c0 := Vector2(cos(a0), sin(a0))
			var c1 := Vector2(cos(a1), sin(a1))
			var v00 := Vector3(c0.x * p0.x, p0.y, c0.y * p0.x)
			var v10 := Vector3(c1.x * p0.x, p0.y, c1.y * p0.x)
			var v01 := Vector3(c0.x * p1.x, p1.y, c0.y * p1.x)
			var v11 := Vector3(c1.x * p1.x, p1.y, c1.y * p1.x)
			var m00 := Vector3(c0.x * n0.x, n0.y, c0.y * n0.x)
			var m10 := Vector3(c1.x * n0.x, n0.y, c1.y * n0.x)
			var m01 := Vector3(c0.x * n1.x, n1.y, c0.y * n1.x)
			var m11 := Vector3(c1.x * n1.x, n1.y, c1.y * n1.x)
			for tri in [[v00, m00, v10, m10, v01, m01], [v10, m10, v11, m11, v01, m01]]:
				for k in 3:
					st.set_normal(tri[k * 2 + 1])
					st.add_vertex(tri[k * 2])
				# and the inside, wound the other way
				for k in [2, 1, 0]:
					var nv: Vector3 = tri[k * 2 + 1]
					st.set_normal(-nv)
					st.add_vertex(tri[k * 2])
	return Build._mi(st.commit(), m)
