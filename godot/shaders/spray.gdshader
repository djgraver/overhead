// Spray, mist and splash: thousands of soft clouds of drops. A drop is thrown once, and from then on this shader works out where
// air drag, wind and gravity have taken it, so nothing has to be moved on the processor.
// Each instance carries, in the rows of its matrix:  place, time of birth / speed, life / size at first, size at last, turn, drag
// and in its colour:  opacity, gravity, how much it stretches along its path, which of the four pictures.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;

#include "output.gdshaderinc"

uniform float uTime;
uniform vec3 uCam;
uniform vec3 uWind = vec3(0.0, 0.25, -7.957);
uniform float uFloor = -2.6;
uniform sampler2D tSpray : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 uSun;
uniform vec3 uSunCol;
uniform vec3 uAmb;
uniform vec3 uHaze;
uniform float uSunI;

varying vec2 vUv;
varying vec2 vL;
varying float vA;
varying vec3 vW;

void vertex() {
	vec4 r0 = vec4(MODEL_MATRIX[0][0], MODEL_MATRIX[1][0], MODEL_MATRIX[2][0], MODEL_MATRIX[3][0]);
	vec4 r1 = vec4(MODEL_MATRIX[0][1], MODEL_MATRIX[1][1], MODEL_MATRIX[2][1], MODEL_MATRIX[3][1]);
	vec4 r2 = vec4(MODEL_MATRIX[0][2], MODEL_MATRIX[1][2], MODEL_MATRIX[2][2], MODEL_MATRIX[3][2]);
	float age = uTime - r0.w;
	float t = age / max(r1.w, 0.001);
	// drag pulls the speed toward the wind, gravity sets how fast it falls through it
	float drag = max(r2.w, 0.01);
	vec3 settle = uWind - vec3(0.0, COLOR.g / drag, 0.0);
	float slowed = exp(-drag * age);
	vec3 speed = settle + (r1.xyz - settle) * slowed;
	vec3 at = r0.xyz + settle * age + (r1.xyz - settle) * (1.0 - slowed) / drag;
	if (t < 0.0 || t >= 1.0 || at.y < uFloor) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float size = mix(r2.x, r2.y, sqrt(t));
		vec4 c = VIEW_MATRIX * vec4(at, 1.0);
		vec3 seen = mat3(VIEW_MATRIX) * speed;
		float sp = length(seen.xy);
		vec2 ax = sp > 0.01 ? seen.xy / sp : vec2(0.0, 1.0);
		float stretch = 1.0 + min(sp * 0.055, 1.1) * COLOR.b;
		float ca = cos(r2.z), sa = sin(r2.z);
		vec2 q = vec2(ca * VERTEX.x - sa * VERTEX.y, sa * VERTEX.x + ca * VERTEX.y);
		vec2 along = ax * dot(q, ax);
		q = (q - along) / sqrt(stretch) + along * stretch;
		float deep = -c.z;
		c.xy += q * size;
		POSITION = PROJECTION_MATRIX * c;
		vec4 front = PROJECTION_MATRIX * vec4(c.xy, min(c.z + size * 0.9, -0.12), 1.0);
		POSITION.z = front.z / front.w * POSITION.w; // sits just in front of the water it came from
		float kind = floor(COLOR.a + 0.5);
		vec2 cell = vec2(mod(kind, 2.0), floor(kind * 0.5));
		vUv = (VERTEX.xy * 0.5 + 0.5 + cell) * 0.5;
		vL = VERTEX.xy;
		vA = COLOR.r * min(1.0, t * 9.0) * pow(1.0 - t, 1.3) * smoothstep(0.25 + size * 0.6, 1.5 + size * 2.6, deep);
		vW = at;
	}
}

void fragment() {
	float a = clamp(texture(tSpray, vUv).r * vA * 1.25, 0.0, 1.0);
	if (a < 0.004) discard;
	vec3 V = normalize(vW - uCam);
	float through = pow(max(dot(V, uSun), 0.0), 6.0);
	vec3 sv = mat3(VIEW_MATRIX) * uSun;
	float shade = 0.78 + 0.28 * dot(vL, normalize(sv.xy + 1e-4));
	vec3 c = vec3(0.95, 0.97, 0.98) * (uAmb * 1.05 + uSunCol * uSunI * (0.27 + 0.5 * through)) * shade;
	c = mix(c, uHaze, 1.0 - exp(-pow(length(vW - uCam) * 0.00105, 1.25)));
	ALBEDO = linear_out(c * a);
	ALPHA = a;
}
