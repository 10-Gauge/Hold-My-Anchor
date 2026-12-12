class_name ViewArms
extends Node3D
## Your own sailor's arms and hands, seen first person. A copy of the arms off
## the sailor's model on a loose skeleton, where each hand is put straight on
## the shaft it's holding and the arm follows it back to the shoulder.

const SIDES := ["L", "R"]
## a touch under life size, so stout sailors' arms don't fill the view
const SIZE := 0.8

static var _trimmed := {}  # sailor's arm mesh -> just the arms of it

var _skel: Skeleton3D
var _bone := {}
var _rest := {}
var _grips: Array = []


static func create(body: SailorBody) -> ViewArms:
	var parts := body.arm_parts()
	var src: Skeleton3D = parts["skeleton"]
	var arms := parts["arms"] as MeshInstance3D
	if src == null or arms == null or arms.mesh == null:
		return null
	var v := ViewArms.new()
	v.name = "Arms"
	v._grips = parts["grips"]
	v._skel = Skeleton3D.new()
	v.add_child(v._skel)
	for i in src.get_bone_count():
		var n := src.get_bone_name(i)
		v._skel.add_bone(n)
		v._skel.set_bone_rest(i, src.get_bone_global_rest(i))
		v._bone[n] = i
		v._rest[n] = src.get_bone_global_rest(i)
	var mi := MeshInstance3D.new()
	mi.mesh = _arms_only(arms)
	mi.skin = arms.skin
	v._skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.extra_cull_margin = 4.0
	for s in mi.mesh.get_surface_count():
		var mat := arms.get_active_material(s)
		if mat is BaseMaterial3D:
			mat = mat.duplicate()
			mat.disable_receive_shadows = true  # leaning over a hole we're always in our own shadow
			mi.set_surface_override_material(s, mat)
		elif mat != null:
			mi.set_surface_override_material(s, mat)
	return v


## The arm mesh without the bits that join it to the chest: those would be
## left behind and stretch across the view.
static func _arms_only(arms: MeshInstance3D) -> Mesh:
	if _trimmed.has(arms.mesh):
		return _trimmed[arms.mesh]
	var arm_bone := {}
	for i in arms.skin.get_bind_count():
		var n := str(arms.skin.get_bind_name(i))
		arm_bone[i] = n.begins_with("Arm") or n.begins_with("Fore") or n.begins_with("Hand")
	var out := ArrayMesh.new()
	for s in arms.mesh.get_surface_count():
		var a := arms.mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var count: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var per := bones.size() / count
		var keep := PackedByteArray()
		keep.resize(count)
		for v in count:
			var other := 0.0
			for k in per:
				if not arm_bone.get(bones[v * per + k], false):
					other += weights[v * per + k]
			keep[v] = 1 if other < 0.01 else 0
		var tris: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, tris.size(), 3):
			if keep[tris[t]] and keep[tris[t + 1]] and keep[tris[t + 2]]:
				kept.append_array([tris[t], tris[t + 1], tris[t + 2]])
		a[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_trimmed[arms.mesh] = out
	return out


## Puts one hand (0 left, 1 right) round a shaft running along `up` through
## `at`, with the arm coming from `shoulder`. All in this node's space.
func hold(side: int, at: Vector3, up: Vector3, shoulder: Vector3) -> void:
	var s: String = SIDES[side]
	var grip: Transform3D = _grips[side]
	var hand_rest: Transform3D = _rest["Hand" + s]
	up = up.normalized()
	# spin the hand round the shaft until the wrist points back at the shoulder
	var wrist := grip.affine_inverse().origin
	wrist.y = 0.0
	var want := shoulder - at
	want -= up * want.dot(up)
	if want.length() < 0.01:
		want = Vector3.BACK - up * up.z
	var b := _frame(up, want) * _frame(Vector3.UP, wrist).inverse()
	var hb := (b * grip.basis.inverse()).orthonormalized()
	var hand := Transform3D(hb.scaled(Vector3.ONE * SIZE), at - hb * grip.origin * SIZE)
	var turned := hand.basis * hand_rest.basis.inverse()
	# then the forearm, and the rest of the arm, in a line to the shoulder
	var next := hand.origin
	var away := (shoulder - next).normalized()
	for pair in [["Fore", "Hand"], ["Arm", "Fore"]]:
		var r: Transform3D = _rest[pair[0] + s]
		var to_next: Vector3 = (_rest[pair[1] + s] as Transform3D).origin - r.origin
		var dir := (turned * to_next).normalized()
		var arc := Basis(Quaternion(dir, -away)) if dir.dot(-away) > -0.999 else Basis.IDENTITY
		var tb := arc * turned
		var o := next - tb * to_next
		if pair[0] == "Arm":
			# a long swing pulls the sleeve out so its end's never in view
			var stretch := maxf(1.0, next.distance_to(shoulder) * 1.35 / maxf(next.distance_to(o), 0.01))
			o = next - tb * to_next * stretch
			var along := (r.basis.inverse() * to_next).abs()
			var k := Vector3.ONE
			k[along.max_axis_index()] = stretch
			tb = tb * r.basis * Basis.from_scale(k) * r.basis.inverse()
		_place(pair[0] + s, Transform3D(tb * r.basis, o))
		next = o
		turned = tb
	_place("Hand" + s, hand)


func _place(bone: String, t: Transform3D) -> void:
	var i: int = _bone[bone]
	_skel.set_bone_pose_position(i, t.origin)
	_skel.set_bone_pose_rotation(i, t.basis.get_rotation_quaternion())
	_skel.set_bone_pose_scale(i, t.basis.get_scale())


static func _frame(up: Vector3, toward: Vector3) -> Basis:
	var z := toward.normalized()
	return Basis(up.cross(z).normalized(), up, z)
