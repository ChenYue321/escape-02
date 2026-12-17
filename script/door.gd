extends StaticBody3D

## 门把手：按 E 先把把手转下去，再把门整个向外推开。
##
## 场景结构约定：
##   Door
##   ├─ DoorPivot     (转轴，放在合页的竖中轴上)  rotation.y 控制开门
##   │  ├─ Leaf / LeafBody / Hinges / HandlePlate
##   │  └─ HandlePivot (转轴，放在把手圆座的轴上) rotation.z 控制把手
##   │     └─ Handle Rose / Handle Lever
##   └─ HandleHit     (本节点，交互碰撞体，挂在 DoorPivot 下随手一起转)

## 把手转轴（绕它的 Z 轴旋转）
@export var handle_pivot: Node3D
## 门转轴（绕它的 Y 轴旋转）
@export var door_pivot: Node3D
## 挂在门上的告示牌（钉子 + 木板 + 吊绳），显隐由 Hanging Sign 自己控制
@export var hanging_sign: Node3D

@export_group("角度")
## 把手按下多少度（正值 = 从门外看顺时针，即把手往下压）
@export var handle_angle_deg: float = 45.0
## 门打开多少度（正值会绕 -Y 转，门朝室外方向打开）
@export var door_angle_deg: float = 110.0

@export_group("音效")
## 转动把手的音效（已剪掉开头的空白，按下 E 的瞬间就发声）
@export var sound_handle: AudioStream
## 音量（dB）：按瞬态交互类定标，典型 1.5 m 处峰值约 -12 dBFS（见 README 音频约定）
@export var sound_volume_db: float = -11.0

@export_group("时长")
@export var handle_duration: float = 0.22
@export var door_duration: float = 1.5

var _busy: bool = false
var _open: bool = false
var _tween: Tween
## 门声音效，运行时创建在门把手的位置
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = &"SFX"
	_audio.name = "DoorSound"
	_audio.volume_db = sound_volume_db
	_audio.max_distance = 20.0
	_audio.stream = sound_handle
	add_child(_audio)


func interact(_user: Node3D) -> void:
	if _busy:
		return
	_busy = true

	# 把手刚开始转就发声，录音已经剪掉了前面的静音，所以能对上
	_play_handle_sound()

	var opening := not _open
	var target_handle := deg_to_rad(handle_angle_deg) if opening else 0.0
	var target_door := -deg_to_rad(door_angle_deg) if opening else 0.0

	# Tween 默认串行：先把把手转回去/转下去，再开关门
	var tween := create_tween()
	_tween = tween
	tween.tween_property(handle_pivot, "rotation:z", target_handle, handle_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(door_pivot, "rotation:y", target_door, door_duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	await tween.finished

	_open = opening
	_busy = false
	# 开门后仍然保留交互层，玩家可以再从任意一面把门关回去
	collision_layer = 2


## 存档用：门是不是开着
func is_open() -> bool:
	return _open


## 提示文字里的动词（HUD 拼成 [E] Open / [E] Close）
func interact_prompt() -> String:
	return "Close" if _open else "Open"


## 读档用：直接把门摆到开/关状态，不播动画、不发声
func set_open(open: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_open = open
	_busy = false

	if handle_pivot != null:
		handle_pivot.rotation.z = deg_to_rad(handle_angle_deg) if open else 0.0
	if door_pivot != null:
		door_pivot.rotation.y = -deg_to_rad(door_angle_deg) if open else 0.0

	# 开着的门也可以再交互关回去
	collision_layer = 2


func _play_handle_sound() -> void:
	if sound_handle == null:
		return
	_audio.stream = sound_handle
	_audio.play()


## 玩家从虚空被送回来时调用：门恢复关闭，告示牌出现。
## 可以重复调用（门本来就是关着的时候也无害）。
func reset_door() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	handle_pivot.rotation.z = 0.0
	door_pivot.rotation.y = 0.0

	_open = false
	_busy = false
	# 重新变成可交互目标
	collision_layer = 2
