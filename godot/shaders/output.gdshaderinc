// The scene is drawn in linear light into a floating point picture, and grade.gdshader does the film finish afterwards.
// The Compatibility renderer puts every colour through two approximate sRGB curves on its way out, which crush the darkest tones
// and thin spray. This undoes both in advance, so the picture keeps exactly the light we worked out.
vec3 linear_out(vec3 c) {
	c = max(c, vec3(0.0));
	vec3 goal = pow((c + 0.055) / 1.055, vec3(2.4));
	vec3 a = max(c, vec3(0.027));
	for (int i = 0; i < 2; i++) {
		a -= (a * (a * (a * 0.305306011 + 0.682171111) + 0.012522878) - goal) / (a * (a * 0.915918033 + 1.364342222) + 0.012522878);
	}
	return a;
}
