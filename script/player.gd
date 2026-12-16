extends CharacterBody3D

## 第一人称角色控制器。
## 挂在 Character 节点上（类型为 CharacterBody3D），Camera3D 作为它的子节点。
## 水平键位：WASD 前左后右；空格跳跃；移动鼠标转动视角；ESC 释放鼠标，点击重新捕获。

@export_group("移动")
## 水平移动速度，米/秒
@export var move_speed: float = 4.0
## 跳跃高度，米。内部按重力反推初速度，所以改重力后跳起高度仍保持不变。
@export var jump_height: float = 0.5

@export_group("彩蛋房间")
## 第二次坠落时把玩家送进去的房间
@export var easter_egg_scene: PackedScene
## 把彩蛋房间放到离主场景很远的地方，避免两套几何重叠
@export var easter_egg_offset: Vector3 = Vector3(2000, 0, 0)
## 在彩蛋房间里待多久自动送回（0 = 不自动返回，只能按按钮出来）
@export var easter_egg_duration: float = 0.0
## 进入彩蛋房间时播放的旁白
@export var easter_egg_voice: AudioStream
## 它的字幕时间轴
@export var easter_egg_cues: String = "res://audio/voice/easter_01.json"

@export_group("下蹲")
## 蹲下时胶囊体的高度（站立时取场景里的原值）
@export var crouch_height: float = 1.15
## 蹲下时的眼高
@export var crouch_eye_height: float = 0.95
## 蹲下时的移动速度倍率
@export var crouch_speed_scale: float = 0.45
## 视点升降的跟随速度，越大越跟手
@export var crouch_lerp_speed: float = 14.0

@export_group("掉出世界")
## 低于这个高度就判定为掉出去了
@export var fall_threshold: float = -8.0
## 没有旁白的那几次坠落，等多久复位
@export var respawn_delay: float = 4.0
## 坠落旁白：按"第几次掉下去"依次取用，超出后一直用最后一条
@export var fall_voices: Array[AudioStream] = []
## 每条旁白对应的字幕时间轴（JSON），与 fall_voices 一一对应
@export var fall_cue_paths: PackedStringArray = []

@export_group("视角")
## 鼠标灵敏度，弧度/像素
@export var mouse_sensitivity: float = 0.0025
## 俯仰角上限，度。防止视角翻过头顶
@export var pitch_limit: float = 89.0

@export_group("交互瞄准")
## 允许的瞄准偏差（度）。以视线中心为轴，在这个圆锥里找可交互物，
## 所以不用把中心精确压在门把手上；设成 0 就退化成一条细射线。
@export_range(0.0, 8.0, 0.1) var aim_assist_degrees: float = 2.2
## 锥形内的采样密度：5 = 5×5 个方向，越密越不容易漏掉细小的开关。
## 必须是奇数，保证正中有一条射线。
@export_range(1, 9, 2) var aim_sample_steps: int = 5
## 已经锁定的目标比新目标近多少度以内时保持不变，避免两个相邻物体来回跳
@export_range(0.0, 3.0, 0.1) var aim_hysteresis_degrees: float = 0.5
## 目标离开中心后还能保持焦点的秒数，避免手一抖提示就闪掉
@export_range(0.0, 1.0, 0.01) var focus_grace: float = 0.15
## 交互判定距离（米）
@export var interact_distance: float = 2.5

## 视线焦点变化时发出，target 为 null 表示失去目标
signal focus_changed(target: Node)

## 掉出世界（门外没有地面）时发出，方便以后接旁白、字幕或成就
signal fell_out_of_world
signal easter_voice_started

## 从虚空被送回出生点之后发出（门会在这时复位）
signal respawned

## 旁白字幕变化，空字符串表示收起。由 HUD 监听并显示
signal subtitle_changed(text: String)

## 交互提示文字变化（默认 [E]，坐着看凳子时是 [Shift]）
signal prompt_text_changed(text: String)

@onready var _camera: Camera3D = $SwayPivot/Camera3D
@onready var _sway_pivot: Node3D = $SwayPivot
@onready var _collision: CollisionShape3D = $CollisionShape3D
## 全屏转场（autoload），开场睁眼期间要锁住视角
@onready var _screen_fade: CanvasLayer = get_node_or_null("/root/ScreenFade")

