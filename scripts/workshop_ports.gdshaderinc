// Trace the silhouette in the original 1526 × 471 plate. Both the entrance
// and the playable floor sample this same part of the uncropped texture.
float flange(vec2 point, vec2 center, vec2 extent, float radius) {
	vec2 q = abs(point - center) - extent + radius;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

vec4 port_ink(vec2 uv, vec3 paint) {
	vec2 p = uv * vec2(1526.0, 471.0);
	// Keep the gap between the machines all the way down to their feet.
	float widening = clamp(p.y - 58.0, 0.0, 240.0) / 40.0;
	float d = flange(p, vec2(423.5 - widening * 0.18, 186.0), vec2(299.0 + widening, 150.0), 25.0);
	d = min(d, flange(p, vec2(418.0, 329.0), vec2(324.0, 48.0), 36.0));
	d = min(d, flange(p, vec2(418.0, 379.0), vec2(313.0, 44.0), 4.0));
	d = min(d, flange(p, vec2(423.5, 80.0), vec2(181.0, 47.0), 14.0));
	d = min(d, flange(p, vec2(244.0, 65.0), vec2(20.0, 42.0), 13.0));
	d = min(d, flange(p, vec2(603.0, 65.0), vec2(20.0, 42.0), 13.0));
	d = min(d, flange(p, vec2(1114.0 + widening * 0.36, 215.0), vec2(314.0 + widening * 0.35, 161.0), 46.0));
	d = min(d, flange(p, vec2(1121.0, 378.0), vec2(300.0, 45.0), 4.0));
	float aa = max(0.6, fwidth(d) * 0.55);
	// Re-ink the entire boundary in dark umber, including the white JPEG
	// fringe. No brightness key, so the warm specular highlights survive.
	vec3 ink = vec3(0.205, 0.117, 0.078);
	float edge = smoothstep(-aa, aa, d);
	vec3 face = mix(ink, paint, smoothstep(3.6 - aa, 3.6 + aa, -d));
	float shadow = 0.6 * (1.0 - smoothstep(0.0, 28.0, d)) * smoothstep(335.0, 420.0, p.y);
	vec3 rim = vec3(0.075, 0.034, 0.014);
	return vec4(mix(face, rim, edge), mix(1.0, shadow, edge));
}
