extends StaticBody3D

## 主机右侧 USB 口的交互体：只有手里正拿着 U 盘（usb_drive.can_insert()）时才打开碰撞层 2、
## 才通过 can_interact() 被玩家当作交互目标；唯一的交互是插入 U 盘，没有别的功能。
## 插入开始 / 插着 / 吸收后被拿开时 can_interact() 立刻变 false，玩家当场丢掉焦点，
## 不会在宽限期里留下一个空的 [E] 提示。
## 插入动作本身由 usb_drive.gd 负责（从镜头右下飞向 inserted_world_transform（世界坐标））。
##
## 「一次性数据钥匙」流程（端口侧，配置好即可复用）：
##   drive.insert() → U 盘插到底发 insert_completed → 等 absorb_delay 秒 → drive.absorb()
##   → U 盘解离被吸进端口，发 absorbed(data_id) → 把 data_id 记进电脑的 DataStore，接口空出。
## 新端口 / 新钥匙只要沿用 usb_drive.gd 的 insert() / absorb() / insert_completed / absorbed
## 这组接口，并让 data_store_path 指向自己的 DataStore（留空则自动在父节点 Computer 下建
## 一个名为 DataStore 的节点）就能复用整套流程。

const DataStoreScript := preload("res://script/data_store.gd")

## U 盘路径（相对本端口节点）；端口接受它携带的 data_id。
@export var usb_path: NodePath
## 接收「已吸收数据」的电脑存储节点；留空 = 用父节点（Computer）下名为 DataStore 的节点，没有就新建。
@export var data_store_path: NodePath = NodePath("")
## 插到底之后停留多久才开始吸收（秒）：留一点点「插稳了」的停顿。
@export var absorb_delay: float = 0.35

## 端口把一份数据吸收进电脑后发出（供别的系统监听，不依赖 U 盘节点是否还在）。
signal data_absorbed(data_id: String)

var _drive: Node
var _store: Node
var _absorb_pending: bool = false


func _ready() -> void:
	_drive = get_node_or_null(usb_path)
	collision_layer = 0
	collision_mask = 0
	_store = _ensure_store()
	if _drive != null:
		if _drive.has_signal("insert_completed"):
			_drive.connect("insert_completed", Callable(self, "_on_drive_insert_completed"))
		if _drive.has_signal("absorbed"):
			_drive.connect("absorbed", Callable(self, "_on_drive_absorbed"))


func _physics_process(_delta: float) -> void:
	collision_layer = 2 if _can_insert() else 0


func _can_insert() -> bool:
	return _drive != null and is_instance_valid(_drive) and _drive.has_method("can_insert") \
		and bool(_drive.call("can_insert"))


## 玩家焦点判定用：只有拿着 U 盘时这个接口才算可交互；其余状态一律不是目标。
func can_interact() -> bool:
	return _can_insert()


func interact(_user: Node3D) -> void:
	if _can_insert() and _drive.has_method("insert"):
		_drive.call("insert")


func interact_prompt() -> String:
	return "Insert the USB drive" if _can_insert() else ""


## 找到（或自动创建）本机电脑的 DataStore：数据存进电脑，不跟着 U 盘走。
func _ensure_store() -> Node:
	if data_store_path != NodePath(""):
		var configured := get_node_or_null(data_store_path)
		if configured != null:
			return configured
	var host := get_parent()
	if host == null:
		return null
	var existing := host.get_node_or_null("DataStore")
	if existing != null and existing.has_method("store_data"):
		return existing
	var store: Node = DataStoreScript.new()
	store.name = "DataStore"
	# 端口在 _ready 里被调用时，父节点 Computer 往往还在「摆放子节点」的忙碌状态，
	# 直接 add_child 会被引擎拒绝（Parent node is busy setting up children），所以延迟到本帧末尾。
	host.add_child.call_deferred(store)
	return store


## U 盘插到底了：稍等片刻，然后让电脑把它吸进去。
func _on_drive_insert_completed() -> void:
	if _absorb_pending or _drive == null or not is_instance_valid(_drive):
		return
	if not _drive.has_method("absorb"):
		return
	_absorb_pending = true
	await get_tree().create_timer(absorb_delay).timeout
	_absorb_pending = false
	if not is_inside_tree() or _drive == null or not is_instance_valid(_drive):
		return
	_drive.call("absorb")


## U 盘被吸收完毕：数据留在电脑里（DataStore），物理接口空出。
func _on_drive_absorbed(data_id: String) -> void:
	if _store != null and is_instance_valid(_store) and _store.has_method("store_data"):
		_store.call("store_data", data_id)
	data_absorbed.emit(data_id)
