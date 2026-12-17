extends Node

## 全局设置（autoload 名 Settings）。所有值都存在 user://settings.cfg，
## 启动时读回来并立刻作用到引擎上。
##
## 分组：音频 / 显示 / 控制 / 辅助功能 / 按键绑定

const PATH := "user://settings.cfg"

## 需要单独调音量的总线（Master 之外的都在运行时创建）
const EXTRA_BUSES := ["Voice", "SFX", "Ambience"]
## Master 上的保护性硬限幅：只压掉超过 -1 dBFS 的峰值（旁白校准后的峰值、多声叠加），
## 不参与各声部的相对平衡。由 _ensure_master_limiter() 幂等挂载，不会重复添加。
const MASTER_LIMITER_CEILING_DB := -1.0
const MASTER_LIMITER_RELEASE := 0.1

# --- 音频 ---
var volume: float = 1.0
var voice: float = 1.0
var sfx: float = 1.0
var ambience: float = 1.0

# --- 控制 ---
## 鼠标灵敏度倍率（1.0 = 脚本里的默认值）
var mouse_scale: float = 1.0
## 反转 Y 轴
var invert_y: bool = false
## 蹲下：true = 按一下切换，false = 按住
var crouch_toggle: bool = false
## 准星样式：0 = FOCUS（默认，无中心准星）、1 = DOT（中心小点）、2 = CROSS（原来的十字准星）
var crosshair_style: int = 0

# --- 显示 ---
## 最大帧率（0 = 不限）；默认 60，避免高刷屏白烧一倍功耗
var max_fps: int = 60
## 垂直同步
var vsync: bool = true
## 相机曝光（越亮越能看清黑房间）
var exposure: float = 1.02
## 视场角
var fov: float = 75.0
## 全屏
var fullscreen: bool = false
## 3D 质量：0 = 省电（720p）、1 = 平衡（1080p）、2 = 清晰（1440p）
## 只影响 3D 内部分辨率，HUD/字幕仍是原生分辨率
var render_quality: int = 1

# --- 辅助功能 ---
## 减弱 CRT 闪烁
var reduce_flicker: bool = false
## 字幕底衬不透明度（0 = 无）
var subtitle_bg: float = 0.45
## 走路时镜头晃动幅度（1.0 = 100%）
var camera_sway: float = 1.0
## 移动时手持物上下晃动幅度（1.0 = 100%）
var held_bob: float = 1.0
## 屏幕左侧物品栏不透明度（0 = 完全透明，1 = 原样）
var inventory_opacity: float = 1.0
## 屏幕左侧物品栏大小倍率（0.75 = 默认 48 px 槽位，1.0 = 原来的 64 px，范围 0.5–1.5）
var inventory_scale: float = 0.75

## 按键绑定：action 名 → {"kind": "key", "code": 物理键码} 或
## {"kind": "mouse", "button": 鼠标键}。空字典 = 用项目里配的默认绑定。
var bindings: Dictionary = {}
## 项目里原始绑定，用于"恢复默认"
var _default_bindings: Dictionary = {}


func _ready() -> void:
	_ensure_buses()
	_capture_default_bindings()
	load_settings()
	apply_audio()
	apply_bindings()
	apply_display()
	_setup_3d_scaling()


## 让 Voice / SFX / Ambience 三条总线存在（没有就建，发送到 Master），并确保 Master 有 limiter
func _ensure_buses() -> void:
	for bus_name: String in EXTRA_BUSES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")
	_ensure_master_limiter()


## Master 上的温和硬限幅（-1 dBFS，无前级增益），作为削波保护，不替代上面的分类校准
func _ensure_master_limiter() -> void:
	var master := AudioServer.get_bus_index("Master")
	if master == -1:
		return
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			return
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = MASTER_LIMITER_CEILING_DB
	limiter.pre_gain_db = 0.0
	limiter.release = MASTER_LIMITER_RELEASE
	AudioServer.add_bus_effect(master, limiter)


## 把四路音量写进总线
func apply_audio() -> void:
	_set_bus_volume("Master", volume)
	_set_bus_volume("Voice", voice)
	_set_bus_volume("SFX", sfx)
	_set_bus_volume("Ambience", ambience)


