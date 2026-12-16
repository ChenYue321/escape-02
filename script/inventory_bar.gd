extends Control
## 屏幕最左侧竖排物品栏（纯视觉，数据来自根级节点 Inventory）。
## 每个槽位是一格复古 CRT 终端：近黑绿底、荧光绿细边、方角、水平扫描线，
## 左上角等宽编号；正拿在手上的那一格用琥珀色编号 + 发亮边框标出。
## 整列在屏幕左侧垂直居中；槽位数随物品增加，多到放不下时自动等比缩小。

const SLOT_SIZE := 64.0
const SLOT_GAP := 10.0
const SLOT_LEFT := 28.0
const SLOT_RADIUS := 2.0
const BORDER_WIDTH := 1.0
const HELD_BORDER_WIDTH := 2.0
const ICON_PADDING := 6.0
const EDGE_MARGIN := 24.0
## 终端色板：与电脑屏幕 EXECUTABLES 面板同一套近黑绿底（0.0275, 0.0627, 0.0353）
## 和荧光绿（0.514, 0.851, 0.584）；手持态点缀用交互提示同款暖琥珀。
const FILL_COLOR := Color(0.0275, 0.0627, 0.0353, 0.88)
const FILL_HELD_COLOR := Color(0.035, 0.085, 0.05, 0.92)
const FRAME_COLOR := Color(0.514, 0.851, 0.584, 0.42)
const FRAME_HELD_COLOR := Color(0.514, 0.851, 0.584, 0.98)
const GLOW_COLOR := Color(0.514, 0.851, 0.584, 0.12)
## 扫描线：每隔 SCANLINE_PITCH 像素压一条暗线，盖在底色和缩略图之上。
const SCANLINE_PITCH := 3.0
const SCANLINE_HEIGHT := 1.0
const SCANLINE_COLOR := Color(0.0, 0.02, 0.01, 0.22)
## 编号：等宽字（Share Tech Mono，菜单 / 暂停菜单同款），深绿描边保证暗处也读得清。
const NUMBER_FONT := "res://fonts/ShareTechMono-Regular.ttf"
const NUMBER_SIZE := 18.0
## 编号基线放在槽位左上角内侧（SLOT_SIZE=64 时的像素）。
const NUMBER_INSET := Vector2(6.0, 18.0)
const NUMBER_COLOR := Color(0.514, 0.851, 0.584, 0.96)
const NUMBER_HELD_COLOR := Color(1.0, 0.85, 0.45, 1.0)
const NUMBER_OUTLINE_COLOR := Color(0.015, 0.035, 0.02, 0.9)
const NUMBER_OUTLINE_SIZE := 3
## 缩略图：待机时略微压暗偏绿，手持时恢复原色，让彩色图标融进暗绿屏幕里。
const ICON_TINT_IDLE := Color(0.84, 0.93, 0.88, 0.82)
const ICON_TINT_HELD := Color(1.0, 1.0, 1.0, 1.0)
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
	if base != null:
		_font = base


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
	var selected := 0
	if _inventory != null and is_instance_valid(_inventory):
		order = _inventory.call("items")
		if _inventory.has_method("selected_slot"):
			selected = int(_inventory.call("selected_slot"))
	var want_visible := _hud_allowed and not order.is_empty()
	if visible != want_visible:
		visible = want_visible
	if not want_visible:
		return
	# 槽位顺序和当前手持格（数字键切换 / 0 空手）都要触发重绘。
	var sig := ",".join(PackedStringArray(order)) + "|" + str(selected)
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
	var selected := 0
	if _inventory.has_method("selected_slot"):
		selected = int(_inventory.call("selected_slot"))
	var view_h: float = size.y
	# 槽位多到放不下时整体等比缩小（间隙一起缩），保证整列仍能放进屏幕。
	# 大小倍率来自设置页滑条；配合 _draw_slot 里的 k 缩放，边框/圆角/编号/图标/扫描线一起缩放。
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
		_draw_slot(rect, i + 1, str(order[i]), i + 1 == selected)


func _draw_slot(rect: Rect2, number: int, id: String, held: bool) -> void:
	var k: float = rect.size.x / SLOT_SIZE
	var radius := int(round(SLOT_RADIUS * k))
	var border := maxi(1, int(round((HELD_BORDER_WIDTH if held else BORDER_WIDTH) * k)))
	# 手持格：框外一圈很淡的荧光晕，衬出选中态但不刺眼。
	if held:
		var glow := StyleBoxFlat.new()
		glow.bg_color = GLOW_COLOR
		glow.set_corner_radius_all(radius + maxi(1, int(round(2.0 * k))))
		glow.anti_aliasing = true
		draw_style_box(glow, rect.grow(2.0 * k))
	var frame := StyleBoxFlat.new()
	frame.bg_color = FILL_HELD_COLOR if held else FILL_COLOR
	frame.border_color = FRAME_HELD_COLOR if held else FRAME_COLOR
	frame.set_border_width_all(border)
	frame.set_corner_radius_all(radius)
	frame.anti_aliasing = true
	draw_style_box(frame, rect)
	var inner := rect.grow(-float(border))
	var tex: Texture2D = _icons.get(id)
	if tex != null:
		var pad: float = ICON_PADDING * k
		var area := inner.grow(-pad)
		var ts := tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0 and area.size.x > 0.0 and area.size.y > 0.0:
			var s: float = minf(area.size.x / ts.x, area.size.y / ts.y)
			var draw_size := ts * s
			var pos := area.position + (area.size - draw_size) * 0.5
			draw_texture_rect(tex, Rect2(pos, draw_size), false, ICON_TINT_HELD if held else ICON_TINT_IDLE)
	# 水平扫描线压在缩略图上，给整格罩一层 CRT 屏的质感。
	var pitch := maxf(2.0, SCANLINE_PITCH * k)
	var line_h := maxf(1.0, SCANLINE_HEIGHT * k)
	var line_x := inner.position.x + 1.0 * k
	var line_w := inner.size.x - 2.0 * k
	var line_y := inner.position.y + pitch * 0.5
	while line_y + line_h <= inner.end.y - 1.0 * k:
		draw_rect(Rect2(line_x, line_y, line_w, line_h), SCANLINE_COLOR, true)
		line_y += pitch
	if _font != null:
		var text := str(number)
		var num_size := maxi(10, int(round(NUMBER_SIZE * k)))
		var baseline := Vector2(
			rect.position.x + NUMBER_INSET.x * k,
			rect.position.y + NUMBER_INSET.y * k
		)
		draw_string_outline(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size,
			NUMBER_OUTLINE_SIZE, NUMBER_OUTLINE_COLOR)
		draw_string(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size,
			NUMBER_HELD_COLOR if held else NUMBER_COLOR)
