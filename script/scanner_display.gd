extends Node3D

## 扫描仪小屏 + 半球雷达。
## 手持时由 held_scanner 实时把玩家所在房间推过来，三个属性直接写屏：
## LOCATION / STATUS / NO. OF ANOMALIES；第四组 PICKUP 实时提示同一房间里最近可拾取物的
## 相对方向和距离（没有目标时显示占位横线）。屏幕为容纳第四行已加高，字体大小保持不变。
## 每行文字放不下时按词换行；异常数量是自定义长文字（如 NOT APPLICABLE）放不下时退化成 N/A。
## 字体已经放大到屏幕能容纳的极限：行距比字体自身行高略紧，但字形不会互相压住。

## 雷达扫掠线完整转过一圈（2π）时发出，供手持层播放「嘀嗒」声。
## 直接跟随 _process 里按速度倍率积分出的角度，因此扫描/CRITICAL 加速时节奏自动变快。
signal sweep_revolved

const BASE_SWEEP_SPEED := 0.85
## 换房间时的“扫描”动画：1 秒内扫描线先加速到 10 倍再回到原速，结果在结束时才显示
const SCAN_DURATION := 1.0
const SCAN_PEAK_MULT := 10.0
## 扫描结束后逐字显示的总时长
const TYPE_DURATION := 0.3
## 扫描过程中左上角光标的闪烁周期（秒）
const CURSOR_BLINK := 0.4
## 危险状态的扫描线倍速与渐变时长
const CRITICAL_SPEED_MULT := 20.0
const CRITICAL_RAMP := 2.5
## 危险状态的三档红色（按信息组区分亮度，避免整屏糊成一片）
const RED_BRIGHT := Color(1.0, 0.42, 0.34)
const RED_MID := Color(1.0, 0.30, 0.22)
const RED_DIM := Color(0.92, 0.52, 0.40)
## 正常状态的文字绿
const LABEL_NORMAL := Color(0.514, 0.851, 0.584)
## 文字可用区域（屏幕局部坐标，屏幕本体是 x ∈ [-0.029, 0.029]、z ∈ [0.00775, 0.04525]）
const SCREEN_LEFT_X := -0.0285
const SCREEN_RIGHT_X := 0.0285
const SCREEN_TOP_Z := 0.00825
const SCREEN_BOTTOM_Z := 0.04475
## 行距（米）
const LINE_PITCH := 0.00645
## 四组信息之间额外留的间距
const LINE_GROUP_GAP := 0.0010
## 最多支持的行数
const MAX_LINES := 6
## 可拾取物雷达亮点：离玩家越远越靠外圈；6 m 及以上固定在最外圈。
## 亮点在雷达上的半径范围（中心 0～外缘 1）：收在外缘以内，四个方向都不会被边框/护栏挡住。
const PICKUP_RADAR_MIN_RADIUS := 0.32
const PICKUP_RADAR_MAX_RADIUS := 0.58
const PICKUP_RADAR_FULL_DISTANCE := 6.0
## 天线顶端小灯泡：玩家所在房间里有可以和电脑交互的可拾取物（如 U 盘）时，按离物品的距离
## 闪烁暖白光。距离 ≤ BULB_NEAR_DISTANCE 时闪得最快、≥ BULB_FAR_DISTANCE 时最慢，
## 中间按闪烁频率（1/周期）线性过渡。
const BULB_NEAR_PERIOD := 0.36
const BULB_FAR_PERIOD := 1.55
const BULB_NEAR_DISTANCE := 0.9
const BULB_FAR_DISTANCE := 4.5
## 每个周期里亮着的时间占比（其余时间完全熄灭，形成「闪一下」的感觉）
const BULB_ON_FRACTION := 0.34
## 最亮时的自发光强度与小灯光强（很弱的暖光，只在灯泡附近一点点）
const BULB_EMISSION_PEAK := 1.6
const BULB_LIGHT_PEAK := 0.6

@onready var _location_label: Label3D = $LocationLabel
@onready var _status_label: Label3D = $StatusLabel
@onready var _anomalies_label: Label3D = $AnomaliesLabel
@onready var _dome: MeshInstance3D = $Dome
@onready var _screen: MeshInstance3D = $DisplayScreen
@onready var _bulb: MeshInstance3D = $AntennaPivot/AntennaTip
@onready var _bulb_light: OmniLight3D = $AntennaPivot/AntennaTip/BulbLight
@onready var _bulb_halo: MeshInstance3D = $AntennaPivot/AntennaTip/BulbHalo

