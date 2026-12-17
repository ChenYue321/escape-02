shader_type spatial;
render_mode unshaded, cull_back;

// 老式半球雷达罩：局部坐标下的球面网格 + 旋转扫描。
varying vec3 v_local;

// 由 scanner_display.gd 每帧推进，扫描时加速再恢复
uniform float sweep_angle = 0.0;
// 危险状态：0 = 正常绿色，1 = 整体红色（保留明暗层次，避免糊成一片）
uniform float critical : hint_range(0.0, 1.0) = 0.0;
// 可拾取物方向亮点：是否点亮（0/1）
uniform float pickup_active : hint_range(0.0, 1.0) = 0.0;
// 目标方向角（雷达局部 xz 平面：+x 屏幕右、+z 屏幕下/玩家背后）
uniform float pickup_angle = 0.0;
// 目标在雷达上的半径：中心 0～外缘 1，按距离映射
uniform float pickup_radius = 0.55;
// 与天线灯泡同步的闪烁亮度（0～1）
uniform float pickup_strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	vec3 p = normalize(v_local);
	float r = length(p.xz);
	float ang = atan(p.z, p.x);

	vec3 col = vec3(0.010, 0.030, 0.016);
	col += vec3(0.018, 0.060, 0.030) * smoothstep(1.0, 0.0, r);

	// 同心圆 + 十字线 + 45° 短刻度
	float rings = 0.0;
	rings += smoothstep(0.012, 0.0, abs(r - 0.34));
	rings += smoothstep(0.012, 0.0, abs(r - 0.67));
	rings += smoothstep(0.016, 0.0, abs(r - 0.985));
	float cross_h = smoothstep(0.008, 0.0, abs(p.z / max(r, 0.001)));
	float cross_v = smoothstep(0.008, 0.0, abs(p.x / max(r, 0.001)));
	col = mix(col, vec3(0.13, 0.34, 0.18), clamp(rings * 0.5 + (cross_h + cross_v) * 0.25, 0.0, 0.7));
	float spokes = smoothstep(0.035, 0.0, abs(sin(ang * 4.0))) * step(0.74, r);
	col = mix(col, vec3(0.10, 0.28, 0.15), spokes * 0.35);

	// 扫描线 + 余辉
	float d = mod(ang - sweep_angle, TAU);
	float line = smoothstep(0.035, 0.0, d);
	float trail = exp(-d * 3.4) * 0.45;
	float sweep = (line + trail) * smoothstep(0.04, 0.2, r);
	col += vec3(0.32, 0.62, 0.38) * sweep;

	// 固定回波点
	vec2 blip_a = vec2(cos(2.1), sin(2.1)) * 0.52;
	vec2 blip_b = vec2(cos(-1.35), sin(-1.35)) * 0.76;
	float ba = smoothstep(0.045, 0.0, length(p.xz - blip_a)) * (0.45 + 0.35 * sin(TIME * 2.0));
	float bb = smoothstep(0.038, 0.0, length(p.xz - blip_b)) * (0.35 + 0.25 * sin(TIME * 1.4 + 1.8));
	col += vec3(0.45, 0.75, 0.48) * (ba + bb);

	// 可拾取物方向亮点：暖金色圆点 + 光晕 + 呼吸环，与天线灯泡同节奏明暗；
	// 留一点底亮，灯泡熄灭的间隙里也仍能看清方向。
	if (pickup_active > 0.001) {
		vec2 pickup_dir = vec2(cos(pickup_angle), sin(pickup_angle));
		vec2 pickup_pos = pickup_dir * pickup_radius;
		float pickup_dist = length(p.xz - pickup_pos);
		float core = smoothstep(0.075, 0.020, pickup_dist);
		float halo = smoothstep(0.210, 0.025, pickup_dist) * 0.50;
		float ring_r = 0.135 + 0.010 * pickup_strength;
		float ring = smoothstep(0.032, 0.0, abs(pickup_dist - ring_r)) * 0.70;
		float blink = 0.38 + 0.62 * pickup_strength;
		col += vec3(1.0, 0.64, 0.16) * (core + halo + ring) * blink * pickup_active;
	}

	// 半球边缘的玻璃高光与暗角
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col += vec3(0.10, 0.16, 0.12) * fresnel * 0.65;
	col *= 0.80 + 0.20 * smoothstep(0.0, 0.35, p.y);
	col *= 1.0 - 0.10 * step(0.5, fract(p.y * 260.0));

	if (critical > 0.0) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 danger = vec3(1.0, 0.20, 0.14) * (0.30 + lum * 2.4);
		col = mix(col, danger, critical);
	}

	ALBEDO = col;
}
