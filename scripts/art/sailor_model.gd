class_name SailorModel
extends Node3D
## A chunky, slightly gross cartoon sailor: pear-shaped body, stubby legs,
## big head, googly eyes, a nose you could hang a coat on. Looks are rolled
## from a seed so every crew member is recognisable from across the mud.
## Feet are at y = 0; eyes sit around y = 1.58.

const SKINS := [Color(0.98, 0.78, 0.64), Color(0.9, 0.64, 0.5), Color(0.7, 0.46, 0.32), Color(0.48, 0.31, 0.22), Color(0.96, 0.7, 0.62)]
const HAIR := [Color(0.32, 0.2, 0.11), Color(0.75, 0.36, 0.14), Color(0.78, 0.78, 0.76), Color(0.14, 0.11, 0.09), Color(0.92, 0.78, 0.42)]
const TROUSERS := [Color(0.2, 0.25, 0.42), Color(0.3, 0.27, 0.22), Color(0.18, 0.2, 0.22)]
const OILSKIN := Color(0.98, 0.78, 0.14)
const BOOT := Color(0.16, 0.14, 0.12)
const GOLD := Color(0.95, 0.76, 0.25)
const INK := Color(0.07, 0.06, 0.06)

var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D

var _belly: Node3D
var _mouth: Node3D
var _eyes: Array[Node3D] = []
var _pupils: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _bobble: Node3D

# springs: [value, velocity]
var _head_roll := Vector2.ZERO
var _head_pitch := Vector2.ZERO
var _belly_s := Vector2.ZERO
var _bobble_s := Vector2.ZERO
var _pupil_off := Vector2.ZERO
var _pupil_vel := Vector2.ZERO
var _pupil_target := Vector2.ZERO
var _last_bob := 0.0
var _last_yaw := 0.0
var _blink_t := 2.0
var _glance_t := 1.0
var _t := 0.0
var _seed := 0
var _peg_leg := false


