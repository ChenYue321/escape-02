extends Control
## 屏幕最左侧竖排物品栏（纯视觉，数据来自根级节点 Inventory）。
## 不画底框：整列贴着屏幕左缘，像场景里的一组刻度。图标用同一份亮度图
## 染成单色荧光剪影——待机时是压暗的绿色，正拿在手上的一格只把编号点成
## 琥珀色、剪影整体提亮，没有亮边和光晕。
## 它挂在 HUD 下、Camera Filter 之前，和场景一起吃同一层镜头滤镜。
## 整列在屏幕左侧垂直居中；槽位数随物品增加，多到放不下时自动等比缩小。

const SLOT_SIZE := 64.0
const SLOT_GAP := 10.0
const SLOT_LEFT := 0.0
const ICON_PADDING := 2.0
const EDGE_MARGIN := 24.0
## 编号：与电脑屏幕（FACILITY CONTROL）同款 VT323，深绿描边保证亮墙/暗处都读得清。
const NUMBER_FONT := "res://fonts/VT323-Regular.ttf"
const NUMBER_SIZE := 22.0
## 编号基线放在槽位左上角内侧（SLOT_SIZE=64 时的像素）。
const NUMBER_INSET := Vector2(4.0, 18.0)
const NUMBER_COLOR := Color(0.514, 0.851, 0.584, 0.96)
const NUMBER_HELD_COLOR := Color(1.0, 0.85, 0.45, 1.0)
const NUMBER_OUTLINE_COLOR := Color(0.015, 0.035, 0.02, 0.9)
const NUMBER_OUTLINE_SIZE := 3
## 图标只保留亮度信息：待机时压成低对比暗绿，手持时提亮成暖色。
## 剪影后面垫一层极淡的暗影，浅色墙面上也有轮廓，但不是底框也不是光晕。
const ICON_TINT_IDLE := Color(0.62, 0.82, 0.68, 0.62)
const ICON_TINT_HELD := Color(1.0, 0.90, 0.66, 0.98)
const ICON_SHADOW_COLOR := Color(0.015, 0.035, 0.02, 0.45)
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
			var tex := load(path) as Texture2D
			if tex == null:
				continue
			var mono := _to_phosphor_texture(tex)
			if mono != null:
				_icons[id] = mono


## 把彩色缩略图转成只剩亮度的单色图（RGB = 归一化亮度，A 保留原轮廓）。
## 只用亮度不抹掉内部细节：扫描仪的碟盘/屏幕、U 盘的标签在剪影里仍认得出。
## 绘制时再乘上待机/手持色调，所以同一份图只做一次。
func _to_phosphor_texture(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var lo := 1.0
	var hi := 0.0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a <= 0.05:
				continue
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			lo = minf(lo, lum)
			hi = maxf(hi, lum)
	var span := maxf(hi - lo, 0.001)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var shade := 0.35 + 0.65 * clampf((lum - lo) / span, 0.0, 1.0)
			img.set_pixel(x, y, Color(shade, shade, shade, c.a))
	return ImageTexture.create_from_image(img)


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
	# 大小倍率来自设置页滑条；配合 _draw_slot 里的 k 缩放，编号/图标一起缩放。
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
	var tex: Texture2D = _icons.get(id)
	if tex != null:
		var pad: float = ICON_PADDING * k
		var area := rect.grow(-pad)
		var ts := tex.get_size()
		if ts.x > 0.0 and ts.y > 0.0 and area.size.x > 0.0 and area.size.y > 0.0:
			var s: float = minf(area.size.x / ts.x, area.size.y / ts.y)
			var draw_size := ts * s
			var pos := area.position + (area.size - draw_size) * 0.5
			var shadow_off := Vector2(1.0, 1.0) * maxf(1.0, 1.2 * k)
			draw_texture_rect(tex, Rect2(pos + shadow_off, draw_size), false, ICON_SHADOW_COLOR)
			draw_texture_rect(tex, Rect2(pos, draw_size), false, ICON_TINT_HELD if held else ICON_TINT_IDLE)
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
