extends CanvasLayer

## 手持扫描仪：独立的透明 SubViewport，把模型渲染在屏幕右下角。
## 只是视觉层，不参与主世界碰撞/焦点；因此拿着它仍然能交互别的物体。

const SCANNER_SCENE := "res://Scenes/props/scanner.tscn"
## 在 STATUS = CRITICAL 的房间待满这么久，扫描仪进入红色加速状态（任何危险房间都通用）
const CRITICAL_DELAY := 5.0
const VIEW_SIZE := 512

var _player: Node
var _viewport: SubViewport
var _scanner: Node3D
var _texture_rect: TextureRect
var _base_position: Vector3
var _base_rotation: Vector3
var _time: float = 0.0
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0
## 上一次查到、写进小屏的房间
var _last_room: Node3D
var _room_timer: float = 0.0
var _critical_time: float = 0.0
## 带着扫描仪去过的房间，按 room_info.location 记录
var _visited_rooms: Dictionary = {}


func _ready() -> void:
	add_to_group("save_state")
	layer = 0
	visible = false
	add_to_group("held_scanner")
	_player = get_parent().get_node_or_null("Character")
	_build_view()


func _build_view() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "HeldViewport"
	_viewport.size = Vector2i(VIEW_SIZE, VIEW_SIZE)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	var world := Node3D.new()
	world.name = "HeldWorld"
	_viewport.add_child(world)

	_scanner = load(SCANNER_SCENE).instantiate() as Node3D
	world.add_child(_scanner)
	_scanner.position = Vector3.ZERO
	# 让半球屏所在的顶面几乎正对屏幕，只保留一点左上倾斜。
	_scanner.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
	_base_position = _scanner.position
	_base_rotation = _scanner.rotation

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.01
	cam.position = Vector3(0.0, 0.40, 0.12)
	world.add_child(cam)
	cam.look_at(Vector3(0.0, 0.022, 0.0), Vector3.UP)
	cam.current = true

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	key.light_energy = 1.6
	world.add_child(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.25, 0.20, 0.25)
	fill.light_energy = 0.35
	fill.omni_range = 1.2
	world.add_child(fill)

	_texture_rect = TextureRect.new()
	_texture_rect.name = "HeldScannerRect"
	_texture_rect.texture = _viewport.get_texture()
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture_rect.anchor_left = 1.0
	_texture_rect.anchor_top = 1.0
	_texture_rect.anchor_right = 1.0
	_texture_rect.anchor_bottom = 1.0
	_texture_rect.offset_left = -472.0
	_texture_rect.offset_top = -442.0
	_texture_rect.offset_right = -12.0
	_texture_rect.offset_bottom = 18.0
	# 整体略微向左上倾斜；只做 2D 画面旋转，3D 模型本身保持正对相机。
	_texture_rect.pivot_offset = Vector2(230.0, 230.0)
	_texture_rect.rotation = deg_to_rad(-4.0)
	_texture_rect.visible = false
	add_child(_texture_rect)


func show_scanner() -> void:
	visible = true
	_texture_rect.visible = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## 实时取玩家所在房间，房间变了就把三个属性推到小屏上（不需要按键触发）。
func _refresh_room_info() -> void:
	if _scanner == null:
		return
	var player := _player as Node3D
	if player == null or not is_instance_valid(player):
		return
	var room: Node3D = preload("res://script/room_info.gd").find_for_point(player.global_position)
	if room == _last_room:
		return
	_last_room = room
	if room != null:
		var location_name := str(room.get("location"))
		if location_name != "":
			_visited_rooms[location_name] = true
	if _scanner.has_method("set_room_info"):
		_scanner.call("set_room_info", room)


