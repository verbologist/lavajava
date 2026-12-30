shader_type spatial;
render_mode cull_disabled;

// UV.x = metres along the river, UV.y = 0..1 across it.
uniform float reveal = 0.0;   // how far (m) the lava has flowed
uniform float cool = 0.0;     // 0 molten .. 1 cooled crust

varying vec2 rv;

vec3 permute(vec3 x) { return mod(((x * 34.0) + 1.0) * x, 289.0); }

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
	rv = UV;
	float centre = 1.0 - abs(UV.y * 2.0 - 1.0);
	VERTEX.y += centre * 0.22 * (1.0 - cool * 0.6);
}

void fragment() {
	float across = abs(rv.y * 2.0 - 1.0);
	float ragged = fbm(vec2(rv.x * 0.25, rv.y * 2.5));
	float front = reveal - rv.x;
	// rounded, lumpy leading edge
	if (front + (ragged - 0.5) * 3.0 - across * across * 1.5 < 0.0) discard;
	if (across > 0.86 + (ragged - 0.5) * 0.35) discard;

	float f = fbm(vec2(rv.x * 0.32 - TIME * 2.0, rv.y * 2.2));
	float crust_at = mix(0.6, 0.28, cool);
	float crust = clamp(smoothstep(crust_at, crust_at + 0.1, f) * (0.35 + across), 0.0, 1.0);
	vec3 molten = mix(vec3(0.9, 0.14, 0.01), vec3(1.0, 0.58, 0.12), smoothstep(0.3, 0.6, f));
	float solid = clamp(crust + cool * 0.65, 0.0, 1.0);
	vec3 albedo = mix(molten * 0.35, vec3(0.1, 0.045, 0.03), solid);
	vec3 emit = molten * (1.0 - solid) * 1.4;
	// glowing cracks remain once cooled
	float cracks = smoothstep(0.04, 0.0, abs(fbm(vec2(rv.x * 0.5, rv.y * 3.0)) - 0.5)) * cool;
	emit += vec3(1.0, 0.32, 0.04) * cracks * 1.6;
	// blazing head of the flow
	float head = smoothstep(5.0, 0.0, front) * (1.0 - cool);
	emit += vec3(1.0, 0.5, 0.12) * head * 1.6;
	ALBEDO = albedo;
	EMISSION = emit;
	ROUGHNESS = mix(0.35, 0.92, solid);
}
