shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://shaders/skin.gdshaderinc"

uniform sampler2D fur : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float blink;
varying vec3 worldNormal;
varying vec3 worldPoint;
varying vec3 rest;
varying vec3 localNormal;

void vertex() {
	mat4 pose = skin_matrix(CUSTOM0, CUSTOM1);
	rest = VERTEX;
	localNormal = NORMAL;
	float breath = (1. - smoothstep(.07, .26, abs(rest.y - 1.22))) * (1. - smoothstep(.09, .47, abs(rest.x)));
	VERTEX.z *= 1. + breath * .02 * sin(clock * 1.95);
	worldPoint = (pose * vec4(VERTEX, 1.)).xyz;
	worldNormal = mat3(pose) * NORMAL;
	VERTEX = worldPoint;
}

float hash(vec2 st) {
	vec3 a = fract(st.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}
void fragment() {
	vec3 n = normalize(worldNormal);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - worldPoint);
	vec3 light = normalize(vec3(-.83, .87, -.44));
	vec3 base = texture(fur, UV).rgb;
	// Blend a second patch of the coat around silhouettes and between the legs.
	float face = 1. - smoothstep(-.90,-.72,rest.x);
	float center = 1. - smoothstep(.038,.14,abs(rest.z));
	float edge = 1. - smoothstep(.12,.68,abs(localNormal.z));
	float barrel = smoothstep(.82,1.04,rest.y);
	float underside = center * smoothstep(.66,.85,rest.y);
	vec2 sampleUV = abs(fract(rest.zy*vec2(1.8,.78)+.5)-.5);
	vec3 detail = texture(fur, vec2(.463,.386) + sampleUV * vec2(.31,.25)).rgb;
	vec3 undercoat = vec3(.419,.20,.117) + .49*(detail-vec3(.43,.21,.125));
	undercoat *= .82 + .18*barrel;
	float chin = (1. - smoothstep(1.64,1.763,rest.y)) * face;
	float leg = 1. - smoothstep(.62,.86,rest.y);
	vec3 points = vec3(.155,.134,.126) + detail.g*.17;
	undercoat = mix(undercoat,points,max(leg,chin));
	float seam = max(edge * .93,underside);
	seam *= smoothstep(.06,.13,rest.y);

	float forehead = face * smoothstep(1.83,1.92,rest.y);
	seam = max(seam, forehead * smoothstep(.025,.085,rest.y-1.9)) * (1. - smoothstep(2.025,2.074,rest.y));
	float nostril = 1. - smoothstep(.015,.057,distance(rest.xy,vec2(-1.236,1.64)));
	base = mix(base,undercoat,seam * (1. - .85 * nostril));
	float star = length(vec2(rest.z, (rest.y-1.966)*.56));
	float fleck = hash(floor(rest.zy*325.));
	float white = (1.-smoothstep(.018,.026,star+fleck*.006)) * smoothstep(.4,.8,-localNormal.x) * face;
	base = mix(base,vec3(.92,.87,.79),white);
	float value = dot(base, vec3(.36, .48, .16));
	float warm = smoothstep(.018, .13, base.r - base.b);
	float blaze = smoothstep(.61, .81, value);
	float muzzle = 1. - smoothstep(.08, .17, distance(rest.xy, vec2(-1.218,1.625)));
	float iris = 1. - smoothstep(.014,.034, length((rest.xy - vec2(-1.016,1.902))*vec2(.85,1.1)));
	float hoof = 1. - smoothstep(.075,.096, rest.y);
	float skin = max(max(muzzle, iris), max(hoof, blaze));
	vec3 black = vec3(.79,.82,.88) * (pow(value, 1.20) * .8 + .041);
	vec3 chestnut = mix(vec3(.16,.074,.039), vec3(.89,.46,.21), pow(value,1.01));
	chestnut += vec3(.066,.015,.005)*warm;
	vec3 grey = mix(vec3(.18,.16,.15), vec3(.96,.93,.86), smoothstep(.04,.34,value)*.64 + .36*value);
	grey += vec3(.1,.105,.1)*warm;
	vec3 albedo = coats.x * base + coats.y * black + coats.z * chestnut + coats.w * grey;
	vec3 skinColor = mix(base, vec3(value * 1.04, value, value * .98), muzzle * (coats.y + coats.w));
	albedo = mix(albedo, skinColor, skin);
	float grain = hash(floor(UV * vec2(1550., 2310.))) - .5;
	float sun = dot(light, n);
	float sky = dot(n, normalize(vec3(-.23,.91,.34)));
	float rim = pow(1. - clamp(dot(eye, n), 0., 1.), 3.3);
	float shine = pow(max(0., dot(n, normalize(eye + light))), 22.);
	float bounce = max(0.,dot(n,normalize(vec3(.7,.53,.51))));
	vec3 color = albedo * (.84 + .135 * sky + .13 * max(sun,0.) + .08 * bounce + grain * .065);
	color += vec3(1.,.77,.53) * (.118 * shine + .32 * rim * smoothstep(-.3,.8,sun));
	color += vec3(.6,.74,.95) * (.07 * pow(bounce,6.) + .092 * rim * (.52 + sky * .48));
	color += vec3(.07,.036,.014) * max(sun,0.);
	float occlusion = (1. - smoothstep(.03,.16,abs(rest.z))) * (1. - smoothstep(.91,1.22,rest.y));
	float innerLeg = smoothstep(.2,.9,-localNormal.z * sign(rest.z)) * leg;
	float farSide = smoothstep(.0,.18,-rest.z*eye.z) * (1. - smoothstep(.76,1.14,rest.y));
	color *= (1. - .35*occlusion - .17*innerLeg - .165*farSide);
	color *= .66 + .34 * smoothstep(.0,.24,worldPoint.y);
	color += vec3(.6,.54,.39) * iris * pow(max(0.,dot(eye,reflect(-light,n))),18.);
	color += vec3(.83,.80,.70) * (1.-smoothstep(.0015,.004,distance(rest.xy,vec2(-1.021,1.908))));
	// Eyelids close over the iris, leaving the dark lash line.
	vec2 lid = rest.xy - vec2(-1.016,1.902);
	float lid_distance = length(lid * vec2(.68, 1.0));
	float closure = (1. - smoothstep(.013,.020,lid_distance)) * blink;
	float lash = smoothstep(.001,.005,abs(lid.y + .08*lid.x));
	color = mix(color, (.28 + .72*lash) * (undercoat * .66 + albedo * .34), closure);
	ALBEDO = display_color(color);
}
