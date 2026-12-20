extends Control

const SceneNodes := preload("res://script/scene_nodes.gd")

## 电脑主页面：FACILITY CONTROL。
## 时间/日期取运行设备的本地时间；时间精确到秒。

const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN",
	"JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

const FILE_NORMAL_COLOR := Color(0.514, 0.851, 0.584, 1.0)
const FILE_HOVER_COLOR := Color(0.0275, 0.0627, 0.0353, 1.0)
const GREEN := Color(0.271, 0.659, 0.353, 1.0)
const ERROR_RED := Color(0.92, 0.28, 0.25, 1.0)
## 有 SYNC 逻辑的房间在完成 SYNC 之前，ENABLE/DISABLE 以暗色锁定显示、点击无效
const ACTION_LOCKED_COLOR := Color(0.514, 0.851, 0.584, 0.32)
const EXE_STATUS_MENU_SCENE := "res://Scenes/ui/exe_status_menu.tscn"
const HOVER_BUTTON_GROUP := "bordered_hover_buttons"
## 初始房间的 exe：一开始就在列表里，只读、没有 DISABLE / SYNC 等操作
const INITIAL_ROOM_EXE := "initial_room.exe"
## 楼梯间在走廊尽头，和 storage / observation 一样是一条独立 exe 行
const STAIRWELL_EXE := "stairwell.exe"
## 主列表每行占的高度：折叠时 476~766 正好整行塞下 5 个 exe。
const MAIN_ROW_PITCH := 58.0
## 主页面默认布局：三张卡片下方放 EXECUTABLES
const MAIN_TITLE_TOP_NORMAL := 440.0
const MAIN_LIST_TOP_NORMAL := 476.0
const MAIN_LIST_BOTTOM_NORMAL := 766.0
## 展开后收起三张卡片：标题贴到 HeaderLine 下方，列表区向上扩，一屏正好看到 9 整行
const MAIN_TITLE_TOP_EXPANDED := 170.0
const MAIN_LIST_TOP_EXPANDED := 214.0
const MAIN_LIST_BOTTOM_EXPANDED := 736.0
## 展开模式每页显示的行数：522px 正好 9 整行，超出的行用底部分页页脚翻页。
const EXPANDED_ROWS_PER_PAGE := 9
## 折叠模式主列表右侧自绘滚动条的宽度（贴住滚动区域右缘内侧；展开模式不显示滚动条）
const SCROLLBAR_WIDTH := 12.0
## exe 状态详情子页里，复用同一个 ExeStatusMenu，摆在这个位置（行内标签/按钮从控件顶部开始）
const DETAIL_MENU_POS := Vector2(70.0, 238.0)

## 打开/返回时，卡片内容和标题副标题用完全相同的时长，保证同时结束
const FOLDER_OPEN_FADE := 0.5
const FOLDER_CLOSE_FADE := 0.35
## 展开/收起主页面 EXECUTABLES 的过渡：
## - 展开：三张卡片先渐隐，EXECUTABLES 块略微延迟后上移，避免标题压过还没消失的卡片
## - 收起：EXECUTABLES 块先下移回位，等它滑出卡片区域后三张卡片再渐显
const MAIN_EXPAND_CARD_FADE := 0.20
const MAIN_EXPAND_SLIDE_DELAY := 0.10
const MAIN_EXPAND_SLIDE_TIME := 0.38
const MAIN_COLLAPSE_SLIDE_TIME := 0.40
const MAIN_COLLAPSE_CARD_DELAY := 0.28
const MAIN_COLLAPSE_CARD_FADE := 0.22

## observation_room.exe 在 U 盘没插进电脑时拒绝启动：红字闪三遍（节奏同 SYNC 的警告闪）后消失。
## 数据在 U 盘里，没插 U 盘的终端「拿不到」这个房间。
const USB_NO_DATA_TEXT := "[NO RELEVANT DATA]"
const USB_NO_DATA_BLINKS := 3
const USB_NO_DATA_HALF := 0.22
## 观察室程序要查的数据标记（U 盘 data_id 就是它；被吸收后由 USBPort 写进电脑 DataStore）。
const OBSERVATION_DATA_ID := "observation_room"

@onready var _time: Label = $Time
@onready var _date: Label = $Date
@onready var _content: Control = $Content
@onready var _folder_content: Control = $FolderContent
@onready var _records_content: Control = $RecordsContent
@onready var _records_list: VBoxContainer = $RecordsContent/RecordsList
@onready var _file_hover: ColorRect = $FolderContent/FileHover
@onready var _file_name: Label = $FolderContent/FileName
@onready var _file_status: Label = $FolderContent/FileStatus
@onready var _storage_file_hover: ColorRect = $FolderContent/StorageFileHover
@onready var _storage_file_name: Label = $FolderContent/StorageFileName
@onready var _storage_file_status: Label = $FolderContent/StorageFileStatus
@onready var _sub_divider: ColorRect = $FolderContent/SubDivider
@onready var _subtitle: Label = $FolderSubtitle
@onready var _back: Label = $BackButton
@onready var _access_status: Control = $AccessStatus
@onready var _cards: Array[Control] = [
	$Content/EnvironmentCard,
	$Content/RecordsCard,
	$Content/ProcessesCard,
]
@onready var _executables_label: Label = $Content/Executables
@onready var _expand_button: Button = $Content/ExpandButton
@onready var _object_count_label: Label = $Content/ObjectCount
@onready var _main_hover: ColorRect = $Content/MainFileHover
@onready var _main_file_name: Label = $Content/MainFileName
@onready var _main_action_box: Panel = $Content/MainActionBox
@onready var _main_action_label: Label = $Content/MainActionBox/Label
@onready var _main_sub_divider: ColorRect = $Content/MainSubDivider
@onready var _storage_main_hover: ColorRect = $Content/StorageMainFileHover
@onready var _storage_main_file_name: Label = $Content/StorageMainFileName
@onready var _storage_main_action_box: Panel = $Content/StorageMainActionBox
@onready var _storage_main_action_label: Label = $Content/StorageMainActionBox/Label
@onready var _storage_main_confirm_button: Button = $Content/StorageMainConfirmButton
@onready var _storage_main_sub_divider: ColorRect = $Content/StorageMainSubDivider
@onready var _observation_file_hover: ColorRect = $FolderContent/ObservationFileHover
@onready var _observation_file_name: Label = $FolderContent/ObservationFileName
@onready var _observation_file_status: Label = $FolderContent/ObservationFileStatus
@onready var _initial_file_hover: ColorRect = $FolderContent/InitialFileHover
@onready var _initial_file_name: Label = $FolderContent/InitialFileName
@onready var _initial_file_status: Label = $FolderContent/InitialFileStatus
@onready var _initial_main_hover: ColorRect = $Content/InitialMainFileHover
@onready var _initial_main_file_name: Label = $Content/InitialMainFileName
@onready var _initial_main_sub_divider: ColorRect = $Content/InitialMainSubDivider
@onready var _sub_sub_divider_top: ColorRect = $FolderContent/SubSubDividerTop
@onready var _sub_sub_divider_bottom: ColorRect = $FolderContent/SubSubDividerBottom
@onready var _observation_main_hover: ColorRect = $Content/ObservationMainFileHover
@onready var _observation_main_file_name: Label = $Content/ObservationMainFileName
@onready var _observation_main_action_box: Panel = $Content/ObservationMainActionBox
@onready var _observation_main_action_label: Label = $Content/ObservationMainActionBox/Label
@onready var _observation_main_confirm_button: Button = $Content/ObservationMainConfirmButton
@onready var _observation_main_sub_divider: ColorRect = $Content/ObservationMainSubDivider
@onready var _stairwell_file_hover: ColorRect = $FolderContent/StairwellFileHover
@onready var _stairwell_file_name: Label = $FolderContent/StairwellFileName
@onready var _stairwell_file_status: Label = $FolderContent/StairwellFileStatus
@onready var _stairwell_main_hover: ColorRect = $Content/StairwellMainFileHover
@onready var _stairwell_main_file_name: Label = $Content/StairwellMainFileName
@onready var _stairwell_main_action_box: Panel = $Content/StairwellMainActionBox
@onready var _stairwell_main_action_label: Label = $Content/StairwellMainActionBox/Label
@onready var _stairwell_main_sub_divider: ColorRect = $Content/StairwellMainSubDivider
@onready var _sub_sub_divider_third: ColorRect = $FolderContent/SubSubDividerThird
@onready var _executables_scroll: ScrollContainer = $Content/ExecutablesScroll
@onready var _executables_list: Control = $Content/ExecutablesScroll/ExecutablesList
@onready var _exe_scroll_bar: Control = $Content/ExecutablesScrollBar
@onready var _scroll_cut_line: ColorRect = $Content/ExecutablesCutLine
@onready var _scroll_hint: Label = $Content/ExecutablesScrollHint
@onready var _terminal_pager: Control = $Content/ExecutablesPager
@onready var _exe_detail_content: Control = $ExeDetailContent

var _last_second: int = -1
var _opened: bool = false
## 主页面 EXECUTABLES 是否处于展开状态（只属于本次通电，不存档）
var _main_expanded: bool = false
## 展开模式当前页（0 开始）和总页数；折叠模式固定为第 0 页、1 页
var _exe_page: int = 0
var _exe_page_count: int = 1
## 当前打开的 exe 状态详情子页；空串表示不在详情页
var _detail_exe: String = ""
var _detail_closing: bool = false
var _detail_tween: Tween
var _main_layout_tween: Tween
var _file_hovered: bool = false
var _initial_file_hovered: bool = false
var _main_hovered: bool = false
var _main_row_visible: bool = false
var _initial_main_row_visible: bool = false
var _initial_main_hovered: bool = false
var _storage_file_hovered: bool = false
var _storage_main_hovered: bool = false
var _storage_main_row_visible: bool = false
var _observation_file_hovered: bool = false
var _observation_main_hovered: bool = false
var _observation_main_row_visible: bool = false
var _stairwell_file_hovered: bool = false
var _stairwell_main_hovered: bool = false
var _stairwell_main_row_visible: bool = false
var _file_loading: bool = false
var _storage_loading: bool = false
var _main_action_loading: bool = false
var _storage_action_loading: bool = false
var _observation_loading: bool = false
## observation_room.exe 被 U 盘闸门拒绝后，红色提示正在闪（或刚闪完）：刷新文件行时别覆盖它。
var _observation_denied: bool = false
var _observation_action_loading: bool = false
var _stairwell_loading: bool = false
var _stairwell_action_loading: bool = false
var _corridor_operating: bool = false
var _storage_operating: bool = false
var _storage_row_revealed: bool = false
var _observation_operating: bool = false
var _observation_row_revealed: bool = false
var _stairwell_operating: bool = false
var _stairwell_row_revealed: bool = false
var _object_count: int = 0
var _records: Array[String] = []
var _started_executables: Dictionary = {}
## 已按 CONFIRM 的行：处于确认状态时不能再改该行 ENABLE/DISABLE（写入存档）
var _confirmed_executables: Dictionary = {}
## 主页面 EXECUTABLES 的显示顺序：按首次点击/启动的顺序记录
var _executable_order: Array[String] = []
var _exe_status_menus: Dictionary = {}
var _exe_enable_handlers: Dictionary = {}
var _storage_status_menu: Control
var _observation_status_menu: Control
var _corridor: Node3D
var _corridor_collision: CollisionObject3D
var _storage_room: Node3D
var _observation_room: Node3D
var _corridor_extra_collisions: Array[CollisionObject3D] = []
var _corridor_extra_layers: Array[int] = []
var _corridor_extra_masks: Array[int] = []
## 楼梯间挂在走廊尽头，是走廊的空间延伸：走廊被 DISABLE 时要跟着一起消失。
var _stairwell: Node3D
var _stairwell_collisions: Array[CollisionObject3D] = []
var _stairwell_layers: Array[int] = []
var _stairwell_masks: Array[int] = []
## 楼梯间 DISABLE 时挡在走廊尽头的那面墙（走廊开通、楼梯间未启用时才出现）
var _stairwell_seal: Node3D
var _stairwell_seal_body: CollisionObject3D
var _stairwell_seal_layer: int = 1
var _stairwell_seal_mask: int = 1
var _stairwell_lights: Array[Light3D] = []
var _stairwell_light_visible: Array[bool] = []
var _storage_collisions: Array[CollisionObject3D] = []
var _storage_collision_layers: Array[int] = []
var _storage_collision_masks: Array[int] = []
var _storage_lights: Array[Light3D] = []
var _storage_light_visible: Array[bool] = []
var _storage_door_block: Node3D
var _storage_door_body: CollisionObject3D
var _storage_door_layer: int = 1
var _storage_door_mask: int = 1
var _observation_collisions: Array[CollisionObject3D] = []
var _observation_collision_layers: Array[int] = []
var _observation_collision_masks: Array[int] = []
var _observation_lights: Array[Light3D] = []
var _observation_light_visible: Array[bool] = []
var _observation_door_block: Node3D
var _observation_door_body: CollisionObject3D
var _observation_door_layer: int = 1
var _observation_door_mask: int = 1
var _hanging_sign: Node
var _player: Node
var _action_normal: StyleBoxFlat
var _action_hover: StyleBoxFlat
var _action_error: StyleBoxFlat
var _action_locked: StyleBoxFlat


