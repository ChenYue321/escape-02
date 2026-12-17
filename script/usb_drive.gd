extends Node3D
## 老式 U 盘（一次性数据钥匙）：桌上静置（desk）→ 被拿起握在镜头右下（pickup → held）→
## 插入电脑 USB 口（insert → inserted）→ 被电脑吸收（absorbing → absorbed，物理实体消失、接口空出）。
## 静置时跟着桌子/房间走（父节点是房间节点）；一旦被拿起就脱离房间挂到场景根上（保持位姿），
## 这样握持或插在电脑上时不会被房间的显隐/开关影响。
##
## 可复用契约（端口侧见 usb_port.gd）：
##   · insert()：插到底后进入 INSERTED，发 insert_completed；
##   · absorb()：端口在插到底后调用，播「像素格解离 + 光点被吸进端口」演出，完成后进入 ABSORBED，
##     隐藏自身并发 absorbed(data_id)——data_id 就是这份数据在电脑 DataStore 里的标记；
##   · 新钥匙改 data_id（以及需要的话 absorb_duration）即可复用整套流程；
##     存档里 INSERT / INSERTED / ABSORBING / ABSORBED 都记成 "absorbed"（目标态）。

## 插到底时发出（端口据此开始「停顿 → 吸收」流程）。
signal insert_completed
## 数据被电脑吸收完毕时发出，携带这份数据的标记 data_id。
signal absorbed(data_id: String)

@export var pickup_body_path: NodePath = NodePath("Pickup")
## 插到底时的世界变换（Initial Room 电脑右侧 USB 口，主机缩放 0.9 后的世界坐标）。
@export var inserted_world_transform: Transform3D = Transform3D(Basis(), Vector3(0.11674036, 0.76549997, -2.40428114))
## 插入第一阶段「找位置」的目标：最开始建模时的摆放位——插头尖端停在 USB 口沿处、整根露在外面
## （Desk 本地 (0.133654874, 0.1155, 0.0957189713)，单位基）。第二段从这里平移 16.9 mm 插到底。
@export var insert_approach_world_transform: Transform3D = Transform3D(Basis(), Vector3(0.133654874, 0.7655, -2.40428103))
## 握持时相对相机的位姿（相机局部空间）：屏幕右下靠近镜头、标签面朝镜头，金属插头朝屏幕左侧。
@export var hand_local_position: Vector3 = Vector3(0.0869, -0.0647, -0.1778)
## 同时举着扫描仪时（扫描仪占着右下角）改放到它左侧，避免 U 盘被扫描仪画面整个挡住。
@export var hand_local_position_with_scanner: Vector3 = Vector3(0.0321, -0.0672, -0.1778)
@export var hand_local_euler_degrees: Vector3 = Vector3(88.0, 14.0, 20.0)
## 拿起 / 插入所需秒数。
@export var pickup_duration: float = 0.38
## 插入分两段：先移到口沿外对准（approach），再纯平移慢慢插进去（slide）。
@export var insert_approach_duration: float = 0.45
@export var insert_slide_duration: float = 0.75
## 这份数据被电脑记住时的标记（观察室程序查的就是 "observation_room"）。
@export var data_id: String = "observation_room"
## 从开始吸收到完全解离的秒数（不含端口侧的 absorb_delay 停顿）。
@export var absorb_duration: float = 2.1

enum State { DESK, PICKUP, HELD, INSERT, INSERTED, ABSORBING, ABSORBED }

