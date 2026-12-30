shader_type spatial;

uniform sampler2D burn_mask : filter_linear, repeat_disable;
uniform float world_size = 170.0;
uniform vec3 sand_color : source_color = vec3(0.94, 0.85, 0.62);
uniform vec3 grass_color : source_color = vec3(0.38, 0.74, 0.3);
uniform vec3 grass_dark_color : source_color = vec3(0.2, 0.52, 0.22);
uniform vec3 rock_color : source_color = vec3(0.32, 0.25, 0.23);
uniform vec3 char_color : source_color = vec3(0.07, 0.05, 0.045);
uniform vec3 snow_color : source_color = vec3(0.95, 0.97, 1.0);
uniform vec3 dirt_color : source_color = vec3(0.76, 0.6, 0.42);
uniform float snow_height = 999.0;

varying vec3 world_pos;
varying vec3 world_nrm;

// 2D simplex noise (Ashima Arts / Stefan Gustavson, MIT). No grid-aligned artifacts.
vec3 permute(vec3 x) {
	return mod(((x * 34.0) + 1.0) * x, 289.0);
}

float snoise(vec2 v) {
	const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;
	i = mod(i, 289.0);
	vec3 p = permute(permute(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;
	vec3 x = 2.0 * fract(p * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 ox = floor(x + 0.5);
	vec3 a0 = x - ox;
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 130.0 * dot(m, g);
}

// Fractal noise in 0..1, octaves rotated to hide any directional bias.
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * (snoise(p) * 0.5 + 0.5);
		p = rot * p * 2.03 + vec2(5.2, 1.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = world_pos.y;
	float slope = 1.0 - world_nrm.y;
	float n = fbm(world_pos.xz * 0.12);

	// Natural island colors: sand at the shore, lush grass, rocky slopes and summit.
	vec3 col = mix(grass_dark_color, grass_color, n);
	col = mix(sand_color, col, smoothstep(0.7, 1.7, h + n * 0.8));
	col = mix(col, rock_color, smoothstep(0.28, 0.5, slope + n * 0.12));
	col = mix(col, rock_color * 0.75, smoothstep(13.0, 19.0, h + n * 3.0));
	col = mix(col, snow_color, smoothstep(snow_height, snow_height + 3.0, h + n * 4.0) * (1.0 - smoothstep(0.45, 0.7, slope)));

	// Burned ground: charred black with glowing, slowly shifting cracks.
	// Blurred multi-tap sample so the burn edge is soft and organic, never square.
	vec2 uv = (world_pos.xz + world_size * 0.5) / world_size;
	vec2 px = vec2(1.0) / vec2(textureSize(burn_mask, 0));
	float burn = texture(burn_mask, uv).r * 0.36;
	burn += texture(burn_mask, uv + vec2(px.x, 0.0) * 1.5).r * 0.16;
	burn += texture(burn_mask, uv - vec2(px.x, 0.0) * 1.5).r * 0.16;
	burn += texture(burn_mask, uv + vec2(0.0, px.y) * 1.5).r * 0.16;
	burn += texture(burn_mask, uv - vec2(0.0, px.y) * 1.5).r * 0.16;
	float edge_noise = fbm(world_pos.xz * 0.35);
	float b = smoothstep(0.3, 0.6, burn + (edge_noise - 0.5) * 0.45);
	float cracks = smoothstep(0.035, 0.0, abs(fbm(world_pos.xz * 0.45 + TIME * 0.015) - 0.5));
	float front = b * (1.0 - b) * 4.0; // glowing rim at the edge of the burn

	// Village plazas, streets and roads (green channel).
	float dirt = smoothstep(0.25, 0.6, texture(burn_mask, uv).g + (edge_noise - 0.5) * 0.3);
	col = mix(col, dirt_color * (0.9 + n * 0.2), dirt);

	ALBEDO = mix(col, char_color, b);
	float pulse = 0.65 + 0.35 * sin(TIME * 2.0 + world_pos.x * 0.3 + world_pos.z * 0.2);
	EMISSION = vec3(1.0, 0.32, 0.04) * (cracks * b * 2.2 * pulse + front * 0.9);
	ROUGHNESS = mix(0.92, 0.7, b);
}
