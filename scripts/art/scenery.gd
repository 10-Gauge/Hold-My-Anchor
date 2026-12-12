extends Node3D
## Everything you look at but don't play with: sky, light, mudflats, the sea
## sulking on the horizon, the harbour town, and the barge's hull and deck
## clutter. Same layout on every machine (fixed random seed).
##
## Used by the game world and by the title screen backdrop.

const DECK_Y := 2.0
const BARGE_SIZE := Vector3(10.0, 2.0, 16.0)
const RAMP_GAP_X := 3.0       # matches the excavator's bow ramp
const RAMP_GAP_HALF := 1.5
const QUAY_LADDER_Z := 10.0   # iron ladder up the dock's quay face, out of the water
const LADDER_Z := 4.0         # boarding ladder on the port side, between the tyre fenders
const HULL_RED := Color(0.62, 0.2, 0.14)
const HULL_DARK := Color(0.2, 0.17, 0.16)
const DECK_WOOD := Color(0.5, 0.4, 0.3)
const STONE := Color(0.55, 0.53, 0.5)
const GRASS := Color(0.36, 0.48, 0.24)

var sun: DirectionalLight3D
## the floating names of the other spots (off while the ending plays)
var show_names := true
## the spot marked on the chart: the only one whose name hangs over the sea
var marked := -1
## cut the sea out under the hull (see the water shader's hull_box)
var hull_mask := true
var environment: Environment
var _gulls: Array[Node3D] = []
var _flags: Array[Node3D] = []
var _gull_params: Array[Vector4] = []  # center x, center z, radius, speed
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _sea_mat: ShaderMaterial
var _mud_mat: ShaderMaterial
## every copy of the flats material (open flats, the dig patch, the slope)
var _mud_mats: Array[ShaderMaterial] = []
## the diggable mud round the barge
var dig_field: DigField
## everything that belongs to the salvage spot rather than the barge: the
## shore, the dressing on the flats, the seabed junk. Rebuilt when the barge
## sails somewhere else, and slid past during the trip.
var _site_root: Node3D
var site := -1
var _solid_here := true
var _wake: Array[CPUParticles3D] = []
var _base_fog := 0.0007
## everything that belongs to the sea and the spot rather than the barge
## (seabed, open sea, the spot's scenery). Moved and turned as the barge sails
## so the barge itself can stay put.
var world_root: Node3D
## water materials whose waves should drift past as the barge moves
var water_mats: Array[ShaderMaterial] = []
var _sun_basis := Basis()
## the wheelhouse radio, where the barge's music plays from
var radio_spot: Node3D
## How the sea, the spot and the sky are leaned and lifted this frame: the
## opposite of how the barge is riding (see BargeMotion), so from the deck
## she rolls, pitches and lists while the barge itself never moves and
## everything aboard stays put on its colliders.
var rock := Transform3D()
var _sea_t := 0.0
var _sea_amp := 0.0
var _hpr := Vector3.ZERO
## how far the tide has floated the barge up off the mud (m)
var _lift := 0.0
## the land at this spot: it keeps its height against the sea, not the mud
var _shore: Node3D
var _throttle_k := 0.0
var _bow_water_was := 0.0
var _spray: Array[CPUParticles3D] = []
var _spray_wait := 0.0
var _wake_spots: Array[Vector3] = []
var _flotsam: Array = []  # [Node3D, offset from the anchorage, draught, spin]
## foam left on the sea: [MeshInstance3D, sea position, age, drift, size,
## sea yaw, stretch, life, growth]
var _trail: Array = []
var _trail_t := 0.0
var _kelvin_t := 0.0
var _foam_mesh: PlaneMesh
const TRAIL_LIFE := 9.0
const TRAIL_MAX := 300
## the hull the wake comes off: half her beam, her stern and her bow (z),
## for the barge unless set_hull says otherwise
var _hull_hx := 4.9
var _hull_z0 := -8.1
var _hull_z1 := 7.6
var _hull_extra := 0.0
## half the Kelvin wake angle, 19.5 degrees: the V every hull leaves
const KELVIN := 0.34
var _marks: Array[Node3D] = []
var ramp: Node3D
## the bow rail comes off when the barge is lengthened
var bow_rail: Node3D
## ramp angles about its hinge: resting on the mud, flat onto a quay, stowed up
const RAMP_MUD := -0.31
const RAMP_FLAT := 0.0
const RAMP_UP := 1.45


func _ready() -> void:
	_rng.seed = 20261210
	_build_sky_and_light()
	world_root = Node3D.new()
	world_root.name = "SeaAndSpot"
	add_child(world_root)
	_build_ground()
	_build_sea()
	_build_barge()
	_build_wake()
	_build_gulls()
	_build_marks()
	_build_far_shores()
	if site < 0:
		build_site(0)
	Settings.changed.connect(_apply_quality)
	_apply_quality()


func _process(delta: float) -> void:
	_t += delta
	for i in _flags.size():
		_flags[i].rotation.x = sin(_t * 4.0 + i * 0.7) * 0.25 + 0.15
	for i in _gulls.size():
		var g := _gulls[i]
		var p := _gull_params[i]
		var a := _t * p.w + i * 1.7
		var height := 14.0 + sin(_t * 0.3 + i) * 3.0
		g.position = Vector3(p.x + cos(a) * p.z, height, p.y + sin(a) * p.z)
		g.rotation.y = -a + (PI if p.w > 0 else 0.0)
		g.rotation.z = 0.35 * signf(p.w)
		# a few beats, then a long glide on the breeze
		var amp := smoothstep(-0.2, 0.4, sin(_t * 0.5 + i * 2.0))
		var fp := _t * 8.0 + i
		var flap := lerpf(-0.12, sin(fp) * 0.55, amp)
		var tip := lerpf(-0.08, sin(fp - 0.9) * 0.4, amp)
		g.get_node("WingL").rotation.z = flap
		g.get_node("WingR").rotation.z = -flap
		g.get_node("WingL/Outer").rotation.z = tip
		g.get_node("WingR/Outer").rotation.z = -tip
		g.position.y -= sin(fp) * 0.06 * amp


# --- Sky, sun, post-processing ----------------------------------------------------

func _build_sky_and_light() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.47, 0.96)
	sky_mat.sky_horizon_color = Color(0.78, 0.9, 1.0)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.35, 0.3, 0.26)
	sky_mat.ground_horizon_color = Color(0.85, 0.88, 0.9)
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# half sky, half warm daylight, so shade reads grey-warm rather than deep blue
	environment.ambient_light_color = Color(0.86, 0.8, 0.7)
	environment.ambient_light_sky_contribution = 0.55
	environment.ambient_light_energy = 1.05
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.12
	environment.tonemap_white = 6.0

	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.08
	environment.glow_hdr_threshold = 1.1
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	environment.fog_enabled = true
	environment.fog_light_color = Color(0.8, 0.88, 0.98)
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.35
	environment.fog_density = _base_fog
	environment.fog_aerial_perspective = 0.4
	environment.fog_sky_affect = 0.25

	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.3
	environment.adjustment_contrast = 1.06
	environment.adjustment_brightness = 1.04

	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

	# a bright summer's day: high sun, crisp shadows
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	# thin round things like the rails came out speckled with their own shadow
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 3.5
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_angular_distance = 1.0
	add_child(sun)
	_sun_basis = sun.basis


func _apply_quality() -> void:
	var fx := Settings.effects_level()
	environment.ssao_enabled = fx >= 1
	environment.ssao_radius = 1.2
	environment.ssao_intensity = 1.1
	environment.ssil_enabled = fx >= 2
	environment.ssil_intensity = 0.6
	environment.glow_enabled = fx >= 1
	# ultra: reflections off the wet mud and water
	environment.ssr_enabled = fx >= 4
	environment.ssr_max_steps = 128 if fx >= 5 else 48
	# not SDFGI: it only takes its light off the sky, which turned the sand grey
	# and every shadow deep blue. SSIL on top of the warm ambient looks better.
	environment.ssil_radius = 8.0 if fx >= 5 else 5.0
	environment.volumetric_fog_enabled = fx >= 3
	environment.volumetric_fog_density = 0.0025
	environment.volumetric_fog_albedo = Color(0.9, 0.95, 1.0)
	environment.volumetric_fog_anisotropy = 0.6
	environment.volumetric_fog_length = 80.0
	environment.volumetric_fog_sky_affect = 0.0
	sun.shadow_enabled = Settings.shadows_enabled()
	var shadows := int(Settings.get_value("graphics", "shadows"))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if shadows <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = [0.0, 50.0, 90.0, 140.0, 200.0][clampi(shadows, 0, 4)]
	Build.set_outlines(bool(Settings.get_value("graphics", "ink_outlines")))
	_apply_detail()


## Thins out the small stuff and stops drawing it once it's a speck, by how
## much detail's asked for. Only what's drawn changes: everything's still
## where it was for everybody.
func _apply_detail() -> void:
	if _site_root == null:
		return
	var d := Settings.detail_level()
	for lamp in _site_root.find_children("*", "Light3D", true, false):
		if lamp.has_meta("no_shadow"):
			continue
		(lamp as Light3D).shadow_enabled = int(Settings.get_value("graphics", "shadows")) >= Settings.Shadows.MAX
	# clutter's dropped past this many times its own size
	var reach: float = [40.0, 65.0, 110.0, 220.0, 0.0][d]
	for part in ["SeabedJunk", "Flats"]:
		var root := _site_root.get_node_or_null(part)
		if root == null:
			continue
		for n in root.find_children("*", "GeometryInstance3D", true, false):
			var g := n as GeometryInstance3D
			if g.has_meta("carpet"):
				var mm := (g as MultiMeshInstance3D).multimesh
				mm.visible_instance_count = ceili(mm.instance_count * [0.3, 0.55, 0.8, 1.0, 1.0][d])
				g.visibility_range_end = [14.0, 22.0, 35.0, 60.0, 0.0][d] + (CARPET_CELL * 0.7 if d < 4 else 0.0)
			else:
				var size: float = (g.global_transform.basis * g.get_aabb().size).length() if g.is_inside_tree() else 1.0
				g.visibility_range_end = maxf(size, 0.3) * reach



# --- Ground and water ---------------------------------------------------------------

func _build_ground() -> void:
	var mud_mat := Build.shader_mat("res://shaders/mud.gdshader")
	_mud_mat = mud_mat
	if Build.texture("mud", "albedo") != null:
		mud_mat.set_shader_parameter("use_tex", true)
		mud_mat.set_shader_parameter("mud_albedo", Build.texture("mud", "albedo"))
		mud_mat.set_shader_parameter("mud_mean", Build.texture_mean(Build.texture("mud", "albedo")))
		mud_mat.set_shader_parameter("sand_mean", Build.texture_mean(Build.texture("sand", "albedo")))
		mud_mat.set_shader_parameter("mud_normal", Build.texture("mud", "normal"))
		mud_mat.set_shader_parameter("sand_albedo", Build.texture("sand", "albedo"))
		mud_mat.set_shader_parameter("sand_normal", Build.texture("sand", "normal"))
	_mud_mats.append(mud_mat)
	dig_field = DigField.new()
	# the open flats leave a hole wherever the soft mud's been dug, which has its own mesh
	var flats_mat := mud_mat.duplicate() as ShaderMaterial
	var cut := DigField.rect()
	var soft := Vector4(cut.position.x, cut.position.y, cut.end.x, cut.end.y)
	flats_mat.set_shader_parameter("field_cut", soft)
	flats_mat.set_shader_parameter("use_field_mask", true)
	flats_mat.set_shader_parameter("field_mask", dig_field.mask)
	flats_mat.set_shader_parameter("soft_rect", soft)
	flats_mat.set_shader_parameter("cut_offset", Vector2(0, 20))
	_mud_mats.append(flats_mat)
	var plane := PlaneMesh.new()
	plane.size = Vector2(800, 200)
	plane.subdivide_width = 80
	plane.subdivide_depth = 20
	var ground := MeshInstance3D.new()
	_flats_pieces.append(ground)
	ground.name = "Mudflats"
	ground.mesh = plane
	ground.material_override = flats_mat
	ground.position = Vector3(0, 0, 20)
	world_root.add_child(ground)
	_flats_pieces.append(dig_field)
	var field_mat := mud_mat.duplicate() as ShaderMaterial
	field_mat.set_shader_parameter("soft_rect", soft)
	_mud_mats.append(field_mat)
	dig_field.set_material(field_mat)
	world_root.add_child(dig_field)
	dig_field.changed.connect(_settle_on_field)

	# slope down under the sea so the water has depth (and foam) at its edge
	var slope := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(800, 60)
	slope.mesh = sp
	slope.material_override = mud_mat
	slope.rotation.x = deg_to_rad(-5.5)
	slope.position = Vector3(0, -2.85, -109.5)
	world_root.add_child(slope)
	_flats_pieces.append(slope)
	var deep := MeshInstance3D.new()
	var dp := PlaneMesh.new()
	dp.size = Vector2(800, 400)
	deep.mesh = dp
	deep.material_override = AreaArt.tex_mat("sand", Color(0.42, 0.42, 0.34), 0.3)
	deep.position = Vector3(0, -5.8, -340)
	world_root.add_child(deep)
	_flats_pieces.append(deep)

	# solid seabed everywhere but the dig patch, which collides with its own mud
	var r := DigField.rect()
	var x0 := -400.0
	var x1 := 400.0
	var z0 := -80.0
	var z1 := 120.0
	var boxes := [
		[Vector2(x0, z0), Vector2(r.position.x, z1)],
		[Vector2(r.end.x, z0), Vector2(x1, z1)],
		[Vector2(r.position.x, z0), Vector2(r.end.x, r.position.y)],
		[Vector2(r.position.x, r.end.y), Vector2(r.end.x, z1)],
	]
	for b in boxes:
		var lo: Vector2 = b[0]
		var hi: Vector2 = b[1]
		var mid := (lo + hi) * 0.5
		var bed := Build.static_collider(Vector3(hi.x - lo.x, 2, hi.y - lo.y), Vector3(mid.x, -1, mid.y), "SeabedCollider")
		world_root.add_child(bed)
		_flats_pieces.append(bed)
	# and the slope down under the sea and the deep bottom past it, so whoever
	# follows a whale out into the water walks down it instead of falling through
	var slope_body := Build.static_collider(Vector3(800, 0.6, 60.5), Vector3.ZERO, "SeabedSlope")
	slope_body.rotation.x = slope.rotation.x
	slope_body.position = slope.position - slope_body.basis.y * 0.3
	world_root.add_child(slope_body)
	var deep_body := Build.static_collider(Vector3(800, 1.0, 400), deep.position - Vector3(0, 0.5, 0), "SeabedDeep")
	world_root.add_child(deep_body)
	_flats_pieces.append_array([slope_body, deep_body])


## The mudflats, the diggable patch, the slope and the seabed under them, and
## the far sea: put away at the islands and dive spots, which bring their own.
var _flats_pieces: Array[Node3D] = []
var _flats_on := true
## Past the foot of the flats the open sea never drains below this (see
## _build_sea), however far the tide goes out over the mud.
const SEA_FLOOR := -0.35
const SHELF_Z := -80.0
var _sea_underside: MeshInstance3D
var _open_bed: MeshInstance3D
var _open_bed_key: Array = []
const OPEN_BED_HALF := 700.0
const OPEN_BED_CELL := 20.0
const OPEN_BED_Y := -5.9
## steps the open seabed moves in, a whole number of its texture tiles
const OPEN_BED_STEP := 10.0


## Is this spot (scene space) out past the flats, over the open sea?
func past_shelf(p: Vector3) -> bool:
	if not _flats_on or world_root == null:
		return false
	return (world_root.global_transform.affine_inverse() * p).z < SHELF_Z


func sea_underside_material() -> Material:
	return _sea_underside.material_override if _sea_underside != null else null


## A flat square of seabed (+-half round its middle), facing up, in cells of
## OPEN_BED_CELL, leaving out every cell that touches one of the holes.
static func _bed_mesh(half: float, holes: Array[Rect2]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	# cell by cell (not joined into runs), so every edge meets its
	# neighbour's corners exactly and no hairline cracks open up between rows
	var n := int(half * 2.0 / OPEN_BED_CELL)
	for j in n:
		var z0 := -half + j * OPEN_BED_CELL
		var z1 := z0 + OPEN_BED_CELL
		for i in n:
			var x0 := -half + i * OPEN_BED_CELL
			var x1 := x0 + OPEN_BED_CELL
			var cell := Rect2(x0, z0, OPEN_BED_CELL, OPEN_BED_CELL)
			var keep := true
			for h in holes:
				if h.intersects(cell):
					keep = false
					break
			if keep:
				for v in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]:
					st.add_vertex(v)
	st.index()
	return st.commit()


## Shows the underside of the open sea only while it sits above the tide.
func set_sea_underside(on: bool) -> void:
	if _sea_underside != null:
		_sea_underside.visible = on


func _show_flats(on: bool) -> void:
	_flats_on = on
	for n in _flats_pieces:
		n.visible = on
		n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_sea_plane.visible = on and _low_sea


var _low_sea := true
var _sea_plane: MeshInstance3D
var _pools: Node3D
var _pools_dry := true


## The open sea off the end of the flats sits at a fixed height for low water.
## Once the tide's up near it the tide water takes over: two water surfaces
## that close together cut through each other in patches that flicker with
## the waves.
func set_low_sea(on: bool) -> void:
	_low_sea = on
	_sea_plane.visible = _flats_on and on
	# and its underside, for whoever swims out off the shelf
	set_sea_underside(on)


## The puddles on the flats are only there while the tide's out: under the
## sea they showed up as bright blue blobs on the bottom.
func set_pools_dry(dry: bool) -> void:
	_pools_dry = dry
	if _pools != null and is_instance_valid(_pools):
		_pools.visible = dry


## Sets a shader parameter on every copy of the mud.
func set_mud_param(param: String, value: Variant) -> void:
	for m in _mud_mats:
		m.set_shader_parameter(param, value)


## One look for every sheet of sea (the tide over the flats, the open sea off
## the shelf, the far sea), so no edge between them shows from up high.
## Clear enough to see the bottom and what stands on it a few metres down,
## going a dark deep blue where the bottom's far below.
func sea_look(m: ShaderMaterial) -> void:
	m.set_shader_parameter("shallow_color", Color(0.22, 0.7, 0.68))
	m.set_shader_parameter("deep_color", Color(0.02, 0.18, 0.34))
	m.set_shader_parameter("sparkle", 1.8)
	m.set_shader_parameter("wave_height", 0.06)
	m.set_shader_parameter("depth_fade", 10.0)
	m.set_shader_parameter("clarity", 0.88)
	m.set_shader_parameter("tint", 0.5)


func _build_sea() -> void:
	_sea_mat = Build.shader_mat("res://shaders/water.gdshader")
	sea_look(_sea_mat)
	# from the end of the flats out to the inner edge of the far sea (see
	# World._build_tide_water), which carries on from there: where the two
	# overlapped they cut through each other and the edge showed
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 150)
	plane.subdivide_width = 140
	plane.subdivide_depth = 30
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	sea.material_override = _sea_mat
	sea.position = Vector3(0, SEA_FLOOR, -155)
	_sea_plane = sea
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(sea)
	# open seabed that runs on under her wherever she sails, so the bottom
	# slides past instead of seeming to ride along with her
	_open_bed = MeshInstance3D.new()
	_open_bed.name = "OpenBed"
	_open_bed.mesh = _bed_mesh(OPEN_BED_HALF, [] as Array[Rect2])
	_open_bed.material_override = AreaArt.tex_mat("sand", Color(0.42, 0.42, 0.34), 0.3)
	_open_bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_open_bed.position.y = OPEN_BED_Y
	world_root.add_child(_open_bed)
	# its surface seen from below, for whoever swims out off the shelf at low tide
	_sea_underside = OpenSea.underside()
	# out to where the far sea's swum under too, which has no underside of its own
	(_sea_underside.mesh as PlaneMesh).size = Vector2(800, 420)
	_sea_underside.position.z = -135.0
	_sea_underside.visible = false
	sea.add_child(_sea_underside)
	_flats_pieces.append(sea)
	water_mats.append(_sea_mat)


func _build_tide_pools() -> void:
	var water := StandardMaterial3D.new()
	water.vertex_color_use_as_albedo = true
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.06
	water.metallic_specular = 0.5
	water.render_priority = 1
	var wet := StandardMaterial3D.new()
	wet.vertex_color_use_as_albedo = true
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.45
	var deep := Color(0.1, 0.24, 0.25)
	var mud := Color(0.2, 0.14, 0.09)
	var pools := Node3D.new()
	pools.name = "TidePools"
	pools.visible = _pools_dry
	_pools = pools
	_site_root.add_child(pools)
	for i in 26:
		var pos := Vector3(_rng.randf_range(-70, 70), 0.025, _rng.randf_range(-55, 50))
		if _near_play_area(pos, 9.0):
			continue
		var r := _rng.randf_range(1.2, 4.5)
		var turn := _rng.randf() * TAU
		# wet mud soaking out round the edge, then the water, both fading out
		var soak := _pool_mesh(r, i, [[0.0, Color(mud, 0.85)], [1.0, Color(mud, 0.8)], [1.45, Color(mud, 0.0)]], wet)
		soak.position = pos - Vector3(0, 0.01, 0)
		soak.rotation.y = turn
		pools.add_child(soak)
		var pool := _pool_mesh(r, i, [[0.0, Color(deep, 0.92)], [0.7, Color(deep, 0.85)], [0.96, Color(deep.lightened(0.15), 0.5)], [1.04, Color(deep.lightened(0.15), 0.0)]], water)
		pool.position = pos
		pool.rotation.y = turn
		pools.add_child(pool)
	# dig into one and it's gone with the mud
	_follow_field(pools)


