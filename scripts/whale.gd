extends Node3D
## A stranded whale: a rare low-tide surprise. The crew shoves it back down
## the flats into the sea (more pushers, faster it slides) and keeps it wet
## with splashes. Get it into the water and it spouts, sings, and leaves a
## pearl behind. The host runs the rules; clients follow the snapshot.

signal saved

const SEA_Z := -80.0          # past this it's in the water
const PUSH_REACH := 1.2       # how close (to its skin) counts as pushing
const BASE_SPEED := 0.5       # m/s with one sailor shoving
const WET_DRAIN := 1.0 / 70.0 # wetness lost per second
const LENGTH := 7.5

var active := false
var wetness := 1.0
var pushers := 0
## the spot's own space (the sea's edge is at SEA_Z in it), if there is one
var site_root: Node3D
var leaving := false  # swimming off after being saved (or the tide came in)
## hidden: how many more shotgun hits it'll take (host only)
var toughness := 0
const TOUGHNESS := 14
var _flinch := 0.0

var _model: Node3D
var _tail: Node3D
var _tail_s := Vector2.ZERO
var _fins: Array[Node3D] = []
var _brows: Array[Node3D] = []
var _mouth: Node3D
var _mouth_happy: Node3D     # custom model: two mouths, show one
var _mouth_glum: Node3D
var _spout: CPUParticles3D
var _t := 0.0
var _moan_cd := 3.0
var _flop_cd := 4.0
var _leave_t := 0.0
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _body: AnimatableBody3D


func _ready() -> void:
	_build_model()
	visible = false
	# solid, so sailors lean on it rather than walking through
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.3
	cap.height = LENGTH
	shape.shape = cap
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 1.1, -0.3)
	_body.add_child(shape)
	add_child(_body)
	_body.process_mode = Node.PROCESS_MODE_DISABLED


# --- Host rules -----------------------------------------------------------------------

func spawn(at: Vector3) -> void:
	active = true
	leaving = false
	wetness = 1.0
	toughness = TOUGHNESS
	global_position = Vector3(at.x, 0.0, at.z)
	rotation.y = randf_range(-0.4, 0.4)  # head pointing roughly out to sea
	visible = true
	_body.process_mode = Node.PROCESS_MODE_INHERIT


## players: Dictionary of peer id -> sailor node. Returns true the moment it's saved.
func server_step(delta: float, players: Dictionary) -> bool:
	if not active or leaving:
		return false
	wetness = maxf(wetness - WET_DRAIN * delta, 0.0)
	# anyone up against it and facing it is pushing; it slides away from them
	var push := Vector3.ZERO
	pushers = 0
	for id in players.keys():
		var p: Node3D = players[id]
		var pos := p.global_position
		if _skin_distance(pos) > PUSH_REACH:
			continue
		var to := global_position - pos
		to.y = 0
		var facing := -p.global_transform.basis.z
		facing.y = 0
		if facing.normalized().dot(to.normalized()) > 0.25:
			pushers += 1
			push += to.normalized()
	if pushers > 0:
		var speed := BASE_SPEED * pow(pushers, 1.15) * lerpf(0.45, 1.0, wetness)
		var dir := push.normalized()
		global_position += dir * speed * delta
		# it slowly turns to face the way it's going
		var want := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-0.6 * delta))
	if _site_z() < SEA_Z:
		leaving = true
		_leave_t = 0.0
		return true
	return false


## Splash it with water. Returns the new wetness.
func splash() -> float:
	wetness = minf(wetness + 0.25, 1.0)
	return wetness


## The sea came back before it was pushed out: it floats off on its own.
func release() -> void:
	if active:
		leaving = true
		_leave_t = 0.0


## Host: does a shot from origin along dir hit the whale? Returns the hit point
## or Vector3.INF.
func ray_hit(origin: Vector3, dir: Vector3, max_range: float) -> Vector3:
	if not active or leaving:
		return Vector3.INF
	dir = dir.normalized()
	var a := to_global(Vector3(0, 1.1, -LENGTH * 0.45))
	var b := to_global(Vector3(0, 1.1, LENGTH * 0.45))
	# closest approach between the shot and the body's spine
	var best := Vector3.INF
	var best_d := 1.5
	for k in 24:
		var p := a.lerp(b, k / 23.0)
		var v := p - origin
		var along := v.dot(dir)
		if along < 0.0 or along > max_range:
			continue
		var d := (v - dir * along).length()
		if d < best_d:
			best_d = d
			best = origin + dir * along
	return best


