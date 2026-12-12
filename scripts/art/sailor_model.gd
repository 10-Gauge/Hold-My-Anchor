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
var knee_l: Node3D
var knee_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D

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
var _sprint_k := 0.0
var _air_k := 0.0
var _seat_k := 0.0
var _ko_k := 0.0
var _was_air := false
var _last_vy := 0.0
var _land_s := Vector2.ZERO
var _bank := 0.0
var _fidget := 0
var _fidget_k := -1.0
var _fidget_wait := 8.0
var _peg_leg := false
var _body: SailorBody
## for the first-person hands
var skin_color := Color(0.9, 0.7, 0.55)
var sleeve_color := Color.WHITE


## Arms to hold things with in first person, or null for the built sailors.
## Height of the top of the sailor's head (hat and all) above the feet.
func top_height() -> float:
	return _body.top_height() if _body != null else 2.05


func first_person_arms() -> ViewArms:
	return ViewArms.create(_body) if _body != null else null


## Shovel, bag and rake upgrade levels, so everyone carries what the crew owns.
func set_tools(tiers: Vector3i) -> void:
	if _body != null:
		_body.set_tools(tiers)


## Puts the crew's shotgun in this sailor's hands, shouldered. False when
## there's no proper body to hold it (the built sailors).
func hold_gun(g: Node3D) -> bool:
	if _body == null:
		return false
	_body.gun = g
	g.set_meta("held", true)
	_body.add_child(g)
	return true


## For folk who aren't here to dig.
func put_shovel_down() -> void:
	if _body != null:
		_body.empty_handed = true


