shader_type canvas_item;
render_mode unshaded;

uniform bool is_room = false;
uniform bool hurt = false;
uniform vec4 frame;
uniform float age = 0.0;
varying vec4 layer;

void vertex() {
	layer = COLOR;
}

float grain(vec2 pixel) {
	vec3 p = fract(vec3(pixel.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	float dust = grain(floor(px * 0.8));
	float hatch = sin((px.x + px.y) * 1.25) * sin((px.x - px.y) * 1.25);
	if (is_room) {
		float line = sin(UV.y * 33.0 - age * 1.5);
		vec2 misprint = vec2(0.002 + 0.003 * smoothstep(0.83, 1.0, line), 0.0);
		float base = dot(COLOR.rgb, LUMA);
		float left = dot(texture(TEXTURE, UV - misprint).rgb, LUMA);
		float right = dot(texture(TEXTURE, UV + misprint).rgb, LUMA);
		float rim = length((UV - vec2(0.59, 0.42)) * vec2(1.55, 1.0));
		float aura = 1.0 - smoothstep(0.02, 0.57, rim);
		// 墙面保留机械轮廓，将原来的绿光抽成蓝黑和锈色。
		vec3 ink = vec3(0.047, 0.025, 0.063) + vec3(0.115, 0.305, 0.34) * base;
		ink += vec3(0.27, 0.023, 0.043) * aura * (0.9 - base);
		ink += max(left - base, 0.0) * vec3(0.83, 0.018, 0.02);
		ink += max(right - base, 0.0) * vec3(0.03, 0.65, 0.68);
		ink += (dust - 0.5) * 0.052 + hatch * 0.012;
		ink *= 1.0 - smoothstep(0.50, 1.10, rim) * 0.75;
		COLOR = vec4(ink, 1.0);
	} else {
		vec2 local = (px - frame.xy) / frame.zw;
		float lum = dot(COLOR.rgb, LUMA);
		vec2 eye_a = hurt ? vec2(0.317, 0.426) : vec2(0.438, 0.316);
		vec2 eye_b = hurt ? vec2(0.485, 0.427) : vec2(0.552, 0.354);
		vec2 shape = hurt ? vec2(1.0, 1.30) : vec2(1.25, 0.93);
		float eye = min(length((local - eye_a) * shape), length((local - eye_b) * shape));
		float void_eye = 1.0 - smoothstep(0.045, 0.071, eye);
		float pupil = 1.0 - smoothstep(0.004, 0.011, eye);
		float bleach = smoothstep(0.29, 0.93, lum + (dust - 0.5) * 0.205 + hatch * 0.18);
		vec3 ink = mix(vec3(0.010, 0.018, 0.046), vec3(0.76, 0.965, 0.88), bleach);
		ink = mix(ink, vec3(0.017, 0.008, 0.013), void_eye);
		ink += vec3(1.0, 0.11, 0.04) * pupil;
		ink *= layer.g + 0.05 * sin(0.92 * px.y + age);
		if (layer.r < 0.5) {
			ink = vec3(0.88, 0.077, 0.057) * (0.65 + 0.35 * bleach);
		}
		float alpha = smoothstep(0.10, 0.80, COLOR.a) * (layer.r < 0.5 ? 0.64 : 0.985);
		COLOR = vec4(ink, alpha);
	}
}
