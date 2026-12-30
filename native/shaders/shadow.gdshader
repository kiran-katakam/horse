shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 feet[4];
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float ellipse(vec2 d, vec2 size) {
	vec2 v = d / size;
	return exp(-dot(v, v));
}

void fragment() {
	float a = .30 * ellipse(ground, vec2(1.1,.33));
	a += .24 * ellipse(ground - vec2(.42,.16), vec2(1.06,.42));
	for(int i = 0; i < 4; i++) {
		vec2 d = ground - feet[i].xz;
		float h = max(0.,feet[i].y);
		a += .71 * ellipse(d, vec2(.112,.078) + h*.33) * exp(-h*11.);
		a += .34 * ellipse(d - vec2(.085,.04), vec2(.19,.107) + h*.3) * exp(-h*4.);
	}
	// Keep contact density consistent when blending in linear light on Metal.
	float opacity = min(.93,a);
	ALBEDO = OUTPUT_IS_SRGB ? vec3(.008,.004,.001) : vec3(.00062,.00031,.00008);
	ALPHA = OUTPUT_IS_SRGB ? opacity : 1. - pow(1. - opacity, 1.85);
}
