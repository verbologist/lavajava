shader_type spatial;
render_mode specular_schlick_ggx;

// 0 = barely warm, 1 = white hot
uniform float heat : hint_range(0.0, 1.0) = 0.5;
// 0 = molten, 1 = cooled to stone
uniform float rock : hint_range(0.0, 1.0) = 0.0;
uniform float wobble = 0.07;
uniform float flow_speed = 0.6;
uniform float noise_scale = 2.5;

varying vec3 obj_pos;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0.0, 0.0, 0.0)), hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	obj_pos = VERTEX;
	float n = noise3(VERTEX * 2.2 + vec3(0.0, TIME * 1.3, TIME * 0.4));
	VERTEX += NORMAL * (n - 0.5) * wobble * 2.0 * (1.0 - rock);
}

void fragment() {
	float f = fbm3(obj_pos * noise_scale + vec3(0.0, -TIME * flow_speed, TIME * 0.2));
	// Hotter lava has less dark crust.
	float crust_at = mix(0.42, 0.72, heat);
	float crust = smoothstep(crust_at - 0.07, crust_at + 0.07, f);
	vec3 hot = mix(vec3(1.0, 0.25, 0.02), vec3(1.0, 0.85, 0.3), smoothstep(0.3, 0.7, f) * (0.4 + heat * 0.6));
	vec3 crust_col = vec3(0.17, 0.06, 0.035);
	vec3 rock_col = vec3(0.36, 0.34, 0.33) * (0.7 + 0.6 * f);

	vec3 col = mix(hot, crust_col, crust);
	col = mix(col, rock_col, rock);
	ALBEDO = col;

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 emit = hot * (1.0 - crust) * (0.8 + heat * 1.1) + vec3(1.0, 0.45, 0.1) * rim * (0.3 + heat * 0.5);
	EMISSION = emit * (1.0 - rock);
	ROUGHNESS = mix(0.25, 0.95, max(crust, rock));
}
