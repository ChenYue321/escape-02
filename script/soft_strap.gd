@tool
extends Path3D

## 软质束带：一端固定在 Path3D 的原点，另一端沿曲线飘出去。
## 参考 wire.gd 的做法：沿 Curve3D 采样出一圈截面，再连成三角面；
## 这里用扁平截面（宽 × 厚），并在运行时让自由端轻轻飘动。
##
## 曲线来源：如果节点上已经有手动编辑过的 Curve3D（点数量 >= 2），就直接用它；
## 只有在没有曲线时，才按 curl / length_scale / bend_heading 生成一条默认曲线。
## 在编辑器里改完曲线点后，点 Inspector 上的 "Refresh Strap" 重新生成网格。

## 带子宽度（米）
@export var width: float = 0.07
## 带子厚度（米）
@export var thickness: float = 0.012
## 沿曲线的分段数
@export var rings: int = 20
## 自由端飘动幅度（米），0 = 静止
@export var flutter: float = 0.05
## 飘动速度（圈/秒）
@export var flutter_speed: float = 0.22
## 弯曲程度，越大甩得越远
@export var curl: float = 1.0
## 整条带子的长度倍率（1.0 = 原始长度）
@export var length_scale: float = 1.0
## 弯曲方向（绕 Y 轴旋转，度）：让几条带子甩向不同方向
@export var bend_heading: float = 0.0
## 相位，避免几条带子同步飘
@export var phase: float = 0.0

@export_tool_button("Refresh Strap", "Reload") var refresh_button: Callable:
	get:
		return refresh

var _base: PackedVector3Array = []
var _time: float = 0.0
var _mesh_instance: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	if curve == null or curve.point_count < 2:
		_build_curve()
	# 编辑器里拖曲线点时自动重建网格（运行时靠 flutter 自己刷新，不能连这个信号）
	if Engine.is_editor_hint() and curve != null and not curve.changed.is_connected(refresh):
		curve.changed.connect(refresh)
	refresh()


## 重新读取当前曲线并重建网格（编辑器里改完曲线点后调用）
func refresh() -> void:
	if curve == null or curve.point_count < 2:
		return
	_base = PackedVector3Array()
	for i in range(curve.point_count):
		_base.append(curve.get_point_position(i))
	_ensure_mesh()
	_generate()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or flutter <= 0.0:
		return
	_time += delta
	_apply_flutter()
	_generate()


## 曲线：从原点（固定在床上的一端）向外、向上卷出去
func _build_curve() -> void:
	var c := Curve3D.new()
	var k := clampf(curl, 0.1, 4.0)
	var s := maxf(length_scale, 0.1)
	var base := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.01, -0.02, -0.07 * k),
		Vector3(0.03, 0.03, -0.15 * k),
		Vector3(-0.02, 0.13, -0.23 * k),
		Vector3(0.03, 0.25, -0.31 * k),
	]
	var h := deg_to_rad(bend_heading)
	var ch := cos(h)
	var sh := sin(h)
	for p: Vector3 in base:
		var q := p * s
		c.add_point(Vector3(q.x * ch + q.z * sh, q.y, -q.x * sh + q.z * ch))
	curve = c


func _apply_flutter() -> void:
	var count := _base.size()
	if count < 2:
		return
	for i in range(count):
		var t := float(i) / float(count - 1)
		# 固定端不动，越靠自由端幅度越大
		var w := t * t
		var offset := Vector3(
			sin(_time * flutter_speed * TAU + t * 4.0 + phase) * flutter * w,
			cos(_time * flutter_speed * TAU * 1.3 + t * 3.0 + phase) * flutter * 0.7 * w,
			sin(_time * flutter_speed * TAU * 0.8 + t * 2.0 + phase * 1.7) * flutter * 0.5 * w)
		curve.set_point_position(i, _base[i] + offset)


func _ensure_mesh() -> void:
	_mesh_instance = get_node_or_null("StrapMesh") as MeshInstance3D
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "StrapMesh"
		add_child(_mesh_instance)
		if get_tree() != null and get_tree().edited_scene_root != null:
			_mesh_instance.owner = get_tree().edited_scene_root
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.08, 0.082, 0.09)
		_material.roughness = 0.72
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_instance.material_override = _material


func _generate() -> void:
	if curve == null or curve.point_count < 2:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length := curve.get_baked_length()
	var half_w := width * 0.5
	var half_t := thickness * 0.5
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in range(rings + 1):
		var t := float(i) / float(rings)
		var distance := t * length
		var pos := curve.sample_baked(distance)
		var next_pos := curve.sample_baked(minf(distance + 0.01, length))
		var tangent := (next_pos - pos).normalized()
		if tangent.length_squared() < 0.25:
			tangent = Vector3.FORWARD
		var up := Vector3.UP
		if absf(tangent.dot(up)) > 0.99:
			up = Vector3.BACK
		var side := tangent.cross(up).normalized()
		var normal := side.cross(tangent).normalized()
		for corner: Vector2 in corners:
			var n := (side * corner.x + normal * corner.y).normalized()
			var offset := side * (corner.x * half_w) + normal * (corner.y * half_t)
			st.set_normal(n)
			st.add_vertex(pos + offset)
	for i in range(rings):
		for j in range(4):
			var a := i * 4 + j
			var b := i * 4 + (j + 1) % 4
			var c := (i + 1) * 4 + (j + 1) % 4
			var d := (i + 1) * 4 + j
			st.add_index(a)
			st.add_index(b)
			st.add_index(c)
			st.add_index(a)
			st.add_index(c)
			st.add_index(d)
	_mesh_instance.mesh = st.commit()
