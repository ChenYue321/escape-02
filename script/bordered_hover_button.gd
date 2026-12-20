extends Button

## 带圆角边框的按钮：normal 时是「背景色填充 + ink 色边框/文字」，
## hovered 时把 fill 和 ink 反过来；active 时保持反色（悬浮不抵消）。
## FacilityUI 会自动找到这个组里的按钮并更新 hover，新按钮只要用这个脚本即可。

const HOVER_GROUP := "bordered_hover_buttons"

var fill_color := Color(0.0275, 0.0627, 0.0353, 1.0)
var ink_color := Color(0.514, 0.851, 0.584, 1.0)
var border_width: int = 1

var _active: bool = false
var _hovered: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_to_group(HOVER_GROUP)
	_apply()


func configure(fill: Color, ink: Color, width: int = 1) -> void:
	fill_color = fill
	ink_color = ink
	border_width = width
	_apply()


func set_active(active: bool) -> void:
	if _active == active:
		return
	_active = active
	_apply()


func is_active() -> bool:
	return _active


func set_hovered(hovered: bool) -> void:
	if _hovered == hovered:
		return
	_hovered = hovered
	_apply()


func is_hover_inverted() -> bool:
	return _hovered


func _apply() -> void:
	# hover 是临时反色；active 是保留反色，悬浮时也保持反色。
	var inverted: bool = _active or _hovered
	var fill: Color = ink_color if inverted else fill_color
	var ink: Color = fill_color if inverted else ink_color

	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = ink
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(6)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0

	add_theme_stylebox_override("normal", style)
	add_theme_stylebox_override("hover", style)
	add_theme_stylebox_override("pressed", style)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	add_theme_color_override("font_color", ink)
	add_theme_color_override("font_hover_color", ink)
	add_theme_color_override("font_pressed_color", ink)
	add_theme_color_override("font_focus_color", ink)