## A flat wobbly puddle: rings of [how far out, colour] from the middle.
func _pool_mesh(r: float, wobble: int, rings: Array, material: Material) -> MeshInstance3D:
	var sides := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in rings.size() - 1:
		for side in sides:
			var quad: Array = []
			for corner in [[k, side], [k, side + 1], [k + 1, side], [k + 1, side + 1]]:
				var a := TAU * float(corner[1] % sides) / sides
				var out: float = r * (0.8 + 0.2 * sin(a * 3.0 + wobble) + 0.05 * sin(a * 7.0 + wobble * 2.0)) * float(rings[corner[0]][0])
				quad.append([Vector3(cos(a) * out * 1.4, 0.0, sin(a) * out), rings[corner[0]][1]])
			for v in [0, 2, 3, 0, 3, 1]:
				st.set_color(quad[v][1])
				st.add_vertex(quad[v][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _near_play_area(p: Vector3, margin: float) -> bool:
	# barge, ramp and the dig site in front of it
	return absf(p.x) < 6.0 + margin + 6.0 and p.z > -18.0 - margin and p.z < 9.0 + margin


# --- The barge ------------------------------------------------------------------------

var _custom_barge := false
var _name_labels: Array[Label3D] = []
var _barge_name := "The Optimist"
const HOUSE_NAME_Y := 2.68  # standing along the front of the wheelhouse roof


## The finished hull (with its tyres, rails and name) and plank deck panels in
## place of the built ones. Colliders stay as they are.
func _use_custom_barge(barge: Node3D, planks: Node3D) -> bool:
	var hull := Props.custom_model("barge_hull")
	if hull == null:
		return false
	for c in barge.get_children():
		if c is StaticBody3D or c == planks or c == bow_rail:
			continue
		if c is Node3D:
			(c as Node3D).visible = false
	for c in bow_rail.get_children():
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).visible = false
	var model := hull.get_child(0) as Node3D
	var rail := model.find_child("BowRail", true, false) as Node3D
	if rail != null:
		rail.owner = null
		rail.get_parent().remove_child(rail)
		bow_rail.add_child(rail)
	barge.add_child(hull)
	var deck := Props.custom_model("barge_deck")
	if deck != null:
		for c in planks.get_children():
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = false
		var k := 0
		for z in [-5.8125, -1.9375, 1.9375, 5.8125]:
			for x in [-2.375, 2.375]:
				var panel := deck if k == 0 else Props.custom_model("barge_deck")
				panel.position = Vector3(x, DECK_Y + 0.02, z)
				panel.rotation.y = PI if k % 2 == 1 else 0.0
				planks.add_child(panel)
				k += 1
	return true


## The hull's collider: the same side profile as the plating (raked bow,
## stern leaning out to the deck edge, flat bottom) carried straight across,
## so a load swung in over the bow or a sailor under the rake meets steel
## where the steel is drawn. The top is the deck, dead flat at DECK_Y.
func _hull_collider() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Hull"
	var hx := BARGE_SIZE.x * 0.5
	var pts := PackedVector3Array()
	# z, y round the profile: stern foot, bow foot, stem head, stern rail
	for zy: Vector2 in [Vector2(-7.85, -0.35), Vector2(6.63, -0.35), Vector2(8.35, DECK_Y), Vector2(-8.25, DECK_Y)]:
		pts.append(Vector3(-hx, zy.y, zy.x))
		pts.append(Vector3(hx, zy.y, zy.x))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body


func _build_barge() -> void:
	var barge := Node3D.new()
	barge.name = "Barge"
	add_child(barge)
	var hx := BARGE_SIZE.x * 0.5
	var hz := BARGE_SIZE.z * 0.5

	# hull: side profile with a raked bow (at +z) and a squarer stern under
	# the crane, extruded across. Profile x is -z once turned side-on.
	var profile := PackedVector2Array([
		Vector2(-8.4, DECK_Y - 0.02), Vector2(-6.6, -0.35), Vector2(7.7, -0.35), Vector2(8.25, DECK_Y - 0.02),
	])
	var hull := Build.extrude(profile, BARGE_SIZE.x, HULL_RED, 0.7)
	hull.rotation.y = PI / 2
	barge.add_child(hull)
	# dark bottom band and a pale stripe under the gunwale
	var band_profile := PackedVector2Array([
		Vector2(-7.35, 0.6), Vector2(-6.6, -0.35), Vector2(7.7, -0.35), Vector2(7.95, 0.6),
	])
	var band := Build.extrude(band_profile, BARGE_SIZE.x + 0.04, HULL_DARK, 0.9)
	band.rotation.y = PI / 2
	barge.add_child(band)
	for sx in [-1, 1]:
		var stripe := Build.box_mesh(Vector3(0.04, 0.18, 15.6), Color(0.92, 0.88, 0.78))
		stripe.position = Vector3(sx * (hx + 0.02), DECK_Y - 0.35, 0.05)
		barge.add_child(stripe)
		# rust streaks running down from the deck
		for i in 9:
			var h := _rng.randf_range(0.4, 1.3)
			var streak := Build.box_mesh(Vector3(0.03, h, _rng.randf_range(0.12, 0.35)), Props.RUST_DARK)
			streak.position = Vector3(sx * (hx + 0.025), DECK_Y - 0.3 - h * 0.5, _rng.randf_range(-6.5, 6.5))
			barge.add_child(streak)
		# tyre fenders
		for z in [-5.5, -2.5, 2.5, 5.5]:
			var t := Props.tire(0.42)
			t.rotation.z = PI / 2
			t.position = Vector3(sx * (hx + 0.2), DECK_Y - 0.8, z)
			barge.add_child(t)
	barge.add_child(_hull_collider())

	# deck planks
	var planks := Node3D.new()
	planks.name = "Deck"
	barge.add_child(planks)
	var plank_w := 0.5
	var count := int((BARGE_SIZE.x - 0.4) / plank_w)
	for i in count:
		var x := -hx + 0.2 + plank_w * (i + 0.5)
		var shade := DECK_WOOD.darkened(_rng.randf_range(-0.08, 0.15))
		var plank := Build.box_mesh(Vector3(plank_w - 0.04, 0.06, BARGE_SIZE.z - 0.4), shade)
		plank.position = Vector3(x, DECK_Y + 0.03, 0)
		planks.add_child(plank)
	var deck_base := Build.box_mesh(Vector3(BARGE_SIZE.x - 0.1, 0.04, BARGE_SIZE.z - 0.1), DECK_WOOD.darkened(0.55))
	deck_base.position.y = DECK_Y
	planks.add_child(deck_base)

	# bulwark rail: posts + a top rail, with an opening for the ramp
	var rail_col := Color(0.85, 0.8, 0.68)
	_rail_run(barge, Vector3(-hx + 0.1, 0, -hz + 0.1), Vector3(hx - 0.1, 0, -hz + 0.1), rail_col)
	bow_rail = Node3D.new()
	bow_rail.name = "BowRail"
	barge.add_child(bow_rail)
	_rail_run(bow_rail, Vector3(-hx + 0.1, 0, hz - 0.1), Vector3(hx - 0.1, 0, hz - 0.1), rail_col)
	_rail_run(barge, Vector3(-hx + 0.1, 0, -hz + 0.1), Vector3(-hx + 0.1, 0, hz - 0.1), rail_col)
	_rail_run(barge, Vector3(hx - 0.1, 0, -hz + 0.1), Vector3(hx - 0.1, 0, -1.6), rail_col)
	_rail_run(barge, Vector3(hx - 0.1, 0, 1.6), Vector3(hx - 0.1, 0, hz - 0.1), rail_col)
	# invisible walls along the rails so nobody (or nothing) slides off
	bow_rail.add_child(Build.static_collider(Vector3(BARGE_SIZE.x, 0.9, 0.2), Vector3(0, DECK_Y + 0.45, hz - 0.1)))
	barge.add_child(Build.static_collider(Vector3(BARGE_SIZE.x, 0.9, 0.2), Vector3(0, DECK_Y + 0.45, -hz + 0.1)))
	barge.add_child(Build.static_collider(Vector3(0.2, 0.9, BARGE_SIZE.z), Vector3(-hx + 0.1, DECK_Y + 0.45, 0)))
	barge.add_child(Build.static_collider(Vector3(0.2, 0.9, 6.3), Vector3(hx - 0.1, DECK_Y + 0.45, -4.85)))
	barge.add_child(Build.static_collider(Vector3(0.2, 0.9, 6.3), Vector3(hx - 0.1, DECK_Y + 0.45, 4.85)))

	_custom_barge = _use_custom_barge(barge, planks)

	# gangplank ramp on the starboard side, hinged at the deck edge so the
	# crew can raise it, drop it onto the mud, or lay it flat onto a quay
	ramp = Node3D.new()
	ramp.name = "Ramp"
	ramp.position = Vector3(hx, DECK_Y - 0.12, 0)
	ramp.rotation.z = RAMP_MUD
	barge.add_child(ramp)
	var body := Node3D.new()
	body.position = Vector3(3.3, 0.0, 0)
	ramp.add_child(body)
	body.add_child(Build.static_collider(Vector3(6.6, 0.3, 3.0), Vector3.ZERO))
	for i in 11:
		var board := Build.box_mesh(Vector3(0.5, 0.12, 2.8), Props.WOOD.darkened(_rng.randf_range(0.0, 0.2)))
		board.position = Vector3(-3.0 + i * 0.6, 0.1, 0)
		body.add_child(board)
	for sz in [-1.45, 1.45]:
		var side := Build.box_mesh(Vector3(6.6, 0.25, 0.12), Props.WOOD_DARK)
		side.position = Vector3(0, 0.1, sz)
		body.add_child(side)
	for sz in [-1.2, 1.2]:
		var hinge := Build.cylinder_mesh(0.08, 0.4, Color(0.25, 0.25, 0.27), 10)
		hinge.rotation.x = PI / 2
		hinge.position = Vector3(-3.25, 0.05, sz)
		body.add_child(hinge)
	var plank_model := Props.custom_model("barge_gangplank")
	if plank_model != null:
		for c in body.get_children():
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = false
		ramp.add_child(plank_model)

	_build_ladder(barge)
	_build_drop_zone(barge)
	_build_wheelhouse(barge)
	_build_bunting(barge)
	_build_deck_clutter(barge)

	var name_label := _name_label(6.6, 0.5)
	if _custom_barge:
		# on the blank board across the stern, which leans out with the plates
		var lean := atan(0.55 / 2.33)
		name_label.rotation = Vector3(lean, PI, 0)
		name_label.position = Vector3(0, 1.31, -hz - 0.131) + name_label.basis.z * 0.023
	else:
		name_label.rotation.y = PI
		name_label.position = Vector3(0, 1.1, -hz - 0.33)
		var port_label := Label3D.new()
		port_label.text = "SALTMERE HARBOUR"
		port_label.font_size = 48
		port_label.outline_size = 0
		port_label.pixel_size = 0.008
		port_label.position = Vector3(0, 0.55, -hz - 0.25)
		port_label.rotation.y = PI
		port_label.modulate = Color(0.95, 0.9, 0.78)
		barge.add_child(port_label)
	barge.add_child(name_label)
	# and on a board stood up along the front edge of the wheelhouse roof
	var board := Node3D.new()
	board.position = HOUSE_CENTER + Vector3(0, HOUSE_NAME_Y, HOUSE_HALF.y + 0.25)
	barge.add_child(board)
	board.add_child(Build.box_mesh(Vector3(3.0, 0.4, 0.04), Color(0.9, 0.85, 0.73)))
	var face := Build.box_mesh(Vector3(2.92, 0.32, 0.05), Color(0.07, 0.14, 0.22))
	face.position.z = 0.002
	board.add_child(face)
	for x: float in [-1.2, 0.0, 1.2]:
		var stay := Build.box_mesh(Vector3(0.05, 0.5, 0.03), Color(0.32, 0.31, 0.3))
		stay.position = Vector3(x, -0.05, -0.034)
		board.add_child(stay)
	var house_label := _name_label(2.76, 0.26)
	house_label.position.z = 0.034
	board.add_child(house_label)
	set_barge_name(_barge_name)


## Lettering for the barge's name, kept inside a space so wide and so high.
func _name_label(wide: float, high: float) -> Label3D:
	var l := Label3D.new()
	l.font = UIKit.heading_font()
	l.font_size = 96
	l.outline_size = 0
	l.modulate = Color(0.95, 0.9, 0.78)
	l.double_sided = false
	l.shaded = true
	l.set_meta("room", Vector2(wide, high))
	_name_labels.append(l)
	return l


## Paints the crew's name for the barge on the stern and the wheelhouse.
func set_barge_name(barge_name: String) -> void:
	_barge_name = barge_name.strip_edges()
	if _barge_name.is_empty():
		_barge_name = "The Optimist"
	for l in _name_labels:
		if is_instance_valid(l):
			l.text = _barge_name.to_upper()
			# as big as there's room for: long names come out smaller
			var room: Vector2 = l.get_meta("room")
			var inked := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
			l.pixel_size = minf(room.x / maxf(inked.x, 1.0), room.y / (l.font_size * 0.72))


## Lengthens the barge by `extra` metres with a new bow section (0 takes it
## off again). Its own
## hull section, planks, rails, colliders and a striped heavy-lift drop zone.
func set_extension(extra: float) -> void:
	var barge := get_node_or_null("Barge") as Node3D
	if barge == null:
		return
	var old := barge.get_node_or_null("Extension")
	if old != null:
		barge.remove_child(old)
		old.queue_free()
	if bow_rail != null:
		bow_rail.visible = extra <= 0.0
		for c in bow_rail.get_children():
			if c is StaticBody3D:
				for sh in c.get_children():
					if sh is CollisionShape3D:
						(sh as CollisionShape3D).disabled = extra > 0.0
	_place_wake(extra)
	var old_zone := barge.get_node_or_null("DropZone") as Node3D
	if old_zone != null:
		old_zone.visible = extra <= 0.0
	if extra <= 0.0:
		return
	var hx := BARGE_SIZE.x * 0.5
	var z0 := BARGE_SIZE.z * 0.5
	var z1 := z0 + extra
	var ext := Node3D.new()
	ext.name = "Extension"
	barge.add_child(ext)
	# hull section: profile x is -z once the extrusion is turned side-on
	var profile := PackedVector2Array([
		Vector2(-(z0 - 0.4), DECK_Y - 0.02), Vector2(-(z0 - 0.9), 0.15),
		Vector2(-(z1 - 1.3), 0.15), Vector2(-(z1 + 0.15), DECK_Y - 0.02),
	])
	var hull := Build.extrude(profile, BARGE_SIZE.x - 0.3, HULL_RED.darkened(0.08), 0.75)
	hull.rotation.y = PI / 2
	ext.add_child(hull)
	var band_profile := PackedVector2Array([
		Vector2(-(z0 - 0.7), 0.85), Vector2(-(z0 - 0.9), 0.15),
		Vector2(-(z1 - 1.3), 0.15), Vector2(-(z1 - 0.65), 0.85),
	])
	var band := Build.extrude(band_profile, BARGE_SIZE.x - 0.26, HULL_DARK, 0.9)
	band.rotation.y = PI / 2
	ext.add_child(band)
	# weld seam and bolt heads where the new section meets the old bow
	for sx in [-1, 1]:
		var seam := Build.box_mesh(Vector3(0.05, 1.7, 0.12), Props.RUST_DARK)
		seam.position = Vector3(sx * (hx - 0.13), DECK_Y - 0.9, z0 + 0.05)
		ext.add_child(seam)
		for i in 6:
			var bolt := Build.cylinder_mesh(0.045, 0.05, Color(0.3, 0.28, 0.26), 6)
			bolt.rotation.z = PI / 2
			bolt.position = Vector3(sx * (hx - 0.11), DECK_Y - 0.25 - i * 0.26, z0 + 0.22)
			ext.add_child(bolt)
		var stripe := Build.box_mesh(Vector3(0.04, 0.18, extra - 0.6), Color(0.92, 0.88, 0.78))
		stripe.position = Vector3(sx * (hx - 0.13), DECK_Y - 0.35, (z0 + z1) * 0.5 - 0.2)
		ext.add_child(stripe)
		var t := Props.tire(0.42)
		t.rotation.z = PI / 2
		t.position = Vector3(sx * (hx + 0.05), DECK_Y - 0.8, z1 - 1.6)
		ext.add_child(t)
	# steel deck plate (different from the wooden planks so it reads as new)
	var plate := Build.box_mesh(Vector3(BARGE_SIZE.x - 0.3, 0.08, extra + 0.1), Color(0.42, 0.42, 0.4), 0.6)
	plate.position = Vector3(0, DECK_Y + 0.02, (z0 + z1) * 0.5 - 0.05)
	ext.add_child(plate)
	var tread := Color(0.36, 0.36, 0.35)
	var rows := int(extra / 0.5)
	for i in rows:
		var bar := Build.box_mesh(Vector3(BARGE_SIZE.x - 0.6, 0.02, 0.05), tread, 0.5)
		bar.position = Vector3(0, DECK_Y + 0.07, z0 + 0.25 + i * 0.5)
		ext.add_child(bar)
	# heavy-lift drop zone: black and yellow hazard border, painted on
	var zx := 8.8
	var zz := extra - 0.8
	var zc := Vector3(0, DECK_Y + 0.02, (z0 + z1) * 0.5)
	for side in 4:
		var length := zx if side < 2 else zz
		var at := zc + (Vector3(0, 0, (zz * 0.5) * (1 if side == 0 else -1)) if side < 2
			else Vector3((zx * 0.5) * (1 if side == 2 else -1), 0, 0))
		ext.add_child(_hazard_paint(at, length, 0.18, side >= 2, 0.5))
	var label := Label3D.new()
	label.text = "BIG LOADS"
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = 0.01
	label.modulate = Color(0.95, 0.75, 0.1, 0.85)
	label.rotation.x = -PI / 2
	label.position = zc + Vector3(0, 0.005, 0)
	ext.add_child(label)
	# rails round the new section and walls to match
	var rail_col := Color(0.85, 0.8, 0.68)
	_rail_run(ext, Vector3(-hx + 0.1, 0, z0 - 0.1), Vector3(-hx + 0.1, 0, z1 - 0.1), rail_col)
	_rail_run(ext, Vector3(hx - 0.1, 0, z0 - 0.1), Vector3(hx - 0.1, 0, z1 - 0.1), rail_col)
	# the bow rail leaves a gap for the excavator ramp; the ramp (or a chain,
	# before there's a digger aboard) closes it
	var gap_a := RAMP_GAP_X - RAMP_GAP_HALF
	var gap_b := RAMP_GAP_X + RAMP_GAP_HALF
	_rail_run(ext, Vector3(-hx + 0.1, 0, z1 - 0.1), Vector3(gap_a, 0, z1 - 0.1), rail_col)
	_rail_run(ext, Vector3(gap_b, 0, z1 - 0.1), Vector3(hx - 0.1, 0, z1 - 0.1), rail_col)
	ext.add_child(Build.static_collider(Vector3(BARGE_SIZE.x, 2.0, extra), Vector3(0, 1.0, (z0 + z1) * 0.5), "ExtensionHull"))
	var left_w := gap_a + hx
	ext.add_child(Build.static_collider(Vector3(left_w, 0.9, 0.2), Vector3(-hx + left_w * 0.5, DECK_Y + 0.45, z1 - 0.1)))
	var right_w := hx - gap_b
	ext.add_child(Build.static_collider(Vector3(right_w, 0.9, 0.2), Vector3(hx - right_w * 0.5, DECK_Y + 0.45, z1 - 0.1)))
	ext.add_child(Build.static_collider(Vector3(0.2, 0.9, extra), Vector3(-hx + 0.1, DECK_Y + 0.45, (z0 + z1) * 0.5)))
	ext.add_child(Build.static_collider(Vector3(0.2, 0.9, extra), Vector3(hx - 0.1, DECK_Y + 0.45, (z0 + z1) * 0.5)))
	# sternlight on a short pole
	var pole := Build.cylinder_mesh(0.05, 1.6, rail_col, 6)
	pole.position = Vector3(hx - 0.4, DECK_Y + 0.8, z1 - 0.3)
	ext.add_child(pole)
	var lamp := Build.sphere_mesh(0.12, Color(1.0, 0.95, 0.8), 8)
	lamp.position = pole.position + Vector3(0, 0.85, 0)
	ext.add_child(lamp)
	# the finished bow section, if there's one for this length
	var bow := Props.custom_model("barge_bow_%d" % roundi(extra))
	if bow != null:
		for c in ext.get_children():
			if not c is StaticBody3D:
				(c as Node3D).visible = false
		ext.add_child(bow)
	_one_deck(ext, extra)


## The bow section planked over like the rest of the deck, and one drop zone
## running from the wheelhouse right up to the bow, so it reads as one barge.
func _one_deck(ext: Node3D, extra: float) -> void:
	var z0 := BARGE_SIZE.z * 0.5
	var z1 := z0 + extra
	var rows := maxi(roundi(extra / 3.875), 1)
	var deep := extra / rows
	var k := 0
	for r in rows:
		for x in [-2.375, 2.375]:
			var panel := Props.custom_model("barge_deck")
			if panel == null:
				panel = Build.box_mesh(Vector3(4.7, 0.06, deep - 0.04), Color(0.55, 0.4, 0.26))
				panel = Build.with_pattern(panel, Build.Pattern.WOOD)
			panel.position = Vector3(x, DECK_Y + 0.05, z0 + deep * (r + 0.5))
			panel.scale = Vector3(1.0, 1.0, deep / 3.875)
			panel.rotation.y = PI if k % 2 == 1 else 0.0
			ext.add_child(panel)
			k += 1
	var start := 3.3 - 2.6  # where the old drop zone began, off the wheelhouse front
	var sx := 7.0
	var sz := z1 - 0.5 - start
	var center := Vector3(0, DECK_Y + 0.07, start + sz * 0.5)
	var zone := Node3D.new()
	zone.name = "BigDropZone"
	zone.position = center
	ext.add_child(zone)
	for side in 4:
		var length := sx if side < 2 else sz
		var at: Vector3
		match side:
			0: at = Vector3(0, 0, -sz * 0.5)
			1: at = Vector3(0, 0, sz * 0.5)
			2: at = Vector3(-sx * 0.5, 0, 0)
			_: at = Vector3(sx * 0.5, 0, 0)
		zone.add_child(_hazard_paint(at + Vector3(0, -0.05, 0), length, 0.3, side >= 2, 0.5))
	var label := Label3D.new()
	label.text = "DROP SALVAGE HERE"
	label.font_size = 80
	label.outline_size = 0
	label.pixel_size = 0.008
	label.rotation_degrees = Vector3(-90, 0, 0)
	label.position = Vector3(0, 0.1, sz * 0.5 - 1.6)
	label.modulate = Color(0.98, 0.78, 0.15, 0.85)
	zone.add_child(label)


func _rail_run(parent: Node3D, a: Vector3, b: Vector3, color: Color) -> void:
	var length := a.distance_to(b)
	var posts := maxi(2, int(length / 1.6) + 1)
	for i in posts:
		var p := a.lerp(b, float(i) / (posts - 1))
		var post := Build.cylinder_mesh(0.05, 0.8, color, 6)
		post.position = p + Vector3(0, DECK_Y + 0.4, 0)
		parent.add_child(post)
	var rail := Build.cylinder_mesh(0.055, length, color, 6)
	rail.position = (a + b) * 0.5 + Vector3(0, DECK_Y + 0.82, 0)
	if absf(b.x - a.x) > absf(b.z - a.z):
		rail.rotation.z = PI / 2
	else:
		rail.rotation.x = PI / 2
	parent.add_child(rail)
	var mid := Build.cylinder_mesh(0.035, length, color.darkened(0.15), 6)
	mid.position = rail.position - Vector3(0, 0.38, 0)
	mid.rotation = rail.rotation
	parent.add_child(mid)


## A strip of black and yellow hazard paint, projected onto whatever planks
## are under it so it never pokes through or floats above them.
static func _hazard_paint(at: Vector3, length: float, width: float, along_z: bool, square: float) -> Node3D:
	var n := maxi(int(round(length / square)), 1)
	var px := 48
	var img := Image.create(n * px, maxi(int(px * width / (length / n)), 8), false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 31 + int(width * 100.0)
	for x in img.get_width():
		var yellow := (x / px) % 2 == 0
		var base := Color(0.98, 0.78, 0.15) if yellow else Color(0.1, 0.1, 0.1)
		for y in img.get_height():
			# a bit of wear so it reads as paint on wood, not plastic
			var worn := rng.randf() < 0.05
			var c := base.lerp(Color(0.45, 0.33, 0.2), 0.5) if worn else base
			img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0 if rng.randf() < 0.02 else 0.95))
	img.generate_mipmaps()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		# old cards can't project paint, so it's laid just on top
		var strip := PlaneMesh.new()
		strip.size = Vector2(length, width)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.9
		strip.material = mat
		var m := MeshInstance3D.new()
		m.mesh = strip
		m.position = at + Vector3(0, 0.065, 0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if along_z:
			m.rotation.y = PI / 2
		return m
	var d := Decal.new()
	d.texture_albedo = ImageTexture.create_from_image(img)
	d.size = Vector3(length, 0.3, width)
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.normal_fade = 0.6
	d.position = at
	if along_z:
		d.rotation.y = PI / 2
	return d


## Steel boarding ladder bolted down the port side, from below the keel band
## up to a pair of grab hoops over the rail: the way back aboard for anyone in
## the water when the gangplank's up.
func _build_ladder(barge: Node3D) -> void:
	var steel := Color(0.78, 0.74, 0.3)
	var ladder := Node3D.new()
	ladder.name = "Ladder"
	ladder.position = Vector3(-BARGE_SIZE.x * 0.5 - 0.14, 0, LADDER_Z)
	barge.add_child(ladder)
	var foot := -0.3
	var head := DECK_Y + 1.05
	for sz in [-0.24, 0.24]:
		var stile := Build.cylinder_mesh(0.03, head - foot, steel, 8)
		stile.position = Vector3(0, (head + foot) * 0.5, sz)
		ladder.add_child(stile)
		# the hoop over the rail, back down to the deck
		var over := Build.cylinder_mesh(0.03, 0.5, steel, 8)
		over.rotation.z = PI / 2
		over.position = Vector3(0.25, head, sz)
		ladder.add_child(over)
		var down := Build.cylinder_mesh(0.03, 1.05, steel, 8)
		down.position = Vector3(0.5, DECK_Y + 0.525, sz)
		ladder.add_child(down)
		for y in [0.3, 1.3]:
			var stay := Build.box_mesh(Vector3(0.14, 0.04, 0.05), HULL_DARK)
			stay.position = Vector3(0.07, y, sz)
			ladder.add_child(stay)
	var y := foot + 0.15
	while y < DECK_Y:
		var rung := Build.cylinder_mesh(0.022, 0.48, steel.darkened(0.15), 6)
		rung.rotation.x = PI / 2
		rung.position = Vector3(0, y, 0)
		ladder.add_child(rung)
		y += 0.3


func _build_drop_zone(barge: Node3D) -> void:
	# striped box on the deck; the stern behind it is where the junk heap grows
	var center := Vector3(0, DECK_Y + 0.07, 3.3)  # world.DROP_Z: a walkway's width off the wheelhouse
	var sx := 7.0
	var sz := 5.2
	var stripes := Node3D.new()
	stripes.name = "DropZone"
	stripes.position = center
	barge.add_child(stripes)
	for side in 4:
		var length := sx if side < 2 else sz
		var at: Vector3
		match side:
			0: at = Vector3(0, 0, -sz * 0.5)
			1: at = Vector3(0, 0, sz * 0.5)
			2: at = Vector3(-sx * 0.5, 0, 0)
			_: at = Vector3(sx * 0.5, 0, 0)
		stripes.add_child(_hazard_paint(at + Vector3(0, -0.05, 0), length, 0.3, side >= 2, 0.5))
	var label := Label3D.new()
	label.text = "DROP SALVAGE HERE"
	label.font_size = 80
	label.outline_size = 0
	label.pixel_size = 0.006
	label.rotation_degrees = Vector3(-90, 0, 0)
	label.position = Vector3(0, 0.02, 2.0)
	label.modulate = Color(0.98, 0.78, 0.15, 0.85)
	stripes.add_child(label)


## Strings of flags from the wheelhouse roof out to the rails, plus a pennant
## on a pole. They flap about in _process.
func _build_bunting(barge: Node3D) -> void:
	var top := HOUSE_CENTER + Vector3(0, 3.6, 0)
	var pole := Build.cylinder_mesh(0.04, 1.2, Color(0.9, 0.88, 0.82), 6)
	pole.position = top - Vector3(0, 0.6, 0)
	barge.add_child(pole)
	var pennant := Build.box_mesh(Vector3(0.02, 0.32, 0.6), Color(0.95, 0.25, 0.2))
	pennant.position = top + Vector3(0, -0.2, 0.3)
	barge.add_child(pennant)
	_flags.append(pennant)
	# the lines run out to tall flag poles at the rail corners, well over
	# everyone's heads, and the flags hang off the line itself
	var ends := [
		Vector3(-4.85, DECK_Y + 2.7, -7.85), Vector3(4.85, DECK_Y + 2.7, -7.85),
		Vector3(-4.85, DECK_Y + 2.7, 7.85), Vector3(4.85, DECK_Y + 2.7, 7.85),
	]
	var colors := [Color(0.95, 0.25, 0.2), Color(1.0, 0.8, 0.15), Color(0.2, 0.55, 0.95), Color(0.3, 0.8, 0.35), Color(0.98, 0.98, 0.95)]
	var k := 0
	for e in ends:
		var corner_pole := Build.cylinder_mesh(0.035, 2.75, Color(0.9, 0.88, 0.82), 6)
		corner_pole.position = Vector3(e.x, DECK_Y + 1.375, e.z)
		barge.add_child(corner_pole)
		var a: Vector3 = top
		var b: Vector3 = e
		var length := a.distance_to(b)
		var n := int(length / 0.55)
		var sag := func(t: float) -> Vector3:
			var p := a.lerp(b, t)
			p.y -= sin(t * PI) * length * 0.035
			return p
		var dir := b - a
		for i in range(0, n):
			var p0: Vector3 = sag.call(float(i) / n)
			var p1: Vector3 = sag.call(float(i + 1) / n)
			var seg := Build.cylinder_mesh(0.008, 1.0, Color(0.9, 0.9, 0.85), 4)
			var up := (p1 - p0).normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
			seg.transform = Transform3D(Basis(side, up * p0.distance_to(p1), side.cross(up)), (p0 + p1) * 0.5)
			barge.add_child(seg)
			if i == 0:
				continue
			var flag := Node3D.new()
			flag.position = p0
			flag.rotation.y = atan2(dir.x, dir.z)
			barge.add_child(flag)
			var tri := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.26, 0.3, 0.015)
			tri.mesh = pm
			tri.rotation.z = PI  # point down
			tri.position.y = -0.15
			tri.material_override = Build.mat(colors[k % colors.size()], 0.7)
			tri.rotation.y = PI / 2
			flag.add_child(tri)
			_flags.append(flag)
			k += 1


