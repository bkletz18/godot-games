class_name FarmPlot
extends Sprite2D
## Draws one plot of the field. The growing itself happens in Economy.

static var _textures: Dictionary = {}

var index := 0
var _shown := -1


func _init(i: int, at: Vector2) -> void:
	index = i
	position = at
	centered = false
	if _textures.is_empty():
		for good in Economy.CROPS:
			_textures[good] = []
			for stage in 4:
				_textures[good].append([Art.crop(good, stage, 0), Art.crop(good, stage, 1)])


func _process(_delta: float) -> void:
	var owned := index in Game.eco.my_plots()
	visible = owned
	if not owned:
		return
	position = Game.eco.plot_position(index)
	var grown: float = Game.eco.plots[index]
	var stage := -1 if grown < 0.0 else (3 if grown >= 1.0 else int(grown * 3.0))
	var sway := int(sin(Time.get_ticks_msec() / 600.0 + position.x * 0.03) > 0.2)
	var good: String = Game.eco.plot_crop[index]
	var key := (Economy.CROPS.find(good) * 10 + stage) * 2 + sway
	if key != _shown:
		_shown = key
		texture = null if stage < 0 else _textures[good][stage][sway]
		if texture:
			offset = Vector2(-texture.get_width() / 2 + (sway if stage > 1 else 0), -texture.get_height())