func _set_bus_volume(bus_name: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		return
	var db := linear_to_db(maxf(value, 0.0001)) if value > 0.0 else -80.0
	AudioServer.set_bus_volume_db(index, db)


## 帧率上限、垂直同步、全屏
func apply_display() -> void:
	Engine.max_fps = max_fps
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


## 3D 质量档位 → 内部渲染高度上限（物理像素）。
## 不管窗口/全屏多大，3D 最多渲染到这个高度，再用 FSR 放大到窗口大小。
## 2D HUD 仍然是原生分辨率，所以字不会糊。
## 参考值用「窗口逻辑高度 × 屏幕缩放」算物理高度，避免 macOS 全屏下
## get_texture().get_size() 给出异常大的值。
const RENDER_QUALITY_HEIGHTS := [720.0, 1080.0, 1440.0]
## 下限放低到 0.2，让省电档在 4K/高 DPI 全屏下也能真的降下来
const MIN_3D_SCALE := 0.2


func _setup_3d_scaling() -> void:
	var win := get_window()
	win.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	win.size_changed.connect(_on_window_size_changed)
	_refresh_3d_scale_delayed()


func _on_window_size_changed() -> void:
	_refresh_3d_scale_delayed()


func _refresh_3d_scale_delayed() -> void:
	# 窗口尺寸刚变时，交换链还是旧的；等一帧再读实际像素尺寸
	await get_tree().process_frame
	_refresh_3d_scale()


func _refresh_3d_scale() -> void:
	var win := get_window()
	var screen := DisplayServer.window_get_current_screen()
	var physical_h := float(DisplayServer.window_get_size().y) * DisplayServer.screen_get_scale(screen)
	if physical_h <= 0.0:
		return
	var height: float = RENDER_QUALITY_HEIGHTS[clampi(render_quality, 0, 2)]
	var target := clampf(height / physical_h, MIN_3D_SCALE, 1.0)
	win.scaling_3d_scale = snappedf(target, 0.01)


## 玩家在设置里改 3D 质量后调用：重新算内部渲染分辨率
func apply_render_quality() -> void:
	_refresh_3d_scale_delayed()


## 曝光是场景里的 WorldEnvironment 属性，所以要把场景传进来
func apply_exposure(root: Node) -> void:
	if root == null:
		return
	var world_env := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env == null or world_env.environment == null:
		return
	world_env.environment.tonemap_exposure = exposure


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return

	mouse_scale = clampf(float(cfg.get_value("input", "mouse_scale", mouse_scale)), 0.1, 5.0)
	invert_y = bool(cfg.get_value("input", "invert_y", invert_y))
	crouch_toggle = bool(cfg.get_value("input", "crouch_toggle", crouch_toggle))
	crosshair_style = clampi(int(cfg.get_value("hud", "crosshair_style", crosshair_style)), 0, 2)
	bindings.clear()
	var saved: Variant = cfg.get_value("input", "bindings", {})
	if saved is Dictionary:
		for action in saved:
			var value: Variant = saved[action]
			if value is Dictionary and value.has("kind"):
				bindings[str(action)] = (value as Dictionary).duplicate()
			elif typeof(value) == TYPE_INT:
				# 旧存档：只存了物理键码
				bindings[str(action)] = {"kind": "key", "code": int(value)}

	volume = clampf(float(cfg.get_value("audio", "master", volume)), 0.0, 1.0)
	voice = clampf(float(cfg.get_value("audio", "voice", voice)), 0.0, 1.0)
	sfx = clampf(float(cfg.get_value("audio", "sfx", sfx)), 0.0, 1.0)
	ambience = clampf(float(cfg.get_value("audio", "ambience", ambience)), 0.0, 1.0)

	max_fps = maxi(0, int(cfg.get_value("display", "max_fps", max_fps)))
	vsync = bool(cfg.get_value("display", "vsync", vsync))
	exposure = clampf(float(cfg.get_value("display", "exposure", exposure)), 0.6, 1.8)
	fov = clampf(float(cfg.get_value("display", "fov", fov)), 60.0, 110.0)
	fullscreen = bool(cfg.get_value("display", "fullscreen", fullscreen))
	render_quality = clampi(int(cfg.get_value("display", "render_quality", render_quality)), 0, 2)

	reduce_flicker = bool(cfg.get_value("access", "reduce_flicker", reduce_flicker))
	subtitle_bg = clampf(float(cfg.get_value("access", "subtitle_bg", subtitle_bg)), 0.0, 1.0)
	camera_sway = clampf(float(cfg.get_value("access", "camera_sway", camera_sway)), 0.0, 2.0)
	held_bob = clampf(float(cfg.get_value("access", "held_bob", held_bob)), 0.0, 2.0)
	inventory_opacity = clampf(float(cfg.get_value("access", "inventory_opacity", inventory_opacity)), 0.0, 1.0)
	inventory_scale = clampf(float(cfg.get_value("access", "inventory_scale", inventory_scale)), 0.5, 1.5)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("input", "mouse_scale", mouse_scale)
	cfg.set_value("input", "invert_y", invert_y)
	cfg.set_value("input", "crouch_toggle", crouch_toggle)
	cfg.set_value("input", "bindings", bindings)
	cfg.set_value("hud", "crosshair_style", crosshair_style)

	cfg.set_value("audio", "master", volume)
	cfg.set_value("audio", "voice", voice)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("audio", "ambience", ambience)

	cfg.set_value("display", "max_fps", max_fps)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "exposure", exposure)
	cfg.set_value("display", "fov", fov)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "render_quality", render_quality)

	cfg.set_value("access", "reduce_flicker", reduce_flicker)
	cfg.set_value("access", "subtitle_bg", subtitle_bg)
	cfg.set_value("access", "camera_sway", camera_sway)
	cfg.set_value("access", "held_bob", held_bob)
	cfg.set_value("access", "inventory_opacity", inventory_opacity)
	cfg.set_value("access", "inventory_scale", inventory_scale)
	cfg.save(PATH)