## Walk-in wheelhouse: glass all round so whoever's at the wheel can see where
## the barge is going, a door on the starboard side, the wheel and a little
## console inside.
const HOUSE_CENTER := Vector3(-2.9, DECK_Y, -2.25)
const HOUSE_HALF := Vector2(1.7, 2.15)  # x, z
## the corner by the crane is cut off between (hx, y) and (x, -hz), so the cab
## can swing past
const HOUSE_CUT := Vector2(0.05, -0.45)
const HOUSE_DOOR := Vector2(0.83, 1.98)  # z range of the door gap, local (clear of the bell)
const WALL_H := 2.4


func _build_wheelhouse(barge: Node3D) -> void:
	var house := Node3D.new()
	house.name = "Wheelhouse"
	house.position = HOUSE_CENTER
	barge.add_child(house)
	var white := Color(0.92, 0.9, 0.84)
	var trim := Color(0.2, 0.45, 0.65)
	var hx := HOUSE_HALF.x
	var hz := HOUSE_HALF.y
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.88, 0.95, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.03
	glass.metallic = 0.2
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sill := 1.05
	var head := 2.12
	# walls as runs of panels: solid below the sill and above the head, glass between
	var runs := [
		[Vector3(-hx, 0, -hz), Vector3(HOUSE_CUT.x, 0, -hz)],   # stern
		[Vector3(-hx, 0, hz), Vector3(hx, 0, hz)],     # bow
		[Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz)],   # port
		[Vector3(hx, 0, HOUSE_CUT.y), Vector3(hx, 0, HOUSE_DOOR.x)],  # starboard, ahead of the door
		[Vector3(hx, 0, HOUSE_DOOR.y), Vector3(hx, 0, hz)],   # starboard, behind it
	]
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var size_of := func(h: float, t: float) -> Vector3:
			return Vector3(length + 0.08, h, t) if along_x else Vector3(t, h, length + 0.08)
		var low := Build.box_mesh(size_of.call(sill, 0.1), white)
		low.position = mid + Vector3(0, sill * 0.5, 0)
		house.add_child(low)
		var top := Build.box_mesh(size_of.call(WALL_H - head, 0.1), white)
		top.position = mid + Vector3(0, (head + WALL_H) * 0.5, 0)
		house.add_child(top)
		var stripe := Build.box_mesh(size_of.call(0.12, 0.12), trim)
		stripe.position = mid + Vector3(0, sill - 0.06, 0)
		house.add_child(stripe)
		var pane := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size_of.call(head - sill, 0.02)
		pane.mesh = bm
		pane.material_override = glass
		pane.position = mid + Vector3(0, (sill + head) * 0.5, 0)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		house.add_child(pane)
		# window mullions
		var panes := maxi(1, int(round(length / 0.9)))
		for k in panes + 1:
			var p := a.lerp(b, float(k) / panes)
			var post := Build.box_mesh(Vector3(0.07, head - sill, 0.07), trim)
			post.position = p + Vector3(0, (sill + head) * 0.5, 0)
			house.add_child(post)
		# wall colliders: no overlap into the doorway
		var solid: Vector3 = size_of.call(WALL_H, 0.12)
		if along_x:
			solid.x -= 0.08
		else:
			solid.z -= 0.08
		barge.add_child(Build.static_collider(solid, HOUSE_CENTER + mid + Vector3(0, WALL_H * 0.5, 0)))
	# the cut corner
	var cut_a := Vector3(HOUSE_CUT.x, 0, -hz)
	var cut_b := Vector3(hx, 0, HOUSE_CUT.y)
	var cut := Build.static_collider(Vector3(cut_a.distance_to(cut_b), WALL_H, 0.12), HOUSE_CENTER + (cut_a + cut_b) * 0.5 + Vector3(0, WALL_H * 0.5, 0))
	cut.rotation.y = -atan2(cut_b.z - cut_a.z, cut_b.x - cut_a.x)
	barge.add_child(cut)
	# the curio cabinet: along the port wall, across the corner, then the stern
	barge.add_child(Build.static_collider(Vector3(1.75, 2.2, 0.36), HOUSE_CENTER + Vector3(-0.82, 1.1, -hz + 0.22)))
	barge.add_child(Build.static_collider(Vector3(0.36, 2.2, 1.05), HOUSE_CENTER + Vector3(-hx + 0.22, 1.1, -1.27)))
	var cabinet_corner := Build.static_collider(Vector3(0.46, 2.2, 0.3), HOUSE_CENTER + Vector3(-1.31, 1.1, -1.76))
	cabinet_corner.rotation.y = PI / 4
	barge.add_child(cabinet_corner)
	# chart table
	barge.add_child(Build.static_collider(Vector3(0.7, 0.98, 1.1), HOUSE_CENTER + Vector3(-hx + 0.4, 0.49, -0.13)))
	# door frame and an open door swung back against the wall
	var door_mid := (HOUSE_DOOR.x + HOUSE_DOOR.y) * 0.5
	var lintel := Build.box_mesh(Vector3(0.14, WALL_H - 2.0, HOUSE_DOOR.y - HOUSE_DOOR.x + 0.1), white)
	lintel.position = Vector3(hx, (2.0 + WALL_H) * 0.5, door_mid)
	house.add_child(lintel)
	var door := Build.box_mesh(Vector3(0.82, 1.9, 0.05), trim)
	door.position = Vector3(hx + 0.42, 0.97, HOUSE_DOOR.y + 0.03)
	house.add_child(door)
	var porthole := Build.torus_mesh(0.12, 0.18, Color(0.85, 0.68, 0.3))
	porthole.rotation.x = PI / 2
	porthole.position = door.position + Vector3(0, 0.45, 0.04)
	house.add_child(porthole)
	var step := Build.box_mesh(Vector3(0.4, 0.06, 1.0), Color(0.3, 0.3, 0.3))
	step.position = Vector3(hx + 0.2, 0.03, door_mid)
	house.add_child(step)
	# roof with an overhang, plus a wooden floor inside
	var roof := Build.box_mesh(Vector3(hx * 2.0 + 0.5, 0.15, hz * 2.0 + 0.5), trim)
	roof.position.y = WALL_H + 0.08
	house.add_child(roof)
	barge.add_child(Build.static_collider(Vector3(hx * 2.0 + 0.5, 0.15, hz * 2.0 + 0.5), HOUSE_CENTER + Vector3(0, WALL_H + 0.08, 0)))
	# the funnel on top
	barge.add_child(Build.static_collider(Vector3(0.6, 1.2, 0.6), HOUSE_CENTER + Vector3(-0.97, WALL_H + 0.75, 0.48)))
	var floor_mesh := Build.box_mesh(Vector3(hx * 2.0 - 0.1, 0.03, hz * 2.0 - 0.1), DECK_WOOD.lightened(0.1))
	floor_mesh.position.y = 0.075
	house.add_child(floor_mesh)
	# console under the bow windows: dials, a radio, a mug
	var console := Build.box_mesh(Vector3(hx * 2.0 - 0.3, 0.9, 0.45), Color(0.35, 0.28, 0.2))
	console.position = Vector3(0, 0.45, hz - 0.3)
	house.add_child(console)
	var top_board := Build.box_mesh(Vector3(hx * 2.0 - 0.25, 0.05, 0.55), Color(0.5, 0.38, 0.25))
	top_board.position = Vector3(0, 0.92, hz - 0.32)
	top_board.rotation.x = -0.25
	house.add_child(top_board)
	for k in 3:
		var dial := Build.cylinder_mesh(0.08, 0.02, Color(0.95, 0.93, 0.85), 14)
		dial.rotation.x = PI / 2 - 0.25
		dial.position = Vector3(-0.6 - k * 0.22, 0.98, hz - 0.28)
		house.add_child(dial)
	var radio := Build.box_mesh(Vector3(0.4, 0.22, 0.25), Color(0.2, 0.2, 0.2))
	radio.position = Vector3(1.05, 1.06, hz - 0.3)
	radio.name = "Radio"
	house.add_child(radio)
	radio_spot = radio
	var mug := Build.cylinder_mesh(0.045, 0.1, Color(0.9, 0.3, 0.25), 10)
	mug.position = Vector3(0.55, 1.0, hz - 0.35)
	house.add_child(mug)
	# chart table at the back, away from the bow windows
	var table := Build.box_mesh(Vector3(1.1, 0.06, 0.7), Color(0.5, 0.38, 0.25))
	table.position = Vector3(-0.9, 0.95, -hz + 0.45)
	house.add_child(table)
	var chart := Build.box_mesh(Vector3(0.8, 0.01, 0.5), Color(0.92, 0.86, 0.68))
	chart.position = table.position + Vector3(0, 0.04, 0)
	house.add_child(chart)
	for lx in [-0.45, 0.45]:
		var leg := Build.box_mesh(Vector3(0.06, 0.92, 0.06), Color(0.4, 0.3, 0.2))
		leg.position = table.position + Vector3(lx, -0.47, -0.25)
		house.add_child(leg)
	# the console's collider stops short of the starboard end so there's room
	# to turn in through the door
	barge.add_child(Build.static_collider(Vector3(hx * 2.0 - 1.3, 0.9, 0.45), HOUSE_CENTER + console.position - Vector3(0.5, 0, 0)))
	var shell_count := house.get_child_count()
	# warm light inside
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 0.9
	lamp.omni_range = 3.5
	lamp.position = Vector3(0, 2.1, 0)
	house.add_child(lamp)
	var bulb := Build.sphere_mesh(0.07, Color(1.0, 0.95, 0.8), 8)
	bulb.position = Vector3(0, 2.25, 0)
	house.add_child(bulb)
	# funnel with smoke
	var funnel := Build.cylinder_mesh(0.3, 1.3, Color(0.15, 0.15, 0.15), 10)
	funnel.position = Vector3(-1.0, WALL_H + 0.8, 0.6)
	house.add_child(funnel)
	var band := Build.cylinder_mesh(0.31, 0.25, Color(0.85, 0.25, 0.15), 10)
	band.position = Vector3(-1.0, WALL_H + 1.1, 0.6)
	house.add_child(band)
	# from just inside the mouth of the funnel
	house.add_child(_smoke(Vector3(-1.0, WALL_H + 0.9, 0.6)))
	# horn and radio mast
	var mast := Build.cylinder_mesh(0.04, 2.2, Color(0.3, 0.3, 0.3), 6)
	mast.position = Vector3(1.0, WALL_H + 1.2, -0.8)
	house.add_child(mast)
	var flag := Build.box_mesh(Vector3(0.02, 0.4, 0.65), Color(0.85, 0.2, 0.15))
	flag.position = Vector3(1.0, WALL_H + 2.05, -1.15)
	house.add_child(flag)
	_flags.append(flag)
	var horn := Build.cylinder_mesh(0.06, 0.4, Color(0.75, 0.6, 0.3), 8, 0.15)
	horn.position = Vector3(0.4, WALL_H + 0.68, hz + 0.2)
	horn.rotation.x = PI / 2
	house.add_child(horn)
	# lifebuoys on the outside
	var lb := Props.lifebuoy()
	lb.position = Vector3(0.0, 0.62, hz + 0.08)
	house.add_child(lb)
	var lb2 := Props.lifebuoy()
	lb2.position = Vector3(-hx - 0.08, 0.62, 0.0)
	lb2.rotation.y = PI / 2
	house.add_child(lb2)
	# the finished wheelhouse model replaces walls, roof, floor, console and
	# chart table; the lamp, funnel, mast, horn and rings stay
	var custom := Props.custom_model("barge_wheelhouse")
	if custom != null:
		for i in shell_count:
			var c := house.get_child(i)
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = false
		# the model has its own funnel, mast, horn, rings and lamp
		for extra in [bulb, funnel, band, mast, horn, lb, lb2]:
			(extra as Node3D).visible = false
		house.add_child(custom)


## Diesel exhaust off the funnel: soft sooty puffs that leave the stack dark
## and thin out pale and wide as the breeze takes them.
func _smoke(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 46
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3(0.15, 1, 0.1)
	p.spread = 8.0
	p.gravity = Vector3(0.7, 0.35, 0.3)  # drifts off downwind as it rises
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.6
	p.damping_min = 0.4
	p.damping_max = 0.7
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -20.0
	p.angular_velocity_max = 20.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.3, 1.2))
	curve.add_point(Vector2(1, 3.2))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.04, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(0.09, 0.09, 0.09, 0.0), Color(0.12, 0.115, 0.11, 0.75),
		Color(0.3, 0.29, 0.28, 0.45), Color(0.62, 0.61, 0.6, 0.0)])
	p.color_ramp = grad
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _smoke_puff()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static var _puff: ImageTexture

