extends RefCounted
## What a rope can land on: the ground (asked of the world through `floor_at`)
## and one box, the load on the hook. Shared by every rope on the crane.

## Vector3 -> float: height of the ground or deck under a point.
var floor_at: Callable
## nothing to land on above this height, so ropes up here skip the checks
var ceiling := 3.0
var box_on := false
var box_xf := Transform3D.IDENTITY
var box_inv := Transform3D.IDENTITY
var box_centre := Vector3.ZERO
var box_half := Vector3.ONE
## how high the load stands over its box's middle, on a grid that covers it
var tops := PackedFloat32Array()
var cells := Vector2i.ZERO
## the same spread out a cell every way, so a span bent over an edge clears it
var spread := PackedFloat32Array()
## set by push_out when the point it was given was touching the box
var hit := false
## the barge's hull as a box: half beam, stern z, bow z, deck height. Rope
## that ends up inside it is pushed back out over the gunwale. x 0 for none.
var hull := Vector4.ZERO
const HULL_FOOT := -0.4


## heights, across: how the top of it goes up and down, if it isn't just flat.
func set_box(xf: Transform3D, centre: Vector3, half: Vector3, heights := PackedFloat32Array(), across := Vector2i.ZERO, wide := PackedFloat32Array()) -> void:
	box_on = true
	tops = heights
	cells = across
	spread = wide
	box_xf = xf
	box_inv = xf.affine_inverse()
	box_centre = centre
	box_half = half


func floor_y(p: Vector3) -> float:
	if floor_at.is_valid():
		var y: float = floor_at.call(p)
		return y
	return 0.0


## Height of the load over its box's middle at a spot on the plan of it.
func top_at(x: float, z: float, wide := false) -> float:
	var grid := spread if wide else tops
	if grid.is_empty():
		return box_half.y
	var u := clampf((x / box_half.x + 1.0) * 0.5, 0.0, 1.0) * (cells.x - 1)
	var v := clampf((z / box_half.z + 1.0) * 0.5, 0.0, 1.0) * (cells.y - 1)
	var i := mini(int(u), cells.x - 2)
	var j := mini(int(v), cells.y - 2)
	var at := j * cells.x + i
	u -= i
	return lerpf(lerpf(grid[at], grid[at + 1], u), lerpf(grid[at + cells.x], grid[at + cells.x + 1], u), v - j)


## Height of whatever is under a point: the ground, or the top of the box.
func support_y(p: Vector3) -> float:
	var y := floor_y(p)
	if box_on:
		var l := box_inv * p - box_centre
		if absf(l.x) < box_half.x and absf(l.z) < box_half.z and l.y > -box_half.y:
			y = maxf(y, (box_xf * (Vector3(l.x, top_at(l.x, l.z), l.z) + box_centre)).y)
	return y


## Moves a point of radius r out of the load, up through its top or out
## through the nearest side (never out of the bottom).
func push_out(p: Vector3, r: float) -> Vector3:
	hit = false
	var l := box_inv * p - box_centre
	var dx := box_half.x + r - absf(l.x)
	if dx <= 0.0:
		return p
	var dz := box_half.z + r - absf(l.z)
	if dz <= 0.0:
		return p
	var top := top_at(l.x, l.z, true)
	var dy := top + r - l.y
	if dy <= 0.0 or l.y < -box_half.y - r:
		return p
	hit = true
	if dy <= dx and dy <= dz:
		l.y = top + r
	elif dx <= dz:
		l.x = (box_half.x + r) * (1.0 if l.x >= 0.0 else -1.0)
	else:
		l.z = (box_half.z + r) * (1.0 if l.z >= 0.0 else -1.0)
	return box_xf * (l + box_centre)


## Moves a point of radius r out of the hull through its nearest face: up
## onto the deck, or out past the side it's nearest.
func push_hull(p: Vector3, r: float) -> Vector3:
	hit = false
	if hull.x <= 0.0 or p.y > hull.w + r or p.y < HULL_FOOT:
		return p
	var dx := hull.x + r - absf(p.x)
	var d_aft := p.z - (hull.y - r)
	var d_fwd := hull.z + r - p.z
	if dx <= 0.0 or d_aft <= 0.0 or d_fwd <= 0.0:
		return p
	hit = true
	var dy := hull.w + r - p.y
	var least := minf(minf(dy, dx), minf(d_aft, d_fwd))
	if least == dy:
		p.y = hull.w + r
	elif least == dx:
		p.x = (hull.x + r) * (1.0 if p.x >= 0.0 else -1.0)
	elif least == d_aft:
		p.z = hull.y - r
	else:
		p.z = hull.z + r
	return p


## Whether a point is over the hull's deck plan.
func over_hull(p: Vector3) -> bool:
	return hull.x > 0.0 and absf(p.x) < hull.x and p.z > hull.y and p.z < hull.z


## Where a straight run from `a` (up over the deck) down to `b` (below the deck,
## off the side) would come up against the deck edge: the rope bends there
## instead. INF if the straight run clears it.
func gunwale(a: Vector3, b: Vector3) -> Vector3:
	if hull.x <= 0.0 or a.y <= hull.w or b.y >= hull.w or not over_hull(a) or over_hull(b):
		return Vector3.INF
	var dx := b.x - a.x
	var dz := b.z - a.z
	var t := 1.0
	if dx > 0.0001:
		t = minf(t, (hull.x - a.x) / dx)
	elif dx < -0.0001:
		t = minf(t, (-hull.x - a.x) / dx)
	if dz > 0.0001:
		t = minf(t, (hull.z - a.z) / dz)
	elif dz < -0.0001:
		t = minf(t, (hull.y - a.z) / dz)
	var e := a.lerp(b, clampf(t, 0.0, 1.0))
	if e.y >= hull.w:
		return Vector3.INF
	e.y = hull.w
	return e