## Everyone: a hit lands. It just grumbles and shuffles, nothing that says
## it can come to harm.
func flinch() -> void:
	_flinch = 1.0
	Sfx.play("whale", global_position + Vector3(0, 2, 0), -6.0, 0.15)


func _skin_distance(pos: Vector3) -> float:
	# distance to a capsule along the body
	var local := to_local(pos)
	local.y = 0
	var along := clampf(local.z, -LENGTH * 0.45, LENGTH * 0.45)
	return Vector2(local.x, local.z - along).length() - 1.3


# --- Snapshot -------------------------------------------------------------------------

func state() -> Array:
	return [active, global_position, rotation.y, wetness, pushers, leaving]


func apply_state(s: Array) -> void:
	var was := active
	active = s[0]
	_net_pos = s[1]
	_net_yaw = s[2]
	wetness = s[3]
	pushers = s[4]
	var now_leaving: bool = s[5]
	if now_leaving and not leaving:
		_leave_t = 0.0
	leaving = now_leaving
	if active and not was:
		global_position = _net_pos
		rotation.y = _net_yaw
	visible = active


# --- Looks and sounds -----------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if not active:
		visible = false
		_body.process_mode = Node.PROCESS_MODE_DISABLED
		return
	visible = true
	_body.process_mode = Node.PROCESS_MODE_DISABLED if leaving else Node.PROCESS_MODE_INHERIT
	if not multiplayer.is_server():
		if not leaving:
			global_position = global_position.lerp(_net_pos, 1.0 - exp(-10.0 * delta))
			rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-10.0 * delta))
	var happy := wetness
	# breathing, and a sad little wobble when it's drying out
	var breathe := 1.0 + sin(_t * 1.4) * 0.025
	_model.scale = Vector3(breathe, 1.0 / breathe, 1.0)
	_flinch = move_toward(_flinch, 0.0, delta * 2.5)
	_model.rotation.z = sin(_t * 0.8) * 0.03 + sin(_t * 30.0) * 0.04 * _flinch
	# tail flops now and then, faster when people are pushing
	_flop_cd -= delta
	var flop := 0.0
	if _flop_cd < 0.6:
		flop = sin((0.6 - _flop_cd) / 0.6 * TAU * 1.5) * 0.5
	if _flop_cd <= 0.0:
		_flop_cd = randf_range(2.0, 5.0) / (1.0 + pushers * 0.5)
		Sfx.play("splash", _tail.global_position, -10.0, 0.2)
	# the whole body rocks with each flop, and the tail lags behind it
	_tail_s.y += (flop - _tail_s.x) * 60.0 * delta
	_tail_s.y *= exp(-5.0 * delta)
	_tail_s.x += _tail_s.y * delta
	_tail.rotation.x = _tail_s.x + sin(_t * 2.0) * 0.05
	_model.rotation.x = -_tail_s.x * 0.06
	if leaving:
		# proper swimming strokes once it's back in the water
		_tail.rotation.x = sin(_leave_t * 3.2) * 0.45
		_model.rotation.x = sin(_leave_t * 3.2 - 0.8) * 0.04
	for i in _fins.size():
		_fins[i].rotation.z = (1 if i == 0 else -1) * (0.3 + sin(_t * 3.0 + i) * 0.15 * (1.0 + pushers))
	# eyebrows: worried when dry, relaxed when wet
	for i in _brows.size():
		_brows[i].rotation.x = (1 if i == 0 else -1) * lerpf(0.5, -0.1, happy)
	for seg in _mouth.get_children():
		seg.position.y = float(seg.get_meta("base_y")) + float(seg.get_meta("lift")) * lerpf(-1.0, 1.0, happy)
	if _mouth_happy != null:
		_mouth_happy.visible = happy >= 0.5
		_mouth_glum.visible = happy < 0.5

	_moan_cd -= delta
	if _moan_cd <= 0.0 and not leaving:
		_moan_cd = randf_range(5.0, 10.0)
		Sfx.play("whale", global_position + Vector3(0, 2, 0), -2.0, 0.1)

	if leaving:
		_leave_t += delta
		# swim off out to sea, spouting, then dive
		var fwd := -global_transform.basis.z
		global_position += fwd * 3.0 * delta
		if _site_z() < SEA_Z:
			global_position.y = lerpf(global_position.y, -1.2 - _leave_t * 0.2, 1.0 - exp(-1.0 * delta))
		_spout.emitting = _leave_t < 6.0
		if _leave_t > 14.0:
			active = false
			leaving = false
			visible = false
			_spout.emitting = false


