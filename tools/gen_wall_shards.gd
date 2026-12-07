extends SceneTree

## 生成 Part b 三面墙的"碎裂"分块：把墙面随机切成不规则凸多边形（三角形/四边形/五边形），
## 每块向内缩 GAP 形成裂缝、沿法线做一点随机深浅，再挤成有厚度的棱柱，存成独立 .res 网格。
## 用法：godot --headless --path . --script res://tools/_gen_shards.gd
## 输出：res://models/shatter_*.res + 最后打印 JSON（节点名 / 位置 / 网格路径）

const OUT_DIR := "res://models"
## 每块向内缩进多少（裂缝宽度 = 2 * GAP）
const GAP := 0.0
## 每块沿法线方向的随机深浅
const DEPTH_JITTER := 0.0
## 是否生成棱柱的侧壁。现阶段不要任何可见接缝，所以只保留正反两个面：
## 侧壁是垂直于墙面的薄片，即使两块严丝合缝，边缘也会在接缝处露出一条受光的细线。
const BUILD_SIDES := false
## 太小的块不要（平方米）
const MIN_AREA := 0.12
## 随机切割的最小弦长（米）
const MIN_CHORD := 0.35

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var walls := [
		{"slug": "wall5", "label": "Wall 5", "surface": "wall", "axis": "z", "center": Vector3(7.25, 1.7, 23.6),
			"u": 9.52, "v": 3.4, "t": 0.1, "seed": 20251205, "count": 12},
		{"slug": "wall6", "label": "Wall 6", "surface": "wall", "axis": "x", "center": Vector3(12.05, 1.7, 20.55),
			"u": 6.12, "v": 3.4, "t": 0.1, "seed": 77103, "count": 10},
		{"slug": "header", "label": "Wall 1 Header 2", "surface": "wall", "axis": "x", "center": Vector3(2.45, 3.2, 20.55),
			"u": 6.12, "v": 0.4, "t": 0.1, "seed": 5501, "count": 6},
		{"slug": "floor", "label": "Floor 2", "surface": "floor", "axis": "y", "center": Vector3(7.25, 0.0, 20.55),
			"u": 9.52, "v": 6.0, "t": 0.1, "seed": 31415, "count": 9},
		{"slug": "ceiling", "label": "Ceiling 2", "surface": "ceiling", "axis": "y", "center": Vector3(7.25, 3.44, 20.55),
			"u": 9.52, "v": 6.0, "t": 0.1, "seed": 27182, "count": 9},
	]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var out: Array = []
	for w in walls:
		rng.seed = int(w["seed"])
		var count: int = int(w["count"])
		var polys := _shatter(float(w["u"]), float(w["v"]), count)
		var index := 0
		for poly in polys:
			var inner := _inset(poly, GAP)
			if inner.size() < 3:
				continue
			if _area(inner) < MIN_AREA * 0.25:
				continue
			index += 1
			var c := _centroid(inner)
			var jitter := rng.randf_range(-DEPTH_JITTER, DEPTH_JITTER)
			var mesh := _build_prism(inner, float(w["t"]), str(w["axis"]), c)
			var path := "%s/shatter_%s_%02d.res" % [OUT_DIR, w["slug"], index]
			var err := ResourceSaver.save(mesh, path)
			if err != OK:
				printerr("save failed ", path, " err ", err)
				quit(1)
				return
			var pos: Vector3 = (w["center"] as Vector3) + _map(c, 0.0, str(w["axis"])) \
				+ _map(Vector2.ZERO, jitter, str(w["axis"]))
			out.append({
				"label": w["label"], "slug": w["slug"], "surface": w["surface"], "index": index,
				"pos": [pos.x, pos.y, pos.z], "path": path,
				"verts": inner.size(), "area": _area(inner),
			})
		print("%s: %d shards" % [w["label"], index])
	print("SHARD_JSON:" + JSON.stringify(out))
	quit(0)


## 把矩形随机切成 count 块凸多边形
func _shatter(w: float, h: float, count: int) -> Array:
	var rect := PackedVector2Array([
		Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5),
		Vector2(w * 0.5, h * 0.5), Vector2(-w * 0.5, h * 0.5),
	])
	var polys: Array = [rect]
	while polys.size() < count:
		# 每次切当前面积最大的一块，块大小更均匀
		var best := 0
		var best_area := 0.0
		for i in polys.size():
			var a := _area(polys[i])
			if a > best_area:
				best_area = a
				best = i
		var parts := _split(polys[best])
		if parts.is_empty():
			break
		polys[best] = parts[0]
		polys.append(parts[1])
	return polys


