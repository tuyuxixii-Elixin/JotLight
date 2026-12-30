shader_type canvas_item;

// The supplied color art and the existing silhouette share the same framing.
uniform sampler2D silhouette : filter_linear, repeat_disable;
uniform bool trim_haze = false;

void fragment() {
	if (trim_haze) {
		// 林默彩稿上缘有一层透明底色，放到深色场景后会显出矩形边。
		COLOR.a *= smoothstep(0.22, 0.55, texture(TEXTURE, UV).a);
	} else {
		COLOR.a *= texture(silhouette, UV).a;
	}
}