## A soft, lumpy round of smoke: cloudy noise fading out to the edge.
static func _smoke_puff() -> ImageTexture:
	if _puff != null:
		return _puff
	var n := 96
	var noise := FastNoiseLite.new()
	noise.seed = 17
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var cloud := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - smoothstep(0.35, 1.0, d)) * (0.45 + cloud * 0.9) - 0.1, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.85 + cloud * 0.15, 0.85 + cloud * 0.15, 0.85 + cloud * 0.15, a))
	img.generate_mipmaps()
	_puff = ImageTexture.create_from_image(img)
	return _puff


func _build_deck_clutter(barge: Node3D) -> void:
	var hx := BARGE_SIZE.x * 0.5
	var hz := BARGE_SIZE.z * 0.5
	# barrels by the stern rail
	var barrel_spots := [Vector3(-4.1, 0, 7.2), Vector3(-3.45, 0, 7.3), Vector3(-4.0, 0, 6.55), Vector3(4.1, 0, 7.25)]
	for i in barrel_spots.size():
		var b := Kit.make(Props.PH + "wine_barrel_01/wine_barrel_01.gltf", 0.95, Kit.HEIGHT)
		b.position = barrel_spots[i] + Vector3(0, DECK_Y + 0.06, 0)
		b.rotation.y = _rng.randf() * TAU
		barge.add_child(b)
		barge.add_child(Build.static_collider(Vector3(0.64, 0.9, 0.64), b.position + Vector3(0, 0.45, 0)))
	# crates at the bow corners, clear of the crane's turntable
	var crate_spots := [["a", Vector3(-4.0, 0, -7.0)], ["b", Vector3(-3.15, 0, -7.1)], ["c", Vector3(4.0, 0, -7.0)]]
	for cs: Array in crate_spots:
		var c := Props.custom_model("deck_crate_" + cs[0])
		if c == null:
			c = Kit.make("medieval/decoration/props/crate_A_big.gltf", 0.8, Kit.WIDTH)
		c.position = cs[1] + Vector3(0, DECK_Y + 0.06, 0)
		c.rotation.y = _rng.randf_range(-0.1, 0.1)
		barge.add_child(c)
		barge.add_child(Build.static_collider(Vector3(0.8, 0.8, 0.8), c.position + Vector3(0, 0.4, 0)))
	var top := Props.custom_model("deck_crate_small")
	if top == null:
		top = Kit.make("medieval/decoration/props/crate_B_small.gltf", 0.6, Kit.WIDTH)
	top.position = Vector3(-3.6, DECK_Y + 0.86, -7.05)
	top.rotation.y = 0.4
	barge.add_child(top)
	var top_solid := Build.static_collider(Vector3(0.56, 0.5, 0.56), top.position + Vector3(0, 0.25, 0))
	top_solid.rotation.y = 0.4
	barge.add_child(top_solid)
	# mooring ropes, the deck hose by the bow rail, bucket, shovels
	for spot in [Vector3(4.0, 0, 6.2), Vector3(-4.2, 0, -5.6), Vector3(1.8, 0, -7.2)]:
		var coil: Node3D = Props.custom_model("deck_hose") if is_equal_approx(spot.x, 1.8) else null
		if coil == null:
			coil = Props.rope_coil()
		coil.position = spot + Vector3(0, DECK_Y + 0.06, 0)
		coil.rotation.y = spot.z
		barge.add_child(coil)
	var bucket := Props.custom_model("deck_bucket")
	if bucket == null:
		bucket = Kit.make("medieval/decoration/props/bucket_water.gltf", 0.45, Kit.HEIGHT)
	bucket.position = Vector3(3.3, DECK_Y + 0.06, 7.3)
	barge.add_child(bucket)
	barge.add_child(Build.static_collider(Vector3(0.36, 0.42, 0.36), bucket.position + Vector3(0, 0.21, 0)))
	# spare shovels stood in a rack against the starboard rail
	var rack := Node3D.new()
	rack.name = "ShovelRack"
	rack.position = Vector3(hx - 0.35, DECK_Y, 4.7)
	rack.rotation.y = -PI / 2
	barge.add_child(rack)
	var frame := Props.custom_model("deck_rack")
	if frame != null:
		rack.add_child(frame)
	else:
		var rack_wood := Color(0.42, 0.3, 0.2)
		var trough := Build.box_mesh(Vector3(1.0, 0.22, 0.3), rack_wood)
		trough.position = Vector3(0, 0.11, 0)
		rack.add_child(trough)
		var bar := Build.box_mesh(Vector3(1.0, 0.08, 0.08), rack_wood)
		bar.position = Vector3(0, 0.95, 0.08)
		rack.add_child(bar)
		for px in [-0.48, 0.48]:
			var post := Build.box_mesh(Vector3(0.07, 1.0, 0.07), rack_wood.darkened(0.15))
			post.position = Vector3(px, 0.5, 0.08)
			rack.add_child(post)
	for i in 3:
		var sh := Props.shovel()
		sh.position = Vector3(-0.3 + i * 0.3, 0.2, 0.0)
		sh.rotation = Vector3(-0.08, 0, 0)
		rack.add_child(sh)
	rack.add_child(Build.static_collider(Vector3(1.04, 1.0, 0.3), Vector3(0, 0.5, 0)))
	# stern lamp posts
	for sx in [-1, 1]:
		var foot := Vector3(sx * (hx - 0.35), DECK_Y, hz - 0.35)
		var pole := Props.custom_model("deck_lamp")
		if pole == null:
			pole = Build.cylinder_mesh(0.05, 2.4, Color(0.2, 0.2, 0.2), 6)
			pole.position.y = 1.2
		pole.position += foot
		barge.add_child(pole)
		barge.add_child(Build.static_collider(Vector3(0.14, 2.5, 0.14), foot + Vector3(0, 1.25, 0)))
		var bulb := Build.sphere_mesh(0.14, Color(1, 0.85, 0.5), 8)
		bulb.material_override = Build.emissive(Color(1.0, 0.8, 0.45), 4.0)
		bulb.position = foot + Vector3(0, 2.45, 0)
		barge.add_child(bulb)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.8, 0.5)
		light.light_energy = 0.8
		light.omni_range = 5.0
		light.position = bulb.position
		barge.add_child(light)


# --- Harbour and town ---------------------------------------------------------------

## A bank sloping from the land's edge (z = `edge`, 3.4 up) down under the
## sea, between x0 and x1: sand with a ragged crest and rocks along its foot.
func _shore_bank(parent: Node3D, x0: float, x1: float, edge: float, _unused: bool) -> void:
	var pts: Array = []
	var n := maxi(2, int((x1 - x0) / 3.0))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var run := 14.0 + _rng.randf_range(-3.0, 3.0)
		pts.append([Vector3(x, 3.45, edge + 1.5), Vector3(x, 3.2 + _rng.randf_range(-0.15, 0.1), edge - 0.6),
			Vector3(x, 1.0 + _rng.randf_range(-0.3, 0.3), edge - run * 0.55), Vector3(x, -1.8, edge - run)])
	_bank_mesh(parent, pts)
	var stone := AreaArt.rock_material("stone", Color(0.72, 0.7, 0.66))
	for i in int((x1 - x0) / 2.2):
		var x := _rng.randf_range(x0, x1)
		var z := edge - _rng.randf_range(4.0, 15.0)
		var big := _rng.randf_range(0.9, 2.6)
		AreaArt.boulder(parent, Vector3(x, lerpf(2.6, -0.8, (edge - z) / 15.0), z), Vector3(big * 1.3, big * 0.8, big), _rng.randi(), stone)


## The same bank down one end of the land (x = `x`, from z0 to z1), facing
## `side` (-1 west, +1 east).
func _shore_bank_end(parent: Node3D, x: float, z0: float, z1: float, side: float) -> void:
	var pts: Array = []
	var n := maxi(2, int((z1 - z0) / 3.0))
	for i in n + 1:
		var z := lerpf(z0, z1, float(i) / n)
		var run := 14.0 + _rng.randf_range(-3.0, 3.0)
		pts.append([Vector3(x - side * 1.5, 3.45, z), Vector3(x + side * 0.6, 3.2, z),
			Vector3(x + side * run * 0.55, 1.0 + _rng.randf_range(-0.3, 0.3), z), Vector3(x + side * run, -1.8, z)])
	_bank_mesh(parent, pts)


func _bank_mesh(parent: Node3D, pts: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		for k in 3:
			var p0: Vector3 = a[k]
			var p1: Vector3 = b[k]
			var p2: Vector3 = b[k + 1]
			var p3: Vector3 = a[k + 1]
			for tri: Array in [[p0, p1, p2], [p0, p2, p3]]:
				var v0: Vector3 = tri[0]
				var v1: Vector3 = tri[1]
				var v2: Vector3 = tri[2]
				# front faces wind clockwise: lay each one facing up
				var n := (v2 - v0).cross(v1 - v0)
				if n.y < 0.0:
					var swap := v1
					v1 = v2
					v2 = swap
					n = -n
				st.set_normal(n.normalized())
				st.add_vertex(v0)
				st.add_vertex(v1)
				st.add_vertex(v2)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = AreaArt.tex_mat("sand", Color(0.9, 0.82, 0.66), 0.3)
	parent.add_child(mi)


func _build_harbour() -> void:
	var town := Node3D.new()
	town.name = "Harbour"
	town.set_meta("shore", true)
	_site_root.add_child(town)

	# stone quay wall along the shore
	var quay := Build.box_mesh(Vector3(150, 3.5, 6), STONE)
	quay.position = Vector3(-15, 1.75, 78)
	town.add_child(quay)
	for i in 30:
		var block := Build.box_mesh(Vector3(4.8, 0.12, 0.1), STONE.darkened(0.25))
		block.position = Vector3(-88 + i * 5.0, _rng.randf_range(0.6, 3.0), 74.98)
		town.add_child(block)
	var weed_line := Build.box_mesh(Vector3(150, 0.6, 0.12), Color(0.2, 0.28, 0.14))
	weed_line.position = Vector3(-15, 0.3, 74.96)
	town.add_child(weed_line)
	var land := Build.box_mesh(Vector3(260, 3.4, 90), Color(0.45, 0.5, 0.3))
	land.position = Vector3(-15, 1.7, 125)
	town.add_child(land)
	# either side of the quay wall the land runs down to the sea as a rough
	# bank of sand and tumbled rock, not a cliff of turf
	_shore_bank(town, -145.0, -88.0, 80.0, false)
	_shore_bank(town, 58.0, 115.0, 80.0, false)
	_shore_bank_end(town, -145.0, 80.0, 170.0, -1.0)
	_shore_bank_end(town, 115.0, 80.0, 170.0, 1.0)

	# row of houses along the waterfront, then a higher row up the hill
	var houses := ["A", "B", "C", "D", "E", "F", "G", "H"]
	var x := -70.0
	while x < 45.0:
		var w := _rng.randf_range(6.5, 8.5)
		var hs := Kit.make("city/building_%s_withoutBase.gltf" % houses[_rng.randi() % houses.size()], w, Kit.WIDTH)
		hs.position = Vector3(x + w * 0.5, 3.5, 85.0 + _rng.randf_range(-0.5, 0.5))
		hs.rotation.y = PI  # face the sea
		town.add_child(hs)
		x += w + _rng.randf_range(0.4, 1.6)
	x = -60.0
	while x < 30.0:
		var w := _rng.randf_range(7.0, 9.0)
		var hs := Kit.make("city/building_%s_withoutBase.gltf" % houses[_rng.randi() % houses.size()], w, Kit.WIDTH)
		hs.position = Vector3(x + w * 0.5, 7.5, 98.0)
		hs.rotation.y = PI
		town.add_child(hs)
		x += w + _rng.randf_range(2.0, 6.0)
	# street furniture along the top of the quay
	for i in 12:
		var lamp := Kit.make("city/streetlight.gltf", 5.2, Kit.HEIGHT)
		lamp.position = Vector3(-80 + i * 12.0, 3.5, 76.6)
		lamp.rotation.y = PI
		town.add_child(lamp)
	var street_bits := ["city/bench.gltf", "city/firehydrant.gltf", "city/dumpster.gltf", "city/trash_A.gltf", "city/trash_B.gltf", "city/box_A.gltf", "city/box_B.gltf"]
	var street_sizes := [2.0, 0.9, 2.2, 1.0, 1.0, 0.9, 0.9]
	for i in 18:
		var k := _rng.randi() % street_bits.size()
		var bit := Kit.make(street_bits[k], street_sizes[k])
		bit.position = Vector3(_rng.randf_range(-78, 52), 3.5, _rng.randf_range(77.5, 81.0))
		bit.rotation.y = PI + _rng.randf_range(-0.3, 0.3)
		town.add_child(bit)
	for i in 3:
		var car := Kit.make(["city/car_hatchback.gltf", "city/car_stationwagon.gltf", "city/car_taxi.gltf"][i], 4.2)
		car.position = Vector3(-40 + i * 26.0, 3.5, 81.5)
		car.rotation.y = PI / 2 + _rng.randf_range(-0.1, 0.1)
		town.add_child(car)
	var water_tower := Kit.make("city/watertower.gltf", 14.0, Kit.HEIGHT)
	water_tower.position = Vector3(-42, 7.5, 108)
	town.add_child(water_tower)
	for i in 14:
		var tree := Kit.make(["medieval/decoration/nature/tree_single_A.gltf", "medieval/decoration/nature/tree_single_B.gltf"][i % 2], _rng.randf_range(6.0, 9.0), Kit.HEIGHT)
		tree.position = Vector3(_rng.randf_range(-85, 50), 7.5, _rng.randf_range(102, 112))
		tree.rotation.y = _rng.randf() * TAU
		town.add_child(tree)
	var terrace := Build.box_mesh(Vector3(160, 4.0, 20), Color(0.45, 0.5, 0.3))
	terrace.position = Vector3(-15, 5.5, 104)
	town.add_child(terrace)

	# chapel with a steeple
	var chapel := Props.house(7, 6, 10, Color(0.88, 0.86, 0.8), Color(0.3, 0.32, 0.36))
	chapel.position = Vector3(12, 7.5, 108)
	chapel.rotation.y = PI
	town.add_child(chapel)
	var tower := Build.box_mesh(Vector3(2.6, 9, 2.6), Color(0.88, 0.86, 0.8))
	tower.position = Vector3(12, 12, 102)
	town.add_child(tower)
	var spire := Build.cylinder_mesh(1.9, 5.0, Color(0.3, 0.32, 0.36), 4, 0.02)
	spire.position = Vector3(12, 19, 102)
	spire.rotation.y = PI / 4
	town.add_child(spire)
	var clock := Build.cylinder_mesh(0.7, 0.1, Color(0.95, 0.93, 0.85), 16)
	clock.rotation.x = PI / 2
	clock.position = Vector3(12, 14.5, 100.65)
	town.add_child(clock)

	# green hills and wooded headlands behind the town
	var hills := ["hills_A_trees", "hills_B_trees", "hills_C_trees", "mountain_A_grass_trees", "mountain_B_grass_trees", "mountain_C_grass_trees"]
	for i in 10:
		var hill_name: String = hills[_rng.randi() % hills.size()]
		var big := hill_name.begins_with("mountain")
		var hill := Kit.make("medieval/decoration/nature/%s.gltf" % hill_name, _rng.randf_range(55, 80) if big else _rng.randf_range(45, 65), Kit.WIDTH)
		hill.position = Vector3(-120 + i * 26 + _rng.randf_range(-6, 6), 3.0, 140 + _rng.randf_range(0, 30))
		hill.rotation.y = _rng.randf() * TAU
		town.add_child(hill)

	# pier reaching out across the mud towards the barge
	var pier := Node3D.new()
	pier.name = "Pier"
	town.add_child(pier)
	var pier_x := 14.0
	var pier_deck := Build.box_mesh(Vector3(3.5, 0.3, 46), Props.WOOD)
	pier_deck.position = Vector3(pier_x, 3.4, 52)
	pier.add_child(pier_deck)
	for z in range(30, 76, 4):
		for sx in [-1.5, 1.5]:
			var p := Props.post(3.6, 0.18)
			p.position = Vector3(pier_x + sx, -0.2, z)
			pier.add_child(p)
	for z in range(30, 76, 8):
		var lamp := Build.cylinder_mesh(0.06, 2.0, Color(0.15, 0.15, 0.15), 6)
		lamp.position = Vector3(pier_x + 1.6, 4.5, z)
		pier.add_child(lamp)
		var bulb := Build.sphere_mesh(0.15, Color.WHITE, 8)
		bulb.material_override = Build.emissive(Color(1.0, 0.82, 0.5), 3.0)
		bulb.position = Vector3(pier_x + 1.6, 5.55, z)
		pier.add_child(bulb)
	# boats resting on the mud by the pier
	for i in 4:
		var boat := Props.rowboat([Color(0.25, 0.45, 0.4), Color(0.75, 0.3, 0.2), Color(0.85, 0.8, 0.6), Color(0.25, 0.35, 0.6)][i])
		boat.position = Vector3(pier_x - 5.0 - i * 3.2, -0.15, 58 + _rng.randf_range(-3, 6))
		boat.rotation = Vector3(0, _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.25, 0.25))
		boat.set_meta("seabed", true)
		town.add_child(boat)

	# lighthouse out on the rocks
	var point := Node3D.new()
	point.position = Vector3(-62, 0, 52)
	town.add_child(point)
	for i in 7:
		var r := Props.rock(Vector3(_rng.randf_range(4, 9), _rng.randf_range(3, 6), _rng.randf_range(4, 9)), STONE.darkened(_rng.randf_range(0.1, 0.35)), _rng)
		r.position = Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
		point.add_child(r)
	var lh := Props.lighthouse()
	lh.position = Vector3(0, 2.0, 0)
	point.add_child(lh)


# --- Bits scattered over the mud -------------------------------------------------------

func _build_flats_dressing() -> void:
	var dressing := Node3D.new()
	dressing.name = "Flats"
	_site_root.add_child(dressing)

	if site != 0:
		_flats_rocks_and_weed(dressing)
		return
	var wreck := Props.wreck_ribs(12.0, _rng)
	wreck.position = Vector3(-30, -0.3, -32)
	wreck.rotation = Vector3(0.05, 0.6, 0.08)
	dressing.add_child(wreck)

	var anchor := Props.anchor()
	anchor.position = Vector3(20, -0.4, -34)
	anchor.rotation = Vector3(0.5, 0.8, 0.3)
	dressing.add_child(anchor)

	var sunk := Props.rowboat(Color(0.5, 0.55, 0.5))
	sunk.position = Vector3(-15, -0.35, -36)
	sunk.rotation = Vector3(0.15, 1.2, 0.35)
	dressing.add_child(sunk)

	# an old groyne: a line of leaning posts
	for i in 14:
		var p := Props.post(_rng.randf_range(1.0, 2.2), 0.16)
		p.position = Vector3(34 + _rng.randf_range(-0.2, 0.2), -0.1, 18 - i * 4.5)
		p.rotation = Vector3(_rng.randf_range(-0.1, 0.1), 0, _rng.randf_range(-0.12, 0.12))
		dressing.add_child(p)
	_flats_rocks_and_weed(dressing)


## The kit rocks come pale grey and catch the sky like plaster; out on the
## flats they want to be dark, wet and a bit weedy.
var _stone_mats: Array[Material] = []

var _tinted := {}
var _drowned_mat: ShaderMaterial
var _dock_root: Node3D
var _town_node: Node3D
var _town_args: Array = [[], {}, [], {}]


## What the harbour town looks like: finished project ids, money put in, and
## landmarks home (see Town). Rebuilds the quay if we're tied up there.
func set_town(done: Array, funds: Dictionary, landed: Array, extras: Dictionary = {}) -> void:
	_town_args = [done.duplicate(), funds.duplicate(), landed.duplicate(), extras.duplicate()]
	_rebuild_town()


func _rebuild_town() -> void:
	if _dock_root == null or not is_instance_valid(_dock_root):
		return
	if _town_node != null and is_instance_valid(_town_node):
		_town_node.free()
	_town_node = TownScene.build(_town_args[0], _town_args[1], _town_args[2], _town_args[3])
	_dock_root.add_child(_town_node)
	_make_solid(_town_node, DECK_Y)


## The captain's log chalk text on the quay, if we're tied up there.
func town_log_label() -> Label3D:
	if _town_node == null or not is_instance_valid(_town_node):
		return null
	return _town_node.find_child("LogText", true, false) as Label3D


## The bell's pivot in the quay's tower, once it's built (for the finale).
func town_bell_pivot() -> Node3D:
	if _town_node == null or not is_instance_valid(_town_node):
		return null
	return _town_node.find_child("BellPivot", true, false) as Node3D


func _wet_stone(r: Node3D) -> void:
	if _stone_mats.is_empty():
		for c in [Color(0.36, 0.34, 0.31), Color(0.3, 0.29, 0.27), Color(0.4, 0.37, 0.32), Color(0.28, 0.3, 0.26)]:
			_stone_mats.append(Build.mat(c, 0.55, 0.0, Build.Pattern.STONE))
	var m := _stone_mats[_rng.randi() % _stone_mats.size()]
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m


