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
// Finale lava flood: radius from the volcano (< 0 = off) and how molten it is (1 = molten, 0 = cooled crust).
uniform float flood_radius = -1.0;
uniform float flood_glow = 1.0;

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

	vec3 albedo = mix(col, char_color, b);
	float pulse = 0.65 + 0.35 * sin(TIME * 2.0 + world_pos.x * 0.3 + world_pos.z * 0.2);
	vec3 emission = vec3(1.0, 0.32, 0.04) * (cracks * b * 2.2 * pulse + front * 0.9);
	float rough = mix(0.92, 0.7, b);

	// Finale: a river of lava pours out of the volcano and floods the whole island.
	if (flood_radius > 0.0) {
		float dc = length(world_pos.xz);
		float lobes = (fbm(world_pos.xz * 0.045 + vec2(3.1, 7.7)) - 0.5) * 26.0;
		float reach = dc + lobes;
		float flood = (1.0 - smoothstep(flood_radius - 5.0, flood_radius + 1.0, reach)) * smoothstep(-0.6, 0.2, h);
		vec2 outward = normalize(world_pos.xz + vec2(0.001));
		float flow = fbm(world_pos.xz * 0.16 - outward * TIME * 1.6);
		// Crust thickens as the lava cools.
		float crust_at = mix(0.25, 0.46, flood_glow);
		float crust = smoothstep(crust_at, crust_at + 0.12, flow);
		vec3 molten = mix(vec3(0.85, 0.12, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.25, 0.5, flow));
		vec3 lava_albedo = mix(molten * 0.3, vec3(0.1, 0.045, 0.03), crust);
		vec3 lava_emit = molten * (1.0 - crust) * 0.75;
		vec3 cooled_emit = vec3(1.0, 0.32, 0.04) * cracks * 2.2 * pulse;
		albedo = mix(albedo, mix(char_color, lava_albedo, flood_glow), flood);
		emission = mix(emission, mix(cooled_emit, lava_emit, flood_glow), flood);
		rough = mix(rough, mix(0.7, 0.35, flood_glow), flood);
		// Blazing leading edge.
		float edge = smoothstep(5.0, 0.0, abs(reach - flood_radius + 2.0)) * flood_glow * smoothstep(-0.6, 0.2, h);
		emission += vec3(1.0, 0.45, 0.08) * edge * 1.2;
	}

	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = rough;
}
