extends Node3D

## 老式 U 盘：桌上的可拾取物 → 手持在镜头右下 → 插入主机右侧 USB 口。
## 状态机：desk → pickup（飞向手）→ held（跟随相机）→ insert（飞向插口）→ inserted。
## 拾取交互体在子节点 Pickup（usb_pickup.gd）；插口交互体在 Computer/USBPort（usb_port.gd），
## 后者只在 can_insert() 为真时打开碰撞层（层 2）。
## 模型原点在插头尖端、插头朝 +X；手持时模型整体在相机本地空间里摆放。

@export var pickup_body_path: NodePath = NodePath("Pickup")
## 插入后的本地变换（相对父节点 Desk）。默认值 = 2026-12-15 记下的「插到底」位置：
## 原点 (0.11674036, 0.11549997, 0.09571886)，纯平移无旋转无缩放。
@export var inserted_transform: Transform3D = Transform3D(Basis(), Vector3(0.11674036, 0.11549997, 0.09571886))
## 手持时在相机本地空间里的位置（米）和欧拉角（度，YXZ 顺序）。
@export var hand_local_position: Vector3 = Vector3(0.15, -0.07, -0.24)
@export var hand_local_euler_degrees: Vector3 = Vector3(-92.0, 14.0, 160.0)
@export var pickup_duration: float = 0.38
@export var insert_duration: float = 0.42

var _state: String = "desk"
var _desk_transform: Transform3D
var _pickup_body: CollisionObject3D
var _anim_from: Transform3D
var _t: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	add_to_group("save_state")
	_desk_transform = transform
	_pickup_body = get_node_or_null(pickup_body_path) as CollisionObject3D
	_set_pickup_enabled(true)


func _process(delta: float) -> void:
	var cam := _main_camera()
	match _state:
		"pickup":
			if cam == null:
				return
			_t = minf(1.0, _t + delta / maxf(pickup_duration, 0.001))
			var target := _hand_local(cam, 0.0)
			transform = _pose(_anim_from, target, _ease(_t), sin(PI * _t) * 0.035)
			if _t >= 1.0:
				_state = "held"
				_time = 0.0
				visible = true
		"held":
			_time += delta
			var hidden := _in_screen()
			visible = not hidden
			if hidden or cam == null:
				return
			transform = _hand_local(cam, _time)
		"insert":
			_t = minf(1.0, _t + delta / maxf(insert_duration, 0.001))
			transform = _pose(_anim_from, inserted_transform, _ease(_t), sin(PI * _t) * 0.012)
			if _t >= 1.0:
				transform = inserted_transform
				_state = "inserted"
				visible = true


# ---------------------------------------------------------------- 交互接口

func can_pick_up() -> bool:
	return _state == "desk"


func pick_up() -> void:
	if _state != "desk":
		return
	_anim_from = transform
	_t = 0.0
	_time = 0.0
	_state = "pickup"
	visible = true
	_set_pickup_enabled(false)


func can_insert() -> bool:
	return _state == "held"


func insert() -> void:
	if _state != "held":
		return
	_anim_from = transform
	_t = 0.0
	_state = "insert"
	visible = true


# ---------------------------------------------------------------- 存档

func capture_save() -> Dictionary:
	var st := _state
	if st == "pickup":
		st = "held"
	elif st == "insert":
		st = "inserted"
	return {"state": st}


func apply_save(data: Dictionary) -> void:
	var st := str(data.get("state", "desk"))
	match st:
		"held":
			_state = "held"
			_time = 0.0
			visible = true
			_set_pickup_enabled(false)
		"inserted":
			_state = "inserted"
			transform = inserted_transform
			visible = true
			_set_pickup_enabled(false)
		_:
			_state = "desk"
			transform = _desk_transform
			visible = true
			_set_pickup_enabled(true)


# ---------------------------------------------------------------- 内部

func _set_pickup_enabled(on: bool) -> void:
	if _pickup_body != null:
		_pickup_body.collision_layer = 2 if on else 0
		_pickup_body.collision_mask = 0


## 主视口的当前相机（玩家相机）；不拿手持扫描仪那个独立 SubViewport 里的相机。
func _main_camera() -> Camera3D:
	return get_viewport().get_camera_3d()


## 手持姿态（相机本地空间变换），在相机右下角加一点呼吸和走路晃动。
func _hand_local(cam: Camera3D, t: float) -> Transform3D:
	var amp := 1.0
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		amp = clampf(float(settings.get("held_bob")), 0.0, 2.0)
	var bob := Vector3(sin(t * 1.1) * 0.0015, sin(t * 1.7) * 0.0024 * amp, 0.0)
	var sway := Vector3(sin(t * 0.8) * 0.014, sin(t * 0.95) * 0.02, sin(t * 0.7) * 0.012)
	var euler := Vector3(
		deg_to_rad(hand_local_euler_degrees.x),
		deg_to_rad(hand_local_euler_degrees.y),
		deg_to_rad(hand_local_euler_degrees.z)
	) + sway
	var local := Transform3D(Basis.from_euler(euler), hand_local_position + bob)
	var world := cam.global_transform * local
	var parent := get_parent() as Node3D
	if parent != null:
		return parent.global_transform.affine_inverse() * world
	return world


## 在两个本地变换之间插值：位置 lerp + 旋转四元数 slerp，再叠加一点弧线抬升。
func _pose(from: Transform3D, to: Transform3D, weight: float, lift: float) -> Transform3D:
	var up := Vector3.UP
	var parent := get_parent() as Node3D
	if parent != null:
		up = (parent.global_transform.basis.inverse() * Vector3.UP).normalized()
	var qa := from.basis.orthonormalized().get_rotation_quaternion()
	var qb := to.basis.orthonormalized().get_rotation_quaternion()
	var basis := Basis(qa.slerp(qb, weight))
	var pos := from.origin.lerp(to.origin, weight) + up * lift
	return Transform3D(basis, pos)


func _ease(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## 玩家正对着电脑屏幕（ScreenTrance 的全屏界面）时把手持物藏起来。
func _in_screen() -> bool:
	var chr := _character()
	if chr == null:
		return false
	var trance := chr.get_node_or_null("ScreenTrance")
	return trance != null and bool(trance.get("_in_screen"))


func _character() -> Node3D:
	var root := owner as Node3D
	if root == null:
		root = get_tree().current_scene
	if root == null:
		return null
	return root.find_child("Character", true, false) as Node3D
