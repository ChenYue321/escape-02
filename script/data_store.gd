extends Node
## 电脑的「已吸收数据」存储（通用一次性数据钥匙的接收端）。
##
## U 盘这类数据钥匙插到底后会被电脑吸收：物理实体消失，但数据留在电脑里。
## 每吸收一份数据就把它的 data_id 记进这里（例如 "observation_room"）；
## 房间/程序的启动闸门查的是「电脑里有没有这份数据」，而不是「U 盘还插没插着」。
##
## 复用方式：USBPort 在 _ready 里会自动在它的父节点（Computer）下挂一个本脚本的
## 节点 "DataStore"，也可以手动放一个并把端口的 data_store_path 指过来；
## 新钥匙只要在 usb_drive.gd 上把导出变量 data_id 改成自己的标记即可。
## 存档：group save_state，save_key() 返回 save_id（默认 "computer_data"）。

signal data_stored(data_id: String)

## 存档固定键：节点挂在 Computer 下，用固定键避免以后挪位置读不回。
@export var save_id: String = "computer_data"

var _stored: Array[String] = []


func _ready() -> void:
	add_to_group("data_store")
	add_to_group("save_state")


## 写入一份已吸收的数据；已经有同样的数据时返回 false，不重复记。
func store_data(data_id: String) -> bool:
	if data_id == "" or _stored.has(data_id):
		return false
	_stored.append(data_id)
	data_stored.emit(data_id)
	return true


func has_data(data_id: String) -> bool:
	return data_id != "" and _stored.has(data_id)


func stored_data() -> Array[String]:
	return _stored.duplicate()


# —— 存档（save_game.gd 通过 save_state 组调用）——

func save_key() -> String:
	return save_id


func capture_save() -> Dictionary:
	return {"data": _stored.duplicate()}


func apply_save(data: Dictionary) -> void:
	_stored.clear()
	var raw = data.get("data", [])
	if raw is Array:
		for item in raw:
			var id := str(item)
			if id != "" and not _stored.has(id):
				_stored.append(id)
