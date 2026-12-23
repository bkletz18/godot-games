class_name ViewFps
extends CanvasLayer
## The small counter in the corner: pictures a second, the usual time of one and the slowest of the last half second.

var _label := Label.new()
var _worst := 0.0
var _sum := 0.0
var _n := 0


func _ready() -> void:
	layer = 90
	_label.add_theme_font_size_override(&"font_size", 13)
	_label.add_theme_color_override(&"font_color", Color(0.75, 0.95, 0.9))
	_label.add_theme_color_override(&"font_outline_color", Color(0.01, 0.01, 0.03, 0.9))
	_label.add_theme_constant_override(&"outline_size", 5)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = 54.0
	add_child(_label)


func _process(delta: float) -> void:
	visible = Settings.v("show_fps")
	if not visible:
		return
	_worst = maxf(_worst, delta)
	_sum += delta
	_n += 1
	if _sum >= 0.5:
		_label.text = "%d fps   %.1f ms   slowest %.1f ms" % [roundi(_n / _sum), _sum / _n * 1000.0, _worst * 1000.0]
		_sum = 0.0
		_n = 0
		_worst = 0.0
