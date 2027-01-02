shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D ports : source_color, filter_linear_mipmap_anisotropic;
#include "res://scripts/workshop_ports.gdshaderinc"

void fragment() {
	vec4 painted = port_ink(UV, texture(ports, UV).rgb);
	ALBEDO = painted.rgb;
	ALPHA = painted.a;
}
