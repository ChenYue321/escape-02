extends Node

const SceneNodes := preload("res://script/scene_nodes.gd")

## 坐在凳子上，对着电脑按 E：
## 相机推近到"能看见整台显示器"的距离，2D 雪花 / CRT 通过 SubViewport
## 贴在显示器屏幕上；不再切换场景。站立时交互层关闭，电脑不可选。
## 按住 Shift 原地倒放：CRT 断电 → 雪花回来 → 相机退回坐姿 → 起身。

const PUSH_SECONDS := 2.8
const RETURN_SECONDS := 1.6
const HINT_SECONDS := 5.0
const RETURN_HOLD := 0.35
const UI_SCENE := "res://Scenes/screen_void.tscn"
## 和 3D 显示器屏幕的 0.31 × 0.225 m 一致；也方便 2D UI 按固定分辨率排版
const UI_VIEWPORT_SIZE := Vector2i(1152, 836)

## 推近后，显示器屏幕占画面高度的比例。
## 0.85 = 屏幕占八成五高，显示器边框和一点房间边缘仍然看得见。
@export_range(0.3, 1.0, 0.05) var close_up_screen_height: float = 0.85

var _player: CharacterBody3D
var _world: Node
var _player_cam: Camera3D
var _screen: MeshInstance3D
var _interact_body: StaticBody3D
var _build_cam: Camera3D

## 显示器屏幕上的 2D 内容：固定 1152×836 的 SubViewport
var _ui_viewport: SubViewport
var _ui_scene: Control
var _facility_ui: Control
var _ui_material: ShaderMaterial
## 显示器原本的无信号雪花材质
var _static_material: Material

var _return_hold: float = 0.0
var _started: bool = false
var _returning: bool = false
## 是否已经进入屏幕内容（可以按 Shift 退出）
var _in_screen: bool = false
## 聚焦 HUD 是否可见：推镜一开始就 false，退出动画完全结束才 true。
## 准星、交互提示、物品栏、手持物（扫描仪 / U 盘）都看这个值，保证同时隐藏/显现。
var _focus_hud_visible: bool = true
## 坐下时玩家相机的位姿，退出时回到这里
var _seat_cam_xf: Transform3D


func _ready() -> void:
	# 子节点的 _ready 先于 Character 的 _ready，等一帧再拿相机
	_setup.call_deferred()


func _setup() -> void:
	_player = get_parent() as CharacterBody3D
	if _player == null:
		return

	_world = _player.get_parent()
	_screen = SceneNodes.find(_world, SceneNodes.SCREEN) as MeshInstance3D
	if _screen == null:
		return

	_player_cam = _player.get_camera()
	if _player_cam == null:
		return

	_build_interact_body()
	_setup_screen_ui()


## 在显示器屏幕上挂一个固定分辨率的 2D 内容
func _setup_screen_ui() -> void:
	_static_material = _screen.material_override

	_ui_viewport = SubViewport.new()
	_ui_viewport.name = "ScreenUIViewport"
	_ui_viewport.size = UI_VIEWPORT_SIZE
	_ui_viewport.disable_3d = true
	_ui_viewport.transparent_bg = false
	# 平时不用渲染；进入屏幕前再打开，省掉待机时的 2D 开销
	_ui_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_screen.add_child(_ui_viewport)

	_ui_scene = load(UI_SCENE).instantiate() as Control
	_ui_viewport.add_child(_ui_scene)
	_facility_ui = _ui_scene.get_node_or_null("FacilityUI") as Control

	var noise := SceneNodes.find(_world, SceneNodes.STATIC_NOISE) as AudioStreamPlayer3D
	if noise != null and _ui_scene.has_method("bind_static_noise"):
		_ui_scene.call("bind_static_noise", noise)

	_ui_material = ShaderMaterial.new()
	_ui_material.shader = load("res://shaders/screen_ui.gdshader")
	_ui_material.set_shader_parameter("screen_tex", _ui_viewport.get_texture())


