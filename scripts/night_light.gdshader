shader_type canvas_item;
render_mode unshaded;

uniform float depth = 1.0;
uniform float time_slow = 0.0;

void fragment(){
	// 工业灯照亮偏右的工作区，外围保留一层冷色环境光。
	vec2 center = vec2(0.54 + 0.014 * sin(time_slow), 0.425);
	vec2 p = (UV - center) * vec2(1.17, 1.0);
	float edge = smoothstep(0.11, 0.79, length(p));
	float curtain = smoothstep(0.51, 0.98, abs(UV.x - 0.5) * 2.0);
	float safe_area = smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.72, 0.83, UV.y));
	float alpha = (0.058 + 0.24 * edge + 0.07 * curtain) * mix(0.38, 1.0, safe_area);
	vec3 shade = mix(vec3(0.035, 0.099, 0.12), vec3(0.008, 0.045, 0.071), edge);
	COLOR = vec4(shade, depth * alpha);
}
