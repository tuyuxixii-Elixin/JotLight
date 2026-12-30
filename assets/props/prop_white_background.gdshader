shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// 绿色铁皮箱源文件是白底 JPEG。沿外轮廓向内取样，修掉缩放时插值的白边。
float white_at(vec3 c) {
	return smoothstep(0.72,0.91,min(c.r,min(c.g,c.b)));
}

void fragment() {
	vec4 source = texture(TEXTURE,UV);
	vec2 step_uv = max(TEXTURE_PIXEL_SIZE * 2.0, fwidth(UV) * 0.68);
	float outside = white_at(source.rgb);
	for(int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816;
		outside = max(outside, white_at(texture(TEXTURE,UV + step_uv * vec2(cos(a),sin(a))).rgb));
	}
	float matte = 1.0 - outside;
	vec3 clean = mix(source.rgb * 0.48, source.rgb, matte);
	COLOR = vec4(clean,source.a * matte) * tint;
}



