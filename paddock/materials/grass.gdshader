shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D height_field : filter_linear, repeat_disable;
uniform vec2 center;
uniform float spread;
varying float lit;
void vertex(){
	vec3 p=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 origin=MODEL_MATRIX[3].xz;
	vec2 wrap=spread*floor((origin-center)/spread+.5);
	vec2 base=origin-wrap;
	vec2 data=textureLod(height_field,base/481.+.5,0.).rg;
	float radius=length(base-center);
	float meadow=smoothstep(1.41,2.46,abs(data.y)+COLOR.g*.833-.36);
	float fade=1.-smoothstep(.33,.491,radius/spread);
	float tall=max(0.,meadow*fade);
	p.y=VERTEX.y*tall+data.x-.024;
	p.xz=base+(p.xz-origin)*tall;
	float bend=.52+.29*sin(1.75*TIME+.387*p.x+.24*p.z)+.21*sin(3.47*TIME+.922*p.z+1.31*p.x);
	p.x+=bend*VERTEX.y*VERTEX.y*tall*1.36;
	p.xz+=normalize(base-center+.001)*(1.-smoothstep(.1,.99,radius))*VERTEX.y*tall*.416;
	VERTEX=transpose(mat3(MODEL_MATRIX))*(p-MODEL_MATRIX[3].xyz);
	lit=bend;
}
void fragment(){
	vec3 stem=mix(vec3(.148,.213,.05),vec3(.496,.382,.135),COLOR.g);
	vec3 tip=mix(vec3(.354,.481,.112),vec3(.727,.576,.24),COLOR.g);
	vec3 blade=mix(stem*.47,tip,COLOR.r);
	if(COLOR.b>.5){blade=mix(vec3(.93,.865,.696),vec3(.966,.618,.074),step(.82,COLOR.b));}
	ALBEDO=blade*vec3(.536,.59,.48)*(.78+.34*lit);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	BACKLIGHT=blade*.36;
	SPECULAR=.04;
	ROUGHNESS=.94;
}
