extends Control

## 滚动位置或内容高度变化时发出，FacilityUI 用它刷新 MORE / ABOVE 提示与切边线。
signal view_changed

## EXECUTABLES 列表右侧的自绘滚动条（只在主页面折叠模式显示；展开模式改用 terminal_pager.gd 分页）。
## 不依赖 ScrollContainer 原生滚动条：自己画轨道、滑块和上下箭头，并把拖动/点击翻译成滚动。
## - 内容装得下：整条满高、较暗的滑块 + 暗箭头，表示「滚动条在，但现在没得滚」
## - 内容溢出：按比例缩短的亮滑块；上下箭头在还能滚的方向亮起
## - 交互：点箭头滚一行、按住滑块拖、点轨道跳转、外部滚轮每格整行对齐（由 FacilityUI 调用）

const TRACK_BG := Color(0.0275, 0.0627, 0.0353, 0.92)
const TRACK_BORDER := Color(0.271, 0.659, 0.353, 0.48)
const TRACK_BORDER_ACTIVE := Color(0.514, 0.851, 0.584, 0.85)
const THUMB_IDLE := Color(0.271, 0.659, 0.353, 0.72)
const THUMB_NORMAL := Color(0.514, 0.851, 0.584, 0.88)
const THUMB_HOVER := Color(0.66, 0.98, 0.72, 1.0)
const THUMB_PRESSED := Color(0.82, 1.0, 0.86, 1.0)
const ARROW_ON := Color(0.514, 0.851, 0.584, 0.95)
const ARROW_OFF := Color(0.271, 0.659, 0.353, 0.32)
const ARROW_HOVER := Color(0.82, 1.0, 0.86, 1.0)

const TRACK_WIDTH := 10.0
const THUMB_WIDTH := 6.0
const ARROW_ZONE := 18.0
const ARROW_HALF_WIDTH := 4.5
const ARROW_HALF_HEIGHT := 3.0
const MIN_THUMB_HEIGHT := 26.0

var row_pitch: float = 58.0
var scroll: ScrollContainer

var _hovered_part: String = "" # "up" / "down" / "thumb" / "track" / ""
var _dragging: bool = false
var _drag_grab_offset: float = 0.0
var _track_box: StyleBoxFlat
var _thumb_box: StyleBoxFlat
var _last_state: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track_box = StyleBoxFlat.new()
	_track_box.bg_color = TRACK_BG
	_track_box.border_color = TRACK_BORDER
	_track_box.set_border_width_all(1)
	_track_box.set_corner_radius_all(3)
	_thumb_box = StyleBoxFlat.new()
	_thumb_box.bg_color = THUMB_IDLE
	_thumb_box.set_corner_radius_all(2)
	resized.connect(queue_redraw)


func bind(scroll_container: ScrollContainer, pitch: float) -> void:
	scroll = scroll_container
	row_pitch = maxf(pitch, 1.0)
	queue_redraw()


func _content_height() -> float:
	if scroll == null or scroll.get_child_count() == 0:
		return 0.0
	var content := scroll.get_child(0) as Control
	if content == null:
		return 0.0
	return maxf(content.size.y, content.custom_minimum_size.y)


func _viewport_height() -> float:
	return scroll.size.y if scroll != null else 0.0


func _max_scroll_value() -> float:
	return maxf(_content_height() - _viewport_height(), 0.0)


func _is_scrollable() -> bool:
	return _max_scroll_value() > 0.5


func _track_rect() -> Rect2:
	var track_h := maxf(size.y - ARROW_ZONE * 2.0, 0.0)
	return Rect2((size.x - TRACK_WIDTH) * 0.5, ARROW_ZONE, TRACK_WIDTH, track_h)


func _thumb_rect() -> Rect2:
	var track := _track_rect()
	var inset_x := (size.x - THUMB_WIDTH) * 0.5
	if not _is_scrollable():
		return Rect2(inset_x, track.position.y + 1.0, THUMB_WIDTH, maxf(track.size.y - 2.0, 0.0))
	var ratio := clampf(_viewport_height() / maxf(_content_height(), 1.0), 0.0, 1.0)
	var thumb_h := clampf(track.size.y * ratio, MIN_THUMB_HEIGHT, track.size.y)
	var usable := maxf(track.size.y - thumb_h, 0.0)
	var scroll_ratio := clampf(
		float(scroll.scroll_vertical) / maxf(_max_scroll_value(), 1.0), 0.0, 1.0
	) if scroll != null else 0.0
	return Rect2(inset_x, track.position.y + usable * scroll_ratio, THUMB_WIDTH, thumb_h)


