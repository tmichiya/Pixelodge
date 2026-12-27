// The amounts of red, green and blue of the original color that each channel gets.
// @uniform vec3 red_source = vec3(1.0, 0.0, 0.0);
// @uniform vec3 green_source = vec3(0.0, 1.0, 0.0);
// @uniform vec3 blue_source = vec3(0.0, 0.0, 1.0);

vec4 apply_effect(
	sampler2D source_texture,
	vec2 uv,
	sampler2D selection,
	vec3 red_source,
	vec3 green_source,
	vec3 blue_source
) {
	vec4 original_color = texture(source_texture, uv);
	vec3 rgb = original_color.rgb;
	vec3 mixed = vec3(dot(rgb, red_source), dot(rgb, green_source), dot(rgb, blue_source));
	mixed = mix(rgb, clamp(mixed, 0.0, 1.0), texture(selection, uv).a);
	return vec4(mixed, original_color.a);
}
