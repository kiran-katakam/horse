shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D hay : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
varying vec3 point;
varying float slope;
void vertex(){ point=VERTEX; slope=NORMAL.y; }
void fragment(){
	vec2 p=point.xz;
	float a=texture(noise_map,p*.008).r;
	float b=texture(noise_map,p*.042).r;
	float grass=texture(noise_map,p*.218).r;
	vec3 stubble=texture(hay,p*.346).rgb;
	vec3 coarse=texture(hay,vec2(p.x-p.y,p.y+p.x)*.081).rgb;
	float field=smoothstep(.08,.89,a*.74+b*.58-.19);
	vec3 base=stubble*.7+coarse*.3;
	base*=mix(vec3(.465,.859,.61),vec3(1.18,1.143,1.033),field);
	float gritty=texture(noise_map,p*.802).r;
	float rut=1.-smoothstep(.07,.331,abs(abs(UV2.x)-.721));
	vec3 dirt=vec3(.315,.207,.121)*(.458+.368*b+gritty*.53+.261*grass+stubble.g*.33-.136*rut);
	float trail=1.-smoothstep(1.07,2.28,abs(UV2.x)+b*1.63+grass*.632-1.12);
	vec3 land=mix(base*vec3(.64,.778,.681),dirt*.784,trail);
	float far_hills=smoothstep(213.,375.,length(p));
	float cliff=smoothstep(.12,.47,1.-slope+b*.26);
	vec3 rock=mix(vec3(.044,.094,.052),vec3(.153,.158,.144),cliff)*(a+.45);
	rock+=smoothstep(214.,275.,point.y+64.*b)*.43;
	ALBEDO=mix(land,rock,far_hills);
	ROUGHNESS=.928;
	SPECULAR=.111;
}