const ABSORB_SHADER := preload("res://shaders/data_absorb.gdshader")
## 解离像素格的边长（米）；U 盘长 7.3 cm、截面约 2 cm → 长度方向约 43 格、截面约 12×12 格。
const ABSORB_CELL := Vector3(0.0017, 0.0017, 0.0017)
## 消失边缘发亮带的宽度（米）。
const ABSORB_EDGE := 0.006
## 解离扫掠覆盖的本地 x 范围（0 = 插头尖端 / 口内深处，0.073 = 钥匙环尾端）。
const ABSORB_SPAN := 0.075
## 断口发光的峰值倍率（只亮边缘几排格子，整体不过曝）。
const ABSORB_GLOW := 1.8
## 光点粒子数量、单颗飞行时间（秒）、粒子方块边长（米）。
const ABSORB_PARTICLES := 84
const ABSORB_FLY_TIME := 0.64
const ABSORB_PIXEL_SIZE := 0.0022
## 插口处的微光（OmniLight3D）峰值能量：刻意压得很低，避免刺眼。
const ABSORB_LIGHT_PEAK := 0.3
## 粒子被吸进口内的终点（U 盘本地坐标）：x≈0.017 是口沿，略往里一点；口内截面 11×17 mm。
const ABSORB_MOUTH_MIN := Vector3(0.0165, -0.0035, -0.0055)
const ABSORB_MOUTH_MAX := Vector3(0.020, 0.0035, 0.0055)

var _state: int = State.DESK
var _home_parent: Node3D
var _desk_transform: Transform3D
var _pickup_body: CollisionObject3D
var _anim_from: Transform3D
var _t: float = 0.0
var _time: float = 0.0
## 走路时的上下拖动相位 / 当前幅度（与 held_scanner.gd 同步）。
var _walk_phase: float = 0.0
var _walk_amount: float = 0.0
## 插入动画是否已进入第二段（平移插入）。false = 还在第一阶段「找位置」。
var _insert_sliding: bool = false
## 0 = 只有 U 盘在手（右下角）；1 = 同时举着扫描仪（让到扫描仪左侧）。平滑过渡。
var _scanner_shift: float = 0.0
## 上一帧是否正握在手上（用于检测「刚切换到 U 盘」的瞬间，直接对齐握持位姿）。
var _was_held_in_hand: bool = false

## 吸收演出：进度 0→1、开始时 U 盘的全局变换（粒子与着色器都以它为基准）。
var _absorb_t: float = 0.0
var _absorb_xform: Transform3D
var _absorb_materials: Array[ShaderMaterial] = []
## 每个被替换成解离材质的网格及其原材质（apply_save("desk") 时还原）。
var _absorb_originals: Array = []
## 光点粒子：每个元素 {start, target, swirl, release, life, size, tint}（U 盘本地坐标 / 秒）。
var _absorb_particles: Array[Dictionary] = []
var _vfx: MultiMeshInstance3D
var _vfx_time: float = 0.0
var _vfx_end: float = 0.0
## 插口微光（吸收开始时创建，随 U 盘隐藏）。
var _glow_light: OmniLight3D

func _ready() -> void:
	add_to_group("save_state")
	add_to_group("usb_drive")
	add_to_group("computer_pickup")
	_home_parent = get_parent() as Node3D
	_desk_transform = transform
	_pickup_body = get_node_or_null(pickup_body_path) as CollisionObject3D
	_set_pickup_enabled(true)


