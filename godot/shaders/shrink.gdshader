// Makes a smaller, softer copy of a picture. With a threshold it keeps only what is bright enough to glow.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D source : filter_linear, repeat_disable;
uniform vec2 reach; // how far apart the four samples are, in texture units
uniform float threshold = 0.0;

void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 d = vec2(float(i & 1), float(i >> 1)) * 2.0 - 1.0;
		vec3 q = min(texture(source, UV + d * reach).rgb, vec3(24.0));
		if (threshold > 0.0) {
			float l = max(q.r, max(q.g, q.b));
			q *= max(l - threshold, 0.0) / max(l, 1e-4);
		}
		c += q;
	}
	COLOR = vec4(c * 0.25, 1.0);
}