func _ready() -> void:
	visible = false
	_ensure_initial_room()
	_build_action_styles()
	_setup_executables_scroll()
	_setup_exe_status_menus()
	_ensure_corridor()
	_reset_page()
	_refresh()
	set_process(true)


func _process(_delta: float) -> void:
	var now := Time.get_datetime_dict_from_system()
	if int(now["second"]) != _last_second:
		_refresh()


func _refresh() -> void:
	var now := Time.get_datetime_dict_from_system()
	_last_second = int(now["second"])
	_time.text = "%02d:%02d:%02d" % [
		int(now["hour"]), int(now["minute"]), int(now["second"]),
	]
	_date.text = "%02d %s %d" % [
		int(now["day"]),
		MONTHS[int(now["month"]) - 1],
		int(now["year"]),
	]


## CRT 通电后让主页面淡入；文件夹视图复位，但已执行的操作/计数保留
func appear() -> void:
	visible = true
	_ensure_corridor()
	_apply_corridor_state(_corridor_operating)
	_apply_storage_room_state(_storage_operating)
	_apply_observation_room_state(_observation_operating)
	_apply_stairwell_state(_stairwell_operating)
	_reset_page()
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()
	if _access_status != null and _access_status.has_method("restart_blink"):
		_access_status.call("restart_blink")
	modulate.a = 0.0
	var t := create_tween()
	t.tween_property(self, "modulate:a", 1.0, 0.25) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## CRT 断电前让主页面淡出
func disappear() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.15) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await t.finished
	visible = false


## ScreenTrance 把鼠标在显示器上的归一化坐标传进来
func set_pointer(uv) -> void:
	if uv == null:
		_exe_scroll_bar.call("clear_pointer")
		_terminal_pager.call("clear_pointer")
		_clear_bordered_button_hover()
		_clear_hover()
		_set_initial_file_hover(false)
		_set_file_hover(false)
		_set_storage_file_hover(false)
		_set_observation_file_hover(false)
		_set_stairwell_file_hover(false)
		_set_main_hover(false)
		_set_initial_main_hover(false)
		_set_storage_main_hover(false)
		_set_observation_main_hover(false)
		_set_stairwell_main_hover(false)
		return

	var pos := Vector2(float(uv.x), float(uv.y)) * size
	if _detail_exe != "":
		_exe_scroll_bar.call("clear_pointer")
		_terminal_pager.call("clear_pointer")
		_clear_hover()
		_set_file_hover(false)
		_set_initial_file_hover(false)
		_set_storage_file_hover(false)
		_set_observation_file_hover(false)
		_set_stairwell_file_hover(false)
		_set_main_hover(false)
		_set_initial_main_hover(false)
		_set_storage_main_hover(false)
		_set_observation_main_hover(false)
		_set_stairwell_main_hover(false)
		if _detail_closing:
			_clear_bordered_button_hover()
		else:
			_update_bordered_button_hover(pos, _exe_detail_content)
		return
	if _opened:
		_exe_scroll_bar.call("clear_pointer")
		_terminal_pager.call("clear_pointer")
		_clear_bordered_button_hover()
		_clear_hover()
		_set_main_hover(false)
		_set_initial_main_hover(false)
		_set_storage_main_hover(false)
		_set_observation_main_hover(false)
		_set_stairwell_main_hover(false)
		var over_initial_file := _folder_content.visible \
			and _initial_file_hover.get_global_rect().has_point(pos)
		var over_file := _folder_content.visible and _file_hover.get_global_rect().has_point(pos)
		var over_storage := _folder_content.visible and _storage_file_name.visible \
			and not _storage_file_error() \
			and _storage_file_hover.get_global_rect().has_point(pos)
		var over_observation := _folder_content.visible and _observation_file_name.visible \
			and not _observation_file_error() \
			and _observation_file_hover.get_global_rect().has_point(pos)
		var over_stairwell := _folder_content.visible and _stairwell_file_name.visible \
			and not _stairwell_file_error() \
			and _stairwell_file_hover.get_global_rect().has_point(pos)
		_set_initial_file_hover(over_initial_file)
		_set_file_hover(over_file)
		_set_storage_file_hover(over_storage)
		_set_observation_file_hover(over_observation)
		_set_stairwell_file_hover(over_stairwell)
		return

	_set_initial_file_hover(false)
	_set_file_hover(false)
	_set_storage_file_hover(false)
	_set_observation_file_hover(false)
	_set_stairwell_file_hover(false)
	if _is_main_layout_animating():
		_exe_scroll_bar.call("clear_pointer")
		_terminal_pager.call("clear_pointer")
		_clear_bordered_button_hover()
		_clear_hover()
		_set_initial_main_hover(false)
		_set_main_hover(false)
		_set_storage_main_hover(false)
		_set_observation_main_hover(false)
		_set_stairwell_main_hover(false)
		return
	if _main_expanded:
		_exe_scroll_bar.call("clear_pointer")
		_terminal_pager.call("set_pointer", pos)
	else:
		_terminal_pager.call("clear_pointer")
		_exe_scroll_bar.call("set_pointer", pos)
	var list_rect := _executables_scroll.get_global_rect()
	var over_initial_main := _initial_main_row_visible and list_rect.has_point(pos) \
		and _initial_main_hover.get_global_rect().has_point(pos)
	var over_main := _main_row_visible and list_rect.has_point(pos) \
		and _main_hover.get_global_rect().has_point(pos)
	var over_storage_main := _storage_main_row_visible and not _storage_action_error() \
		and list_rect.has_point(pos) and _storage_main_hover.get_global_rect().has_point(pos)
	var over_observation_main := _observation_main_row_visible and not _observation_action_error() \
		and list_rect.has_point(pos) and _observation_main_hover.get_global_rect().has_point(pos)
	var over_stairwell_main := _stairwell_main_row_visible and not _stairwell_action_error() \
		and list_rect.has_point(pos) and _stairwell_main_hover.get_global_rect().has_point(pos)
	_set_initial_main_hover(over_initial_main)
	_set_main_hover(over_main)
	_set_storage_main_hover(over_storage_main)
	_set_observation_main_hover(over_observation_main)
	_set_stairwell_main_hover(over_stairwell_main)
	for card in _cards:
		card.call("set_hovered", not _main_expanded and not over_initial_main and not over_main \
			and not over_storage_main and not over_observation_main \
			and not over_stairwell_main \
			and card.get_global_rect().has_point(pos))
	_update_bordered_button_hover(pos)


## 所有只用 BorderedHoverButton 的边框按钮统一在这里更新 hover。
## 新按钮不要自己再写一套反色逻辑，挂上组件就会自动进这个组。
func _clear_bordered_button_hover() -> void:
	for node in get_tree().get_nodes_in_group(HOVER_BUTTON_GROUP):
		var button := node as Control
		if button == null or not is_ancestor_of(button):
			continue
		button.call("set_hovered", false)


func _update_bordered_button_hover(pos: Vector2, scope: Node = self) -> void:
	for node in get_tree().get_nodes_in_group(HOVER_BUTTON_GROUP):
		var button := node as Control
		if button == null or not is_ancestor_of(button):
			continue
		var button_visible: bool = button.is_visible_in_tree()
		if _executables_list.is_ancestor_of(button):
			# 行被 ScrollContainer 裁掉时不能悬停到不可见的按钮上。
			button_visible = button_visible and not _opened and _detail_exe == "" \
				and _executables_scroll.get_global_rect().has_point(pos)
		var hovered: bool = scope.is_ancestor_of(button) and button_visible \
			and button.get_global_rect().has_point(pos)
		button.call("set_hovered", hovered)


## 鼠标点击：
## 打开文件夹时，双击文件行执行，单击 "<" 返回；
## 主页面里单击 DISABLE/ENABLE 小框执行切换。
func handle_click(uv: Vector2, double_click: bool) -> void:
	var pos := uv * size
	if _detail_exe != "":
		if _detail_closing:
			return
		if _back.visible and _is_back_hit(pos):
			_close_exe_detail()
			return
		var menu: Control = _exe_status_menus.get(_detail_exe)
		if menu != null:
			menu.call("handle_click", pos)
		return
	if _opened:
		if _back.visible and _is_back_hit(pos):
			_close_folder()
		elif double_click and _folder_content.visible and _file_hover.get_global_rect().has_point(pos):
			_start_environment_operation("corridor_1.exe")
		elif double_click and _folder_content.visible and _storage_file_name.visible \
			and _storage_file_hover.get_global_rect().has_point(pos):
			_start_environment_operation("storage_room.exe")
		elif double_click and _folder_content.visible and _observation_file_name.visible \
			and _observation_file_hover.get_global_rect().has_point(pos):
			_start_environment_operation("observation_room.exe")
		elif double_click and _folder_content.visible and _stairwell_file_name.visible \
			and _stairwell_file_hover.get_global_rect().has_point(pos):
			_start_environment_operation(STAIRWELL_EXE)
		return

	# 展开/收起过渡期间只允许再次点击 EXPAND/COLLAPSE 反悔；其它主页面点击先不响应，
	# 避免点到正在移动的行、淡出的卡片或刚切换了一半的滚动条/分页控件。
	if _is_main_layout_animating():
		if _expand_button.get_global_rect().has_point(pos):
			_toggle_executables_expanded()
		return

	if _main_expanded:
		if _terminal_pager != null and bool(_terminal_pager.call("handle_press", pos)):
			return
	elif _exe_scroll_bar != null and bool(_exe_scroll_bar.call("handle_press", pos)):
		return

	if _expand_button.get_global_rect().has_point(pos):
		_toggle_executables_expanded()
		return

	if _storage_status_menu != null and _storage_status_menu.visible \
			and bool(_storage_status_menu.call("handle_click", pos)):
		return
	if _observation_status_menu != null and _observation_status_menu.visible \
			and bool(_observation_status_menu.call("handle_click", pos)):
		return

	var list_rect := _executables_scroll.get_global_rect()
	if list_rect.has_point(pos):
		if _storage_main_row_visible and _storage_main_confirm_button.visible \
				and _storage_main_confirm_button.get_global_rect().has_point(pos):
			_toggle_confirm(_storage_main_file_name.text)
			return
		if _observation_main_row_visible and _observation_main_confirm_button.visible \
				and _observation_main_confirm_button.get_global_rect().has_point(pos):
			_toggle_confirm(_observation_main_file_name.text)
			return
	if _main_row_visible and list_rect.has_point(pos) \
			and _main_action_box.get_global_rect().has_point(pos):
		if not _is_row_confirmed(_main_file_name.text):
			_start_main_action(false)
		return
	if _storage_main_row_visible and list_rect.has_point(pos) \
			and _storage_main_action_box.get_global_rect().has_point(pos):
		if not _is_row_confirmed(_storage_main_file_name.text) \
				and not _is_exe_sync_locked(_storage_main_file_name.text):
			_start_main_action(true)
		return
	if _observation_main_row_visible and list_rect.has_point(pos) \
			and _observation_main_action_box.get_global_rect().has_point(pos):
		if not _is_row_confirmed(_observation_main_file_name.text) \
				and not _is_exe_sync_locked(_observation_main_file_name.text):
			_start_observation_main_action()
		return
	if _stairwell_main_row_visible and list_rect.has_point(pos) \
			and _stairwell_main_action_box.get_global_rect().has_point(pos):
		if not _is_row_confirmed(_stairwell_main_file_name.text):
			_start_stairwell_main_action()
		return

	if not double_click:
		return
	for card in _cards:
		if card.visible and card.get_global_rect().has_point(pos):
			_open_folder(String(card.call("get_folder_name")))
			return


