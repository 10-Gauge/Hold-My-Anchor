extends CanvasLayer
## In-game HUD: money, tide clock, bag, control hints, crane readout, hand
## signals, toasts and the end-of-tide report.

const FindsScript := preload("res://scripts/finds.gd")
const CraneGaugeScript := preload("res://scripts/ui/crane_gauge.gd")
const SalvageMeterScript := preload("res://scripts/ui/salvage_meter.gd")
const KeycapScript := preload("res://scripts/ui/keycap.gd")
const HelmDashScript := preload("res://scripts/ui/helm_dash.gd")
const StatRowScript := preload("res://scripts/ui/stat_row.gd")
const TideReportScript := preload("res://scripts/ui/tide_report.gd")
const ControlsCardScript := preload("res://scripts/ui/controls_card.gd")
const CoinRushScript := preload("res://scripts/ui/coin_rush.gd")
const CounterCoinScript := preload("res://scripts/ui/counter_coin.gd")

var _money: Label
var _money_coin: CounterCoinScript
var _rush: CoinRushScript
var _gain: Label  # "+$1,200" that pops up beside the counter
var _gain_amount := 0
var _gain_t := 0.0
var _money_known := false
var _pay_queue := 0  # pay that's come in but whose coins haven't been thrown yet
var _pay_wait := 0.0
var _pay_from := Vector2.ZERO
var _pay_from_age := 99.0
var _clinks := 0  # coins landed in this run, for the rising pitch
var _clink_t := 0.0
var _clink_gap := 0.0
var _hauls: StatRowScript
var _crew: StatRowScript
var _tide_panel: PanelContainer
var _tide_title: Label
var _tide_time: Label
var _tide_bar: ProgressBar
var _bag_panel: PanelContainer
var _bag_label: StatRowScript
var _hint_rows: VBoxContainer
var _last_hint := ""
var _chip_re := RegEx.create_from_string("\\{([a-z_]+)\\|?([^}]*)\\}")
var _key_re := RegEx.create_from_string("\\[([A-Za-z0-9 ]{1,12})\\]")
var _salvage: SalvageMeterScript
var _controls: ControlsCardScript
var _tip: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _tip_price: Label
var _hint_panel: PanelContainer
var _crane_panel: PanelContainer
const CRANE_FONT := 23
var _crane_label: RichTextLabel
var _helm: HelmDashScript
var _gauge: CraneGaugeScript
var _danger: ColorRect
var _danger_k := 0.0
var _danger_want := 0.0
var _signal: Label
var _toasts: VBoxContainer
var _report: TideReportScript
var _signal_t := 0.0
var _report_t := 0.0
var _t := 0.0
var _shown_money := 0.0
var _target_money := 0
var _tick_t := 0.0
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _health_bar: ProgressBar
var _health_fill: StyleBoxFlat
var _flash: ColorRect
var _splats: _Splats
var _ko: Control
var _ko_label: Label
var _feed: VBoxContainer
var _left: StatRowScript
var _left_was := Vector2i(-1, -1)
var _feed_rows := {}  # item name -> [row, count, time left]
var _full_bar: PanelContainer
var _full_was := false
var _cards: Array = []  # discovery cards waiting their turn
var _card_busy := false
var _card: Control = null
var _card_tween: Tween = null


