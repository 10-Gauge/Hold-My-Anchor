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
## Hats that would perch above the crown get pushed down onto it, and ones
## whose peak would hide the eyes get lifted a little.
const HAT_DROP := {4: 0.034, 1: -0.06, 3: -0.02}
## Hats too small for the crew's heads, and how much bigger to make them.
const HAT_GROW := {4: 1.18}
## How far the lids swing shut on a blink (radians).
const LID_UP := 1.75
const LID_LOW := 0.45
## The surface each of the model's colours gets, by material name. Anything
## not listed is plain.
const SURFACES := {"knit": Build.Pattern.FABRIC, "knit_stripes": Build.Pattern.STRIPES, "cloth": Build.Pattern.FABRIC,
	"wood": Build.Pattern.WOOD, "leather": Build.Pattern.FABRIC}
## Whether the crew get the ink outline at all: off for the softer look.
const INK := false
## Small bits of the face that look better without an ink line round them.
const NO_INK := ["glint", "pupil", "mouth", "teeth", "lips", "blush", "lens"]
## Turn off to fall back to the built sailors.
const ENABLED := true
const SHOVEL_SCALE := 0.9
const SHOVEL_REACH := 0.56
const BLADE_TIP := 0.216
## where gear hangs: below the neck, and behind the spine
const BACK_DROP := 0.2
const BACK_Z := 0.17
## How both hands carry the spade through a shovelful, in front of the belly:
## [time, where the right hand is from between the shoulders (in arm lengths),
## which way the shaft runs to the blade]. Same beat as SailorModel.DIG_KEYS.
const DIG_HOLD := [
	[0.0, Vector3(-0.05, -0.2, -0.58), Vector3(-0.2, -0.62, -0.76)],
	[0.28, Vector3(-0.05, -0.3, -0.56), Vector3(-0.2, -0.72, -0.66)],
	[0.42, Vector3(-0.05, -0.38, -0.53), Vector3(-0.2, -0.6, -0.78)],
	[0.6, Vector3(0.0, -0.4, -0.62), Vector3(-0.45, -0.2, -0.87)],
	[0.72, Vector3(0.0, -0.15, -0.7), Vector3(-0.5, 0.3, -0.8)],
	[1.0, Vector3(-0.05, -0.2, -0.58), Vector3(-0.2, -0.62, -0.76)],
]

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
var _dig_at := 0.0
var _lid := 0.0
var _first_person := false
var _back: Node3D
var _tools := Vector3i(-1, -1, -1)
## hands free: no shovel carried
var empty_handed := false
## the crew's shotgun when it's in their hands: shouldered, both hands on it
var gun: Node3D
## how the gun sits, in its own space: where the butt plate is, where the
## right fist closes on the grip, and where the left hand cradles the fore-end
const GUN_BUTT := Vector3(0.0, -0.02, 0.3)
const GUN_GRIP := Vector3(0.0, -0.06, 0.04)
const GUN_FORE := Vector3(0.0, -0.03, -0.4)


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

	_paint()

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
		hat.position.y -= HAT_DROP.get(_hat, 0.0)
		hat.scale *= HAT_GROW.get(_hat, 1.0)
		_hat_mount.add_child(hat)
	var pet := int(look.get("pet", 0))
	if pet == 1 or pet == 2:
		var bird := Props.custom_model("pet_parrot" if pet == 1 else "pet_gull")
		if bird != null:
			_node("PerchR" if pet == 1 else "PerchL").add_child(bird)
	elif pet == 3:
		var crab := Props.custom_model("pet_crab")
		if crab != null:
			crab.position.y = HAT_TOPS[_hat] * HAT_GROW.get(_hat, 1.0) - HAT_DROP.get(_hat, 0.0) - 0.004
			_hat_mount.add_child(crab)

	_grip_r = _mount_on_bone("GripR", "HandR")
	_grip_l = _mount_on_bone("GripL", "HandL")
	_back = _back_spot()
	_first_person = first_person
	set_tools(Vector3i.ZERO)

	if first_person:
		scale = Vector3.ONE * minf(1.3, 1.43 / (_rest["Neck"] as Transform3D).origin.y)
		# only the shadow of you: the head would fill the view, and looking down
		# to dig, the belly and trousers hid the spade and the hole. The arms and
		# spade are drawn on the camera instead (ShovelView).
		_shadow_only(self)