# --- 按键绑定 ---

## 把 bindings 里的绑定真正写进 InputMap
func apply_bindings() -> void:
	for action: String in bindings:
		_apply_binding(action, bindings[action])


## 当前 action 的绑定（没改过就取项目默认）
func binding_for(action: String) -> Dictionary:
	if bindings.has(action) and bindings[action] is Dictionary:
		return (bindings[action] as Dictionary).duplicate()
	if _default_bindings.has(action) and _default_bindings[action] is Dictionary:
		return (_default_bindings[action] as Dictionary).duplicate()
	if not InputMap.has_action(action):
		return {}
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			return {"kind": "key", "code": key.physical_keycode}
		var mouse := event as InputEventMouseButton
		if mouse != null:
			return {"kind": "mouse", "button": mouse.button_index}
	return {}


## 兼容旧调用：只取键盘键码
func keycode_for(action: String) -> int:
	var binding := binding_for(action)
	if binding.get("kind", "") == "key":
		return int(binding.get("code", 0))
	return 0


## 提示/按键页里显示这个绑定：键盘返回 "E"/"Shift"，鼠标返回 "RIGHT CLICK"
func action_label(action: String) -> String:
	var binding := binding_for(action)
	match str(binding.get("kind", "")):
		"key":
			var code := int(binding.get("code", 0))
			return OS.get_keycode_string(code) if code != 0 else ""
		"mouse":
			return _mouse_label(int(binding.get("button", 0)))
	return ""


## 按键页按钮用；键盘保留原样，鼠标全大写
func binding_text(action: String) -> String:
	return action_label(action)


## 提示句：键盘是 "Press [E]"，鼠标是 "Right click"
func action_hint(action: String) -> String:
	var binding := binding_for(action)
	match str(binding.get("kind", "")):
		"key":
			var label := action_label(action)
			return "Press [%s]" % label if not label.is_empty() else "Press the key"
		"mouse":
			return _mouse_phrase(int(binding.get("button", 0)))
	return "Press the key"


## 改一个 action 的绑定，立刻生效并落盘
func rebind_binding(action: String, binding: Dictionary) -> void:
	if not InputMap.has_action(action):
		return
	if not _is_valid_binding(binding):
		return
	bindings[action] = binding.duplicate()
	_apply_binding(action, binding)
	save_settings()


## 兼容旧调用：键盘绑定
func rebind(action: String, keycode: int) -> void:
	rebind_binding(action, {"kind": "key", "code": keycode})


## 把所有绑定恢复成项目默认
func reset_bindings() -> void:
	bindings.clear()
	for action: String in _default_bindings:
		_apply_binding(action, _default_bindings[action])
	save_settings()


func _is_valid_binding(binding: Dictionary) -> bool:
	match str(binding.get("kind", "")):
		"key":
			return int(binding.get("code", 0)) != 0
		"mouse":
			return int(binding.get("button", 0)) != 0
	return false


func _apply_binding(action: String, binding: Dictionary) -> void:
	if not InputMap.has_action(action) or not _is_valid_binding(binding):
		return
	InputMap.action_erase_events(action)
	var kind := str(binding.get("kind", ""))
	if kind == "key":
		var event := InputEventKey.new()
		event.physical_keycode = int(binding.get("code", 0))
		InputMap.action_add_event(action, event)
	elif kind == "mouse":
		var event := InputEventMouseButton.new()
		event.button_index = int(binding.get("button", 0))
		InputMap.action_add_event(action, event)


func _mouse_label(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT: return "LEFT CLICK"
		MOUSE_BUTTON_RIGHT: return "RIGHT CLICK"
		MOUSE_BUTTON_MIDDLE: return "MIDDLE CLICK"
		MOUSE_BUTTON_WHEEL_UP: return "WHEEL UP"
		MOUSE_BUTTON_WHEEL_DOWN: return "WHEEL DOWN"
		MOUSE_BUTTON_XBUTTON1: return "MOUSE 4"
		MOUSE_BUTTON_XBUTTON2: return "MOUSE 5"
	return "MOUSE %d" % button


func _mouse_phrase(button: int) -> String:
	match button:
		MOUSE_BUTTON_LEFT: return "Left click"
		MOUSE_BUTTON_RIGHT: return "Right click"
		MOUSE_BUTTON_MIDDLE: return "Middle click"
		MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
		MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
		MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
		MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
	return "Mouse %d" % button


## 记录每个 action 的项目默认绑定（必须在 apply_bindings 之前跑）
func _capture_default_bindings() -> void:
	_default_bindings.clear()
	for action in InputMap.get_actions():
		for event in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key != null:
				_default_bindings[action] = {"kind": "key", "code": key.physical_keycode}
				break
			var mouse := event as InputEventMouseButton
			if mouse != null:
				_default_bindings[action] = {"kind": "mouse", "button": mouse.button_index}
				break