func _ready() -> void:
	layer = 1

	# red creeping in round the edge of the screen when the crane's about to
	# let go; under everything else
	_danger = ColorRect.new()
	_danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge := ShaderMaterial.new()
	edge.shader = Shader.new()
	edge.shader.code = """shader_type canvas_item;
uniform float amount = 0.0;
uniform float beat = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// squarer than a circle, so it hugs the corners of a wide screen
	float d = pow(pow(abs(p.x), 3.0) + pow(abs(p.y), 3.0), 1.0 / 3.0);
	float rim = smoothstep(0.8, 1.12, d);
	COLOR = vec4(0.75, 0.06, 0.02, rim * amount * (0.24 + 0.14 * beat));
}"""
	_danger.material = edge
	_danger.visible = false
	add_child(_danger)

	# money and crew, top left, on a pane of glass
	var tl_panel := _pill()
	tl_panel.position = Vector2(16, 12)
	add_child(tl_panel)
	var tl := UIKit.vbox(1)
	tl_panel.add_child(tl)
	var money_row := HBoxContainer.new()
	money_row.add_theme_constant_override("separation", 6)
	money_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(money_row)
	_money_coin = CounterCoinScript.new(14.0)
	money_row.add_child(_money_coin)
	_money = _label(34, UIKit.ACCENT, true)
	money_row.add_child(_money)
	_hauls = StatRowScript.new(18.0, 16)
	tl.add_child(_hauls)
	_left = StatRowScript.new(18.0, 16)
	tl.add_child(_left)
	_crew = StatRowScript.new(16.0, 14)
	tl.add_child(_crew)
	# health: a little red bar under the crew list
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	tl.add_child(hrow)
	hrow.add_child(StatRowScript.Icon.new("heart", Color(1.0, 0.42, 0.38), 16.0))
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(150, 8)
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var hbg := StyleBoxFlat.new()
	hbg.bg_color = Color(1, 1, 1, 0.12)
	hbg.set_corner_radius_all(4)
	_health_fill = StyleBoxFlat.new()
	_health_fill.bg_color = Color(0.85, 0.22, 0.18)
	_health_fill.set_corner_radius_all(4)
	_health_bar.add_theme_stylebox_override("background", hbg)
	_health_bar.add_theme_stylebox_override("fill", _health_fill)
	_health_bar.max_value = 100
	_health_bar.value = 100
	hrow.add_child(_health_bar)

	# red flash when something hurts you, and gull mess on the "lens"
	_flash = ColorRect.new()
	_flash.color = Color(0.85, 0.05, 0.02, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_splats = _Splats.new()
	_splats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_splats)

	# knocked out
	_ko = ColorRect.new()
	(_ko as ColorRect).color = Color(0.05, 0.02, 0.08, 0.55)
	_ko.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ko.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ko.visible = false
	add_child(_ko)
	_ko_label = UIKit.title("SEEING STARS...", 72)
	_ko_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_ko_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ko_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ko_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko.add_child(_ko_label)
	var ko_sub := _label(22, UIKit.TEXT)
	ko_sub.text = "Back on deck in a sec. You don't lose a thing."
	ko_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ko_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ko_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ko_sub.position.y += 60
	_ko.add_child(ko_sub)

	# tide clock, top centre
	_tide_panel = _pill()
	_tide_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tide_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tide_panel.position.y = 12
	_tide_panel.custom_minimum_size = Vector2(240, 0)
	add_child(_tide_panel)
	var tbox := UIKit.vbox(2)
	_tide_panel.add_child(tbox)
	_tide_title = _label(13, UIKit.MUTED, true)
	_tide_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_title)
	_tide_time = _label(30, UIKit.ACCENT, true)
	_tide_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tbox.add_child(_tide_time)
	_tide_bar = ProgressBar.new()
	_tide_bar.show_percentage = false
	_tide_bar.custom_minimum_size = Vector2(0, 5)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.12)
	bar_bg.set_corner_radius_all(3)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = Color(0.35, 0.7, 0.8)
	bar_fg.set_corner_radius_all(3)
	_tide_bar.add_theme_stylebox_override("background", bar_bg)
	_tide_bar.add_theme_stylebox_override("fill", bar_fg)
	tbox.add_child(_tide_bar)

	# toasts, top right
	# what you just picked up, stacked by the crosshair
	_feed = VBoxContainer.new()
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_feed.position += Vector2(46, 18)
	_feed.add_theme_constant_override("separation", 0)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	# hazard tape across the bottom when the bag can't take any more
	_full_bar = PanelContainer.new()
	var tape := glass_style(18.0, 8.0)
	tape.border_color = Color(1.0, 0.45, 0.35, 0.8)
	tape.set_border_width_all(2)
	_full_bar.add_theme_stylebox_override("panel", tape)
	_full_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_full_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_full_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_full_bar.position.y -= 196
	_full_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full_bar.visible = false
	add_child(_full_bar)
	# a full bag, then an arrow to the crate it goes in
	var full_l := StatRowScript.new(30.0, 22)
	full_l.set_items([
		{"icon": "bag", "text": "FULL", "color": Color(1.0, 0.45, 0.35), "text_color": Color(1.0, 0.6, 0.5)},
		{"icon": "arrow_r", "color": Color(1, 1, 1, 0.7)},
		{"icon": "crate", "color": Color(0.9, 0.7, 0.45)},
	])
	_full_bar.add_child(full_l)

	_toasts = VBoxContainer.new()
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.position += Vector2(-20, 14)
	_toasts.custom_minimum_size = Vector2(368, 0)
	_toasts.add_theme_constant_override("separation", 6)
	add_child(_toasts)

	# crosshair
	var cross := _label(22, Color(1, 1, 1, 0.8))
	cross.text = "·"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
	cross.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(cross)

	# hand signals, upper middle
	_signal = _label(40, UIKit.ACCENT, true)
	_signal.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_signal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_signal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_signal.position.y = 130
	_signal.visible = false
	add_child(_signal)

	# what you can do with what you're looking at: a row per action, key
	# first, just below and right of the crosshair
	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint_panel.offset_left = 30.0
	_hint_panel.offset_top = 26.0
	_hint_panel.offset_right = 30.0
	_hint_panel.offset_bottom = 26.0
	add_child(_hint_panel)
	_hint_rows = VBoxContainer.new()
	_hint_rows.add_theme_constant_override("separation", 6)
	_hint_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.add_child(_hint_rows)
	# the controls of whatever you're driving, laid out like the keyboard
	_controls = ControlsCardScript.new()
	_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_controls.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_controls.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_controls.visible = false
	add_child(_controls)
	# the buried piece you're looking at, just above and right of the crosshair
	_salvage = SalvageMeterScript.new()
	_salvage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_salvage.offset_left = -SalvageMeterScript.W * 0.5
	_salvage.offset_top = -SalvageMeterScript.H * 0.5
	add_child(_salvage)

	# crane and helm controls, front and centre above the prompt
	_crane_panel = _pill()
	_crane_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_crane_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_crane_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_crane_panel.position.y -= 104
	add_child(_crane_panel)
	_crane_label = _rich(CRANE_FONT)
	_crane_panel.add_child(_crane_label)

	# the helm's instruments, bottom left
	_helm = HelmDashScript.new()
	_helm.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_helm.offset_left = 20.0
	_helm.offset_top = -20.0 - HelmDashScript.H
	add_child(_helm)

	# the crane's instruments, bottom right over the bag
	_gauge = CraneGaugeScript.new()
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gauge.offset_right = -20.0
	_gauge.offset_bottom = -74.0
	add_child(_gauge)

	# bag, bottom right
	_bag_panel = _pill()
	_bag_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_bag_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bag_panel.position += Vector2(-20, -20)
	add_child(_bag_panel)
	_bag_label = StatRowScript.new(20.0, 18)
	_bag_panel.add_child(_bag_label)

	# end-of-tide report
	_report = TideReportScript.new()
	_report.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_report.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_report.grow_vertical = Control.GROW_DIRECTION_BOTH
	_report.visible = false
	add_child(_report)

	# big announcements
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.position.y -= 150
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)
	_banner_title = UIKit.title("", 84)
	_banner.add_child(_banner_title)
	_banner_sub = _label(24, UIKit.TEXT)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_sub)


	# shop item card, right of centre, on a sheet of paper
	_tip = PanelContainer.new()
	_tip.add_theme_stylebox_override("panel", glass_style(22.0, 16.0))
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tip.grow_vertical = Control.GROW_DIRECTION_BOTH
	_tip.position.x -= 60
	_tip.custom_minimum_size = Vector2(380, 0)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	add_child(_tip)
	var tip_box := UIKit.vbox(6)
	_tip.add_child(tip_box)
	_tip_title = _label(26, UIKit.TEXT, true)
	_tip_title.add_theme_constant_override("outline_size", 0)
	tip_box.add_child(_tip_title)
	_tip_body = _label(17, Color(0.95, 0.93, 0.88, 0.8))
	_tip_body.add_theme_constant_override("outline_size", 0)
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body.custom_minimum_size = Vector2(340, 0)
	tip_box.add_child(_tip_body)
	_tip_price = _label(24, UIKit.ACCENT, true)
	_tip_price.add_theme_constant_override("outline_size", 0)
	tip_box.add_child(_tip_price)

	# payday coins fly over everything else
	_rush = CoinRushScript.new()
	add_child(_rush)
	_rush.landed.connect(_coin_landed)
	_gain = _label(30, Color(1.0, 0.9, 0.45), true)
	_gain.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.02))
	_gain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gain.visible = false
	add_child(_gain)

	set_crane("", false)
	set_hint("")
	for c in get_children():
		if c is Control:
			(c as Control).theme = UIKit.theme()


