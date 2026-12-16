extends StaticBody3D

## 主机右侧 USB 口的交互体：只有手里正拿着 U 盘（usb_drive.can_insert()）时才打开碰撞层 2，
## 这样平时看这个口什么提示都没有，拿着 U 盘对着它才会出现 [E] Insert the USB drive。
## 插入动作本身由 usb_drive.gd 负责（从镜头右下飞向 inserted_world_transform（世界坐标））。

@export var usb_path: NodePath

var _drive: Node


func _ready() -> void:
	_drive = get_node_or_null(usb_path)
	collision_layer = 0
	collision_mask = 0


func _physics_process(_delta: float) -> void:
	collision_layer = 2 if _can_insert() else 0


func _can_insert() -> bool:
	return _drive != null and is_instance_valid(_drive) and _drive.has_method("can_insert") \
		and bool(_drive.call("can_insert"))


func interact(_user: Node3D) -> void:
	if _can_insert() and _drive.has_method("insert"):
		_drive.call("insert")


func interact_prompt() -> String:
	return "Insert the USB drive" if _can_insert() else ""