func spout() -> void:
	_spout.emitting = true
	Sfx.play("splash", _spout.global_position, 0.0, 0.0)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if not leaving:
			_spout.emitting = false)


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var skin := Color(0.27, 0.34, 0.43)
	var belly := Color(0.88, 0.87, 0.82)
	var skin_mat := Build.cel(Build.mat(skin, 0.45, 0.0, Build.Pattern.PLAIN))
	var belly_mat := Build.cel(Build.mat(belly, 0.5, 0.0, Build.Pattern.PLAIN))

	# body: one lofted mesh, blunt head forward (-z), tapering to the tail
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh(skin, belly)
	var body_mat := (Build.cel(Build.mat(Color.WHITE, 0.45, 0.0, Build.Pattern.PLAIN)) as ShaderMaterial).duplicate() as ShaderMaterial
	body_mat.set_shader_parameter("use_vertex_color", true)
	body.material_override = body_mat
	_model.add_child(body)

	# knobbly bumps along the top of the head, and barnacles
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		var bump := Build.sphere_mesh(0.07, skin.darkened(0.15), 6)
		bump.position = _surface_point(0.04 + i * 0.035, PI * 0.5 + rng.randf_range(-0.25, 0.25)) + Vector3(0, -0.02, 0)
		_model.add_child(bump)
	for i in 22:
		var b := Build.sphere_mesh(rng.randf_range(0.04, 0.09), Color(0.85, 0.83, 0.75), 6)
		b.scale.y = 0.6
		b.position = _surface_point(rng.randf_range(0.03, 0.45), PI * 0.5 + rng.randf_range(-1.1, 1.1))
		_model.add_child(b)
	# blowhole
	var hole := Build.sphere_mesh(0.13, skin.darkened(0.6), 8)
	hole.scale = Vector3(1.3, 0.25, 0.7)
	hole.position = _surface_point(0.24, PI * 0.5)
	_model.add_child(hole)
	# little dorsal fin, two thirds of the way back
	var dorsal := Build.sphere_mesh(1.0, skin.darkened(0.08), 12)
	dorsal.scale = Vector3(0.07, 0.32, 0.45)
	dorsal.rotation.x = 0.5
	dorsal.position = _surface_point(0.72, PI * 0.5) + Vector3(0, 0.12, 0.1)
	dorsal.material_override = skin_mat
	_model.add_child(dorsal)

	# googly eyes low on the head behind the mouth, worried brows above
	for sx in [-1, 1]:
		var at := _surface_point(0.27, PI * 0.5 - sx * PI * 0.5 + sx * 0.12)
		var eye := Build.sphere_mesh(0.2, Color(0.98, 0.97, 0.93), 12)
		eye.position = at + Vector3(sx * 0.02, 0, 0)
		eye.material_override = Build.cel(eye.material_override)
		_model.add_child(eye)
		var pupil := Build.sphere_mesh(0.1, Color(0.05, 0.05, 0.05), 8)
		pupil.position = at + Vector3(sx * 0.18, -0.03, -0.04)
		_model.add_child(pupil)
		var brow_pivot := Node3D.new()
		brow_pivot.position = at + Vector3(sx * 0.06, 0.3, 0)
		_model.add_child(brow_pivot)
		var brow := Build.box_mesh(Vector3(0.1, 0.07, 0.42), skin.darkened(0.55))
		brow_pivot.add_child(brow)
		_brows.append(brow_pivot)

	# mouth: a long jaw line down each side of the head. Flipping its y scale
	# turns the corners up (happy) or down (glum)
	_mouth = Node3D.new()
	_model.add_child(_mouth)
	for sx in [-1, 1]:
		var steps := 9
		for k in steps:
			var t := 0.015 + k * 0.026
			var p := _surface_point(t, PI * 0.5 - sx * (PI * 0.5 + 0.35))
			var lift := pow(float(k) / (steps - 1), 2.0) * 0.28
			var seg := Build.box_mesh(Vector3(0.07, 0.06, 0.2), Color(0.1, 0.08, 0.1))
			seg.position = Vector3(p.x + sx * 0.02, p.y + lift, p.z)
			seg.set_meta("base_y", p.y)
			seg.set_meta("lift", lift)
			_mouth.add_child(seg)

	# long white flippers, swept back (humpback style)
	for sx in [-1, 1]:
		var fin_pivot := Node3D.new()
		fin_pivot.position = _surface_point(0.36, PI * 0.5 - sx * (PI * 0.5 + 0.55))
		_model.add_child(fin_pivot)
		var fin := Build.sphere_mesh(1.0, belly, 14)
		fin.scale = Vector3(1.55, 0.08, 0.3)
		fin.position = Vector3(sx * 1.3, -0.05, 0.55)
		fin.rotation.y = -sx * 0.42
		fin.material_override = belly_mat
		fin_pivot.add_child(fin)
		# knobbly leading edge
		for k in 4:
			var knob := Build.sphere_mesh(0.07, belly.darkened(0.1), 6)
			knob.position = Vector3(sx * (0.4 + k * 0.55), -0.04, 0.3 + k * 0.23 - 0.27)
			fin_pivot.add_child(knob)
		_fins.append(fin_pivot)

	# tail stock and wide notched flukes
	var tail_root := _surface_point(1.0, 0.0)
	_tail = Node3D.new()
	_tail.position = Vector3(0, _profile(1.0).z, tail_root.z - 0.1)
	_model.add_child(_tail)
	var stock := Build.sphere_mesh(1.0, skin, 14)
	stock.scale = Vector3(0.28, 0.24, 0.55)
	stock.position = Vector3(0, 0, 0.3)
	stock.material_override = skin_mat
	_tail.add_child(stock)
	var flukes := MeshInstance3D.new()
	flukes.mesh = _fluke_mesh()
	flukes.position = Vector3(0, 0.0, 0.45)
	flukes.material_override = skin_mat
	_tail.add_child(flukes)
	# blowhole spout
	_spout = CPUParticles3D.new()
	_spout.position = _surface_point(0.24, PI * 0.5) + Vector3(0, 0.1, 0)
	_spout.amount = 60
	_spout.lifetime = 1.4
	_spout.direction = Vector3.UP
	_spout.spread = 12.0
	_spout.initial_velocity_min = 6.0
	_spout.initial_velocity_max = 9.0
	_spout.gravity = Vector3(0, -9, 0)
	_spout.scale_amount_min = 0.6
	_spout.scale_amount_max = 1.4
	var drop := SphereMesh.new()
	drop.radius = 0.12
	drop.height = 0.24
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.85, 0.93, 1.0, 0.75)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.roughness = 0.1
	drop.material = dm
	_spout.mesh = drop
	_spout.emitting = false
	add_child(_spout)
	_use_custom_model()