## 当前视线焦点的可交互物体（实现 interact() 方法的碰撞体）
var _focus: Node = null
## 焦点落在物体表面上的世界坐标：HUD 用它把标记和提示贴到物体上
var _focus_point: Vector3 = Vector3.ZERO
## 还有多久彻底丢掉焦点（秒）。离开中心后留一点缓冲，防止提示抖动
var _focus_grace_left: float = 0.0

## 出生点与出生朝向，掉出世界时用来复位
var _spawn_position: Vector3
var _spawn_rotation_y: float = 0.0
## 是否已经触发过掉落（避免每帧重复触发）
var _falling: bool = false
## 掉下去过几次，用来决定播哪一条旁白
var _fall_count: int = 0
## 运行过的可执行文件名（用于改变掉入虚空时的彩蛋规则）
var _executed_executables: Dictionary = {}
## 彩蛋房间的实例 / 当前是否在里面
var _easter_egg: Node3D = null
var _in_easter_egg: bool = false

## 站立时的胶囊高度 / 眼高，下蹲结束后要还原
var _stand_capsule_height: float = 1.8
var _stand_eye_height: float = 1.6
var _crouching: bool = false

## 是否坐在凳子上
var _seated: bool = false
## 屏幕吞没的过场：锁住视角和移动，由 ScreenTrance 接管相机
var _trance: bool = false
## 走路时的镜头晃动相位 / 当前幅度（由 Settings.camera_sway 缩放）
var _sway_phase: float = 0.0
var _sway_amount: float = 0.0
## 正在从 2D 黑屏倒放回来：仍然锁输入，但允许视点高度跟着起身变化
var _returning: bool = false
## 坐着时的相机高度（相对脚底）
var _seated_eye_height: float = 1.1
## 坐下前的位置与朝向，起身时还原
var _saved_position: Vector3
var _saved_rotation_y: float = 0.0
## Shift 既是蹲下又是起身：起身那一下要"吃掉"，松开前不触发蹲下
var _suppress_crouch_until_release: bool = false
## 坐着的那个交互体，用来判断提示文字
var _seat: Node3D = null
## 坐下/起身的位姿补间是否还在跑
var _seat_busy: bool = false
var _seat_tween: Tween = null
## 上一次发出的提示文字，避免每帧重复发信号
var _prompt_text: String = "[E]"

## 坐上凳子后弹出的起身提示
## 当前屏幕上的字幕，用来判断能不能安全清掉
var _current_subtitle: String = ""

## 从项目设置读取重力，不写死 9.8，改物理设置后这里自动跟随
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


func _ready() -> void:
	_spawn_position = global_position
	_spawn_rotation_y = rotation.y
	# 每个角色一份自己的胶囊，避免运行时改高度影响到别的实例
	_collision.shape = _collision.shape.duplicate()
	_stand_capsule_height = (_collision.shape as CapsuleShape3D).height
	_stand_eye_height = _camera.position.y
	_camera.current = true

	# 从设置里读显示相关的项（菜单里改的在这里生效）
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		_camera.fov = settings.fov
		settings.apply_exposure(get_parent())

	# 从黑屏倒放回来时，相机和鼠标由 ScreenTrance 接手，不再播入场睁眼
	var save := get_node_or_null("/root/SaveGame")
	var returning: bool = save != null and save.has_pending_return()
	if not returning:
		_capture_mouse()

		# 进场睁眼（菜单转场已经把屏幕压黑了）
		var fade := get_node_or_null("/root/ScreenFade")
		if fade != null:
			fade.fade_from_black(1.2)


## 转场（睁眼/闭眼）期间"啥都干不了"：不移动、不交互、不转视角
func _is_frozen() -> bool:
	return _screen_fade != null and _screen_fade.is_busy()