## 电脑的交互碰撞：坐在凳子上且不在过场里时打开 layer 2；
## 站着、正在坐下/起身或已经在屏幕里时 layer 0，准星不会选中它。
func _build_interact_body() -> void:
	var box := BoxShape3D.new()
	box.size = _screen.get_aabb().size

	var shape := CollisionShape3D.new()
	shape.shape = box

	var body := StaticBody3D.new()
	body.name = "ComputerInteractBody"
	body.collision_layer = 0
	body.collision_mask = 0
	body.set_script(load("res://script/computer_interact.gd"))
	body.set("trance", self)
	body.add_child(shape)
	_world.add_child(body)

	var center: Vector3 = _screen.global_transform * _screen.get_aabb().get_center()
	var normal := _screen.global_transform.basis.z.normalized()
	if normal.dot(_player_cam.global_position - center) < 0.0:
		normal = -normal
	# 放在显示器碰撞盒前面一点，避免射线先撞到机箱/显示器的 layer 1 碰撞。
	body.global_transform = Transform3D(_screen.global_transform.basis, center + normal * 0.03)
	_interact_body = body


func _physics_process(_delta: float) -> void:
	if _interact_body == null or _player == null:
		return
	var can_use: bool = _player.is_seated() and not _player.is_seat_busy() \
		and not _started and not _returning and not _in_screen \
		and not _player._is_frozen()
	_interact_body.collision_layer = 2 if can_use else 0


## 坐着时按 E：电脑交互碰撞体调用这里，直接进入贴近屏幕的过场。
func begin_screen() -> void:
	if _started or _returning or _in_screen:
		return
	if _player == null or not _player.is_seated() or _player.is_seat_busy():
		return
	if _player._is_frozen():
		return
	_started = true
	_play()


## 进入屏幕内容后，Shift 是"退出"，不是蹲下
## 当前绑定下的离开提示；crouch 键改了以后提示跟着变
func _hint_text() -> String:
	var settings := get_node_or_null("/root/Settings")
	var key := "Shift"
	if settings != null and settings.has_method("action_label"):
		key = str(settings.call("action_label", "crouch"))
	return "Hold [%s] to leave the computer" % key


func _process(delta: float) -> void:
	if not _in_screen or _returning:
		return

	_keep_screen_pointer()

	# SYNC 动画播放期间不能离开电脑界面；其它按钮仍然可点
	if Input.is_action_pressed("crouch") and not _facility_busy():
		_return_hold += delta
		if _return_hold >= RETURN_HOLD:
			_return_hold = 0.0
			_return_from_screen()
	else:
		_return_hold = 0.0


func _facility_busy() -> bool:
	if _facility_ui == null:
		return false
	if not _facility_ui.has_method("is_syncing"):
		return false
	return bool(_facility_ui.call("is_syncing"))


## 鼠标事件在主窗口上发生，但页面在 SubViewport 里：
## 这里把鼠标位置投到显示器平面，再换算成页面 UV 交给 FacilityUI。
func _input(event: InputEvent) -> void:
	if not _in_screen or _facility_ui == null or get_tree().paused:
		return
	if not event is InputEventMouseButton:
		return
	var button := event as InputEventMouseButton
	if button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		# 松开左键：结束滚动条滑块拖动（位置在显示器外时传 null，松开后仍会吸附到整行）
		_facility_ui.call("handle_pointer_up", _screen_uv_from_position(button.position))
		return
	if not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP \
			or button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		var wheel_uv = _screen_uv_from_position(button.position)
		if wheel_uv == null:
			return
		_facility_ui.call(
			"scroll_executables", -1.0 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
		)
		get_viewport().set_input_as_handled()
		return
	if button.button_index != MOUSE_BUTTON_LEFT:
		return
	var uv = _screen_uv_from_position(button.position)
	if uv == null:
		return
	_facility_ui.call("handle_click", uv, button.double_click)
	get_viewport().set_input_as_handled()


## 屏幕里鼠标必须保持可见；同时每帧刷新悬停卡片
func _keep_screen_pointer() -> void:
	if _facility_ui == null or _screen == null or _player_cam == null:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_facility_ui.call("set_pointer", _screen_uv_from_mouse())


## 鼠标射线与显示器屏幕平面的交点 -> 屏幕 UV（0..1）
func _screen_uv_from_mouse():
	return _screen_uv_from_position(get_viewport().get_mouse_position())


