// Combines layers that are masks of the same layer, so that the result has the same effect as all
// of them together.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2DArray layers : filter_nearest;
// Nx2 texture, where N is the number of masks. The first row are the opacities, and the second
// one is 1 for masks that only show the layer below where they have been drawn.
uniform sampler2D metadata : filter_nearest;


bool is_showing(int index) {
	return texelFetch(metadata, ivec2(index, 1), 0).r > 0.5;
}


void fragment() {
	int count = textureSize(metadata, 0).x;
	bool result_is_showing = false;
	for (int i = 0; i < count; i++) {
		result_is_showing = result_is_showing || is_showing(i);
	}
	vec4 result = vec4(0.0);
	float visibility = 1.0;
	for (int i = 0; i < count; i++) {
		vec4 color = texture(layers, vec3(UV, float(i)));
		color.a *= texelFetch(metadata, ivec2(i, 0), 0).r;
		visibility *= is_showing(i) ? color.a : 1.0 - color.a;
		// The colors are the ones of the masks that have the same mode as the result.
		if (is_showing(i) == result_is_showing && color.a > 0.0) {
			float behind = result.a * (1.0 - color.a);
			float alpha = color.a + behind;
			result = vec4((color.rgb * color.a + result.rgb * behind) / alpha, alpha);
		}
	}
	result.a = result_is_showing ? visibility : 1.0 - visibility;
	COLOR = result.a > 0.0 ? result : vec4(0.0);
}
