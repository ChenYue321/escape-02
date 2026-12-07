extends Node3D

## 房间元信息：LOCATION 默认就是 Node3D 名字，STATUS / ANOMALIES 可按房间配置。
## 新房间只要挂上这个脚本，扫描仪实时读取时就能读到。

@export var location: String = ""
## 这个房间的初始状态；以后的新房间可以改成别的值
@export var status: String = "SAFE"
## 异常数量；以后的新房间可以改
@export var anomalies: int = 0
## 异常数量的自定义显示（留空时用 anomalies 的数字），例如 "NOT APPLICABLE"；
## 文字太长放不下时，扫描仪会自动显示 N/A。
@export var anomalies_text: String = ""

var _bounds: AABB = AABB()


func _ready() -> void:
	add_to_group("room_info")
	location = location.strip_edges()
	if location.is_empty():
		location = name
	_bounds = _compute_bounds()


func contains_point(point: Vector3) -> bool:
	if _bounds.size == Vector3.ZERO:
		return false
	# 只看水平投影：地板漂走后玩家掉下去、或者贴墙站，仍然算在这个房间的“列”里，
	# 不会因为 y 越界被判定成隔壁走廊。
	return point.x >= _bounds.position.x and point.x <= _bounds.end.x \
		and point.z >= _bounds.position.z and point.z <= _bounds.end.z


func get_bounds() -> AABB:
	return _bounds


func get_info() -> Dictionary:
	return {
		"location": location,
		"status": status,
		"anomalies": anomalies,
		"anomalies_text": anomalies_text,
	}


func _compute_bounds() -> AABB:
	var has_bounds := false
	var bounds := AABB()
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box := mesh_instance.global_transform * mesh_instance.get_aabb()
		if has_bounds:
			bounds = bounds.merge(box)
		else:
			bounds = box
			has_bounds = true
	if not has_bounds:
		bounds = AABB(global_position, Vector3.ZERO)
	# 向内收 10 cm：网格包围盒把墙也算在内，会让相邻房间在墙体里重叠，
	# 站在 Part b 靠走廊一侧时容易被判成走廊。
	return bounds.grow(-0.1)


## 找到包含这个位置的最小房间；都不包含时退回最近的房间。
static func find_for_point(point: Vector3) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var best: Node3D = null
	var best_volume := INF
	var nearest: Node3D = null
	var nearest_distance := INF
	for node in tree.get_nodes_in_group("room_info"):
		var room := node as Node3D
		if room == null:
			continue
		var bounds: AABB = room.call("get_bounds")
		if bounds.size != Vector3.ZERO:
			var dx := maxf(maxf(bounds.position.x - point.x, point.x - bounds.end.x), 0.0)
			var dz := maxf(maxf(bounds.position.z - point.z, point.z - bounds.end.z), 0.0)
			var distance := Vector2(dx, dz).length()
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = room
		if bool(room.call("contains_point", point)):
			var volume := bounds.size.x * bounds.size.y * bounds.size.z
			if volume < best_volume:
				best_volume = volume
				best = room
	return best if best != null else nearest
