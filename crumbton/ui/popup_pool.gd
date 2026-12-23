class_name PopupPool
extends Control
## Floating "+$12" labels, reused rather than created each time.

const LIFETIME := 0.9
const POOL_SIZE := 24

var to_screen: Callable

var _labels: Array[Label] = []
var _ages: PackedFloat32Array = []
var _spots: PackedVector2Array = []
var _next := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in POOL_SIZE:
		var l := Style.label("", 22, Color.WHITE)
		l.add_theme_color_override(&"font_outline_color", Style.INK)
		l.add_theme_constant_override(&"outline_size", 7)
		l.visible = false
		add_child(l)
		_labels.append(l)
		_ages.append(LIFETIME)
		_spots.append(Vector2.ZERO)
	Game.popup.connect(show_popup)


func show_popup(text: String, at: Vector2, color: Color) -> void:
	_labels[_next].text = text
	_labels[_next].add_theme_color_override(&"font_color", color.lightened(0.25))
	_labels[_next].reset_size()
	_ages[_next] = 0.0
	_spots[_next] = at
	_next = (_next + 1) % POOL_SIZE


func _process(delta: float) -> void:
	for i in POOL_SIZE:
		if _ages[i] >= LIFETIME:
			_labels[i].visible = false
			continue
		_ages[i] += delta
		var t := _ages[i] / LIFETIME
		var rise := 34.0 * (1.0 - pow(1.0 - t, 3.0))
		_labels[i].visible = true
		_labels[i].position = to_screen.call(_spots[i]) - Vector2(_labels[i].size.x / 2.0, rise + 14.0)
		_labels[i].modulate.a = 1.0 - smoothstep(0.6, 1.0, t)