func _process(_delta: float) -> void:
	if scroll == null:
		return
	var state: Array = [
		float(scroll.scroll_vertical),
		_viewport_height(),
		_content_height(),
		size.y,
		_dragging,
		_hovered_part,
	]
	if state != _last_state:
		_last_state = state
		if _dragging and not _is_scrollable():
			_dragging = false
		queue_redraw()
		view_changed.emit()


func sync_scroll(snap_to_row: bool = true) -> int:
	if scroll == null:
		return 0
	var target := float(scroll.scroll_vertical)
	target = clampf(target, 0.0, _max_scroll_value())
	if snap_to_row:
		target = float(_snapped(target))
	if int(round(target)) != scroll.scroll_vertical:
		scroll.scroll_vertical = int(round(target))
	queue_redraw()
	view_changed.emit()
	return scroll.scroll_vertical


func snap_current() -> int:
	if scroll == null:
		return 0
	var target := _snapped(float(scroll.scroll_vertical))
	if target != scroll.scroll_vertical:
		scroll.scroll_vertical = target
	queue_redraw()
	view_changed.emit()
	return scroll.scroll_vertical


func _snapped(value: float) -> int:
	var target := clampf(value, 0.0, _max_scroll_value())
	var max_index := int(floor((_max_scroll_value() + 0.5) / row_pitch))
	var index := clampi(int(round(target / row_pitch)), 0, maxi(max_index, 0))
	return int(round(minf(float(index) * row_pitch, _max_scroll_value())))


func step_rows(delta_rows: int) -> bool:
	if scroll == null or not _is_scrollable() or delta_rows == 0:
		return false
	var index := int(round(float(scroll.scroll_vertical) / row_pitch)) + delta_rows
	var max_index := int(floor((_max_scroll_value() + 0.5) / row_pitch))
	index = clampi(index, 0, maxi(max_index, 0))
	var target := int(round(minf(float(index) * row_pitch, _max_scroll_value())))
	if target != scroll.scroll_vertical:
		scroll.scroll_vertical = target
	queue_redraw()
	view_changed.emit()
	return true


func _can_scroll_up() -> bool:
	return scroll != null and _is_scrollable() and float(scroll.scroll_vertical) > 0.5


func _can_scroll_down() -> bool:
	return scroll != null and _is_scrollable() \
		and float(scroll.scroll_vertical) < _max_scroll_value() - 0.5


func set_pointer(global_pos: Vector2) -> void:
	var local := global_pos - global_position
	if _dragging:
		_update_drag(local.y)
		return
	var part := ""
	if _is_scrollable() and Rect2(Vector2.ZERO, size).has_point(local):
		if local.y <= ARROW_ZONE:
			part = "up"
		elif local.y >= size.y - ARROW_ZONE:
			part = "down"
		elif _thumb_rect().grow(2.0).has_point(local):
			part = "thumb"
		else:
			part = "track"
	if part != _hovered_part:
		_hovered_part = part
		queue_redraw()


func clear_pointer() -> void:
	if _dragging:
		return
	if _hovered_part != "":
		_hovered_part = ""
		queue_redraw()


func cancel() -> void:
	_dragging = false
	_hovered_part = ""
	queue_redraw()