static func _shadow_only(n: Node) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


## Kits the sailor out with the crew's gear: upgrade levels of the shovel, the
## bag and the rake. Cheap to call when nothing's changed.
func set_tools(tiers: Vector3i) -> void:
	if tiers == _tools:
		return
	if tiers.x != _tools.x:
		if _shovel != null:
			_shovel.queue_free()
		_shovel = Props.held_shovel(tiers.x)
		_shovel.scale = Vector3.ONE * SHOVEL_SCALE
		add_child(_shovel)
		if _first_person:
			_shadow_only(_shovel)
	if tiers.y != _tools.y or tiers.z != _tools.z:
		for c in _back.get_children():
			c.queue_free()
		var bag := Props.worn("bag", tiers.y)
		if bag != null:
			_back.add_child(bag)
		var rake := Props.worn("rake", tiers.z)
		if rake != null:
			_back.add_child(rake)
		if _first_person:
			_shadow_only(_back)
	_tools = tiers


## Between the shoulder blades, +z away from the back, moving with the chest.
func _back_spot() -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_name = "Chest"
	_skel.add_child(at)
	var n := Node3D.new()
	var neck: Vector3 = (_rest["Neck"] as Transform3D).origin
	n.transform = (_rest["Chest"] as Transform3D).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0.0, neck.y - BACK_DROP, BACK_Z))
	at.add_child(n)
	return n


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


## How high the top of the hat is, in the sailor's own space: for the name
## tag and anything else that should float just over the head.
func top_height() -> float:
	var t := Transform3D(Basis.IDENTITY, Vector3(0.0, HAT_TOPS[_hat] * HAT_GROW.get(_hat, 1.0) - HAT_DROP.get(_hat, 0.0), 0.0))
	var n: Node = _hat_mount
	while n != null and n != self:
		var at := n as BoneAttachment3D
		if at != null and n.get_parent() == _skel:
			# not posed yet when the sailor's being built: use the bone's rest
			t = _skel.get_bone_global_rest(_skel.find_bone(at.bone_name)) * t
			n = _skel
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t.origin.y


## Somewhere to stick things that land on the hat.
func hat_top() -> Node3D:
	var n := Node3D.new()
	n.position.y = HAT_TOPS[_hat] * HAT_GROW.get(_hat, 1.0) - HAT_DROP.get(_hat, 0.0)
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

	_back.visible = seat_k < 0.5 and ko_k < 0.3
	_hold_shovel(delta, dig_k, seat_k)
	_hold_gun(seat_k, ko_k)
	_face(m, delta)
	if _first_person and ko_k < 0.5:
		# keep the collar just behind and below the eyes, however far they lean
		var n := _at("Neck") * scale.y
		position = Vector3(-n.x, minf(0.0, 1.43 - n.y), 0.17 - n.z)