## 一行一个 Label3D，位置由脚本统一排（需要比字体行高更紧的行距）
var _line_labels: Array[Label3D] = []
## 每一行属于哪一组（0 位置 / 1 状态 / 2 异常数量 / 3 可拾取物），用来分配不同亮度的红
var _row_of_line := PackedInt32Array()
## 正在“扫描加载”：-1 表示空闲，否则是已进行的秒数
var _scan_time := -1.0
var _pending_room: Node3D
## 扫描结束后逐字显示
var _typing := false
var _type_time := 0.0
var _full_texts: Array[String] = []
## 扫描过程中左上角的闪烁光标
var _cursor: MeshInstance3D
var _cursor_blink := 0.0
var _critical_active := false
var _critical_t := 0.0
var _display_mat: StandardMaterial3D
var _display_mat_base := Color.WHITE
var _sweep_angle: float = 0.0
var _sweep_material: ShaderMaterial
## 天线灯泡：独立出来的灯泡材质与灯泡小灯（每个扫描仪实例各自一份，桌面那台不会跟着亮）
var _bulb_mat: StandardMaterial3D
var _bulb_halo_mat: StandardMaterial3D
var _bulb_hint_active := false
var _bulb_hint_distance := 0.0
var _bulb_phase := 0.0
var _bulb_level := 0.0
## 可拾取物相对玩家的水平方向（x = 右，y = 前），由 held_scanner 每帧传入
var _bulb_hint_direction := Vector2.ZERO
## PICKUP 组在 _line_labels 中的起始下标；-1 表示当前不在列表里（扫描清屏 / 未排行）
var _pickup_line_index := -1
## 当前已经写进标签（或待逐字显示）的 PICKUP 文案，避免每帧重复写入
var _pickup_text_cache := ""


