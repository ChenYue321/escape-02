extends Control

## EXECUTABLES 展开模式底部页脚的分页控件：`< 当前页/总页数 >`。
## 折叠模式使用 terminal_scroll_bar.gd 滚动，不显示本控件；展开模式隐藏滚动条，只按页切换。
## - 前/后箭头可点时与页码同为亮绿，悬停变得更亮；到第一页/最后一页时对应箭头变暗并失效
## - 画布坐标与 FacilityUI 一致（1152×836），点击与悬停由 FacilityUI 转发进来

signal page_requested(step: int)

const FONT_SIZE := 24
const COLOR_TEXT := Color(0.514, 0.851, 0.584, 0.95)
const COLOR_ARROW_OFF := Color(0.271, 0.659, 0.353, 0.34)
const COLOR_ARROW_HOVER := Color(0.82, 1.0, 0.86, 1.0)
const GAP := 8.0
const HIT_PAD_X := 10.0
const HIT_PAD_Y := 4.0

var current_page: int = 1
var total_pages: int = 1
var _hovered_part: String = "" # "prev" / "next" / ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func configure(page: int, pages: int) -> void:
	var safe_pages := maxi(pages, 1)
	var safe_page := clampi(page, 1, safe_pages)
	if safe_page == current_page and safe_pages == total_pages:
		return
	current_page = safe_page
	total_pages = safe_pages
	_hovered_part = ""
	queue_redraw()


func set_pointer(global_pos: Vector2) -> void:
	if not visible:
		clear_pointer()
		return
	var part := ""
	if _enabled("prev") and _hit_rect("prev").has_point(global_pos):
		part = "prev"
	elif _enabled("next") and _hit_rect("next").has_point(global_pos):
		part = "next"
	if part != _hovered_part:
		_hovered_part = part
		queue_redraw()


func clear_pointer() -> void:
	if _hovered_part != "":
		_hovered_part = ""
		queue_redraw()


## 鼠标左键按下：命中可用箭头时发出 page_requested(-1/+1) 并消费这次点击。
func handle_press(global_pos: Vector2) -> bool:
	if not visible:
		return false
	for part in ["prev", "next"]:
		if _enabled(part) and _hit_rect(part).has_point(global_pos):
			page_requested.emit(-1 if part == "prev" else 1)
			return true
	# 箭头被禁用时仍然消费箭头区域内的点击，避免穿透到后面的界面。
	for part in ["prev", "next"]:
		if _hit_rect(part).has_point(global_pos):
			return true
	return false


func get_state() -> Dictionary:
	var prev_rect := _hit_rect("prev")
	var next_rect := _hit_rect("next")
	return {
		"visible": visible,
		"page": current_page,
		"pages": total_pages,
		"prev_enabled": _enabled("prev"),
		"next_enabled": _enabled("next"),
		"hovered": _hovered_part,
		"prev_rect": prev_rect,
		"next_rect": next_rect,
		"rect": global_position,
		"text": "< %d/%d >" % [current_page, total_pages],
	}


func _enabled(part: String) -> bool:
	if part == "prev":
		return current_page > 1
	return current_page < total_pages


func _parts_layout() -> Dictionary:
	var font := get_theme_default_font()
	if font == null:
		return {}
	var prev_text := "<"
	var page_text := "%d/%d" % [current_page, total_pages]
	var next_text := ">"
	var prev_w := font.get_string_size(prev_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var page_w := font.get_string_size(page_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var next_w := font.get_string_size(next_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var total_w := prev_w + GAP + page_w + GAP + next_w
	var x := (size.x - total_w) * 0.5
	var ascent := font.get_ascent(FONT_SIZE)
	var font_height := font.get_height(FONT_SIZE)
	var baseline := (size.y - font_height) * 0.5 + ascent
	var prev_rect := Rect2(x, 0.0, prev_w, size.y)
	var page_rect := Rect2(x + prev_w + GAP, 0.0, page_w, size.y)
	var next_rect := Rect2(x + prev_w + GAP + page_w + GAP, 0.0, next_w, size.y)
	return {
		"font": font,
		"baseline": baseline,
		"prev_text": prev_text,
		"page_text": page_text,
		"next_text": next_text,
		"prev_rect": prev_rect,
		"page_rect": page_rect,
		"next_rect": next_rect,
	}


func _hit_rect(part: String) -> Rect2:
	var layout := _parts_layout()
	if layout.is_empty():
		return Rect2()
	var local: Rect2 = layout["%s_rect" % part]
	var padded := Rect2(
		local.position - Vector2(HIT_PAD_X, HIT_PAD_Y),
		local.size + Vector2(HIT_PAD_X * 2.0, HIT_PAD_Y * 2.0)
	)
	padded.position += global_position
	return padded


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var layout := _parts_layout()
	if layout.is_empty():
		return
	var font: Font = layout["font"]
	var baseline := float(layout["baseline"])
	for part in ["prev", "next"]:
		var rect: Rect2 = layout["%s_rect" % part]
		var color := COLOR_ARROW_OFF
		if _enabled(part):
			color = COLOR_ARROW_HOVER if _hovered_part == part else COLOR_TEXT
		draw_string(font, Vector2(rect.position.x, baseline), str(layout["%s_text" % part]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
	var page_rect: Rect2 = layout["page_rect"]
	draw_string(font, Vector2(page_rect.position.x, baseline), str(layout["page_text"]),
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COLOR_TEXT)