func _split(poly: PackedVector2Array) -> Array:
	for attempt in 80:
		var a := _boundary_point(poly)
		var b := _boundary_point(poly)
		var dir := b - a
		if dir.length() < MIN_CHORD:
			continue
		var n := dir.orthogonal().normalized()
		var d := n.dot(a)
		var s1 := _clip_half(poly, n, d)
		var s2 := _clip_half(poly, -n, -d)
		if s1.size() < 3 or s2.size() < 3:
			continue
		if _area(s1) < MIN_AREA or _area(s2) < MIN_AREA:
			continue
		return [_ccw(s1), _ccw(s2)]
	return []


func _boundary_point(poly: PackedVector2Array) -> Vector2:
	var i := rng.randi_range(0, poly.size() - 1)
	var a := poly[i]
	var b := poly[(i + 1) % poly.size()]
	return a.lerp(b, rng.randf_range(0.1, 0.9))


## 保留 n·p <= d 的那半
func _clip_half(poly: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var cur := poly[i]
		var nxt := poly[(i + 1) % poly.size()]
		var dc := n.dot(cur) - d
		var dn := n.dot(nxt) - d
		if dc <= 0.0:
			out.append(cur)
		if (dc < 0.0 and dn > 0.0) or (dc > 0.0 and dn < 0.0):
			out.append(cur.lerp(nxt, dc / (dc - dn)))
	return out


func _ccw(poly: PackedVector2Array) -> PackedVector2Array:
	if _area(poly) >= 0.0:
		return poly
	var rev := PackedVector2Array()
	for i in range(poly.size() - 1, -1, -1):
		rev.append(poly[i])
	return rev


func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		a += p.x * q.y - q.x * p.y
	return a * 0.5


func _centroid(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / float(poly.size())


## 每条边向内推 d，再求相邻偏移线的交点
func _inset(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var normals: Array = []
	var consts: Array = []
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var dir := (b - a).normalized()
		var inward := Vector2(-dir.y, dir.x)
		normals.append(inward)
		consts.append(inward.dot(a) + d)
	var out := PackedVector2Array()
	for i in n:
		var n1: Vector2 = normals[i]
		var d1: float = consts[i]
		var n2: Vector2 = normals[(i + 1) % n]
		var d2: float = consts[(i + 1) % n]
		var det := n1.x * n2.y - n1.y * n2.x
		if absf(det) < 1e-6:
			return poly
		out.append(Vector2((d1 * n2.y - d2 * n1.y) / det, (n1.x * d2 - n2.x * d1) / det))
	return out


## 凸多边形对应的棱柱网格（以质心为原点）。法线按面显式给出，
## 不用 generate_normals()：它会把共位的顶点合并平均，导致平坦墙面出现明暗分块。
func _build_prism(poly: PackedVector2Array, t: float, axis: String, c: Vector2) -> ArrayMesh:
	var h := t * 0.5
	var front := _map_dir(Vector3(0, 0, 1), axis)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 正面
	for i in range(1, poly.size() - 1):
		_tri(st, poly[0], poly[i], poly[i + 1], c, h, axis, front)
	# 背面（反向）
	for i in range(1, poly.size() - 1):
		_tri(st, poly[0], poly[i + 1], poly[i], c, -h, axis, -front)
	if BUILD_SIDES:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var dir := (b - a).normalized()
			var side_n := _map_dir(Vector3(dir.y, -dir.x, 0.0), axis)
			_quad(st, a, b, c, h, axis, side_n)
	# 材质带法线贴图，必须有切线，否则法线贴图无法正确重建、整面墙会变暗
	st.generate_tangents()
	return st.commit()


func _map(uv: Vector2, w: float, axis: String) -> Vector3:
	if axis == "z":
		return Vector3(uv.x, uv.y, w)
	if axis == "y":
		return Vector3(uv.x, w, -uv.y)
	return Vector3(w, uv.y, -uv.x)


func _map_dir(v: Vector3, axis: String) -> Vector3:
	if axis == "z":
		return v
	if axis == "y":
		return Vector3(v.x, v.z, -v.y)
	return Vector3(v.z, v.y, -v.x)


func _vert(st: SurfaceTool, uv: Vector2, w: float, c: Vector2, axis: String, n: Vector3) -> void:
	st.set_normal(n)
	# 平面 UV（米）；triplanar 采样不看它，但生成切线需要它
	st.set_uv(uv)
	st.add_vertex(_map(uv - c, w, axis))


func _tri(st: SurfaceTool, a: Vector2, b: Vector2, c2: Vector2, c: Vector2, w: float, axis: String, n: Vector3) -> void:
	_vert(st, a, w, c, axis, n)
	_vert(st, b, w, c, axis, n)
	_vert(st, c2, w, c, axis, n)


func _quad(st: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, h: float, axis: String, n: Vector3) -> void:
	_vert(st, a, h, c, axis, n)
	_vert(st, a, -h, c, axis, n)
	_vert(st, b, -h, c, axis, n)
	_vert(st, a, h, c, axis, n)
	_vert(st, b, -h, c, axis, n)
	_vert(st, b, h, c, axis, n)