func _process(delta: float) -> void:
	# 吸收粒子比解离本体活得久一点（尾部最后几颗还要飞进口里），所以独立推进。
	if _vfx != null:
		_advance_vfx(delta)
	# 手持格切换的瞬间：直接对齐到目标握持位姿（不带着上一件物品的偏移量滑过去）。
	# 之前这里会从「让到扫描仪左侧」的位置 0.15 s 滑回「独持」位置，看上去就像
	# 切到 U 盘时它往右挪了一下；单手持物品时扫描仪此刻已经不在手上，偏移应为 0。
	var held_now := _held_by_inventory()
	if held_now != _was_held_in_hand:
		_was_held_in_hand = held_now
		if held_now:
			_scanner_shift = 0.0
			_time = 0.0
			_walk_phase = 0.0
			_walk_amount = 0.0
	if _state == State.PICKUP or _state == State.HELD:
		var want_shift := 1.0 if (held_now and _scanner_shown()) else 0.0
		_scanner_shift = move_toward(_scanner_shift, want_shift, delta / 0.15)
	match _state:
		State.PICKUP:
			# 拿起动画中途被切到别的物品位/空手：直接收进「不在手上」的状态。
			if not _held_by_inventory():
				_state = State.HELD
				visible = false
				return
			var cam := _main_camera()
			if cam == null:
				return
			_t = minf(1.0, _t + delta / pickup_duration)
			var target := _hand_world(cam, 0.0)
			global_transform = _pose(_anim_from, target, _ease(_t), sin(PI * _t) * 0.035)
			if _t >= 1.0:
				_state = State.HELD
				_time = 0.0
				visible = true
				global_transform = _hand_world(cam, _time)
		State.HELD:
			# 不在物品栏当前手持格上：右下角不可见、不跟随镜头、不提供任何功能。
			if not _held_by_inventory():
				if visible:
					visible = false
				return
			_time += delta
			_update_walk_bob(delta)
			# 与聚焦 HUD（准星、物品栏、扫描仪手持）同一时机隐藏/显现。
			visible = _focus_hud_visible()
			var cam := _main_camera()
			if cam != null:
				global_transform = _hand_world(cam, _time)
		State.INSERT:
			if not _insert_sliding:
				# 第一段：从手里移到 USB 口外侧的建模位，对准插口（带一点起落弧线）。
				_t = minf(1.0, _t + delta / maxf(insert_approach_duration, 0.001))
				global_transform = _pose(_anim_from, insert_approach_world_transform, _ease(_t), sin(PI * _t) * 0.012)
				if _t >= 1.0:
					_insert_sliding = true
					_t = 0.0
					_anim_from = global_transform
			else:
				# 第二段：从口沿外沿插口轴线纯平移插到底（姿态不变，不加抬升弧线）。
				_t = minf(1.0, _t + delta / maxf(insert_slide_duration, 0.001))
				global_transform = _pose(_anim_from, inserted_world_transform, _ease(_t), 0.0)
				if _t >= 1.0:
					global_transform = inserted_world_transform
					_state = State.INSERTED
					visible = true
					# 插到底：交给端口接管「停顿 → 吸收」。
					insert_completed.emit()
		State.ABSORBING:
			_absorb_t = minf(1.0, _absorb_t + delta / maxf(absorb_duration, 0.001))
			_set_absorb_progress(_absorb_t)
			if _absorb_t >= 1.0:
				_finish_absorb()

## 握持点在世界空间的位置：相机变换 × 相机局部的握持位姿（带呼吸/走路晃动，与扫描仪同一套参数）。
func _hand_world(cam: Camera3D, t: float) -> Transform3D:
	var walk_y := sin(_walk_phase * 2.0) * 0.006 * _walk_amount
	var bob := Vector3(sin(t * 1.1) * 0.0015, (sin(t * 1.7) * 0.0024 + walk_y) * _bob_amp(), 0.0)
	var sway := Vector3(sin(t * 0.8) * 0.014, sin(t * 0.95) * 0.02, sin(t * 0.7) * 0.012)
	var euler := Vector3(deg_to_rad(hand_local_euler_degrees.x), deg_to_rad(hand_local_euler_degrees.y), deg_to_rad(hand_local_euler_degrees.z)) + sway
	var hold := hand_local_position.lerp(hand_local_position_with_scanner, _scanner_shift)
	var local := Transform3D(Basis.from_euler(euler), hold + bob)
	return cam.global_transform * local

## 物品栏节点（主场景根级的 Inventory）。
func _inventory() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("inventory")


## 此刻是否正被拿在手上（物品栏存在时看它的当前手持格；没有物品栏节点时沿用旧行为）。
func _held_by_inventory() -> bool:
	var inv := _inventory()
	if inv != null and inv.has_method("is_held"):
		return bool(inv.call("is_held", "usb_drive"))
	return true


## 扫描仪此刻是否真的举在手上。优先问物品栏当前手持格（同一帧内立即翻转，不受
## 两个节点 _process 先后顺序影响）；没有物品栏节点时才退回旧的 visible 判断。
func _scanner_shown() -> bool:
	var inv := _inventory()
	if inv != null and inv.has_method("is_held"):
		return bool(inv.call("is_held", "scanner"))
	var tree := get_tree()
	if tree == null:
		return false
	var node := tree.get_first_node_in_group("held_scanner")
	return node is CanvasLayer and (node as CanvasLayer).visible


