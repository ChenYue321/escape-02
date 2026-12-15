extends Node3D

## Observation Room Part b 的失重分解：
## 玩家在房间里待满 trigger_seconds 秒后，分块墙面 / 地面 / 天花板、家具、散落器械、
## 顶灯、手术灯、地板污渍各自缓慢漂开。
## - 墙块是 StaticBody3D，碰撞是它的子节点，天然一起走；家具的碰撞还在 LabCollision 下，
##   这里给对应形状施加与家具完全相同的位移。
## - 漂移方向只取“没有别的场景”的方向：东(+X)、北(+Z)、上下；不往南（Wall 3 / Part a）
##   和西（走廊）那边走，共用墙不会被碰穿。
## - 每帧做多轮 AABB 分离迭代并留一点间隙，任何两块都不会互相穿模。

@export var trigger_seconds: float = 5.0
## 速度放得很慢，避免“一眼就跳开”的突兀感
@export var drift_speed_min: float = 0.006
@export var drift_speed_max: float = 0.018
@export var spin_max: float = 0.02
## 自转的最大角度（弧度），"有一点"就够了
@export var max_spin_angle: float = 0.25
## 漂出这么远之后才开始自转（先拉开距离，避免转动时互相穿插）
@export var spin_start_distance: float = 0.25
## 分离时额外留的间隙
@export var separation_margin: float = 0.012

const FURNITURE := ["Operating Table", "Instrument Cart", "Lab Cabinet 1", "Lab Cabinet 2", "Lab Shelf"]
## 家具 -> LabCollision 里对应碰撞形状的名字
const PAIRED_SHAPES := {
	"Operating Table": "Table",
	"Instrument Cart": "Cart",
	"Lab Cabinet 1": "Cabinet 1",
	"Lab Cabinet 2": "Cabinet 2",
	"Lab Shelf": "Shelf",
}
const SEPARATION_ITERATIONS := 16
const SEPARATION_EPSILON := 0.005

var _room: Node3D
var _player: Node3D
var _elapsed := 0.0
var _active: bool = false
var _time: float = 0.0
var _movers: Array = []
var _rng := RandomNumberGenerator.new()
## 分离迭代次数（读档快进时会临时调小以加快速度）
var _iterations := SEPARATION_ITERATIONS


func _ready() -> void:
	_room = get_parent() as Node3D
	_rng.seed = 20251207
	_find_player()
	add_to_group("save_state")


func _process(delta: float) -> void:
	if not _active:
		if _player == null or not is_instance_valid(_player):
			_find_player()
			if _player == null:
				return
		if _inside(_player.global_position):
			_elapsed += delta
			if _elapsed >= trigger_seconds:
				_start()
		else:
			_elapsed = 0.0
		return

	_time += delta
	var ramp := clampf(_time / 4.0, 0.0, 1.0)
	var ease := ramp * ramp
	var speed_scale := _time * (0.25 + 0.75 * ease)

	for m in _movers:
		var node: Node3D = m["node"]
		if not is_instance_valid(node):
			continue
		var dist: float = float(m["speed"]) * speed_scale
		m["target"] = (m["base_pos"] as Vector3) + (m["dir"] as Vector3) * dist
		var spin: float = m["spin"]
		if spin != 0.0:
			# 先漂开一点距离再开始转，避免还贴在一起时转动穿插
			if dist >= spin_start_distance:
				m["spin_t"] = float(m["spin_t"]) + delta
			if float(m["spin_t"]) > 0.0:
				var angle := minf(spin * float(m["spin_t"]), max_spin_angle)
				m["basis"] = (m["base_basis"] as Basis) * Basis(m["axis"] as Vector3, angle)
			else:
				m["basis"] = m["base_basis"]
		else:
			m["basis"] = m["base_basis"]
		# 分离修正会随时间衰减，避免它一直累积、让物体越漂越快
		m["push"] = ((m["push"] as Vector3) * exp(-1.6 * delta)).limit_length(1.2)

	# 分离迭代：互相重叠就沿最小重叠轴推开，留 separation_margin 的间隙
	for iteration in _iterations:
		for i in _movers.size():
			var a: AABB = _world_box(i)
			for j in range(i + 1, _movers.size()):
				var b: AABB = _world_box(j)
				var push := _overlap_push(a, b)
				if push == Vector3.ZERO:
					continue
				_movers[i]["push"] = (_movers[i]["push"] as Vector3) + push * 0.5
				_movers[j]["push"] = (_movers[j]["push"] as Vector3) - push * 0.5

	for m in _movers:
		var node: Node3D = m["node"]
		if not is_instance_valid(node):
			continue
		var target: Vector3 = (m["target"] as Vector3) + (m["push"] as Vector3)
		node.transform = Transform3D(m["basis"] as Basis, target)
		var offset := target - (m["base_pos"] as Vector3)
		for pair in m["pairs"]:
			var pn: Node3D = pair["node"]
			if is_instance_valid(pn):
				pn.position = (pair["base_pos"] as Vector3) + offset