func _process(delta: float) -> void:
	_t += delta
	_update_pay(delta)
	# money rolls up like a till as the coins land; pay still in the air
	# doesn't count yet
	var banked := _target_money - _pay_queue - _rush.in_flight()
	if absf(_shown_money - banked) > 0.5:
		var before := int(_shown_money)
		_shown_money = move_toward(_shown_money, banked, maxf(absf(banked - _shown_money) * 9.0, 40.0) * delta)
		_money.text = UIKit.cash(int(_shown_money))
		if int(_shown_money) != before and banked > before and not _rush.busy():
			# rolling up without coins (a trickle of small change)
			_money.pivot_offset = Vector2(0, _money.size.y * 0.5)
			_money.scale = _money.scale.max(Vector2(1.08, 1.08))
			_tick_t -= delta
			if _tick_t <= 0.0:
				_tick_t = 0.06
				Sfx.play("coin", null, -18.0, 0.0, "SFX", 1.6 + randf() * 0.2)
	_money.scale = _money.scale.lerp(Vector2.ONE, 1.0 - exp(-9.0 * delta))
	_left.scale = _left.scale.lerp(Vector2.ONE, 1.0 - exp(-8.0 * delta))
	_left.modulate = _left.modulate.lerp(Color.WHITE, 1.0 - exp(-4.0 * delta))
	_money.modulate = _money.modulate.lerp(Color.WHITE, 1.0 - exp(-4.0 * delta))
	_flash.color.a = move_toward(_flash.color.a, 0.0, delta * 1.2)
	_danger_k = move_toward(_danger_k, _danger_want, delta * (3.0 if _danger_want > _danger_k else 1.5))
	_danger.visible = _danger_k > 0.005
	if _danger.visible:
		var edge := _danger.material as ShaderMaterial
		edge.set_shader_parameter("amount", _danger_k)
		edge.set_shader_parameter("beat", 0.5 + 0.5 * sin(_t * 7.0))
	_update_feed(delta)
	if _tip.visible:
		_place_tip()
	if _full_bar.visible:
		_full_bar.modulate = Color(1, 1, 1).lerp(Color(1.25, 1.1, 1.0), 0.5 + 0.5 * sin(_t * 5.0))
	if _ko.visible:
		_ko_label.rotation = sin(_t * 2.0) * 0.05
		_ko_label.pivot_offset = _ko_label.size * 0.5
	if _signal_t > 0.0:
		_signal_t -= delta
		_signal.visible = _signal_t > 0.0
	if _report_t > 0.0:
		_report_t -= delta
		_report.visible = _report_t > 0.0
		_report.modulate.a = clampf(_report_t, 0.0, 1.0)


## Somewhere in the world the money came from (a sale, the finds crate):
## the next payday's coins burst out of there instead of mid-screen.
func money_from(world_pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(world_pos):
		return
	var rect := get_viewport().get_visible_rect()
	_pay_from = cam.unproject_position(world_pos).clamp(rect.position + Vector2(80, 80), rect.end - Vector2(80, 80))
	_pay_from_age = 0.0


## Pay waits a moment before its coins fly, so the spot it came from (which
## can arrive a touch after the money on a client) gets a chance to turn up,
## and so a few bits of pay arriving together go up as one shower.
func _update_pay(delta: float) -> void:
	_pay_from_age += delta
	_clink_gap = maxf(_clink_gap - delta, 0.0)
	_clink_t += delta
	if _clink_t > 0.6 and not _rush.busy():
		_clinks = 0
	if _gain.visible:
		_gain_t += delta
		_gain.position = _money.global_position + Vector2(_money.size.x + 14.0, _money.size.y * 0.5 - _gain.size.y * 0.5 - minf(_gain_t, 0.3) * 20.0)
		_gain.scale = _gain.scale.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
		_gain.modulate.a = clampf((2.2 - _gain_t) / 0.5, 0.0, 1.0)
		if _gain_t > 2.2:
			_gain.visible = false
			_gain_amount = 0
	if _pay_queue <= 0:
		return
	_pay_wait -= delta
	if _pay_wait > 0.0:
		return
	var rect := get_viewport().get_visible_rect()
	var from: Vector2 = _pay_from if _pay_from_age < 1.2 else rect.size * Vector2(0.5, 0.55)
	_pay_from_age = 99.0
	var to: Vector2 = _money_coin.global_position + _money_coin.size * 0.5
	_rush.launch(_pay_queue, from, to)
	_gain_amount += _pay_queue
	_pay_queue = 0


## One coin has hit the counter: knock the coin, punch the number, clink,
## each clink a little higher than the last.
func _coin_landed(index: int, _count: int, last: bool, amount: int) -> void:
	_clinks += 1
	_clink_t = 0.0
	var big := clampf(log(maxf(amount, 1.0)) / log(10.0) / 4.0, 0.0, 1.0)  # 0 for $1, 1 for $10k+
	_money.pivot_offset = Vector2(0, _money.size.y * 0.5)
	var punch := 1.14 + 0.1 * big + (0.18 + 0.12 * big if last else 0.0)
	_money.scale = Vector2(maxf(_money.scale.x, punch), maxf(_money.scale.y, punch))
	_money.modulate = Color(1.7, 1.45, 0.75)
	_money_coin.hit(0.6 if not last else 1.6)
	_money_coin.scale = Vector2(1.35, 1.35) if not last else Vector2(1.7, 1.7)
	var tw := _money_coin.create_tween()
	tw.tween_property(_money_coin, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if index == 0:
		_gain.visible = true
		_gain_t = 0.0
		_gain.scale = Vector2(1.6, 1.6)
	_gain.text = "+%s" % UIKit.cash(_gain_amount)
	_gain.pivot_offset = Vector2(0, _gain.size.y * 0.5)
	if last:
		_gain.scale = Vector2(1.35, 1.35)
		_gain_t = minf(_gain_t, 0.3)
		if amount >= 100:
			Sfx.play("cash", null, -10.0 + 4.0 * big, 0.03)
	if _clink_gap <= 0.0 or last:
		_clink_gap = 0.035
		var pitch := 0.95 + minf(_clinks, 26) * 0.035
		Sfx.play("coin", null, -11.0 if not last else -6.0, 0.02, "SFX", pitch)


func _label(size: int, color: Color, heading: bool = false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6 if size < 30 else 9)
	if heading:
		l.add_theme_font_override("font", UIKit.heading_font())
	return l


func _pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glass_style())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## The look of every readout: dark smoked glass with soft corners and a
## faint rim, so the world shows through.
static func glass_style(margin_x: float = 16.0, margin_y: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.09, 0.6)
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.1)
	sb.content_margin_left = margin_x
	sb.content_margin_right = margin_x
	sb.content_margin_top = margin_y
	sb.content_margin_bottom = margin_y
	return sb