func _flats_rocks_and_weed(dressing: Node3D) -> void:
	for i in 60:
		var pos := Vector3(_rng.randf_range(-90, 90), 0, _rng.randf_range(-60, 60))
		if _near_play_area(pos, 2.0) or _round_the_stern(pos):
			continue
		var r := Kit.make("medieval/decoration/nature/rock_single_%s.gltf" % ["A", "B", "C", "D", "E"][_rng.randi() % 5], _rng.randf_range(0.5, 2.6))
		r.rotation.y = _rng.randf() * TAU
		r.position = pos + Vector3(0, -0.08, 0)
		_wet_stone(r)
		dressing.add_child(r)
	for i in 70:
		var pos := Vector3(_rng.randf_range(-70, 70), 0, _rng.randf_range(-50, 50))
		if _near_play_area(pos, 0.0):
			continue
		var clump := Props.seaweed_clump(_rng)
		clump.position = pos
		dressing.add_child(clump)
	# a few right by the dig site so it doesn't look scrubbed clean
	for i in 8:
		var clump := Props.seaweed_clump(_rng)
		clump.position = Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-19, -10))
		dressing.add_child(clump)
	_follow_field(dressing)


# --- Seabed clutter -------------------------------------------------------------------
# Half-sunk junk, weed and a carpet of shells and worm casts around the dig
# area, so the flats look like a tide has actually been going in and out.
# None of it is collectable. What stands higher than a boot is solid (see
# Solid.scenery); the rest gets stepped over.

func _seabed_spot(min_r: float, max_r: float, _solid: bool) -> Vector3:
	for attempt in 30:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf_range(min_r * min_r, max_r * max_r))
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r * 0.85 - 6.0)
		if absf(p.x) < 7.5 and p.z > -10.5 and p.z < 11.0:
			continue  # the barge and right round it
		if p.x > 4.0 and p.x < 13.5 and absf(p.z) < 3.0:
			continue  # the ramp
		if _solid and _round_the_stern(p):
			continue  # where she buries what she drops: nothing solid in the way
		return p
	return Vector3(40, 0, 40)


func _round_the_stern(p: Vector3) -> bool:
	return absf(p.x) < 24.0 and p.z > -32.0 and p.z < 12.0


func _in_dig_field(p: Vector3, margin: float = 0.0) -> bool:
	return absf(p.x - DigField.CENTRE.x) < DigField.HALF.x + margin and absf(p.z - DigField.CENTRE.y) < DigField.HALF.y + margin


## Bits lying on the diggable mud ride it: they sink into a hole and sit up on
## a heap, and once the spade's taken the ground out from under them (or
## buried them in spoil) they're gone with the shovelful.
const SWEPT_BELOW := 0.1
const SWEPT_ABOVE := 0.25
var _followers: Array = []  # [Node3D, Vector3 as built]
var _field_carpets: Array = []  # [MultiMesh, Array of Transform3D as built, Rect2 it covers]


func _follow_field(parent: Node3D) -> void:
	for n in parent.get_children():
		var n3 := n as Node3D
		if n3 == null or n3.has_meta("carpet") or not _in_dig_field(n3.position, 0.5):
			continue
		# anything standing proud of the mud sits in it for good: the ground
		# under it is packed solid and the spade won't go in
		var box := _box_in(parent, n3)
		if dig_field != null and box.end.y > 0.25 and maxf(box.size.x, box.size.z) > 0.4:
			var c := box.get_center()
			dig_field.pin(Vector3(c.x, 0.0, c.z), clampf(maxf(box.size.x, box.size.z) * 0.5 + 0.15, 0.3, 6.0))
			continue
		n3.set_meta("soft", true)
		_followers.append([n3, n3.position])


## A piece's mesh bounds in its parent's space.
func _box_in(parent: Node3D, n: Node3D) -> AABB:
	var out := AABB(n.position, Vector3.ZERO)
	var first := true
	var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		meshes.append(n)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D()
		var walk: Node = mi
		while walk != null and walk != parent:
			if walk is Node3D:
				xf = (walk as Node3D).transform * xf
			walk = walk.get_parent()
		var b: AABB = xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _settle_on_field() -> void:
	if dig_field == null:
		return
	var moved := dig_field.changed_rect().grow(0.5)
	for f in _followers:
		var n: Node3D = f[0]
		if not is_instance_valid(n):
			continue
		var at: Vector3 = f[1]
		if not moved.has_point(Vector2(at.x, at.z)):
			continue
		var h := dig_field.height_local(at)
		n.position = at + Vector3(0, h, 0)
		n.visible = h > -SWEPT_BELOW and h < SWEPT_ABOVE
	for c in _field_carpets:
		if not moved.intersects(c[2]):
			continue
		var mm: MultiMesh = c[0]
		var built: Array = c[1]
		for i in built.size():
			var t: Transform3D = built[i]
			var h := dig_field.height_local(t.origin)
			if h <= -SWEPT_BELOW or h >= SWEPT_ABOVE:
				t.basis = Basis().scaled(Vector3.ZERO)
			else:
				t.origin.y += h
			mm.set_instance_transform(i, t)


func _build_seabed_junk() -> void:
	var junk := Node3D.new()
	junk.name = "SeabedJunk"
	_site_root.add_child(junk)

	for i in 78:
		var t := Props.tire(_rng.randf_range(0.35, 0.5))
		t.position = _seabed_spot(9.0, 96.0, true) + Vector3(0, -0.12, 0)
		t.rotation = Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))
		junk.add_child(t)
	for i in 66:
		var plank := Build.box_mesh(Vector3(_rng.randf_range(0.8, 1.8), 0.06, _rng.randf_range(0.14, 0.24)), Props.WOOD.darkened(_rng.randf_range(0.1, 0.4)))
		plank.position = _seabed_spot(9.0, 96.0, false) + Vector3(0, 0.0, 0)
		plank.rotation = Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.25, 0.25))
		junk.add_child(plank)
	for i in 42:
		var b := Kit.make(["dungeon/barrel_large.gltf.glb", "medieval/decoration/props/barrel.gltf", "dungeon/keg.gltf.glb"][i % 3], 0.9, Kit.HEIGHT)
		b.position = _seabed_spot(11.0, 96.0, true) + Vector3(0, 0.35, 0)
		b.rotation = Vector3(PI / 2 + _rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, 0)
		junk.add_child(b)
	var crates := ["medieval/decoration/props/crate_A_big.gltf", "medieval/decoration/props/crate_B_big.gltf", "medieval/decoration/props/crate_open.gltf", "dungeon/box_large.gltf.glb", "restaurant/crate.gltf"]
	for i in 36:
		var c := Kit.make(crates[i % crates.size()], _rng.randf_range(0.6, 0.9), Kit.WIDTH)
		c.position = _seabed_spot(11.0, 96.0, true) + Vector3(0, -0.2, 0)
		c.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
		junk.add_child(c)
	# bigger rubbish the tide's dumped: bins, a fridge, a sofa, a sunk car or two
	var big := [["city/dumpster.gltf", 2.0], ["restaurant/fridge_A.gltf", 1.8], ["furniture/couch.gltf", 2.1], ["furniture/armchair.gltf", 1.0],
		["city/car_hatchback.gltf", 3.9], ["city/trash_A.gltf", 1.0], ["furniture/bed_single_A.gltf", 2.0], ["restaurant/stove_multi.gltf", 1.1],
		["spacebase/containers_A.gltf", 3.0], ["furniture/lamp_standing.gltf", 1.6], ["city/firehydrant.gltf", 0.8], ["furniture/table_medium.gltf", 1.4]]
	for i in big.size():
		var e: Array = big[i]
		var m := Kit.make(str(e[0]), float(e[1]))
		var sunk := Kit.size_of(m).y * _rng.randf_range(0.15, 0.4)
		m.position = _seabed_spot(14.0, 104.0, true) + Vector3(0, -sunk, 0)
		m.rotation = Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
		junk.add_child(m)
	for i in 30:
		junk.add_child(_lobster_pot(_seabed_spot(10.0, 96.0, true)))
	for i in 30:
		var buoy := Build.sphere_mesh(_rng.randf_range(0.2, 0.32), [Color(0.95, 0.45, 0.1), Color(0.9, 0.85, 0.2), Color(0.9, 0.9, 0.88)][_rng.randi() % 3], 12)
		buoy.position = _seabed_spot(9.0, 96.0, true) + Vector3(0, 0.08, 0)
		junk.add_child(buoy)
	# a few big navigation buoys that broke their moorings, keeled over in the mud
	for i in 9:
		var nav := Kit.make_centered("res://models/polyhaven/ocean_buoy/ocean_buoy.gltf", 1.7, Kit.HEIGHT)
		nav.rotation = Vector3(0.0, _rng.randf() * TAU, PI / 2 - 0.2)
		nav.position = _seabed_spot(12.0, 92.0, true) + Vector3(0, 0.3, 0)
		junk.add_child(nav)
	for i in 24:
		var pipe := Build.cylinder_mesh(_rng.randf_range(0.12, 0.2), _rng.randf_range(1.5, 3.0), Props.RUST, 10)
		pipe.material_override = Build.mat(Props.RUST, 0.85, 0.3, Build.Pattern.RUST)
		pipe.position = _seabed_spot(12.0, 96.0, true) + Vector3(0, 0.05, 0)
		pipe.rotation = Vector3(PI / 2, _rng.randf() * TAU, _rng.randf_range(-0.1, 0.1))
		junk.add_child(pipe)
	var rocks := ["medieval/decoration/nature/rock_single_A.gltf", "medieval/decoration/nature/rock_single_B.gltf", "medieval/decoration/nature/rock_single_C.gltf",
		"medieval/decoration/nature/rock_single_D.gltf", "medieval/decoration/nature/rock_single_E.gltf", "spacebase/rock_A.gltf", "spacebase/rock_B.gltf"]
	for i in 150:
		var wide := _rng.randf_range(0.3, 1.2)
		var r := Kit.make(rocks[_rng.randi() % rocks.size()], wide)
		# nothing a load could jam under on its way up
		r.position = _seabed_spot(8.0, 96.0, wide > 0.5) + Vector3(0, -0.05, 0)
		r.rotation.y = _rng.randf() * TAU
		_wet_stone(r)
		junk.add_child(r)
	for i in 210:
		var clump := Props.seaweed_clump(_rng)
		clump.position = _seabed_spot(8.0, 96.0, false)
		junk.add_child(clump)

	# carpets of tiny stuff, drawn in one go each
	_scatter(junk, _shell_mesh(), 9000, [Color(0.93, 0.9, 0.82), Color(0.85, 0.75, 0.62), Color(0.7, 0.62, 0.6), Color(0.95, 0.85, 0.75)], 0.6, 1.4)
	_scatter(junk, _pebble_mesh(), 6500, [Color(0.45, 0.43, 0.4), Color(0.35, 0.33, 0.3), Color(0.55, 0.5, 0.45)], 0.5, 1.8)
	_scatter(junk, _wormcast_mesh(), 2200, [Color(0.36, 0.28, 0.2), Color(0.42, 0.33, 0.24)], 0.7, 1.3)
	_follow_field(junk)