func _unhandled_input(event: InputEvent) -> void:
	if _is_frozen():
		# 只保留 ESC 放光标，免得黑屏时被困住
		if event.is_action_pressed("ui_cancel"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return

	if _trance:
		return

	if event is InputEventMouseMotion:
		_look(event as InputEventMouseMotion)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		_capture_mouse()
	elif _seated and event.is_action_pressed("crouch"):
		# 坐着时 Shift 是"起身"，不是"蹲下"
		stand_up()
		_suppress_crouch_until_release = true
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event is InputEventKey:
		# 物品栏：1..n = 手拿对应槽位，0 = 空手（没有那个物品就忽略）。
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var digit := _inventory_digit(key_event)
			if digit >= 0:
				var inv := get_tree().get_first_node_in_group("inventory")
				if inv != null and inv.has_method("select_digit"):
					if bool(inv.call("select_digit", digit)):
						get_viewport().set_input_as_handled()


## 数字键 0..9（主键盘或小键盘）→ 物品栏槽位号 0..9；其他键返回 -1。
func _inventory_digit(event: InputEventKey) -> int:
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code >= KEY_0 and code <= KEY_9:
		return code - KEY_0
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return code - KEY_KP_0
	return -1


func _process(delta: float) -> void:
	_update_camera_sway(delta)


## 只在真正走路时给镜头叠加一点点上下/左右晃动；坐下、看屏幕、掉落、转场时归零。
func _update_camera_sway(delta: float) -> void:
	var settings := get_node_or_null("/root/Settings")
	var amp: float = 1.0
	if settings != null:
		amp = clampf(float(settings.camera_sway), 0.0, 2.0)

	var can_sway := not _is_frozen() and not _trance and not _seated \
		and not _seat_busy and not _returning and is_on_floor()
	var speed_factor := 0.0
	if can_sway:
		speed_factor = clampf(Vector2(velocity.x, velocity.z).length() / maxf(move_speed, 0.01), 0.0, 1.0)
	var target := amp * speed_factor if speed_factor > 0.03 else 0.0
	_sway_amount = lerpf(_sway_amount, target, 1.0 - exp(-8.0 * delta))

	if speed_factor > 0.03:
		_sway_phase += delta * (7.0 + 3.0 * speed_factor)

	var s := _sway_amount
	var p := _sway_phase
	_sway_pivot.position = Vector3(sin(p) * 0.007 * s, sin(p * 2.0) * 0.012 * s, 0.0)
	_sway_pivot.rotation = Vector3(0.0, sin(p) * 0.0025 * s, sin(p) * 0.006 * s)

	if not can_sway and _sway_amount < 0.001:
		_sway_pivot.position = Vector3.ZERO
		_sway_pivot.rotation = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _is_frozen():
		velocity = Vector3.ZERO
		return

	if _trance:
		velocity = Vector3.ZERO
		# 倒放回来时镜头已经交还给玩家，起身过程中视点要从坐姿抬回站姿
		if _returning:
			_update_crouch(delta)
		return

	if not _falling and global_position.y < fall_threshold:
		_start_fall()

	# 坐着（或正在坐下/起身）时不能移动，但视角照常
	if _seated or _seat_busy:
		velocity = Vector3.ZERO
		_update_crouch(delta)
		_update_focus()
		return

	_update_crouch(delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if is_on_floor() and Input.is_action_just_pressed("jump"):
		# v = sqrt(2gh)：给定跳跃高度反推初速度
		velocity.y = sqrt(2.0 * _gravity * jump_height)

	var speed := move_speed * (crouch_speed_scale if _crouching else 1.0)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# 用身体朝向（只含 yaw）把输入转成世界方向，所以抬头低头不影响前进方向
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	move_and_slide()
	_update_focus()


## 按住 Shift 蹲下：缩短胶囊、压低视点、降低移速。
## 松开时先检查头顶有没有空间，被卡住就保持蹲着。
func _update_crouch(delta: float) -> void:
	var target_eye: float

	if _seated:
		# 坐着时胶囊保持站立高度，只把视点落到座位眼高
		_crouching = false
		target_eye = _seated_eye_height
	else:
		var settings := get_node_or_null("/root/Settings")
		var toggle_mode: bool = settings != null and settings.crouch_toggle

		var want_crouch: bool
		if toggle_mode:
			# 切换式：按一下蹲、再按一下站（没头顶空间就站着不动）
			if _suppress_crouch_until_release:
				if Input.is_action_just_released("crouch"):
					_suppress_crouch_until_release = false
			elif Input.is_action_just_pressed("crouch"):
				if _crouching:
					if _has_headroom():
						_crouching = false
				else:
					_crouching = true
			want_crouch = _crouching
		else:
			# 按住式
			want_crouch = Input.is_action_pressed("crouch")
			if _suppress_crouch_until_release:
				if not want_crouch:
					_suppress_crouch_until_release = false
				want_crouch = false

		if want_crouch:
			_crouching = true
		elif _crouching and _has_headroom():
			_crouching = false

		var target_height: float = crouch_height if _crouching else _stand_capsule_height
		var capsule := _collision.shape as CapsuleShape3D
		if not is_equal_approx(capsule.height, target_height):
			capsule.height = target_height
			# 胶囊底部始终贴地，所以中心跟着高度走
			_collision.position.y = target_height * 0.5

		target_eye = crouch_eye_height if _crouching else _stand_eye_height

	var weight := 1.0 - exp(-crouch_lerp_speed * delta)
	_camera.position.y = lerpf(_camera.position.y, target_eye, weight)


## 发一条字幕，并记下当前内容
func _set_subtitle(text: String) -> void:
	_current_subtitle = text
	subtitle_changed.emit(text)


## 临时字幕：显示一段时间后自动收起（若中途被别的字幕替换则不动）
func _flash_subtitle(text: String, duration: float) -> void:
	_set_subtitle(text)
	await get_tree().create_timer(duration).timeout
	if _current_subtitle == text:
		_set_subtitle("")


## 给屏幕过场用：和起身提示同一套 HUD 字幕
func flash_subtitle(text: String, duration: float) -> void:
	_flash_subtitle(text, duration)


## 当前绑定下的起身提示；crouch 键改了以后提示跟着变
func _stand_hint() -> String:
	var settings := get_node_or_null("/root/Settings")
	var key := "Shift"
	if settings != null and settings.has_method("action_label"):
		key = str(settings.call("action_label", "crouch"))
	return "Press [%s] to stand up" % key


## 清掉当前字幕（离开屏幕时用）
func clear_subtitle() -> void:
	_set_subtitle("")


## 坐到凳子上：平滑挪到座位、朝向跟着凳子，之后只允许转视角
func sit_down(seat: Node3D, eye_height: float) -> void:
	if _seated or _falling or _seat_busy:
		return
	_seated = true
	_seat = seat
	_saved_position = global_position
	_saved_rotation_y = rotation.y
	_seated_eye_height = eye_height
	_crouching = false
	_glide_to(seat.global_position, seat.global_rotation.y, 0.4)

	# 等视角移动完成，再像旁白一样提示怎么起身
	await _seat_tween.finished
	_flash_subtitle(_stand_hint(), 5.0)


## 起身：平滑回到坐下前的位置和朝向
func stand_up() -> void:
	if not _seated or _seat_busy:
		return
	_seated = false
	_seat = null
	if _current_subtitle == _stand_hint():
		_set_subtitle("")
	_glide_to(_saved_position, _saved_rotation_y, 0.35)


## 坐下 / 起身共用的位移补间：位置和朝向一起插值
func _glide_to(target_position: Vector3, target_yaw: float, duration: float) -> void:
	if _seat_tween != null and _seat_tween.is_valid():
		_seat_tween.kill()

	velocity = Vector3.ZERO
	_seat_busy = true

	_seat_tween = create_tween()
	_seat_tween.set_parallel(true)
	_seat_tween.tween_property(self, "global_position", target_position, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_seat_tween.tween_property(self, "rotation:y", target_yaw, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_seat_tween.finished.connect(func() -> void: _seat_busy = false)


## 头顶是否还有站起来的高度：用当前（蹲着的）胶囊向上试走一段
func _has_headroom() -> bool:
	var delta_height := _stand_capsule_height - crouch_height
	return not test_move(global_transform, Vector3.UP * delta_height)


## 鼠标转身：左右转整个身体，上下只转相机，身体始终保持竖直
func _look(motion: InputEventMouseMotion) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_apply_look(motion)


## 真正的转视角。和"鼠标是否被捕获"分开，方便单独测试/复用
func _apply_look(motion: InputEventMouseMotion) -> void:
	# 开场"睁眼"还没结束时，鼠标不平移视角
	if _screen_fade != null and _screen_fade.is_busy():
		return
	var sens := _sensitivity()
	var settings := get_node_or_null("/root/Settings")
	var invert: float = -1.0 if settings != null and settings.invert_y else 1.0
	rotate_y(-motion.relative.x * sens)
	var pitch: float = _camera.rotation.x - motion.relative.y * sens * invert
	_camera.rotation.x = clampf(pitch, -deg_to_rad(pitch_limit), deg_to_rad(pitch_limit))


## 每帧在视线中心一小片圆锥里找可交互物。
## 用"有没有 interact() 方法"来判断能否交互（鸭子类型），
## 这样任何碰撞体只要实现一个 interact(user) 就能被使用，不必继承特定基类。
##
## 以前是一条细射线，必须把屏幕中心精确压在门把手上；现在改成在 ±aim_assist_degrees
## 的锥形里撒一小片射线，取最靠近视线中心的那一个——玩家只要"看向"物体就够了。
func _update_focus() -> void:
	_focus_grace_left = maxf(0.0, _focus_grace_left - get_physics_process_delta_time())

	var hit := _aim_at_interactable()
	var target: Node = null
	var point := Vector3.ZERO

	if not hit.is_empty():
		target = hit["collider"] as Node
		point = hit["position"] as Vector3
		_focus_grace_left = focus_grace
	elif _focus != null and is_instance_valid(_focus) and _focus_grace_left > 0.0 \
			and _is_interactable(_focus):
		# 宽限期：目标离开中心一点点时先不放手，但转得太多就立刻丢
		var to_target := _focus_point - _camera.global_position
		var keep_cone := deg_to_rad(maxf(aim_assist_degrees * 1.5, 1.0))
		if to_target.length() <= interact_distance * 1.4 \
				and to_target.normalized().dot(-_camera.global_transform.basis.z) >= cos(keep_cone):
			target = _focus
			point = _focus_point

	# 被指着的物体可能已经在别的场景/房间里被 free 了。
	# 这种"已释放"的引用和 null 比较会变成相等，单靠 target != _focus 判断不出来。
	var focus_invalid := typeof(_focus) == TYPE_OBJECT and not is_instance_valid(_focus)
	if focus_invalid:
		_focus = null
	var focus_changed_now := focus_invalid
	if target != _focus:
		_focus = target
		_focus_point = point
		focus_changed_now = true
	elif target != null:
		# 同一个物体：命中点会随视角变化，跟着更新，标记才能贴住把手
		_focus_point = point
	if focus_changed_now:
		focus_changed.emit(_focus)

	# 提示文字：可交互物自己可以给一个动词（[E] Open），没给就只显示按键。
	# 坐着时不再把自己的凳子当目标，所以这里不用再特判 _seat。
	var prompt := _prompt_for(_focus)
	if prompt != _prompt_text:
		_prompt_text = prompt
		prompt_text_changed.emit(_prompt_text)


## 在视线锥里采样，返回离中心最近的可交互命中；没命中返回空字典。
## 每个方向只取最近的碰撞体，所以墙照样能挡住后面的东西。
func _aim_at_interactable() -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space == null:
		return {}

	var cam_xf := _camera.global_transform
	var origin := cam_xf.origin
	var max_tan := tan(deg_to_rad(aim_assist_degrees))
	var steps := maxi(1, aim_sample_steps)
	var half := float(steps - 1) * 0.5
	var denom := maxf(half, 1.0)
	# 墙体（层 1）和可交互物（层 2）一起查：靠前的墙会先被命中，形成遮挡
	var exclude: Array[RID] = [get_rid()]
	var query := PhysicsRayQueryParameters3D.create(origin, origin, 3, exclude)

	var best: Dictionary = {}
	var best_score := INF
	# 已经锁着的目标单独记一份：它只要没比新目标远太多，就继续用它
	var focus_hit: Dictionary = {}
	var focus_score := INF

	for iy in steps:
		for ix in steps:
			var u := ((float(ix) - half) / denom) * max_tan
			var v := ((float(iy) - half) / denom) * max_tan
			# 光线方向在相机局部空间里定义，z = -1 就是正前方
			var dir := (cam_xf.basis * Vector3(u, v, -1.0)).normalized()
			query.to = origin + dir * interact_distance
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty():
				continue

			var collider = hit.get("collider")
			if collider == null or not is_instance_valid(collider):
				continue
			if not collider.has_method("interact"):
				continue
			if not _is_interactable(collider):
				continue
			# 坐着时对着自己的凳子按 E 没有意义，直接不当目标
			if _seat != null and collider == _seat:
				continue

			# 角度先决，距离只用来在角度完全相同时分胜负
			var hit_pos: Vector3 = hit["position"]
			var score := Vector2(u, v).length() + origin.distance_to(hit_pos) * 0.0001
			if score < best_score:
				best_score = score
				best = hit
			if _focus != null and is_instance_valid(_focus) and collider == _focus and score < focus_score:
				focus_score = score
				focus_hit = hit

	# 粘滞：当前目标只是稍微偏了一点就继续用它，避免提示在两个物体之间闪
	if not focus_hit.is_empty() \
			and focus_score <= best_score + tan(deg_to_rad(aim_hysteresis_degrees)):
		return focus_hit
	return best


## 交互物可以额外实现 can_interact() 声明「此刻还算不算可交互」。
## 返回 false 的目标不会被瞄准 / 被宽限期保留，也不会显示提示或响应 E；
## 没有实现 can_interact() 的交互物沿用旧行为。
func _is_interactable(target: Node) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("can_interact"):
		return bool(target.call("can_interact"))
	return true


## 把焦点翻译成提示文字。可交互物可以实现 interact_prompt() 返回动词。
func _prompt_for(target: Node) -> String:
	if target == null or not _is_interactable(target):
		return ""
	var key := _interact_key_label()
	if target.has_method("interact_prompt"):
		var verb := str(target.call("interact_prompt")).strip_edges()
		if not verb.is_empty():
			return "[%s] %s" % [key, verb]
	return "[%s]" % key


## 提示里显示玩家当前绑定的交互键，而不是写死 E
func _interact_key_label() -> String:
	var settings := get_node_or_null("/root/Settings")
	if settings != null and settings.has_method("action_label"):
		var text := str(settings.call("action_label", "interact")).strip_edges()
		if not text.is_empty():
			return text
	return "E"


## 传送/切房间之前主动清掉焦点，别让 HUD 留着上一个房间的标记
func _clear_focus() -> void:
	_focus_grace_left = 0.0
	_focus_point = Vector3.ZERO
	if typeof(_focus) == TYPE_OBJECT:
		_focus = null
		focus_changed.emit(null)
		_prompt_text = ""
		prompt_text_changed.emit("")


## HUD 用：当前有没有焦点，以及焦点该画在屏幕的哪里
func has_interact_focus() -> bool:
	return _focus != null and is_instance_valid(_focus)


func get_focus_screen_point() -> Vector2:
	if not has_interact_focus():
		return Vector2(-9999.0, -9999.0)
	if _camera.is_position_behind(_focus_point):
		return Vector2(-9999.0, -9999.0)
	return _camera.unproject_position(_focus_point)


func _try_interact() -> void:
	if _focus == null or _is_frozen() or not _is_interactable(_focus):
		return
	# call() 是动态调用：编辑期 _focus 只是 Node，编译期不知道它有 interact()
	_focus.call("interact", self)
	# 例如 USB 口：插入后立刻不再可交互，当场清掉焦点，避免这一帧还留着 [E]。
	if _focus != null and not _is_interactable(_focus):
		_clear_focus()


## 这一次掉下去该播第几条：第一次 0、第二次 1……条数用完就没有旁白了
func _current_fall_line() -> int:
	if fall_voices.is_empty() or _fall_count >= fall_voices.size():
		return -1
	return _fall_count


## 播一条旁白并推它的字幕。
## 没显式给字幕路径时，按约定找同名 JSON（xxx.mp3 → xxx.json）
func _play_voice(stream: AudioStream, cues_path: String) -> void:
	var voice := get_node_or_null("FallVoice") as AudioStreamPlayer
	if voice == null or stream == null:
		return

	var path := cues_path
	if path.is_empty():
		path = stream.resource_path.get_basename() + ".json"
	if not FileAccess.file_exists(path):
		push_warning("旁白字幕文件不存在: " + path)
		path = ""

	voice.stream = stream
	voice.play()
	_run_subtitles(path)


## 按 JSON 里的时间轴把字幕一句句推给 HUD
func _run_subtitles(cues_path: String) -> void:
	var cues := _load_cues(cues_path)
	if cues.is_empty():
		return

	var elapsed := 0.0
	for cue in cues:
		var start := float(cue.get("start", 0.0))
		var end := float(cue.get("end", start + 2.0))
		if start > elapsed:
			await get_tree().create_timer(start - elapsed).timeout
		_set_subtitle(str(cue.get("text", "")))
		if end > start:
			await get_tree().create_timer(end - start).timeout
		elapsed = maxf(end, start)

	_set_subtitle("")


func _load_cues(cues_path: String) -> Array:
	if cues_path.is_empty() or not FileAccess.file_exists(cues_path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(cues_path))
	return parsed if parsed is Array else []


## 掉出世界：放语音、广播信号，等语音播完再黑屏回到出生点。
## 期间玩家一直在往下坠，这正是想要的效果。
## 如果已经运行过 corridor_1.exe，则不再触发彩蛋旁白/彩蛋房间，只回房间。
func _start_fall() -> void:
	_falling = true

	# 彩蛋房间里没有能掉出去的地方，这里只是保险
	if _in_easter_egg:
		await _leave_easter_egg()
		_falling = false
		return

	var skip_easter_egg := has_executable_executed("corridor_1.exe")
	var line := -1 if skip_easter_egg else _current_fall_line()
	if line >= 0:
		_play_voice(fall_voices[line], fall_cue_paths[line] if line < fall_cue_paths.size() else "")
		if line == 0 and fall_voices[line] != null:
			easter_voice_started.emit()

	fell_out_of_world.emit()

	# 有旁白就等它说完；没有旁白/跳过彩蛋时按固定时长
	var voice := get_node_or_null("FallVoice") as AudioStreamPlayer
	if line >= 0 and voice != null and voice.playing:
		await voice.finished
	else:
		await get_tree().create_timer(respawn_delay).timeout

	var fade := get_node_or_null("/root/ScreenFade")
	if fade != null:
		await fade.fade_to_black(0.8)

	# 第二次坠落 = 彩蛋：进房间而不是回出生点。
	# 运行过 corridor_1.exe 后，这条分支永远跳过。
	if not skip_easter_egg and _fall_count == 1 and easter_egg_scene != null:
		_enter_easter_egg()
		_falling = false
		_fall_count += 1
		if fade != null:
			await fade.fade_from_black(1.4)
		# 睁眼之后才开口，说完展台再升起来
		await _run_easter_egg_sequence()
		return

	# 回到出生点，并把视角掰回正前方（黑屏期间完成，玩家看不到跳变）
	global_position = _spawn_position
	velocity = Vector3.ZERO
	rotation.y = _spawn_rotation_y
	_camera.rotation.x = 0.0
	_crouching = false
	_camera.position.y = _stand_eye_height
	_falling = false
	respawned.emit()
	_fall_count += 1

	if fade != null:
		await fade.fade_from_black(1.4)


func _capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## 把彩蛋房间实例化到远处，并把玩家挪进去
func _enter_easter_egg() -> void:
	if _easter_egg == null:
		_easter_egg = easter_egg_scene.instantiate() as Node3D
		_easter_egg.name = "EasterEggRoom"
		_easter_egg.position = easter_egg_offset
		get_parent().add_child(_easter_egg)

	_in_easter_egg = true
	_clear_focus()

	# 房间里没有门，出生点放在桌子正前方，朝向桌子
	global_position = easter_egg_offset + Vector3(0.0, 0.05, 2.5)
	velocity = Vector3.ZERO
	rotation.y = 0.0
	_camera.rotation.x = 0.0
	_camera.position.y = _stand_eye_height
	_crouching = false

	if easter_egg_duration > 0.0:
		_auto_leave_easter_egg()


## 待够时间自动送回主场景
func _auto_leave_easter_egg() -> void:
	await get_tree().create_timer(easter_egg_duration).timeout
	if _in_easter_egg:
		await _leave_easter_egg()


## 离开彩蛋房间：黑屏 → 回主场景出生点 → 张开，并销毁房间实例
func _leave_easter_egg() -> void:
	_clear_focus()
	var fade := get_node_or_null("/root/ScreenFade")
	if fade != null:
		await fade.fade_to_black(0.8)

	_in_easter_egg = false
	global_position = _spawn_position
	rotation.y = _spawn_rotation_y
	_camera.rotation.x = 0.0
	_camera.position.y = _stand_eye_height
	velocity = Vector3.ZERO
	_crouching = false
	respawned.emit()

	if _easter_egg != null:
		_easter_egg.queue_free()
		_easter_egg = null

	if fade != null:
		await fade.fade_from_black(1.4)


## 彩蛋房间的流程：先说话，说完再让展台升起来
func _run_easter_egg_sequence() -> void:
	var voice := get_node_or_null("FallVoice") as AudioStreamPlayer
	_play_voice(easter_egg_voice, easter_egg_cues)

	if voice != null and voice.playing:
		await voice.finished
	else:
		await get_tree().create_timer(3.0).timeout

	if _in_easter_egg and _easter_egg != null:
		var pedestal := _easter_egg.get_node_or_null("Pedestal")
		if pedestal != null and pedestal.has_method("rise"):
			pedestal.rise()


## 给按钮调用：离开彩蛋房间（内部会黑屏、回出生点、销毁房间）
func leave_easter_egg() -> void:
	if _in_easter_egg:
		await _leave_easter_egg()


## 记录一个可执行文件已经被玩家运行过（用于后续彩蛋规则）。
func mark_executable_executed(exe_name: String) -> void:
	if not exe_name.is_empty():
		_executed_executables[exe_name] = true


func has_executable_executed(exe_name: String) -> bool:
	return _executed_executables.has(exe_name)


## 存档：把当前位姿交给 SaveGame。彩蛋房间里保存的是主房间出生点，
## 坐在凳子上时保存坐下前的位置，避免读档后卡在凳子高度。
func capture_save() -> Dictionary:
	var pos := global_position
	var yaw := rotation.y
	var pitch := _camera.rotation.x
	if _in_easter_egg or _falling:
		pos = _spawn_position
		yaw = _spawn_rotation_y
		pitch = 0.0
	elif _seated:
		pos = _saved_position
		yaw = _saved_rotation_y
	return {
		"position": pos,
		"yaw": yaw,
		"pitch": pitch,
		"executed_executables": _executed_executables.keys(),
	}


## 读档：站直、恢复位姿，并把复活点也挪到这里
func apply_save(data: Dictionary) -> void:
	_in_easter_egg = false
	_falling = false
	_seated = false
	_crouching = false
	_executed_executables.clear()
	var executed = data.get("executed_executables", [])
	if executed is Array:
		for exe_name in executed:
			_executed_executables[str(exe_name)] = true

	if _collision.shape is CapsuleShape3D:
		var capsule := _collision.shape as CapsuleShape3D
		capsule.height = _stand_capsule_height
		_collision.position.y = _stand_capsule_height * 0.5

	_camera.position.y = _stand_eye_height
	var target_pos: Vector3 = data.get("position", _spawn_position)
	var target_yaw := float(data.get("yaw", _spawn_rotation_y))
	var target_pitch := float(data.get("pitch", 0.0))
	# 旧存档可能把掉落途中的负高度写进来：回到场景默认出生点，避免一读档就继续掉。
	if target_pos.y < -1.0:
		target_pos = _spawn_position
		target_yaw = _spawn_rotation_y
		target_pitch = 0.0
	global_position = target_pos
	rotation.y = target_yaw
	_camera.rotation.x = clampf(target_pitch, -deg_to_rad(pitch_limit), deg_to_rad(pitch_limit))
	velocity = Vector3.ZERO

	_spawn_position = global_position
	_spawn_rotation_y = rotation.y


## 屏幕过场用：坐着、看屏幕、锁输入
func is_seated() -> bool:
	return _seated


func is_seat_busy() -> bool:
	return _seat_busy


func get_camera() -> Camera3D:
	return _camera


func begin_trance() -> void:
	_returning = false
	_trance = true
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## 从 2D 黑屏倒放回来：锁输入，但让 _physics_process 继续更新眼高
func begin_return() -> void:
	_trance = true
	_returning = true
	# 黑屏里是按住 Shift 触发的，这个键要一直"吃掉"，直到玩家松手
	_suppress_crouch_until_release = true
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func end_return() -> void:
	_trance = false
	_returning = false
	_capture_mouse()


## 倒放时先把人瞬间放回坐姿（不播坐下补间），相机再从屏幕退到这里
func enter_seated_for_return(seat: Node3D, eye_height: float) -> void:
	if seat == null:
		return
	if _seat_tween != null and _seat_tween.is_valid():
		_seat_tween.kill()
	_seat_busy = false
	_seated = true
	_seat = seat
	_saved_position = global_position
	_saved_rotation_y = rotation.y
	_seated_eye_height = eye_height
	_crouching = false
	global_position = seat.global_position
	rotation.y = seat.global_rotation.y
	_camera.position.y = eye_height
	velocity = Vector3.ZERO


## 鼠标灵敏度 = 脚本里的默认值 × 设置里的倍率
func _sensitivity() -> float:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return mouse_sensitivity
	return mouse_sensitivity * float(settings.mouse_scale)
