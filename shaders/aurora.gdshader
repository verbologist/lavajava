shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float phase = 0.0;

// Northern lights: waving curtains, green fading to purple at the top.
void vertex() {
	float w = sin(VERTEX.x * 0.03 + TIME * 0.25 + phase) * 9.0 + sin(VERTEX.x * 0.011 - TIME * 0.12 + phase * 2.0) * 14.0;
	VERTEX.z += w;
	VERTEX.y += sin(VERTEX.x * 0.02 + TIME * 0.3 + phase) * 4.0;
}

void fragment() {
	float y = 1.0 - UV.y;
	float rays = 0.55 + 0.45 * sin(UV.x * 160.0 + TIME * 0.8 + phase) * sin(UV.x * 37.0 - TIME * 0.4);
	vec3 col = mix(vec3(0.1, 1.0, 0.45), vec3(0.6, 0.2, 0.9), smoothstep(0.35, 1.0, y));
	float a = smoothstep(0.0, 0.2, y) * (1.0 - smoothstep(0.7, 1.0, y));
	float ends = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	ALBEDO = col * a * ends * rays * (0.55 + 0.25 * sin(TIME * 0.5 + phase));
}