func _lobster_pot(at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at + Vector3(0, 0.05, 0)
	n.rotation = Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
	var base := Build.box_mesh(Vector3(0.7, 0.04, 0.45), Props.WOOD_DARK)
	n.add_child(base)
	for k in 4:
		var hoop := Build.torus_mesh(0.2, 0.23, Color(0.25, 0.3, 0.28), 12)
		hoop.rotation.z = PI / 2
		hoop.position = Vector3(-0.27 + k * 0.18, 0.02, 0)
		n.add_child(hoop)
	var net := Build.cylinder_mesh(0.21, 0.66, Color(0.3, 0.32, 0.26, 0.45), 10)
	net.rotation.z = PI / 2
	net.position.y = 0.02
	n.add_child(net)
	var rope := Build.torus_mesh(0.02, 0.18, Props.ROPE, 10)
	rope.position = Vector3(0.5, -0.02, 0.2)
	n.add_child(rope)
	return n


## Shells and pebbles by the thousand, in squares so the far ones can be skipped.
const CARPET_CELL := 24.0

func _scatter(parent: Node3D, mesh: Mesh, count: int, colors: Array, min_s: float, max_s: float) -> void:
	var cells := {}
	for i in count:
		var p := _seabed_spot(6.0, 104.0, false)
		var s := _rng.randf_range(min_s, max_s)
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s, s))
		var col: Color = colors[_rng.randi() % colors.size()]
		# the ones on the diggable mud ride it, square by square
		var key := Vector3i(floori(p.x / CARPET_CELL), floori(p.z / CARPET_CELL), 1 if _in_dig_field(p, 0.5) else 0)
		if not cells.has(key):
			cells[key] = []
		cells[key].append([Transform3D(b, p + Vector3(0, 0.01, 0)), col])
	for key in cells:
		var here: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = here.size()
		for i in here.size():
			mm.set_instance_transform(i, here[i][0])
			mm.set_instance_color(i, here[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.set_meta("carpet", true)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
		if key.z == 1:
			var cell := Rect2(Vector2(key.x, key.y) * CARPET_CELL, Vector2(CARPET_CELL, CARPET_CELL)).grow(0.5)
			_field_carpets.append([mm, here.map(func(e: Array) -> Transform3D: return e[0]), cell])


func _scatter_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.6
	return m


func _shell_mesh() -> Mesh:
	# a little ribbed cockle: a squashed half-sphere
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.04
	m.radial_segments = 8
	m.rings = 3
	m.is_hemisphere = true
	m.material = _scatter_mat()
	return m


func _pebble_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radius = 0.04
	m.height = 0.045
	m.radial_segments = 6
	m.rings = 3
	m.material = _scatter_mat()
	return m


func _wormcast_mesh() -> Mesh:
	# lugworm casts: little coiled squiggles of sand
	var m := TorusMesh.new()
	m.inner_radius = 0.015
	m.outer_radius = 0.05
	m.rings = 10
	m.ring_segments = 5
	m.material = _scatter_mat()
	return m


func _build_gulls() -> void:
	for i in 6:
		var g := Props.gull()
		add_child(g)
		_gulls.append(g)
		var cx := _rng.randf_range(-20, 20)
		var cz := _rng.randf_range(-10, 50)
		var speed := _rng.randf_range(0.15, 0.3) * (1 if i % 2 == 0 else -1)
		_gull_params.append(Vector4(cx, cz, _rng.randf_range(8, 18), speed))


# --- Salvage spots and sailing ---------------------------------------------------------

## Tops of dug-out salvage, so the mud isn't drawn over them (see mud.gdshader).
func set_lids(rects: PackedVector4Array, info: PackedVector4Array) -> void:
	while rects.size() < 4:
		rects.append(Vector4.ZERO)
		info.append(Vector4.ZERO)
	if dig_field != null and dig_field.material != null:
		dig_field.material.set_shader_parameter("lid_rect", rects)
		dig_field.material.set_shader_parameter("lid_info", info)


## Tears down the old spot and builds the shore and flats for another one.
## Same seed per spot, so every machine builds the same thing.
func build_site(id: int) -> void:
	id = clampi(id, 0, Sites.count() - 1)
	if _site_root != null:
		_site_root.free()
	_shore = null
	site = id
	_solid_here = true
	_followers.clear()
	_field_carpets.clear()
	_site_root = Node3D.new()
	_site_root.name = "Site"
	world_root.add_child(_site_root)
	_rng.seed = 20261210 + id * 7919
	# the far-off shores go where they belong round this spot straight away,
	# not wait for the boat to move (the title screen never moves her)
	_place_far_shores()
	var info := Sites.get_site(id)
	if _mud_mat != null:
		# warm the mud up so the flats read as sunny, not grim
		var warm := Color(0.78, 0.6, 0.4)
		set_mud_param("mud_dark", (info["mud_dark"] as Color).lerp(warm, 0.2))
		set_mud_param("mud_light", (info["mud_light"] as Color).lerp(warm.lightened(0.15), 0.3))
	if dig_field != null:
		dig_field.reset()
		dig_field.clear_pins()
	_show_flats(not Sites.is_area(id))
	if Sites.is_area(id):
		AreaArt.build(id, _site_root)
		obstacles.clear()
		_apply_detail()
		return
	if Sites.is_dock(id):
		_build_dock()
		# the town gets its own seed, so it's the same one seen from far off
		_rng.seed = 20261210 + id * 7919
		_build_harbour()
		_make_solid(_dock_root, DECK_Y)
		_make_solid(_site_root.get_node("Harbour") as Node3D)
		_apply_detail()
		return
	_build_tide_pools()
	match id:
		1: _build_bonehulk()
		2: _build_rustbucket()
		3: _build_saltmere()
		5: _build_high_street()
		6: _build_bell_tower()
		_: _build_harbour()
	_build_flats_dressing()
	_build_seabed_junk()
	_gather_shore()
	_measure_obstacles()
	for group in _site_root.get_children():
		if not group is GeometryInstance3D:
			_make_solid(group as Node3D)
	_apply_detail()


## The sea this frame: its clock and amplitude (see Waves), how the barge is
## riding it as [heave, pitch, roll] (see BargeMotion), and how hard the
## engine's working (-1 astern .. 1 full ahead) for the prop wash. `lift` is
## how far the tide has carried her up off the mud. Call it before set_boat.
func set_sea(t: float, amp: float, hpr: Vector3, throttle_k: float, lift: float = 0.0) -> void:
	_sea_t = t
	_sea_amp = amp
	_hpr = hpr
	_lift = lift
	_throttle_k = throttle_k
	for m in water_mats:
		Waves.apply(m, t, amp)


## Height of the water (in the scene, where the barge sits still) at a spot
## beside the hull.
func water_at(x: float, z: float, pos: Vector2, yaw: float, water_y: float) -> float:
	var sea := Waves.to_sea(Vector2(x, z), pos, yaw)
	return (rock * Vector3(x, water_y + Waves.height(sea, _sea_t, _sea_amp), z)).y


## Splits the land off from what's lying on the flats. Once she's afloat the
## barge comes up with the tide and the seabed drops away under her; the quay,
## the cliffs and the hills behind have to stay put against the sea, so they
## ride up with her (see set_boat).
func _gather_shore() -> void:
	_shore = Node3D.new()
	_shore.name = "Shore"
	_shore.position.y = _lift
	for group in _site_root.get_children():
		if group is GeometryInstance3D:
			continue
		# a whole group can be land (bar the odd thing marked "seabed"), or
		# just the pieces of it marked "shore"
		var all_land: bool = group.has_meta("shore")
		for c in group.get_children():
			var n := c as Node3D
			if n != null and (n.has_meta("shore") or (all_land and not n.has_meta("seabed"))):
				group.remove_child(n)
				_shore.add_child(n)
	# footings, so nothing's left hanging over a gap when the mud falls away
	var foot := Build.box_mesh(Vector3(560, 8.0, 55), Color(0.3, 0.26, 0.2))
	foot.position = Vector3(-15, -4.3, 97.5)
	foot.set_meta("soft", true)
	_shore.add_child(foot)
	_site_root.add_child(_shore)


func _make_solid(group: Node3D, ground := 0.0) -> void:
	Solid.scenery(group, ground, func() -> bool: return _solid_here)


## Nothing at the spot is solid while it's sliding past: only once we're there.
func _set_solid_here(on: bool) -> void:
	if on == _solid_here or _site_root == null:
		return
	_solid_here = on
	for body in _site_root.find_children("Solid*", "StaticBody3D", true, false):
		body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Where the barge is on the open sea (see Sites.sea_pos) and which way she
## points. The spot's scenery, the seabed, the sun and the waves are all placed
## relative to her; at anchor everything sits exactly where it was built.
func set_boat(pos: Vector2, yaw: float, speed: float, _sailing: bool = false, water_y: float = 1.35, delta: float = 0.016) -> void:
	var boat := Transform3D(Basis(Vector3.UP, yaw), Vector3(pos.x, 0.0, pos.y))
	# the tide's lift goes in with her heave: the flats, the mud and whatever's
	# lying on them all drop away under her as she floats up
	rock = BargeMotion.attitude(_hpr + Vector3(_lift, 0.0, 0.0)).affine_inverse()
	var inv := rock * boat.affine_inverse()
	if _shore != null and is_instance_valid(_shore):
		_shore.position.y = _lift
	if site >= 0:
		var here := Sites.sea_pos(site)
		world_root.transform = inv * Transform3D(Basis(), Vector3(here.x, 0.0, here.y))
		_set_solid_here(not _sailing)
		if _open_bed != null:
			var under := world_root.transform.affine_inverse() * Vector3.ZERO
			_open_bed.position = Vector3(snappedf(under.x, OPEN_BED_STEP), OPEN_BED_Y, snappedf(under.z, OPEN_BED_STEP))
			# it runs right up to any island or dive spot's own ground, with a hole
			# where that ground (and its skirt, easing out to meet it) lies
			var holes: Array[Rect2] = []
			var bed_at := Vector2(_open_bed.position.x, _open_bed.position.z)
			for id: int in AreaArt.TERRAIN.keys():
				var shown := (id == site and not _flats_on) or (id != site and id < _far.size() and Sites.kind(id) == "island")
				if not shown:
					continue
				var box: Rect2 = AreaArt.TERRAIN[id][0]
				box = box.grow(1400.0 if id == AreaArt.DEEP_SKIRT else AreaArt.SKIRT_EASE)
				box.position += Sites.sea_pos(id) - here - bed_at
				if box.intersects(Rect2(-OPEN_BED_HALF, -OPEN_BED_HALF, OPEN_BED_HALF * 2.0, OPEN_BED_HALF * 2.0)):
					holes.append(box)
			var key := [site, _flats_on, holes]
			if key != _open_bed_key:
				_open_bed_key = key
				_open_bed.mesh = _bed_mesh(OPEN_BED_HALF, holes)
		set_mud_param("scene_inv", world_root.transform.affine_inverse())
	if sun != null:
		sun.basis = rock.basis * Basis(Vector3.UP, -yaw) * _sun_basis
	if environment != null:
		environment.sky_rotation = rock.basis.get_euler()
	# the barge's box hull keeps the sea off her deck; a small boat's pointed
	# bow doesn't fit a box, so no mask for those
	var hull := hull_box() if hull_mask else Vector3.ZERO
	for m in water_mats:
		m.set_shader_parameter("sea_offset", pos)
		m.set_shader_parameter("sea_yaw", yaw)
		m.set_shader_parameter("hull_box", hull)
	_update_wake(delta, pos, yaw, speed, water_y)
	_update_trail(delta, pos, yaw, absf(speed), inv, water_y)
	_update_flotsam(delta, pos, inv, water_y)
	_place_far_shores()
	var moored := speed < 0.01 and site >= 0 and pos.distance_to(Sites.sea_pos(site)) < 1.0
	var taken: Array[Vector2] = []  # bearing, row
	for i in _marks.size():
		var at: Vector2 = Sites.sea_pos(i) + MARK_OFFSET
		# the buoy rides the swell and leans with the face of each wave
		var lean := Waves.slope(at, _sea_t, _sea_amp) * 0.7
		var bob := Basis(Vector3.BACK, lean.x) * Basis(Vector3.RIGHT, -lean.y)
		_marks[i].transform = inv * Transform3D(bob, Vector3(at.x, _lift + Waves.height(at, _sea_t, _sea_amp), at.y))
		var label := _marks[i].get_node("Name") as Label3D
		label.visible = show_names and i == marked and not (moored and i == site)
		var d := pos.distance_to(at)
		label.text = "%s\n%d m" % [Sites.site_name(i), int(d)] if d > 60.0 else Sites.site_name(i)
		# the name hangs nearer than the mark itself, out of the haze and clear of
		# the horizon, one row higher for each other name in the same direction
		var near_d := minf(d, MARK_LABEL_DIST)
		var pull := (pos - at).normalized() * (d - near_d)
		var bearing := (at - pos).angle()
		var row := 0
		if label.visible:
			while taken.any(func(t: Vector2) -> bool: return int(t.y) == row and absf(angle_difference(t.x, bearing)) < 0.42):
				row += 1
			taken.append(Vector2(bearing, row))
		label.position = Vector3(pull.x, 8.0 if d < 60.0 else near_d * (0.075 + 0.095 * row) + 3.0, pull.y)


## The white water she leaves on the sea, left where it was made and
## spreading, tearing up and fading: the two arms of the V thrown off the bow
## shoulders, and the broad churned track behind her stern.
func _update_trail(delta: float, pos: Vector2, yaw: float, speed: float, inv: Transform3D, water_y: float) -> void:
	if _foam_mesh == null:
		_foam_mesh = Fx.foam_mesh()
	var c := cos(yaw)
	var sn := sin(yaw)
	var v := absf(speed)
	var s := _hull_scale()
	var bow := _hull_z1 + _hull_extra
	_trail_t -= delta
	_kelvin_t -= delta
	if v > 0.8 and _kelvin_t <= 0.0:
		# the V: each patch is dropped at a bow shoulder and drifts out sideways
		# at the Kelvin angle, so together they draw the arms of the wake
		_kelvin_t = clampf(1.1 * s / v, 0.05, 0.4)
		for sx: float in [-1.0, 1.0]:
			var local := Vector2(sx * _hull_hx * 0.95, bow - 1.2 * s)
			var at := pos + Vector2(local.x * c + local.y * sn, -local.x * sn + local.y * c)
			var out := Vector2(sx * KELVIN, 0.0) * v
			var drift := Vector2(out.x * c + out.y * sn, -out.x * sn + out.y * c)
			var arm := atan2(sx * KELVIN, -1.0)
			_spawn_foam(at, drift, 1.5 * s * clampf(v / 6.0, 0.5, 1.2), yaw + arm, 2.4, 8.0 + 5.0 * s, 0.3)
	if v > 0.8 and _trail_t <= 0.0:
		# the stern: a wide boil of foam over pale churned water behind her
		_trail_t = clampf(1.2 * s / v, 0.04, 0.3)
		for k in 3:
			var local := Vector2(randf_range(-0.7, 0.7) * _hull_hx, _hull_z0 - randf_range(0.2, 1.4) * s)
			var at := pos + Vector2(local.x * c + local.y * sn, -local.x * sn + local.y * c)
			var out := Vector2(signf(local.x) * randf_range(0.02, 0.08), 0.0) * v
			var drift := Vector2(out.x * c + out.y * sn, -out.x * sn + out.y * c)
			_spawn_foam(at, drift, _hull_hx * randf_range(0.5, 0.75), yaw + randf_range(-0.2, 0.2), 2.2, TRAIL_LIFE * (0.8 + 0.6 * s), 0.2)
	for f in _trail:
		var mi := f[0] as MeshInstance3D
		if not mi.visible:
			continue
		f[2] += delta
		var age: float = f[2]
		var life: float = f[7]
		if age >= life:
			mi.visible = false
			continue
		var drift: Vector2 = f[3]
		f[1] += drift * delta
		f[3] = drift * exp(-0.25 * delta)
		var sp: Vector2 = f[1]
		var grow: float = float(f[4]) * (1.0 + age * float(f[8]))
		# lying on the face of whatever wave is under it
		var lean := Waves.slope(sp, _sea_t, _sea_amp)
		var lie := Basis(Vector3.BACK, lean.x) * Basis(Vector3.RIGHT, -lean.y)
		var turn := Basis(Vector3.UP, float(f[5]))
		mi.transform = inv * Transform3D(lie * turn * Basis().scaled(Vector3(grow, 1.0, grow * float(f[6]))),
			Vector3(sp.x, water_y + Waves.height(sp, _sea_t, _sea_amp) + 0.04, sp.y))
		mi.set_instance_shader_parameter("age", age / life)


func _spawn_foam(at: Vector2, drift: Vector2, size: float, sea_yaw: float, stretch: float, life: float, growth: float) -> void:
	var slot: Array = []
	for f in _trail:
		if not (f[0] as MeshInstance3D).visible:
			slot = f
			break
	if slot.is_empty():
		if _trail.size() >= TRAIL_MAX:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = _foam_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		slot = [mi, Vector2.ZERO, 0.0, Vector2.ZERO, 1.0, 0.0, 1.0, TRAIL_LIFE, 0.3]
		_trail.append(slot)
	slot[1] = at
	slot[2] = 0.0
	slot[3] = drift
	slot[4] = size
	slot[5] = sea_yaw
	slot[6] = stretch
	slot[7] = life
	slot[8] = growth
	var mi := slot[0] as MeshInstance3D
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	mi.set_instance_shader_parameter("stretch", stretch)
	mi.set_instance_shader_parameter("age", 0.0)
	mi.visible = true


## How big a boat the wake comes off, against the barge (1).
func _hull_scale() -> float:
	return clampf(_hull_hx / 4.9, 0.25, 1.0)


## Sizes the wake to the boat she's in: half her beam, her stern and bow z.
func set_hull(half_x: float, stern_z: float, bow_z: float) -> void:
	if is_equal_approx(half_x, _hull_hx) and is_equal_approx(stern_z, _hull_z0) and is_equal_approx(bow_z, _hull_z1):
		return
	_hull_hx = half_x
	_hull_z0 = stern_z
	_hull_z1 = bow_z
	_place_wake(_hull_extra)


## a channel marker sits off each anchorage (to port and a little astern)
const MARK_OFFSET := Vector2(-34.0, -22.0)
## how far off the floating site names are drawn
const MARK_LABEL_DIST := 160.0


## Tall striped marker buoys with a light and the spot's name, one per spot,
## so there's something to steer for across open water.
func _build_marks() -> void:
	for i in Sites.count():
		var m := Node3D.new()
		m.name = "Mark%d" % i
		add_child(m)
		var dock := Sites.is_dock(i)
		var col := Color(0.15, 0.6, 0.25) if dock else Color(0.85, 0.15, 0.1)
		var float_body := Build.cylinder_mesh(0.9, 1.6, col, 14, 0.6)
		float_body.position.y = 0.9
		m.add_child(float_body)
		for k in 3:
			var stripe := Build.cylinder_mesh(0.62 - k * 0.05, 0.35, Color(0.95, 0.93, 0.88), 12)
			stripe.position.y = 2.0 + k * 0.9
			m.add_child(stripe)
			var band := Build.cylinder_mesh(0.6 - k * 0.05, 0.55, col, 12)
			band.position.y = 2.45 + k * 0.9
			m.add_child(band)
		var cage := Build.torus_mesh(0.3, 0.38, Color(0.2, 0.2, 0.2), 12)
		cage.position.y = 4.9
		m.add_child(cage)
		var lamp := Build.sphere_mesh(0.22, Color.WHITE, 10)
		lamp.material_override = Build.emissive(Color(1.0, 0.9, 0.5) if not dock else Color(0.5, 1.0, 0.6), 3.0)
		lamp.position.y = 5.2
		m.add_child(lamp)
		# the finished buoy replaces the float, bands and cage; the glow, the
		# flag and the name stay
		var custom := Props.custom_model("marker_buoy_green" if dock else "marker_buoy_red")
		if custom != null:
			for c in m.get_children():
				if c != lamp:
					(c as Node3D).visible = false
			m.add_child(custom)
			lamp.scale = Vector3.ONE * 0.45
			lamp.position.y = 5.11
		var flag := Build.box_mesh(Vector3(0.03, 0.6, 0.9), col.lightened(0.15))
		flag.position = Vector3(0, 5.9, 0.45)
		m.add_child(flag)
		_flags.append(flag)
		var label := Label3D.new()
		label.name = "Name"
		label.text = Sites.site_name(i)
		label.font = UIKit.heading_font()
		label.font_size = 64
		label.outline_size = 14
		label.pixel_size = 0.0006
		label.line_spacing = 18.0
		label.fixed_size = true
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1.0, 0.95, 0.8)
		label.position.y = 8.0
		m.add_child(label)
		_marks.append(m)


## What the hull does to the water while she's under way. Flat foam
## streaming down each side from the bow and off the quarters, the bow wave
## curling out from the stem, the prop wash boiling up astern, and spray
## streaks over the bow when she drives it into a rising sea.
func _build_wake() -> void:
	var foam := Fx.foam_mesh()
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	for i in 5:
		var p := CPUParticles3D.new()
		p.amount = 36
		p.lifetime = 2.6
		p.mesh = foam
		p.emitting = false
		p.direction = Vector3(0.0 if i == 2 else (-0.5 if i % 2 == 0 else 0.5), 0.0, -1.0)
		p.spread = 10.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 5.0
		p.initial_velocity_max = 8.0
		p.damping_min = 0.4
		p.damping_max = 1.0
		p.particle_flag_rotate_y = true
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.scale_amount_min = 1.2
		p.scale_amount_max = 2.4
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.2, 0.0, 2.5) if i < 2 else Vector3(1.5, 0.0, 0.2)
		p.color_ramp = fade
		add_child(p)
		_wake.append(p)
	# bow wave: a roll of white water pushed out from the stem, with a few
	# streaks of spray flung off its crest
	for sx: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 1.6
		p.mesh = foam
		p.emitting = false
		p.direction = Vector3(sx * 1.0, 0.0, -0.45)
		p.spread = 10.0
		p.gravity = Vector3.ZERO
		p.damping_min = 0.6
		p.damping_max = 1.2
		p.particle_flag_rotate_y = true
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.scale_amount_min = 1.0
		p.scale_amount_max = 2.2
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.6, 0.0, 0.25)
		p.color_ramp = fade
		add_child(p)
		_wake.append(p)
	# prop wash: churned water boiling up under the stern
	var wash := CPUParticles3D.new()
	wash.amount = 50
	wash.lifetime = 1.8
	wash.mesh = foam
	wash.emitting = false
	wash.direction = Vector3(0, 0.0, -1.0)
	wash.spread = 20.0
	wash.gravity = Vector3.ZERO
	wash.damping_min = 0.8
	wash.damping_max = 1.6
	wash.particle_flag_rotate_y = true
	wash.angle_min = 0.0
	wash.angle_max = 360.0
	wash.scale_amount_min = 1.6
	wash.scale_amount_max = 3.2
	wash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wash.emission_box_extents = Vector3(1.1, 0.0, 0.3)
	wash.color_ramp = fade
	add_child(wash)
	_wake.append(wash)
	# bow-wave spray: thin streaks flicked up off the crest while she pushes
	for sx: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 40
		p.lifetime = 0.8
		p.mesh = Fx.spray_mesh(0.05, 0.45)
		p.emitting = false
		p.particle_flag_align_y = true
		p.direction = Vector3(sx * 0.9, 0.8, -0.3)
		p.spread = 16.0
		p.gravity = Vector3(0, -9.0, 0)
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.3, 0.05, 1.0)
		p.color_ramp = fade
		add_child(p)
		_wake.append(p)
	# spray: thrown up and back over the bow rail in one burst
	var drops := Gradient.new()
	drops.set_color(0, Color(1, 1, 1, 0.9))
	drops.set_color(1, Color(0.92, 0.97, 1.0, 0.0))
	for sx: float in [-1.0, 0.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 70
		p.lifetime = 1.2
		p.one_shot = true
		p.explosiveness = 0.85
		p.mesh = Fx.spray_mesh(0.06, 0.6)
		p.particle_flag_align_y = true
		p.emitting = false
		p.direction = Vector3(sx * 0.5, 1.0, -0.25)
		p.spread = 26.0
		p.gravity = Vector3(0, -9.0, 0)
		p.initial_velocity_min = 3.5
		p.initial_velocity_max = 7.5
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.5
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.5, 0.1, 0.2)
		p.color_ramp = drops
		add_child(p)
		_spray.append(p)
	_place_wake(0.0)
	_build_flotsam()


## Puts every stream where it belongs on the hull she's in, the bow moved on
## by any deck extension. x and z only: the height follows the water (see
## _update_wake). Smaller boats make smaller foam.
func _place_wake(extra: float) -> void:
	_hull_extra = extra
	var hx := _hull_hx
	var bow := _hull_z1 + extra
	var st := _hull_z0
	var s := _hull_scale()
	_wake_spots = [
		Vector3(-hx, 0, bow), Vector3(hx, 0, bow), Vector3(0, 0, bow + 0.5 * s),
		Vector3(-hx * 0.62, 0, st), Vector3(hx * 0.62, 0, st),
		Vector3(-hx * 0.53, 0, bow + 0.6 * s), Vector3(hx * 0.53, 0, bow + 0.6 * s),
		Vector3(0, 0, st - 0.4 * s),
		Vector3(-hx * 0.75, 0, bow - 0.3 * s), Vector3(hx * 0.75, 0, bow - 0.3 * s),
	]
	# half-extents of where each stream's foam starts, barge-sized
	var boxes := [
		Vector3(0.2, 0, 2.5), Vector3(0.2, 0, 2.5), Vector3(1.5, 0, 0.2),
		Vector3(1.5, 0, 0.2), Vector3(1.5, 0, 0.2),
		Vector3(1.6, 0, 0.25), Vector3(1.6, 0, 0.25),
		Vector3(1.1, 0, 0.3),
		Vector3(0.3, 0.05, 1.0), Vector3(0.3, 0.05, 1.0),
	]
	for i in mini(_wake.size(), boxes.size()):
		var w := _wake[i]
		var box: Vector3 = boxes[i]
		w.emission_box_extents = Vector3(box.x * s, box.y, box.z * s)
		w.scale_amount_min = (2.4 if i == 7 else 1.2) * s
		if i >= 8:
			w.amount = maxi(int(40 * s), 8)
	for i in _spray.size():
		_spray[i].position = Vector3((i - 1) * hx * 0.65, 1.6 * s, bow + 0.7 * s)
		_spray[i].emission_box_extents = Vector3(1.5 * s, 0.1, 0.2)
		_spray[i].visible = s > 0.5  # a dinghy doesn't take green water over the bow


## Sets every stream by how fast she's going: more foam, thrown further, the
## faster she goes; the wash by how hard the engine's turning.
func _update_wake(delta: float, pos: Vector2, yaw: float, speed: float, water_y: float) -> void:
	var v := absf(speed)
	var k := clampf(v / 11.0, 0.0, 1.0)
	var way := -1.0 if speed >= 0.0 else 1.0  # foam streams aft when she's going ahead
	for i in mini(_wake.size(), _wake_spots.size()):
		var w := _wake[i]
		var spot := _wake_spots[i]
		w.position = Vector3(spot.x, water_at(spot.x, spot.z, pos, yaw, water_y) + 0.08, spot.z)
		var s := _hull_scale()
		if i < 5:
			w.emitting = v > 0.6
			w.color = Color(1, 1, 1, clampf(0.45 + k * 0.55, 0.0, 1.0))
			w.scale_amount_max = (1.6 + k * 1.6) * s
			# slipping aft about as fast as she's going ahead, so it lies on
			# the water she's leaving and doesn't fly off it
			w.initial_velocity_min = 1.5 + v * 0.32
			w.initial_velocity_max = 2.5 + v * 0.5
			w.direction.z = way
		elif i < 7:
			# the bow wave only stands up once she's really pushing water
			w.emitting = speed > 2.2
			w.color = Color(1, 1, 1, clampf(0.15 + k * 1.1, 0.0, 1.0))
			w.initial_velocity_min = 1.0 + v * 0.3
			w.initial_velocity_max = 1.6 + v * 0.5
			w.scale_amount_max = (1.6 + k * 1.6) * s
		elif i >= 8:
			# a flick of spray off the crest of the bow wave, once she's driving
			w.emitting = speed > 5.0
			w.color = Color(1, 1, 1, clampf((k - 0.4) * 1.4, 0.0, 0.85))
			w.initial_velocity_min = 1.0 + v * 0.18
			w.initial_velocity_max = 2.0 + v * 0.3
		else:
			var push := absf(_throttle_k)
			w.emitting = push > 0.05
			w.color = Color(1, 1, 1, clampf(0.45 + push * 0.55, 0.0, 1.0))
			w.scale_amount_max = (2.6 + push * 1.6) * s
			w.initial_velocity_min = 1.5 + push * 2.5
			w.initial_velocity_max = 2.5 + push * 4.5
			w.direction.z = -1.0 if _throttle_k >= 0.0 else 1.0
	# spray when the bow drives down into a rising sea
	if _spray.is_empty():
		return
	var bow_z := _spray[1].position.z
	var bow_water := water_at(0.0, bow_z, pos, yaw, water_y)
	var rising := (bow_water - _bow_water_was) / maxf(delta, 0.001)
	_bow_water_was = bow_water
	_spray_wait -= delta
	if _spray_wait <= 0.0 and speed > 2.5 and bow_water > water_y - _lift + 0.12 and rising > 0.45 + 0.9 / (1.0 + v):
		_spray_wait = 1.8
		# enough to come over the bow rail in a real head sea, no higher
		var hard := clampf(rising * 0.5 + k * 0.5, 0.5, 1.2)
		for p in _spray:
			p.position.y = bow_water + 0.1
			p.initial_velocity_min = 2.5 * hard
			p.initial_velocity_max = 5.5 * hard
			p.color = Color(1, 1, 1, clampf(hard * 0.8, 0.4, 1.0))
			p.restart()
			p.emitting = true


## A few bits of flotsam off each anchorage (barrels, a crate, a pot buoy, a
## plank) that ride the same swell as the barge. Only there while the tide's
## in; no collision, just something to watch going up and down.
func _build_flotsam() -> void:
	var spots := [Vector2(-16.0, -19.0), Vector2(9.0, -24.0), Vector2(-22.0, -9.0), Vector2(-9.0, -31.0), Vector2(15.0, -17.0)]
	for i in spots.size():
		var n := Node3D.new()
		n.name = "Flotsam%d" % i
		var draught := 0.2
		match i % 4:
			0:
				var barrel := Build.cylinder_mesh(0.3, 0.9, Color(0.2, 0.35, 0.6) if i == 0 else Props.RUST_DARK, 12)
				barrel.rotation.z = PI / 2
				n.add_child(barrel)
				for sx: float in [-0.25, 0.25]:
					var hoop := Build.cylinder_mesh(0.315, 0.05, Color(0.15, 0.15, 0.16), 12)
					hoop.rotation.z = PI / 2
					hoop.position.x = sx
					n.add_child(hoop)
				draught = 0.08
			1:
				var crate := Build.box_mesh(Vector3(0.7, 0.55, 0.7), Props.WOOD)
				crate.rotation = Vector3(0.12, 0.4, 0.08)
				n.add_child(crate)
				draught = 0.14
			2:
				var ball := Build.sphere_mesh(0.28, Color(0.95, 0.45, 0.1), 12)
				n.add_child(ball)
				var stick := Build.cylinder_mesh(0.02, 0.9, Color(0.2, 0.2, 0.2), 6)
				stick.position.y = 0.55
				n.add_child(stick)
				var flag := Build.box_mesh(Vector3(0.02, 0.2, 0.3), Color(0.9, 0.15, 0.1))
				flag.position = Vector3(0, 0.9, 0.15)
				n.add_child(flag)
				draught = 0.05
			_:
				var plank := Build.box_mesh(Vector3(0.28, 0.07, 2.2), Props.WOOD_DARK)
				n.add_child(plank)
				draught = 0.02
		n.visible = false
		add_child(n)
		_flotsam.append([n, spots[i], draught, 0.6 + i * 1.3])


func _update_flotsam(_delta: float, pos: Vector2, inv: Transform3D, water_y: float) -> void:
	if site < 0:
		return
	var here := Sites.sea_pos(site)
	var deep := water_y > 0.6
	for f in _flotsam:
		var n := f[0] as Node3D
		var at: Vector2 = here + (f[1] as Vector2)
		n.visible = deep and pos.distance_to(at) < 220.0 and not Sites.on_land(site, at)
		if not n.visible:
			continue
		# a slow wander so it isn't nailed to the spot
		at += Vector2(sin(_sea_t * 0.05 + float(f[3])), cos(_sea_t * 0.043 + float(f[3]))) * 1.5
		var lean := Waves.slope(at, _sea_t, _sea_amp)
		var lie := Basis(Vector3.BACK, lean.x) * Basis(Vector3.RIGHT, -lean.y) * Basis(Vector3.UP, float(f[3]) + _sea_t * 0.03)
		n.transform = inv * Transform3D(lie, Vector3(at.x, water_y + Waves.height(at, _sea_t, _sea_amp) - float(f[2]), at.y))


