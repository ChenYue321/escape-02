extends Node
## 玩家物品栏（逻辑层）。
##
## 这里只保存「槽位顺序 + 当前手持格」；物品本身（扫描仪、U 盘……）各自监听
## Inventory.is_held(id) 决定要不要表现为「拿在手上」：屏幕右下可见、能动、有碰撞。
## 谁先被拿起谁就是 1 号位；以后要加新物品，只要在拾取时调用 acquire(id) 即可。
##
## 规则：
##   · 手里是空的（空手 / 刚开局）时拾起物品，自动拿上它；
##   · 已经拿着东西时再捡到的新物品只进物品栏，不换手（例如拿着扫描仪捡到 U 盘）；
##   · 0 = 空手，1..n = 手拿对应槽位；点击没有物品的槽位数字不做任何事。

signal changed

const SCANNER := "scanner"
const USB_DRIVE := "usb_drive"

## 1 起的槽位号按拿起物品的先后顺序排；_order[0] 就是 1 号位。
var _order: Array[String] = []
## 0 = 空手；1.._order.size() = 手拿第几个槽位。
var _selected: int = 0


func _ready() -> void:
	add_to_group("inventory")
	add_to_group("save_state")


## 把新拾取的物品放进物品栏，返回它的槽位号（1 起）。已经有的不重复添加。
func acquire(id: String) -> int:
	var existing := _order.find(id)
	if existing >= 0:
		return existing + 1
	_order.append(id)
	if _selected == 0:
		_selected = _order.size()
	changed.emit()
	return _order.size()


## 物品离开物品栏（例如 U 盘被插进电脑）。后面的槽位依次前移、编号减一；
## 若它原本正拿在手上，手变空。
func remove_item(id: String) -> void:
	var idx := _order.find(id)
	if idx < 0:
		return
	_order.remove_at(idx)
	if _selected == idx + 1:
		_selected = 0
	elif _selected > idx + 1:
		_selected -= 1
	changed.emit()


## 直接指定手持格：0 = 空手，1..n = 对应槽位。超出范围忽略。
func select(slot: int) -> void:
	if slot < 0 or slot > _order.size():
		return
	if slot == _selected:
		return
	_selected = slot
	changed.emit()


## 数字键处理：0 = 空手；1..n = 选对应槽位，没有那个物品就忽略。返回是否处理了。
func select_digit(digit: int) -> bool:
	if digit < 0:
		return false
	if digit == 0:
		select(0)
		return true
	if digit > _order.size():
		return false
	select(digit)
	return true


func selected_slot() -> int:
	return _selected


## 当前手里的物品 id；空手时为 ""。
func held_id() -> String:
	if _selected >= 1 and _selected <= _order.size():
		return _order[_selected - 1]
	return ""


func is_held(id: String) -> bool:
	return _selected >= 1 and _selected <= _order.size() and _order[_selected - 1] == id


func has_item(id: String) -> bool:
	return _order.has(id)


## 1 起的槽位号；不在物品栏返回 0。
func slot_of(id: String) -> int:
	var idx := _order.find(id)
	return idx + 1 if idx >= 0 else 0


func item_count() -> int:
	return _order.size()


func item_at(slot: int) -> String:
	if slot >= 1 and slot <= _order.size():
		return _order[slot - 1]
	return ""


## 物品栏顺序（副本，HUD 用）。
func items() -> Array[String]:
	return _order.duplicate()


# —— 存档（save_game.gd 通过 save_state 组调用）——

## 固定键：节点始终挂在主场景根下，用固定键避免将来改名/挪位置后读不回。
func save_key() -> String:
	return "inventory"


func capture_save() -> Dictionary:
	return {"order": _order.duplicate(), "selected": _selected}


func apply_save(data: Dictionary) -> void:
	var saved_order: Array[String] = []
	var raw = data.get("order", [])
	if raw is Array:
		for id in raw:
			var s := str(id)
			if s != "" and not saved_order.has(s):
				saved_order.append(s)
	_order = saved_order
	_selected = clampi(int(data.get("selected", 0)), 0, _order.size())
	changed.emit()