## 鼠标左键按下（全局/页面坐标）。返回 true 表示这次点击由滚动条消费。
func handle_press(global_pos: Vector2) -> bool:
	if scroll == null or not Rect2(global_position, size).has_point(global_pos):
		return false
	var local := global_pos - global_position
	if not _is_scrollable():
		if local.y <= ARROW_ZONE or local.y >= size.y - ARROW_ZONE or _thumb_rect().has_point(local):
			_hovered_part = ""
			return false
		return false
	if local.y <= ARROW_ZONE:
		_hovered_part = "up"
		step_rows(-1)
		queue_redraw()
		return true
	if local.y >= size.y - ARROW_ZONE:
		_hovered_part = "down"
		step_rows(1)
		queue_redraw()
		return true
	var thumb := _thumb_rect()
	if thumb.grow(2.0).has_point(local):
		_dragging = true
		_drag_grab_offset = local.y - thumb.position.y
		_hovered_part = "thumb"
		queue_redraw()
		return true
	var track := _track_rect()
	var usable := maxf(track.size.y - thumb.size.y, 0.0)
	if usable > 0.0:
		var ratio := clampf((local.y - track.position.y - thumb.size.y * 0.5) / usable, 0.0, 1.0)
		scroll.scroll_vertical = _snapped(ratio * _max_scroll_value())
	_hovered_part = "track"
	queue_redraw()
	view_changed.emit()
	return true


func _update_drag(local_y: float) -> void:
	if scroll == null:
		return
	var track := _track_rect()
	var thumb := _thumb_rect()
	var usable := maxf(track.size.y - thumb.size.y, 0.0)
	if usable <= 0.0:
		return
	var thumb_top := clampf(local_y - _drag_grab_offset - track.position.y, 0.0, usable)
	var ratio := thumb_top / usable
	scroll.scroll_vertical = int(round(ratio * _max_scroll_value()))
	_hovered_part = "thumb"
	queue_redraw()
	view_changed.emit()


## 鼠标左键松开：结束拖动并把滚动位置吸附到最近一整行。
func handle_release(global_pos: Vector2) -> void:
	if not _dragging:
		return
	_dragging = false
	snap_current()
	_hovered_part = ""
	set_pointer(global_pos)
	queue_redraw()
	view_changed.emit()


func get_state() -> Dictionary:
	return {
		"scrollable": _is_scrollable(),
		"content_height": _content_height(),
		"viewport_height": _viewport_height(),
		"max_scroll": _max_scroll_value(),
		"scroll": float(scroll.scroll_vertical) if scroll != null else 0.0,
		"track_rect": _track_rect(),
		"thumb_rect": _thumb_rect(),
		"hovered": _hovered_part,
		"dragging": _dragging,
		"row_pitch": row_pitch,
		"can_up": _can_scroll_up(),
		"can_down": _can_scroll_down(),
	}


func _draw() -> void:
	if scroll == null or size.y <= 0.0:
		return
	var active := _is_scrollable()
	_track_box.border_color = TRACK_BORDER_ACTIVE if active and (_hovered_part != "" or _dragging) \
		else TRACK_BORDER
	draw_style_box(_track_box, _track_rect())

	var thumb := _thumb_rect()
	if not active:
		_thumb_box.bg_color = THUMB_IDLE
	elif _dragging:
		_thumb_box.bg_color = THUMB_PRESSED
	elif _hovered_part == "thumb" or _hovered_part == "track":
		_thumb_box.bg_color = THUMB_HOVER
	else:
		_thumb_box.bg_color = THUMB_NORMAL
	draw_style_box(_thumb_box, thumb)

	var cx := size.x * 0.5
	var up_color := ARROW_OFF
	if _can_scroll_up():
		up_color = ARROW_HOVER if _hovered_part == "up" else ARROW_ON
	_draw_arrow(Vector2(cx, ARROW_ZONE * 0.5), true, up_color)
	var down_color := ARROW_OFF
	if _can_scroll_down():
		down_color = ARROW_HOVER if _hovered_part == "down" else ARROW_ON
	_draw_arrow(Vector2(cx, size.y - ARROW_ZONE * 0.5), false, down_color)


func _draw_arrow(center: Vector2, up: bool, color: Color) -> void:
	var dir := -1.0 if up else 1.0
	var points := PackedVector2Array([
		center + Vector2(-ARROW_HALF_WIDTH, -ARROW_HALF_HEIGHT * dir),
		center + Vector2(0.0, ARROW_HALF_HEIGHT * dir),
		center + Vector2(ARROW_HALF_WIDTH, -ARROW_HALF_HEIGHT * dir),
	])
	draw_colored_polygon(points, color)
