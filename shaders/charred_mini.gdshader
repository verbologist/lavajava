shader_type spatial;
// The burned miniature island: black basalt with glowing lava lines.
// Lines are (a) cracks along the zero-crossings of a noise field and
// (b) rivers running downhill from the summit. Local-space so it scales with the model.

uniform float radius = 2.6;
uniform float peak_y = 1.0;
uniform vec3 lava : source_color = vec3(1.0, 0.42, 0.06);
uniform float glow = 5.0;

varying vec3 p;

float h(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 q) {
	vec2 i = floor(q); vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 q) { return vnoise(q) * 0.6 + vnoise(q * 2.1) * 0.3 + vnoise(q * 4.3) * 0.1; }

void vertex() { p = VERTEX; }

void fragment() {
	vec2 q = p.xz / radius;
	float n = fbm(q * 5.0);
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(n - 0.5));
	float ang = atan(q.y, q.x);
	float r = length(q);
	float river = 1.0 - smoothstep(0.0, 0.08, abs(sin(ang * 4.0 + fbm(q * 3.0) * 4.0)));
	river *= smoothstep(1.0, 0.15, r) * smoothstep(-0.05, 0.4, p.y / max(peak_y, 0.01));
	float pulse = 0.75 + 0.25 * sin(TIME * 2.0 + n * 12.0);
	float line = clamp(max(crack * 0.8, river), 0.0, 1.0);
	float rock = fbm(q * 18.0);
	ALBEDO = mix(vec3(0.035, 0.03, 0.03) + rock * 0.04, lava * 0.6, line * 0.5);
	ROUGHNESS = 0.85;
	EMISSION = lava * glow * line * pulse + lava * 0.6 * smoothstep(0.75, 1.0, p.y / max(peak_y, 0.01));
}