func _ready() -> void:
	_sweep_material = _dome.material_override as ShaderMaterial if _dome != null else null
	if _screen != null and _screen.material_override is StandardMaterial3D:
		_display_mat = (_screen.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		_screen.material_override = _display_mat
		_display_mat_base = _display_mat.albedo_color
	if _bulb != null and _bulb.material_override is StandardMaterial3D:
		_bulb_mat = (_bulb.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		_bulb.material_override = _bulb_mat
	if _bulb_halo != null:
		_bulb_halo_mat = _bulb_halo.get_surface_override_material(0) as StandardMaterial3D
		if _bulb_halo_mat != null:
			_bulb_halo_mat = _bulb_halo_mat.duplicate() as StandardMaterial3D
			_bulb_halo.set_surface_override_material(0, _bulb_halo_mat)
	_apply_bulb(0.0)
	_update_pickup_radar()
	_make_cursor()
	_line_labels = [_location_label, _status_label, _anomalies_label]
	while _line_labels.size() < MAX_LINES:
		var extra := _location_label.duplicate() as Label3D
		extra.name = "Line%d" % (_line_labels.size() + 1)
		add_child(extra)
		_line_labels.append(extra)
	_show_rows(
		_wrap("LOCATION: —"),
		_wrap("STATUS: —"),
		_wrap("NO. OF ANOMALIES: —"),
		_wrap(_pickup_line_text()))


func _process(delta: float) -> void:
	# 桌面扫描仪被拿起后会隐藏；隐藏时不要继续推进共享的雷达材质。
	if not is_visible_in_tree():
		return

	# 危险状态下扫描线逐渐加速到 20 倍
	var target := 1.0 if _critical_active else 0.0
	if not is_equal_approx(_critical_t, target):
		_critical_t = move_toward(_critical_t, target, delta / CRITICAL_RAMP)
		_apply_critical()
	var scan_mult := 1.0
	if _scan_time >= 0.0:
		_scan_time += delta
		var scan_t := clampf(_scan_time / SCAN_DURATION, 0.0, 1.0)
		scan_mult = 1.0 + (SCAN_PEAK_MULT - 1.0) * sin(PI * scan_t)
		# 扫描过程中左上角光标闪烁
		_cursor_blink += delta
		if _cursor != null:
			_cursor.visible = fmod(_cursor_blink, CURSOR_BLINK) < CURSOR_BLINK * 0.5
		if _scan_time >= SCAN_DURATION:
			_scan_time = -1.0
			if _cursor != null:
				_cursor.visible = false
			_apply_room(_pending_room)

	if _typing:
		_type_time += delta
		var type_t := clampf(_type_time / TYPE_DURATION, 0.0, 1.0)
		_update_typed(type_t)
		if type_t >= 1.0:
			_typing = false
	var critical_mult := 1.0 + (CRITICAL_SPEED_MULT - 1.0) * _critical_t
	# CRITICAL 的加速/恢复过程独占速度倍率，不与换房间的扫描加速相乘：
	# 否则变红后进出 CRITICAL 房间会出现 20×10 的瞬间超速（约 200 倍）。
	# 正常（非 CRITICAL）换房间仍按 1→10→1 倍扫描。
	var speed_mult := critical_mult if _critical_active or _critical_t > 0.0 else scan_mult
	var sweep_step := delta * BASE_SWEEP_SPEED * speed_mult
	var sweep_total := _sweep_angle + sweep_step
	var revolved := int(floor(sweep_total / TAU))
	_sweep_angle = wrapf(sweep_total, 0.0, TAU)
	for _i in range(revolved):
		sweep_revolved.emit()
	if _sweep_material != null:
		_sweep_material.set_shader_parameter("sweep_angle", _sweep_angle)
	_update_bulb(delta)


## 由 held_scanner 每帧调用：active = 玩家所在房间里有「可以和电脑交互的可拾取物」，
## distance = 离最近那个物品的距离（米，从镜头算）；direction = 相对玩家视角的水平方向
## （x 正为右、y 正为前，仅 active 时有意义）。
func set_pickup_hint(active: bool, distance: float, direction: Vector2 = Vector2.ZERO) -> void:
	_bulb_hint_active = active
	_bulb_hint_distance = distance
	_bulb_hint_direction = direction
	_update_pickup_radar()
	if _scan_time >= 0.0 or _pickup_line_index < 0:
		return
	var text := _pickup_line_text()
	if text == _pickup_text_cache:
		return
	_pickup_text_cache = text
	if _typing:
		_full_texts[_pickup_line_index] = text
		_update_typed(clampf(_type_time / TYPE_DURATION, 0.0, 1.0))
	else:
		var label := _line_labels[_pickup_line_index]
		label.text = text
		label.visible = true


## PICKUP 行：没有目标时显示占位横线；有目标时写相对方向 + 距离（米，一位小数）。
func _pickup_line_text() -> String:
	if not _bulb_hint_active:
		return "PICKUP: —"
	var word := _pickup_direction_word(_bulb_hint_direction)
	if word == "":
		return "PICKUP: %.1fM" % _bulb_hint_distance
	return "PICKUP: %s %.1fM" % [word, _bulb_hint_distance]


## 把 (x=右, y=前) 方向归到四个方位词之一；正前方 0，顺时针为正。
func _pickup_direction_word(direction: Vector2) -> String:
	if direction.length_squared() < 0.000001:
		return ""
	var bearing := atan2(direction.x, direction.y)
	var abs_bearing := absf(bearing)
	if abs_bearing <= PI * 0.25:
		return "AHEAD"
	if abs_bearing >= PI * 0.75:
		return "BEHIND"
	return "RIGHT" if bearing > 0.0 else "LEFT"


## 把可拾取物的方向、距离和闪烁强度写进雷达材质。
## 雷达局部坐标 +x 是屏幕右侧、+z 是屏幕下方（玩家背后），所以 (右, 前) 映射为局部 (x, -y)。
func _update_pickup_radar() -> void:
	if _sweep_material == null:
		return
	_sweep_material.set_shader_parameter("pickup_active", 1.0 if _bulb_hint_active else 0.0)
	if not _bulb_hint_active:
		return
	var dir := _bulb_hint_direction
	if dir.length_squared() < 0.000001:
		dir = Vector2(0.0, 1.0)
	else:
		dir = dir.normalized()
	_sweep_material.set_shader_parameter("pickup_angle", atan2(-dir.y, dir.x))
	var t := clampf(_bulb_hint_distance / PICKUP_RADAR_FULL_DISTANCE, 0.0, 1.0)
	_sweep_material.set_shader_parameter(
		"pickup_radius", lerpf(PICKUP_RADAR_MIN_RADIUS, PICKUP_RADAR_MAX_RADIUS, t))


## 天线顶端灯泡：离物品越近闪得越快；没有目标时很快熄灭。
func _update_bulb(delta: float) -> void:
	if _bulb_hint_active:
		var span := maxf(BULB_FAR_DISTANCE - BULB_NEAR_DISTANCE, 0.001)
		var t := clampf((BULB_FAR_DISTANCE - _bulb_hint_distance) / span, 0.0, 1.0)
		var freq := lerpf(1.0 / BULB_FAR_PERIOD, 1.0 / BULB_NEAR_PERIOD, t)
		_bulb_phase = fposmod(_bulb_phase + delta * freq, 1.0)
		_bulb_level = _bulb_pulse(_bulb_phase)
	else:
		_bulb_phase = 0.0
		_bulb_level = move_toward(_bulb_level, 0.0, delta * 8.0)
	_apply_bulb(_bulb_level)


## 一个周期里的一段平滑脉冲（0 → 1 → 0），其余时间熄灭。
func _bulb_pulse(phase: float) -> float:
	if phase >= BULB_ON_FRACTION:
		return 0.0
	var p := phase / BULB_ON_FRACTION
	return sin(PI * p) * sin(PI * p)


func _apply_bulb(level: float) -> void:
	if _sweep_material != null:
		_sweep_material.set_shader_parameter("pickup_strength", clampf(level, 0.0, 1.0))
	if _bulb_mat != null:
		_bulb_mat.emission_energy_multiplier = BULB_EMISSION_PEAK * level
	if _bulb_light != null:
		_bulb_light.light_energy = BULB_LIGHT_PEAK * level
		_bulb_light.visible = level > 0.004
	if _bulb_halo != null:
		_bulb_halo.visible = level > 0.004
		if _bulb_halo_mat != null:
			_bulb_halo_mat.albedo_color = Color(1.0, 1.0, 1.0, clampf(level, 0.0, 1.0))


## 把房间属性实时写到小屏上；房间变化时由 held_scanner 调用。
func set_room_info(room: Node3D) -> void:
	# 进入新房间：先清空矩形屏，扫描动画结束后再逐字显示
	_typing = false
	_pending_room = room
	_scan_time = 0.0
	_clear_display()


## 把房间属性立刻写到小屏上（不经过扫描动画）
func _apply_room(room: Node3D) -> void:
	if room == null:
		_show_rows(
			_wrap("LOCATION: UNKNOWN"),
			_wrap("STATUS: —"),
			_wrap("NO. OF ANOMALIES: —"),
			_wrap(_pickup_line_text()))
		return
	var location := _wrap_location("LOCATION:", str(room.get("location")).to_upper())
	var status := _wrap("STATUS: " + str(room.get("status")).to_upper())
	var anomalies := PackedStringArray()
	anomalies.append(_anomalies_line(room))
	_show_rows(location, status, anomalies, _wrap(_pickup_line_text()))


func _anomalies_line(room: Node3D) -> String:
	var custom := str(room.get("anomalies_text")).strip_edges()
	var value := custom if custom != "" else str(int(room.get("anomalies")))
	var line := "NO. OF ANOMALIES: " + value
	# 自定义长文字放不下时退化成 N/A
	if custom != "" and _text_width_px(line) > _max_width_px():
		line = "NO. OF ANOMALIES: N/A"
	return line


func _show_rows(location_rows: PackedStringArray, status_rows: PackedStringArray, anomalies_rows: PackedStringArray, pickup_rows: PackedStringArray) -> void:
	var rows := [location_rows, status_rows, anomalies_rows, pickup_rows]
	var lines := PackedStringArray()
	var zs := PackedFloat32Array()
	_row_of_line.clear()
	_pickup_line_index = -1

	var total := _line_height() + LINE_PITCH * float(_line_count(rows) - 1) + LINE_GROUP_GAP * float(rows.size() - 1)
	var z := SCREEN_TOP_Z + maxf(0.0, (SCREEN_BOTTOM_Z - SCREEN_TOP_Z - total) * 0.5)
	for row_index in rows.size():
		for text in rows[row_index]:
			if row_index == rows.size() - 1:
				_pickup_line_index = lines.size()
			lines.append(text)
			zs.append(z)
			_row_of_line.append(row_index)
			z += LINE_PITCH
		z += LINE_GROUP_GAP
	_pickup_text_cache = pickup_rows[0] if pickup_rows.size() > 0 else ""

	_full_texts.clear()
	for i in _line_labels.size():
		var label := _line_labels[i]
		if i < lines.size():
			label.text = ""
			label.position = Vector3(SCREEN_LEFT_X, label.position.y, zs[i])
			label.visible = false
			_full_texts.append(lines[i])
		else:
			label.visible = false
			_full_texts.append("")
	_typing = true
	_type_time = 0.0


func _line_count(rows: Array) -> int:
	var total := 0
	for row in rows:
		total += (row as PackedStringArray).size()
	return total


func _line_height() -> float:
	return _location_label.font.get_height(_location_label.font_size) * _location_label.pixel_size


func _text_width_px(text: String) -> float:
	return _location_label.font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, _location_label.font_size).x


func _text_width_world(text: String) -> float:
	return _text_width_px(text) * _location_label.pixel_size * _location_label.scale.x


func _max_width_px() -> float:
	var scale_x := _location_label.scale.x
	if scale_x <= 0.0:
		scale_x = 1.0
	return (SCREEN_RIGHT_X - SCREEN_LEFT_X) / (_location_label.pixel_size * scale_x)


## 位置行：优先整行显示；换行时先把 "LOCATION:" 和完整名字分成两行；
## 名字本身一行也放不下时，才退回普通的按词换行（最多两行）。
func _wrap_location(prefix: String, name: String) -> PackedStringArray:
	var one_line := prefix + " " + name
	var result := PackedStringArray()
	if _text_width_px(one_line) <= _max_width_px():
		result.append(one_line)
		return result
	if _text_width_px(name) <= _max_width_px():
		result.append(prefix)
		result.append(name)
		return result
	return _wrap(one_line)


## 按词换行；每一行都不会超过屏幕可用宽度。
func _wrap(text: String) -> PackedStringArray:
	var max_px := _max_width_px()
	var lines := PackedStringArray()
	var current := ""
	for word in text.split(" ", false):
		var candidate := word if current.is_empty() else current + " " + word
		if not current.is_empty() and _text_width_px(candidate) > max_px:
			lines.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty():
		lines.append(current)
	if lines.is_empty():
		lines.append("")
	return lines


## 危险状态（房间 STATUS 为 CRITICAL 且玩家待够时间）：扫描线逐渐加速到 20 倍，屏幕整体转红。
func set_critical(active: bool) -> void:
	_critical_active = active


func _apply_critical() -> void:
	if _sweep_material != null:
		_sweep_material.set_shader_parameter("critical", _critical_t)
	if _display_mat != null:
		# 屏幕底色压暗，保证红色文字（比底色更亮）清晰可辨
		var red := Color(0.11, 0.012, 0.012)
		_display_mat.albedo_color = _display_mat_base.lerp(red, _critical_t)
		_display_mat.emission_enabled = _critical_t > 0.01
		_display_mat.emission = Color(0.75, 0.08, 0.05)
		_display_mat.emission_energy_multiplier = 0.35 * _critical_t
	if _cursor != null and _cursor.material_override is StandardMaterial3D:
		var cursor_mat := _cursor.material_override as StandardMaterial3D
		var cursor_color := LABEL_NORMAL.lerp(RED_BRIGHT, _critical_t)
		cursor_mat.albedo_color = cursor_color
		cursor_mat.emission = cursor_color
	var reds := [RED_BRIGHT, RED_MID, RED_DIM]
	for i in _line_labels.size():
		var row := 0
		if i < _row_of_line.size():
			row = _row_of_line[i]
		_line_labels[i].modulate = LABEL_NORMAL.lerp(reds[clampi(row, 0, 2)], _critical_t)


## 扫描加载时清空小屏文字
func _clear_display() -> void:
	_pickup_line_index = -1
	for label in _line_labels:
		label.text = ""
		label.visible = false


## 扫描过程中显示在矩形屏左上角的闪烁光标
func _make_cursor() -> void:
	_cursor = MeshInstance3D.new()
	_cursor.name = "ScanCursor"
	var box := BoxMesh.new()
	box.size = Vector3(0.0018, 0.0005, 0.0048)
	_cursor.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = LABEL_NORMAL
	mat.emission_enabled = true
	mat.emission = LABEL_NORMAL
	mat.emission_energy_multiplier = 1.6
	_cursor.material_override = mat
	_cursor.position = Vector3(SCREEN_LEFT_X + 0.0038, 0.0273, SCREEN_TOP_Z + 0.0047)
	_cursor.visible = false
	add_child(_cursor)


## 打字机：按总字符数在 TYPE_DURATION 内逐字显示
func _update_typed(progress: float) -> void:
	var total := 0
	for text in _full_texts:
		total += text.length()
	var budget := int(round(float(total) * progress))
	var consumed := 0
	for i in range(_line_labels.size()):
		var full: String = _full_texts[i] if i < _full_texts.size() else ""
		var shown := clampi(budget - consumed, 0, full.length())
		_line_labels[i].text = full.substr(0, shown)
		_line_labels[i].visible = shown > 0
		consumed += full.length()
