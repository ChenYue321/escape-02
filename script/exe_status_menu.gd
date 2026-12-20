extends Control

## EXECUTABLES 行左侧的三角 + 详情页里的 SYNC 菜单。
## 主列表里只画一个三角形；点击三角发出 detail_requested，由 FacilityUI 打开独立的详情子页。
## 详情页里隐藏三角、直接铺开原来的 STATUS 排版：左边一列绿色标签，右边是按钮；按钮是
## SYNC WITH SCANNER（原来的 STABLE / ANOMALOUS / CRITICAL 和 EXIT 已移除）。
## `set_sync_rows()` 可以放任意多行；Observation Room 就是 PART A / PART B 两行。
##
## 每一行互相独立：某一行在播 NO DATA / SYNCHRONIZING 动画时，其它行仍然可以点击；
## 已经出过结果的行不能再点，结果会一直留在原地。

signal sync_requested(exe_name: String, target: String)
signal detail_requested(exe_name: String)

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

## SYNC 交互
const WARNING_TEXT := "NO RELEVANT DATA"
const SYNC_TEXT := "SYNCHRONIZING"
const WARNING_COLOR := Color(0.92, 0.28, 0.25, 1.0)
const SAFE_COLOR := Color(0.66, 0.98, 0.72, 1.0)
const ANOMALOUS_COLOR := Color(0.96, 0.74, 0.32, 1.0)
const CRITICAL_COLOR := Color(0.92, 0.28, 0.25, 1.0)
const WARNING_BLINKS := 3
const WARNING_HALF := 0.22
const DOT_STEP := 0.12
const DOT_CYCLES := 3
const DOT_MAX := 6

var exe_name: String = ""

var _detail_mode: bool = false
var _triangle_color: Color = TEXT_COLOR
var _dropdown: Control
var _sync_buttons: Array[Button] = []
## 每行：{ "label": 左侧绿色标签（可空）, "text": 按钮文字 }
var _rows: Array = [{"label": "", "text": "SYNC WITH SCANNER"}]
## 每行独立的动画状态
var _busy_rows: Array[bool] = []
var _row_token: Array[int] = []
var _results: Dictionary = {}
## 全局重置计数，让所有进行中的协程作废
var _anim_token := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_refresh()


func configure(name: String) -> void:
	exe_name = name


## 设置详情菜单里的行（每行左边绿色标签 + 右边 SYNC 按钮）
func set_sync_rows(rows: Array) -> void:
	if rows.is_empty():
		return
	_rows = rows
	if _dropdown != null:
		_rebuild()


## 展开所有行时占用的高度
func dropdown_height() -> float:
	return maxf(float(_rows.size()) * ROW_PITCH - 4.0, 0.0)


## 是否有行正在播动画（FacilityUI 用它禁止离开电脑界面）
func is_busy() -> bool:
	for busy in _busy_rows:
		if busy:
			return true
	return false


## 这个 exe 的所有 SYNC 行是否都已经出结果（房间已完成 SYNC）。
## FacilityUI 用它判断 ENABLE/DISABLE 是否解锁：有 SYNC 逻辑的房间在 SYNC 之前不能切换开关。
func is_synced() -> bool:
	return not _rows.is_empty() and _results.size() >= _rows.size()


## 详情页模式：隐藏三角，把菜单铺在详情页里（由 FacilityUI 重新挂到详情容器下）。
func set_detail_mode(enabled: bool) -> void:
	_detail_mode = enabled
	if _dropdown != null:
		_dropdown.position = Vector2(0.0, 0.0 if _detail_mode else DROPDOWN_Y)
	_refresh()


func is_detail_mode() -> bool:
	return _detail_mode


func set_triangle_color(color: Color) -> void:
	_triangle_color = color
	queue_redraw()


func handle_click(pos: Vector2) -> bool:
	if not visible:
		return false
	if not _detail_mode:
		var triangle := Rect2(global_position + TRIANGLE_RECT.position, TRIANGLE_RECT.size)
		if triangle.has_point(pos):
			detail_requested.emit(exe_name)
			return true
		return false
	for i in range(_sync_buttons.size()):
		# 正在播动画、或已经出过结果的行不再响应
		if _is_row_locked(i):
			continue
		if _sync_buttons[i].get_global_rect().has_point(pos):
			var target := str(_rows[i].get("label", ""))
			if target == "":
				target = str(_rows[i].get("text", ""))
			sync_requested.emit(exe_name, target)
			return true
	return false


func _is_row_locked(index: int) -> bool:
	if index < 0 or index >= _busy_rows.size():
		return true
	return _busy_rows[index] or _results.has(index)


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
	_results.clear()
	_busy_rows.clear()
	_row_token.clear()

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
		_busy_rows.append(false)
		_row_token.append(0)

	_dropdown.size = Vector2(size.x, dropdown_height())


func _refresh() -> void:
	if _dropdown == null:
		return
	_dropdown.visible = _detail_mode
	queue_redraw()


