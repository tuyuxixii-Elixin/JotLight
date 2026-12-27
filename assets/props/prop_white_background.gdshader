shader_type canvas_item;

varying vec4 tint;

float neutral_brightness(vec3 color) {
	return min(color.r, min(color.g, color.b));
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec3 source = texture(TEXTURE, UV).rgb;
	float brightness = neutral_brightness(source);
	float opacity = 1.0 - smoothstep(0.92, 0.99, brightness);

	// Remove white blended into the JPEG's antialiased outline.
	vec2 step_uv = 3.0 * TEXTURE_PIXEL_SIZE;
	float horizontal = max(
		neutral_brightness(texture(TEXTURE, UV + vec2(step_uv.x, 0.0)).rgb),
		neutral_brightness(texture(TEXTURE, UV - vec2(step_uv.x, 0.0)).rgb));
	float vertical = max(
		neutral_brightness(texture(TEXTURE, UV + vec2(0.0, step_uv.y)).rgb),
		neutral_brightness(texture(TEXTURE, UV - vec2(0.0, step_uv.y)).rgb));
	float at_edge = smoothstep(0.96, 0.99, max(horizontal, vertical));
	float edge_opacity = clamp((1.0 - brightness) / 0.68, 0.0, 1.0);
	float coverage = mix(1.0, edge_opacity, at_edge);
	vec3 clean_edge = clamp((source - vec3(1.0 - coverage)) / max(coverage, 0.001), 0.0, 1.0);
	COLOR = vec4(clean_edge, min(opacity, coverage)) * tint;
}
