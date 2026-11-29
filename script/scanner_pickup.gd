extends StaticBody3D

## 书桌上的扫描仪拾取点。按 E 后隐藏桌面模型，并让 HeldScanner 显示手持视图。
## 拾取后碰撞层归零，不再挡住/抢占其他交互。

@export var scanner_path: NodePath = NodePath("../Scanner")

var _picked: bool = false


func interact(_user: Node3D) -> void:
	if _picked:
		return
	_picked = true
	collision_layer = 0
	var scanner := get_node_or_null(scanner_path)
	if scanner is Node3D:
		(scanner as Node3D).visible = false
	var held := get_tree().get_first_node_in_group("held_scanner")
	if held != null and held.has_method("show_scanner"):
		held.call("show_scanner")


func interact_prompt() -> String:
	return "pick up the scanner"