func _world_box(i: int) -> AABB:
	var m: Dictionary = _movers[i]
	var xf := Transform3D(m["basis"] as Basis, (m["target"] as Vector3) + (m["push"] as Vector3))
	var box: AABB = xf * (m["local_aabb"] as AABB)
	return box.grow(separation_margin)


func _overlap_push(a: AABB, b: AABB) -> Vector3:
	if not a.intersects(b):
		return Vector3.ZERO
	var overlap := Vector3(
		minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x),
		minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y),
		minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z))
	if overlap.x <= SEPARATION_EPSILON or overlap.y <= SEPARATION_EPSILON or overlap.z <= SEPARATION_EPSILON:
		return Vector3.ZERO
	var axis := 0
	if overlap.y < overlap.x and overlap.y <= overlap.z:
		axis = 1
	elif overlap.z < overlap.x and overlap.z < overlap.y:
		axis = 2
	var center_a := a.get_center()
	var center_b := b.get_center()
	var dir := 1.0 if center_a[axis] >= center_b[axis] else -1.0
	var push := Vector3.ZERO
	push[axis] = dir * (overlap[axis] + separation_margin)
	return push


func _start() -> void:
	_active = true
	_time = 0.0
	var drift := _room.get_node_or_null("Weightless Drift")
	if drift != null:
		drift.set_process(false)
	_movers.clear()
	var center := Vector3(7.25, 1.7, 20.55)
	if _room.has_method("get_bounds"):
		var bounds: AABB = _room.call("get_bounds")
		if bounds.size != Vector3.ZERO:
			center = bounds.get_center()
	for c in _room.get_children():
		if not (c is Node3D):
			continue
		var n := str(c.name)
		var include := false
		if c is StaticBody3D and (n.begins_with("Observation Room Wall") or n.begins_with("Observation Room Ceiling") or n.begins_with("Observation Room Floor")):
			include = true
		if FURNITURE.has(n) or n.begins_with("Loose Instrument") or n.begins_with("Floor Stain") or n == "Surgical Lamp":
			include = true
		if c is MeshInstance3D and n.begins_with("Lab Light") and n.ends_with("Panel"):
			include = true
		if include:
			_add_mover(c as Node3D, center)


