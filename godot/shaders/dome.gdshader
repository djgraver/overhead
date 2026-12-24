// The sky, on a box far away around the camera, with the sun's disc on top.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, shadows_disabled;

#include "output.gdshaderinc"

uniform vec3 uCam;
uniform vec3 uSun;
uniform vec3 uSunCol;
uniform float uSunI;
uniform sampler2D tSkyFull : repeat_enable, filter_linear;

varying vec3 way;

void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX + uCam, 1.0);
}

void fragment() {
	vec3 d = normalize(way);
	vec2 uv = vec2(atan(d.z, d.x) / TAU + 0.5, asin(clamp(d.y, -1.0, 1.0)) / PI + 0.5);
	vec3 c = textureLod(tSkyFull, uv, 0.0).rgb;
	float s = max(dot(d, uSun), 0.0);
	c += uSunCol * uSunI * (smoothstep(0.99993, 0.99997, s) * 14.0 + 0.9 * pow(s, 1800.0));
	ALBEDO = linear_out(c);
}
