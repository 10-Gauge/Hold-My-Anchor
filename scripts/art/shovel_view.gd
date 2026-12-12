class_name ShovelView
extends Node3D
## The spade in your own hands, seen first person. Lives on the camera.
##
## One shovelful: lift the blade, drive it down into the mud exactly where
## you're looking, lean back on the handle to pry the clod loose, heave it up
## and fling it off over your left shoulder. The hands stay on the shaft the
## whole way and the arms follow them back to the shoulders.

const SWING_TIME := 0.8
## when the blade bites and when the clod leaves it, as fractions of a swing
const BITE_AT := 0.3
const TOSS_AT := 0.72
const SPADE := "res://models/polyhaven/rusted_spade_01/rusted_spade_01.gltf"
const LENGTH := 1.34
## from this upgrade level it's a water jet lance, not a spade
const JET_TIER := 3
const GRIP_L := 0.6
const GRIP_R := 1.1

## Keys through one swing: [time, blade tip (or "aim" / "pry"), where the
## top hand is, roll of the blade]. Camera space: x right, y up, -z ahead.
## The handle runs across the body to the right hip, so the lower hand closes
## round it crosswise with the forearm coming in from the side, not along it.
const KEYS := [
	[0.0, Vector3(0.12, -0.5, -1.0), Vector3(0.34, -0.72, 0.05), 0.0],
	[0.18, Vector3(0.05, -0.12, -0.95), Vector3(0.3, -0.8, -0.05), -0.1],
	[0.3, "aim", Vector3(0.3, -0.78, -0.15), 0.0],
	[0.44, "pry", Vector3(0.3, -0.95, -0.12), 0.05],
	[0.6, Vector3(-0.16, -0.03, -1.09), Vector3(0.23, -0.53, -0.19), 0.1],
	[0.72, Vector3(-0.45, -0.1, -0.85), Vector3(0.2, -0.6, -0.1), 1.1],
	[0.82, Vector3(-0.05, -0.4, -1.0), Vector3(0.3, -0.7, -0.05), 0.5],
	[1.0, Vector3(0.12, -0.5, -1.0), Vector3(0.34, -0.72, 0.05), 0.0],
]

## radius and place of each lump in the clod on the blade
const CLOD_LUMPS := [
	[0.075, Vector3(0.0, 0.1, 0.03)],
	[0.06, Vector3(-0.05, 0.122, 0.04)],
	[0.055, Vector3(0.05, 0.144, 0.02)],
	[0.045, Vector3(-0.02, 0.166, 0.05)],
	[0.04, Vector3(0.03, 0.188, 0.03)],
]

signal bit
signal tossed

var _k := -1.0
var _aim := Vector3(0.1, -1.1, -1.3)
var _spade: Node3D
var _blade: Node3D
var _tier := 0
var _clod: Node3D
var _hands: Array[Node3D] = []
var _sleeves: Array[Node3D] = []
var _arms: ViewArms
var _t := 0.0
var _walk := 0.0
var _phase := 0.0
var _sprint := 0.0
var _lag := Vector2.ZERO
var _last_basis := Basis.IDENTITY
var _kick := 0.0


