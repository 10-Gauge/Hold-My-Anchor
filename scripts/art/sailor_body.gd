class_name SailorBody
extends Node3D
## A modelled, skinned sailor. SailorModel still works out every move on its
## plain joints; this copies the pose onto the real skeleton, keeps the boots
## on the ground and puts both hands on the shovel when there's digging to do.

const FILES := {11: "pete", 7: "mags", 23: "bill", 42: "sue", 5: "gus", 31: "ned", 58: "dot", 77: "crumbs"}
const PEGS := ["pete", "sue", "ned"]
const DECKHANDS := ["bill", "mags", "gus", "crumbs", "dot"]
## What each of them wears if nothing's picked from the sea chest.
const OWN_HAT := {"pete": 4, "mags": 3, "bill": 4, "sue": 1, "gus": 1, "ned": 0, "dot": 3, "crumbs": 4}
const HATS := ["beanie", "captain", "souwester", "bandana", "bowler", "cone", "bucket", "tricorn", "bicorne", "diving", "bandmaster"]
## Height of each hat above the brow, for anything that lands on it.
const HAT_TOPS := [0.108, 0.082, 0.1, 0.087, 0.114, 0.465, 0.178, 0.095, 0.14, 0.205, 0.17]
## Turn off to fall back to the built sailors.
const ENABLED := true
const SHOVEL_SCALE := 0.9
const SHOVEL_REACH := 0.56
const BLADE_TIP := 0.216

var peg := false
var who := ""
var _skel: Skeleton3D
var _bone := {}
var _rest := {}
var _parent_inv := {}
var _hat_mount: Node3D
var _hat := 0
var _shovel: Node3D
var _grip_r := Transform3D.IDENTITY
var _grip_l := Transform3D.IDENTITY
var _dig_w := 0.0
var _lid := 0.0
var _first_person := false


static func create(seed_value: int, want_peg: bool, look: Dictionary, first_person: bool) -> SailorBody:
	if not ENABLED:
		return null
	var name_key: String = FILES.get(seed_value, "")
	if name_key.is_empty():
		name_key = "pete" if want_peg else DECKHANDS[absi(seed_value) % DECKHANDS.size()]
	var model := Props.custom_model("sailor_" + name_key)
	if model == null:
		return null
	var b := SailorBody.new()
	b.who = name_key
	b.peg = name_key in PEGS
	b.add_child(model)
	b._dress(look, first_person)
	return b


func _dress(look: Dictionary, first_person: bool) -> void:
	_skel = find_children("*", "Skeleton3D", true, false)[0]
	for i in _skel.get_bone_count():
		var n := _skel.get_bone_name(i)
		_bone[n] = i
		_rest[n] = _skel.get_bone_global_rest(i)
		var p := _skel.get_bone_parent(i)
		_parent_inv[n] = (_skel.get_bone_global_rest(p).basis.inverse() if p >= 0 else Basis.IDENTITY)

	_soften_cloth()

	var face := int(look.get("face", 0))
	_show("Patch", face == 1 or (who == "ned" and face != 2))
	_show("Monocle", face == 2)
	_show("Hoops", face == 3)
	_show("GoldTooth", face == 3 or who == "sue")

	_hat = int(look.get("hat", -1))
	if _hat < 0 or _hat >= HATS.size():
		_hat = OWN_HAT[who]
	_hat_mount = _node("HatMount")
	var hat := Props.custom_model("hat_" + HATS[_hat])
	if hat != null:
		if _hat == 9:
			# brass doesn't stretch to fit
			var k := _hat_mount.transform.basis.get_scale()
			hat.scale = Vector3.ONE * maxf(k.x, k.z) * 1.04 / k
		_hat_mount.add_child(hat)
	var pet := int(look.get("pet", 0))
	if pet == 1 or pet == 2:
		var bird := Props.custom_model("pet_parrot" if pet == 1 else "pet_gull")
		if bird != null:
			_node("PerchR" if pet == 1 else "PerchL").add_child(bird)
	elif pet == 3:
		var crab := Props.custom_model("pet_crab")
		if crab != null:
			crab.position.y = HAT_TOPS[_hat] - 0.004
			_hat_mount.add_child(crab)

	_grip_r = _mount_on_bone("GripR", "HandR")
	_grip_l = _mount_on_bone("GripL", "HandL")
	_shovel = Props.shovel()
	_shovel.scale = Vector3.ONE * SHOVEL_SCALE
	add_child(_shovel)

	_first_person = first_person
	if first_person:
		scale = Vector3.ONE * minf(1.3, 1.43 / (_rest["Neck"] as Transform3D).origin.y)
		# only the shadow of you: the head would fill the view, and looking down
		# to dig, the belly and trousers hid the spade and the hole. The arms and
		# spade are drawn on the camera instead (ShovelView).
		for m in find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## What ViewArms needs to draw this sailor's own arms: the skeleton, the arm
