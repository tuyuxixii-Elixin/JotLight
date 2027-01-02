shader_type canvas_item;
uniform bool advanced_atlas = false;
#include "res://scripts/workshop_ports.gdshaderinc"

void fragment() {
	vec2 uv = UV;
	if (advanced_atlas) {
		// Map the later rounds' art to the first machine's registration.
		vec2 relative = (UV * vec2(1017.0, 1546.0) - vec2(12.0, 624.0)) / vec2(993.0, 301.0);
		uv = (vec2(20.0, 18.0) + relative * vec2(1484.0, 441.0)) / vec2(1526.0, 471.0);
	}
	COLOR = port_ink(uv, COLOR.rgb);
}
