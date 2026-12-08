extends Control

## EXECUTABLES 行左侧的三角 + 下拉菜单。
## 下拉沿用旧 STATUS 的排版：左边一列绿色标签，右边是按钮；只是按钮换成
## SYNC WITH SCANNER（原来的 STABLE / ANOMALOUS / CRITICAL 和 EXIT 已移除）。
## `set_sync_rows()` 可以放任意多行；Observation Room 就是 PART A / PART B 两行。

signal sync_requested(exe_name: String, target: String)

const BorderedHoverButton := preload("res://script/bordered_hover_button.gd")
const BACKGROUND := Color(0.0275, 0.0627, 0.0353, 1.0)
const TEXT_COLOR := Color(0.514, 0.851, 0.584, 1.0)
const WHITE := Color(0.92, 0.95, 0.94, 1.0)

const TRIANGLE_RECT := Rect2(0.0, 11.0, 22.0, 22.0)
const DROPDOWN_Y := 58.0
const BUTTON_HEIGHT := 36.0
const ROW_PITCH := 46.0
## 标签列宽度（按钮从 BUTTON_X 开始，和旧 STATUS 排版一致）
const BUTTON_X := 342.0
const EDGE_INSET := 10.0

var exe_name: String = ""

var _expanded: bool = false
var _triangle_color: Color = TEXT_COLOR
var _dropdown: Control
var _sync_buttons: Array[Button] = []
## 每行：{ "label": 左侧绿色标签（可空）, "text": 按钮文字 }
var _rows: Array = [{"label": "", "text": "SYNC WITH SCANNER"}]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh()


func configure(name: String) -> void:
	exe_name = name


## 设置下拉里的行（每行左边绿色标签 + 右边 SYNC 按钮）
func set_sync_rows(rows: Array) -> void:
	if rows.is_empty():
		return
	_rows = rows
	if _dropdown != null:
		_rebuild()


## 下拉展开时占用的高度，FacilityUI 用它给下面的行让位
func dropdown_height() -> float:
	return maxf(float(_rows.size()) * ROW_PITCH - 4.0, 0.0)


func set_expanded(expanded: bool) -> void:
	_expanded = expanded
	_refresh()


func is_expanded() -> bool:
	return _expanded


func set_triangle_color(color: Color) -> void:
	_triangle_color = color
	queue_redraw()


func handle_click(pos: Vector2) -> bool:
	if not visible:
		return false
	var triangle := Rect2(global_position + TRIANGLE_RECT.position, TRIANGLE_RECT.size)
	if triangle.has_point(pos):
		_expanded = not _expanded
		_refresh()
		return true
	if not _expanded:
		return false
	for i in range(_sync_buttons.size()):
		if _sync_buttons[i].get_global_rect().has_point(pos):
			var target := str(_rows[i].get("label", ""))
			if target == "":
				target = str(_rows[i].get("text", ""))
			sync_requested.emit(exe_name, target)
			return true
	return false


func _build() -> void:
	_dropdown = Control.new()
	_dropdown.name = "Dropdown"
	_dropdown.position = Vector2(0.0, DROPDOWN_Y)
	_dropdown.size = Vector2(size.x, dropdown_height())
	_dropdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dropdown)
	_rebuild()
	_dropdown.visible = false


func _rebuild() -> void:
	if _dropdown == null:
		return
	for child in _dropdown.get_children():
		child.queue_free()
	_sync_buttons.clear()

	for i in range(_rows.size()):
		var y := float(i) * ROW_PITCH
		var label_text := str(_rows[i].get("label", ""))
		if label_text != "":
			var label := Label.new()
			label.text = label_text
			label.position = Vector2(EDGE_INSET, y)
			label.size = Vector2(BUTTON_X - EDGE_INSET * 2.0, BUTTON_HEIGHT)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 28)
			label.add_theme_color_override("font_color", TEXT_COLOR)
			_dropdown.add_child(label)

		var left := BUTTON_X if label_text != "" else EDGE_INSET
		var button: Button = BorderedHoverButton.new()
		button.text = str(_rows[i].get("text", "SYNC WITH SCANNER"))
		button.position = Vector2(left, y)
		button.size = Vector2(maxf(size.x - left - EDGE_INSET, 200.0), BUTTON_HEIGHT)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_font_size_override("font_size", 26)
		# 平时黑底白字，悬停时反色成白底黑字
		button.call("configure", BACKGROUND, WHITE, 2)
		_dropdown.add_child(button)
		_sync_buttons.append(button)

	_dropdown.size = Vector2(size.x, dropdown_height())


func _refresh() -> void:
	if _dropdown == null:
		return
	_dropdown.visible = _expanded
	queue_redraw()


func _draw() -> void:
	var center := TRIANGLE_RECT.get_center()
	var points: PackedVector2Array
	if _expanded:
		points = PackedVector2Array([
			center + Vector2(-8.0, -5.0),
			center + Vector2(8.0, -5.0),
			center + Vector2(0.0, 7.0),
		])
	else:
		points = PackedVector2Array([
			center + Vector2(-5.0, -8.0),
			center + Vector2(-5.0, 8.0),
			center + Vector2(7.0, 0.0),
		])
	draw_colored_polygon(points, _triangle_color)