## mesh, and where each hand grips a shaft, in its hand bone's space.
func arm_parts() -> Dictionary:
	return {"skeleton": _skel, "arms": _node("Arms"), "grips": [_grip_l, _grip_r]}


func _node(n: String) -> Node3D:
	return _skel.find_child(n, true, false) as Node3D


func _show(piece: String, on: bool) -> void:
	var n := _node(piece)
	if n != null:
		n.visible = on


func _mount_on_bone(mount: String, _bone_name: String) -> Transform3D:
	# the importer hangs mounts on their bone, so this is already bone space
	var n := _node(mount)
	return Transform3D(n.transform.basis.orthonormalized(), n.transform.origin)


## Somewhere to stick things that land on the hat.
func hat_top() -> Node3D:
	var n := Node3D.new()
	n.position.y = HAT_TOPS[_hat]
	_hat_mount.add_child(n)
	return n


## A spot round the neck, facing forward, that moves with the chest.
func neck_spot() -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_name = "Chest"
	_skel.add_child(at)
	var n := Node3D.new()
	var rest: Transform3D = _rest["Chest"]
	n.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, (_rest["Neck"] as Transform3D).origin)
	at.add_child(n)
	return n


## Turns a bone by r, given about the sailor's own x, y and z.
func _turn(n: String, r: Basis) -> void:
	var b: Basis = _parent_inv[n] * r * (_rest[n] as Transform3D).basis
	_skel.set_bone_pose_rotation(_bone[n], b.get_rotation_quaternion())


func _at(n: String) -> Vector3:
	return _skel.get_bone_global_pose(_bone[n]).origin