func _draw() -> void:
	if _detail_mode:
		return
	var center := TRIANGLE_RECT.get_center()
	var points := PackedVector2Array([
		center + Vector2(-5.0, -8.0),
		center + Vector2(-5.0, 8.0),
		center + Vector2(7.0, 0.0),
	])
	draw_colored_polygon(points, _triangle_color)


## 没带扫描仪来过当前场景：红色警示闪烁 3 次后恢复
func play_no_data(target: String) -> void:
	var index := _row_index_for(target)
	if index < 0 or _is_row_locked(index):
		return
	var button := _sync_buttons[index]
	var token := _begin_row_animation(index)
	var original_text := button.text
	for blink in WARNING_BLINKS:
		if not _is_row_animation_valid(index, token):
			return
		button.text = WARNING_TEXT
		button.call("configure", BACKGROUND, WARNING_COLOR, 2)
		button.visible = true
		await get_tree().create_timer(WARNING_HALF).timeout
		if not _is_row_animation_valid(index, token):
			return
		button.visible = false
		await get_tree().create_timer(WARNING_HALF).timeout
	if not _is_row_animation_valid(index, token):
		return
	button.text = original_text
	button.call("configure", BACKGROUND, WHITE, 2)
	button.visible = true
	_end_row_animation(index)


## 有数据：按钮文字逐字加省略号（1~6 点，重复 3 轮），结束后换成 STATUS / 异常数量
func play_sync(target: String, status: String, anomalies: String) -> void:
	var index := _row_index_for(target)
	if index < 0 or _is_row_locked(index):
		return
	var button := _sync_buttons[index]
	var token := _begin_row_animation(index)
	for cycle in DOT_CYCLES:
		for dots in range(1, DOT_MAX + 1):
			if not _is_row_animation_valid(index, token):
				return
			button.text = SYNC_TEXT + ".".repeat(dots)
			button.visible = true
			await get_tree().create_timer(DOT_STEP).timeout
	if not _is_row_animation_valid(index, token):
		return
	button.visible = false
	_show_result(index, status, anomalies)
	_busy_rows[index] = false


## 用两行标签替代按钮，显示 STATUS 与异常数量；只动这一行，别的行结果保留
func _show_result(index: int, status: String, anomalies: String) -> void:
	_clear_row_result(index)
	var label_text := str(_rows[index].get("label", "")) if index < _rows.size() else ""
	var left := BUTTON_X if label_text != "" else EDGE_INSET
	var y := float(index) * ROW_PITCH
	var labels: Array[Label] = []

	var status_label := Label.new()
	status_label.text = "STATUS: " + status
	status_label.position = Vector2(left, y)
	status_label.size = Vector2(270.0, BUTTON_HEIGHT)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 26)
	status_label.add_theme_color_override("font_color", _status_color(status))
	_dropdown.add_child(status_label)
	labels.append(status_label)

	var anomalies_label := Label.new()
	anomalies_label.text = "NO. OF ANOMALIES: " + anomalies
	anomalies_label.position = Vector2(left + 300.0, y)
	anomalies_label.size = Vector2(340.0, BUTTON_HEIGHT)
	anomalies_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	anomalies_label.add_theme_font_size_override("font_size", 26)
	anomalies_label.add_theme_color_override("font_color", TEXT_COLOR)
	_dropdown.add_child(anomalies_label)
	labels.append(anomalies_label)

	_results[index] = labels


func _clear_row_result(index: int) -> void:
	var labels: Array = _results.get(index, [])
	for label in labels:
		if is_instance_valid(label):
			label.queue_free()
	_results.erase(index)


func _status_color(status: String) -> Color:
	match status:
		"SAFE":
			return SAFE_COLOR
		"ANOMALOUS":
			return ANOMALOUS_COLOR
		"CRITICAL":
			return CRITICAL_COLOR
		_:
			return TEXT_COLOR


func _row_index_for(target: String) -> int:
	for i in range(_rows.size()):
		var key := str(_rows[i].get("label", ""))
		if key == "":
			key = str(_rows[i].get("text", ""))
		if key == target:
			return i
	return -1


func _begin_row_animation(index: int) -> int:
	_busy_rows[index] = true
	_row_token[index] += 1
	return _row_token[index]


func _end_row_animation(index: int) -> void:
	if index >= 0 and index < _busy_rows.size():
		_busy_rows[index] = false


func _is_row_animation_valid(index: int, token: int) -> bool:
	return index >= 0 and index < _row_token.size() and _row_token[index] == token \
		and is_instance_valid(_sync_buttons[index]) and _sync_buttons[index].is_inside_tree()


## 彻底重置（按钮恢复、结果清空、动画作废）
func reset_rows() -> void:
	_anim_token += 1
	for i in range(_sync_buttons.size()):
		_row_token[i] += 1
		_busy_rows[i] = false
		if is_instance_valid(_sync_buttons[i]):
			_sync_buttons[i].visible = true
			_sync_buttons[i].text = str(_rows[i].get("text", "SYNC WITH SCANNER")) \
				if i < _rows.size() else "SYNC WITH SCANNER"
			_sync_buttons[i].call("configure", BACKGROUND, WHITE, 2)
	for index in _results.keys():
		_clear_row_result(int(index))