## Big title that slams in mid-screen: "LOW TIDE!"
func banner(title: String, subtitle: String) -> void:
	_banner_title.text = title
	_banner_sub.text = subtitle
	_banner.visible = true
	_banner.modulate.a = 1.0
	_place_banner()
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(2.2, 2.2)
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void: _banner.visible = false)
	_card_steps_aside()


## The banner's usual spot, or up over the end-of-tide card if that's showing.
func _place_banner() -> void:
	var h := _banner.get_combined_minimum_size().y
	var home := get_viewport().get_visible_rect().size.y * 0.5 - h * 0.5 - 150.0
	if _report.visible:
		var top := get_viewport().get_visible_rect().size.y * 0.5 - maxf(_report.size.y, _report.get_combined_minimum_size().y) * 0.5
		home = maxf(minf(home, top - h - 28.0), 8.0)
	_banner.position.y = home


## A find card already on screen when a banner lands would sit right over
## the banner's words: it steps aside while the banner shows, then comes back.
func _card_steps_aside() -> void:
	if _card == null or not is_instance_valid(_card) or _card.is_queued_for_deletion():
		return
	var card := _card
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	var tw := card.create_tween()
	_card_tween = tw
	tw.tween_property(card, "modulate:a", 0.0, 0.15)
	tw.tween_interval(2.6)
	tw.tween_property(card, "position:y", 132.0, 0.0)
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.0)
	tw.tween_property(card, "position:y", -card.size.y - 10, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(card.queue_free)
	tw.tween_callback(_next_card)


# --- Updates from the world -----------------------------------------------------------

func set_info(money: int, hauls: int, tide_number: int, crew: PackedStringArray) -> void:
	if not _money_known:
		# a joiner sees $0 until the host's first update lands, so give it a
		# moment before trusting a zero
		_money_known = money > 0 or _t > 3.0
		_target_money = money
		_shown_money = money  # don't roll up from zero when loading a save
		_money.text = UIKit.cash(money)
	if money > _target_money:
		if _pay_queue == 0:
			_pay_wait = 0.12
		_pay_queue += money - _target_money
	elif money < _target_money:
		# spent: whatever's still flying is already counted
		_pay_queue = 0
		_rush.settle()
	_target_money = money
	if money < _shown_money:
		_shown_money = money  # spending is instant
		_money.text = UIKit.cash(money)
	_hauls.set_items([
		{"icon": "crate", "text": str(hauls), "color": Color(0.9, 0.7, 0.45)},
		{"icon": "wave", "text": "Tide %d" % tide_number, "color": Color(0.55, 0.8, 1.0)},
	])
	_crew.set_items([{"icon": "people", "text": ", ".join(crew), "color": UIKit.MUTED, "text_color": UIKit.MUTED}])


## What's still out on the flats here, counting down as the crew clears it.
func set_left(finds_left: int, big_left: int, low_tide: bool) -> void:
	_left.visible = low_tide
	var now := Vector2i(finds_left, big_left)
	if now == _left_was:
		return
	if _left_was.x >= 0 and (now.x < _left_was.x or now.y < _left_was.y):
		_left.pivot_offset = Vector2(0, _left.size.y * 0.5)
		_left.scale = Vector2(1.15, 1.15)
		_left.modulate = Color(1.5, 1.5, 1.5)
	_left_was = now
	# what's left out here: small finds, and big lifts for the crane
	_left.set_items([
		{"icon": "shell", "text": str(finds_left), "color": Color(0.75, 0.9, 1.0), "text_color": Color(0.75, 0.9, 1.0)},
		{"icon": "hook", "text": str(big_left), "color": Color(0.75, 0.9, 1.0), "text_color": Color(0.75, 0.9, 1.0)},
	])


## Out at an island or a dive spot there's no tide to work: the banner names
## the place instead.
func set_place(place: String, island: bool) -> void:
	_tide_title.text = place.to_upper()
	_tide_time.text = "Go ashore and explore" if island else "Over the side and dive"
	_tide_time.add_theme_font_size_override("font_size", 20)
	_tide_bar.value = 100
	_tide_time.modulate = Color.WHITE


func set_tide(state: String, time_left: float, total: float) -> void:
	match state:
		"high":
			_tide_title.text = "HIGH TIDE"
			_tide_time.text = "Ring the bell"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100
			_tide_time.modulate = Color.WHITE
		"draining":
			_tide_title.text = "EBBING"
			_tide_time.text = "Sea's going out"
			_tide_time.add_theme_font_size_override("font_size", 20)
			_tide_bar.value = 100.0 * clampf(time_left / maxf(total, 0.01), 0.0, 1.0)
			_tide_time.modulate = Color.WHITE
		"low":
			_tide_title.text = "LOW TIDE"
			var secs := int(ceilf(time_left))
			_tide_time.text = "%d:%02d" % [secs / 60, secs % 60]
			_tide_time.add_theme_font_size_override("font_size", 30)
			_tide_bar.value = 100.0 * clampf(time_left / maxf(total, 0.01), 0.0, 1.0)
			if time_left < 60.0:
				var pulse := 0.5 + 0.5 * sin(_t * 8.0)
				_tide_time.modulate = Color(1, 0.4 + pulse * 0.6, 0.35 + pulse * 0.6)
			else:
				_tide_time.modulate = Color.WHITE
		"flooding":
			_tide_title.text = "FLOODING"
			_tide_time.text = "Get aboard!"
			_tide_time.add_theme_font_size_override("font_size", 22)
			_tide_bar.value = 0
			_tide_time.modulate = Color(1, 0.6, 0.5)


func set_bag(count: int, capacity: int, worth: int) -> void:
	var bad := count >= capacity
	_bag_label.set_items([
		{"icon": "bag", "text": "%d/%d" % [count, capacity], "color": Color(1, 0.45, 0.35) if bad else Color(0.85, 0.75, 0.6),
			"text_color": Color(1, 0.55, 0.45) if bad else UIKit.TEXT},
		{"icon": "coin", "text": UIKit.cash(worth), "color": UIKit.ACCENT},
	])
	var full := count >= capacity and capacity > 0
	_full_bar.visible = full
	if full and not _full_was:
		_full_bar.pivot_offset = _full_bar.size * 0.5
		_full_bar.scale = Vector2(1.25, 1.25)
		_full_bar.create_tween().tween_property(_full_bar, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("clunk", null, -8.0)
	_full_was = full


## "+1 Rusty bolt  $1" beside the crosshair; the same thing again just
## bumps the count.
func picked_up(item: String, value: int, color: Color = Color(1, 0.95, 0.85)) -> void:
	var nice := _nice_name(item)
	if _feed_rows.has(nice):
		var e: Array = _feed_rows[nice]
		var row: Label = e[0]
		e[1] = int(e[1]) + 1
		e[2] = 2.2
		e[3] = int(e[3]) + value
		row.text = "+%d %s   %s" % [e[1], nice, UIKit.cash(e[3])]
		row.modulate.a = 1.0
		row.pivot_offset = Vector2(0, row.size.y * 0.5)
		row.scale = Vector2(1.2, 1.2)
		return
	var l := _label(22, color, true)
	l.text = "+1 %s   %s" % [nice, UIKit.cash(value)]
	l.add_theme_constant_override("outline_size", 8)
	_feed.add_child(l)
	_feed.move_child(l, 0)
	l.pivot_offset = Vector2(0, 14)
	l.scale = Vector2(1.3, 1.3)
	_feed_rows[nice] = [l, 1, 2.2, value]
	while _feed.get_child_count() > 5:
		var old := _feed.get_child(_feed.get_child_count() - 1)
		for k in _feed_rows.keys():
			if _feed_rows[k][0] == old:
				_feed_rows.erase(k)
		_feed.remove_child(old)
		old.queue_free()


## "a rusty bolt" -> "Rusty bolt"
static func _nice_name(item: String) -> String:
	var t := item
	for art in ["a ", "an ", "some ", "the "]:
		if t.begins_with(art):
			t = t.substr(art.length())
			break
	return t.substr(0, 1).to_upper() + t.substr(1)


func _update_feed(delta: float) -> void:
	for k in _feed_rows.keys():
		var e: Array = _feed_rows[k]
		var row: Label = e[0]
		e[2] = float(e[2]) - delta
		row.scale = row.scale.lerp(Vector2.ONE, 1.0 - exp(-12.0 * delta))
		row.modulate.a = clampf(float(e[2]) / 0.5, 0.0, 1.0)
		if float(e[2]) <= 0.0:
			row.queue_free()
			_feed_rows.erase(k)


## A card that drops in from the top the first time the crew turns up a new
## kind of curio: the thing itself spinning, its name, and how many to go.
func discovery(kind: String, item: String, have: int, total: int, bonus: int) -> void:
	_cards.append([kind, item, have, total, bonus])
	if not _card_busy:
		_next_card()


## Same drop-in card for a page of the Saltmere Ledger.
func ledger_card(n: int, have: int, total: int) -> void:
	_cards.append(["", Story.title(n), have, total, -1])
	if not _card_busy:
		_next_card()


func _next_card() -> void:
	if _cards.is_empty():
		_card_busy = false
		return
	_card_busy = true
	# a big find's banner has the middle of the screen: wait for it to clear
	while _banner.visible:
		await get_tree().create_timer(0.2).timeout
	var c: Array = _cards.pop_front()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIArt.box_from(UIArt.parchment(420, 160, 7), 14, Vector4(18, 12, 22, 12)))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var view := SubViewportContainer.new()
	view.stretch = true
	view.custom_minimum_size = Vector2(120, 120)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(view)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	view.add_child(sv)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.05, 0.5)
	cam.fov = 30.0
	sv.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.light_energy = 1.4
	sv.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.8, 0.72)
	env.environment.ambient_light_energy = 0.8
	sv.add_child(env)
	var spin := Node3D.new()
	sv.add_child(spin)
	var is_page := str(c[0]).is_empty()
	var m: Node3D = _page_model() if is_page else FindsScript.model(str(c[0]))
	spin.add_child(m)
	# fit whatever it is into the little window
	var box := AABB()
	var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var gi := mi as MeshInstance3D
		var b := gi.get_aabb()
		b = _xf_to(gi, m) * b
		box = b if first else box.merge(b)
		first = false
	var ext := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if ext > 0.0001:
		m.scale = Vector3.ONE * (0.2 / ext)
		m.position = -box.get_center() * m.scale.x
	var col := UIKit.vbox(2)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(col)
	var head := _label(18, Color(0.55, 0.25, 0.7), true)
	head.add_theme_constant_override("outline_size", 0)
	head.text = "LEDGER PAGE" if is_page else "NEW CURIO!"
	col.add_child(head)
	var name_l := _label(30, Color(0.22, 0.14, 0.08), true)
	name_l.add_theme_constant_override("outline_size", 0)
	name_l.text = str(c[1]) if is_page else _nice_name(str(c[1]))
	col.add_child(name_l)
	var sub := _label(17, Color(0.32, 0.24, 0.16))
	sub.add_theme_constant_override("outline_size", 0)
	sub.text = ("%d of %d pages   ·   read it with [L]" % [c[2], c[3]]) if is_page else ("Shelf %d of %d   ·   +%s" % [c[2], c[3], UIKit.cash(c[4])])
	col.add_child(sub)
	await get_tree().process_frame
	var vis := get_viewport().get_visible_rect().size
	var x := (vis.x - card.size.x) * 0.5
	card.position = Vector2(x, -card.size.y - 10)
	_card = card
	var tw := card.create_tween()
	_card_tween = tw
	tw.tween_property(card, "position:y", 132.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(t: float) -> void: spin.rotation.y = t * TAU * 1.5, 0.0, 1.0, 3.4)
	tw.tween_interval(2.6)
	tw.tween_property(card, "position:y", -card.size.y - 10, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(card.queue_free)
	tw.tween_callback(_next_card)
	Sfx.play("coin", null, -6.0, 0.0, "SFX", 0.8)


## A soggy folded page for the card window.
static func _page_model() -> Node3D:
	var n := Node3D.new()
	var sheet := Build.box_mesh(Vector3(0.16, 0.004, 0.21), Color(0.86, 0.8, 0.62))
	sheet.rotation = Vector3(0.9, 0.3, 0.15)
	n.add_child(sheet)
	for k in 5:
		var line := Build.box_mesh(Vector3(0.11, 0.0045, 0.006), Color(0.3, 0.22, 0.15))
		line.position = Vector3(0, 0.002, -0.07 + k * 0.03)
		sheet.add_child(line)
	return n


static func _xf_to(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## The card for whatever shop item you're looking at. Empty title hides it.
func set_tooltip(title: String, body: String = "", price: String = "") -> void:
	_tip.visible = not title.is_empty()
	if not _tip.visible:
		return
	_tip_title.text = title
	_tip_body.text = body
	_tip_price.text = price


## The shop card sits right of centre, clear of the prompt by the crosshair:
## on a narrow screen the two ran into each other, so then it moves up above it.
func _place_tip() -> void:
	var vp := get_viewport().get_visible_rect().size
	var sz := _tip.size
	var at := Vector2(vp.x - 60.0 - sz.x, (vp.y - sz.y) * 0.5)
	if _hint_panel.visible:
		var hint := _hint_panel.get_global_rect().grow(12.0)
		if hint.intersects(Rect2(at, sz)):
			if hint.end.x + sz.x <= vp.x - 16.0:
				at.x = hint.end.x
			else:
				at.y = maxf(hint.position.y - sz.y, 140.0)
	_tip.position = at


## The prompt by the crosshair. Each [KEY] (or run of keys, "[W] or [E]")
## and the words after it make one row: keycap, then the verb. Anything before
## the first key, or a line with no keys at all, is a small note on top.
func set_hint(text: String) -> void:
	if text == _last_hint:
		return
	var was_empty := _last_hint.is_empty()
	_last_hint = text
	_hint_panel.visible = not text.is_empty()
	for c in _hint_rows.get_children():
		_hint_rows.remove_child(c)
		c.queue_free()
	if text.is_empty():
		return
	# {icon|value} marks become little drawn readouts on a row of their own
	var chips: Array = []
	for m in _chip_re.search_all(text):
		chips.append(_chip(m.get_string(1), m.get_string(2)))
	text = _chip_re.sub(text, "", true)
	var first_key := ""
	var notes: PackedStringArray = []
	for line in text.split("\n"):
		var ms := _key_re.search_all(line)
		if ms.is_empty():
			var plain := line.strip_edges().trim_prefix("·").trim_suffix("·").strip_edges()
			if not plain.is_empty():
				notes.append(plain)
			continue
		var head := line.substr(0, ms[0].get_start()).strip_edges().trim_suffix("·").strip_edges()
		if not head.is_empty():
			notes.append(head)
		var keys: PackedStringArray = []
		for i in ms.size():
			keys.append(ms[i].get_string(1))
			var tail_end := ms[i + 1].get_start() if i + 1 < ms.size() else line.length()
			var tail := line.substr(ms[i].get_end(), tail_end - ms[i].get_end()).strip_edges()
			tail = tail.trim_suffix("·").strip_edges().trim_prefix("·").strip_edges()
			# "Take the wheel  ·  moored at Bonehulk Shoal": the verb, then a note
			var dot := tail.find("·")
			if dot > 0:
				var after := tail.substr(dot + 1).strip_edges().trim_suffix("·").strip_edges()
				if not after.is_empty():
					notes.append(after)
				tail = tail.substr(0, dot).strip_edges()
			if tail.is_empty() or tail in ["or", "/", ",", "+", "&"]:
				continue  # more keys for the same action
			_hint_rows.add_child(_action_row(keys, tail, first_key.is_empty()))
			if first_key.is_empty():
				first_key = keys[0]
			keys = []
		if not keys.is_empty():
			_hint_rows.add_child(_action_row(keys, ""))
	if not chips.is_empty():
		var row := StatRowScript.new(24.0, 19)
		row.set_items(chips)
		_hint_rows.add_child(row)
	for n in notes:
		_hint_rows.add_child(_note(n))
	# pop in whenever the prompt changes, a touch more if it just appeared
	_hint_panel.pivot_offset = Vector2.ZERO
	_hint_panel.scale = Vector2.ONE * (0.85 if was_empty else 0.95)
	_hint_panel.modulate.a = 0.0 if was_empty else 1.0
	var tw := _hint_panel.create_tween().set_parallel(true)
	tw.tween_property(_hint_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hint_panel, "modulate:a", 1.0, 0.12)
	# shrink back to fit the new rows
	_hint_rows.reset_size()
	_hint_panel.reset_size()
	if not first_key.is_empty():
		Sfx.play_ui("hover", -14.0)


## A readout for a {icon|value} mark in a prompt, coloured by what it is.
func _chip(icon: String, value: String) -> Dictionary:
	var col := UIKit.TEXT
	match icon:
		"coin", "star", "bell":
			col = UIKit.ACCENT
		"lock":
			col = Color(0.8, 0.82, 0.85, 0.8)
		"warn":
			col = Color(1.0, 0.45, 0.35)
		"wave", "swell", "whale":
			col = Color(0.55, 0.8, 1.0)
		"heart", "medkit":
			col = Color(1.0, 0.42, 0.38)
		"crate", "bag":
			col = Color(0.9, 0.7, 0.45)
		"check":
			col = Color(0.48, 0.92, 0.45)
	var full := value.begins_with("!")  # "!" marks it as a warning
	if full:
		value = value.substr(1)
		col = Color(1.0, 0.45, 0.35)
	return {"icon": icon, "text": value, "color": col,
		"text_color": col if icon in ["coin", "lock"] or full else UIKit.TEXT}


func _note(text: String) -> Label:
	var l := _label(17, Color(0.95, 0.93, 0.88, 0.85))
	l.text = text
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 5)
	if l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > 380.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 380.0
	return l


## One action: its key (the main one's golden and bigger), then the verb in
## shadowed type.
func _action_row(keys: PackedStringArray, verb: String, primary := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in keys:
		row.add_child(KeycapScript.new(k, primary, 56.0 if primary else 44.0))
	if not verb.is_empty():
		var l := _label(28 if primary else 23, Color(0.97, 0.95, 0.9), true)
		l.text = "  " + verb[0].to_upper() + verb.substr(1)
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 5)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x > 420.0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 420.0
		row.add_child(l)
	return row


## A keycap: a light key with a darker lip, the key's name on it. Mouse
## buttons and "Hold click" read as words on a wider cap.
func _make_keycap(font_size: int, key := "") -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.92, 0.88)
	sb.border_color = Color(0.55, 0.53, 0.5)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	cap.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.add_theme_font_override("font", UIKit.heading_font())
	l.add_theme_font_size_override("font_size", font_size if key.length() <= 3 else font_size - 3)
	l.add_theme_color_override("font_color", Color(0.12, 0.11, 0.1))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = font_size * 0.9
	l.text = key.to_upper()
	cap.add_child(l)
	return cap