func follow(m: SailorModel, delta: float, dig_k: float, seat_k: float, air_k: float, ko_k: float) -> void:
	# spine: the lean and twist are shared out between hips, waist and chest
	var t := m.torso.rotation
	var r_hips := Basis.from_euler(Vector3(t.x * 0.2, t.y * 0.3, t.z * 0.35))
	var r_spine := Basis.from_euler(Vector3(t.x * 0.4, t.y * 0.35, t.z * 0.25))
	var r_chest := Basis.from_euler(Vector3(t.x * 0.4, t.y * 0.35, t.z * 0.25))
	_turn("Hips", r_hips)
	_turn("Spine", r_spine)
	_turn("Chest", r_chest)
	var h := m.head.rotation
	_turn("Neck", Basis.from_euler(h * 0.4))
	_turn("Head", Basis.from_euler(h * 0.6))

	# legs swing from the hip whatever the spine's doing
	var hips_inv := r_hips.inverse()
	var drop := -10.0
	for s in ["L", "R"]:
		var leg: Vector3 = (m.leg_l if s == "L" else m.leg_r).rotation
		var knee: float = (m.knee_l if s == "L" else m.knee_r).rotation.x
		_turn("Thigh" + s, hips_inv * Basis.from_euler(leg))
		_turn("Shin" + s, Basis(Vector3.RIGHT, knee))
		var ankle := clampf(-(leg.x + knee) * 0.75, -0.55, 0.5) * (1.0 - 0.7 * air_k)
		if not (peg and s == "R"):
			_turn("Foot" + s, Basis(Vector3.RIGHT, ankle))
		# how far this boot hangs below the hip, against standing straight
		var hip_p: Vector3 = (_rest["Thigh" + s] as Transform3D).origin
		var knee_p: Vector3 = (_rest["Shin" + s] as Transform3D).origin
		var foot_p: Vector3 = (_rest["Foot" + s] as Transform3D).origin
		var down: float = (hip_p.y - knee_p.y) * cos(leg.x) + (knee_p.y - foot_p.y) * cos(leg.x + knee)
		drop = maxf(drop, down - (hip_p.y - foot_p.y))
	var hop := maxf(m.leg_l.position.y - 0.5, 0.0)
	var hip_rest: Vector3 = (_rest["Hips"] as Transform3D).origin
	var y := lerpf(drop + hop, 0.0, maxf(air_k, ko_k))
	y = lerpf(y, 0.56 - hip_rest.y, seat_k)
	_skel.set_bone_pose_position(_bone["Hips"], hip_rest + Vector3(m.torso.position.x, y, 0.0))
	# flat on their back, not sunk in it
	position.z = -0.32 * ko_k

	# arms: the shoulder blade goes along for part of the ride
	var rest_arm := 1.0 - maxf(maxf(air_k, ko_k), seat_k)
	for s in ["L", "R"]:
		var a: Vector3 = (m.arm_l if s == "L" else m.arm_r).rotation
		a.z -= signf(a.z) * minf(absf(a.z), 0.14) * rest_arm
		var full := Basis.from_euler(a)
		var blade := Basis(Quaternion.IDENTITY.slerp(full.get_rotation_quaternion(), 0.16))
		_turn("Shoulder" + s, blade)
		_turn("Arm" + s, blade.inverse() * full)
		_turn("Fore" + s, Basis(Vector3.RIGHT, (m.elbow_l if s == "L" else m.elbow_r).rotation.x))
		_turn("Hand" + s, Basis.IDENTITY)

	_hold_shovel(delta, dig_k, seat_k)
	_face(m, delta)
	if _first_person and ko_k < 0.5:
		# keep the collar just behind and below the eyes, however far they lean
		var n := _at("Neck") * scale.y
		position = Vector3(-n.x, minf(0.0, 1.43 - n.y), 0.17 - n.z)


func _hold_shovel(delta: float, dig_k: float, seat_k: float) -> void:
	_shovel.visible = seat_k < 0.5
	if not _shovel.visible:
		return
	var i: int = _bone["HandR"]
	var fore := _skel.get_bone_global_pose(_bone["ForeR"]).basis * (_rest["ForeR"] as Transform3D).basis.inverse()
	var blade_dir := (fore * Vector3(0.0, -0.925, -0.38)).normalized()
	# the stab: blade down into the mud, then up again with the load
	var stab := 0.0
	if dig_k >= 0.0:
		stab = smoothstep(0.08, 0.28, dig_k) * (1.0 - smoothstep(0.44, 0.6, dig_k))
		blade_dir = blade_dir.slerp(Vector3(0.0, -0.88, -0.47).normalized(), stab)
	# tip the wrist so the fist really closes round the shaft
	var hand := _skel.get_bone_global_pose(i)
	var thumb := (hand.basis * _grip_r.basis.y).normalized()
	var turn := Quaternion(thumb, blade_dir)
	var ang := minf(turn.get_angle(), lerpf(0.85, 1.4, stab))
	if ang > 0.001:
		var world := Basis(turn.get_axis().normalized(), ang) * hand.basis
		var par := _skel.get_bone_global_pose(_bone["ForeR"]).basis
		_skel.set_bone_pose_rotation(i, (par.inverse() * world).get_rotation_quaternion())
	hand = _skel.get_bone_global_pose(i)
	var grip := hand * _grip_r
	var up := -grip.basis.y.normalized()
	var x := (Vector3.RIGHT - up * up.x).normalized()
	var reach := SHOVEL_REACH
	if up.y > 0.3:
		# short arms: choke up on the handle rather than drag the blade
		reach = minf(reach, maxf((grip.origin.y - 0.02) / up.y - BLADE_TIP, 0.3))
	if stab > 0.0 and up.y > 0.3:
		# slide the shaft through the hand until the blade bites
		reach = lerpf(reach, clampf((grip.origin.y + 0.1) / up.y - BLADE_TIP, 0.5, 0.82), stab)
	_shovel.transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * SHOVEL_SCALE), grip.origin - up * reach)

	# the left hand comes over to the top of the handle for a dig
	_dig_w = lerpf(_dig_w, 1.0 if dig_k >= 0.0 else 0.0, 1.0 - exp(-12.0 * delta))
	if _dig_w > 0.01:
		_reach_left(grip.origin + up * (SHOVEL_REACH + 0.36 - reach), up, _dig_w)


