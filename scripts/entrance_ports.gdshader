shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D ports : source_color, filter_linear_mipmap_anisotropic;

void fragment() {
	vec3 col = texture(ports, UV).rgb;
	float white = min(col.r, min(col.g, col.b));
	ALBEDO = col;
	ALPHA = 1.0 - smoothstep(0.84,0.97,white);
}