## The keys of whatever you're driving (see ControlsCard.set_layout).
func set_controls(layout: Dictionary) -> void:
	_controls.set_layout(layout)


## The buried piece by the crosshair (see SalvageMeter.set_state); {} hides it.
func set_salvage(state: Dictionary) -> void:
	_salvage.set_state(state)
	# the prompt steps out to the right of the ring while it's up
	var x := 74.0 if not state.is_empty() else 30.0
	_hint_panel.offset_left = x
	_hint_panel.offset_right = x


func _rich(font_size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", font_size)
	r.add_theme_font_size_override("bold_font_size", font_size)
	r.add_theme_font_override("bold_font", UIKit.heading_font())
	r.add_theme_color_override("default_color", UIKit.TEXT)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	r.add_theme_constant_override("outline_size", 6)
	return r


## Fills a rich label, turning [KEY] into inline keycaps, and sizes it to fit
## (RichTextLabel won't grow sideways on its own).
func _set_rich(r: RichTextLabel, text: String, font_size: int) -> void:
	var styled := _key_re.sub(text, "[outline_size=0][bgcolor=#ebe7de][color=#1c1a17][b] $1 [/b][/color][/bgcolor][/outline_size]", true)
	r.text = styled
	var font := r.get_theme_font("normal_font")
	var widest := 0.0
	for line in _key_re.sub(text, " $1 ", true).split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	# long ones wrap rather than run off the screen or under the bag counter
	var cap := get_viewport().get_visible_rect().size.x * 0.52
	if widest * 1.12 + 16.0 > cap:
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		r.custom_minimum_size.x = cap
	else:
		r.autowrap_mode = TextServer.AUTOWRAP_OFF
		r.custom_minimum_size.x = widest * 1.12 + 16.0


## Controls for whoever's at the wheel or in the crane. In the crane they sit
## on the left, clear of the dash and its load screen.
func set_crane(text: String, stalled: bool, on_left := false) -> void:
	_crane_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if on_left else Control.PRESET_CENTER_BOTTOM)
	_crane_panel.grow_horizontal = Control.GROW_DIRECTION_END if on_left else Control.GROW_DIRECTION_BOTH
	# no size of its own, so it always shrinks back to fit the text
	_crane_panel.offset_left = 20.0 if on_left else 0.0
	_crane_panel.offset_right = _crane_panel.offset_left
	_crane_panel.offset_top = -20.0 if on_left else -104.0
	_crane_panel.offset_bottom = _crane_panel.offset_top
	_set_rich(_crane_label, text, CRANE_FONT)
	_crane_panel.visible = not text.is_empty()
	_crane_label.add_theme_color_override("default_color", Color(1, 0.55, 0.45) if stalled else UIKit.TEXT)