func _hold_shovel(delta: float, dig_k: float, seat_k: float) -> void:
	_shovel.visible = seat_k < 0.5 and not empty_handed and not is_instance_valid(gun)
	if not _shovel.visible:
		return
	var i: int = _bone["HandR"]
	var fore := _skel.get_bone_global_pose(_bone["ForeR"]).basis * (_rest["ForeR"] as Transform3D).basis.inverse()
	var blade_dir := (fore * Vector3(0.0, -0.925, -0.38)).normalized()
	# tip the wrist so the fist really closes round the shaft
	var hand := _skel.get_bone_global_pose(i)
	var thumb := (hand.basis * _grip_r.basis.y).normalized()
	var turn := Quaternion(thumb, blade_dir)
	var ang := minf(turn.get_angle(), 0.85)
	if ang > 0.001:
		var world := Basis(turn.get_axis().normalized(), ang) * hand.basis
		var par := _skel.get_bone_global_pose(_bone["ForeR"]).basis
		_skel.set_bone_pose_rotation(i, (par.inverse() * world).get_rotation_quaternion())
	hand = _skel.get_bone_global_pose(i)
	var grip := (hand * _grip_r).origin
	var up := -(hand.basis * _grip_r.basis.y).normalized()

	# both hands on it for a dig
	_dig_w = lerpf(_dig_w, 1.0 if dig_k >= 0.0 else 0.0, 1.0 - exp(-12.0 * delta))
	if dig_k >= 0.0:
		_dig_at = dig_k
	var reach := SHOVEL_REACH
	if up.y > 0.3:
		# short arms: choke up on the handle rather than drag the blade
		reach = minf(reach, maxf((grip.y - 0.02) / up.y - BLADE_TIP, 0.3))
	if _dig_w > 0.01:
		var hold := _dig_hold(_dig_at)
		var arm := _at("ArmR").distance_to(_at("ForeR")) + _at("ForeR").distance_to(grip)
		var across := _at("ArmR") - _at("ArmL")
		var yaw := Basis(Vector3.UP, atan2(-across.z, across.x))
		var along := (yaw * (hold[1] as Vector3)).normalized()
		# going in and out of it, the arms swing wide round the belly
		var wide := yaw.x * arm * 1.6 * _dig_w * (1.0 - _dig_w)
		_reach("R", wide + (_at("ArmR") + _at("ArmL")) * 0.5 + yaw * (hold[0] as Vector3) * arm, along, yaw * Vector3(0.8, 0.25, 0.3), _dig_w)
		grip = (_skel.get_bone_global_pose(i) * _grip_r).origin
		_reach("L", grip - wide * 2.0 + along * HANDS_APART * arm, -along, yaw * Vector3(-0.8, -0.4, 0.3), _dig_w)
		up = up.slerp(-along, _dig_w)
		# slide the shaft through the hands until the blade bites
		var stab := smoothstep(0.08, 0.28, _dig_at) * (1.0 - smoothstep(0.44, 0.6, _dig_at))
		var dig_reach := 0.8
		if up.y > 0.3:
			dig_reach = minf(dig_reach, (grip.y + lerpf(-0.05, 0.14, stab)) / up.y - BLADE_TIP)
			dig_reach = lerpf(dig_reach, clampf((grip.y + 0.14) / up.y - BLADE_TIP, 0.45, 0.88), stab)
		reach = lerpf(reach, dig_reach, _dig_w)
	var x := (Vector3.RIGHT - up * up.x).normalized()
	_shovel.transform = Transform3D(Basis(x, up, x.cross(up)).scaled(Vector3.ONE * SHOVEL_SCALE), grip - up * reach)


## The shotgun to the shoulder: stock in the pocket of the right shoulder,
## right fist on the grip, left hand under the fore-end, pointing where
## they're facing. It kicks back into the shoulder when fired.
func _hold_gun(seat_k: float, ko_k: float) -> void:
	if not is_instance_valid(gun):
		gun = null
		return
	gun.visible = seat_k < 0.5 and ko_k < 0.5
	if not gun.visible:
		return
	var sh_r := _at("ArmR")
	var sh_l := _at("ArmL")
	var across := sh_r - sh_l
	var yaw := Basis(Vector3.UP, atan2(-across.z, across.x))
	var fwd := yaw * Vector3.FORWARD
	var kick := float(gun.get_meta("kick", 0.0))
	var aim := yaw * Basis(Vector3.RIGHT, kick * 0.3)
	var butt := sh_r - across * 0.18 + Vector3(0.0, -0.05, 0.0) - fwd * (0.02 + kick * 0.06)
	gun.transform = Transform3D(aim, butt - aim * GUN_BUTT)
	_reach("R", gun.transform * GUN_GRIP, fwd, yaw * Vector3(0.9, -0.7, 0.2), 1.0)
	_reach("L", gun.transform * GUN_FORE, fwd, yaw * Vector3(-0.5, -0.9, 0.1), 1.0)


