shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

// Bands across the torus tube (UV.y wraps around the tube).
void fragment() {
	float v = fract(UV.y + 0.25);
	vec3 bands[7] = vec3[7](vec3(1.0, 0.1, 0.1), vec3(1.0, 0.5, 0.05), vec3(1.0, 0.95, 0.1),
		vec3(0.2, 0.9, 0.2), vec3(0.15, 0.5, 1.0), vec3(0.35, 0.2, 0.9), vec3(0.6, 0.2, 0.8));
	float x = clamp(v * 2.0, 0.0, 0.999) * 7.0;
	int i = int(floor(x));
	vec3 c = mix(bands[i], bands[min(i + 1, 6)], fract(x));
	float edge = smoothstep(0.0, 0.08, v) * smoothstep(0.5, 0.42, v);
	ALBEDO = c * edge * 0.35;
}