func build(skin: Color, sleeve: Color, arms: ViewArms = null) -> void:
	_arms = arms
	if _arms != null:
		add_child(_arms)
	_spade = Node3D.new()
	_spade.name = "Spade"
	add_child(_spade)
	_fit_blade()

	# a wet clod that rides the blade from the pry to the toss
	_clod = Node3D.new()
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color(0.5, 0.38, 0.27)
	mud.roughness = 0.9
	mud.disable_receive_shadows = true  # our own shadow turned it black
	var tex := Build.texture("mud", "albedo")
	if tex != null:
		mud.albedo_texture = tex
		mud.albedo_color = Color(0.95, 0.82, 0.7)
		mud.uv1_triplanar = true
		mud.uv1_scale = Vector3.ONE * 2.0
	for e in CLOD_LUMPS:
		var lump := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 10
		sm.rings = 6
		lump.mesh = sm
		lump.material_override = mud
		var r: float = e[0]
		lump.scale = Vector3(r * 1.25, r * 0.6, r * 0.95)
		lump.position = e[1]
		_clod.add_child(lump)
	_clod.visible = false
	_spade.add_child(_clod)

	var skin_mat := Build.mat(skin, 0.7)
	var sleeve_mat := Build.mat(sleeve, 0.9, 0.0, Build.Pattern.FABRIC)
	for along in [GRIP_L, GRIP_R]:
		var hand := Node3D.new()
		hand.position = Vector3(0, float(along), 0)
		_spade.add_child(hand)
		_hands.append(hand)
		if _arms != null:
			continue
		var fist := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		fist.mesh = sm
		fist.material_override = skin_mat
		fist.scale = Vector3(0.05, 0.065, 0.055)
		fist.position = Vector3(0, 0, 0.012)
		hand.add_child(fist)
		var thumb := MeshInstance3D.new()
		var tm := SphereMesh.new()
		tm.radius = 1.0
		tm.height = 2.0
		thumb.mesh = tm
		thumb.material_override = skin_mat
		thumb.scale = Vector3(0.02, 0.035, 0.02)
		thumb.position = Vector3(-0.035, 0.03, 0.035)
		hand.add_child(thumb)
		var arm := Node3D.new()
		add_child(arm)
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.052
		cm.bottom_radius = 0.07
		cm.height = 1.0
		cm.radial_segments = 10
		cyl.mesh = cm
		cyl.material_override = sleeve_mat
		cyl.rotation.x = -PI * 0.5   # cylinder runs along -z once aimed
		cyl.position.z = -0.5
		arm.add_child(cyl)
		var cuff := MeshInstance3D.new()
		var cfm := CylinderMesh.new()
		cfm.top_radius = 0.058
		cfm.bottom_radius = 0.058
		cfm.height = 0.05
		cuff.mesh = cfm
		cuff.material_override = Build.mat(sleeve.darkened(0.3), 0.9)
		cuff.rotation.x = -PI * 0.5
		cuff.name = "Cuff"
		arm.add_child(cuff)
		_sleeves.append(arm)
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pose(_rest_pose())


## Swaps in the spade for an upgrade level. Cheap to call when nothing's changed.
func set_tier(tier: int) -> void:
	if tier == _tier:
		return
	_tier = tier
	_fit_blade()


func _fit_blade() -> void:
	if _blade != null:
		_blade.queue_free()
	var model: Node3D
	if _tier > 0:
		model = Node3D.new()
		var s := Props.held_shovel(_tier)
		s.position.y = 0.24  # from the tip up
		model.add_child(s)
	else:
		model = Kit.make(SPADE, LENGTH, Kit.HEIGHT)
		# turn it so the flat of the blade faces back at us
		var sz := Kit.size_of(model)
		if sz.z > sz.x:
			model.rotation.y = PI * 0.5
	_blade = model
	_spade.add_child(model)
	# standing over the hole our own shadow turned the blade navy blue
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in m3.mesh.get_surface_count():
			var bm := m3.mesh.surface_get_material(i) as BaseMaterial3D
			if bm != null:
				bm = bm.duplicate()
				bm.disable_receive_shadows = true
				m3.set_surface_override_material(i, bm)


func swinging() -> bool:
	return _k >= 0.0


## Starts a shovelful aimed at `aim_global` (a point on the mud).
func swing(aim_global: Vector3) -> void:
	var cam := get_parent() as Node3D
	var l := cam.to_local(aim_global) if cam != null else _aim
	# keep the blade within arm's reach and in front of us
	if l.length() > 1.55:
		l = l.normalized() * 1.55
	l.z = minf(l.z, -0.75)
	l.x = clampf(l.x, -0.35, 0.45)
	_aim = l
	_k = 0.0


## The blade rang off something solid: it kicks back up and the swing's over.
func bounce() -> void:
	if _k >= 0.0 and _k < 0.5:
		_kick = 1.0
		_k = 0.86
		_clod.visible = false


## Where the clod is right now, for the mud it throws.
func clod_global() -> Vector3:
	return _clod.global_position