## 鼠标左键松开：把当前拖动中的滚动条滑块放回并按整行吸附。
func handle_pointer_up(uv) -> void:
	if _exe_scroll_bar == null or _main_expanded or _is_main_layout_animating():
		return
	if uv == null:
		_exe_scroll_bar.call("handle_release", Vector2(-1.0, -1.0))
		return
	var pos := Vector2(float(uv.x), float(uv.y)) * size
	_exe_scroll_bar.call("handle_release", pos)


## 兼容旧的命名
func handle_double_click(uv: Vector2) -> void:
	handle_click(uv, true)


func is_opened() -> bool:
	return _opened


func is_exe_detail_open() -> bool:
	return _detail_exe != ""


## 左上返回键的点击判定比 "<" 本身大很多，但仍然避开下面的文件行
func _is_back_hit(pos: Vector2) -> bool:
	var r := _back.get_global_rect()
	return Rect2(r.position + Vector2(-28.0, -18.0), Vector2(120.0, 74.0)).has_point(pos)


func get_folder_subtitle() -> String:
	return _subtitle.text if _subtitle.visible else ""


func get_object_count() -> int:
	return _object_count


## 存档：当前环境/执行文件状态，读档时由 SaveGame 在玩家位姿之前套用。
func capture_save() -> Dictionary:
	return {
		"corridor_operating": _corridor_operating,
		"storage_operating": _storage_operating,
		"storage_row_revealed": _storage_row_revealed,
		"observation_operating": _observation_operating,
		"observation_row_revealed": _observation_row_revealed,
		"stairwell_operating": _stairwell_operating,
		"stairwell_row_revealed": _stairwell_row_revealed,
		"started_executables": _started_executables.keys(),
		"confirmed_executables": _confirmed_executables.keys(),
		"executable_order": _executable_order.duplicate(),
		"object_count": _object_count,
		"records": _records.duplicate(),
	}


func apply_save(data: Dictionary) -> void:
	_started_executables.clear()
	for exe_name in data.get("started_executables", []):
		_started_executables[str(exe_name)] = true
	_executable_order.clear()
	var saved_order = data.get("executable_order", [])
	if saved_order is Array:
		for exe_name in saved_order:
			var name := str(exe_name)
			if _started_executables.has(name) and not _executable_order.has(name):
				_executable_order.append(name)
	for exe_name in _started_executables:
		var name := str(exe_name)
		if not _executable_order.has(name):
			_executable_order.append(name)
	_confirmed_executables.clear()
	var saved_confirmed = data.get("confirmed_executables", [])
	if saved_confirmed is Array:
		for exe_name in saved_confirmed:
			# 只有带三角（SYNC 详情页）的 exe 才有 CONFIRM；旧存档里其他名字不恢复确认态。
			if _exe_status_menus.has(str(exe_name)):
				_confirmed_executables[str(exe_name)] = true

	_corridor_operating = bool(data.get("corridor_operating", false))
	_storage_operating = bool(data.get("storage_operating", false)) and _corridor_operating
	_storage_row_revealed = bool(data.get(
		"storage_row_revealed",
		_corridor_operating or _storage_operating or _started_executables.has("storage_room.exe")
	))
	_observation_denied = false
	_observation_operating = bool(data.get("observation_operating", false)) and _corridor_operating
	_observation_row_revealed = bool(data.get(
		"observation_row_revealed",
		_corridor_operating or _observation_operating or _started_executables.has("observation_room.exe")
	))
	_stairwell_operating = bool(data.get("stairwell_operating", false)) and _corridor_operating
	_stairwell_row_revealed = bool(data.get(
		"stairwell_row_revealed",
		_corridor_operating or _stairwell_operating or _started_executables.has(STAIRWELL_EXE)
	))
	_object_count = int(data.get("object_count", _started_executables.size()))
	_ensure_initial_room()
	_records.clear()
	var records = data.get("records", [])
	if records is Array:
		for line in records:
			_records.append(str(line))

	_ensure_corridor()
	_apply_corridor_state(_corridor_operating)
	_apply_storage_room_state(_storage_operating)
	_apply_observation_room_state(_observation_operating)
	_apply_stairwell_state(_stairwell_operating)
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()
	_sync_confirm_buttons()
	_update_object_count()
	_refresh_records_ui()


## 存档恢复 Storage Room 顶灯开关：记住开关状态，房间未显示时保持灯灭。
func apply_storage_light_state(on: bool) -> void:
	for i in range(_storage_light_visible.size()):
		_storage_light_visible[i] = on
	var room_on := _storage_room != null and _storage_room.visible
	for i in range(_storage_lights.size()):
		_storage_lights[i].visible = room_on and on


## 存档恢复 Observation Room 顶灯开关。
func apply_observation_light_state(on: bool) -> void:
	for i in range(_observation_light_visible.size()):
		_observation_light_visible[i] = on
	var room_on := _observation_room != null and _observation_room.visible
	for i in range(_observation_lights.size()):
		_observation_lights[i].visible = room_on and on


func _build_action_styles() -> void:
	_action_normal = StyleBoxFlat.new()
	_action_normal.bg_color = FILE_HOVER_COLOR
	_action_normal.border_color = GREEN
	_action_normal.set_border_width_all(1)
	_action_normal.set_corner_radius_all(4)

	_action_hover = _action_normal.duplicate() as StyleBoxFlat
	_action_hover.bg_color = GREEN
	_action_hover.border_color = FILE_HOVER_COLOR
	_action_error = _action_normal.duplicate() as StyleBoxFlat
	_action_error.border_color = ERROR_RED
	_action_locked = _action_normal.duplicate() as StyleBoxFlat
	_action_locked.border_color = Color(GREEN.r, GREEN.g, GREEN.b, 0.28)
	_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	_storage_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	_observation_main_action_box.add_theme_stylebox_override("panel", _action_normal)


## 把主页面 exe 行收进可滚动区域，并按需要的行高刷新滚动条。
func _setup_executables_scroll() -> void:
	var rows: Array[Control] = [
		_initial_main_hover, _initial_main_file_name, _initial_main_sub_divider,
		_main_hover, _main_file_name, _main_action_box, _main_sub_divider,
		_storage_main_hover, _storage_main_file_name, _storage_main_action_box,
		_storage_main_confirm_button, _storage_main_sub_divider,
		_observation_main_hover, _observation_main_file_name,
		_observation_main_action_box, _observation_main_confirm_button, _observation_main_sub_divider,
		_stairwell_main_hover, _stairwell_main_file_name,
		_stairwell_main_action_box, _stairwell_main_sub_divider,
	]
	for node in rows:
		if node != null and node.get_parent() != _executables_list:
			node.reparent(_executables_list, false)
	# 原生滚动条隐藏（vertical_scroll_mode=SHOW_NEVER），改用右侧常显的自绘滚动条。
	if _exe_scroll_bar != null:
		_exe_scroll_bar.call("bind", _executables_scroll, MAIN_ROW_PITCH)
		if not _exe_scroll_bar.is_connected("view_changed", _update_scroll_affordances):
			_exe_scroll_bar.connect("view_changed", _update_scroll_affordances)
	if _terminal_pager != null:
		if not _terminal_pager.is_connected("page_requested", _on_exe_page_requested):
			_terminal_pager.connect("page_requested", _on_exe_page_requested)
		_terminal_pager.visible = false
	_layout_executables_scrollbar()


## 折叠模式的自绘滚动条贴在滚动区域右缘内侧，高度和折叠列表可视区一致（290）。
## 展开模式隐藏滚动条，底部改用分页页脚（见 _update_scroll_affordances）。
func _layout_executables_scrollbar() -> void:
	if _exe_scroll_bar == null or _executables_scroll == null:
		return
	var top := _executables_scroll.offset_top
	var bottom := _executables_scroll.offset_bottom
	_exe_scroll_bar.position = Vector2(_executables_scroll.offset_right - SCROLLBAR_WIDTH, top)
	_exe_scroll_bar.size = Vector2(SCROLLBAR_WIDTH, maxf(bottom - top, 1.0))


## 按模式刷新主列表的浏览控件：
## - 折叠模式：滚轮/滚动条；底部提示 ▲ N ABOVE / ▼ M MORE，列表底部切边线
## - 展开模式：隐藏滚动条和提示，底部只显示分页页脚 `< 当前页/总页数 >`
func _update_scroll_affordances() -> void:
	if _exe_scroll_bar == null or _scroll_hint == null or _scroll_cut_line == null:
		return
	var on_main := _detail_exe == "" and not _opened
	if _terminal_pager != null:
		_terminal_pager.call("configure", _exe_page + 1, _exe_page_count)
	if _main_expanded:
		_scroll_hint.text = ""
		_scroll_hint.visible = false
		_scroll_cut_line.visible = false
		if _terminal_pager != null:
			_terminal_pager.visible = on_main
			if not on_main:
				_terminal_pager.call("clear_pointer")
		return
	if _terminal_pager != null:
		_terminal_pager.visible = false
		_terminal_pager.call("clear_pointer")
	var state: Dictionary = _exe_scroll_bar.call("get_state")
	var content := maxf(float(state.get("content_height", 0.0)), 0.0)
	var total := int(round(content / MAIN_ROW_PITCH))
	var above := int(clampf(round(float(state.get("scroll", 0.0)) / MAIN_ROW_PITCH), 0.0, float(total)))
	var visible_rows := int(round(float(state.get("viewport_height", 0.0)) / MAIN_ROW_PITCH))
	var below := maxi(total - above - visible_rows, 0)
	var parts: Array[String] = []
	if above > 0:
		parts.append("▲ %d ABOVE" % above)
	if below > 0:
		parts.append("▼ %d MORE" % below)
	_scroll_hint.text = "   ".join(parts)
	_scroll_hint.visible = on_main and not parts.is_empty()
	_scroll_cut_line.visible = on_main and below > 0
	if _scroll_cut_line.visible:
		_scroll_cut_line.position = Vector2(
			_executables_scroll.offset_left, _executables_scroll.offset_bottom - 2.0
		)
		_scroll_cut_line.size = Vector2(_executables_list.custom_minimum_size.x, 2.0)


## 给 exe 行创建三角/STATUS 菜单。当前只挂在 storage_room.exe 行；
## 以后新 exe 只要调用 _create_exe_status_menu 并注册 enable handler。
func _setup_exe_status_menus() -> void:
	_exe_enable_handlers["storage_room.exe"] = Callable(self, "_set_storage_enabled")
	_storage_status_menu = _create_exe_status_menu(
		"storage_room.exe", Vector2(70.0, 540.0), Vector2(1012.0, 110.0)
	)
	if _storage_status_menu != null:
		_storage_status_menu.visible = false
	_exe_enable_handlers["observation_room.exe"] = Callable(self, "_set_observation_enabled")
	_observation_status_menu = _create_exe_status_menu(
		"observation_room.exe", Vector2(70.0, 604.0), Vector2(1012.0, 110.0)
	)
	if _observation_status_menu != null:
		_observation_status_menu.call("set_sync_rows", [
			{"label": "PART A", "text": "SYNC WITH SCANNER"},
			{"label": "PART B", "text": "SYNC WITH SCANNER"},
		])
	if _observation_status_menu != null:
		_observation_status_menu.visible = false
	# stairwell.exe 和 corridor_1.exe 一样：没有左侧三角、没有详情菜单、没有 SYNC