func _backdrop_hills(parent: Node3D, z: float, color: Color, height: Vector2) -> void:
	for i in 9:
		var outline := PackedVector2Array()
		var width := _rng.randf_range(40, 80)
		var h := _rng.randf_range(height.x, height.y)
		outline.append(Vector2(-width * 0.5, 0))
		for s in range(1, 7):
			var t := float(s) / 7.0
			outline.append(Vector2(lerpf(-width * 0.5, width * 0.5, t), sin(t * PI) * h * _rng.randf_range(0.8, 1.1)))
		outline.append(Vector2(width * 0.5, 0))
		var hill := Build.extrude(outline, _rng.randf_range(30, 50), color.darkened(_rng.randf_range(0.0, 0.25)), 1.0)
		hill.position = Vector3(-110 + i * 28, -0.5, z + _rng.randf_range(0, 30))
		hill.set_meta("shore", true)
		parent.add_child(hill)


## Bonehulk Shoal: a boat graveyard on a sandbank with a lonely lighthouse.
func _build_bonehulk() -> void:
	var root := Node3D.new()
	root.name = "Bonehulk"
	_site_root.add_child(root)
	var spots := [Vector3(-26, 0, -30), Vector3(24, 0, -34), Vector3(-34, 0, 4), Vector3(30, 0, -6),
		Vector3(-18, 0, 30), Vector3(22, 0, 26), Vector3(0, 0, -40), Vector3(-40, 0, -18)]
	for i in spots.size():
		var ribs := Props.wreck_ribs(_rng.randf_range(9.0, 15.0), _rng)
		ribs.position = spots[i] + Vector3(0, -0.3, 0)
		ribs.rotation = Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12))
		root.add_child(ribs)
		if i % 2 == 0:
			# a snapped mast still standing in the wreck
			var mast := Build.cylinder_mesh(0.16, _rng.randf_range(5.0, 8.0), Props.WOOD_DARK, 8, 0.1)
			mast.position = spots[i] + Vector3(_rng.randf_range(-1, 1), 2.5, _rng.randf_range(-1, 1))
			mast.rotation = Vector3(_rng.randf_range(-0.35, 0.35), 0, _rng.randf_range(-0.35, 0.35))
			root.add_child(mast)
	var boat_cols := [Color(0.25, 0.45, 0.4), Color(0.75, 0.3, 0.2), Color(0.85, 0.8, 0.6), Color(0.25, 0.35, 0.6), Color(0.5, 0.55, 0.5)]
	for i in 12:
		var boat := Props.rowboat(boat_cols[_rng.randi() % boat_cols.size()].darkened(0.2))
		boat.position = _seabed_spot(16.0, 100.0, true) + Vector3(0, -0.3, 0)
		boat.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
		root.add_child(boat)
	# sandbank island behind, with a lighthouse and a fisherman's hut
	var bank := Build.box_mesh(Vector3(120, 2.0, 40), Color(0.72, 0.64, 0.48))
	bank.position = Vector3(-10, 0.6, 86)
	bank.set_meta("shore", true)
	root.add_child(bank)
	_backdrop_hills(root, 120.0, Color(0.5, 0.55, 0.32), Vector2(8, 16))
	var lh := Props.lighthouse()
	lh.position = Vector3(18, 1.6, 80)
	lh.set_meta("shore", true)
	lh.scale = Vector3.ONE * 1.4
	root.add_child(lh)
	var hut := Props.house(6, 4, 5, Color(0.55, 0.42, 0.3), Color(0.3, 0.3, 0.32))
	hut.position = Vector3(-14, 1.6, 82)
	hut.set_meta("shore", true)
	hut.rotation.y = PI
	root.add_child(hut)
	for i in 10:
		var post := Props.post(_rng.randf_range(1.5, 2.6), 0.15)
		post.position = Vector3(-30 + i * 3.4, -0.1, 62 + _rng.randf_range(-0.5, 0.5))
		root.add_child(post)


## Rustbucket Reach: a sunken scrapyard barge, wrecked cars, and the
## breaker's yard cranes on the shore.
func _build_rustbucket() -> void:
	var root := Node3D.new()
	root.name = "Rustbucket"
	_site_root.add_child(root)
	var rust := Build.mat(Props.RUST, 0.85, 0.3, Build.Pattern.RUST)
	# the big sunk barge, lying over on its side
	var hulk := Build.box_mesh(Vector3(9, 3.2, 26), Props.RUST)
	hulk.material_override = rust
	hulk.position = Vector3(-30, 0.4, -24)
	hulk.rotation = Vector3(0.05, 0.5, 0.35)
	root.add_child(hulk)
	var hulk_house := Build.box_mesh(Vector3(4, 3, 4), Props.RUST.darkened(0.2))
	hulk_house.material_override = rust
	hulk_house.position = Vector3(-27, 2.2, -14)
	hulk_house.rotation = Vector3(0.05, 0.5, 0.35)
	root.add_child(hulk_house)
	# old wrecks out on the flats, borrowed from the salvage models
	var kinds := ["car", "car", "vending", "car", "safe", "vending", "car"]
	for i in kinds.size():
		var shell := _salvage_model(kinds[i])
		shell.position = _seabed_spot(16.0, 92.0, true) + Vector3(0, -0.25, 0)
		shell.rotation = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-1.4, 1.4))
		root.add_child(shell)
	for i in 6:
		# stacks of tyres
		var stack := Node3D.new()
		var n := _rng.randi_range(3, 6)
		for k in n:
			var t := Props.tire(0.5)
			t.position = Vector3(_rng.randf_range(-0.05, 0.05), 0.2 + k * 0.32, 0)
			stack.add_child(t)
		stack.position = _seabed_spot(14.0, 88.0, true)
		stack.rotation = Vector3(0, 0, _rng.randf_range(-0.2, 0.2))
		root.add_child(stack)
	# breaker's yard on the shore: sheds and two gantry cranes
	var yard := Build.box_mesh(Vector3(150, 3.0, 50), Color(0.38, 0.36, 0.33))
	yard.position = Vector3(-15, 1.5, 95)
	yard.set_meta("shore", true)
	root.add_child(yard)
	for i in 5:
		var shed := Props.house(14, 7, 10, Color(0.5, 0.52, 0.5).darkened(_rng.randf() * 0.2), Color(0.55, 0.3, 0.2))
		shed.position = Vector3(-60 + i * 22, 3.0, 92)
		shed.set_meta("shore", true)
		shed.rotation.y = PI
		root.add_child(shed)
	for gx in [-20.0, 26.0]:
		var gantry := Node3D.new()
		gantry.position = Vector3(gx, 3.0, 80)
		gantry.set_meta("shore", true)
		root.add_child(gantry)
		for lx in [-5.0, 5.0]:
			var leg := Build.box_mesh(Vector3(0.8, 16, 0.8), Color(0.85, 0.55, 0.15))
			leg.position = Vector3(lx, 8, 0)
			gantry.add_child(leg)
		var beam := Build.box_mesh(Vector3(12, 1.2, 1.2), Color(0.85, 0.55, 0.15))
		beam.position = Vector3(0, 16, 0)
		gantry.add_child(beam)
		var jib := Build.box_mesh(Vector3(1.0, 1.0, 22), Color(0.85, 0.55, 0.15))
		jib.position = Vector3(0, 16.5, -8)
		gantry.add_child(jib)
	_backdrop_hills(root, 130.0, Color(0.42, 0.45, 0.3), Vector2(10, 22))


## Saltmere Edge: walls, chimneys and a church tower poking out of the mud.
func _build_saltmere() -> void:
	var root := Node3D.new()
	root.name = "Saltmere"
	_site_root.add_child(root)
	var stone := STONE.darkened(0.15)
	var stone_mat := Build.mat(stone, 0.9, 0.0, Build.Pattern.STONE)
	# ruined cottage walls in rows, like streets
	for i in 14:
		var at := _seabed_spot(15.0, 104.0, true)
		var wall := Build.box_mesh(Vector3(_rng.randf_range(3, 7), _rng.randf_range(1.0, 2.6), 0.5), stone)
		wall.material_override = stone_mat
		wall.position = at + Vector3(0, 0.4, 0)
		wall.rotation = Vector3(0, round(_rng.randf_range(-2, 2)) * PI / 2 + _rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.08, 0.08))
		root.add_child(wall)
		if i % 3 == 0:
			var chimney := Build.box_mesh(Vector3(0.8, _rng.randf_range(2.5, 4.0), 0.8), Color(0.5, 0.32, 0.25))
			chimney.position = at + Vector3(_rng.randf_range(-1.5, 1.5), 1.2, 0.6)
			root.add_child(chimney)
	# the old church tower, leaning
	var tower := Node3D.new()
	tower.position = Vector3(-24, 0, -36)
	tower.rotation = Vector3(0.08, 0.3, -0.12)
	root.add_child(tower)
	var body := Build.box_mesh(Vector3(4, 13, 4), stone)
	body.material_override = stone_mat
	body.position.y = 5.5
	tower.add_child(body)
	var belfry := Build.box_mesh(Vector3(4.4, 0.6, 4.4), stone.darkened(0.2))
	belfry.position.y = 12.2
	tower.add_child(belfry)
	var spire := Build.cylinder_mesh(3.0, 6.0, Color(0.25, 0.3, 0.3), 4, 0.02)
	spire.position.y = 15.5
	spire.rotation.y = PI / 4
	tower.add_child(spire)
	var face := Build.cylinder_mesh(0.9, 0.1, Color(0.85, 0.82, 0.7), 16)
	face.rotation.x = PI / 2
	face.position = Vector3(0, 9.5, 2.05)
	tower.add_child(face)
	# street lamps and gravestones
	for i in 8:
		var lamp := Build.cylinder_mesh(0.08, 3.2, Color(0.15, 0.17, 0.16), 6)
		lamp.position = _seabed_spot(14.0, 80.0, true) + Vector3(0, 1.3, 0)
		lamp.rotation = Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))
		root.add_child(lamp)
		var head := Build.box_mesh(Vector3(0.4, 0.5, 0.4), Color(0.15, 0.17, 0.16))
		head.position = Vector3(0, 1.7, 0)
		lamp.add_child(head)
	for i in 12:
		var grave := Build.box_mesh(Vector3(0.6, 0.9, 0.15), stone.lightened(0.1))
		grave.position = Vector3(-30 + _rng.randf_range(-6, 6), 0.3, -26 + _rng.randf_range(-5, 5))
		grave.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.3))
		root.add_child(grave)
	# what's left of the town up on the cliff
	var cliff := Build.box_mesh(Vector3(200, 12, 50), Color(0.5, 0.48, 0.42))
	# rock, not a flat grey slab: the town's cliff fills the skyline from the old streets
	cliff.material_override = AreaArt.tex_mat("cliff", Color(0.92, 0.88, 0.82), 0.12)
	cliff.position = Vector3(-15, 4, 100)
	cliff.set_meta("shore", true)
	root.add_child(cliff)
	var walls := [Color(0.85, 0.8, 0.7), Color(0.7, 0.72, 0.7), Color(0.8, 0.7, 0.6)]
	var x := -60.0
	while x < 40.0:
		var w := _rng.randf_range(5.0, 8.0)
		var hs := Props.house(w, _rng.randf_range(4.0, 6.5), 6.0, walls[_rng.randi() % walls.size()], Color(0.28, 0.3, 0.32))
		hs.position = Vector3(x + w * 0.5, 10.0, 84.0)
		hs.set_meta("shore", true)
		hs.rotation = Vector3(0, PI, _rng.randf_range(-0.04, 0.04))
		root.add_child(hs)
		x += w + _rng.randf_range(1.0, 5.0)
	_backdrop_hills(root, 130.0, GRASS, Vector2(12, 24))


## Old Saltmere's high street coming up out of the mud: rows of drowned shop
## fronts either side of a cobbled road, lamp posts leaning every which way,
## a phone box, the dry fountain, and the town hall with no clock in it.
func _build_high_street() -> void:
	var root := Node3D.new()
	root.name = "HighStreet"
	_site_root.add_child(root)
	var cobble := Build.mat(Color(0.42, 0.4, 0.36), 0.7, 0.0, Build.Pattern.STONE)
	# the road runs across the stern, then up the port side towards the shore
	for seg in [[Vector3(0, 0.03, -36), Vector3(120, 0.06, 7)], [Vector3(-40, 0.03, 4), Vector3(7, 0.06, 70)]]:
		var road := Build.box_mesh(seg[1], Color(0.42, 0.4, 0.36))
		road.material_override = cobble
		road.position = seg[0]
		root.add_child(road)
		var kerb := Build.box_mesh(Vector3(seg[1].x if seg[1].x > 20 else 0.3, 0.18, seg[1].z if seg[1].z > 20 else 0.3), STONE)
		kerb.position = seg[0] + (Vector3(0, 0.05, seg[1].z * 0.5) if seg[1].x > 20 else Vector3(seg[1].x * 0.5, 0.05, 0))
		root.add_child(kerb)
	# shop fronts: the bottom floor's still full of mud, the roofs long gone
	var kinds := ["building_A", "building_B", "building_C", "building_D", "building_E", "building_F", "building_G", "building_H"]
	var x := -66.0
	while x < 66.0:
		var w := _rng.randf_range(7.0, 10.0)
		_sunken_building(root, kinds[_rng.randi() % kinds.size()], Vector3(x + w * 0.5, -2.4, -46.0), 0.0, w)
		x += w + _rng.randf_range(0.5, 2.5)
	var z := -26.0
	while z < 36.0:
		var w := _rng.randf_range(7.0, 10.0)
		_sunken_building(root, kinds[_rng.randi() % kinds.size()], Vector3(-50.0, -2.4, z + w * 0.5), PI / 2, w)
		_sunken_building(root, kinds[_rng.randi() % kinds.size()], Vector3(45.0, -2.6, z + w * 0.5), -PI / 2, w)
		z += w + _rng.randf_range(0.5, 3.0)
	# lamp posts along the kerbs
	for i in 12:
		var lamp := Kit.make("city/streetlight.gltf", 5.0)
		var along := -55.0 + i * 10.0
		lamp.position = Vector3(along, -0.4, -32.2) if i < 10 else Vector3(-36.5, -0.4, -10.0 + (i - 10) * 22.0)
		lamp.rotation = Vector3(_rng.randf_range(-0.2, 0.2), PI if i < 10 else PI / 2, _rng.randf_range(-0.25, 0.25))
		_tint_tree(lamp, Color(0.55, 0.6, 0.55))
		root.add_child(lamp)
	# a phone box on its side and a postbox, both still red under the weed
	var phone := Build.box_mesh(Vector3(1.1, 2.6, 1.1), Color(0.62, 0.12, 0.08))
	phone.position = Vector3(18.0, 0.4, -31.0)
	phone.rotation = Vector3(0.0, 0.3, 1.35)
	root.add_child(phone)
	var post := Build.cylinder_mesh(0.3, 1.5, Color(0.65, 0.12, 0.08), 12)
	post.position = Vector3(-22.0, 0.55, -31.5)
	post.rotation.x = 0.18
	root.add_child(post)
	var cap := Build.dome_mesh(0.32, 0.2, Color(0.65, 0.12, 0.08), 12)
	cap.position = Vector3(0, 0.75, 0)
	post.add_child(cap)
	# the town square's fountain, bone dry at low tide
	var basin := Build.cylinder_mesh(3.2, 0.7, STONE, 24)
	basin.position = Vector3(-40.0, 0.15, 30.0)
	root.add_child(basin)
	var water := Build.cylinder_mesh(2.9, 0.1, Color(0.22, 0.3, 0.28), 24)
	water.position = Vector3(0, 0.33, 0)
	basin.add_child(water)
	var plinth := Build.box_mesh(Vector3(1.4, 1.6, 1.4), STONE.lightened(0.05))
	plinth.position = Vector3(0, 1.0, 0)
	basin.add_child(plinth)
	# the town hall, big and grand and missing its clock
	var hall := Node3D.new()
	hall.position = Vector3(8.0, -1.0, -60.0)
	root.add_child(hall)
	var hall_mat := Build.mat(Color(0.72, 0.68, 0.6), 0.85, 0.0, Build.Pattern.STONE)
	var front := Build.box_mesh(Vector3(18, 10, 6), STONE)
	front.material_override = hall_mat
	front.position.y = 5.0
	hall.add_child(front)
	for cx in [-6.0, -2.0, 2.0, 6.0]:
		var col := Build.cylinder_mesh(0.45, 7.0, Color(0.8, 0.77, 0.7), 12)
		col.position = Vector3(cx, 3.5, 3.6)
		hall.add_child(col)
	var pediment := Build.cylinder_mesh(9.5, 1.5, Color(0.75, 0.72, 0.65), 3)
	pediment.rotation = Vector3(PI / 2, 0, 0)
	pediment.scale = Vector3(1.0, 1.0, 0.22)
	pediment.position = Vector3(0, 10.8, 3.0)
	hall.add_child(pediment)
	var clock_tower := Build.box_mesh(Vector3(4.5, 7.0, 4.5), STONE)
	clock_tower.material_override = hall_mat
	clock_tower.position = Vector3(0, 13.5, 0)
	hall.add_child(clock_tower)
	var hole := Build.cylinder_mesh(1.4, 0.2, Color(0.08, 0.08, 0.08), 24)
	hole.rotation.x = PI / 2
	hole.position = Vector3(0, 14.0, 2.27)
	hall.add_child(hole)
	var hall_sign := Label3D.new()
	hall_sign.text = "SALTMERE TOWN HALL"
	hall_sign.font_size = 96
	hall_sign.pixel_size = 0.012
	hall_sign.outline_size = 0
	hall_sign.modulate = Color(0.25, 0.22, 0.18)
	hall_sign.position = Vector3(0, 8.3, 3.05)
	hall.add_child(hall_sign)
	_saltmere_backdrop(root)


## The foot of Saltmere's church: the tower itself towering over the flats with
## an empty belfry, the broken spire lying in the mud, the nave's ribs and
## a graveyard of leaning stones. The bell's under the barge somewhere.
func _build_bell_tower() -> void:
	var root := Node3D.new()
	root.name = "BellTower"
	_site_root.add_child(root)
	var stone := STONE.darkened(0.12)
	var stone_mat := Build.mat(stone, 0.9, 0.0, Build.Pattern.STONE)
	var tower := Node3D.new()
	tower.position = Vector3(-6.0, -1.5, -40.0)
	tower.rotation = Vector3(0.06, 0.2, -0.09)
	root.add_child(tower)
	# the quay's own bell tower model, scaled up and left a century under water
	var model := Props.custom_model("town_belltower_open")
	if model != null:
		model.scale = Vector3.ONE * 1.6
		tower.add_child(model)
		_drown(model)
	else:
		var body := Build.box_mesh(Vector3(7, 22, 7), stone)
		body.material_override = stone_mat
		body.position.y = 11.0
		tower.add_child(body)
		# the belfry: four stone corners and open arches where the bell hung
		for cx in [-1, 1]:
			for cz in [-1, 1]:
				var corner := Build.box_mesh(Vector3(1.6, 6.0, 1.6), stone)
				corner.material_override = stone_mat
				corner.position = Vector3(cx * 2.7, 25.0, cz * 2.7)
				tower.add_child(corner)
		var lintel := Build.box_mesh(Vector3(7.6, 1.0, 7.6), stone.darkened(0.15))
		lintel.position.y = 28.4
		tower.add_child(lintel)
		var beam := Build.box_mesh(Vector3(7.0, 0.5, 0.5), Props.WOOD_DARK)
		beam.position.y = 27.2
		beam.rotation.z = 0.12
		tower.add_child(beam)
		for k in 3:
			var slit := Build.box_mesh(Vector3(0.6, 2.2, 0.1), Color(0.06, 0.06, 0.06))
			slit.position = Vector3(0, 6.0 + k * 5.5, 3.52)
			tower.add_child(slit)
	# the spire snapped off and lying across the flats
	var spire := Build.cylinder_mesh(3.6, 14.0, Color(0.25, 0.3, 0.3), 4, 0.05)
	spire.position = Vector3(30.0, 1.0, -28.0)
	spire.rotation = Vector3(0.0, 0.5, PI / 2 - 0.08)
	root.add_child(spire)
	var cockerel := Build.box_mesh(Vector3(0.9, 0.7, 0.12), Color(0.55, 0.42, 0.2))
	cockerel.position = Vector3(37.0, 0.9, -24.5)
	cockerel.rotation = Vector3(1.2, 0.4, 0.3)
	root.add_child(cockerel)
	# the nave: two long walls of pointed windows, roof gone
	for side in [-1, 1]:
		var wall := Build.box_mesh(Vector3(1.2, 7.0, 30.0), stone)
		wall.material_override = stone_mat
		wall.position = Vector3(-6.0 + side * 9.0 - 30.0, 1.5, -20.0)
		wall.rotation.z = side * 0.05
		root.add_child(wall)
		for k in 5:
			var arch := Build.box_mesh(Vector3(1.3, 3.4, 2.0), Color(0.08, 0.09, 0.09))
			arch.position = wall.position + Vector3(0, 1.2, -12.0 + k * 6.0)
			root.add_child(arch)
	# the graveyard, everyone long since moved up the hill
	for i in 22:
		var g := Build.box_mesh(Vector3(0.7, _rng.randf_range(0.7, 1.3), 0.16), stone.lightened(0.12))
		g.position = Vector3(28.0 + _rng.randf_range(-9, 9), 0.25, 8.0 + _rng.randf_range(-12, 12))
		g.rotation = Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.3, 0.3))
		root.add_child(g)
	_saltmere_backdrop(root)