## The helm's instruments (see World.helm_state and HelmDash); {} hides them.
func set_helm(state: Dictionary) -> void:
	_helm.set_state(state)


## [KEY] marks as small inline keycaps.
func _keycaps(text: String) -> String:
	return _key_re.sub(text, "[outline_size=0][bgcolor=#ebe7de][color=#1c1a17][b] $1 [/b][/color][/bgcolor][/outline_size]", true)


## The crane's instrument cluster (see CraneGauge.set_state). pocket: the
## small one, for hands near the lift who aren't at the sticks.
func set_crane_gauge(state: Dictionary, pocket := false) -> void:
	_gauge.set_state(state, pocket)


## 0..1: how hard the edge of the screen glows red.
func set_danger(k: float) -> void:
	_danger_want = clampf(k, 0.0, 1.0)


func show_signal(who: String, text: String) -> void:
	_signal.text = "%s: %s" % [who, text]
	_signal.visible = true
	_signal_t = 2.5


## The end-of-tide card (see TideReport.show_report).
func show_report(r: Dictionary) -> void:
	_report.show_report(r)
	_report.visible = true
	_report.modulate.a = 1.0
	_report_t = 9.0
	if _banner.visible:
		_place_banner()


func toast(text: String) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := glass_style(14.0, 8.0)
	sb.border_width_left = 3
	sb.border_color = Color(UIKit.ACCENT, 0.85)
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	var label := _label(16, UIKit.TEXT)
	label.add_theme_constant_override("outline_size", 0)
	label.text = Settings.filter_salty(text)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(340, 0)
	p.add_child(label)
	_toasts.add_child(p)
	p.modulate.a = 0.0
	var tween := p.create_tween()
	tween.tween_property(p, "modulate:a", 1.0, 0.15)
	tween.tween_interval(4.0)
	tween.tween_property(p, "modulate:a", 0.0, 0.8)
	tween.tween_callback(p.queue_free)
	while _toasts.get_child_count() > 4:
		_toasts.get_child(0).free()