func animate(delta: float, walk: float, phase: float, sprint: float) -> void:
	_t += delta
	_walk = lerpf(_walk, walk, 1.0 - exp(-8.0 * delta))
	_sprint = lerpf(_sprint, sprint, 1.0 - exp(-6.0 * delta))
	_phase = phase
	# the spade lags a touch behind fast turns
	var cam := get_parent() as Node3D
	if cam != null:
		var cb := cam.global_transform.basis
		var turn := _last_basis.inverse() * cb
		var e := turn.get_euler()
		_lag = _lag.lerp(Vector2(clampf(-e.y * 2.0, -0.12, 0.12), clampf(e.x * 2.0, -0.08, 0.08)), 1.0 - exp(-10.0 * delta))
		_last_basis = cb
	_lag = _lag.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	_kick = move_toward(_kick, 0.0, delta * 4.0)
	if _k >= 0.0:
		var was := _k
		_k += delta / SWING_TIME
		if was < BITE_AT and _k >= BITE_AT:
			bit.emit()
		if was < TOSS_AT and _k >= TOSS_AT and _kick <= 0.0:
			tossed.emit()
		_clod.visible = _k > 0.42 and _k < TOSS_AT and _kick <= 0.0 and _tier < JET_TIER
		if _k >= 1.0:
			_k = -1.0
	if _k < 0.0:
		_clod.visible = false
		_pose(_rest_pose())
	else:
		_pose(_swing_pose(_k))


func _rest_pose() -> Array:
	var k0: Array = KEYS[0]
	var tip: Vector3 = k0[1]
	var dir: Vector3 = ((k0[2] as Vector3) - tip).normalized()
	# walking bob and sway, a lazy breath standing still, carried lower at a run
	var bob := Vector3(cos(_phase) * 0.025, -absf(sin(_phase)) * 0.03, 0.0) * _walk
	bob += Vector3(0.0, sin(_t * 1.8) * 0.006, 0.0)
	tip += bob + Vector3(0.05, -0.12, 0.1) * _sprint
	dir = (dir + Vector3(0.0, -0.25, 0.2) * _sprint).normalized()
	return [tip + Vector3(_lag.x, _lag.y, 0.0), dir, 0.0]


func _key_tip(key: Array) -> Vector3:
	var v: Variant = key[1]
	if v is String:
		if v == "aim":
			return _aim
		return _aim + Vector3(0.0, 0.05, 0.1)  # "pry": the blade levers up and back
	return v


func _swing_pose(k: float) -> Array:
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if k > float(b[0]):
			continue
		var t := (k - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
		if i == 1:
			t = t * t * t           # drive it in: slow start, hard stop
		elif i == 4:
			t = 1.0 - pow(1.0 - t, 3.0)  # the fling snaps out
		else:
			t = t * t * (3.0 - 2.0 * t)
		var tip := _key_tip(a).lerp(_key_tip(b), t)
		var grip := (a[2] as Vector3).lerp(b[2] as Vector3, t)
		var dir := (grip - tip).normalized()
		# a little shudder as the blade bites
		if k > BITE_AT and k < BITE_AT + 0.08:
			var j := 1.0 - (k - BITE_AT) / 0.08
			tip += Vector3(sin(k * 220.0), cos(k * 190.0), 0.0) * 0.008 * j
		return [tip + Vector3(_lag.x, _lag.y, 0.0), dir.normalized(), lerpf(float(a[3]), float(b[3]), t)]
	return _rest_pose()


func _pose(p: Array) -> void:
	var tip: Vector3 = p[0] + Vector3(0.03, 0.22, 0.12) * _kick * _kick
	var up: Vector3 = (p[1] as Vector3).normalized()
	var back := Vector3(0, 0, 1) - up * up.z
	back = back.normalized() if back.length() > 0.01 else Vector3(0, -1, 0)
	var right := up.cross(back).normalized()
	var b := Basis(right, up, back) * Basis(Vector3.UP, float(p[2]))
	_spade.transform = Transform3D(b, tip)
	# arms run from the hands back to the shoulders, where a body's are
	var shoulders := [Vector3(-0.2, -0.28, 0.0), Vector3(0.2, -0.3, 0.05)]
	for i in _hands.size():
		var hand_at := _spade.transform * _hands[i].position
		var sh: Vector3 = shoulders[i]
		if _arms != null:
			_arms.hold(i, hand_at, up, sh)
			continue
		var arm := _sleeves[i]
		var span := hand_at - sh
		var reach := maxf(span.length(), 0.05)
		arm.position = sh
		var z := -span / reach
		var x := Vector3.UP.cross(z)
		x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
		arm.basis = Basis(x, z.cross(x), z)
		var cyl := arm.get_child(0) as Node3D
		cyl.scale = Vector3(1.0, reach, 1.0)
		cyl.position = Vector3(0, 0, -reach * 0.5)
		(arm.get_node("Cuff") as Node3D).position = Vector3(0, 0, -reach + 0.02)