## A drowned building from the city kit: the ground floor sunk in the mud,
## the paint gone grey-green, leaning a touch.
func _sunken_building(root: Node3D, kind: String, at: Vector3, yaw: float, width: float) -> void:
	var b := Kit.make("city/%s_withoutBase.gltf" % kind, width, Kit.WIDTH)
	b.position = at
	b.rotation = Vector3(_rng.randf_range(-0.04, 0.04), yaw, _rng.randf_range(-0.05, 0.05))
	_drown(b)
	root.add_child(b)


## Lays the drowned look over a model (shaders/drowned.gdshader): grey-green
## soak, a tide stain up from the mud, and rust streaks.
func _drown(node: Node) -> void:
	if _drowned_mat == null:
		_drowned_mat = Build.shader_mat("res://shaders/drowned.gdshader")
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = _drowned_mat


## Sea-soaks a model: every material darkened towards a tint, keeping its texture.
func _tint_tree(node: Node, tint: Color) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var src := m.get_active_material(si) as StandardMaterial3D
			if src == null:
				continue
			var key := "%d:%s" % [src.get_instance_id(), tint.to_html()]
			if not _tinted.has(key):
				var dup := src.duplicate() as StandardMaterial3D
				dup.albedo_color = src.albedo_color * tint
				dup.roughness = maxf(src.roughness, 0.8)
				_tinted[key] = dup
			m.set_surface_override_material(si, _tinted[key])


## The new town up on the cliff, looking down on the old one.
func _saltmere_backdrop(root: Node3D) -> void:
	var cliff := Build.box_mesh(Vector3(220, 12, 50), Color(0.5, 0.48, 0.42))
	# rock, not a flat grey slab: the town's cliff fills the skyline from the old streets
	cliff.material_override = AreaArt.tex_mat("cliff", Color(0.92, 0.88, 0.82), 0.12)
	cliff.position = Vector3(-15, 4, 100)
	cliff.set_meta("shore", true)
	root.add_child(cliff)
	var walls := [Color(0.85, 0.8, 0.7), Color(0.7, 0.72, 0.7), Color(0.8, 0.7, 0.6)]
	var x := -70.0
	while x < 50.0:
		var w := _rng.randf_range(5.0, 8.0)
		var hs := Props.house(w, _rng.randf_range(4.0, 6.5), 6.0, walls[_rng.randi() % walls.size()], Color(0.28, 0.3, 0.32))
		hs.position = Vector3(x + w * 0.5, 10.0, 84.0)
		hs.set_meta("shore", true)
		hs.rotation = Vector3(0, PI, _rng.randf_range(-0.04, 0.04))
		root.add_child(hs)
		x += w + _rng.randf_range(1.0, 5.0)
	_backdrop_hills(root, 130.0, GRASS, Vector2(12, 24))


## Just the model from a salvage kind, for dressing the flats.
func _salvage_model(kind: String) -> Node3D:
	var sv: Node = load("res://scripts/salvage.gd").new()
	sv.call("set_kind", kind)
	var m: Node3D = sv.get("_model")
	sv.remove_child(m)
	sv.free()
	m.name = "Wreck"
	return m


## Harbour Dock: a stone quay along the starboard side with mooring bollards,
## and Harbour Supply Co., a walk-in shop (the world fills it with stock).
const QUAY_EDGE := 11.2
const STORE_X := 17.0  # open front of the shop
const STORE_DEPTH := 12.0
const STORE_HALF_W := 8.0


## The barge's lines to the quay bollards: only shown while she's tied up there.
var moor_lines: Array[Node3D] = []


func show_moor_lines(on: bool) -> void:
	for l in moor_lines:
		if is_instance_valid(l):
			l.visible = on


func _build_dock() -> void:
	moor_lines.clear()
	var root := Node3D.new()
	root.name = "Dock"
	_site_root.add_child(root)
	var stone_mat := Build.mat(STONE, 0.9, 0.0, Build.Pattern.STONE)
	var quay_len := 60.0
	var quay := Build.box_mesh(Vector3(40, 5.0, quay_len), STONE)
	quay.material_override = stone_mat
	quay.position = Vector3(QUAY_EDGE + 20.0, DECK_Y - 2.5, 0)
	root.add_child(quay)
	root.add_child(Build.static_collider(Vector3(40, 5.0, quay_len), quay.position, "QuayCollider"))
	var kerb := Build.box_mesh(Vector3(0.5, 0.18, quay_len), STONE.darkened(0.2))
	kerb.position = Vector3(QUAY_EDGE + 0.25, DECK_Y + 0.09, 0)
	root.add_child(kerb)
	var weed := Build.box_mesh(Vector3(0.08, 1.0, quay_len), Color(0.2, 0.28, 0.14))
	weed.position = Vector3(QUAY_EDGE - 0.02, 0.9, 0)
	root.add_child(weed)
	# wooden fenders where the barge rubs
	for z in range(-24, 25, 4):
		var fender := Build.box_mesh(Vector3(0.3, 2.6, 0.35), Props.WOOD_DARK)
		fender.position = Vector3(QUAY_EDGE - 0.15, 1.0, z)
		root.add_child(fender)
	# an iron ladder up the quay face, for anyone who ends up in the water
	var iron := Color(0.22, 0.2, 0.19)
	var foot := -1.4
	for sz in [-0.24, 0.24]:
		var stile := Build.cylinder_mesh(0.035, DECK_Y + 0.9 - foot, iron, 8)
		stile.position = Vector3(QUAY_EDGE - 0.12, (DECK_Y + 0.9 + foot) * 0.5, QUAY_LADDER_Z + sz)
		root.add_child(stile)
		var hoop := Build.cylinder_mesh(0.035, 0.6, iron, 8)
		hoop.rotation.z = PI / 2
		hoop.position = Vector3(QUAY_EDGE + 0.18, DECK_Y + 0.9, QUAY_LADDER_Z + sz)
		root.add_child(hoop)
	var ry := foot + 0.2
	while ry < DECK_Y:
		var rung := Build.cylinder_mesh(0.025, 0.48, iron.lightened(0.1), 6)
		rung.rotation.x = PI / 2
		rung.position = Vector3(QUAY_EDGE - 0.12, ry, QUAY_LADDER_Z)
		root.add_child(rung)
		ry += 0.3
	# bollards with the barge's mooring lines
	for z in [-6.5, 6.5]:
		var bollard := Build.cylinder_mesh(0.22, 0.55, Color(0.15, 0.15, 0.16), 12, 0.18)
		bollard.position = Vector3(QUAY_EDGE + 0.9, DECK_Y + 0.27, z)
		root.add_child(bollard)
		var cap := Build.cylinder_mesh(0.3, 0.08, Color(0.15, 0.15, 0.16), 12)
		cap.position = bollard.position + Vector3(0, 0.3, 0)
		root.add_child(cap)
		var line := Build.cylinder_mesh(0.03, 1.0, Props.ROPE, 6)
		line.set_meta("soft", true)
		line.visible = false
		root.add_child(line)
		Build.stretch_between(line, Vector3(4.9, DECK_Y + 0.8, z * 0.95), bollard.position + Vector3(0, 0.2, 0))
		moor_lines.append(line)
	# lamp posts, crates, barrels and the odd parked car along the quay
	for z in [-16.0, -2.0, 19.0]:
		var lamp := Kit.make("city/streetlight.gltf", 4.6, Kit.HEIGHT)
		lamp.position = Vector3(QUAY_EDGE + 1.6, DECK_Y, z)
		lamp.rotation.y = -PI / 2  # arm out over the water
		root.add_child(lamp)
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.82, 0.55)
		glow.light_energy = 0.8
		glow.omni_range = 7.0
		glow.position = lamp.position + Vector3(-0.8, 4.2, 0)
		root.add_child(glow)
	var crate_models := ["medieval/decoration/props/crate_A_big.gltf", "medieval/decoration/props/crate_B_big.gltf", "medieval/decoration/props/crate_long_A.gltf",
		"restaurant/crate_carrots.gltf", "restaurant/crate_potatoes.gltf", "spacebase/cargo_A.gltf"]
	for i in 8:
		var c := Kit.make(crate_models[i % crate_models.size()], _rng.randf_range(0.8, 1.2), Kit.WIDTH)
		c.position = Vector3(QUAY_EDGE + _rng.randf_range(2.5, 4.5), DECK_Y, _rng.randf_range(17.0, 22.0) * (1 if i % 2 == 0 else -1))
		c.rotation.y = _rng.randf() * TAU
		root.add_child(c)
	for i in 5:
		var b := Kit.make(Props.PH + "wine_barrel_01/wine_barrel_01.gltf", 0.95, Kit.HEIGHT)
		b.position = Vector3(QUAY_EDGE + 3.2 + (i % 2) * 0.75, DECK_Y, -11.0 - (i / 2) * 0.75)
		root.add_child(b)
	var pile := Kit.make("dungeon/barrel_small_stack.gltf.glb", 1.4, Kit.HEIGHT)
	pile.position = Vector3(QUAY_EDGE + 4.4, DECK_Y, -13.2)
	root.add_child(pile)
	for i in 2:
		var car := Kit.make(["city/car_sedan.gltf", "city/car_stationwagon.gltf"][i], 4.3)
		car.position = Vector3(QUAY_EDGE + 28.0 + i * 2.6, DECK_Y, 24.0 + i * 0.6)
		car.rotation.y = 0.05 * i
		root.add_child(car)
	var bin := Kit.make("city/dumpster.gltf", 2.0)
	bin.position = Vector3(QUAY_EDGE + 36.0, DECK_Y, -25.0)
	bin.rotation.y = PI / 2
	root.add_child(bin)
	for z in [-8.0, 4.0]:
		var bench := Kit.make("city/bench.gltf", 1.9)
		bench.position = Vector3(QUAY_EDGE + 2.6, DECK_Y, z)
		bench.rotation.y = -PI / 2
		root.add_child(bench)
	_build_store(root)
	_dock_root = root
	_rebuild_town()


func _build_store(root: Node3D) -> void:
	var store := Node3D.new()
	store.name = "Store"
	store.position = Vector3(STORE_X, DECK_Y, 0)
	root.add_child(store)
	var wall_col := Color(0.86, 0.74, 0.52)  # warm cream inside, like an old chandlery
	var trim := Color(0.92, 0.9, 0.84)
	var wood_mat := Build.mat(Props.WOOD, 0.85, 0.0, Build.Pattern.WOOD)
	var h := 4.6
	# floorboards
	var floor_mesh := Build.box_mesh(Vector3(STORE_DEPTH, 0.08, STORE_HALF_W * 2.0), Props.WOOD.darkened(0.15))
	floor_mesh.material_override = wood_mat
	floor_mesh.position = Vector3(STORE_DEPTH * 0.5, 0.04, 0)
	store.add_child(floor_mesh)
	# back and side walls (the front is open, like a chandler's shed)
	var back := Build.box_mesh(Vector3(0.25, h, STORE_HALF_W * 2.0), wall_col)
	back.position = Vector3(STORE_DEPTH, h * 0.5, 0)
	store.add_child(back)
	store.add_child(Build.static_collider(Vector3(0.25, h, STORE_HALF_W * 2.0), back.position))
	for sz in [-STORE_HALF_W, STORE_HALF_W]:
		var side := Build.box_mesh(Vector3(STORE_DEPTH, h, 0.25), wall_col)
		side.position = Vector3(STORE_DEPTH * 0.5, h * 0.5, sz)
		store.add_child(side)
		store.add_child(Build.static_collider(Vector3(STORE_DEPTH, h, 0.25), side.position))
		var post := Build.box_mesh(Vector3(0.35, h, 0.35), trim)
		post.position = Vector3(0, h * 0.5, sz)
		store.add_child(post)
	# front pillars either side of the doorway
	for sz in [-3.0, 3.0]:
		var pillar := Build.box_mesh(Vector3(0.3, h, 0.3), trim)
		pillar.position = Vector3(0, h * 0.5, sz)
		store.add_child(pillar)
		store.add_child(Build.static_collider(Vector3(0.3, h, 0.3), pillar.position))
	# pitched roof
	for side_sign in [-1.0, 1.0]:
		var slope := Build.box_mesh(Vector3(STORE_DEPTH + 1.0, 0.2, STORE_HALF_W + 0.8), Color(0.55, 0.22, 0.15))
		slope.position = Vector3(STORE_DEPTH * 0.5, h + 1.1, side_sign * (STORE_HALF_W * 0.5 + 0.2))
		slope.rotation.x = side_sign * 0.28
		store.add_child(slope)
	var ceiling := Build.box_mesh(Vector3(STORE_DEPTH, 0.1, STORE_HALF_W * 2.0), Props.WOOD_DARK)
	ceiling.position = Vector3(STORE_DEPTH * 0.5, h, 0)
	store.add_child(ceiling)
	# sign over the front
	var board := Build.box_mesh(Vector3(0.15, 1.1, 9.0), Color(0.12, 0.2, 0.25))
	board.position = Vector3(-0.15, h + 0.3, 0)
	store.add_child(board)
	var store_sign := Label3D.new()
	store_sign.text = "HARBOUR SUPPLY CO."
	store_sign.font = UIKit.heading_font()
	store_sign.font_size = 120
	store_sign.outline_size = 16
	store_sign.outline_modulate = Color(0.1, 0.05, 0.02)
	store_sign.modulate = Color(1.0, 0.84, 0.35)
	store_sign.pixel_size = 0.006
	store_sign.position = Vector3(-0.25, h + 0.3, 0)
	store_sign.rotation.y = -PI / 2
	store.add_child(store_sign)
	var sub := Label3D.new()
	sub.text = "if it floats, sinks or rusts, we've got a bit for it"
	sub.font_size = 40
	sub.outline_size = 6
	sub.pixel_size = 0.005
	sub.position = Vector3(-0.25, h - 0.15, 0)
	sub.rotation.y = -PI / 2
	store.add_child(sub)
	# warm lights inside
	for z in [-4.5, 0.0, 4.5]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.62)
		light.light_energy = 2.2
		light.omni_range = 8.0
		light.position = Vector3(STORE_DEPTH * 0.5, h - 0.4, z)
		store.add_child(light)
		var shade := Build.cylinder_mesh(0.35, 0.25, Color(0.15, 0.3, 0.25), 12, 0.1)
		shade.position = light.position + Vector3(0, 0.2, 0)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # or the ceiling's all dark circles
		store.add_child(shade)
	# counter at the back with a till and a bell
	var counter := Build.box_mesh(Vector3(1.0, 1.0, 4.0), Props.WOOD_DARK)
	counter.material_override = wood_mat
	counter.position = Vector3(STORE_DEPTH - 1.4, 0.5, 0)
	store.add_child(counter)
	store.add_child(Build.static_collider(Vector3(1.0, 1.0, 4.0), counter.position))
	# the finished chandlery: walls, roof, sign, shades and counter in one;
	# the colliders and lights above stay as they are
	var shell := Props.custom_model("store_building")
	if shell != null:
		for c in store.get_children():
			if c is MeshInstance3D or c is Label3D:
				(c as Node3D).visible = false
		store.add_child(shell)
	var till := Build.box_mesh(Vector3(0.4, 0.3, 0.5), Color(0.75, 0.6, 0.3))
	till.position = counter.position + Vector3(0, 0.65, 0.8)
	store.add_child(till)
	var register := Props.custom_model("cash_register")
	if register != null:
		register.position = counter.position + Vector3(0, 0.5, 1.55)
		register.rotation.y = -PI / 2 - 0.25
		store.add_child(register)
		till.visible = false
	# how to hook a load up, in pictures, on the wall behind the till
	var chart := HookChart.build()
	chart.position = Vector3(STORE_DEPTH - 0.17, 2.35, 0)
	chart.rotation.y = -PI / 2
	store.add_child(chart)


# --- Far-off land, and what the hull can hit ----------------------------------------

## every spot's shore (the land, the town, the hills behind), built once so
## it can be seen across the sea from anywhere; the one for the spot she's at
## is hidden while the full spot is built there
var _far: Array[Node3D] = []
## the things standing up off the bottom at this spot (wrecks, masts, posts),
## [Rect2 in the spot's own space, top y]: the hull hits them if they reach
## up past her keel
var obstacles: Array = []


## The hull outline for collisions: [half beam, stern z, bow z].
func hull_box() -> Vector3:
	return Vector3(_hull_hx, _hull_z0, _hull_z1 + _hull_extra)


func _build_far_shores() -> void:
	var keep_root := _site_root
	for id in Sites.count():
		if Sites.is_area(id):
			# the islands show their ground from afar and get dressed as you
			# close on them; the dive spots are all under the water
			var view := AreaArt.far_view(id) if Sites.kind(id) == "island" else Node3D.new()
			view.name = "FarShore%d" % id
			world_root.add_child(view)
			_far.append(view)
			continue
		_site_root = Node3D.new()
		_rng.seed = 20261210 + id * 7919
		var land: Array[Node3D] = []
		if Sites.is_dock(id):
			_build_harbour()
		else:
			_build_tide_pools()
			match id:
				1: _build_bonehulk()
				2: _build_rustbucket()
				3: _build_saltmere()
				5: _build_high_street()
				6: _build_bell_tower()
				_: _build_harbour()
		for group in _site_root.get_children():
			if group is GeometryInstance3D:
				continue
			var all_land: bool = group.has_meta("shore")
			for c in group.get_children():
				var n := c as Node3D
				if n != null and (n.has_meta("shore") or (all_land and not n.has_meta("seabed"))):
					land.append(n)
		var far := Node3D.new()
		far.name = "FarShore%d" % id
		var rects: Array[Rect2] = []
		for n in land:
			var box := _local_box(n, _site_root)
			if box.size != Vector3.ZERO and box.end.y > 1.0 and not n.has_meta("soft"):
				rects.append(Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z)))
			var xf := _local_xf(n, _site_root)
			n.get_parent().remove_child(n)
			n.transform = xf
			far.add_child(n)
		if Sites.is_dock(id):
			# the quay she ties up beside (the crates and lamps on it only come
			# with the spot itself)
			var quay := Build.box_mesh(Vector3(40, 5.0, 60.0), STONE)
			quay.material_override = Build.mat(STONE, 0.9, 0.0, Build.Pattern.STONE)
			quay.position = Vector3(QUAY_EDGE + 20.0, DECK_Y - 2.5, 0)
			far.add_child(quay)
			rects.append(Rect2(Vector2(QUAY_EDGE, -30.0), Vector2(40.0, 60.0)))
		_site_root.free()
		for g in far.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# the little stuff drops out with distance, the hills stay to the horizon
			var size := (_local_xf(gi, far).basis * gi.get_aabb().size).length()
			gi.visibility_range_end = clampf(size * 45.0, 90.0, 2600.0)
			gi.visibility_range_end_margin = gi.visibility_range_end * 0.1
		for l in far.find_children("*", "Light3D", true, false):
			l.queue_free()
		Sites.set_land(id, _trim_rects(rects))
		world_root.add_child(far)
		_far.append(far)
	_site_root = keep_root


## Drops rects that sit wholly inside another one.
static func _trim_rects(rects: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in rects.size():
		var inside := false
		for j in rects.size():
			if i != j and rects[j].encloses(rects[i]) and (not rects[i].encloses(rects[j]) or j < i):
				inside = true
				break
		if not inside:
			out.append(rects[i])
	return out


## A node's transform relative to an ancestor that may not be in the tree.
static func _local_xf(n: Node, root: Node) -> Transform3D:
	var xf := Transform3D()
	var p := n
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## The box round everything drawn in a node, in an ancestor's space.
static func _local_box(n: Node, root: Node) -> AABB:
	var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
	meshes.append_array(n.find_children("*", "MultiMeshInstance3D", true, false))
	if n is MeshInstance3D or n is MultiMeshInstance3D:
		meshes.append(n)
	var out := AABB()
	var first := true
	for m in meshes:
		var g := m as GeometryInstance3D
		if g.has_meta("soft") or not g.visible:
			continue
		var box := _local_xf(g, root) * g.get_aabb()
		if box.size == Vector3.ZERO:
			continue
		out = box if first else out.merge(box)
		first = false
	return out


## An island's trees and buildings go up on its far view inside this, and come
## down again past the second distance.
const FAR_DRESS_NEAR := 700.0
const FAR_DRESS_FAR := 900.0


func _place_far_shores() -> void:
	if site < 0:
		return
	var here := Sites.sea_pos(site)
	for id in _far.size():
		var d := Sites.sea_pos(id) - here
		_far[id].visible = id != site
		_far[id].position = Vector3(d.x, _lift, d.y)
		if Sites.is_area(id) and Sites.kind(id) == "island":
			var dressed := _far[id].has_node("Dressing")
			if not dressed and id != site and d.length() < FAR_DRESS_NEAR:
				AreaArt.far_dress(id, _far[id])
			elif dressed and (id == site or d.length() > FAR_DRESS_FAR):
				_far[id].get_node("Dressing").free()


## Notes what stands up off the bottom at this spot, for the hull to hit.
func _measure_obstacles() -> void:
	obstacles.clear()
	for group in _site_root.get_children():
		if group is GeometryInstance3D or group == _shore or group.name in ["SeabedJunk", "Flats"]:
			continue
		for c in group.get_children():
			var n := c as Node3D
			if n == null or n.has_meta("soft") or n.has_meta("carpet"):
				continue
			var box := _local_box(n, _site_root)
			if box.size == Vector3.ZERO or box.end.y < 1.2 or box.size.x > 30.0 or box.size.z > 30.0:
				continue
			obstacles.append([Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z)), box.end.y])