## peg: 1 forces a peg leg, 0 forbids one, -1 leaves it to chance.
func build(seed_value: int, crew_color: Color, first_person: bool, peg: int = -1) -> void:
	_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var skin: Color = SKINS[rng.randi() % SKINS.size()]
	var hair: Color = HAIR[rng.randi() % HAIR.size()]
	var overalls := rng.randf() < 0.3
	var trousers: Color = OILSKIN if overalls else TROUSERS[rng.randi() % TROUSERS.size()]
	var shirt_pattern := Build.Pattern.STRIPES if rng.randf() < 0.5 else Build.Pattern.FABRIC
	_peg_leg = rng.randf() < 0.12
	if peg >= 0:
		_peg_leg = peg == 1
	var belly_peek := rng.randf() < 0.4 and not overalls

	# --- legs and boots ---
	for sx in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.17, 0.5, 0)
		add_child(hip)
		if _peg_leg and sx > 0:
			var peg_mesh := Build.cylinder_mesh(0.045, 0.5, Color(0.55, 0.38, 0.22), 8, 0.08)
			peg_mesh.position.y = -0.25
			hip.add_child(peg_mesh)
			var stump := Build.sphere_mesh(0.12, trousers, 10)
			stump.position.y = -0.02
			hip.add_child(Build.with_pattern(stump, Build.Pattern.FABRIC))
		else:
			var leg := Build.capsule_mesh(0.115, 0.42, trousers)
			leg.position.y = -0.17
			hip.add_child(Build.with_pattern(leg, Build.Pattern.FABRIC))
			var shaft := Build.cylinder_mesh(0.13, 0.26, BOOT, 12, 0.14)
			shaft.position.y = -0.36
			hip.add_child(shaft)
			var toe := Build.sphere_mesh(0.13, BOOT, 12)
			toe.position = Vector3(0, -0.44, -0.1)
			toe.scale = Vector3(1.0, 0.55, 1.45)
			hip.add_child(toe)
		if sx < 0:
			leg_l = hip
		else:
			leg_r = hip

	# --- torso: a pear in a jumper ---
	torso = Node3D.new()
	torso.position.y = 0.5
	add_child(torso)
	_belly = Node3D.new()
	_belly.position = Vector3(0, 0.32, -0.04)
	torso.add_child(_belly)
	var body := Build.sphere_mesh(0.44, crew_color, 20)
	body.scale = Vector3(1.0, 1.08, 0.92)
	body.position.y = 0.08
	_belly.add_child(Build.with_pattern(body, shirt_pattern))
	# overalls: the oilskin comes right up over the gut
	var gut := Build.sphere_mesh(0.4, trousers if overalls else crew_color, 18)
	gut.position = Vector3(0, -0.06, -0.1)
	_belly.add_child(Build.with_pattern(gut, Build.Pattern.FABRIC if overalls else shirt_pattern))
	if belly_peek:
		# the jumper's a size too small
		var tum := Build.sphere_mesh(0.36, skin, 16)
		tum.position = Vector3(0, -0.2, -0.16)
		tum.scale = Vector3(1.0, 0.55, 1.0)
		_belly.add_child(Build.with_pattern(tum, Build.Pattern.SKIN))
		var button := Build.sphere_mesh(0.025, skin.darkened(0.45), 6)
		button.position = Vector3(0, -0.2, -0.52)
		_belly.add_child(button)
	var hips := Build.sphere_mesh(0.4, trousers, 16)
	hips.position.y = 0.06
	hips.scale = Vector3(1.0, 0.55, 0.9)
	torso.add_child(Build.with_pattern(hips, Build.Pattern.FABRIC))
	var belt := Build.torus_mesh(0.34, 0.43, Color(0.28, 0.17, 0.09), 20)
	belt.position.y = 0.12
	belt.scale = Vector3(1.0, 0.9, 0.92)
	torso.add_child(belt)
	var buckle := Build.box_mesh(Vector3(0.16, 0.12, 0.05), GOLD, 0.3)
	buckle.position = Vector3(0, 0.12, -0.4)
	torso.add_child(buckle)
	if overalls:
		for sx in [-1, 1]:
			var strap := Build.capsule_mesh(0.035, 0.5, trousers)
			strap.position = Vector3(sx * 0.18, 0.55, -0.44)
			strap.rotation.x = 0.45
			torso.add_child(strap)
			var stud := Build.sphere_mesh(0.035, GOLD, 6)
			stud.position = Vector3(sx * 0.18, 0.34, -0.54)
			torso.add_child(stud)

	# --- arms with mitten hands ---
	var tattoo := rng.randf() < 0.5
	for sx in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(sx * 0.44, 0.66, -0.02)
		torso.add_child(shoulder)
		var upper := Build.capsule_mesh(0.105, 0.5, crew_color.darkened(0.08))
		upper.position = Vector3(sx * 0.02, -0.22, 0)
		shoulder.add_child(Build.with_pattern(upper, Build.Pattern.FABRIC))
		var cuff := Build.torus_mesh(0.07, 0.12, crew_color.darkened(0.25), 10)
		cuff.position = Vector3(sx * 0.03, -0.44, 0)
		shoulder.add_child(cuff)
		var hand := Build.sphere_mesh(0.125, skin, 10)
		hand.position = Vector3(sx * 0.04, -0.54, -0.02)
		hand.scale = Vector3(0.9, 1.0, 1.1)
		shoulder.add_child(Build.with_pattern(hand, Build.Pattern.SKIN))
		var thumb := Build.sphere_mesh(0.05, skin, 8)
		thumb.position = Vector3(sx * -0.06, -0.5, -0.09)
		shoulder.add_child(thumb)
		if sx < 0:
			arm_l = shoulder
			if tattoo:
				# a little anchor, obviously
				var t1 := Build.box_mesh(Vector3(0.02, 0.1, 0.02), Color(0.15, 0.25, 0.5))
				t1.position = Vector3(-0.1, -0.3, -0.06)
				shoulder.add_child(t1)
				var t2 := Build.box_mesh(Vector3(0.07, 0.02, 0.02), Color(0.15, 0.25, 0.5))
				t2.position = Vector3(-0.1, -0.34, -0.06)
				shoulder.add_child(t2)
		else:
			arm_r = shoulder
			var shovel := Props.shovel()
			shovel.position = Vector3(0.05, -1.06, -0.24)
			shovel.rotation = Vector3(0.39, 0, 0)
			shovel.scale = Vector3(0.9, 0.9, 0.9)
			shoulder.add_child(shovel)

	# --- the head ---
	head = Node3D.new()
	head.position = Vector3(0, 0.84, -0.02)
	torso.add_child(head)
	var skull := Build.sphere_mesh(0.34, skin, 20)
	skull.position.y = 0.2
	skull.scale = Vector3(1.0, 0.98, 0.95)
	head.add_child(Build.with_pattern(skull, Build.Pattern.SKIN))
	var jowls := Build.sphere_mesh(0.3, skin, 16)
	jowls.position = Vector3(0, 0.06, -0.06)
	jowls.scale = Vector3(1.08, 0.8, 1.0)
	head.add_child(Build.with_pattern(jowls, Build.Pattern.SKIN))

	# ears that stick right out
	var earring_side := -1 if rng.randf() < 0.5 else 1
	var earring := rng.randf() < 0.4
	for sx in [-1, 1]:
		var ear := Build.sphere_mesh(0.1, skin, 10)
		ear.position = Vector3(sx * 0.34, 0.2, 0.02)
		ear.scale = Vector3(0.45, 1.0, 0.8)
		ear.rotation.y = sx * -0.5
		head.add_child(Build.with_pattern(ear, Build.Pattern.SKIN))
		if earring and sx == earring_side:
			var ring := Build.torus_mesh(0.025, 0.05, GOLD, 10)
			ring.position = Vector3(sx * 0.37, 0.08, 0.0)
			ring.rotation.z = PI / 2
			head.add_child(ring)

	# the nose: the star of the show
	var nose_col := skin.lerp(Color(0.95, 0.35, 0.32), rng.randf_range(0.3, 0.65))
	match rng.randi() % 3:
		0:  # potato
			var n := Build.sphere_mesh(rng.randf_range(0.11, 0.15), nose_col, 14)
			n.position = Vector3(0, 0.16, -0.36)
			n.scale = Vector3(1.0, 0.9, 0.95)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
		1:  # long and pointy
			var n := Build.cylinder_mesh(0.07, 0.3, nose_col, 10, 0.015)
			n.rotation.x = -PI / 2 + 0.25
			n.position = Vector3(0, 0.15, -0.44)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
		_:  # bulb with a wart
			var n := Build.sphere_mesh(0.1, nose_col, 12)
			n.position = Vector3(0, 0.13, -0.37)
			n.scale = Vector3(0.9, 1.2, 1.0)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
			var wart := Build.sphere_mesh(0.025, nose_col.darkened(0.2), 6)
			wart.position = Vector3(0.06, 0.18, -0.45)
			head.add_child(wart)

	# googly eyes, never quite the same size
	var patch_side := 0
	if rng.randf() < 0.2:
		patch_side = -1 if rng.randf() < 0.5 else 1
	for sx in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sx * 0.12, 0.3, -0.28)
		head.add_child(pivot)
		if sx == patch_side:
			var patch := Build.cylinder_mesh(0.085, 0.03, INK, 12)
			patch.rotation.x = PI / 2 - 0.3
			patch.position.z = -0.02
			pivot.add_child(patch)
			continue
		var size := rng.randf_range(0.075, 0.105)
		var white := Build.sphere_mesh(size, Color(0.98, 0.97, 0.93), 12)
		pivot.add_child(white)
		var pupil_root := Node3D.new()
		pupil_root.position.z = -size * 0.82
		pivot.add_child(pupil_root)
		var pupil := Build.sphere_mesh(size * 0.48, INK, 8)
		pupil.scale = Vector3(1, 1, 0.5)
		pupil_root.add_child(pupil)
		var glint := Build.sphere_mesh(size * 0.14, Color(1, 1, 1), 6)
		glint.position = Vector3(0.012, 0.015, -size * 0.25)
		pupil_root.add_child(glint)
		_eyes.append(pivot)
		_pupils.append(pupil_root)
	if patch_side != 0:
		var strap := Build.torus_mesh(0.33, 0.35, INK, 20)
		strap.position.y = 0.32
		strap.rotation = Vector3(0.25, 0, patch_side * 0.35)
		head.add_child(strap)

	# brows: bushy, or one heroic unibrow
	if rng.randf() < 0.25:
		var uni := Build.box_mesh(Vector3(0.34, 0.06, 0.07), hair)
		uni.position = Vector3(0, 0.42, -0.3)
		head.add_child(uni)
		_brows.append(uni)
	else:
		for sx in [-1, 1]:
			var brow := Build.capsule_mesh(0.035, 0.18, hair)
			brow.rotation.z = PI / 2 + sx * rng.randf_range(-0.35, 0.25)
			brow.position = Vector3(sx * 0.12, 0.42, -0.3)
			head.add_child(brow)
			_brows.append(brow)

	# mouth (opens when grunting) with a tooth or two
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, 0.02, -0.32)
	head.add_child(_mouth)
	var lips := Build.sphere_mesh(0.08, Color(0.3, 0.08, 0.08), 10)
	lips.scale = Vector3(1.4, 0.45, 0.5)
	_mouth.add_child(lips)
	var tooth := Build.box_mesh(Vector3(0.035, 0.035, 0.02), GOLD if rng.randf() < 0.35 else Color(0.95, 0.92, 0.8), 0.3)
	tooth.position = Vector3(rng.randf_range(-0.04, 0.04), 0.012, -0.03)
	_mouth.add_child(tooth)

	# facial hair
	var beard_style := rng.randi() % 4
	var tache_style := rng.randi() % 3
	if beard_style == 0 or beard_style == 1:
		var bs := rng.randf_range(0.85, 1.25) if beard_style == 0 else 0.7
		for b in [[0.0, -0.1, -0.22, 0.2], [-0.15, -0.02, -0.18, 0.15], [0.15, -0.02, -0.18, 0.15],
				[0.0, -0.24, -0.16, 0.16], [-0.24, 0.08, -0.06, 0.11], [0.24, 0.08, -0.06, 0.11]]:
			var lump := Build.sphere_mesh(b[3] * bs, hair, 9)
			lump.position = Vector3(b[0], b[1] + (1.0 - bs) * 0.1, b[2])
			head.add_child(Build.with_pattern(lump, Build.Pattern.FABRIC))
		_mouth.position.z = -0.4
	elif beard_style == 2:
		# chinstrap
		var strap := Build.torus_mesh(0.24, 0.31, hair, 18)
		strap.position = Vector3(0, 0.02, -0.04)
		strap.rotation.x = PI / 2 - 0.5
		head.add_child(strap)
	if tache_style == 0:
		# walrus
		for sx in [-1, 1]:
			var t := Build.sphere_mesh(0.09, hair, 10)
			t.position = Vector3(sx * 0.08, 0.07, -0.37)
			t.scale = Vector3(1.3, 0.6, 0.7)
			t.rotation.z = sx * 0.4
			head.add_child(Build.with_pattern(t, Build.Pattern.FABRIC))
	elif tache_style == 1:
		# handlebar, waxed and curled
		for sx in [-1, 1]:
			var t := Build.capsule_mesh(0.03, 0.2, hair)
			t.rotation.z = PI / 2 + sx * 0.25
			t.position = Vector3(sx * 0.09, 0.07, -0.37)
			head.add_child(t)
			var curl := Build.torus_mesh(0.015, 0.045, hair, 10)
			curl.position = Vector3(sx * 0.2, 0.12, -0.34)
			curl.rotation.x = PI / 2
			head.add_child(curl)

	# hats
	match rng.randi() % 5:
		0:  # beanie with bobble
			var beanie := Build.sphere_mesh(0.35, crew_color.darkened(0.35), 16)
			beanie.position.y = 0.34
			beanie.scale = Vector3(1, 0.72, 1)
			head.add_child(Build.with_pattern(beanie, Build.Pattern.FABRIC))
			var rim := Build.torus_mesh(0.27, 0.37, crew_color.darkened(0.5), 16)
			rim.position.y = 0.32
			head.add_child(Build.with_pattern(rim, Build.Pattern.FABRIC))
			_bobble = Node3D.new()
			_bobble.position.y = 0.58
			head.add_child(_bobble)
			var bob := Build.sphere_mesh(0.09, Color(0.95, 0.93, 0.88), 10)
			_bobble.add_child(Build.with_pattern(bob, Build.Pattern.FABRIC))
		1:  # battered captain's cap
			var cap := Build.cylinder_mesh(0.33, 0.18, Color(0.14, 0.16, 0.26), 16, 0.37)
			cap.position.y = 0.46
			cap.rotation.z = rng.randf_range(-0.12, 0.12)
			head.add_child(Build.with_pattern(cap, Build.Pattern.FABRIC))
			var band := Build.cylinder_mesh(0.335, 0.05, INK, 16)
			band.position.y = 0.39
			head.add_child(band)
			var peak := Build.box_mesh(Vector3(0.4, 0.03, 0.22), INK, 0.3)
			peak.position = Vector3(0, 0.38, -0.34)
			peak.rotation.x = 0.25
			head.add_child(peak)
			var badge := Build.sphere_mesh(0.045, GOLD, 8)
			badge.position = Vector3(0, 0.46, -0.37)
			head.add_child(badge)
		2:  # sou'wester
			var dome := Build.sphere_mesh(0.36, OILSKIN, 16)
			dome.position.y = 0.34
			dome.scale = Vector3(1, 0.75, 1)
			head.add_child(dome)
			var brim := Build.cylinder_mesh(0.56, 0.03, OILSKIN, 20, 0.4)
			brim.position = Vector3(0, 0.3, 0.04)
			brim.rotation.x = -0.12
			head.add_child(brim)
		3:  # bandana with a knot round the back
			var scarf := Build.sphere_mesh(0.355, Color(0.82, 0.16, 0.14), 16)
			scarf.position.y = 0.3
			scarf.scale = Vector3(1, 0.7, 1)
			head.add_child(Build.with_pattern(scarf, Build.Pattern.FABRIC))
			var knot := Build.sphere_mesh(0.08, Color(0.82, 0.16, 0.14), 8)
			knot.position = Vector3(0, 0.3, 0.36)
			head.add_child(knot)
			for sx in [-1, 1]:
				var tail := Build.box_mesh(Vector3(0.07, 0.2, 0.03), Color(0.82, 0.16, 0.14))
				tail.position = Vector3(sx * 0.05, 0.18, 0.38)
				tail.rotation.z = sx * 0.4
				head.add_child(tail)
		_:  # a bowler hat two sizes too small
			var crown := Build.sphere_mesh(0.17, INK, 12)
			crown.position = Vector3(0.05, 0.6, 0)
			crown.scale = Vector3(1, 0.9, 1)
			head.add_child(crown)
			var brim2 := Build.cylinder_mesh(0.24, 0.03, INK, 16)
			brim2.position = Vector3(0.05, 0.53, 0)
			brim2.rotation.z = 0.2
			head.add_child(brim2)

	if rng.randf() < 0.3:
		var pipe := Build.cylinder_mesh(0.02, 0.22, Color(0.3, 0.2, 0.12), 6)
		pipe.rotation.x = PI / 2
		pipe.position = Vector3(0.1, 0.0, -0.44)
		head.add_child(pipe)
		var bowl := Build.cylinder_mesh(0.05, 0.1, Color(0.3, 0.2, 0.12), 8)
		bowl.position = Vector3(0.1, 0.04, -0.56)
		head.add_child(bowl)

	if first_person:
		# your own head and belly would fill the view; keep their shadows
		_shadow_only(head)
		_shadow_only(_belly)
		for child in torso.get_children():
			if child is GeometryInstance3D:
				(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	_blink_t = rng.randf_range(1.0, 4.0)
	Build.cel_tree(self)


## Keyframes through one shovelful: [time, right arm, left arm, lean, twist, effort]
const DIG_KEYS := [
	[0.0, 0.5, 0.7, -0.1, 0.0, 0.0],
	[0.28, 0.95, 1.15, -0.6, 0.05, 0.6],
	[0.42, 0.8, 1.0, -0.52, 0.0, 1.0],
	[0.6, 1.45, 1.6, -0.2, 0.5, 0.8],
	[0.72, 1.95, 1.85, -0.05, 0.85, 0.5],
	[1.0, 0.5, 0.7, -0.1, 0.0, 0.0],
]


func _dig_pose(k: float) -> Array:
	for i in DIG_KEYS.size() - 1:
		var a: Array = DIG_KEYS[i]
		var b: Array = DIG_KEYS[i + 1]
		if k <= float(b[0]):
			var t := smoothstep(float(a[0]), float(b[0]), k)
			return [lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t), lerpf(a[4], b[4], t), lerpf(a[5], b[5], t)]
	var last: Array = DIG_KEYS[DIG_KEYS.size() - 1]
	return [last[1], last[2], last[3], last[4], last[5]]