# --- Body shape --------------------------------------------------------------------

const BODY_W := 1.45  # half-width at the widest point
const BODY_H := 1.2  # half-height
const HEAD_Z := -3.75
const TAIL_Z := 3.0


## Half-width, half-height and centre height of the body at t (0 nose, 1 tail).
## Swap the built body for the finished model, keeping the spout and wiring
## its fins, brows, tail and mouths into the same animation.
func _use_custom_model() -> void:
	var model := Props.custom_model("whale")
	if model == null:
		return
	var tail := model.find_child("Tail", true, false) as Node3D
	var fin_l := model.find_child("FinL", true, false) as Node3D
	var fin_r := model.find_child("FinR", true, false) as Node3D
	var brow_l := model.find_child("BrowL", true, false) as Node3D
	var brow_r := model.find_child("BrowR", true, false) as Node3D
	var happy := model.find_child("MouthHappy", true, false) as Node3D
	var glum := model.find_child("MouthGlum", true, false) as Node3D
	if tail == null or fin_l == null or fin_r == null or brow_l == null or brow_r == null or happy == null or glum == null:
		push_warning("Whale model is missing a moving part")
		return
	for c in _model.get_children():
		_model.remove_child(c)
		c.queue_free()
	_model.add_child(model)
	_tail = tail
	_fins.clear()
	_fins.append(fin_l)
	_fins.append(fin_r)
	_brows.clear()
	_brows.append(brow_l)
	_brows.append(brow_r)
	_mouth = Node3D.new()
	_model.add_child(_mouth)
	_mouth_happy = happy
	_mouth_glum = glum


func _profile(t: float) -> Vector3:
	var f: float
	if t < 0.3:
		var u := 1.0 - t / 0.3
		f = sqrt(maxf(0.0, 1.0 - u * u * u))
	else:
		f = lerpf(1.0, 0.13, pow(smoothstep(0.3, 1.0, t), 0.85))
	var flat_head := lerpf(0.72, 1.0, smoothstep(0.0, 0.4, t))
	var w := BODY_W * f
	var h := BODY_H * f * flat_head
	var c := h + smoothstep(0.65, 1.0, t) * 0.35
	return Vector3(w, h, c)


func _z_at(t: float) -> float:
	return lerpf(HEAD_Z, TAIL_Z, t)