func _process(delta: float) -> void:
	if not visible or _scanner == null:
		return

	# 进入电脑界面时暂时藏起来，避免盖住屏幕上的 UI；
	# 手持状态本身保留，退出电脑界面后重新出现。
	var in_screen := false
	if _player != null and is_instance_valid(_player):
		var trance := _player.get_node_or_null("ScreenTrance")
		if trance != null:
			in_screen = bool(trance.get("_in_screen"))
	if _texture_rect != null:
		_texture_rect.visible = not in_screen
	if in_screen:
		return

	# 每 0.2 秒查一次玩家所在房间，实时刷新小屏上的信息。
	_room_timer -= delta
	if _room_timer <= 0.0:
		_room_timer = 0.2
		_refresh_room_info()

	# 危险房间计时：待满 5 秒就把扫描仪切到红色加速状态
	var room := _last_room
	var critical := room != null and str(room.get("status")).to_upper() == "CRITICAL"
	_critical_time = _critical_time + delta if critical else 0.0
	# 房间里已经裂开过（例如 Part b 墙面散开后离开又回来）：不再等 5 秒，
	# 直接开始加速 + 逐渐变红（颜色/转速仍由 scanner_display 的 ramp 平滑过去）。
	var critical_now := _critical_time >= CRITICAL_DELAY or (critical and _room_has_fractured(room))
	if _scanner != null and _scanner.has_method("set_critical"):
		_scanner.call("set_critical", critical_now)

	_time += delta

	var amp: float = 1.0
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		amp = clampf(float(settings.held_bob), 0.0, 2.0)

	# 移动时给手持物加一点上下拖动，和走路镜头错开相位，避免机械同步
	var walk_y := 0.0
	var player := _player as CharacterBody3D
	if player != null:
		var horizontal := Vector2(player.velocity.x, player.velocity.z).length()
		var move_speed := float(player.get("move_speed"))
		var speed_factor := clampf(horizontal / maxf(move_speed, 0.01), 0.0, 1.0)
		var blocked := bool(player.get("_seated")) or bool(player.get("_seat_busy")) \
			or bool(player.get("_trance")) or bool(player.get("_returning"))
		if speed_factor > 0.05 and player.is_on_floor() and not blocked:
			_walk_phase += delta * 9.0 * speed_factor
			_walk_amount = lerpf(_walk_amount, speed_factor, 1.0 - exp(-8.0 * delta))
		else:
			_walk_amount = lerpf(_walk_amount, 0.0, 1.0 - exp(-8.0 * delta))
		walk_y = sin(_walk_phase * 2.0) * 0.006 * _walk_amount
	else:
		_walk_amount = lerpf(_walk_amount, 0.0, 1.0 - exp(-8.0 * delta))

	_scanner.position = _base_position + Vector3(
		sin(_time * 1.1) * 0.0015,
		(sin(_time * 1.7) * 0.0018 + walk_y) * amp,
		0.0
	)
	_scanner.rotation = _base_rotation + Vector3(
		sin(_time * 0.8) * 0.008,
		sin(_time * 0.95) * 0.012,
		sin(_time * 0.7) * 0.006
	)


## 房间里的失重分解（墙面等裂开/散开）是否已经开始。
## 约定：分解节点叫 Room Decompose，并提供 has_fractured()；其他 CRITICAL 房间可复用。
func _room_has_fractured(room: Node3D) -> bool:
	if room == null or not is_instance_valid(room):
		return false
	var decompose := room.get_node_or_null("Room Decompose")
	if decompose == null:
		decompose = room.find_child("Room Decompose", true, false)
	if decompose == null or not decompose.has_method("has_fractured"):
		return false
	return bool(decompose.call("has_fractured"))


## 这台扫描仪是否带着去过某个房间（按 room_info.location 比对）
func has_visited(location: String) -> bool:
	return _visited_rooms.has(location)


func capture_save() -> Dictionary:
	return {"visited_rooms": _visited_rooms.keys()}


func apply_save(data: Dictionary) -> void:
	for location_name in data.get("visited_rooms", []):
		_visited_rooms[str(location_name)] = true
