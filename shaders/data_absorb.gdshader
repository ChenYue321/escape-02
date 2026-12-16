shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// U 盘「数据化被电脑吸收」的解离着色器（由 script/usb_drive.gd 在吸收开始时套到各网格上）。
// 按 U 盘本地坐标把片元量化成小格；progress 从 0→1 时，小格从插头端（本地 x=0）
// 向尾端逐格消失，消失边缘的几排小格发亮，像数据被吸走。
// 材质参数（albedo / metallic / roughness / emission / 贴图）由脚本从原 StandardMaterial3D
// 原样拷过来，所以开始解离的一瞬间外观与原来一致。

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
uniform bool use_texture = false;
uniform bool use_alpha = false;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

// 世界的片元位置 → U 盘本地坐标（吸收开始时 U 盘的全局变换之逆）。
uniform mat4 world_to_drive = mat4(1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 cell_size = vec3(0.0017, 0.0017, 0.0017);
uniform float sweep_span = 0.075;
uniform float edge_width = 0.006;
uniform vec4 edge_glow_color : source_color = vec4(0.62, 0.95, 0.78, 1.0);
uniform float edge_glow_strength = 1.8;

varying vec3 v_drive_pos;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_drive_pos = (world_to_drive * vec4(world_pos, 1.0)).xyz;
}

void fragment() {
	vec4 base = albedo_color;
	if (use_texture) {
		base *= texture(albedo_texture, UV);
	}
	if (use_alpha && base.a < 0.05) {
		discard;
	}

	// 体素格：x 是长度方向（插头 → 尾端），y/z 是横截面。同一格里的片元一起消失，
	// 所以解离边缘是一块块像素方块，而不是一条平滑的线。
	vec3 cell = floor(v_drive_pos / cell_size);
	float cell_x = (cell.x + 0.5) * cell_size.x;
	// 按横截面格给每列一点相位差（± 一格），消失边缘呈锯齿状。
	float h = fract(sin(dot(cell.yz, vec2(12.9898, 78.233))) * 43758.5453);
	cell_x += (h - 0.5) * cell_size.x * 2.0;
	// 吸附阈值：progress=0 时在 -0.004（什么都还没消失），=1 时越过尾端。
	float cut = mix(-0.004, sweep_span + edge_width + 0.004, progress);
	if (cell_x < cut) {
		discard;
	}
	float near = 1.0 - clamp((cell_x - cut) / edge_width, 0.0, 1.0);

	ALBEDO = base.rgb;
	if (use_alpha) {
		ALPHA = base.a;
	}
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.5;
	// 发光只在断口附近几排格子上：整格亮度一致，保持「方块」感。
	EMISSION = emission_color.rgb * emission_energy + edge_glow_color.rgb * edge_glow_strength * near;
}
