extends StaticBody3D

## 桌上 U 盘的拾取交互点（碰撞层 2，只给玩家视线检测用）。
## 按 E 交给父节点 usb_drive.gd 播「飞向镜头右下」的拾取动画；拾起后自己就关掉碰撞层。

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0


func interact(_user: Node3D) -> void:
	var drive := get_parent()
	if drive != null and drive.has_method("pick_up"):
		drive.call("pick_up")


func interact_prompt() -> String:
	var drive := get_parent()
	if drive == null or not drive.has_method("can_pick_up"):
		return "Pick up the USB drive"
	if bool(drive.call("can_pick_up")):
		return "Pick up the USB drive"
	return ""