func _shadow_only(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_shadow_only(child)


static func _spring(s: Vector2, target: float, stiffness: float, damping: float, delta: float) -> Vector2:
	var vel := s.y + (target - s.x) * stiffness * delta
	vel *= exp(-damping * delta)
	return Vector2(s.x + vel * delta, vel)


## walk: 0..1 how hard we're walking. phase: walk cycle. dig_k: 0..1 through
## a shovel swing, or -1 when not digging. yaw: body heading, for eye wobble.
func animate(delta: float, walk: float, phase: float, dig_k: float, yaw: float) -> void:
	if torso == null:
		return
	_t += delta
	var swing := sin(phase) * 0.75 * walk
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing * (0.6 if _peg_leg else 1.0)

	# waddle: rock side to side, bounce on each step, squash on landing
	var bob := absf(sin(phase)) * 0.08 * walk
	var breathe := sin(_t * 2.1 + _seed) * 0.012
	torso.position.y = 0.5 + bob + breathe
	torso.rotation.z = sin(phase) * 0.16 * walk
	torso.rotation.y = sin(phase) * 0.08 * walk
	var land := (bob - _last_bob) / maxf(delta, 0.0001)
	_last_bob = bob

	_belly_s = _spring(_belly_s, -land * 0.05, 260.0, 9.0, delta)
	var jig := clampf(_belly_s.x, -0.12, 0.12)
	_belly.scale = Vector3(1.0 + jig * 0.5, 1.0 - jig, 1.0 + jig * 0.5)

	# floppy head lags behind the body
	_head_roll = _spring(_head_roll, -torso.rotation.z * 1.3, 120.0, 7.0, delta)
	head.rotation.z = _head_roll.x
	var idle_look := sin(_t * 0.45 + _seed) * 0.35 * (1.0 - walk)

	if dig_k >= 0.0:
		# stab the blade in, lean on it, lift, twist and sling it over to the side
		var pose := _dig_pose(dig_k)
		arm_r.rotation.x = pose[0]
		arm_l.rotation.x = pose[1]
		torso.rotation.x = pose[2]
		torso.rotation.y = pose[3]
		var effort: float = pose[4]
		_head_pitch = _spring(_head_pitch, -pose[2] * 0.4, 140.0, 8.0, delta)
		_mouth.scale = Vector3(1.0, 1.0 + effort * 1.6, 1.0)
		for b in _brows:
			b.position.y = 0.4 - effort * 0.03
	else:
		arm_l.rotation.x = -swing * 0.9
		arm_r.rotation.x = swing * 0.9 - 0.15
		torso.rotation.x = lerpf(torso.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
		_head_pitch = _spring(_head_pitch, 0.0, 140.0, 8.0, delta)
		_mouth.scale = _mouth.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
		var raise := maxf(0.0, sin(_t * 1.3 + _seed * 2.0)) ** 8 * 0.04
		for b in _brows:
			b.position.y = 0.42 + raise
	head.rotation.x = _head_pitch.x
	head.rotation.y = lerpf(head.rotation.y, idle_look, 1.0 - exp(-4.0 * delta))
	arm_l.rotation.z = -0.18 - walk * 0.1
	arm_r.rotation.z = 0.18 + walk * 0.1

	if _bobble != null:
		_bobble_s = _spring(_bobble_s, -land * 0.004 - torso.rotation.z * 0.3, 90.0, 4.0, delta)
		_bobble.rotation.z = _bobble_s.x
		_bobble.position.x = -_bobble_s.x * 0.12

	# googly pupils: rattle around when he moves, glance about when idle
	var turn := wrapf(yaw - _last_yaw, -PI, PI) / maxf(delta, 0.0001)
	_last_yaw = yaw
	_glance_t -= delta
	if _glance_t <= 0.0:
		_glance_t = randf_range(0.6, 2.5)
		_pupil_target = Vector2(randf_range(-0.5, 0.5), randf_range(-0.3, 0.3))
	var kick := Vector2(-turn * 0.02 + _head_roll.y * 0.05, land * 0.01)
	_pupil_vel += ((_pupil_target - _pupil_off) * 160.0 + kick * 60.0) * delta
	_pupil_vel *= exp(-6.0 * delta)
	_pupil_off += _pupil_vel * delta
	_pupil_off = _pupil_off.limit_length(1.0)
	for i in _pupils.size():
		var r := _pupils[i].position.z
		_pupils[i].position.x = _pupil_off.x * absf(r) * 0.55 * (1.0 if i == 0 else 0.9)
		_pupils[i].position.y = _pupil_off.y * absf(r) * 0.55

	# blink
	_blink_t -= delta
	var lid := 1.0
	if _blink_t < 0.12:
		lid = 0.1
	if _blink_t <= 0.0:
		_blink_t = randf_range(1.5, 5.0)
	for e in _eyes:
		e.scale.y = lerpf(e.scale.y, lid, 1.0 - exp(-40.0 * delta))
