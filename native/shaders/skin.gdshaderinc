uniform mat4 bones[21];
uniform float clock;
uniform float speed;
uniform vec4 coats;

mat4 skin_matrix(vec4 joints, vec4 weights) {
	return bones[int(joints.x)] * weights.x + bones[int(joints.y)] * weights.y
	     + bones[int(joints.z)] * weights.z + bones[int(joints.w)] * weights.w;
}

// The coat and fiber ramps are authored in display colors.
vec3 display_color(vec3 color) {
	if (OUTPUT_IS_SRGB) {
		return color;
	}
	vec3 linear = max((color + 0.055) / 1.055, vec3(0.0));
	return mix(color / 12.92, pow(linear, vec3(2.4)), step(0.04045, color));
}