func _add_mover(node: Node3D, center: Vector3) -> void:
	var n := str(node.name)
	var is_ceiling := n.begins_with("Observation Room Ceiling")
	var is_floor := n.begins_with("Observation Room Floor")
	var is_light := n.begins_with("Lab Light") and n.ends_with("Panel")
	var is_furniture := FURNITURE.has(n) or n.begins_with("Loose Instrument") or n.begins_with("Floor Stain") or n == "Surgical Lamp"

	# 方向：只保留“东 / 北 / 上下”——往没有其他场景的那一侧漂
	var outward := node.global_position - center
	var horizontal := Vector3(maxf(outward.x, 0.0), 0.0, maxf(outward.z, 0.0))
	if horizontal.length() > 0.001:
		horizontal = horizontal.normalized() * _rng.randf_range(0.25, 0.7)
	var dir := horizontal + Vector3(_rng.randf_range(-0.15, 0.15), 0.0, _rng.randf_range(-0.15, 0.15))
	# 绝不往西（走廊墙）/ 南（Wall 3）方向漂，避免蹭进共用墙
	dir.x = maxf(dir.x, 0.0)
	dir.z = maxf(dir.z, 0.0)
	# 靠近共用墙的一侧只向上漂，免得往下压进走廊墙 / Part a
	var near_shared := outward.x < -0.5 or outward.z < -0.5
	if is_ceiling or is_furniture or is_light:
		dir.y = _rng.randf_range(0.6, 1.0)
	elif is_floor:
		dir.y = -_rng.randf_range(0.6, 1.0)
	else:
		dir.y = _rng.randf_range(0.6, 1.0) if near_shared else _rng.randf_range(-1.0, 1.0)
	if dir.length() < 0.01:
		dir = Vector3.UP
	dir = dir.normalized()

	var spin := 0.0 if is_furniture else _rng.randf_range(-spin_max, spin_max)
	var axis := dir.cross(Vector3.UP)
	if axis.length() < 0.01:
		axis = Vector3.RIGHT
	axis = axis.normalized()

	var pairs: Array = []
	# 家具的碰撞形状：跟着家具一起走
	if PAIRED_SHAPES.has(n):
		var lab := _room.get_node_or_null("LabCollision")
		if lab != null:
			var cs := lab.get_node_or_null(PAIRED_SHAPES[n]) as Node3D
			if cs != null:
				pairs.append({"node": cs, "base_pos": cs.position})
	# 顶灯的光源节点：跟着灯板一起走
	if is_light:
		var light_name := n.trim_suffix(" Panel")
		var light := _room.get_node_or_null(light_name) as Node3D
		if light != null:
			pairs.append({"node": light, "base_pos": light.position})

	_movers.append({
		"node": node,
		"base_pos": node.position,
		"base_basis": node.transform.basis,
		"target": node.position,
		"basis": node.transform.basis,
		"push": Vector3.ZERO,
		"local_aabb": _local_aabb(node),
		"dir": dir,
		"speed": _rng.randf_range(drift_speed_min, drift_speed_max) * (0.6 if is_furniture else 1.0),
		"spin": spin,
		"spin_t": 0.0,
		"axis": axis,
		"pairs": pairs,
	})


func _local_aabb(node: Node3D) -> AABB:
	var has := false
	var box := AABB()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var rel := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != node:
			if p is Node3D:
				rel = (p as Node3D).transform * rel
			p = p.get_parent()
		var b: AABB = rel * mi.get_aabb()
		box = b if not has else box.merge(b)
		has = true
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var self_box: AABB = (node as MeshInstance3D).get_aabb()
		box = self_box if not has else box.merge(self_box)
		has = true
	if not has:
		return AABB(Vector3.ZERO, Vector3.ZERO)
	return box


func _inside(pos: Vector3) -> bool:
	if _room != null and _room.has_method("contains_point"):
		# 只看水平投影：地板漂走后玩家会掉到房间高度以下，但仍要算在屋里，
		# 否则分解会提前停下。
		return bool(_room.call("contains_point", pos, true))
	return false


func _find_player() -> void:
	_player = get_tree().root.find_child("Character", true, false) as Node3D


## 墙面等部分是否已经开始裂开/散开（一旦触发就不再回到 false，读档恢复也算）。
## 扫描仪据此判断：已经裂开过的房间再进入时不用再等 5 秒。
func has_fractured() -> bool:
	return _active


## 存档：分解是否已触发、已经推进了多久
func capture_save() -> Dictionary:
	return {"active": _active, "time": _time, "elapsed": _elapsed}


func apply_save(data: Dictionary) -> void:
	_elapsed = float(data.get("elapsed", 0.0))
	if not bool(data.get("active", false)):
		return
	_start()
	var target := float(data.get("time", 0.0))
	if target <= 0.0:
		return
	# 快进到存档时的状态：用 0.2 秒步长、并临时减少分离迭代，避免读档卡顿
	var old_iterations := _iterations
	_iterations = 4
	var step := 0.2
	var count := mini(int(target / step), 600)
	for i in count:
		_process(step)
	_iterations = old_iterations
