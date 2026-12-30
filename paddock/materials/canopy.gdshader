shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
varying vec3 rest;
uniform sampler2D spray : filter_linear_mipmap, repeat_disable;
void vertex(){
	rest=VERTEX;
	if(COLOR.g>COLOR.r){
		vec3 phase=MODEL_MATRIX[3].xyz;
		VERTEX.x+=.032*VERTEX.y*(.29+.136*sin(TIME+phase.x))+.062*sin(3.*TIME+VERTEX.x*1.38+VERTEX.y);
	}
}
void fragment(){
	vec3 tint=COLOR.rgb;
	ALPHA=1.;
	ALPHA_SCISSOR_THRESHOLD=.312;
	if(COLOR.g>COLOR.r){
		vec4 leaf=texture(spray,UV);
		ALPHA=leaf.a;
		float glow=.19+.81*smoothstep(2.6,9.2,rest.y);
		float pigment=leaf.r/max(.18,leaf.a);
		ALBEDO=tint*glow*(.18+pigment*1.08);
		BACKLIGHT=vec3(.142,.192,.054)*glow;
	}else{
		ALBEDO=tint*(.96+.15*sin(rest.x*148.+rest.z*138.+sin(rest.y*3.+rest.x*26.)));
	}
	ROUGHNESS=.93;
	SPECULAR=.074;
}
