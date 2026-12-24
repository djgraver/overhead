// The white line a board leaves. It is tied to the water, so the wave carries it up the face: every point remembers which piece
// of water it marks, and this shader looks for where that water is now.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, blend_premul_alpha, depth_draw_never, shadows_disabled;

#include "output.gdshaderinc"
#include "wave.gdshaderinc"

uniform sampler2D tTrail : filter_nearest, repeat_disable; // row 0: x, water, width, time. row 1: strength
uniform float uClock; // the wave's clock
uniform float uFlow;
uniform int uCount;
uniform sampler2D tFoam : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 uAmb;
uniform vec3 uSunCol;
uniform float uSunI;
uniform float uDet;

varying vec3 vA;

Surf surfBetween(float x, float u) {
	int i = int(u);
	float f = u - float(i);
	Surf a = surfAt(x, i), b = surfAt(x, i + 1);
	a.p = mix(a.p, b.p, f);
	a.label = mix(a.label, b.label, f);
	return a;
}

void vertex() {
	int i = min(int(VERTEX.x + 0.5), uCount - 1);
	vec4 q = texelFetch(tTrail, ivec2(max(i, 0), 0), 0);
	float strength = texelFetch(tTrail, ivec2(max(i, 0), 1), 0).r;
	float age = uClock - q.w;
	float water = q.y - uFlow * uClock;
	float a = 103.0, b = 370.0;
	for (int k = 0; k < 15; k++) {
		float m = (a + b) * 0.5;
		if (surfBetween(q.x, m).label < water) a = m; else b = m;
	}
	float u = (a + b) * 0.5;
	Surf at = surfBetween(q.x, u);
	vec3 below = surfBetween(q.x, u + 2.0).p;
	vec2 down = normalize(below.yz - at.p.yz + vec2(0.0, 1e-5));
	float wide = q.z * (0.75 + 0.25 * min(1.0, age * 4.0)) + age * 0.13;
	vec3 p = at.p + vec3(0.0, down * wide * VERTEX.y) + vec3(0.0, down.y, -down.x) * 0.03;
	float left = strength * pow(max(0.0, 1.0 - age / 2.9), 1.2) * min(1.0, 0.5 + age * 5.0);
	left *= min(1.0, max(0.12, (u - 122.0) / 42.0)); // thins out as it goes over the back
	if (water < at.label - 0.6) left = 0.0;
	vA = vec3(VERTEX.y, q.x, left);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	POSITION = PROJECTION_MATRIX * v;
	vec4 front = PROJECTION_MATRIX * vec4(v.xy, v.z * 0.997, 1.0);
	POSITION.z = front.z / front.w * POSITION.w; // drawn on the water, not in it
}

void fragment() {
	float e = 1.0 - abs(vA.x);
	float lace = texture(tFoam, vec2(vA.y * uDet, vA.x * 0.45) / 1.7).r * 0.6 + texture(tFoam, vec2(vA.y * uDet, vA.x * 0.5) / 0.6).r * 0.4;
	float a = smoothstep(1.02 - vA.z * 0.95, 1.50 - vA.z * 0.85, lace * 0.95 + e * 0.34) * smoothstep(0.0, 0.6, e) * min(1.0, vA.z * 1.5) * 0.72;
	ALBEDO = linear_out(vec3(0.90, 0.95, 0.96) * (uAmb * 0.95 + uSunCol * uSunI * 0.2) * a);
	ALPHA = a * 0.95;
}
