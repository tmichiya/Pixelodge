// @uniform float input_black : hint_range(0, 255) = 0.0;
// @uniform float input_white : hint_range(0, 255) = 255.0;
// @uniform float gamma : hint_range(0.1, 10) = 1.0;
// @uniform float output_black : hint_range(0, 255) = 0.0;
// @uniform float output_white : hint_range(0, 255) = 255.0;
// @uniform bool red = true;
// @uniform bool green = true;
// @uniform bool blue = true;

vec4 apply_effect(
	sampler2D source_texture,
	vec2 uv,
	sampler2D selection,
	float input_black,
	float input_white,
	float gamma,
	float output_black,
	float output_white,
	bool red,
	bool green,
	bool blue
) {
	vec4 original_color = texture(source_texture, uv);
	float input_range = max(input_white - input_black, 1.0);
	vec3 levels = clamp((original_color.rgb * 255.0 - input_black) / input_range, 0.0, 1.0);
	levels = mix(vec3(output_black), vec3(output_white), pow(levels, vec3(1.0 / gamma))) / 255.0;
	vec3 output = original_color.rgb;
	if (red) output.r = levels.r;
	if (green) output.g = levels.g;
	if (blue) output.b = levels.b;
	output = mix(original_color.rgb, output, texture(selection, uv).a);
	return vec4(output, original_color.a);
}
