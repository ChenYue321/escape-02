extends Control
## 屏幕最左侧竖排物品栏（纯视觉，数据来自根级节点 Inventory）。
## 每个槽位：圆角正方形（半透明浅灰边框 + 深灰内填）、左上角小编号、框内物品缩略图。
## 整列在屏幕左侧垂直居中；槽位数随物品增加，多到放不下时自动等比缩小。

const SLOT_SIZE := 64.0
const SLOT_GAP := 10.0
const SLOT_LEFT := 28.0
const SLOT_RADIUS := 12.0
const BORDER_WIDTH := 3.0
const ICON_PADDING := 6.0
const EDGE_MARGIN := 24.0
## 半透明浅灰框 / 深灰内填
const FRAME_COLOR := Color(0.86, 0.87, 0.89, 0.5)
const FILL_COLOR := Color(0.16, 0.17, 0.18, 0.8)
## 编号：与门牌同款字体（Source Sans 3，偏粗），小小的放在方框左上角。
const NUMBER_FONT := "res://fonts/SourceSans3-VariableFont_wght.ttf"
const NUMBER_WEIGHT := 700
const NUMBER_SIZE := 22.0
## 数字中心大致压在方框左上角点上，所以基线向右下各偏一点（SLOT_SIZE=64 时的像素）。
const NUMBER_BASELINE := Vector2(-1.0, 17.0)
const NUMBER_COLOR := Color(0.94, 0.95, 0.96, 0.96)
const NUMBER_OUTLINE_COLOR := Color(0.04, 0.045, 0.05, 0.8)
const NUMBER_OUTLINE_SIZE := 3
const ICONS := {
	"scanner": "res://texture/ui/icon_scanner.png",
	"usb_drive": "res://texture/ui/icon_usb_drive.png",
}

var _inventory: Node
var _font: Font
var _icons: Dictionary = {}
var _hud_allowed: bool = true
var _last_sig: String = "?"
var _last_size: Vector2 = Vector2.ZERO
## 可调项（Settings 里「ACCESSIBILITY」页的两个滑条）：整栏不透明度、整栏大小倍率。
var _opacity: float = 1.0
var _scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_font()
	_load_icons()
	visible = false


func _build_font() -> void:
	var base := load(NUMBER_FONT) as FontFile
	if base == null:
		return
	var variation := FontVariation.new()
	variation.base_font = base
	var tag := TextServerManager.get_primary_interface().name_to_tag("wght")
	variation.variation_opentype = {tag: NUMBER_WEIGHT}
	_font = variation


func _load_icons() -> void:
	for id in ICONS:
		var path: String = ICONS[id]
		if ResourceLoader.exists(path):
			_icons[id] = load(path)


## 进入终端屏幕等「聚焦 HUD 隐藏」的时候，由 screen_trance._set_focus_hud_visible 调用。
func set_hud_allowed(on: bool) -> void:
	_hud_allowed = on


func _process(_delta: float) -> void:
	_apply_settings()
	if _inventory == null or not is_instance_valid(_inventory):
		_inventory = get_tree().get_first_node_in_group("inventory")
	var order: Array = []
	if _inventory != null and is_instance_valid(_inventory):
		order = _inventory.call("items")
	var want_visible := _hud_allowed and not order.is_empty()
	if visible != want_visible:
		visible = want_visible
	if not want_visible:
		return
	var sig := ",".join(PackedStringArray(order))
	if sig != _last_sig or size != _last_size:
		_last_sig = sig
		_last_size = size
		queue_redraw()


func _apply_settings() -> void:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return
	var want_opacity := clampf(float(settings.get("inventory_opacity")), 0.0, 1.0)
	var want_scale := clampf(float(settings.get("inventory_scale")), 0.5, 1.5)
	if is_equal_approx(want_opacity, _opacity) and is_equal_approx(want_scale, _scale):
		return
	_opacity = want_opacity
	_scale = want_scale
	modulate = Color(1.0, 1.0, 1.0, _opacity)
	_last_sig = "?"
	queue_redraw()


func _draw() -> void:
	if _inventory == null or not is_instance_valid(_inventory):
		return
	var order: Array = _inventory.call("items")
	var n: int = order.size()
	if n <= 0:
		return
	var view_h: float = size.y
	# 槽位多到放不下时整体等比缩小（间隙一起缩），保证整列仍能放进屏幕。
	# 大小倍率来自设置页滑条；配合 _draw_slot 里的 k 缩放，边框/圆角/编号/图标一起缩放。
	var base_slot := SLOT_SIZE * _scale
	var base_gap := SLOT_GAP * _scale
	var total_h := n * base_slot + (n - 1) * base_gap
	var fit: float = 1.0
	if total_h > view_h - EDGE_MARGIN * 2.0:
		fit = maxf(0.3, (view_h - EDGE_MARGIN * 2.0) / total_h)
	var slot := base_slot * fit
	var gap := base_gap * fit
	var total := n * slot + (n - 1) * gap
	var top := (view_h - total) * 0.5
	for i in n:
		var rect := Rect2(SLOT_LEFT, top + i * (slot + gap), slot, slot)
		_draw_slot(rect, i + 1, str(order[i]))


func _draw_slot(rect: Rect2, number: int, id: String) -> void:
	var k: float = rect.size.x / SLOT_SIZE
	var radius := int(round(SLOT_RADIUS * k))
	var border: float = maxf(1.0, BORDER_WIDTH * k)
	var frame := StyleBoxFlat.new()
	frame.bg_color = FRAME_COLOR
	frame.set_corner_radius_all(radius)
	frame.anti_aliasing = true
	draw_style_box(frame, rect)
	var inner := rect.grow(-border)
	var fill := StyleBoxFlat.new()
	fill.bg_color = FILL_COLOR
	fill.set_corner_radius_all(maxi(radius - int(round(border)), 0))
	fill.anti_aliasing = true
	draw_style_box(fill, inner)
	var tex: Texture2D = _icons.get(id)
	if tex != null:
		var pad: float = ICON_PADDING * k
		var area := inner.grow(-pad)
		var ts := tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0 and area.size.x > 0.0 and area.size.y > 0.0:
			var s: float = minf(area.size.x / ts.x, area.size.y / ts.y)
			var draw_size := ts * s
			var pos := area.position + (area.size - draw_size) * 0.5
			draw_texture_rect(tex, Rect2(pos, draw_size), false, Color(1, 1, 1, 0.96))
	if _font != null:
		var text := str(number)
		var num_size := maxi(10, int(round(NUMBER_SIZE * k)))
		var text_w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size).x
		var baseline := Vector2(
			rect.position.x + NUMBER_BASELINE.x * k - text_w * 0.5,
			rect.position.y + NUMBER_BASELINE.y * k
		)
		draw_string_outline(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size,
			NUMBER_OUTLINE_SIZE, NUMBER_OUTLINE_COLOR)
		draw_string(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size, NUMBER_COLOR)
