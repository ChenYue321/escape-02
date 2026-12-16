extends StaticBody3D

## 书桌上的扫描仪拾取点。按 E 后隐藏桌面模型，并让 HeldScanner 显示手持视图。
## 拾取后碰撞层归零，不再挡住/抢占其他交互。

@export var scanner_path: NodePath = NodePath("../Scanner")

var _picked: bool = false


func _ready() -> void:
	add_to_group("save_state")


func interact(_user: Node3D) -> void:
	if _picked:
		return
	_pick_up()
	if _user != null and _user.has_method("flash_subtitle"):
		_user.call("flash_subtitle", "Scanner active — it reads the room you are in", 4.5)


func interact_prompt() -> String:
	return "pick up the scanner"


## 存档：拾取状态（读档后桌面模型保持隐藏、手持视图保持显示）
func capture_save() -> Dictionary:
	return {"picked": _picked}


func apply_save(data: Dictionary) -> void:
	if bool(data.get("picked", false)):
		_pick_up()


func _pick_up() -> void:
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
	# 放进物品栏：若是空手状态会自动拿起它；之后由物品栏的当前格决定是否「拿在手上」。
	var inv := get_tree().get_first_node_in_group("inventory")
	if inv != null and inv.has_method("acquire"):
		inv.call("acquire", "scanner")
