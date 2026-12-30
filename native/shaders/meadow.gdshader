shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform sampler2D meadow : source_color, filter_linear, repeat_disable;
uniform vec2 scale = vec2(1.0);
uniform vec2 offset;

void vertex() {
	POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR + 0.00001, 1.);
}

void fragment() {
	vec2 uv = (SCREEN_UV - 0.5 - offset) / scale + 0.5;
	ALBEDO = texture(meadow, uv).rgb;
}
