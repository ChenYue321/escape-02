extends Node3D

## 失重漂浮：收集父节点下带 metadata/weightless = true 的物件，
## 在它们当前位姿附近做小幅上下浮动 + 轻微摆动。
##
## 小物件幅度大、频率快；大物件幅度小、频率慢（按物件包围盒对角线自动分配）。
## 只改运行时 transform，场景里保存的位姿不变；碰撞体不跟随。

## 基准上下浮动幅度（米，1 m 大小的物件）
@export var bob_height: float = 0.11
## 基准摆动幅度（度，1 m 大小的物件）
@export var sway_degrees: float = 4.5
## 基准上下浮动速度（圈/秒）
@export var bob_speed: float = 0.075
## 基准摆动速度（圈/秒）
@export var sway_speed: float = 0.055
## 参考尺寸（米）：物件越大，幅度和速度按这个比例缩小
@export var size_reference: float = 1.2
## 幅度/速度倍率的上下限
@export var size_scale_min: float = 0.4
@export var size_scale_max: float = 1.5

var _targets: Array[Node3D] = []
var _base: Array[Transform3D] = []
var _scale: Array[float] = []
var _phase: Array[float] = []
var _time: float = 0.0


func _ready() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for child in parent.get_children():
		if child == self or not (child is Node3D):
			continue
		var node := child as Node3D
		if not node.has_meta("weightless"):
			continue
		var diagonal := _world_aabb(node).size.length()
		var scale_factor := clampf(size_reference / maxf(diagonal, 0.05), size_scale_min, size_scale_max)
		_targets.append(node)
		_base.append(node.transform)
		_scale.append(scale_factor)
		_phase.append(float(_targets.size()) * 1.37)


func _process(delta: float) -> void:
	_time += delta
	for i in _targets.size():
		var node := _targets[i]
		if not is_instance_valid(node):
			continue
		var base: Transform3D = _base[i]
		var scale_factor: float = _scale[i]
		var ph: float = _phase[i]
		var bob := sin(_time * bob_speed * scale_factor * TAU + ph) * bob_height * scale_factor
		var sway_angle := deg_to_rad(sway_degrees * scale_factor)
		var sway := Vector3(
			sway_angle * sin(_time * sway_speed * scale_factor * TAU + ph),
			sway_angle * 0.7 * sin(_time * sway_speed * scale_factor * TAU * 0.63 + ph * 1.7),
			sway_angle * cos(_time * sway_speed * scale_factor * TAU * 1.27 + ph))
		node.transform = Transform3D(base.basis * Basis.from_euler(sway), base.origin + Vector3(0.0, bob, 0.0))


## 估算节点（含子网格）的世界包围盒
func _world_aabb(node: Node3D) -> AABB:
	var bounds := AABB()
	var found := false
	if node is MeshInstance3D:
		var self_mesh := node as MeshInstance3D
		if self_mesh.mesh != null:
			bounds = self_mesh.global_transform * self_mesh.get_aabb()
			found = true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		bounds = box if not found else bounds.merge(box)
		found = true
	return bounds
