shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.02, 0.32, 0.55);
uniform vec3 shallow_color : source_color = vec3(0.25, 0.82, 0.85);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(world_pos.x * 0.15 + TIME * 1.2);
	float w2 = cos(world_pos.z * 0.12 + TIME * 0.9);
	VERTEX.y += (w1 + w2) * 0.12;
	// Approximate normal from the wave derivatives.
	NORMAL = normalize(vec3(-cos(world_pos.x * 0.15 + TIME * 1.2) * 0.018, 1.0, sin(world_pos.z * 0.12 + TIME * 0.9) * 0.0144));
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float water_depth = clamp(VERTEX.z - view.z, 0.0, 100.0);

	float t = clamp(water_depth / 5.0, 0.0, 1.0);
	float foam = smoothstep(0.7, 0.0, water_depth) * (0.6 + 0.4 * sin(TIME * 3.0 + world_pos.x * 0.8 + world_pos.z * 0.6));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	ALBEDO = mix(shallow_color, deep_color, t) + vec3(foam * 0.8) + fres * 0.15;
	ALPHA = clamp(mix(0.45, 0.92, t) + foam * 0.4, 0.0, 1.0);
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
}