## 补间姿态：四元数插值 + 起落弧线（中段抬起 lift 米）。
func _pose(from: Transform3D, to: Transform3D, weight: float, lift: float) -> Transform3D:
	var basis := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), weight))
	var pos := from.origin.lerp(to.origin, weight) + Vector3.UP * lift
	return Transform3D(basis, pos)


func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


func _bob_amp() -> float:
	var settings := get_node_or_null("/root/Settings")
	if settings != null:
		return clampf(float(settings.get("held_bob")), 0.0, 2.0)
	return 1.0


## 走路时手持物的上下拖动：相位、幅度和扫描仪（held_scanner.gd）一致。
func _update_walk_bob(delta: float) -> void:
	var player := _character() as CharacterBody3D
	if player == null:
		_walk_amount = lerpf(_walk_amount, 0.0, 1.0 - exp(-8.0 * delta))
		return
	var horizontal := Vector2(player.velocity.x, player.velocity.z).length()
	var move_speed := float(player.get("move_speed"))
	var speed_factor := clampf(horizontal / maxf(move_speed, 0.01), 0.0, 1.0)
	var blocked := bool(player.get("_seated")) or bool(player.get("_seat_busy")) \
		or bool(player.get("_trance")) or bool(player.get("_returning"))
	if speed_factor > 0.05 and player.is_on_floor() and not blocked:
		_walk_phase += delta * 9.0 * speed_factor
		_walk_amount = lerpf(_walk_amount, speed_factor, 1.0 - exp(-8.0 * delta))
	else:
		_walk_amount = lerpf(_walk_amount, 0.0, 1.0 - exp(-8.0 * delta))


func _character() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	if owner is Node3D:
		var c := (owner as Node3D).find_child("Character", true, false)
		if c != null:
			return c
	if tree.current_scene != null:
		var c2 := tree.current_scene.find_child("Character", true, false)
		if c2 != null:
			return c2
	return tree.root.find_child("Character", true, false)


func _in_screen() -> bool:
	var c := _character()
	if c == null:
		return false
	var trance := c.find_child("ScreenTrance", true, false)
	return trance != null and bool(trance.get("_in_screen"))


## 聚焦 HUD 是否可见：进入电脑屏幕的推镜一开始就变 false，直到退出动画完全结束才回 true
## （与准星、交互提示、物品栏、扫描仪手持同一时机）。旧版 ScreenTrance 没有这个字段时退回 _in_screen。
func _focus_hud_visible() -> bool:
	var c := _character()
	if c == null:
		return true
	var trance := c.find_child("ScreenTrance", true, false)
	if trance == null:
		return true
	var v: Variant = trance.get("_focus_hud_visible")
	if v == null:
		return not bool(trance.get("_in_screen"))
	return bool(v)


func _main_camera() -> Camera3D:
	var vp := get_viewport()
	if vp == null:
		return null
	return vp.get_camera_3d()


## 脱离房间、挂到场景根上（保持世界位姿），用于握持/已插入状态。
func _detach_to_root() -> void:
	if _home_parent == null:
		return
	var target := _home_parent.get_parent() as Node3D
	if target == null or get_parent() == target:
		return
	var keep := global_transform
	_home_parent.remove_child(self)
	target.add_child(self)
	global_transform = keep


## 回到原本的房间父节点（桌面静置状态）。
func _attach_home() -> void:
	if _home_parent == null or get_parent() == _home_parent:
		return
	var p := get_parent()
	if p != null:
		p.remove_child(self)
	_home_parent.add_child(self)


func _set_pickup_enabled(on: bool) -> void:
	if _pickup_body == null:
		return
	_pickup_body.collision_layer = 2 if on else 0
	_pickup_body.collision_mask = 0


# —— 交互接口（供 usb_pickup.gd / usb_port.gd / 玩家）——

func can_pick_up() -> bool:
	return _state == State.DESK


func pick_up() -> void:
	if _state != State.DESK:
		return
	# 先放进物品栏：拿起来的那件物品按「先拿先排」排到下一个槽位；
	# 只有当它是当前手持格（空手 / 刚开局）时才真正播拿起动画、出现在右下角，
	# 否则只是进入物品栏（例如手里还拿着扫描仪时捡到 U 盘）。
	var inv := _inventory()
	if inv != null and inv.has_method("acquire"):
		inv.call("acquire", "usb_drive")
	_anim_from = global_transform
	_detach_to_root()
	_t = 0.0
	_insert_sliding = false
	_time = 0.0
	_set_pickup_enabled(false)
	if _held_by_inventory():
		_state = State.PICKUP
		visible = true
	else:
		_state = State.HELD
		visible = false


