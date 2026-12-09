extends SceneTree

## 运行时冒烟检查：把 main.tscn 真正实例化起来，查那些静态扫描查不到的东西。
##
## 用法（必须走 headless，不要用编辑器里跑）：
##   godot --headless --path . --script _check_warnings.gd
## 退出码 0 = 全过，1 = 有问题。
##
## 检查项：
## 1. 主场景能实例化（脚本报错 / 坏引用在这一步就会打到 stderr）
## 2. 关键分组齐全：room_info / held_scanner / save_state
## 3. 房间归属：用房间自身包围盒中心反查 find_for_point，必须命中同一个房间
##    —— 扫描仪就是靠这个判定“来过哪个房间”，错一个 SYNC 就会读错数据
## 4. HUD 尺寸：UIRoot 必须铺满根视口
## 5. 字幕换行：设一段长文本后必须真的折成多行
##
## 注意：名字是历史遗留。原来这里查 Node.get_configuration_warnings()，
## 但那个接口在 Godot 4.7 运行时的 Node 上不存在（只在编辑器里由脚本
## 覆写 _get_configuration_warnings 产生），所以整段删掉了。

var _problems: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	_problems.append(msg)


func _run() -> void:
	var packed := load("res://Scenes/main.tscn") as PackedScene
	if packed == null:
		_fail("主场景加载失败：res://Scenes/main.tscn")
		return _finish()

	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	# 等两帧：让 _ready 里的包围盒计算、视口尺寸、布局都落定
	await process_frame
	await process_frame

	_check_groups()
	_check_rooms()
	_check_hud(scene)
	await _check_subtitle(scene)
	_finish()


func _check_groups() -> void:
	var rooms := get_nodes_in_group("room_info")
	if rooms.size() < 4:
		_fail("room_info 分组只有 %d 个房间" % rooms.size())
	var scanners := get_nodes_in_group("held_scanner")
	if scanners.size() != 1:
		_fail("held_scanner 分组应该有 1 个，实际 %d" % scanners.size())
	var savers := get_nodes_in_group("save_state")
	if savers.size() < 3:
		_fail("save_state 分组只有 %d 个节点" % savers.size())
	print("分组: room_info=%d held_scanner=%d save_state=%d"
		% [rooms.size(), scanners.size(), savers.size()])


func _check_rooms() -> void:
	for room in get_nodes_in_group("room_info"):
		var bounds: AABB = room.call("get_bounds")
		if bounds.size == Vector3.ZERO:
			_fail("%s: 房间包围盒为空（网格还没算出来？）" % room.name)
			continue
		var hit: Node = room.call("find_for_point", bounds.get_center())
		if hit != room:
			_fail("%s: 包围盒中心反查命中 %s"
				% [room.name, "null" if hit == null else hit.name])
	print("房间归属: 全部按包围盒中心反查完成")


func _check_hud(scene: Node) -> void:
	var hud := scene.get_node_or_null("HUD")
	if hud == null:
		_fail("找不到 HUD")
		return
	var ui := hud.get_node_or_null("UIRoot") as Control
	if ui == null:
		_fail("HUD/UIRoot 缺失")
		return
	var view := root.get_visible_rect().size
	if not is_equal_approx(ui.size.x, view.x) or not is_equal_approx(ui.size.y, view.y):
		_fail("HUD/UIRoot 尺寸 %s 没有铺满视口 %s" % [ui.size, view])
	print("HUD: UIRoot size=%s mouse_filter=%d" % [ui.size, ui.mouse_filter])


func _check_subtitle(scene: Node) -> void:
	var sub := scene.get_node_or_null("HUD/UIRoot/Subtitle") as Label
	if sub == null:
		_fail("HUD/UIRoot/Subtitle 缺失")
		return
	if sub.autowrap_mode == TextServer.AUTOWRAP_OFF:
		_fail("字幕 autowrap_mode = OFF，长句不会折行")
	var long_line := "A fairly long subtitle line so we can see whether wrapping has a real width to work with. "
	long_line = long_line.repeat(3)
	sub.text = long_line
	sub.visible = true
	await process_frame
	await process_frame
	if sub.get_line_count() < 2:
		_fail("字幕没有折行：size=%s line_count=%d" % [sub.size, sub.get_line_count()])
	print("字幕: autowrap=%d size=%s line_count=%d"
		% [sub.autowrap_mode, sub.size, sub.get_line_count()])


func _finish() -> void:
	print("=== 冒烟检查 ===")
	if _problems.is_empty():
		print("全部通过")
		quit(0)
		return
	for line in _problems:
		print("  [问题] %s" % line)
	print("共 %d 个问题" % _problems.size())
	quit(1)