func set_health(hp: int, max_hp: int) -> void:
	_health_bar.max_value = max_hp
	_health_bar.value = hp
	var k := float(hp) / maxf(max_hp, 1)
	_health_fill.bg_color = Color(0.85, 0.22, 0.18).lerp(Color(0.95, 0.75, 0.2), 0.0 if k > 0.35 else 0.5 + sin(_t * 8.0) * 0.5)


## A quick red flash over the screen.
func hurt() -> void:
	_flash.color.a = 0.35


## Bird mess on the camera. Wipes itself off over a few seconds.
func splat() -> void:
	_splats.add()


func knocked(on: bool) -> void:
	_ko.visible = on
	if on:
		_flash.color.a = 0.5


class _Splats extends Control:
	var _blobs: Array = []  # [centre, radius, age, seed]

	func add() -> void:
		var vp := get_viewport_rect().size
		# somewhere off to one side, so you can still just about see
		var side := -1.0 if randf() < 0.5 else 1.0
		var c := Vector2(vp.x * (0.5 + side * randf_range(0.12, 0.34)), vp.y * randf_range(0.18, 0.55))
		_blobs.append([c, randf_range(55.0, 85.0), 0.0, randi()])

	func _process(delta: float) -> void:
		for b in _blobs:
			b[2] += delta
		_blobs = _blobs.filter(func(b: Array) -> bool: return b[2] < 8.0)
		queue_redraw()

	func _draw() -> void:
		for b in _blobs:
			var c: Vector2 = b[0]
			var r: float = b[1]
			var age: float = b[2]
			var a := clampf(1.0 - (age - 5.0) / 3.0, 0.0, 1.0)
			var rng := RandomNumberGenerator.new()
			rng.seed = b[3]
			var white := Color(0.95, 0.95, 0.9, a)
			var grey := Color(0.72, 0.72, 0.66, a)
			# lumpy outline: a few bumps of different sizes round the edge
			var lumps := []
			for k in 7:
				lumps.append([rng.randf() * TAU, rng.randf_range(0.15, 0.45), rng.randf_range(2.0, 5.0)])
			var outline := PackedVector2Array()
			var steps := 48
			for i in steps:
				var ang := TAU * i / steps
				var rr := r
				for l in lumps:
					rr += r * float(l[1]) * pow(maxf(0.0, cos(ang - float(l[0]))), float(l[2]) * 4.0)
				outline.append(c + Vector2(cos(ang), sin(ang) * 0.85) * rr)
			# drips sliding down, drawn first so the blob sits over their tops
			for k in 4:
				var x := c.x + rng.randf_range(-0.65, 0.65) * r
				var length := minf(age * rng.randf_range(20.0, 45.0), r * 2.6)
				var w := rng.randf_range(9.0, 15.0)
				var top := c.y + r * 0.3
				draw_rect(Rect2(x - w * 0.5, top, w, length), white)
				draw_circle(Vector2(x, top + length), w * 0.62, white)
			draw_colored_polygon(outline, white)
			draw_polyline(outline + PackedVector2Array([outline[0]]), grey, 3.0, true)
			# the grey-green middle bit, and a glossy highlight
			var inner := PackedVector2Array()
			var ic := c + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.15, 0.1)) * r
			for i in 20:
				var ang := TAU * i / 20.0
				inner.append(ic + Vector2(cos(ang), sin(ang) * 0.7) * r * (0.32 + sin(ang * 3.0 + rng.randf()) * 0.06))
			draw_colored_polygon(inner, Color(0.5, 0.5, 0.36, a))
			draw_circle(c + Vector2(-0.35, -0.38) * r, r * 0.13, Color(1, 1, 1, a))
			draw_circle(c + Vector2(-0.18, -0.48) * r, r * 0.06, Color(1, 1, 1, a))
