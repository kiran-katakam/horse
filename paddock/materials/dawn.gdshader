shader_type sky;
uniform sampler2D weather : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_direction;
void sky() {
	vec3 ray=EYEDIR;
	float y=max(.002,ray.y), sun=clamp(dot(ray,sun_direction),0.,1.);
	vec3 haze=vec3(1.23,1.345,1.41)+vec3(1.8,1.05,.52)*pow(sun,5.);
	vec3 blue=mix(haze,vec3(.082,.361,.864),1.-exp(-y*8.36));
	vec2 uv=ray.xz/vec2(y+.025)*.113;
	float c=texture(weather,uv).r*.74+texture(weather,uv*2.83).r*.26;
	float cloud=smoothstep(.478,.705,c)*smoothstep(.014,.125,y);
	blue=mix(blue,vec3(2.24,2.12,1.94)*(.68+.65*c),cloud*.91);
	blue+=vec3(1.5,.91,.42)*(pow(sun,10.)+pow(sun,180.)*5.+pow(sun,1500.)*20.);
	COLOR=ray.y<0.?mix(haze,vec3(.3,.275,.18),smoothstep(0.,.24,-ray.y)):blue;
}
