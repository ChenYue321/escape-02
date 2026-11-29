extends StaticBody3D

## 电脑的交互碰撞：坐着时由 ScreenTrance 打开 layer 2，站着时 layer 0。
## 玩家对准屏幕按 E，走到这里再通知 ScreenTrance 开始贴近/进入屏幕内容。

var trance: Node


func interact(_user: Node3D) -> void:
	if trance != null and trance.has_method("begin_screen"):
		trance.call("begin_screen")


func interact_prompt() -> String:
	return "Use computer"