## A point on the body surface at t along it and angle a around it (0 = +x
## side, PI/2 = top).
func _surface_point(t: float, a: float) -> Vector3:
	var pr := _profile(t)
	var cx := cos(a)
	var sy := sin(a)
	var e := 2.0 / 2.5
	return Vector3(pr.x * signf(cx) * pow(absf(cx), e), pr.z + pr.y * signf(sy) * pow(absf(sy), e), _z_at(t))


func _body_mesh(skin: Color, belly: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 40
	var segs := 32
	var skin_l := skin.srgb_to_linear()
	var belly_l := belly.srgb_to_linear()
	var groove_l := belly.darkened(0.22).srgb_to_linear()
	for j in rings + 1:
		var t := float(j) / rings
		t = t * t * (3.0 - 2.0 * t) * 0.5 + t * 0.5  # more rings at the nose and tail
		for k in segs + 1:
			var a := TAU * float(k) / segs
			var p := _surface_point(t, a)
			var down := -sin(a)
			var col := skin_l.lerp(belly_l, smoothstep(0.15, 0.55, down))
			# throat grooves on the pale underside of the front half
			if t < 0.55 and down > 0.25:
				var stripe := absf(sin(a * 34.0))
				col = col.lerp(groove_l, smoothstep(0.75, 0.95, stripe) * (1.0 - smoothstep(0.4, 0.55, t)))
			# darker back
			col = col.lerp(skin_l * 0.7, smoothstep(0.6, 1.0, sin(a)) * 0.6)
			st.set_color(col)
			st.set_uv(Vector2(float(k) / segs, t))
			st.add_vertex(p)
	for j in rings:
		for k in segs:
			var i0 := j * (segs + 1) + k
			var i1 := i0 + 1
			var i2 := i0 + segs + 1
			var i3 := i2 + 1
			st.add_index(i0)
			st.add_index(i2)
			st.add_index(i1)
			st.add_index(i1)
			st.add_index(i2)
			st.add_index(i3)
	# close off the tail end
	var tail_c := (rings + 1) * (segs + 1)
	st.set_color(skin_l)
	st.set_uv(Vector2(0.5, 1.0))
	st.add_vertex(Vector3(0, _profile(1.0).z, TAIL_Z + 0.05))
	for k in segs:
		var i0 := rings * (segs + 1) + k
		st.add_index(i0)
		st.add_index(tail_c)
		st.add_index(i0 + 1)
	st.generate_normals()
	return st.commit()


## Wide, swept-back flukes with a notch in the middle, as a flat slab.
func _fluke_mesh() -> ArrayMesh:
	var right := [Vector2(0.0, 0.0), Vector2(0.35, 0.12), Vector2(0.85, 0.42), Vector2(1.35, 0.85), Vector2(1.72, 1.32),
		Vector2(1.5, 1.38), Vector2(1.1, 1.22), Vector2(0.62, 1.12), Vector2(0.25, 1.18)]
	var outline := PackedVector2Array()
	for v in right:
		outline.append(v)
	outline.append(Vector2(0.0, 0.98))
	for i in range(right.size() - 1, 0, -1):
		outline.append(Vector2(-right[i].x, right[i].y))
	# Godot treats clockwise triangles (seen from outside) as front faces.
	# Work with a counter-clockwise outline in (x, z) and wind each face to match.
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var tris := Geometry2D.triangulate_polygon(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.06
	for i in range(0, tris.size(), 3):
		var a: Vector2 = outline[tris[i]]
		var b: Vector2 = outline[tris[i + 1]]
		var c: Vector2 = outline[tris[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var tmp := b
			b = c
			c = tmp
		# a, b, c now run counter-clockwise in (x, z); with z pointing toward the
		# viewer's "down" that reads clockwise from above, so it's the top face
		st.set_normal(Vector3.UP)
		for v in [a, b, c]:
			st.add_vertex(Vector3(v.x, half, v.y))
		st.set_normal(Vector3.DOWN)
		for v in [a, c, b]:
			st.add_vertex(Vector3(v.x, -half, v.y))
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		st.set_normal(Vector3(b.y - a.y, 0, -(b.x - a.x)).normalized())
		for v in [Vector3(a.x, half, a.y), Vector3(a.x, -half, a.y), Vector3(b.x, half, b.y),
				Vector3(b.x, half, b.y), Vector3(a.x, -half, a.y), Vector3(b.x, -half, b.y)]:
			st.add_vertex(v)
	return st.commit()


func _site_z() -> float:
	if site_root != null and site_root.is_inside_tree():
		return site_root.to_local(global_position).z
	return global_position.z