## 只有「拿在手上」时才能插入（在物品栏里但不在手上：不能激活任何功能）。
func can_insert() -> bool:
	return _state == State.HELD and _held_by_inventory()


## 是否仍插在口上（插入中 / 插到底等待吸收 / 正在被吸收）。
func is_inserted() -> bool:
	return _state == State.INSERT or _state == State.INSERTED or _state == State.ABSORBING


## 是否已经被电脑吸收完毕（数据留在电脑 DataStore 里，物理 U 盘已消失、接口已空出）。
func is_absorbed() -> bool:
	return _state == State.ABSORBED


func insert() -> void:
	if not can_insert():
		return
	# 插进电脑后离开物品栏：后面的槽位依次前移；若原来正拿着它，手变空。
	var inv := _inventory()
	if inv != null and inv.has_method("remove_item"):
		inv.call("remove_item", "usb_drive")
	_anim_from = global_transform
	_t = 0.0
	_insert_sliding = false
	_state = State.INSERT
	visible = true


## 端口在 U 盘插到底之后调用：开始「数据化被电脑吸收」的演出。
## 只在插到底的静置态（INSERTED）接受；吸收完成后发出 absorbed(data_id)。
func absorb() -> void:
	if _state != State.INSERTED:
		return
	_state = State.ABSORBING
	_absorb_t = 0.0
	_absorb_xform = global_transform
	_setup_absorb_materials()
	_setup_absorb_light()
	_setup_absorb_vfx()
	_set_absorb_progress(0.0)


# —— 数据化吸收演出 ——

