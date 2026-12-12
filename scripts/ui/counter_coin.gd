extends Control
## The gold coin that sits beside the money counter. Takes a knock and spins
## round every time a coin lands on it, then settles face-on again.

const CoinRush := preload("res://scripts/ui/coin_rush.gd")

var px := 15.0
var spin := 0.0
var spin_v := 0.0
var glow := 0.0


func _init(radius: float) -> void:
	px = radius
	custom_minimum_size = Vector2(radius * 2.0 + 10.0, radius * 2.0 + 10.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pivot_offset = custom_minimum_size * 0.5


func hit(strength: float) -> void:
	spin_v = minf(spin_v + 10.0 * strength, 40.0)
	glow = minf(glow + 0.45 * strength, 1.0)
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	spin += spin_v * delta
	spin_v *= exp(-2.5 * delta)
	var rest := roundf(spin / PI) * PI
	if spin_v < 2.0:
		spin = move_toward(spin, rest, delta * 5.0)
		spin_v = move_toward(spin_v, 0.0, delta * 6.0)
	glow = move_toward(glow, 0.0, delta * 2.2)
	queue_redraw()
	if spin_v <= 0.0 and glow <= 0.0 and is_equal_approx(spin, rest):
		spin = 0.0
		set_process(false)


func _draw() -> void:
	var c := size * 0.5
	if glow > 0.01:
		draw_circle(c, px * (1.15 + 0.45 * glow), Color(1.0, 0.8, 0.3, 0.22 * glow))
	CoinRush.draw_coin(self, c, px, spin)
