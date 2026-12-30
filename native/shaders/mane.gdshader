shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://shaders/skin.gdshaderinc"

varying vec3 tone;

void vertex() {
	mat4 pose = skin_matrix(CUSTOM0, CUSTOM1);
	vec3 strand = normalize(mat3(pose) * NORMAL);
	vec3 p = (pose * vec4(VERTEX, 1.)).xyz;
	float t = UV.y;
	float ripple = sin(3.6 * clock - 4. * t + VERTEX.x * 5.);
	float end = pow(t, 1.6);
	p.x += end * (.012 * ripple + .028 * speed);
	p.z += end * .014 * sin(3. * clock + VERTEX.y * 6.);
	if (UV2.y > .5) {
		float flick = pow(max(0., sin(clock * 1.37)), 6.);
		p.x += (.18 * speed + .044 * sin(clock * 1.9 - t * 3.) + .10 * flick) * end;
		p.z += end * (.11 * sin(2. * clock - t * 4.) + .38 * flick * sin(4.4 * clock - 3. * t));
		p.y += end * (.09 * speed + .06 * flick);
	}
	vec3 v = normalize(CAMERA_POSITION_WORLD - p);
	vec3 right = normalize(cross(strand, v));
	VERTEX = p + right * UV.x;
	float d = dot(strand, normalize(v + vec3(-.9,.8,-.45)));
	float sheen = pow(max(0., 1. - d*d), 15.);
	float intensity = UV2.x * (.76 + .47 * sheen + .27 * t);
	tone = vec3(1., .82, .72) * intensity + vec3(.024,.024,.027);
	tone += vec3(.044,.033,.025) * sheen;
	tone *= 1. - .17 * coats.y;
	tone += coats.z * vec3(.24,.09,.028) * (.45 + intensity * 3.);
	tone += coats.w * vec3(.40,.39,.36) * (.55 + intensity * 2.);
	tone += vec3(.14,.085,.043) * pow(max(dot(right,vec3(-.74,.64,.14)),0.),6.) * t;
}

void fragment() {
	ALBEDO = display_color(tone);
}