func _create_exe_status_menu(exe_name: String, pos: Vector2, menu_size: Vector2) -> Control:
	var menu: Control = load(EXE_STATUS_MENU_SCENE).instantiate()
	menu.name = exe_name.get_basename() + "_status_menu"
	menu.position = pos
	menu.size = menu_size
	if _executables_list != null:
		_executables_list.add_child(menu)
	else:
		_content.add_child(menu)
	menu.call("configure", exe_name)
	menu.connect("sync_requested", _on_exe_sync_requested)
	menu.connect("detail_requested", _open_exe_detail)
	_exe_status_menus[exe_name] = menu
	return menu


## 逻辑上切换主页面 EXECUTABLES 的展开/收起：
## - animate = false：立即贴到目标布局（通电/复位/读档用）
## - animate = true：卡片渐隐/渐显，EXECUTABLES 标题、计数、按钮和列表整体平移；
##   列表变高的同时滚动条跟着变长（展开目标下滚动条隐藏，由分页页脚接管）。
## 只是本次通电期间的界面状态，不写存档；_reset_page 会恢复成默认折叠。
func _set_main_expanded(expanded: bool, animate: bool = false) -> void:
	_kill_main_layout_tween()
	_main_expanded = expanded
	_exe_page = 0
	for card in _cards:
		card.call("set_hovered", false)
	var title_top := MAIN_TITLE_TOP_EXPANDED if expanded else MAIN_TITLE_TOP_NORMAL
	var list_top := MAIN_LIST_TOP_EXPANDED if expanded else MAIN_LIST_TOP_NORMAL
	var list_bottom := MAIN_LIST_BOTTOM_EXPANDED if expanded else MAIN_LIST_BOTTOM_NORMAL
	_expand_button.text = "COLLAPSE" if expanded else "EXPAND"
	if _exe_scroll_bar != null:
		# 折叠模式才显示并驱动滚动条；展开模式完全交给分页页脚，滚轮/拖动/点击滚动条都不再生效。
		_exe_scroll_bar.visible = not expanded
		_exe_scroll_bar.set_process(not expanded)
		if expanded:
			_exe_scroll_bar.call("cancel")
	if expanded:
		_executables_scroll.scroll_vertical = 0
	_layout_executables_scrollbar()
	if not animate:
		for card in _cards:
			card.visible = not expanded
			card.modulate.a = 0.0 if expanded else 1.0
		_apply_main_layout_geometry(title_top, list_top, list_bottom)
		if not expanded and _exe_scroll_bar != null:
			_exe_scroll_bar.call("sync_scroll", true)
		_update_scroll_affordances()
		return

	# 收起目标：卡片从当前透明度（通常为 0）渐显到 1；如果一开始就是隐藏的，明确从 0 开始。
	if not expanded:
		for card in _cards:
			if not card.visible:
				card.modulate.a = 0.0
			card.visible = true
	_update_scroll_affordances()

	var slide_delay := MAIN_EXPAND_SLIDE_DELAY if expanded else 0.0
	var slide_time := MAIN_EXPAND_SLIDE_TIME if expanded else MAIN_COLLAPSE_SLIDE_TIME
	var card_delay := 0.0 if expanded else MAIN_COLLAPSE_CARD_DELAY
	var card_time := MAIN_EXPAND_CARD_FADE if expanded else MAIN_COLLAPSE_CARD_FADE
	var card_alpha := 0.0 if expanded else 1.0

	var tween := create_tween()
	_main_layout_tween = tween
	tween.set_parallel(true)
	tween.tween_property(_executables_label, "position:y", title_top, slide_time) \
		.set_delay(slide_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_object_count_label, "position:y", title_top, slide_time) \
		.set_delay(slide_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_expand_button, "position:y", title_top + 1.0, slide_time) \
		.set_delay(slide_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_executables_scroll, "offset_top", list_top, slide_time) \
		.set_delay(slide_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_executables_scroll, "offset_bottom", list_bottom, slide_time) \
		.set_delay(slide_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_sync_scroll_area_during_layout, 0.0, 1.0, slide_time) \
		.set_delay(slide_delay)
	for card in _cards:
		tween.tween_property(card, "modulate:a", card_alpha, card_time) \
			.set_delay(card_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(_on_main_layout_tween_finished.bind(tween, expanded))


func _apply_main_layout_geometry(title_top: float, list_top: float, list_bottom: float) -> void:
	_executables_label.position.y = title_top
	_object_count_label.position.y = title_top
	_expand_button.position.y = title_top + 1.0
	_executables_scroll.offset_top = list_top
	_executables_scroll.offset_bottom = list_bottom


## 过渡的每一帧：让滚动条跟随滚动区域的顶边与高度变化，并刷新 ABOVE/MORE 提示。
func _sync_scroll_area_during_layout(_value: float) -> void:
	_layout_executables_scrollbar()
	if _exe_scroll_bar != null and _exe_scroll_bar.visible:
		_exe_scroll_bar.call("sync_scroll", true)


func _is_main_layout_animating() -> bool:
	return _main_layout_tween != null and _main_layout_tween.is_valid() \
		and _main_layout_tween.is_running()


func _kill_main_layout_tween() -> void:
	if _main_layout_tween != null and _main_layout_tween.is_valid():
		_main_layout_tween.kill()
	_main_layout_tween = null


func _on_main_layout_tween_finished(tween: Tween, expanded: bool) -> void:
	if _main_layout_tween != tween:
		return
	_main_layout_tween = null
	for card in _cards:
		card.visible = not expanded
		card.modulate.a = 0.0 if expanded else 1.0
	var title_top := MAIN_TITLE_TOP_EXPANDED if expanded else MAIN_TITLE_TOP_NORMAL
	var list_top := MAIN_LIST_TOP_EXPANDED if expanded else MAIN_LIST_TOP_NORMAL
	var list_bottom := MAIN_LIST_BOTTOM_EXPANDED if expanded else MAIN_LIST_BOTTOM_NORMAL
	_apply_main_layout_geometry(title_top, list_top, list_bottom)
	_layout_executables_scrollbar()
	if not expanded and _exe_scroll_bar != null:
		_exe_scroll_bar.call("sync_scroll", true)
	_update_scroll_affordances()


func _toggle_executables_expanded() -> void:
	if _detail_exe != "":
		return
	_clear_bordered_button_hover()
	_set_main_expanded(not _main_expanded, true)
	_refresh_main_rows()


## 分页页脚发出 page_requested(step)：只在展开、位于主页面且不在详情/文件夹时翻页。
func _on_exe_page_requested(step: int) -> void:
	if not _main_expanded or _is_main_layout_animating() or _detail_exe != "" or _opened or step == 0:
		return
	var target := clampi(_exe_page + step, 0, _exe_page_count - 1)
	if target == _exe_page:
		return
	_exe_page = target
	_clear_main_row_hovers()
	_refresh_main_rows()


## 翻页后上一页的行可能还留着悬停高亮；统一清掉所有主列表行的 hover（不影响 pager 自身）。
func _clear_main_row_hovers() -> void:
	_clear_bordered_button_hover()
	_set_main_hover(false)
	_set_initial_main_hover(false)
	_set_storage_main_hover(false)
	_set_observation_main_hover(false)
	_set_stairwell_main_hover(false)


## 点击某一行左侧的三角：把那一行自己的 ExeStatusMenu 搬进详情子页，
## 主列表的 DISABLE/ENABLE 与滚动位置原样留在背后，返回时直接还原。
func _open_exe_detail(exe_name: String) -> void:
	if _opened or _detail_exe != "" or _folder_content.visible or _records_content.visible:
		return
	var menu: Control = _exe_status_menus.get(exe_name)
	if menu == null or not menu.visible:
		return
	_detail_exe = exe_name
	_detail_closing = false
	_exe_scroll_bar.call("cancel")
	_update_scroll_affordances()
	_clear_bordered_button_hover()
	_clear_hover()
	_set_file_hover(false)
	_set_initial_file_hover(false)
	_set_storage_file_hover(false)
	_set_observation_file_hover(false)
	_set_stairwell_file_hover(false)
	_set_main_hover(false)
	_set_initial_main_hover(false)
	_set_storage_main_hover(false)
	_set_observation_main_hover(false)
	_set_stairwell_main_hover(false)
	if _detail_tween != null and _detail_tween.is_valid():
		_detail_tween.kill()
	menu.call("set_detail_mode", true)
	menu.reparent(_exe_detail_content, false)
	menu.position = DETAIL_MENU_POS
	menu.visible = true
	_subtitle.text = exe_name
	_subtitle.visible = true
	_subtitle.modulate.a = 0.0
	_back.visible = true
	_back.modulate.a = 0.0
	_exe_detail_content.visible = true
	_exe_detail_content.modulate.a = 0.0
	var t := create_tween()
	_detail_tween = t
	t.tween_property(_content, "modulate:a", 0.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_subtitle, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_back, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_exe_detail_content, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _close_exe_detail() -> void:
	if _detail_exe == "" or _detail_closing:
		return
	_detail_closing = true
	_clear_bordered_button_hover()
	if _detail_tween != null and _detail_tween.is_valid():
		_detail_tween.kill()
	var exe_name := _detail_exe
	var t := create_tween()
	_detail_tween = t
	t.tween_property(_content, "modulate:a", 1.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_subtitle, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_back, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_exe_detail_content, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.finished.connect(_finish_close_exe_detail.bind(exe_name))


func _finish_close_exe_detail(exe_name: String) -> void:
	if _detail_exe != exe_name:
		return
	_detail_closing = false
	_exe_detail_content.visible = false
	_exe_detail_content.modulate.a = 0.0
	_subtitle.visible = false
	_subtitle.text = ""
	_subtitle.modulate.a = 0.0
	_back.visible = false
	_back.modulate.a = 0.0
	_detail_exe = ""
	_return_status_menu_to_list(exe_name)
	_update_scroll_affordances()
	_refresh_main_rows()


## 把详情页占用的菜单还回主列表：先退出详情模式（隐藏内部菜单、恢复画三角），
## 再重新挂回 ExecutablesList；位置由随后的 _refresh_main_rows 重新计算。
func _return_status_menu_to_list(exe_name: String) -> void:
	var menu: Control = _exe_status_menus.get(exe_name)
	if menu == null:
		return
	menu.call("set_detail_mode", false)
	if menu.get_parent() != _executables_list:
		menu.reparent(_executables_list, false)


func _reset_exe_detail() -> void:
	if _detail_tween != null and _detail_tween.is_valid():
		_detail_tween.kill()
	_detail_tween = null
	_detail_closing = false
	if _detail_exe != "":
		_return_status_menu_to_list(_detail_exe)
		_detail_exe = ""
	if _exe_detail_content != null:
		_exe_detail_content.visible = false
		_exe_detail_content.modulate.a = 0.0


## 点击 SYNC WITH SCANNER：
## - 扫描仪没带着来过这个房间 → 红色 NO RELEVANT DATA 闪 3 次
## - 来过 → 按钮变 SYNCHRONIZING...（1~6 个点，3 轮），然后换成 STATUS / 异常数量
func _on_exe_sync_requested(exe_name: String, target: String) -> void:
	var menu: Control = _exe_status_menus.get(exe_name)
	if menu == null:
		return
	var room := _sync_room_for(exe_name, target)
	var scanner := get_tree().get_first_node_in_group("held_scanner")
	var visited := false
	if room != null and scanner != null and scanner.has_method("has_visited"):
		visited = bool(scanner.call("has_visited", str(room.get("location"))))
	if not visited:
		menu.call("play_no_data", target)
		return
	var status := str(room.get("status")).to_upper()
	var anomalies := str(room.get("anomalies_text")).strip_edges()
	if anomalies == "":
		anomalies = str(int(room.get("anomalies")))
	await menu.call("play_sync", target, status, anomalies)
	# 房间的 SYNC 行可能刚好全部完成：立即刷新 ENABLE/DISABLE 的解锁状态
	if is_instance_valid(menu):
		_sync_main_actions()


## 是否有 SYNC 动画在播（播放期间不能离开电脑界面，但其它按钮照常可用）
func is_syncing() -> bool:
	for exe_name in _exe_status_menus:
		var menu: Control = _exe_status_menus[exe_name]
		if is_instance_valid(menu) and menu.has_method("is_busy") and bool(menu.call("is_busy")):
			return true
	return false


## SYNC 目标对应的房间：storage 行是 Storage Room；observation 行按 PART A / PART B 取两半
func _sync_room_for(exe_name: String, target: String) -> Node3D:
	if exe_name == "storage_room.exe":
		return _storage_room
	if exe_name == STAIRWELL_EXE:
		return _stairwell
	if exe_name == "observation_room.exe":
		var scene := get_tree().current_scene
		if scene == null:
			return null
		var part := "a" if target.to_upper().ends_with("A") else "b"
		return scene.find_child("Observation Room Part " + part, true, false) as Node3D
	return null


## storage_room.exe 的 enable handler。future exe 用同样方式注册。
func _set_storage_enabled(enabled: bool) -> void:
	if not _is_exe_synced("storage_room.exe"):
		return
	_storage_operating = enabled and _corridor_operating
	_apply_storage_room_state(_storage_operating)
	_apply_observation_room_state(_observation_operating)
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _set_observation_enabled(enabled: bool) -> void:
	if not _is_exe_synced("observation_room.exe"):
		return
	_observation_operating = enabled and _corridor_operating
	_apply_observation_room_state(_observation_operating)
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _set_stairwell_enabled(enabled: bool) -> void:
	_stairwell_operating = enabled and _corridor_operating
	_apply_stairwell_state(_stairwell_operating)
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


## 该 exe 是否有 SYNC WITH SCANNER 逻辑：注册了状态菜单的 exe 才有。
## 没有状态菜单的 corridor_1.exe / stairwell.exe 不受 SYNC 锁定影响。
func _has_exe_sync(exe_name: String) -> bool:
	return _exe_status_menus.has(exe_name)


## 该 exe 的 SYNC 是否已经全部完成（所有 SYNC 行都已出结果）。
func _is_exe_synced(exe_name: String) -> bool:
	var menu: Control = _exe_status_menus.get(exe_name)
	if menu == null or not is_instance_valid(menu):
		return false
	return menu.has_method("is_synced") and bool(menu.call("is_synced"))


## 有 SYNC 逻辑但还没完成 SYNC：ENABLE/DISABLE 处于锁定状态。
func _is_exe_sync_locked(exe_name: String) -> bool:
	return _has_exe_sync(exe_name) and not _is_exe_synced(exe_name)


func _open_folder(folder_name: String) -> void:
	_opened = true
	_exe_scroll_bar.call("cancel")
	_update_scroll_affordances()
	_clear_hover()
	_set_file_hover(false)
	_set_initial_file_hover(false)
	_set_storage_file_hover(false)
	_set_observation_file_hover(false)
	_set_stairwell_file_hover(false)
	_set_main_hover(false)
	_set_initial_main_hover(false)
	_set_storage_main_hover(false)
	_set_observation_main_hover(false)
	_set_stairwell_main_hover(false)
	_subtitle.text = folder_name
	_subtitle.visible = true
	_subtitle.modulate.a = 0.0
	_back.visible = true
	_back.modulate.a = 0.0

	var show_folder_content := folder_name == "ENVIRONMENT"
	var show_records := folder_name == "RECORDS"
	_folder_content.visible = show_folder_content
	_folder_content.modulate.a = 0.0
	_records_content.visible = show_records
	_records_content.modulate.a = 0.0
	if show_records:
		_refresh_records_ui()
	if show_folder_content:
		_refresh_file_rows()
	else:
		_file_status.visible = false
		_storage_file_status.visible = false
		_observation_file_status.visible = false
		_stairwell_file_status.visible = false

	var t := create_tween()
	t.tween_property(_content, "modulate:a", 0.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_subtitle, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_back, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if show_folder_content:
		t.parallel().tween_property(_folder_content, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if show_records:
		t.parallel().tween_property(_records_content, "modulate:a", 1.0, FOLDER_OPEN_FADE) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _reset_page() -> void:
	_reset_exe_detail()
	_set_main_expanded(false)
	_opened = false
	if _exe_scroll_bar != null:
		_exe_scroll_bar.call("cancel")
	_clear_hover()
	_set_file_hover(false)
	_set_initial_file_hover(false)
	_set_storage_file_hover(false)
	_set_observation_file_hover(false)
	_set_stairwell_file_hover(false)
	_set_main_hover(false)
	_set_initial_main_hover(false)
	_set_storage_main_hover(false)
	_set_observation_main_hover(false)
	_set_stairwell_main_hover(false)
	_content.modulate.a = 1.0
	_subtitle.visible = false
	_subtitle.text = ""
	_subtitle.modulate.a = 0.0
	_back.visible = false
	_back.modulate.a = 0.0
	_folder_content.visible = false
	_folder_content.modulate.a = 0.0
	_records_content.visible = false
	_records_content.modulate.a = 0.0
	_update_object_count()
	_refresh_main_rows()
	_sync_main_actions()


func _close_folder() -> void:
	if not _opened:
		return
	_opened = false
	_update_scroll_affordances()
	_set_file_hover(false)
	_set_initial_file_hover(false)
	_set_storage_file_hover(false)
	_set_observation_file_hover(false)
	_set_stairwell_file_hover(false)
	_set_main_hover(false)
	_set_initial_main_hover(false)
	_set_storage_main_hover(false)
	_set_observation_main_hover(false)
	_set_stairwell_main_hover(false)
	var t := create_tween()
	t.tween_property(_content, "modulate:a", 1.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_subtitle, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel().tween_property(_back, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _folder_content.visible:
		t.parallel().tween_property(_folder_content, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _records_content.visible:
		t.parallel().tween_property(_records_content, "modulate:a", 0.0, FOLDER_CLOSE_FADE) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	_subtitle.visible = false
	_subtitle.text = ""
	_back.visible = false
	_folder_content.visible = false
	_records_content.visible = false
	_clear_hover()


func _clear_hover() -> void:
	for card in _cards:
		card.call("set_hovered", false)


## initial_room.exe 的文件夹行：hover 和别的文件行一样反色高亮，但双击不会启动任何东西
func _set_initial_file_hover(hovered: bool) -> void:
	if _initial_file_hovered == hovered:
		return
	_initial_file_hovered = hovered
	_initial_file_hover.visible = hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_initial_file_name.add_theme_color_override("font_color", color)
	_initial_file_status.add_theme_color_override("font_color", color)


func _set_file_hover(hovered: bool) -> void:
	if _file_hovered == hovered:
		return
	_file_hovered = hovered
	_file_hover.visible = hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_file_name.add_theme_color_override("font_color", color)
	_file_status.add_theme_color_override("font_color", color)


func _set_storage_file_hover(hovered: bool) -> void:
	if _storage_file_error():
		_storage_file_hovered = false
		_storage_file_hover.visible = false
		_storage_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_storage_file_status.add_theme_color_override("font_color", ERROR_RED)
		return
	if _storage_file_hovered == hovered:
		return
	_storage_file_hovered = hovered
	_storage_file_hover.visible = hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_storage_file_name.add_theme_color_override("font_color", color)
	_storage_file_status.add_theme_color_override("font_color", color)


func _set_initial_main_row_visible(visible_now: bool) -> void:
	_initial_main_row_visible = visible_now
	_initial_main_hover.visible = false
	_initial_main_hovered = false
	_initial_main_file_name.visible = visible_now
	_initial_main_sub_divider.visible = visible_now
	_initial_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)


func _set_main_row_visible(visible_now: bool) -> void:
	_main_row_visible = visible_now
	_main_hover.visible = false
	_main_hovered = false
	_main_file_name.visible = visible_now
	_main_sub_divider.visible = visible_now
	_main_action_box.visible = visible_now
	_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_main_action_box.add_theme_stylebox_override("panel", _action_normal)


func _set_storage_main_row_visible(visible_now: bool) -> void:
	_storage_main_row_visible = visible_now
	_storage_main_hover.visible = false
	_storage_main_hovered = false
	_storage_main_file_name.visible = visible_now
	_storage_main_sub_divider.visible = visible_now
	_storage_main_action_box.visible = visible_now
	_storage_main_confirm_button.visible = visible_now
	_storage_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_storage_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_storage_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	if _storage_status_menu != null:
		_storage_status_menu.visible = visible_now
		_storage_status_menu.call("set_triangle_color", FILE_NORMAL_COLOR)


## initial_room.exe 是"伪装按钮"：hover 表现和别的行一样，点了没有任何效果
func _set_initial_main_hover(hovered: bool) -> void:
	if _initial_main_hovered == hovered:
		return
	_initial_main_hovered = hovered
	_initial_main_hover.visible = _initial_main_row_visible and hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_initial_main_file_name.add_theme_color_override("font_color", color)


func _set_main_hover(hovered: bool) -> void:
	if _main_hovered == hovered:
		return
	_main_hovered = hovered
	_main_hover.visible = _main_row_visible and hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_main_file_name.add_theme_color_override("font_color", color)
	_main_action_label.add_theme_color_override("font_color", color)
	_main_action_box.add_theme_stylebox_override("panel", _action_hover if hovered else _action_normal)


func _set_storage_main_hover(hovered: bool) -> void:
	if _storage_action_error():
		_storage_main_hovered = false
		_storage_main_hover.visible = false
		_storage_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_storage_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_storage_main_action_box.add_theme_stylebox_override("panel", _action_error)
		if _storage_status_menu != null:
			_storage_status_menu.call("set_triangle_color", FILE_NORMAL_COLOR)
		return
	if _storage_main_hovered == hovered:
		return
	_storage_main_hovered = hovered
	_storage_main_hover.visible = _storage_main_row_visible and hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_storage_main_file_name.add_theme_color_override("font_color", color)
	_storage_main_action_label.add_theme_color_override("font_color", color)
	_storage_main_action_box.add_theme_stylebox_override("panel", _action_hover if hovered else _action_normal)
	if _is_exe_sync_locked("storage_room.exe"):
		_storage_main_action_label.add_theme_color_override("font_color", ACTION_LOCKED_COLOR)
		_storage_main_action_box.add_theme_stylebox_override("panel", _action_locked)
	if _storage_status_menu != null:
		_storage_status_menu.call("set_triangle_color", color)


func _set_observation_file_hover(hovered: bool) -> void:
	if _observation_file_error():
		_observation_file_hovered = false
		_observation_file_hover.visible = false
		_observation_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_observation_file_status.add_theme_color_override("font_color", ERROR_RED)
		return
	if _observation_file_hovered == hovered:
		return
	_observation_file_hovered = hovered
	_observation_file_hover.visible = hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_observation_file_name.add_theme_color_override("font_color", color)
	if not _observation_denied:
		# 拒绝启动的红字闪烁期间保持红色，别被 hover 反色冲掉
		_observation_file_status.add_theme_color_override("font_color", color)


func _set_observation_main_row_visible(visible_now: bool) -> void:
	_observation_main_row_visible = visible_now
	_observation_main_hover.visible = false
	_observation_main_hovered = false
	_observation_main_file_name.visible = visible_now
	_observation_main_sub_divider.visible = visible_now
	_observation_main_action_box.visible = visible_now
	_observation_main_confirm_button.visible = visible_now
	_observation_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_observation_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_observation_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	if _observation_status_menu != null:
		_observation_status_menu.visible = visible_now
		_observation_status_menu.call("set_triangle_color", FILE_NORMAL_COLOR)


func _set_observation_main_hover(hovered: bool) -> void:
	if _observation_action_error():
		_observation_main_hovered = false
		_observation_main_hover.visible = false
		_observation_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_observation_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_observation_main_action_box.add_theme_stylebox_override("panel", _action_error)
		if _observation_status_menu != null:
			_observation_status_menu.call("set_triangle_color", FILE_NORMAL_COLOR)
		return
	if _observation_main_hovered == hovered:
		return
	_observation_main_hovered = hovered
	_observation_main_hover.visible = _observation_main_row_visible and hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_observation_main_file_name.add_theme_color_override("font_color", color)
	_observation_main_action_label.add_theme_color_override("font_color", color)
	_observation_main_action_box.add_theme_stylebox_override("panel", _action_hover if hovered else _action_normal)
	if _is_exe_sync_locked("observation_room.exe"):
		_observation_main_action_label.add_theme_color_override("font_color", ACTION_LOCKED_COLOR)
		_observation_main_action_box.add_theme_stylebox_override("panel", _action_locked)
	if _observation_status_menu != null:
		_observation_status_menu.call("set_triangle_color", color)


func _set_stairwell_file_hover(hovered: bool) -> void:
	if _stairwell_file_error():
		_stairwell_file_hovered = false
		_stairwell_file_hover.visible = false
		_stairwell_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_stairwell_file_status.add_theme_color_override("font_color", ERROR_RED)
		return
	if _stairwell_file_hovered == hovered:
		return
	_stairwell_file_hovered = hovered
	_stairwell_file_hover.visible = hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_stairwell_file_name.add_theme_color_override("font_color", color)
	_stairwell_file_status.add_theme_color_override("font_color", color)


func _set_stairwell_main_row_visible(visible_now: bool) -> void:
	_stairwell_main_row_visible = visible_now
	_stairwell_main_hover.visible = false
	_stairwell_main_hovered = false
	_stairwell_main_file_name.visible = visible_now
	_stairwell_main_sub_divider.visible = visible_now
	_stairwell_main_action_box.visible = visible_now
	_stairwell_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_stairwell_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	_stairwell_main_action_box.add_theme_stylebox_override("panel", _action_normal)


func _set_stairwell_main_hover(hovered: bool) -> void:
	if _stairwell_action_error():
		_stairwell_main_hovered = false
		_stairwell_main_hover.visible = false
		_stairwell_main_file_name.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_stairwell_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_stairwell_main_action_box.add_theme_stylebox_override("panel", _action_error)
		return
	if _stairwell_main_hovered == hovered:
		return
	_stairwell_main_hovered = hovered
	_stairwell_main_hover.visible = _stairwell_main_row_visible and hovered
	var color := FILE_HOVER_COLOR if hovered else FILE_NORMAL_COLOR
	_stairwell_main_file_name.add_theme_color_override("font_color", color)
	_stairwell_main_action_label.add_theme_color_override("font_color", color)
	_stairwell_main_action_box.add_theme_stylebox_override("panel", _action_hover if hovered else _action_normal)


## initial_room.exe 永远存在：一开始就登记为已启动并排到最前，计数也算它一个
func _ensure_initial_room() -> void:
	_started_executables[INITIAL_ROOM_EXE] = true
	_executable_order.erase(INITIAL_ROOM_EXE)
	_executable_order.push_front(INITIAL_ROOM_EXE)
	_object_count = maxi(_object_count, _started_executables.size())


func _update_object_count() -> void:
	_object_count_label.text = "%d OBJECTS" % _object_count


## 记录首次启动/点击顺序；主页面按这个顺序动态排列行
func _remember_executable(exe_name: String) -> void:
	_started_executables[exe_name] = true
	if not _executable_order.has(exe_name):
		_executable_order.append(exe_name)


func _refresh_main_rows() -> void:
	var wanted: Array[String] = [INITIAL_ROOM_EXE]
	for exe_name in _executable_order:
		if str(exe_name) == INITIAL_ROOM_EXE:
			continue
		if _started_executables.has(exe_name):
			wanted.append(exe_name)
	for exe_name in _started_executables:
		var name := str(exe_name)
		if name == INITIAL_ROOM_EXE or wanted.has(name):
			continue
		wanted.append(name)
	_set_initial_main_row_visible(true)
	_set_main_row_visible(wanted.has("corridor_1.exe"))
	_set_storage_main_row_visible(wanted.has("storage_room.exe"))
	_set_observation_main_row_visible(wanted.has("observation_room.exe"))
	_set_stairwell_main_row_visible(wanted.has(STAIRWELL_EXE))
	_layout_main_rows(wanted)
	_sync_confirm_buttons()
	_sync_main_actions()


## 鼠标滚轮滚主页面 exe 列表
func scroll_executables(direction: float) -> void:
	# 展开模式是纯分页（只有底部分页页脚的前后箭头能翻页），滚轮不滚动也不翻页。
	if _executables_scroll == null or _detail_exe != "" or _exe_scroll_bar == null \
			or _main_expanded or _is_main_layout_animating():
		return
	_exe_scroll_bar.call("step_rows", int(signf(direction)))


## 按实际显示顺序把三种行贴紧排列；三角展开改在详情子页里，主列表不再为菜单让位。
func _layout_main_rows(wanted: Array[String]) -> void:
	# 折叠模式：所有行自然顺序排列在可滚动列表里（滚动条负责上下浏览）。
	# 展开模式：每页最多 EXPANDED_ROWS_PER_PAGE 行；通过把行按 `行号 - 页首行号` 重新定位，
	# 当前页从列表顶格开始，页外的行落在视口外由 ScrollContainer 裁掉，末页不足一页时顶部对齐。
	var total_rows := wanted.size()
	_exe_page_count = 1
	if _main_expanded:
		_exe_page_count = maxi(int(ceil(float(total_rows) / float(EXPANDED_ROWS_PER_PAGE))), 1)
		_exe_page = clampi(_exe_page, 0, _exe_page_count - 1)
	else:
		_exe_page = 0
	var page_first_row := _exe_page * EXPANDED_ROWS_PER_PAGE if _main_expanded else 0
	var total_offset := 0.0
	var row_index := 0
	for exe_name in wanted:
		var offset := total_offset
		if _main_expanded:
			offset = float(row_index - page_first_row) * MAIN_ROW_PITCH
		match exe_name:
			"initial_room.exe":
				# 没有按钮、没有三角，文字和其他没有三角的行（corridor_1.exe）对齐
				_initial_main_hover.position = Vector2(0.0, offset)
				_initial_main_file_name.position = Vector2(10.0, offset + 4.0)
				_initial_main_sub_divider.position = Vector2(10.0, offset + 54.0)
			"corridor_1.exe":
				_position_main_row(_main_hover, _main_file_name, _main_action_box,
					null, _main_sub_divider, offset, 10.0)
			"storage_room.exe":
				_position_main_row(_storage_main_hover, _storage_main_file_name,
					_storage_main_action_box, _storage_main_confirm_button,
					_storage_main_sub_divider, offset, 34.0)
				if _storage_status_menu != null:
					_storage_status_menu.position = Vector2(0.0, offset)
			"observation_room.exe":
				_position_main_row(_observation_main_hover, _observation_main_file_name,
					_observation_main_action_box, _observation_main_confirm_button,
					_observation_main_sub_divider, offset, 34.0)
				if _observation_status_menu != null:
					_observation_status_menu.position = Vector2(0.0, offset)
			STAIRWELL_EXE:
				# 没有三角，文字和其他没有三角的行（corridor_1.exe）对齐
				_position_main_row(_stairwell_main_hover, _stairwell_main_file_name,
					_stairwell_main_action_box, null,
					_stairwell_main_sub_divider, offset, 10.0)
		total_offset += MAIN_ROW_PITCH
		row_index += 1

	_executables_list.custom_minimum_size = Vector2(1012.0, maxf(total_offset, 1.0))
	if _main_expanded:
		# 展开模式：固定停在列表顶部，只显示当前页的行。
		_executables_scroll.scroll_vertical = 0
	elif _exe_scroll_bar != null:
		_exe_scroll_bar.call("sync_scroll", true)
	_update_scroll_affordances()


func _position_main_row(hover: ColorRect, name_label: Label, action: Panel,
		confirm: Button, divider: ColorRect, top: float, name_x: float) -> void:
	hover.position = Vector2(0.0, top)
	name_label.position = Vector2(name_x, top + 4.0)
	action.position = Vector2(860.0, top + 6.0)
	if confirm != null:
		confirm.position = Vector2(718.0, top + 6.0)
	divider.position = Vector2(10.0, top + 54.0)


func _storage_file_error() -> bool:
	return _storage_row_revealed and not _corridor_operating


func _storage_action_error() -> bool:
	return _started_executables.has("storage_room.exe") and not _corridor_operating


func _observation_file_error() -> bool:
	return _observation_row_revealed and not _corridor_operating


func _observation_action_error() -> bool:
	return _started_executables.has("observation_room.exe") and not _corridor_operating


func _stairwell_file_error() -> bool:
	return _stairwell_row_revealed and not _corridor_operating


func _stairwell_action_error() -> bool:
	return _started_executables.has(STAIRWELL_EXE) and not _corridor_operating


func _sync_main_actions() -> void:
	if not _main_action_loading:
		_main_action_label.text = "DISABLE" if _corridor_operating else "ENABLE"
	if _storage_action_loading:
		return
	if _storage_action_error():
		_storage_main_action_label.text = "[ERROR]"
		_storage_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_storage_main_action_box.add_theme_stylebox_override("panel", _action_error)
	elif _is_exe_sync_locked("storage_room.exe"):
		_storage_main_action_label.text = "DISABLE" if _storage_operating else "ENABLE"
		_storage_main_action_label.add_theme_color_override("font_color", ACTION_LOCKED_COLOR)
		_storage_main_action_box.add_theme_stylebox_override("panel", _action_locked)
	else:
		_storage_main_action_label.text = "DISABLE" if _storage_operating else "ENABLE"
		_storage_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_storage_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	if _observation_action_loading:
		return
	if _observation_action_error():
		_observation_main_action_label.text = "[ERROR]"
		_observation_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_observation_main_action_box.add_theme_stylebox_override("panel", _action_error)
	elif _is_exe_sync_locked("observation_room.exe"):
		_observation_main_action_label.text = "DISABLE" if _observation_operating else "ENABLE"
		_observation_main_action_label.add_theme_color_override("font_color", ACTION_LOCKED_COLOR)
		_observation_main_action_box.add_theme_stylebox_override("panel", _action_locked)
	else:
		_observation_main_action_label.text = "DISABLE" if _observation_operating else "ENABLE"
		_observation_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_observation_main_action_box.add_theme_stylebox_override("panel", _action_normal)
	if _stairwell_action_loading:
		return
	if _stairwell_action_error():
		_stairwell_main_action_label.text = "[ERROR]"
		_stairwell_main_action_label.add_theme_color_override("font_color", ERROR_RED)
		_stairwell_main_action_box.add_theme_stylebox_override("panel", _action_error)
	else:
		_stairwell_main_action_label.text = "DISABLE" if _stairwell_operating else "ENABLE"
		_stairwell_main_action_label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_stairwell_main_action_box.add_theme_stylebox_override("panel", _action_normal)


## CONFIRM 按钮：点击切换该行的确认状态；进入确认状态时记两条 RECORDS。
func _toggle_confirm(exe_name: String) -> void:
	# 没有三角 / SYNC 详情页的房间 exe 没有 CONFIRM，也不接受确认态。
	if not _exe_status_menus.has(exe_name):
		return
	if _confirmed_executables.has(exe_name):
		_confirmed_executables.erase(exe_name)
	else:
		_confirmed_executables[exe_name] = true
		_append_record(exe_name, "Confirmed.")
		_append_record(exe_name, "Understood.")
	_sync_confirm_buttons()


func is_executable_confirmed(exe_name: String) -> bool:
	return _exe_status_menus.has(exe_name) and _confirmed_executables.has(exe_name)


func _sync_confirm_buttons() -> void:
	_storage_main_confirm_button.call("set_active",
		_confirmed_executables.has(_storage_main_file_name.text))
	_observation_main_confirm_button.call("set_active",
		_confirmed_executables.has(_observation_main_file_name.text))


func _is_row_confirmed(exe_name: String) -> bool:
	return _exe_status_menus.has(exe_name) and _confirmed_executables.has(exe_name)


func _start_environment_operation(exe_name: String) -> void:
	if _started_executables.has(exe_name):
		return
	if exe_name == "storage_room.exe":
		if not _corridor_operating or _storage_loading:
			return
		_storage_loading = true
		_append_record(exe_name, "started for the first time")
		_storage_file_status.visible = true
		_storage_file_status.text = "[.]"
		await _animate_dots(_storage_file_status, "[OPERATING]")
		_storage_loading = false
		_storage_operating = true
		_apply_storage_room_state(true)
		_remember_executable(exe_name)
		if _player != null and _player.has_method("mark_executable_executed"):
			_player.call("mark_executable_executed", exe_name)
		_object_count += 1
		_update_object_count()
		_refresh_file_rows()
		_refresh_main_rows()
		_sync_main_actions()
		return

	if exe_name == "observation_room.exe":
		if not _corridor_operating or _observation_loading or _observation_denied:
			return
		_observation_loading = true
		_observation_file_status.visible = true
		_observation_file_status.text = "[.]"
		await _animate_dots(_observation_file_status, "[OPERATING]")
		_observation_loading = false
		if not _observation_data_available():
			# 电脑里还没有观察室的数据（没插 U 盘，或插了但还没被吸收完）：不显示 [OPERATING]、
			# 不算启动、不出房间；红字闪三遍后消失。
			# 往 RECORDS 里追加一条失败记录（记录文本用房间名，与用户要求一致）。
			_observation_denied = true
			_append_record("Observation Room", "failed to operate.")
			await _blink_observation_no_data()
			return
		_append_record(exe_name, "started for the first time")
		_observation_operating = true
		_apply_observation_room_state(true)
		_remember_executable(exe_name)
		if _player != null and _player.has_method("mark_executable_executed"):
			_player.call("mark_executable_executed", exe_name)
		_object_count += 1
		_update_object_count()
		_refresh_file_rows()
		_refresh_main_rows()
		_sync_main_actions()
		return

	if exe_name == STAIRWELL_EXE:
		if not _corridor_operating or _stairwell_loading:
			return
		_stairwell_loading = true
		_append_record(exe_name, "started for the first time")
		_stairwell_file_status.visible = true
		_stairwell_file_status.text = "[.]"
		await _animate_dots(_stairwell_file_status, "[OPERATING]")
		_stairwell_loading = false
		_stairwell_operating = true
		_apply_stairwell_state(true)
		_remember_executable(exe_name)
		if _player != null and _player.has_method("mark_executable_executed"):
			_player.call("mark_executable_executed", exe_name)
		_object_count += 1
		_update_object_count()
		_refresh_file_rows()
		_refresh_main_rows()
		_sync_main_actions()
		return

	if exe_name != "corridor_1.exe" or _file_loading:
		return
	_file_loading = true
	_append_record(exe_name, "started for the first time")
	_file_status.visible = true
	_file_status.text = "[.]"
	await _animate_dots(_file_status, "[OPERATING]")
	_file_loading = false
	_corridor_operating = true
	_storage_row_revealed = true
	_observation_row_revealed = true
	_stairwell_row_revealed = true
	_apply_corridor_state(true)
	_apply_storage_room_state(_storage_operating)
	_apply_observation_room_state(_observation_operating)
	_apply_stairwell_state(_stairwell_operating)
	_remember_executable(exe_name)
	if _player != null and _player.has_method("mark_executable_executed"):
		_player.call("mark_executable_executed", exe_name)
	_object_count += 1
	_update_object_count()
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


## 电脑里是否已经存有观察室的数据：U 盘插到底后被吸收，吸收完成时 USBPort 把 data_id 写进
## 电脑的 DataStore（运行时创建在 Computer 下的节点，进 data_store 组），这里按 group 查。
## 不再看「U 盘是否插着」：数据吸收完 U 盘就消失了，程序该一直能开（读档恢复也一样）。
## 兜底：场景里完全没有 DataStore（不经过 USBPort 的旧测试场景）时才退回旧的 is_inserted() 判断。
func _observation_data_available() -> bool:
	var stores := get_tree().get_nodes_in_group("data_store")
	for store in stores:
		if store != null and store.has_method("has_data") and bool(store.call("has_data", OBSERVATION_DATA_ID)):
			return true
	if not stores.is_empty():
		# 有 DataStore 就以它为准：没有这份数据（U 盘还在手里/插着但没吸收完）= 拒绝。
		return false
	var drive := get_tree().get_first_node_in_group("usb_drive")
	return drive != null and drive.has_method("is_inserted") and bool(drive.call("is_inserted"))


## observation_room.exe 被拒绝启动：红色 "[NO RELEVANT DATA]" 闪三遍（节奏同 SYNC 的警告闪），
## 然后字样消失（行还在，可以再双击重试：插上 U 盘之后就是原逻辑）。
func _blink_observation_no_data() -> void:
	var label := _observation_file_status
	label.add_theme_color_override("font_color", ERROR_RED)
	label.text = USB_NO_DATA_TEXT
	for _i in range(USB_NO_DATA_BLINKS):
		label.visible = true
		await get_tree().create_timer(USB_NO_DATA_HALF).timeout
		label.visible = false
		await get_tree().create_timer(USB_NO_DATA_HALF).timeout
	label.text = ""
	label.visible = false
	_observation_denied = false
	if _corridor_operating:
		label.add_theme_color_override("font_color",
			FILE_HOVER_COLOR if _observation_file_hovered else FILE_NORMAL_COLOR)
	else:
		# 闪烁期间走廊被 DISABLE：回到正常的 [ERROR] 显示
		_refresh_file_rows()

func _start_main_action(storage: bool) -> void:
	if _file_loading or _storage_loading or _observation_loading or _stairwell_loading:
		return
	if storage:
		if _is_row_confirmed(_storage_main_file_name.text):
			return
		if _is_exe_sync_locked(_storage_main_file_name.text):
			return
		if _storage_action_loading or not _storage_main_row_visible or _storage_action_error():
			return
		var exe_name := _storage_main_file_name.text
		var current_text := _storage_main_action_label.text
		var event_text := "Disabled" if current_text == "DISABLE" else "Enabled"
		var next_text := "ENABLE" if current_text == "DISABLE" else "DISABLE"
		if current_text == "DISABLE":
			_storage_operating = false
			_apply_storage_room_state(false)
		else:
			if not _corridor_operating:
				return
			_storage_operating = true
			_apply_storage_room_state(true)
		_append_record(exe_name, event_text)
		_storage_action_loading = true
		await _animate_dots(_storage_main_action_label, next_text)
		_storage_action_loading = false
		_refresh_file_rows()
		return

	if _is_row_confirmed(_main_file_name.text):
		return
	if _main_action_loading or not _main_row_visible:
		return
	var exe_name := _main_file_name.text
	var current_text := _main_action_label.text
	var event_text := "Disabled" if current_text == "DISABLE" else "Enabled"
	var next_text := "ENABLE" if current_text == "DISABLE" else "DISABLE"
	if current_text == "DISABLE":
		_corridor_operating = false
		_storage_operating = false
		_observation_operating = false
		_stairwell_operating = false
		_apply_corridor_state(false)
		_apply_storage_room_state(false)
		_apply_observation_room_state(false)
		_apply_stairwell_state(false)
	else:
		_corridor_operating = true
		_apply_corridor_state(true)
		_apply_storage_room_state(false)
		_apply_observation_room_state(false)
		_apply_stairwell_state(_stairwell_operating)
	_append_record(exe_name, event_text)
	_main_action_loading = true
	await _animate_dots(_main_action_label, next_text)
	_main_action_loading = false
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _start_observation_main_action() -> void:
	if _file_loading or _storage_loading or _observation_loading:
		return
	if _is_row_confirmed(_observation_main_file_name.text):
		return
	if _is_exe_sync_locked(_observation_main_file_name.text):
		return
	if _observation_action_loading or not _observation_main_row_visible or _observation_action_error():
		return
	var exe_name := _observation_main_file_name.text
	var current_text := _observation_main_action_label.text
	var event_text := "Disabled" if current_text == "DISABLE" else "Enabled"
	var next_text := "ENABLE" if current_text == "DISABLE" else "DISABLE"
	if current_text == "DISABLE":
		_observation_operating = false
		_apply_observation_room_state(false)
	else:
		if not _corridor_operating:
			return
		_observation_operating = true
		_apply_observation_room_state(true)
	_append_record(exe_name, event_text)
	_observation_action_loading = true
	await _animate_dots(_observation_main_action_label, next_text)
	_observation_action_loading = false
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _start_stairwell_main_action() -> void:
	if _file_loading or _storage_loading or _observation_loading or _stairwell_loading:
		return
	if _is_row_confirmed(_stairwell_main_file_name.text):
		return
	if _stairwell_action_loading or not _stairwell_main_row_visible or _stairwell_action_error():
		return
	var exe_name := _stairwell_main_file_name.text
	var current_text := _stairwell_main_action_label.text
	var event_text := "Disabled" if current_text == "DISABLE" else "Enabled"
	var next_text := "ENABLE" if current_text == "DISABLE" else "DISABLE"
	if current_text == "DISABLE":
		_stairwell_operating = false
		_apply_stairwell_state(false)
	else:
		if not _corridor_operating:
			return
		_stairwell_operating = true
		_apply_stairwell_state(true)
	_append_record(exe_name, event_text)
	_stairwell_action_loading = true
	await _animate_dots(_stairwell_main_action_label, next_text)
	_stairwell_action_loading = false
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _ensure_corridor() -> void:
	if _corridor != null:
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_corridor = SceneNodes.find(scene, SceneNodes.CORRIDOR, false) as Node3D
	if _corridor == null:
		return
	_corridor_collision = _corridor.find_child("CorridorCollision", true, false) as CollisionObject3D
	_storage_door_block = _corridor.find_child("Storage Door Block", true, false) as Node3D
	_observation_door_block = _corridor.find_child("Observation Door Block", true, false) as Node3D
	_storage_door_body = null
	if _storage_door_block != null:
		_storage_door_body = _storage_door_block.get_node_or_null("Collision") as CollisionObject3D
	if _storage_door_body != null:
		_storage_door_layer = _storage_door_body.collision_layer
		_storage_door_mask = _storage_door_body.collision_mask
	_observation_door_body = null
	if _observation_door_block != null:
		_observation_door_body = _observation_door_block.get_node_or_null("Collision") as CollisionObject3D
	if _observation_door_body != null:
		_observation_door_layer = _observation_door_body.collision_layer
		_observation_door_mask = _observation_door_body.collision_mask
	_stairwell_seal = _corridor.find_child("Stairwell Seal", true, false) as Node3D
	_stairwell_seal_body = null
	if _stairwell_seal != null:
		_stairwell_seal_body = _stairwell_seal.get_node_or_null("Collision") as CollisionObject3D
	if _stairwell_seal_body != null:
		_stairwell_seal_layer = _stairwell_seal_body.collision_layer
		_stairwell_seal_mask = _stairwell_seal_body.collision_mask
		if _stairwell_seal_layer == 0:
			_stairwell_seal_layer = 1
		if _stairwell_seal_mask == 0:
			_stairwell_seal_mask = 1
	_corridor_extra_collisions.clear()
	_corridor_extra_layers.clear()
	_corridor_extra_masks.clear()
	for node in _corridor.find_children("*", "CollisionObject3D", true, false):
		var body := node as CollisionObject3D
		if body == null or body == _corridor_collision or body == _storage_door_body \
				or body == _observation_door_body or body == _stairwell_seal_body:
			continue
		_corridor_extra_collisions.append(body)
		_corridor_extra_layers.append(body.collision_layer)
		_corridor_extra_masks.append(body.collision_mask)
	_stairwell = SceneNodes.find(scene, SceneNodes.STAIRWELL, false) as Node3D
	_stairwell_collisions.clear()
	_stairwell_layers.clear()
	_stairwell_masks.clear()
	_stairwell_lights.clear()
	_stairwell_light_visible.clear()
	if _stairwell != null:
		for node in _stairwell.find_children("*", "Light3D", true, false):
			var stair_light := node as Light3D
			if stair_light == null:
				continue
			_stairwell_lights.append(stair_light)
			_stairwell_light_visible.append(stair_light.visible)
		for node in _stairwell.find_children("*", "CollisionObject3D", true, false):
			var stair_body := node as CollisionObject3D
			if stair_body == null:
				continue
			# 交互命中盒（门把手，layer=2）不跟着清零：楼梯间整体隐藏后本来也点不到，
			# 清零反而会把它叠回去时的原始层记成 1。
			if stair_body.collision_layer != 0 and (stair_body.collision_layer & 1) == 0:
				continue
			_stairwell_collisions.append(stair_body)
			# 若解析时楼梯间已经处于 DISABLE 状态（层被清零），按默认 1/1 记住，
			# 否则恢复时会把 0 当成“原始值”，一关就再也开不回来。
			_stairwell_layers.append(stair_body.collision_layer if stair_body.collision_layer != 0 else 1)
			_stairwell_masks.append(stair_body.collision_mask if stair_body.collision_mask != 0 else 1)
	_storage_room = SceneNodes.find(scene, SceneNodes.STORAGE_ROOM, false) as Node3D
	if _storage_room != null:
		_storage_collisions.clear()
		_storage_collision_layers.clear()
		_storage_collision_masks.clear()
		for node in _storage_room.find_children("*", "CollisionObject3D", true, false):
			var body := node as CollisionObject3D
			if body == null:
				continue
			_storage_collisions.append(body)
			_storage_collision_layers.append(body.collision_layer)
			_storage_collision_masks.append(body.collision_mask)
		_storage_lights.clear()
		_storage_light_visible.clear()
		for node in _storage_room.find_children("*", "Light3D", true, false):
			var light := node as Light3D
			if light == null:
				continue
			_storage_lights.append(light)
			_storage_light_visible.append(light.visible)
	_observation_room = SceneNodes.find(scene, SceneNodes.OBSERVATION_ROOM, false) as Node3D
	if _observation_room != null:
		_observation_collisions.clear()
		_observation_collision_layers.clear()
		_observation_collision_masks.clear()
		for node in _observation_room.find_children("*", "CollisionObject3D", true, false):
			var body := node as CollisionObject3D
			if body == null:
				continue
			_observation_collisions.append(body)
			_observation_collision_layers.append(body.collision_layer)
			_observation_collision_masks.append(body.collision_mask)
		_observation_lights.clear()
		_observation_light_visible.clear()
		for node in _observation_room.find_children("*", "Light3D", true, false):
			var light := node as Light3D
			if light == null:
				continue
			_observation_lights.append(light)
			_observation_light_visible.append(light.visible)
	_hanging_sign = SceneNodes.find(scene, SceneNodes.HANGING_SIGN, false)
	_player = SceneNodes.find(scene, SceneNodes.CHARACTER, false)
	_apply_corridor_state(_corridor_operating)
	_apply_storage_room_state(_storage_operating)
	_apply_observation_room_state(_observation_operating)
	_refresh_file_rows()
	_refresh_main_rows()
	_sync_main_actions()


func _apply_corridor_state(enabled: bool) -> void:
	if _corridor == null:
		return
	_corridor.visible = enabled
	for node in _corridor.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).visible = enabled
	if _corridor_collision != null:
		_corridor_collision.collision_layer = 1 if enabled else 0
		_corridor_collision.collision_mask = 1 if enabled else 0
	for i in range(_corridor_extra_collisions.size()):
		var body := _corridor_extra_collisions[i]
		body.collision_layer = _corridor_extra_layers[i] if enabled else 0
		body.collision_mask = _corridor_extra_masks[i] if enabled else 0
	# 楼梯间挂在走廊尽头：走廊关了它必须一起消失，但走廊开、楼梯间单独关时
	# 由 _apply_stairwell_state 决定，这里只跟着走廊的开关走一遍。
	if _stairwell != null:
		_apply_stairwell_state(_stairwell_operating)
	if _hanging_sign != null and _hanging_sign.has_method("set_corridor_visible"):
		_hanging_sign.call("set_corridor_visible", enabled)


## 楼梯间：走廊开通且自身启用时才显示；没启用时用 Stairwell Seal 把走廊尽头封上，
## 否则玩家会从走廊直接踏进虚空。
func _apply_stairwell_state(enabled: bool) -> void:
	if _stairwell == null:
		return
	var on := enabled and _corridor_operating
	if not on and _stairwell.visible:
		for i in range(_stairwell_lights.size()):
			_stairwell_light_visible[i] = _stairwell_lights[i].visible
	_stairwell.visible = on
	for i in range(_stairwell_lights.size()):
		_stairwell_lights[i].visible = _stairwell_light_visible[i] if on else false
	for i in range(_stairwell_collisions.size()):
		var body := _stairwell_collisions[i]
		body.collision_layer = _stairwell_layers[i] if on else 0
		body.collision_mask = _stairwell_masks[i] if on else 0
	var seal_on := _corridor_operating and not on
	if _stairwell_seal != null:
		_stairwell_seal.visible = seal_on
	if _stairwell_seal_body != null:
		_stairwell_seal_body.collision_layer = _stairwell_seal_layer if seal_on else 0
		_stairwell_seal_body.collision_mask = _stairwell_seal_mask if seal_on else 0


func _apply_storage_room_state(enabled: bool) -> void:
	if _storage_room == null:
		return
	var on := enabled and _corridor_operating
	if not on and _storage_room.visible:
		for i in range(_storage_lights.size()):
			_storage_light_visible[i] = _storage_lights[i].visible
	_storage_room.visible = on
	for i in range(_storage_lights.size()):
		_storage_lights[i].visible = _storage_light_visible[i] if on else false
	for i in range(_storage_collisions.size()):
		var body := _storage_collisions[i]
		body.collision_layer = _storage_collision_layers[i] if on else 0
		body.collision_mask = _storage_collision_masks[i] if on else 0
	var block_on := _corridor_operating and not on
	if _storage_door_block != null:
		_storage_door_block.visible = block_on
	if _storage_door_body != null:
		_storage_door_body.collision_layer = _storage_door_layer if block_on else 0
		_storage_door_body.collision_mask = _storage_door_mask if block_on else 0


func _apply_observation_room_state(enabled: bool) -> void:
	if _observation_room == null:
		return
	var on := enabled and _corridor_operating
	if not on and _observation_room.visible:
		for i in range(_observation_lights.size()):
			_observation_light_visible[i] = _observation_lights[i].visible
	_observation_room.visible = on
	for i in range(_observation_lights.size()):
		_observation_lights[i].visible = _observation_light_visible[i] if on else false
	for i in range(_observation_collisions.size()):
		var body := _observation_collisions[i]
		body.collision_layer = _observation_collision_layers[i] if on else 0
		body.collision_mask = _observation_collision_masks[i] if on else 0
	var block_on := _corridor_operating and not on
	if _observation_door_block != null:
		_observation_door_block.visible = block_on
	if _observation_door_body != null:
		_observation_door_body.collision_layer = _observation_door_layer if block_on else 0
		_observation_door_body.collision_mask = _observation_door_mask if block_on else 0


func _refresh_file_rows() -> void:
	# initial_room.exe 永远在 ENVIRONMENT 里，且一开始就是 OPERATING
	_initial_file_name.visible = true
	_initial_file_status.visible = true
	_initial_file_status.text = "[OPERATING]"
	_initial_file_status.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
	if _corridor_operating:
		_storage_row_revealed = true
	var show_storage := _storage_row_revealed
	_storage_file_name.visible = show_storage
	if show_storage and not _corridor_operating:
		_storage_file_status.visible = true
		_storage_file_status.text = "[ERROR]"
		_storage_file_status.add_theme_color_override("font_color", ERROR_RED)
		_set_storage_file_hover(false)
	elif show_storage:
		_storage_file_status.visible = _storage_operating or _storage_loading
		if _storage_file_status.visible:
			if _storage_operating and not _storage_loading:
				_storage_file_status.text = "[OPERATING]"
			_storage_file_status.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		elif not _storage_loading:
			_storage_file_status.text = ""
	else:
		_storage_file_status.visible = false
		_storage_file_status.text = ""
	if _corridor_operating:
		_observation_row_revealed = true
	var show_observation := _observation_row_revealed
	_observation_file_name.visible = show_observation
	_sub_sub_divider_top.visible = show_storage
	_sub_sub_divider_bottom.visible = show_observation
	if show_observation and not _corridor_operating:
		_observation_file_status.visible = true
		_observation_file_status.text = "[ERROR]"
		_observation_file_status.add_theme_color_override("font_color", ERROR_RED)
		_set_observation_file_hover(false)
		_set_stairwell_file_hover(false)
	elif show_observation and _observation_denied:
		# U 盘闸门拒绝启动：红色 "[NO RELEVANT DATA]" 的闪烁/消失由 _blink_observation_no_data 管
		pass
	elif show_observation:
		_observation_file_status.visible = _observation_operating or _observation_loading
		if _observation_file_status.visible:
			if _observation_operating and not _observation_loading:
				_observation_file_status.text = "[OPERATING]"
			_observation_file_status.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		elif not _observation_loading:
			_observation_file_status.text = ""
	else:
		_observation_file_status.visible = false
		_observation_file_status.text = ""

	if _corridor_operating:
		_stairwell_row_revealed = true
	var show_stairwell := _stairwell_row_revealed
	_stairwell_file_name.visible = show_stairwell
	_sub_sub_divider_third.visible = show_stairwell
	if show_stairwell and not _corridor_operating:
		_stairwell_file_status.visible = true
		_stairwell_file_status.text = "[ERROR]"
		_stairwell_file_status.add_theme_color_override("font_color", ERROR_RED)
		_set_stairwell_file_hover(false)
	elif show_stairwell:
		_stairwell_file_status.visible = _stairwell_operating or _stairwell_loading
		if _stairwell_file_status.visible:
			if _stairwell_operating and not _stairwell_loading:
				_stairwell_file_status.text = "[OPERATING]"
			_stairwell_file_status.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		elif not _stairwell_loading:
			_stairwell_file_status.text = ""
	else:
		_stairwell_file_status.visible = false
		_stairwell_file_status.text = ""

	var divider_y := 260.0
	if show_storage:
		divider_y = 314.0
	if show_observation:
		divider_y = 368.0
	if show_stairwell:
		divider_y = 422.0
	_sub_divider.offset_top = divider_y
	_sub_divider.offset_bottom = divider_y + 2.0

	_file_status.visible = _corridor_operating or _file_loading
	if _file_status.visible:
		if _corridor_operating and not _file_loading:
			_file_status.text = "[OPERATING]"
	elif not _file_loading:
		_file_status.text = ""


func _timestamp() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "[%02d %s %d][%02d:%02d:%02d]" % [
		int(now["day"]),
		MONTHS[int(now["month"]) - 1],
		int(now["year"]),
		int(now["hour"]), int(now["minute"]), int(now["second"]),
	]


func _append_record(exe_name: String, event_text: String) -> void:
	_records.append("%s %s %s" % [_timestamp(), exe_name, event_text])
	_refresh_records_ui()


func _refresh_records_ui() -> void:
	for child in _records_list.get_children():
		_records_list.remove_child(child)
		child.queue_free()
	for line in _records:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(0, 32)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", 24)
		label.add_theme_color_override("font_color", FILE_NORMAL_COLOR)
		_records_list.add_child(label)


## 1..6 个点循环三遍，然后显示最终文字
func _animate_dots(label: Label, final_text: String) -> void:
	for _cycle in range(3):
		for count in range(1, 7):
			var dots := ""
			for _i in range(count):
				dots += "."
			label.text = "[" + dots + "]"
			await get_tree().create_timer(0.1).timeout
	label.text = final_text
