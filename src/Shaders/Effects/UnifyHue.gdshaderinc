// @uniform float hue : hint_range(0.0, 1.0);

// Gives every pixel the same hue, without changing its saturation and value.
vec4 apply_effect(sampler2D source_texture, vec2 uv, sampler2D selection, float hue) {
	vec4 original_color = texture(source_texture, uv);
	vec4 selection_color = texture(selection, uv);
	float value = max(original_color.r, max(original_color.g, original_color.b));
	float lowest = min(original_color.r, min(original_color.g, original_color.b));
	// The fully saturated color of the hue. Its channels go from 0 to 1.
	vec3 pure = clamp(abs(mod(hue * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	vec3 output = mix(vec3(lowest), vec3(value), pure);
	return vec4(mix(original_color.rgb, output, selection_color.a), original_color.a);
}
