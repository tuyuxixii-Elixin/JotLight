shader_type canvas_item;
render_mode unshaded;

// Move the whole, aspect-fitted print together. Only the empty margin
// borrows the paper grain from the dark left edge of the original.
void fragment() {
	// A single scale on both axes keeps all three heads and hands in frame.
	vec2 p = (UV - vec2(0.07)) / 0.93;
	vec4 art = texture(TEXTURE, abs(p));
	// Fade out the distressed border before the join, keeping the horns clear.
	float join = smoothstep(0.0, 0.012, p.y) * smoothstep(0.0, 0.028, p.x);
	vec3 grain = texture(TEXTURE, vec2(0.022,0.03) + UV * vec2(0.19,0.11)).rgb;
	art.rgb = mix(grain * 0.72, art.rgb, join);
	art.rgb *= mix(1.0, 0.48, smoothstep(0.96, 1.0, UV.x));
	COLOR = art;
}