## 便于测试/复用的版本：传入视口坐标，不直接读系统鼠标
func _screen_uv_from_position(mouse: Vector2):
	if _screen == null:
		return null
	# 推镜后真正渲染的是 TranceCamera，而不是玩家原相机
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		cam = _player_cam
	if cam == null:
		return null
	var origin := cam.project_ray_origin(mouse)
	var direction := cam.project_ray_normal(mouse)
	var aabb := _screen.get_aabb()
	var center: Vector3 = _screen.global_transform * aabb.get_center()
	var normal := _screen.global_transform.basis.z.normalized()
	if normal.dot(cam.global_position - center) < 0.0:
		normal = -normal
	# 界面贴在盒子的正面，而不是盒子中心。用中心平面做鼠标映射时，
	# 透视会让命中位置和可见位置错开，左侧的小三角就会显得偏右。
	var face_center := center + normal * (aabb.size.z * 0.5)
	var plane := Plane(normal, normal.dot(face_center))
	var hit = plane.intersects_ray(origin, direction)
	if hit == null:
		return null

	var local: Vector3 = _screen.to_local(hit as Vector3)
	var u := (local.x - aabb.position.x) / aabb.size.x
	var v := 1.0 - (local.y - aabb.position.y) / aabb.size.y
	if u < 0.0 or u > 1.0 or v < 0.0 or v > 1.0:
		return null
	return Vector2(u, v)


func _play() -> void:
	# 先在主场景里落一份存档：之后在屏幕内容里退出，也有 CONTINUE 可回
	var save := get_node_or_null("/root/SaveGame")
	if save != null:
		save.save_from(_world)

	# 记下坐姿相机，退出时回到这里
	_seat_cam_xf = _player_cam.global_transform

	_player.begin_trance()

	# 保留 HUD 的 Subtitle（离开提示要用），只藏准星和交互提示；
	# 屏幕页面占了画面大部分，字幕往下让一截，别压住 NODE STATUS
	_set_focus_hud_visible(false)
	_set_hud_subtitle_lower(true)

	# 推进/退出期间不允许暂停，避免把相机补间冻在半路
	_set_pause_enabled(false)

	# SubViewport 在推镜期间就先渲染雪花，切到屏幕材质时不会闪一帧黑
	_ui_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	await _push_camera()

	# 屏幕已经放大到贴近的位置，先把鼠标还给玩家
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_show_screen_ui()
	if _ui_scene != null:
		await _ui_scene.play_intro()

	# 屏幕内容稳定后：允许暂停，显示和起身提示同一套 HUD 字幕
	_in_screen = true
	_set_pause_enabled(true)
	_player.flash_subtitle(_hint_text(), HINT_SECONDS)