## 把各网格的 StandardMaterial3D 原样拷成解离 ShaderMaterial：参数一致，所以刚套上时外观不变。
func _setup_absorb_materials() -> void:
	_absorb_materials.clear()
	_absorb_originals.clear()
	var inv_xform := _absorb_xform.affine_inverse()
	for child in get_children():
		if not (child is MeshInstance3D):
			continue
		var mi := child as MeshInstance3D
		var src := mi.material_override as StandardMaterial3D
		if src == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = ABSORB_SHADER
		mat.set_shader_parameter("albedo_color", src.albedo_color)
		mat.set_shader_parameter("albedo_texture", src.albedo_texture)
		mat.set_shader_parameter("use_texture", src.albedo_texture != null)
		mat.set_shader_parameter("use_alpha", src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
		mat.set_shader_parameter("metallic", src.metallic)
		mat.set_shader_parameter("roughness", src.roughness)
		mat.set_shader_parameter("emission_color", src.emission)
		mat.set_shader_parameter("emission_energy", src.emission_energy_multiplier if src.emission_enabled else 0.0)
		mat.set_shader_parameter("world_to_drive", inv_xform)
		mat.set_shader_parameter("sweep_span", ABSORB_SPAN)
		mat.set_shader_parameter("edge_width", ABSORB_EDGE)
		mat.set_shader_parameter("cell_size", ABSORB_CELL)
		mat.set_shader_parameter("edge_glow_strength", ABSORB_GLOW)
		mat.set_shader_parameter("progress", 0.0)
		_absorb_originals.append([mi, mi.material_override])
		mi.material_override = mat
		_absorb_materials.append(mat)


func _restore_absorb_materials() -> void:
	for pair in _absorb_originals:
		var mi: Variant = pair[0]
		if mi is MeshInstance3D and is_instance_valid(mi):
			(mi as MeshInstance3D).material_override = pair[1]
	_absorb_originals.clear()
	_absorb_materials.clear()


## 插口处一点很小的冷绿色微光：随进度正弦起落（开头渐入、末尾渐出），不做脉冲。
func _setup_absorb_light() -> void:
	if _glow_light == null or not is_instance_valid(_glow_light):
		_glow_light = OmniLight3D.new()
		_glow_light.name = "USBAbsorbGlow"
		_glow_light.light_color = Color(0.58, 0.95, 0.76)
		_glow_light.omni_range = 0.16
		_glow_light.omni_attenuation = 1.6
		_glow_light.light_specular = 0.25
		_glow_light.shadow_enabled = false
		add_child(_glow_light)
	# 口沿在 U 盘本地 x≈0.017 处。
	_glow_light.position = Vector3(0.019, 0.0, 0.0)
	_glow_light.light_energy = 0.0


## 光点粒子（MultiMesh 小方块，billboard 朝向相机）：
## 每颗在解离扫到它所在的 x 时「生出来」，沿弧线先慢后快地被吸进口内并缩小淡出。
func _setup_absorb_vfx() -> void:
	_cleanup_vfx()
	var host := get_parent()
	if host == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(ABSORB_PIXEL_SIZE, ABSORB_PIXEL_SIZE)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.disable_receive_shadows = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = ABSORB_PARTICLES
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "USBAbsorbVfx"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mmi)
	mmi.global_transform = _absorb_xform
	_vfx = mmi

	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5EED
	_absorb_particles.clear()
	_vfx_time = 0.0
	_vfx_end = 0.0
	# 解离阈值 cut 的完整扫掠范围（与着色器一致）：-0.004 → sweep_span + edge + 0.004。
	var sweep_total := ABSORB_SPAN + ABSORB_EDGE + 0.004
	for i in range(ABSORB_PARTICLES):
		var start := Vector3(
			rng.randf_range(0.002, ABSORB_SPAN),
			rng.randf_range(-0.0072, 0.0072),
			rng.randf_range(-0.0105, 0.0105)
		)
		# 它所在的像素格被扫到（开始消失）的时刻。
		var release := (start.x + 0.004) / sweep_total * absorb_duration
		var target := Vector3(
			rng.randf_range(ABSORB_MOUTH_MIN.x, ABSORB_MOUTH_MAX.x),
			rng.randf_range(ABSORB_MOUTH_MIN.y, ABSORB_MOUTH_MAX.y),
			rng.randf_range(ABSORB_MOUTH_MIN.z, ABSORB_MOUTH_MAX.z)
		)
		var swirl := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.0016
		var life := ABSORB_FLY_TIME * rng.randf_range(0.8, 1.15)
		_absorb_particles.append({
			"start": start,
			"target": target,
			"swirl": swirl,
			"release": release,
			"life": life,
			"size": rng.randf_range(0.7, 1.25),
			"tint": rng.randf_range(0.7, 1.0),
		})
		_vfx_end = maxf(_vfx_end, release + life)
	_set_absorb_particles_time(0.0)


func _set_absorb_progress(progress: float) -> void:
	for mat in _absorb_materials:
		if is_instance_valid(mat):
			mat.set_shader_parameter("progress", progress)
	if _glow_light != null and is_instance_valid(_glow_light):
		_glow_light.light_energy = ABSORB_LIGHT_PEAK * sin(PI * clampf(progress, 0.0, 1.0))


func _finish_absorb() -> void:
	_set_absorb_progress(1.0)
	_state = State.ABSORBED
	visible = false
	_set_pickup_enabled(false)
	absorbed.emit(data_id)


func _advance_vfx(delta: float) -> void:
	if _vfx == null:
		return
	_vfx_time += delta
	if _vfx_time >= _vfx_end:
		_cleanup_vfx()
		return
	_set_absorb_particles_time(_vfx_time)