## How far down the shaft the left hand is from the right, in arm lengths.
const HANDS_APART := 0.32

func _dig_hold(k: float) -> Array:
	for j in DIG_HOLD.size() - 1:
		var a: Array = DIG_HOLD[j]
		var b: Array = DIG_HOLD[j + 1]
		if k <= float(b[0]):
			var t := smoothstep(float(a[0]), float(b[0]), k)
			return [(a[1] as Vector3).lerp(b[1], t), (a[2] as Vector3).lerp(b[2], t)]
	var last: Array = DIG_HOLD[DIG_HOLD.size() - 1]
	return [last[1], last[2]]


## Two-bone reach: puts a fist on a point with its thumb this way along the
## shaft and the wrist as straight as that allows.
func _reach(side: String, goal: Vector3, thumb: Vector3, pole: Vector3, w: float) -> void:
	var hold: Transform3D = _grip_l if side == "L" else _grip_r
	var s := _at("Arm" + side)
	var e := _at("Fore" + side)
	var h := _at("Hand" + side)
	var a := s.distance_to(e)
	var b := e.distance_to(h)
	# the hand's own idea of thumb and reach, and where those should point
	var own := _frame(hold.basis.y, hold.origin)
	var from := s
	var turned := Basis.IDENTITY
	var elbow := e
	var wrist := h
	for pass_i in 3:
		turned = _frame(thumb, goal - from) * own.inverse()
		var d := goal - turned * hold.origin - s
		var l := clampf(d.length(), absf(a - b) + 0.02, a + b - 0.005)
		var n := d.normalized()
		var out := (pole - n * pole.dot(n)).normalized()
		var ca := clampf((a * a + l * l - b * b) / (2.0 * a * l), -1.0, 1.0)
		elbow = s + (n * ca + out * sqrt(1.0 - ca * ca)) * a
		wrist = s + n * l
		from = elbow
	_aim("Arm" + side, e - s, elbow - s, w)
	e = _at("Fore" + side)
	_aim("Fore" + side, _at("Hand" + side) - e, wrist - e, w)
	var i: int = _bone["Hand" + side]
	var now := _skel.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var par := _skel.get_bone_global_pose(_bone["Fore" + side]).basis.get_rotation_quaternion()
	_skel.set_bone_pose_rotation(i, par.inverse() * now.slerp(turned.get_rotation_quaternion(), w))


static func _frame(y: Vector3, towards: Vector3) -> Basis:
	var up := y.normalized()
	var x := up.cross(towards).normalized()
	return Basis(x, up, x.cross(up))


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
		_turn("LidUp" + s, Basis(Vector3.RIGHT, -LID_UP * _lid + m._pupil_off.y * 0.08))
		_turn("LidLow" + s, Basis(Vector3.RIGHT, LID_LOW * _lid))


## The model only carries flat colours; each one gets the same cel shading and
## ink outline as the rest of the cartoon, with a surface picked by its name.
static var _painted := {}

func _paint() -> void:
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			if not _painted.has(src):
				_painted[src] = _cartoon(src)
			mi.set_surface_override_material(s, _painted[src])


static func _cartoon(src: StandardMaterial3D) -> Material:
	var key := src.resource_name.get_slice(".", 0)
	var c := src.albedo_color
	if key == "lens":
		c.a = 0.3
	var m := Build.cel(Build.mat(c, src.roughness, src.metallic, SURFACES.get(key, Build.Pattern.PLAIN)))
	if (not INK or key in NO_INK) and m is ShaderMaterial:
		m = m.duplicate()
		m.next_pass = null
	return m
