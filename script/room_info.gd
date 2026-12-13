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

## 手动指定房间的水平范围（世界坐标）。两个向量都非零时优先使用，不再按网格包围盒
## 自动计算——用于“房间里有伸到隔壁头顶的几何体”（比如楼梯间门后的壁龛其实在走廊
## 天花板上方），自动包围盒会把隔壁走廊的一段也算进这个房间。
@export var bounds_min: Vector3 = Vector3.ZERO
@export var bounds_max: Vector3 = Vector3.ZERO

## 高度方向的余量：玩家站在略沉/略抬的地面前上时，别因为几厘米就被判到上面/下面那层
const VERTICAL_SLACK := 0.25

var _bounds: AABB = AABB()


func _ready() -> void:
	add_to_group("room_info")
	location = location.strip_edges()
	if location.is_empty():
		location = name
	_bounds = _compute_bounds()


## 点是否在这个房间里。默认连高度一起比（以后会有一上一下两个房间，只看水平投影
## 会互相抢）；ignore_height 是给“只看这一列”的调用方用的，比如 Part b 分解时要
## 判断玩家还在不在房间里——地板漂走后玩家可能已经掉到房间下面，那时仍算在屋里。
func contains_point(point: Vector3, ignore_height: bool = false) -> bool:
	if _bounds.size == Vector3.ZERO:
		return false
	if point.x < _bounds.position.x or point.x > _bounds.end.x:
		return false
	if point.z < _bounds.position.z or point.z > _bounds.end.z:
		return false
	if ignore_height:
		return true
	return point.y >= _bounds.position.y - VERTICAL_SLACK \
		and point.y <= _bounds.end.y + VERTICAL_SLACK


## 只比水平投影：点在不在这个房间的“列”里
func is_in_column(point: Vector3) -> bool:
	return contains_point(point, true)


## 点在这个房间的垂直范围之外多远（0 表示在范围内）
func vertical_gap(point: Vector3) -> float:
	if _bounds.size == Vector3.ZERO:
		return INF
	return maxf(maxf(_bounds.position.y - point.y, point.y - _bounds.end.y), 0.0)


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
	if bounds_min != Vector3.ZERO and bounds_max != Vector3.ZERO:
		return AABB(bounds_min, bounds_max - bounds_min)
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


## 找这个位置所属的房间，三级判定：
##   1. 三维包含（x/z 在范围内 + y 在楼层高度内）里体积最小的那间；
##   2. 没有三维包含的，退回“同一列里垂直最近”的那间——地板漂走、玩家掉下去时
##      仍然算原来那间，和以前只看水平投影的效果一致；
##   3. 连同一列都没有，退回水平距离最近的房间（走廊正中间刚好跨在两间之间时兜底）。
## 这样以后做一上一下叠放的房间，站在下层不会被判成上层、反之亦然。
static func find_for_point(point: Vector3) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var best: Node3D = null
	var best_volume := INF
	var column_room: Node3D = null
	var column_gap := INF
	var nearest: Node3D = null
	var nearest_distance := INF
	for node in tree.get_nodes_in_group("room_info"):
		var room := node as Node3D
		if room == null:
			continue
		# 被关掉的房间（走廊/储藏室/观测室/楼梯间）不参与判定：模型藏起来了，
		# 但节点还在树里，按坐标照样能把自己算成“最近的房间”。
		if not room.is_visible_in_tree():
			continue
		var bounds: AABB = room.call("get_bounds")
		if bounds.size == Vector3.ZERO:
			continue
		var dx := maxf(maxf(bounds.position.x - point.x, point.x - bounds.end.x), 0.0)
		var dz := maxf(maxf(bounds.position.z - point.z, point.z - bounds.end.z), 0.0)
		var distance := Vector2(dx, dz).length()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = room
		if not bool(room.call("is_in_column", point)):
			continue
		var gap: float = room.call("vertical_gap", point)
		if gap < column_gap:
			column_gap = gap
			column_room = room
		if bool(room.call("contains_point", point)):
			var volume := bounds.size.x * bounds.size.y * bounds.size.z
			if volume < best_volume:
				best_volume = volume
				best = room
	if best != null:
		return best
	if column_room != null:
		return column_room
	return nearest