func _set_absorb_particles_time(t: float) -> void:
	if _vfx == null or not is_instance_valid(_vfx) or _vfx.multimesh == null:
		return
	var mm := _vfx.multimesh
	var zero := Basis().scaled(Vector3.ZERO)
	for i in range(_absorb_particles.size()):
		var p: Dictionary = _absorb_particles[i]
		var start_pos: Vector3 = p["start"]
		var age := (t - float(p["release"])) / float(p["life"])
		if age <= 0.0 or age >= 1.0:
			mm.set_instance_transform(i, Transform3D(zero, start_pos))
			mm.set_instance_color(i, Color(0.0, 0.0, 0.0, 0.0))
			continue
		# 先慢后快（age²）：像被吸尘器从端口一点点拽进去；swirl 给一点弧线。
		var k := age * age
		var pos: Vector3 = start_pos.lerp(p["target"], k) + (p["swirl"] as Vector3) * sin(PI * age)
		var born := clampf(age / 0.15, 0.0, 1.0)
		var s := float(p["size"]) * ABSORB_PIXEL_SIZE * born * (1.0 - 0.85 * k)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, 1.0)), pos))
		var tint := float(p["tint"])
		var alpha := born * (1.0 - 0.85 * k)
		mm.set_instance_color(i, Color(0.52 * tint, 0.95 * tint, 0.72 * tint, alpha))


func _cleanup_vfx() -> void:
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.queue_free()
	_vfx = null
	_absorb_particles.clear()


## 把这份数据的标记写进电脑的 DataStore（group "data_store"）。
## 用于读档恢复成已吸收 / 旧存档 inserted 的兜底；重复写入无副作用。
func _write_data_to_store() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("data_store"):
		if node != null and node.has_method("store_data"):
			node.call("store_data", data_id)


# —— 存档接口（save_game.gd 通过 save_state 组调用）——
# 只存离散状态；"desk" 时位置就是场景里的初始位（跟着桌子走）。
# 拿起/插入/吸收动画中途存档时，按目标状态存（途中状态读档直接落到该状态的终点）。


## 存档键用固定名字：被拿起/插入后会脱离 Storage Room 挂到场景根上，按节点路径存会变。
## 扫描仪天线灯泡的提示判定：U 盘还静置在场景里（没被拿起、没被吸收）时才算
## 「房间里还有可以和电脑交互的可拾取物」。
func is_pickup_hint_active() -> bool:
	return _state == State.DESK


func save_key() -> String:
	return "usb_drive"


func capture_save() -> Dictionary:
	var st := "desk"
	if _state == State.HELD or _state == State.PICKUP:
		st = "held"
	elif _state == State.INSERT or _state == State.INSERTED \
			or _state == State.ABSORBING or _state == State.ABSORBED:
		# 插入中 / 刚插到底 / 吸收中 / 已吸收：目标终点都是「已被电脑吸收」。
		st = "absorbed"
	return {"state": st}


func apply_save(data: Dictionary) -> void:
	var st := str(data.get("state", "desk"))
	_t = 0.0
	_insert_sliding = false
	match st:
		"held":
			# 旧存档没有 inventory 字段时，靠这里补上物品栏登记（已有则不重复）
			var inv := _inventory()
			if inv != null and inv.has_method("acquire"):
				inv.call("acquire", "usb_drive")
			_state = State.HELD
			_detach_to_root()
			_time = 0.0
			_walk_phase = 0.0
			_walk_amount = 0.0
			visible = _held_by_inventory()
			_set_pickup_enabled(false)
			var cam := _main_camera()
			if cam != null:
				global_transform = _hand_world(cam, _time)
		"absorbed", "inserted", "absorbing":
			# "inserted" 是旧存档（U 盘插着、闸门看 is_inserted）；"absorbing" 是旧中间态：
			# 读档都直接按「已被电脑吸收」处理——U 盘消失、数据补写进 DataStore（旧档迁移）。
			var inv2 := _inventory()
			if inv2 != null and inv2.has_method("remove_item"):
				inv2.call("remove_item", "usb_drive")
			_cleanup_vfx()
			if _glow_light != null and is_instance_valid(_glow_light):
				_glow_light.light_energy = 0.0
			_state = State.ABSORBED
			_detach_to_root()
			global_transform = inserted_world_transform
			visible = false
			_set_pickup_enabled(false)
			_write_data_to_store()
		_:
			var inv3 := _inventory()
			if inv3 != null and inv3.has_method("remove_item"):
				inv3.call("remove_item", "usb_drive")
			_cleanup_vfx()
			_restore_absorb_materials()
			if _glow_light != null and is_instance_valid(_glow_light):
				_glow_light.light_energy = 0.0
			_state = State.DESK
			_attach_home()
			transform = _desk_transform
			visible = true
			_set_pickup_enabled(true)
