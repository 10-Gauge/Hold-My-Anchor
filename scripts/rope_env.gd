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
## set by push_out when the point it was given was touching the box
var hit := false


func set_box(xf: Transform3D, centre: Vector3, half: Vector3) -> void:
	box_on = true
	box_xf = xf
	box_inv = xf.affine_inverse()
	box_centre = centre
	box_half = half


func floor_y(p: Vector3) -> float:
	if floor_at.is_valid():
		var y: float = floor_at.call(p)
		return y
	return 0.0


## Height of whatever is under a point: the ground, or the top of the box.
func support_y(p: Vector3) -> float:
	var y := floor_y(p)
	if box_on:
		var l := box_inv * p - box_centre
		if absf(l.x) < box_half.x and absf(l.z) < box_half.z and l.y > -box_half.y:
			y = maxf(y, (box_xf * (Vector3(l.x, box_half.y, l.z) + box_centre)).y)
	return y


## Moves a point of radius r out of the box through the nearest face (never
## out of the bottom).
func push_out(p: Vector3, r: float) -> Vector3:
	hit = false
	var l := box_inv * p - box_centre
	var dx := box_half.x + r - absf(l.x)
	if dx <= 0.0:
		return p
	var dz := box_half.z + r - absf(l.z)
	if dz <= 0.0:
		return p
	var dy := box_half.y + r - absf(l.y)
	if dy <= 0.0:
		return p
	hit = true
	if l.y > 0.0 and dy <= dx and dy <= dz:
		l.y = box_half.y + r
	elif dx <= dz:
		l.x = (box_half.x + r) * (1.0 if l.x >= 0.0 else -1.0)
	else:
		l.z = (box_half.z + r) * (1.0 if l.z >= 0.0 else -1.0)
	return box_xf * (l + box_centre)
