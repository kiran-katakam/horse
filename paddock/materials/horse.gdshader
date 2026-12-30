shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float respiration;
uniform float stream;
uniform float seconds;
uniform float crosswind;

float grain(vec2 p){
	vec3 q=fract(p.xyx*vec3(.1031,.1087,.0973));
	q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
void vertex(){
	vec3 p=vec3(UV2,UV.x);
	if(UV.y<.5){
		float ribs=exp(-13.*p.x*p.x-23.*(p.y-1.15)*(p.y-1.15));
		VERTEX+=NORMAL*(ribs*respiration*.009);
	}else if(UV.y>3.5){
		float tail=smoothstep(.93,1.1,p.x);
		float t=tail>.5 ? clamp(1.47-p.y,0.,1.35) : max(0.,1.45-.56*p.x-p.y);
		float oscillation=sin(6.*seconds-9.*p.y+4.*p.x+5.*p.z);
		float breeze=.007+.041*stream;
		VERTEX.z+=t*(oscillation*breeze+crosswind*.039);
		VERTEX.x+=t*(.013*oscillation+stream*.125);
		VERTEX.y+=t*(.013*sin(7.*seconds-9.*p.y)+stream*.085);
	}
}
void fragment(){
	vec3 p=vec3(UV2,UV.x);
	float id=UV.y;
	vec3 base=pow(max(COLOR.rgb,vec3(.01)),vec3(2.2));
	float glancing=1.-abs(dot(NORMAL,VIEW));
	float rough=.49;
	float spec=.34;
	if(id<.5){
		vec2 flow=vec2(p.x+.22*p.z,p.y+.24*p.z+.15*sin(4.*p.x+.7*p.y));
		vec2 hair=flow*vec2(350.,1500.);
		float micro=(grain(floor(hair))-.5)*(1.-smoothstep(1.,6.,length(fwidth(hair))));
		float flecks=grain(floor(flow*vec2(183.,530.)))-.5;
		float hoof=1.-smoothstep(.085,.11,p.y);
		float dapple=sin(p.y*57.+sin(p.x*21.))*cos(48.*p.x+6.*p.z+sin(p.y*34.));
		float coat=smoothstep(.61,1.071,p.y)*(1.-smoothstep(.59,.78,COLOR.r));
		base*=1.+.36*micro+.147*flecks+.046*dapple*coat;
		base*=mix(vec3(1.),vec3(.733,.861,.842),coat);
		base+=vec3(.023,.013,.008)*pow(glancing,3.)*smoothstep(.13,.47,p.y);
		rough=.43+.071*flecks+.09*micro+.115*hoof;
		spec=.247+.068*micro;
		AO=COLOR.a;
		RIM=.108;
		RIM_TINT=.69;
	}else if(id<1.5){
		rough=.213;
		spec=.183;
		CLEARCOAT=.127;
		CLEARCOAT_ROUGHNESS=.143;
	}else if(id<2.5){
		rough=.511+.119*grain(floor(p.xy*1440.));
	}else if(id<3.5){
		rough=.243;
		METALLIC=.86;
	}else{
		rough=.451;
		spec=.19;
		base+=vec3(.013,.01,.007)*glancing*glancing;
	}
	ALBEDO=base;
	ROUGHNESS=rough;
	SPECULAR=spec;
}
