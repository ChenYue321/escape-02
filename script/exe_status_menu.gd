extends Control

## EXECUTABLES 行左侧的三角 + STATUS 下拉菜单。
## 这个组件不绑定任何具体 exe：exe_name 由 FacilityUI 传入，
## 状态变化通过信号交回 FacilityUI 处理；新 exe 直接复用同一个场景。

signal status_selected(exe_name: String, status: String)
signal sync_requested(exe_name: String)
signal sync_cancelled(exe_name: String)

const BorderedHoverButton := preload("res://script/bordered_hover_button.gd")
const BACKGROUND := Color(0.0275, 0.0627, 0.0353, 1.0)
const TEXT_COLOR := Color(0.514, 0.851, 0.584, 1.0)
const STABLE_COLOR := Color(0.62, 0.88, 0.62, 1.0)
const ANOMALOUS_COLOR := Color(0.96, 0.74, 0.32, 1.0)
const CRITICAL_COLOR := Color(0.92, 0.28, 0.25, 1.0)
const WHITE := Color(0.92, 0.95, 0.94, 1.0)

const STATUSES := ["STABLE", "ANOMALOUS", "CRITICAL"]
const TRIANGLE_RECT := Rect2(0.0, 11.0, 22.0, 22.0)
const DROPDOWN_Y := 58.0
const BUTTON_WIDTH := 212.0
const BUTTON_HEIGHT := 36.0
const BUTTON_X := [342.0, 566.0, 790.0]
const SYNC_WIDTH := 540.0
const EXIT_WIDTH := 108.0
const BUTTON_GAP := 12.0

var exe_name: String = ""

var _status: String = ""
var _expanded: bool = false
## ANOMALOUS 的 SYNC 子视图；EXIT 只退出子视图，不改状态。
var _sync_view: bool = false
var _triangle_color: Color = TEXT_COLOR
var _dropdown: Control
var _buttons: Array[Button] = []
var _sync_button: Button
var _exit_button: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh()


func configure(name: String) -> void:
	exe_name = name


func set_status(status: String) -> void:
	var previous := _status
	# 旧存档写过 SAFE；读档时静默迁移到 STABLE，避免状态被清空。
	if status == "SAFE":
		status = "STABLE"
	_status = status if status in STATUSES else ""
	if _status == "ANOMALOUS" and previous != "ANOMALOUS":
		_sync_view = true
	elif _status != "ANOMALOUS":
		_sync_view = false
	_refresh()


func get_status() -> String:
	return _status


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

	if _sync_view:
		if _sync_button != null and _sync_button.get_global_rect().has_point(pos):
			sync_requested.emit(exe_name)
			return true
		if _exit_button != null and _exit_button.get_global_rect().has_point(pos):
			_sync_view = false
			_status = ""
			_refresh()
			sync_cancelled.emit(exe_name)
			return true
		return false

	for i in range(_buttons.size()):
		if _buttons[i].get_global_rect().has_point(pos):
			_sync_view = STATUSES[i] == "ANOMALOUS"
			_refresh()
			status_selected.emit(exe_name, STATUSES[i])
			return true
	return false


func _build() -> void:
	_dropdown = Control.new()
	_dropdown.name = "Dropdown"
	_dropdown.position = Vector2(0.0, DROPDOWN_Y)
	_dropdown.size = Vector2(size.x, 52.0)
	_dropdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dropdown)

	var status_label := Label.new()
	status_label.text = "STATUS"
	status_label.position = Vector2(10.0, 0.0)
	status_label.size = Vector2(300.0, BUTTON_HEIGHT)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 28)
	status_label.add_theme_color_override("font_color", TEXT_COLOR)
	_dropdown.add_child(status_label)

	for i in range(STATUSES.size()):
		var button: Button = BorderedHoverButton.new()
		button.text = STATUSES[i]
		button.position = Vector2(BUTTON_X[i], 0.0)
		button.size = Vector2(BUTTON_WIDTH, BUTTON_HEIGHT)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_font_size_override("font_size", 24)
		button.call("configure", BACKGROUND, _status_color(STATUSES[i]), 1)
		_dropdown.add_child(button)
		_buttons.append(button)

	_sync_button = BorderedHoverButton.new()
	_sync_button.text = "SYNC WITH SCANNER"
	_sync_button.position = Vector2(BUTTON_X[0], -2.0)
	_sync_button.size = Vector2(SYNC_WIDTH, 42.0)
	_sync_button.focus_mode = Control.FOCUS_NONE
	_sync_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sync_button.add_theme_font_size_override("font_size", 24)
	_sync_button.call("configure", BACKGROUND, WHITE, 2)
	_dropdown.add_child(_sync_button)

	_exit_button = BorderedHoverButton.new()
	_exit_button.text = "EXIT"
	_exit_button.position = Vector2(
		BUTTON_X[0] + SYNC_WIDTH + BUTTON_GAP, -2.0
	)
	_exit_button.size = Vector2(EXIT_WIDTH, 42.0)
	_exit_button.focus_mode = Control.FOCUS_NONE
	_exit_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exit_button.add_theme_font_size_override("font_size", 24)
	_exit_button.call("configure", BACKGROUND, WHITE, 2)
	_dropdown.add_child(_exit_button)

	_dropdown.visible = false


func _refresh() -> void:
	if _dropdown == null:
		return
	_dropdown.visible = _expanded
	for i in range(_buttons.size()):
		var active: bool = _status == STATUSES[i]
		_buttons[i].visible = _expanded and not _sync_view
		_apply_button(i, active)
	if _sync_button != null:
		_sync_button.visible = _expanded and _sync_view
	if _exit_button != null:
		_exit_button.visible = _expanded and _sync_view
	queue_redraw()


func _apply_button(index: int, active: bool) -> void:
	_buttons[index].call("set_active", active)


func _status_color(status: String) -> Color:
	match status:
		"STABLE":
			return STABLE_COLOR
		"ANOMALOUS":
			return ANOMALOUS_COLOR
		"CRITICAL":
			return CRITICAL_COLOR
		_:
			return TEXT_COLOR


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
