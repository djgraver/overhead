// The film finish: glow, drops on the lens after a fall, exposure, vignette, tone curve and a little grain.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : filter_linear, repeat_disable;
uniform sampler2D glow0 : filter_linear, repeat_disable;
uniform sampler2D glow1 : filter_linear, repeat_disable;
uniform sampler2D glow2 : filter_linear, repeat_disable;
uniform float clock;
uniform float exposure = 1.0;
uniform float wet = 0.0;
uniform float aspect = 1.0;
uniform float fade = 0.0;
uniform float flow = 0.0;
uniform float vignette = 0.42;

vec3 noise3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

vec2 drops(vec2 uv) {
	vec2 r = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		float size = k == 0 ? 7.0 : 15.0;
		vec2 g = uv * size;
		g.y += flow * (k == 0 ? 0.35 : 0.12);
		vec2 id = floor(g);
		vec3 h = noise3(id + float(k) * 17.0);
		vec2 c = g - id - 0.5 - (h.xy - 0.5) * 0.55;
		c.y *= k == 0 ? 0.75 : 1.0;
		float rad = 0.05 + 0.15 * h.z * h.z * h.z;
		float on = step(1.0 - wet * 0.75, fract(h.z * 7.13 + h.x));
		float d = length(c);
		r += on * c / rad * smoothstep(rad, rad * 0.55, d) * smoothstep(0.0, 0.25, wet) * 0.06;
	}
	return r;
}

vec3 film(vec3 x) {
	return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
}

void fragment() {
	vec2 up = vec2(UV.x, 1.0 - UV.y);
	vec2 bent = wet > 0.01 ? drops(up * vec2(aspect, 1.0)) : vec2(0.0);
	vec2 uv = UV - vec2(bent.x, -bent.y);
	vec3 c = texture(scene, uv).rgb;
	vec3 glow = texture(glow0, uv).rgb * 0.45 + texture(glow1, uv).rgb * 0.33 + texture(glow2, uv).rgb * 0.22;
	if (dot(bent, bent) > 0.0) c = mix(c, glow / 0.9 + c * 0.4, 0.15);
	c = (c + glow * 0.10) * exposure;
	float v = length((UV - 0.5) * vec2(1.0, 0.85));
	c *= 1.0 - vignette * smoothstep(0.35, 0.95, v);
	c = pow(film(c * 0.80), vec3(1.0 / 2.2));
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 0.98);
	c += (noise3(FRAGCOORD.xy + fract(clock) * 61.0).x - 0.5) * 0.009;
	COLOR = vec4(mix(c, vec3(0.93, 0.97, 0.98), fade), 1.0);
}