## Two-bone reach: puts the left palm on a point, elbow out and down.
func _reach_left(goal: Vector3, along: Vector3, w: float) -> void:
	var s := _at("ArmL")
	var e := _at("ForeL")
	var g := _skel.get_bone_global_pose(_bone["HandL"]) * _grip_l.origin
	var a := s.distance_to(e)
	var b := e.distance_to(g)
	var d := goal - s
	var l := clampf(d.length(), absf(a - b) + 0.02, a + b - 0.01)
	var n := d.normalized()
	var pole := Vector3(-0.7, -0.6, 0.35)
	pole = (pole - n * pole.dot(n)).normalized()
	var ca := clampf((a * a + l * l - b * b) / (2.0 * a * l), -1.0, 1.0)
	var elbow := s + (n * ca + pole * sqrt(1.0 - ca * ca)) * a
	_aim("ArmL", e - s, elbow - s, w)
	e = _at("ForeL")
	g = _skel.get_bone_global_pose(_bone["HandL"]) * _grip_l.origin
	_aim("ForeL", g - e, goal - e, w)
	var thumb := _skel.get_bone_global_pose(_bone["HandL"]).basis * _grip_l.basis.y
	_aim("HandL", thumb, along if thumb.dot(along) > 0.0 else -along, w * 0.6)


func _aim(n: String, from: Vector3, to: Vector3, w: float) -> void:
	var i: int = _bone[n]
	var q := Quaternion(from.normalized(), to.normalized())
	var world := Basis(Quaternion.IDENTITY.slerp(q, w)) * _skel.get_bone_global_pose(i).basis
	var par := _skel.get_bone_global_pose(_skel.get_bone_parent(i)).basis
	_skel.set_bone_pose_rotation(i, (par.inverse() * world).get_rotation_quaternion())


func _face(m: SailorModel, delta: float) -> void:
	_turn("Jaw", Basis(Vector3.RIGHT, -clampf((m._mouth.scale.y - 1.0) * 0.17, 0.0, 0.4)))
	var look := Basis.from_euler(Vector3(m._pupil_off.y * 0.2, -m._pupil_off.x * 0.4, 0.0))
	_lid = lerpf(_lid, 1.0 if m._blink_t < 0.12 else 0.0, 1.0 - exp(-40.0 * delta))
	for s in ["L", "R"]:
		_turn("Eye" + s, look)
		_turn("LidUp" + s, Basis(Vector3.RIGHT, -0.5 * _lid + m._pupil_off.y * 0.08))
		_turn("LidLow" + s, Basis(Vector3.RIGHT, 0.12 * _lid))


## The baked cloth bumps turn into a speckle at any distance; flat-shaded
## fabric reads much better on these chunky lads. Shared materials are only
## touched once.
static var _softened := {}

func _soften_cloth() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null or _softened.has(mat):
				continue
			_softened[mat] = true
			if mat.normal_enabled:
				mat.normal_enabled = false
				mat.normal_texture = null
			if mat.albedo_texture != null:
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
