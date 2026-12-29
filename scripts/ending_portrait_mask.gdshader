shader_type canvas_item;

// The supplied color art and the existing silhouette share the same framing.
uniform sampler2D silhouette : filter_linear, repeat_disable;

void fragment() {
	COLOR.a *= texture(silhouette, UV).a;
}