## peg: 1 forces a peg leg, 0 forbids one, -1 leaves it to chance.
## look: what they've put on from the sea chest (see Cosmetics).
func build(seed_value: int, crew_color: Color, first_person: bool, peg: int = -1, look: Dictionary = {}) -> void:
	var want_hat := int(look.get("hat", -1))
	var want_pet := int(look.get("pet", 0))
	var want_face := int(look.get("face", 0))
	_seed = seed_value
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var traits := Crew.face_for_seed(seed_value)
	var skin: Color = SKINS[rng.randi() % SKINS.size()]
	skin_color = skin
	sleeve_color = crew_color.darkened(0.08)
	var hair: Color = HAIR[rng.randi() % HAIR.size()]
	var overalls := rng.randf() < 0.3
	var trousers: Color = OILSKIN if overalls else TROUSERS[rng.randi() % TROUSERS.size()]
	var shirt_pattern := Build.Pattern.STRIPES if rng.randf() < 0.5 else Build.Pattern.FABRIC
	_peg_leg = rng.randf() < 0.12
	if peg >= 0:
		_peg_leg = peg == 1
	var belly_peek := rng.randf() < 0.4 and not overalls
	_body = SailorBody.create(seed_value, _peg_leg, look, first_person)
	if _body != null:
		# a modelled sailor: the joints below only carry the pose
		_peg_leg = _body.peg
		_build_joints()
		add_child(_body)
		_blink_t = rng.randf_range(1.0, 4.0)
		return

	# --- legs and boots (hip and knee joints) ---
	for sx in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.17, 0.5, 0)
		add_child(hip)
		var thigh := Build.capsule_mesh(0.115, 0.3, trousers)
		thigh.position.y = -0.1
		hip.add_child(Build.with_pattern(thigh, Build.Pattern.FABRIC))
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position.y = -0.2
		hip.add_child(knee)
		if _peg_leg and sx > 0:
			var stump := Build.sphere_mesh(0.12, trousers, 10)
			stump.scale = Vector3(1.0, 0.7, 1.0)
			knee.add_child(Build.with_pattern(stump, Build.Pattern.FABRIC))
			var peg_mesh := Build.cylinder_mesh(0.045, 0.3, Color(0.55, 0.38, 0.22), 8, 0.08)
			peg_mesh.position.y = -0.15
			knee.add_child(peg_mesh)
			var ferrule := Build.cylinder_mesh(0.05, 0.04, Color(0.3, 0.28, 0.26), 8)
			ferrule.position.y = -0.29
			knee.add_child(ferrule)
		else:
			var shin := Build.capsule_mesh(0.11, 0.26, trousers)
			shin.position.y = -0.06
			knee.add_child(Build.with_pattern(shin, Build.Pattern.FABRIC))
			var shaft := Build.cylinder_mesh(0.13, 0.26, BOOT, 12, 0.14)
			shaft.position.y = -0.16
			knee.add_child(shaft)
			var toe := Build.sphere_mesh(0.13, BOOT, 12)
			toe.position = Vector3(0, -0.24, -0.1)
			toe.scale = Vector3(1.0, 0.55, 1.45)
			knee.add_child(toe)
		if sx < 0:
			leg_l = hip
			knee_l = knee
		else:
			leg_r = hip
			knee_r = knee

	# --- torso: a pear in a jumper ---
	torso = Node3D.new()
	torso.position.y = 0.5
	add_child(torso)
	_belly = Node3D.new()
	_belly.position = Vector3(0, 0.32, -0.04)
	torso.add_child(_belly)
	var body := Build.sphere_mesh(0.44, crew_color, 20)
	body.scale = Vector3(0.95, 1.14, 0.86)
	body.position.y = 0.08
	_belly.add_child(Build.with_pattern(body, shirt_pattern))
	# overalls: the oilskin comes right up over the gut
	var gut := Build.sphere_mesh(0.37, trousers if overalls else crew_color, 18)
	gut.position = Vector3(0, -0.06, -0.08)
	_belly.add_child(Build.with_pattern(gut, Build.Pattern.FABRIC if overalls else shirt_pattern))
	# the jumper: a ribbed roll collar, a patch pocket and a few buttons
	var neck_roll := Build.torus_mesh(0.15, 0.26, crew_color.darkened(0.18), 18)
	neck_roll.position = Vector3(0, 0.5, 0.0)
	neck_roll.scale = Vector3(1.0, 1.4, 0.95)
	_belly.add_child(Build.with_pattern(neck_roll, Build.Pattern.FABRIC))
	if not overalls:
		var pocket := Build.box_mesh(Vector3(0.13, 0.12, 0.025), crew_color.darkened(0.12))
		pocket.position = Vector3(-0.17, 0.3, -0.325)
		pocket.rotation = Vector3(-0.35, -0.42, 0)
		_belly.add_child(Build.with_pattern(pocket, Build.Pattern.FABRIC))
		var flap := Build.box_mesh(Vector3(0.14, 0.035, 0.03), crew_color.darkened(0.3))
		flap.position = pocket.position + Vector3(0, 0.06, -0.008)
		flap.rotation = pocket.rotation
		_belly.add_child(flap)
		var button_col := Color(0.85, 0.8, 0.7) if crew_color.get_luminance() < 0.5 else Color(0.18, 0.14, 0.12)
		for k in 3:
			var y := 0.38 - k * 0.12
			if belly_peek and y < 0.15:
				break
			var b := Build.cylinder_mesh(0.022, 0.012, button_col, 8)
			b.rotation.x = PI / 2 - 0.4 + k * 0.2
			b.position = Vector3(0, y, -0.31 - k * 0.045)
			_belly.add_child(b)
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
		_add_overall_straps(trousers)

	# --- arms with mitten hands ---
	var tattoo := rng.randf() < 0.5
	for sx in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(sx * 0.44, 0.66, -0.02)
		torso.add_child(shoulder)
		var upper := Build.capsule_mesh(0.105, 0.3, crew_color.darkened(0.08))
		upper.position = Vector3(sx * 0.02, -0.12, 0)
		shoulder.add_child(Build.with_pattern(upper, Build.Pattern.FABRIC))
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(sx * 0.02, -0.25, 0)
		shoulder.add_child(elbow)
		var fore := Build.capsule_mesh(0.1, 0.28, crew_color.darkened(0.08))
		fore.position = Vector3(0, -0.08, 0)
		elbow.add_child(Build.with_pattern(fore, Build.Pattern.FABRIC))
		var cuff := Build.torus_mesh(0.07, 0.12, crew_color.darkened(0.25), 10)
		cuff.position = Vector3(sx * 0.01, -0.19, 0)
		elbow.add_child(cuff)
		var hand := Build.sphere_mesh(0.125, skin, 10)
		hand.position = Vector3(sx * 0.02, -0.29, -0.02)
		hand.scale = Vector3(0.9, 1.0, 1.1)
		elbow.add_child(Build.with_pattern(hand, Build.Pattern.SKIN))
		var thumb := Build.sphere_mesh(0.05, skin, 8)
		thumb.position = Vector3(sx * -0.08, -0.25, -0.09)
		elbow.add_child(thumb)
		if sx < 0:
			arm_l = shoulder
			elbow_l = elbow
			if tattoo:
				# a little anchor, obviously
				var t1 := Build.box_mesh(Vector3(0.02, 0.1, 0.02), Color(0.15, 0.25, 0.5))
				t1.position = Vector3(-0.08, -0.05, -0.06)
				elbow.add_child(t1)
				var t2 := Build.box_mesh(Vector3(0.07, 0.02, 0.02), Color(0.15, 0.25, 0.5))
				t2.position = Vector3(-0.08, -0.09, -0.06)
				elbow.add_child(t2)
		else:
			arm_r = shoulder
			elbow_r = elbow
			var shovel := Props.shovel()
			shovel.position = Vector3(0.03, -0.81, -0.24)
			shovel.rotation = Vector3(0.39, 0, 0)
			shovel.scale = Vector3(0.9, 0.9, 0.9)
			elbow.add_child(shovel)

	# --- the head ---
	head = Node3D.new()
	head.position = Vector3(0, 0.84, -0.02)
	head.scale = Vector3.ONE * 0.9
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
		var ear := Build.sphere_mesh(0.08, skin, 10)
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
	var nose_col := skin.lerp(Color(0.9, 0.42, 0.38), rng.randf_range(0.15, 0.35))
	match rng.randi() % 3:
		0:  # potato
			var n := Build.sphere_mesh(rng.randf_range(0.075, 0.095), nose_col, 14)
			n.position = Vector3(0, 0.16, -0.33)
			n.scale = Vector3(1.0, 0.9, 0.95)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
		1:  # long and pointy
			var n := Build.cylinder_mesh(0.05, 0.17, nose_col, 10, 0.02)
			n.rotation.x = -PI / 2 + 0.35
			n.position = Vector3(0, 0.15, -0.38)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
		_:  # bulb with a wart
			var n := Build.sphere_mesh(0.075, nose_col, 12)
			n.position = Vector3(0, 0.14, -0.335)
			n.scale = Vector3(0.9, 1.2, 1.0)
			head.add_child(Build.with_pattern(n, Build.Pattern.SKIN))
			var wart := Build.sphere_mesh(0.025, nose_col.darkened(0.2), 6)
			wart.position = Vector3(0.045, 0.18, -0.4)
			head.add_child(wart)

	# googly eyes, never quite the same size
	var iris_col: Color = [Color(0.35, 0.22, 0.12), Color(0.25, 0.42, 0.6), Color(0.3, 0.45, 0.3), Color(0.45, 0.35, 0.2)][seed_value % 4]
	var patch_side := 0
	if rng.randf() < 0.2:
		patch_side = -1 if rng.randf() < 0.5 else 1
	if traits.has("patch"):
		patch_side = int(traits["patch"])
	if want_face == 1 and patch_side == 0:
		patch_side = 1
	elif want_face == 2:
		patch_side = 0  # a monocle and a patch would be showing off
	for sx in [-1, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sx * 0.115, 0.29, -0.29)
		head.add_child(pivot)
		var size := rng.randf_range(0.075, 0.105) * 0.66
		if sx == patch_side:
			var patch := Build.cylinder_mesh(0.085, 0.03, INK, 12)
			patch.rotation.x = PI / 2 - 0.3
			patch.position.z = -0.02
			pivot.add_child(patch)
			continue
		var white := Build.sphere_mesh(size, Color(0.98, 0.97, 0.93), 12)
		pivot.add_child(white)
		var pupil_root := Node3D.new()
		pupil_root.position.z = -size * 0.82
		pivot.add_child(pupil_root)
		var iris := Build.sphere_mesh(size * 0.6, iris_col, 10)
		iris.scale = Vector3(1, 1, 0.35)
		pupil_root.add_child(iris)
		var pupil := Build.sphere_mesh(size * 0.32, INK, 8)
		pupil.scale = Vector3(1, 1, 0.5)
		pupil.position.z = -size * 0.08
		pupil_root.add_child(pupil)
		# heavy upper lid, so the eyes look lived-in rather than googly
		var lid := Build.sphere_mesh(size * 1.12, skin.darkened(0.06), 12)
		lid.scale = Vector3(1.05, 0.62, 1.0)
		lid.position = Vector3(0, size * 0.42, -size * 0.05)
		lid.rotation.x = 0.25
		pivot.add_child(Build.with_pattern(lid, Build.Pattern.SKIN))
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
	var brow_k := 1.4 if traits.get("big_brows", false) else 1.0
	if rng.randf() < 0.25 and brow_k == 1.0:
		var uni := Build.box_mesh(Vector3(0.34, 0.06, 0.07), hair)
		uni.position = Vector3(0, 0.38, -0.3)
		head.add_child(uni)
		_brows.append(uni)
	else:
		for sx in [-1, 1]:
			var brow := Build.capsule_mesh(0.035 * brow_k, 0.18 * brow_k, hair)
			brow.rotation.z = PI / 2 + sx * rng.randf_range(-0.35, 0.25)
			brow.position = Vector3(sx * 0.12, 0.38, -0.3)
			head.add_child(brow)
			_brows.append(brow)

	# mouth (opens when grunting) with a tooth or two
	_mouth = Node3D.new()
	_mouth.position = Vector3(0, 0.02, -0.32)
	head.add_child(_mouth)
	var lips := Build.sphere_mesh(0.08, Color(0.3, 0.08, 0.08), 10)
	lips.scale = Vector3(1.4, 0.45, 0.5)
	_mouth.add_child(lips)
	var tooth := Build.box_mesh(Vector3(0.035, 0.035, 0.02), GOLD if rng.randf() < 0.35 or traits.get("gold_tooth", false) else Color(0.95, 0.92, 0.8), 0.3)
	tooth.position = Vector3(rng.randf_range(-0.04, 0.04), 0.012, -0.03)
	_mouth.add_child(tooth)

	# facial hair
	var beard_style := rng.randi() % 4
	var tache_style := rng.randi() % 3
	beard_style = int(traits.get("beard", beard_style))
	tache_style = int(traits.get("tache", tache_style))
	_add_hair(str(traits.get("hair", "")), hair)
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

	var hat_style := rng.randi() % 5
	if want_hat >= 0:
		hat_style = want_hat
	match hat_style:
		0:  # beanie with bobble
			var beanie := Build.dome_mesh(0.315, 0.27, crew_color.darkened(0.35), 16)
			beanie.position.y = 0.38
			beanie.rotation.x = 0.12
			head.add_child(Build.with_pattern(beanie, Build.Pattern.FABRIC))
			var rim := Build.torus_mesh(0.28, 0.34, crew_color.darkened(0.5), 16)
			rim.position.y = 0.4
			rim.rotation.x = 0.12
			head.add_child(Build.with_pattern(rim, Build.Pattern.FABRIC))
			_bobble = Node3D.new()
			_bobble.position = Vector3(0, 0.69, 0.04)
			head.add_child(_bobble)
			var bob := Build.sphere_mesh(0.09, Color(0.95, 0.93, 0.88), 10)
			_bobble.add_child(Build.with_pattern(bob, Build.Pattern.FABRIC))
		1:  # battered captain's cap
			var cap := Build.cylinder_mesh(0.33, 0.18, Color(0.14, 0.16, 0.26), 16, 0.37)
			cap.position.y = 0.46
			cap.rotation.z = float(seed_value % 7 - 3) * 0.04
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
		10:  # bandmaster's cap: tall red drum of a hat, gold braid and a white plume
			var drum := Build.cylinder_mesh(0.33, 0.3, Color(0.62, 0.1, 0.08), 16, 0.36)
			drum.position.y = 0.52
			head.add_child(Build.with_pattern(drum, Build.Pattern.FABRIC))
			for k in 2:
				var braid := Build.cylinder_mesh(0.34 + k * 0.012, 0.035, GOLD, 16)
				braid.position.y = 0.41 + k * 0.2
				head.add_child(braid)
			var peak2 := Build.box_mesh(Vector3(0.4, 0.03, 0.22), INK, 0.3)
			peak2.position = Vector3(0, 0.38, -0.34)
			peak2.rotation.x = 0.25
			head.add_child(peak2)
			var plume := Build.capsule_mesh(0.06, 0.32, Color(0.97, 0.96, 0.93))
			plume.position = Vector3(0, 0.82, -0.12)
			plume.rotation.x = -0.25
			head.add_child(plume)
		2:  # sou'wester
			var dome := Build.dome_mesh(0.325, 0.27, OILSKIN, 16)
			dome.position.y = 0.38
			dome.rotation.x = 0.1
			head.add_child(dome)
			var brim := Build.cylinder_mesh(0.56, 0.03, OILSKIN, 20, 0.4)
			brim.position = Vector3(0, 0.39, 0.04)
			brim.rotation.x = -0.12
			head.add_child(brim)
		3:  # bandana with a knot round the back
			var red := Color(0.82, 0.16, 0.14)
			var scarf := Build.dome_mesh(0.31, 0.23, red, 16)
			scarf.position.y = 0.38
			scarf.rotation.x = 0.14
			head.add_child(Build.with_pattern(scarf, Build.Pattern.FABRIC))
			var knot := Build.sphere_mesh(0.08, red, 8)
			knot.position = Vector3(0, 0.42, 0.31)
			head.add_child(knot)
			for sx in [-1, 1]:
				var tail := Build.box_mesh(Vector3(0.07, 0.2, 0.03), red)
				tail.position = Vector3(sx * 0.05, 0.31, 0.34)
				tail.rotation.z = sx * 0.4
				head.add_child(tail)
		5:  # traffic cone, liberated from the mud
			var cone := Build.cylinder_mesh(0.3, 0.62, Color(0.98, 0.42, 0.1), 16, 0.04)
			cone.position.y = 0.66
			head.add_child(cone)
			for k in 2:
				var stripe := Build.cylinder_mesh(0.235 - k * 0.1, 0.07, Color(0.97, 0.96, 0.92), 16, 0.21 - k * 0.1)
				stripe.position.y = 0.55 + k * 0.2
				head.add_child(stripe)
			var foot := Build.box_mesh(Vector3(0.66, 0.05, 0.66), Color(0.2, 0.2, 0.2))
			foot.position.y = 0.36
			head.add_child(foot)
		6:  # rusty bucket, handle and all
			var pail := Build.cylinder_mesh(0.3, 0.34, Color(0.55, 0.36, 0.22), 16, 0.36)
			pail.material_override = Build.mat(Color(0.55, 0.36, 0.22), 0.8, 0.5, Build.Pattern.RUST)
			pail.position.y = 0.5
			pail.rotation.z = 0.15
			head.add_child(pail)
			var handle := Build.torus_mesh(0.3, 0.32, Color(0.35, 0.33, 0.3), 16)
			handle.position = Vector3(0.0, 0.42, 0)
			handle.rotation = Vector3(PI / 2, 0, 0.15)
			handle.scale = Vector3(1, 1, 0.9)
			head.add_child(handle)
		7:  # tricorn
			var tri := Node3D.new()
			tri.position.y = 0.44
			head.add_child(tri)
			var crown := Build.sphere_mesh(0.3, Color(0.12, 0.1, 0.1), 14)
			crown.scale = Vector3(1, 0.6, 1)
			crown.position.y = 0.04
			tri.add_child(Build.with_pattern(crown, Build.Pattern.FABRIC))
			for k in 3:
				var a := TAU * k / 3.0
				var side := Build.box_mesh(Vector3(0.5, 0.17, 0.05), Color(0.12, 0.1, 0.1))
				side.position = Vector3(sin(a) * 0.28, 0.06, -cos(a) * 0.28)
				side.rotation = Vector3(-0.35, -a, 0)
				tri.add_child(Build.with_pattern(side, Build.Pattern.FABRIC))
				var trim := Build.box_mesh(Vector3(0.5, 0.025, 0.06), GOLD)
				trim.position = side.position + Vector3(0, 0.085, 0)
				trim.rotation = side.rotation
				tri.add_child(trim)
		8:  # admiral's bicorne, worn sideways like a proper admiral
			var bi := Node3D.new()
			bi.position.y = 0.5
			head.add_child(bi)
			var shell := Build.cylinder_mesh(0.36, 0.06, Color(0.08, 0.08, 0.12), 20)
			shell.rotation.z = PI / 2
			shell.scale = Vector3(1, 1, 0.42)
			shell.position.y = 0.12
			bi.add_child(Build.with_pattern(shell, Build.Pattern.FABRIC))
			var edge := Build.torus_mesh(0.34, 0.37, GOLD, 20)
			edge.rotation.z = PI / 2
			edge.scale = Vector3(1, 1, 0.42)
			edge.position.y = 0.12
			bi.add_child(edge)
			var cockade := Build.sphere_mesh(0.07, Color(0.85, 0.15, 0.12), 10)
			cockade.position = Vector3(0, 0.24, -0.06)
			bi.add_child(cockade)
		9:  # old brass diving helmet, face plate open
			var dome := Build.sphere_mesh(0.47, Color(0.78, 0.55, 0.25), 20)
			dome.material_override = Build.mat(Color(0.78, 0.55, 0.25), 0.3, 0.9)
			dome.position.y = 0.26
			dome.scale = Vector3(1, 1.02, 1)
			head.add_child(dome)
			var port := Build.torus_mesh(0.2, 0.26, Color(0.78, 0.55, 0.25), 18)
			port.material_override = Build.mat(Color(0.78, 0.55, 0.25), 0.3, 0.9)
			port.rotation.x = PI / 2
			port.position = Vector3(0, 0.25, -0.43)
			head.add_child(port)
			var collar := Build.cylinder_mesh(0.42, 0.12, Color(0.78, 0.55, 0.25), 18, 0.36)
			collar.material_override = Build.mat(Color(0.78, 0.55, 0.25), 0.3, 0.9)
			collar.position.y = -0.18
			head.add_child(collar)
			for k in 4:
				var bolt := Build.sphere_mesh(0.035, Color(0.6, 0.6, 0.6), 6)
				var a := TAU * (k + 0.5) / 4.0
				bolt.position = Vector3(sin(a) * 0.41, -0.15, cos(a) * 0.41)
				head.add_child(bolt)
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

	_add_face_extra(want_face, skin)
	_add_pet(want_pet, hat_style)

	if first_person:
		# your own head and belly would fill the view; keep their shadows
		_shadow_only(head)
		_shadow_only(_belly)
		# the hands on the spade are drawn on the camera instead (ShovelView)
		_shadow_only(arm_l)
		_shadow_only(arm_r)
		for child in torso.get_children():
			if child is GeometryInstance3D:
				(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	_blink_t = rng.randf_range(1.0, 4.0)
	Build.cel_tree(self)


## Oilskin bib and braces: flat straps hugging the jumper from the bib, over
## the shoulders, down to the back. Parented to the belly so they wobble with it.
## Bare joints for a modelled sailor, in the same places as the built one's.
func _build_joints() -> void:
	var joint := func(parent: Node3D, pos: Vector3) -> Node3D:
		var n := Node3D.new()
		n.position = pos
		parent.add_child(n)
		return n
	leg_l = joint.call(self, Vector3(-0.17, 0.5, 0))
	leg_r = joint.call(self, Vector3(0.17, 0.5, 0))
	knee_l = joint.call(leg_l, Vector3(0, -0.2, 0))
	knee_r = joint.call(leg_r, Vector3(0, -0.2, 0))
	torso = joint.call(self, Vector3(0, 0.5, 0))
	_belly = joint.call(torso, Vector3(0, 0.32, -0.04))
	arm_l = joint.call(torso, Vector3(-0.44, 0.66, -0.02))
	arm_r = joint.call(torso, Vector3(0.44, 0.66, -0.02))
	elbow_l = joint.call(arm_l, Vector3(-0.02, -0.25, 0))
	elbow_r = joint.call(arm_r, Vector3(0.02, -0.25, 0))
	head = joint.call(torso, Vector3(0, 0.84, -0.02))
	_mouth = joint.call(head, Vector3(0, 0.02, -0.32))


## Hangs something round the sailor's neck (made to the built sailor's size).
func wear_round_neck(n: Node3D) -> void:
	if _body == null:
		torso.add_child(n)
		return
	n.scale = Vector3.ONE * 0.95
	n.position = Vector3(0, -0.17, -0.03)
	_body.neck_spot().add_child(n)


## Sticks something to the top of whatever's on the sailor's head.
func wear_on_hat(n: Node3D) -> void:
	if _body == null:
		head.add_child(n)
		return
	n.scale = Vector3.ONE * 0.45
	n.position = Vector3(0.015, 0.0, 0.0)
	_body.hat_top().add_child(n)


func _add_overall_straps(col: Color) -> void:
	# the jumper ellipsoid in belly space
	var c := Vector3(0, 0.08, 0)
	var r := Vector3(0.418, 0.5, 0.378)
	var bib := Build.box_mesh(Vector3(0.34, 0.2, 0.03), col)
	bib.position = Vector3(0, 0.17, -0.372)
	bib.rotation.x = 0.12
	_belly.add_child(Build.with_pattern(bib, Build.Pattern.FABRIC))
	var bib_pocket := Build.box_mesh(Vector3(0.14, 0.09, 0.02), col.darkened(0.15))
	bib_pocket.position = Vector3(0, 0.15, -0.392)
	bib_pocket.rotation.x = 0.12
	_belly.add_child(Build.with_pattern(bib_pocket, Build.Pattern.FABRIC))
	for sx in [-1, 1]:
		var x: float = sx * 0.2
		var k := sqrt(1.0 - (x / r.x) * (x / r.x)) * 1.03
		var a0 := asin(0.17 / (r.y * k))
		var a1 := PI - asin(0.05 / (r.y * k))
		var steps := 9
		var prev := Vector3(x, c.y + r.y * k * sin(a0), -r.z * k * cos(a0))
		for i in steps:
			var a := lerpf(a0, a1, float(i + 1) / steps)
			var cur := Vector3(x, c.y + r.y * k * sin(a), -r.z * k * cos(a))
			var seg := Build.box_mesh(Vector3(0.075, 0.016, prev.distance_to(cur) + 0.012), col)
			var mid := (prev + cur) * 0.5
			var t := Transform3D(Basis.IDENTITY, mid).looking_at(cur, Vector3(0, mid.y - c.y, mid.z).normalized())
			seg.transform = t
			_belly.add_child(seg)
			prev = cur
		var stud := Build.cylinder_mesh(0.025, 0.02, GOLD, 8)
		stud.position = Vector3(x, c.y + 0.17 + 0.01, -r.z * k * cos(a0) - 0.012)
		stud.rotation.x = PI / 2 + 0.12
		_belly.add_child(stud)


## Proper hair for the sailors who've got some (it shows under any hat).
func _add_hair(style: String, col: Color) -> void:
	match style:
		"wild":  # blown sideways by forty years of gales
			for b in [[-0.3, 0.3, 0.05, 0.13], [0.3, 0.3, 0.05, 0.13], [-0.27, 0.16, 0.14, 0.12],
					[0.27, 0.16, 0.14, 0.12], [0.0, 0.3, 0.27, 0.17], [-0.17, 0.2, 0.25, 0.14],
					[0.17, 0.2, 0.25, 0.14], [0.0, 0.1, 0.28, 0.13], [-0.34, 0.42, 0.0, 0.1],
					[0.34, 0.42, 0.0, 0.1], [-0.2, 0.04, 0.2, 0.1], [0.2, 0.04, 0.2, 0.1]]:
				var tuft := Build.sphere_mesh(b[3], col, 9)
				tuft.position = Vector3(b[0], b[1], b[2])
				head.add_child(Build.with_pattern(tuft, Build.Pattern.FABRIC))
		"plait":  # one long rope of a plait, tied off with twine
			var back := Build.sphere_mesh(0.33, col, 14)
			back.position = Vector3(0, 0.27, 0.06)
			back.scale = Vector3(1.04, 0.9, 1.0)
			head.add_child(Build.with_pattern(back, Build.Pattern.FABRIC))
			for k in 6:
				var link := Build.sphere_mesh(0.075 - k * 0.006, col, 8)
				link.position = Vector3(0.0, 0.1 - k * 0.11, 0.33 + k * 0.012)
				link.scale = Vector3(1, 1.3, 0.9)
				head.add_child(Build.with_pattern(link, Build.Pattern.FABRIC))
			var tie := Build.torus_mesh(0.03, 0.055, Color(0.85, 0.75, 0.5), 10)
			tie.position = Vector3(0, -0.5, 0.4)
			head.add_child(tie)
		"bun":  # a messy bun with a pencil stuck through it
			var back := Build.sphere_mesh(0.33, col, 14)
			back.position = Vector3(0, 0.27, 0.06)
			back.scale = Vector3(1.04, 0.9, 1.0)
			head.add_child(Build.with_pattern(back, Build.Pattern.FABRIC))
			var bun := Build.sphere_mesh(0.14, col, 10)
			bun.position = Vector3(0, 0.33, 0.37)
			head.add_child(Build.with_pattern(bun, Build.Pattern.FABRIC))
			var pencil := Build.cylinder_mesh(0.015, 0.34, Color(0.95, 0.75, 0.2), 6)
			pencil.position = Vector3(0, 0.35, 0.38)
			pencil.rotation.z = 1.1
			head.add_child(pencil)
			for sx in [-1, 1]:
				var wisp := Build.capsule_mesh(0.03, 0.2, col)
				wisp.position = Vector3(sx * 0.29, 0.16, -0.06)
				wisp.rotation.z = sx * 0.2
				head.add_child(wisp)


func _add_face_extra(face: int, _skin: Color) -> void:
	match face:
		2:  # monocle on a chain
			var ring := Build.torus_mesh(0.085, 0.105, GOLD, 16)
			ring.material_override = Build.mat(GOLD, 0.25, 0.9)
			ring.rotation.x = PI / 2 - 0.3
			ring.position = Vector3(-0.12, 0.3, -0.38)
			head.add_child(ring)
			var lens := Build.cylinder_mesh(0.085, 0.01, Color(0.8, 0.9, 1.0), 14)
			lens.material_override = Build.glass(Color(0.8, 0.92, 1.0, 0.25))
			lens.rotation.x = PI / 2 - 0.3
			lens.position = Vector3(-0.12, 0.3, -0.385)
			head.add_child(lens)
			var chain := Build.cylinder_mesh(0.008, 0.36, GOLD, 4)
			chain.position = Vector3(-0.2, 0.12, -0.32)
			chain.rotation.z = -0.5
			head.add_child(chain)
		3:  # big gold hoops in both ears and a fresh gold tooth
			for sx in [-1, 1]:
				var hoop := Build.torus_mesh(0.05, 0.085, GOLD, 14)
				hoop.material_override = Build.mat(GOLD, 0.2, 0.95)
				hoop.position = Vector3(sx * 0.38, 0.05, 0.0)
				hoop.rotation.z = PI / 2
				head.add_child(hoop)
			var tooth := Build.box_mesh(Vector3(0.04, 0.04, 0.02), GOLD, 0.2)
			tooth.position = Vector3(-0.035, 0.012, -0.045)
			_mouth.add_child(tooth)


## A shoulder companion (or a crab sat on your hat).
func _add_pet(pet: int, hat_style: int) -> void:
	match pet:
		1:  # parrot on the right shoulder
			var bird := Node3D.new()
			bird.position = Vector3(0.36, 0.86, 0.02)
			torso.add_child(bird)
			var body := Build.sphere_mesh(0.11, Color(0.15, 0.7, 0.25), 12)
			body.scale = Vector3(0.85, 1.25, 0.9)
			body.position.y = 0.12
			bird.add_child(body)
			var bhead := Build.sphere_mesh(0.075, Color(0.95, 0.25, 0.15), 10)
			bhead.position = Vector3(0, 0.27, -0.03)
			bird.add_child(bhead)
			var beak := Build.cylinder_mesh(0.03, 0.08, Color(0.95, 0.8, 0.3), 6, 0.0)
			beak.rotation.x = -PI / 2 - 0.4
			beak.position = Vector3(0, 0.25, -0.11)
			bird.add_child(beak)
			var tail := Build.box_mesh(Vector3(0.07, 0.24, 0.025), Color(0.15, 0.35, 0.85))
			tail.position = Vector3(0, -0.03, 0.09)
			tail.rotation.x = 0.5
			bird.add_child(tail)
			for sx in [-1, 1]:
				var eye := Build.sphere_mesh(0.022, Color(1, 1, 1), 6)
				eye.position = Vector3(sx * 0.05, 0.29, -0.06)
				bird.add_child(eye)
				var dot := Build.sphere_mesh(0.011, INK, 4)
				dot.position = Vector3(sx * 0.06, 0.29, -0.075)
				bird.add_child(dot)
				var wing := Build.sphere_mesh(0.07, Color(0.1, 0.55, 0.2), 8)
				wing.scale = Vector3(0.35, 1.0, 0.9)
				wing.position = Vector3(sx * 0.085, 0.11, 0.02)
				bird.add_child(wing)
		2:  # a gull that's decided you're its mum
			var gull := Node3D.new()
			gull.position = Vector3(-0.36, 0.86, 0.04)
			torso.add_child(gull)
			var body := Build.sphere_mesh(0.12, Color(0.96, 0.96, 0.95), 12)
			body.scale = Vector3(0.9, 0.85, 1.35)
			body.position.y = 0.11
			gull.add_child(body)
			var back := Build.sphere_mesh(0.1, Color(0.62, 0.66, 0.7), 10)
			back.scale = Vector3(1.0, 0.5, 1.4)
			back.position = Vector3(0, 0.17, 0.03)
			gull.add_child(back)
			var ghead := Build.sphere_mesh(0.075, Color(0.97, 0.97, 0.96), 10)
			ghead.position = Vector3(0, 0.25, -0.1)
			gull.add_child(ghead)
			var beak := Build.cylinder_mesh(0.022, 0.11, Color(0.98, 0.78, 0.2), 6, 0.008)
			beak.rotation.x = -PI / 2
			beak.position = Vector3(0, 0.24, -0.21)
			gull.add_child(beak)
			var spot := Build.sphere_mesh(0.012, Color(0.85, 0.15, 0.1), 4)
			spot.position = Vector3(0, 0.225, -0.24)
			gull.add_child(spot)
			for sx in [-1, 1]:
				var eye := Build.sphere_mesh(0.014, INK, 4)
				eye.position = Vector3(sx * 0.055, 0.27, -0.13)
				gull.add_child(eye)
		3:  # a crab sat on top of whatever hat you've got
			var crab := Node3D.new()
			var top := 0.72
			match hat_style:
				1: top = 0.58
				4: top = 0.72
				5: top = 0.98
				6: top = 0.68
				9: top = 0.74
				10: top = 0.7
				_: top = 0.62
			crab.position = Vector3(0, top, 0)
			head.add_child(crab)
			var shell := Build.sphere_mesh(0.12, Color(0.88, 0.3, 0.18), 12)
			shell.scale = Vector3(1.25, 0.55, 1.0)
			crab.add_child(shell)
			for sx in [-1, 1]:
				var claw := Build.sphere_mesh(0.05, Color(0.9, 0.35, 0.2), 8)
				claw.scale = Vector3(1.3, 0.8, 1.0)
				claw.position = Vector3(sx * 0.17, 0.02, -0.08)
				crab.add_child(claw)
				for k in 3:
					var leg := Build.cylinder_mesh(0.012, 0.12, Color(0.85, 0.3, 0.18), 4)
					leg.rotation.z = sx * 1.0
					leg.position = Vector3(sx * 0.14, -0.03, -0.02 + k * 0.05)
					crab.add_child(leg)
				var stalk := Build.cylinder_mesh(0.01, 0.06, Color(0.85, 0.3, 0.18), 4)
				stalk.position = Vector3(sx * 0.04, 0.08, -0.08)
				crab.add_child(stalk)
				var eye := Build.sphere_mesh(0.02, INK, 6)
				eye.position = Vector3(sx * 0.04, 0.115, -0.08)
				crab.add_child(eye)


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
## state (all optional): sprint 0..1, air (bool), vy (vertical speed),
## seated (bool), knocked (bool), pick_k (0..1 through a pick-up, or -1).
func animate(delta: float, walk: float, phase: float, dig_k: float, yaw: float, state: Dictionary = {}) -> void:
	if torso == null:
		return
	_t += delta
	var smooth := func(rate: float) -> float: return 1.0 - exp(-rate * delta)
	var in_air: bool = state.get("air", false)
	var vy: float = state.get("vy", 0.0)
	var pick_k: float = state.get("pick_k", -1.0)
	_sprint_k = lerpf(_sprint_k, float(state.get("sprint", 0.0)) * walk, smooth.call(6.0))
	_air_k = lerpf(_air_k, 1.0 if in_air else 0.0, smooth.call(14.0 if in_air else 22.0))
	_seat_k = lerpf(_seat_k, 1.0 if state.get("seated", false) else 0.0, smooth.call(8.0))
	_ko_k = lerpf(_ko_k, 1.0 if state.get("knocked", false) else 0.0, smooth.call(5.0))
	if _was_air and not in_air:
		# touchdown: knees soak it up, belly keeps going
		_land_s.y += clampf(-_last_vy, 2.0, 12.0) * 0.55
		_belly_s.y -= clampf(-_last_vy, 0.0, 10.0) * 0.25
	_was_air = in_air
	_last_vy = vy
	_land_s = _spring(_land_s, 0.0, 180.0, 11.0, delta)
	var squash := clampf(_land_s.x, -0.05, 0.16)

	var turn := wrapf(yaw - _last_yaw, -PI, PI) / maxf(delta, 0.0001)
	_last_yaw = yaw
	_bank = lerpf(_bank, clampf(-turn * 0.035 * walk, -0.22, 0.22), smooth.call(6.0))

	# --- legs: hip swing with a proper knee lift on the forward swing ---
	var stride := (0.7 + 0.25 * _sprint_k) * walk
	var swing := sin(phase) * stride
	var lift_l := maxf(0.0, cos(phase))
	var lift_r := maxf(0.0, -cos(phase))
	var hip_l := swing
	var hip_r := -swing * (0.6 if _peg_leg else 1.0)
	var kn_l := -(lift_l * (0.95 + 0.5 * _sprint_k) + 0.1) * walk
	var kn_r := -(lift_r * (0.95 + 0.5 * _sprint_k) + 0.1) * walk
	var out_r := 0.0
	if _peg_leg:
		# the peg swings round stiff from the hip instead of bending
		kn_r *= 0.25
		out_r = lift_r * 0.22 * walk
	# idle: lazy weight shift from foot to foot
	var still := 1.0 - walk
	var shift := sin(_t * 0.65 + _seed) * still
	kn_l -= maxf(0.0, -shift) * 0.16
	kn_r -= maxf(0.0, shift) * 0.16
	hip_l += maxf(0.0, -shift) * 0.07
	hip_r += maxf(0.0, shift) * 0.07

	# --- body: waddle, bounce, lean into turns and sprints ---
	var bob := absf(sin(phase)) * (0.08 + 0.04 * _sprint_k) * walk
	if _peg_leg and sin(phase) < 0.0:
		bob *= 0.5  # a dip every time the peg takes his weight
	var breathe := sin(_t * 2.1 + _seed) * 0.012
	var crouch := squash
	var tilt := sin(phase) * 0.16 * walk + _bank + shift * 0.035
	if _peg_leg:
		tilt += 0.05 * walk * (1.0 if sin(phase) < 0.0 else 0.0)
	var lean := -0.24 * _sprint_k + vy * 0.012 * _air_k
	var twist := sin(phase) * (0.08 + 0.06 * _sprint_k) * walk
	torso.position.x = shift * 0.025
	var land := (bob - _last_bob) / maxf(delta, 0.0001)
	_last_bob = bob

	# --- arms: counter-swing, elbows bend more the faster he goes ---
	var arm_amp := 0.9 + 0.55 * _sprint_k
	var al_x := -swing * arm_amp
	var ar_x := swing * arm_amp - 0.15
	var el_l := 0.2 + 0.35 * walk + 0.7 * _sprint_k
	var el_r := 0.15 + 0.25 * walk + 0.5 * _sprint_k
	var al_z := -0.18 - walk * 0.1
	var ar_z := 0.18 + walk * 0.1
	var effort := 0.0

	# idle fidgets: scratch the head, hitch the trousers, have a stretch
	if walk < 0.1 and dig_k < 0.0 and pick_k < 0.0 and _seat_k < 0.5 and _ko_k < 0.5 and _air_k < 0.1:
		_fidget_wait -= delta
	else:
		_fidget_wait = maxf(_fidget_wait, 3.0)
	if _fidget_wait <= 0.0 and _fidget_k < 0.0:
		_fidget_k = 0.0
		_fidget = (_fidget + 1 + _seed) % 3
		_fidget_wait = randf_range(7.0, 14.0)
	if _fidget_k >= 0.0:
		_fidget_k += delta / 1.8
		if _fidget_k >= 1.0 or walk > 0.3:
			_fidget_k = -1.0
		else:
			var env := sin(_fidget_k * PI)
			match _fidget:
				0:  # scratch under the hat
					al_x = lerpf(al_x, 2.5, env)
					el_l = lerpf(el_l, 2.0, env)
					al_z = lerpf(al_z, -0.5, env) + sin(_t * 22.0) * 0.08 * env
				1:  # hoick the trousers up over the gut
					al_x = lerpf(al_x, 0.35, env)
					ar_x = lerpf(ar_x, 0.35, env)
					el_l = lerpf(el_l, 1.3, env)
					el_r = lerpf(el_r, 1.3, env)
					crouch -= 0.04 * sin(_fidget_k * PI * 3.0) * env
				2:  # big stretch and a yawn
					al_x = lerpf(al_x, 2.8, env)
					ar_x = lerpf(ar_x, 2.8, env)
					el_l = lerpf(el_l, 0.4, env)
					el_r = lerpf(el_r, 0.4, env)
					lean += 0.18 * env
					effort = env

	if dig_k >= 0.0:
		# stab the blade in, lean on it, lift, twist and sling it over to the side
		var pose := _dig_pose(dig_k)
		ar_x = pose[0]
		al_x = pose[1]
		lean = pose[2]
		twist = pose[3]
		effort = pose[4]
		el_l = 0.15 + effort * 0.2
		el_r = 0.05
		crouch += effort * 0.05 - pose[2] * 0.04
		al_z = -0.1
		ar_z = 0.12
	elif pick_k >= 0.0:
		# bend down, grab it off the ground, stuff it in the bag on his hip
		var reach := sin(minf(pick_k / 0.55, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.55, 1.0, pick_k))
		var tuck := smoothstep(0.45, 0.8, pick_k) * (1.0 - smoothstep(0.8, 1.0, pick_k))
		lean = lerpf(lean, -0.8, reach)
		crouch += 0.11 * reach
		al_x = lerpf(al_x, 1.05, reach)
		el_l = lerpf(el_l, 0.1, reach)
		al_x = lerpf(al_x, -0.25, tuck)
		el_l = lerpf(el_l, 1.4, tuck)
		al_z = lerpf(al_z, -0.35, tuck)
		ar_x = lerpf(ar_x, 0.25, reach)
		effort = reach * 0.4

	# celebrating: hop on the spot, arms pumping over his head
	var cheer_k: float = state.get("cheer_k", -1.0)
	if cheer_k >= 0.0:
		var env := sin(minf(cheer_k * 4.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.8, 1.0, cheer_k))
		var hop := absf(sin(cheer_k * PI * 5.0))
		crouch -= hop * 0.08 * env
		crouch += (1.0 - hop) * 0.05 * env
		var pump := sin(cheer_k * PI * 10.0) * 0.35
		al_x = lerpf(al_x, 2.9 + pump, env)
		ar_x = lerpf(ar_x, 2.9 - pump, env)
		al_z = lerpf(al_z, -0.35, env)
		ar_z = lerpf(ar_z, 0.35, env)
		el_l = lerpf(el_l, 0.3, env)
		el_r = lerpf(el_r, 0.3, env)
		effort = maxf(effort, env * 0.8)
		lean = lerpf(lean, 0.1, env)

	# up in the air: knees tucked, arms out for balance (or flailing on the way down)
	if _air_k > 0.01:
		var falling := clampf(-vy / 6.0, 0.0, 1.0)
		hip_l = lerpf(hip_l, 0.75, _air_k)
		kn_l = lerpf(kn_l, -1.2, _air_k)
		hip_r = lerpf(hip_r, -0.15 + falling * 0.5, _air_k)
		kn_r = lerpf(kn_r, -0.5 + falling * 0.3, _air_k)
		var flail := sin(_t * 15.0) * 0.35 * falling
		al_x = lerpf(al_x, 0.6 + falling * 1.4 + flail, _air_k)
		ar_x = lerpf(ar_x, 0.6 + falling * 1.4 - flail, _air_k)
		al_z = lerpf(al_z, -0.9, _air_k)
		ar_z = lerpf(ar_z, 0.9, _air_k)
		el_l = lerpf(el_l, 0.5, _air_k)
		el_r = lerpf(el_r, 0.5, _air_k)

	# in the crane cab: sat down, hands on the sticks
	if _seat_k > 0.01:
		var fiddle := sin(_t * 3.1 + _seed) * 0.06
		hip_l = lerpf(hip_l, 1.45, _seat_k)
		hip_r = lerpf(hip_r, 1.45, _seat_k)
		kn_l = lerpf(kn_l, -1.5, _seat_k)
		kn_r = lerpf(kn_r, -1.5 if not _peg_leg else -0.6, _seat_k)
		al_x = lerpf(al_x, 0.8 + fiddle, _seat_k)
		ar_x = lerpf(ar_x, 0.8 - fiddle, _seat_k)
		el_l = lerpf(el_l, 0.75, _seat_k)
		el_r = lerpf(el_r, 0.75, _seat_k)
		al_z = lerpf(al_z, -0.25, _seat_k)
		ar_z = lerpf(ar_z, 0.25, _seat_k)
		lean = lerpf(lean, 0.12, _seat_k)

	# knocked flat: starfished on his back, the odd twitch
	if _ko_k > 0.01:
		var twitch := maxf(0.0, sin(_t * 1.7 + _seed)) ** 16 * 0.4
		al_x = lerpf(al_x, 0.3 + twitch, _ko_k)
		ar_x = lerpf(ar_x, 0.2, _ko_k)
		al_z = lerpf(al_z, -1.35, _ko_k)
		ar_z = lerpf(ar_z, 1.35 + twitch * 0.5, _ko_k)
		el_l = lerpf(el_l, 0.3, _ko_k)
		el_r = lerpf(el_r, 0.3, _ko_k)
		hip_l = lerpf(hip_l, 0.1, _ko_k)
		hip_r = lerpf(hip_r, 0.15, _ko_k)
		kn_l = lerpf(kn_l, -0.35, _ko_k)
		kn_r = lerpf(kn_r, -0.2, _ko_k)
		lean = lerpf(lean, 0.0, _ko_k)
		breathe *= 1.0 - _ko_k

	# knees soak up a crouch so the boots stay planted
	var c := clampf(crouch, -0.12, 0.16)
	var bend := maxf(c, 0.0)  # a negative crouch is a hop: feet leave the ground
	hip_l += bend * 4.0
	hip_r += bend * 4.0
	kn_l -= bend * 8.0
	kn_r -= bend * (3.0 if _peg_leg else 8.0)
	leg_l.position.y = 0.5 - c
	leg_r.position.y = 0.5 - c
	leg_l.rotation = Vector3(hip_l, 0.0, -0.09 * _ko_k)
	leg_r.rotation = Vector3(hip_r, 0.0, out_r + 0.09 * _ko_k)
	knee_l.rotation.x = minf(kn_l, 0.0)
	knee_r.rotation.x = minf(kn_r, 0.0)
	torso.position.y = 0.5 + bob + breathe - c
	torso.rotation.z = tilt
	torso.rotation.y = twist
	torso.rotation.x = lerpf(torso.rotation.x, lean, smooth.call(10.0))
	arm_l.rotation = Vector3(al_x, 0.0, al_z)
	arm_r.rotation = Vector3(ar_x, 0.0, ar_z)
	elbow_l.rotation.x = lerpf(elbow_l.rotation.x, maxf(el_l, 0.0), smooth.call(14.0))
	elbow_r.rotation.x = lerpf(elbow_r.rotation.x, maxf(el_r, 0.0), smooth.call(14.0))

	_belly_s = _spring(_belly_s, -land * 0.05, 260.0, 9.0, delta)
	var jig := clampf(_belly_s.x, -0.12, 0.12)
	_belly.scale = Vector3(1.0 + jig * 0.5, 1.0 - jig, 1.0 + jig * 0.5)

	# floppy head lags behind the body
	_head_roll = _spring(_head_roll, -torso.rotation.z * 1.3, 120.0, 7.0, delta)
	head.rotation.z = _head_roll.x
	var idle_look := sin(_t * 0.45 + _seed) * 0.35 * still * (1.0 - _seat_k)
	var head_target := -torso.rotation.x * 0.4 + squash * 1.5 - _air_k * 0.15
	_head_pitch = _spring(_head_pitch, head_target, 140.0, 8.0, delta)
	head.rotation.x = _head_pitch.x
	head.rotation.y = lerpf(head.rotation.y, idle_look, smooth.call(4.0))
	_mouth.scale = _mouth.scale.lerp(Vector3(1.0, 1.0 + effort * 1.6 + _air_k * 0.8 * clampf(-vy / 6.0, 0.0, 1.0), 1.0), smooth.call(12.0))
	var raise := maxf(0.0, sin(_t * 1.3 + _seed * 2.0)) ** 8 * 0.04
	for b in _brows:
		b.position.y = 0.42 + raise - effort * 0.05 + _air_k * 0.03

	if _bobble != null:
		_bobble_s = _spring(_bobble_s, -land * 0.004 - torso.rotation.z * 0.3 - squash * 0.6, 90.0, 4.0, delta)
		_bobble.rotation.z = _bobble_s.x
		_bobble.position.x = -_bobble_s.x * 0.12

	# googly pupils: rattle around when he moves, glance about when idle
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
	if _body != null:
		_body.follow(self, delta, dig_k, _seat_k, _air_k, _ko_k)