## 相机推近到"贴近显示器"的距离；不占满整个窗口
func _push_camera() -> void:
	if _player_cam == null or _screen == null:
		return

	var center: Vector3 = _screen.global_transform * _screen.get_aabb().get_center()
	var normal := _screen.global_transform.basis.z.normalized()
	if normal.dot(_player_cam.global_position - center) < 0.0:
		normal = -normal

	var target := center + normal * _screen_close_distance()
	var target_xf := Transform3D(Basis(), target).looking_at(center, Vector3.UP)

	if _build_cam == null:
		_build_cam = Camera3D.new()
		_build_cam.name = "TranceCamera"
		_build_cam.fov = _player_cam.fov
		_build_cam.near = 0.02
		_world.add_child(_build_cam)

	_build_cam.global_transform = _player_cam.global_transform
	_build_cam.current = true
	var start: Transform3D = _build_cam.global_transform

	var t := create_tween()
	t.tween_method(_apply_camera.bind(_build_cam, start, target_xf), 0.0, 1.0, PUSH_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	await t.finished


func _apply_camera(v: float, cam: Camera3D, from_xf: Transform3D, to_xf: Transform3D) -> void:
	cam.global_transform = from_xf.interpolate_with(to_xf, v)


## 相机停在屏幕高度占画面 close_up_screen_height 的位置。
## 用屏幕的世界尺寸（含父节点缩放）和当前 FOV 算，窗口比例变化也能保持构图。
func _screen_close_distance() -> float:
	if _screen == null or _player_cam == null or _player == null:
		return 0.19

	var xf: Transform3D = _screen.global_transform
	var screen_size: Vector3 = _screen.get_aabb().size
	var screen_h := absf(screen_size.y) * xf.basis.y.length()
	var half_fov := deg_to_rad(_player_cam.fov * 0.5)
	var fraction := clampf(close_up_screen_height, 0.3, 1.0)
	var face_distance := screen_h / (2.0 * tan(half_fov) * fraction)
	var depth := absf(screen_size.z) * xf.basis.z.length()
	return face_distance + depth * 0.5


func _show_screen_ui() -> void:
	if _ui_material == null:
		return
	_screen.material_override = _ui_material
	_ui_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _hide_screen_ui() -> void:
	if _static_material != null:
		_screen.material_override = _static_material
	_ui_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## 屏幕内容里按 Shift：倒放 UI，再原地退回坐姿
func _return_from_screen() -> void:
	if not _in_screen or _returning:
		return
	_in_screen = false
	_returning = true
	_return_hold = 0.0
	_player.clear_subtitle()
	_set_pause_enabled(false)

	if _ui_scene != null:
		await _ui_scene.play_outro()
	_hide_screen_ui()

	_player.begin_return()

	if _build_cam == null:
		_build_cam = Camera3D.new()
		_build_cam.name = "TranceCamera"
		_build_cam.fov = _player_cam.fov
		_build_cam.near = 0.02
		_world.add_child(_build_cam)
	_build_cam.current = true
	var start_xf: Transform3D = _build_cam.global_transform

	var t := create_tween()
	t.tween_method(_apply_camera.bind(_build_cam, start_xf, _seat_cam_xf), 0.0, 1.0, RETURN_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await t.finished

	_player_cam.current = true
	await get_tree().create_timer(0.15).timeout
	_player.stand_up()
	await get_tree().create_timer(0.45).timeout

	_returning = false
	_started = false
	_in_screen = false
	_return_hold = 0.0

	_set_focus_hud_visible(true)
	_set_hud_subtitle_lower(false)
	_set_pause_enabled(true)
	_player.end_return()


func _set_hud_subtitle_lower(lower: bool) -> void:
	var hud := SceneNodes.find(_world, SceneNodes.HUD)
	if hud != null and hud.has_method("set_subtitle_lower"):
		hud.set_subtitle_lower(lower)


func _set_focus_hud_visible(visible_now: bool) -> void:
	_focus_hud_visible = visible_now
	var crosshair := SceneNodes.find(_world, SceneNodes.CROSSHAIR) as Control
	var prompt := SceneNodes.find(_world, SceneNodes.PROMPT) as Control
	if crosshair != null:
		crosshair.visible = visible_now
	if prompt != null:
		prompt.visible = visible_now
	# 物品栏也属于聚焦 HUD：凑近屏幕看终端时一并藏起来，退出后恢复。
	var bar := SceneNodes.find(_world, SceneNodes.INVENTORY_BAR, false)
	if bar != null and bar.has_method("set_hud_allowed"):
		bar.call("set_hud_allowed", visible_now)

func _set_pause_enabled(enabled: bool) -> void:
	var pause := SceneNodes.find(_world, SceneNodes.PAUSE_MENU)
	if pause != null:
		pause.process_mode = Node.PROCESS_MODE_ALWAYS if enabled else Node.PROCESS_MODE_DISABLED


## 兼容旧的跨场景返回（旧存档从 screen_void 回来时由 WorldState 调用）。
## 新流程不会再走这里；保留它只是不让旧存档崩掉。
func begin_return() -> void:
	if _player == null or _player_cam == null or _screen == null:
		return
	if _returning:
		return

	_returning = true
	_started = true
	_in_screen = false

	_player.begin_return()

	var stool := SceneNodes.find(_world, SceneNodes.STOOL) as Node3D
	if stool != null:
		var eye_height := 1.1
		var value: Variant = stool.get("seat_eye_height")
		if value != null:
			eye_height = float(value)
		_player.enter_seated_for_return(stool, eye_height)

	_set_focus_hud_visible(false)
	_set_hud_subtitle_lower(true)
	_player.clear_subtitle()
	_set_pause_enabled(false)

	var center: Vector3 = _screen.global_transform * _screen.get_aabb().get_center()
	var normal := _screen.global_transform.basis.z.normalized()
	if normal.dot(_player_cam.global_position - center) < 0.0:
		normal = -normal
	var start := center + normal * _screen_close_distance()
	var start_xf := Transform3D(Basis(), start).looking_at(center, Vector3.UP)
	var seat_xf: Transform3D = _player_cam.global_transform

	if _build_cam == null:
		_build_cam = Camera3D.new()
		_build_cam.name = "TranceCamera"
		_build_cam.fov = _player_cam.fov
		_build_cam.near = 0.02
		_world.add_child(_build_cam)

	_build_cam.global_transform = start_xf
	_build_cam.current = true

	var t := create_tween()
	t.tween_method(_apply_camera.bind(_build_cam, start_xf, seat_xf), 0.0, 1.0, PUSH_SECONDS) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await t.finished

	_player_cam.current = true
	await get_tree().create_timer(0.15).timeout
	_player.stand_up()
	await get_tree().create_timer(0.45).timeout

	_returning = false
	_started = false
	_set_focus_hud_visible(true)
	_set_hud_subtitle_lower(false)
	_set_pause_enabled(true)
	_player.end_return()
