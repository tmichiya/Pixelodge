shader_type canvas_item;
render_mode unshaded;

const float HCV_EPSILON = 1e-10;
const float HSL_EPSILON = 1e-10;

uniform sampler2DArray layers : filter_nearest;
// Nx4 texture, where N is the number of layers and the first row are the blend modes,
// the second are the opacities, the third are the clipping mask booleans, and the fourth are
// the mask modes. 0 means it's not a mask, ~0.4 only shows the layer below where the mask has been
// drawn, and ~0.8 hides the layer below where the mask has been drawn. ~0.1 is a mask that is hidden.
// All masks that lie directly on top of each other affect the layer below the lowest one.
// If the third row is ~0.2, the layer has already been blended by its group and has to be skipped.
// If there are pass through groups with an opacity, there are two more rows for each level of them:
// the opacity, and where the layers of a group start (0.25), end (0.5), or both (0.75).
uniform sampler2D metadata : filter_nearest;
// If it is not negative, this layer is displayed as it is on top of the blended layers,
// even if it is hidden or behind other layers. Only used while drawing on the canvas.
uniform int direct_layer = -1;
// The opacity of the blended layers that are behind the direct layer.
uniform float background_opacity : hint_range(0.0, 1.0) = 0.0;
// If it is not negative, the pixels of this layer are mixed with the highlight color.
uniform int highlighted_layer = -1;
uniform vec4 highlight_color = vec4(0.0);
// If it is not negative, this layer is not displayed. Only used while drawing on the canvas.
uniform int hidden_layer = -1;

const int MAX_GROUP_LEVELS = 16;

// Conversion functions from
// https://gist.github.com/unitycoder/aaf94ddfe040ec2da93b58d3c65ab9d9
// licensed under MIT

// Converts from pure Hue to linear RGB
vec3 hue_to_rgb(float hue)
{
	float R = abs(hue * 6.0 - 3.0) - 1.0;
	float G = 2.0 - abs(hue * 6.0 - 2.0);
	float B = 2.0 - abs(hue * 6.0 - 4.0);
	return clamp(vec3(R, G, B), 0.0, 1.0);
}

// Converts from HSL to linear RGB
vec3 hsl_to_rgb(vec3 hsl)
{
	vec3 rgb = hue_to_rgb(hsl.x);
	float C = (1.0 - abs(2.0 * hsl.z - 1.0)) * hsl.y;
	return (rgb - 0.5) * C + hsl.z;
}


// Converts a value from linear RGB to HCV (Hue, Chroma, Value)
vec3 rgb_to_hcv(vec3 rgb)
{
	// Based on work by Sam Hocevar and Emil Persson
	vec4 P = (rgb.g < rgb.b) ? vec4(rgb.bg, -1.0, 2.0/3.0) : vec4(rgb.gb, 0.0, -1.0/3.0);
	vec4 Q = (rgb.r < P.x) ? vec4(P.xyw, rgb.r) : vec4(rgb.r, P.yzx);
	float C = Q.x - min(Q.w, Q.y);
	float H = abs((Q.w - Q.y) / (6.0 * C + HCV_EPSILON) + Q.z);
	return vec3(H, C, Q.x);
}

// Converts from linear rgb to HSL
vec3 rgb_to_hsl(vec3 rgb)
{
	vec3 HCV = rgb_to_hcv(rgb);
	float L = HCV.z - HCV.y * 0.5;
	float S = HCV.y / (1.0 - abs(L * 2.0 - 1.0) + HSL_EPSILON);
	return vec3(HCV.x, S, L);
}


vec4 blend(int blend_type, vec4 current_color, vec4 prev_color, float opacity) {
	current_color.a *= opacity;  // Combine the layer opacity
	if (current_color.a <= 0.001) {
		// NOTE: Unless the layer itself is transparent, we need transparent colors as well in
		// Intersect and Match colors blending.
		if ((blend_type != 21 && blend_type != 22) || opacity <= 0.001){
			return prev_color;
		}
	}

	vec4 result;
	bool should_blend_alpha = true;
	switch(blend_type) {
		case 1: // Erase
			result = prev_color;
			result.a -= current_color.a;  // clamping will be done at the end so not doing it here.
			current_color.a = 0.0;
			should_blend_alpha = false;
			break;
		case 2: // Darken
			result.rgb = min(prev_color.rgb, current_color.rgb);
			break;
		case 3: // Multiply
			result.rgb = prev_color.rgb * current_color.rgb;
			break;
		case 4: // Color burn
			result.rgb = 1.0 - (1.0 - prev_color.rgb) / current_color.rgb;
			break;
		case 5: // Linear burn
			result.rgb = prev_color.rgb + current_color.rgb - 1.0;
			break;
		case 6: // Lighten
			result.rgb = max(prev_color.rgb, current_color.rgb);
			break;
		case 7: // Screen
			result.rgb = 1.0 - (1.0 - prev_color.rgb) * (1.0 - current_color.rgb);
			break;
		case 8: // Color dodge
			result.rgb = prev_color.rgb / (1.0 - current_color.rgb);
			break;
		case 9: // Add (linear dodge)
			result.rgb = prev_color.rgb + current_color.rgb;
			break;
		case 10: // Overlay
			result.rgb = mix(2.0 * prev_color.rgb * current_color.rgb, 1.0 - 2.0 * (1.0 - current_color.rgb) * (1.0 - prev_color.rgb), round(prev_color.rgb));
			break;
		case 11: // Soft light
			result.rgb = mix(2.0 * prev_color.rgb * current_color.rgb + prev_color.rgb * prev_color.rgb * (1.0 - 2.0 * current_color.rgb), sqrt(prev_color.rgb) * (2.0 * current_color.rgb - 1.0) + (2.0 * prev_color.rgb) * (1.0 - current_color.rgb), round(prev_color.rgb));
			break;
		case 12: // Hard light
			result.rgb = mix(2.0 * prev_color.rgb * current_color.rgb, 1.0 - 2.0 * (1.0 - current_color.rgb) * (1.0 - prev_color.rgb), round(current_color.rgb));
			break;
		case 13: // Difference
			result.rgb = abs(prev_color.rgb - current_color.rgb);
			break;
		case 14: // Exclusion
			result.rgb = prev_color.rgb + current_color.rgb - 2.0 * prev_color.rgb * current_color.rgb;
			break;
		case 15: // Subtract
			result.rgb = prev_color.rgb - current_color.rgb;
			break;
		case 16: // Divide
			result.rgb = prev_color.rgb / current_color.rgb;
			break;
		case 17: // Hue
			vec3 current_hsl = rgb_to_hsl(current_color.rgb);
			vec3 prev_hsl = rgb_to_hsl(prev_color.rgb);
			result.rgb = hsl_to_rgb(vec3(current_hsl.r, prev_hsl.g, prev_hsl.b));
			break;
		case 18: // Saturation
			vec3 current_hsl = rgb_to_hsl(current_color.rgb);
			vec3 prev_hsl = rgb_to_hsl(prev_color.rgb);
			result.rgb = hsl_to_rgb(vec3(prev_hsl.r, current_hsl.g, prev_hsl.b));
			break;
		case 19: // Color
			vec3 current_hsl = rgb_to_hsl(current_color.rgb);
			vec3 prev_hsl = rgb_to_hsl(prev_color.rgb);
			result.rgb = hsl_to_rgb(vec3(current_hsl.r, current_hsl.g, prev_hsl.b));
			break;
		case 20: // Luminosity
			vec3 current_hsl = rgb_to_hsl(current_color.rgb);
			vec3 prev_hsl = rgb_to_hsl(prev_color.rgb);
			result.rgb = hsl_to_rgb(vec3(prev_hsl.r, prev_hsl.g, current_hsl.b));
			break;
		case 21: // Intersection
			result.rgb = current_color.rgb;
			// Perform an Alpha focused relaxed intersection (In those pixels where current_color
			// has alpha, but prev_color doesn't and vice versa, make them transparent)
			if (current_color.a * prev_color.a <= 0.001){
				// NOTE: Setting both prev_color.a and current_color.a to zero gives the net result
				// of the pixel being transparent.
				current_color.a = 0.0;
				prev_color.a = 0.0;
			}
			break;
		case 22: // Match colors
			result = current_color;
			bool similar_colors = (
				abs(current_color.r - prev_color.r) <= 0.001
				&& abs(current_color.g - prev_color.g) <= 0.001
				&& abs(current_color.b - prev_color.b) <= 0.001
				&& abs(current_color.a - prev_color.a) <= 0.001
			);
			// Wherever colors are different, use transparent color.
			if (!similar_colors){
				// NOTE: Setting both prev_color and current_color to zero gives the net result
				// of the pixel being transparent.
				prev_color.a = 0.0;
				current_color = vec4(0.0);
			}
			should_blend_alpha = false;
			break;
		default: // Normal (case 0)
			result.rgb = current_color.rgb;
			break;
	}
	result.rgb = mix(prev_color.rgb, result.rgb, current_color.a);
	if (should_blend_alpha){
		result.a = prev_color.a * (1.0 - current_color.a) + current_color.a;
	}
	result = clamp(result, 0.0, 1.0);
	// Show blended result proportional to how much previous color had alpha there.
	return mix(current_color, result, prev_color.a);
}


// Zeroes the alpha values of textures when UV < 0 and UV > 1
float border_trim(vec4 color, vec2 uv) {
	return min(step(uv.x, 1.0) * step(0.0, uv.x) * step(uv.y, 1.0) * step(0.0, uv.y), color.a);
}


bool is_blended_by_group(int index) {
	return abs(texelFetch(metadata, ivec2(index, 2), 0).r - 0.2) < 0.05;
}


bool is_mask(int index) {
	return texelFetch(metadata, ivec2(index, 3), 0).r > 0.2;
}


// Hidden masks have no effect, but they do not separate the layers around them either.
bool is_hidden_mask(int index) {
	return abs(texelFetch(metadata, ivec2(index, 3), 0).r - 0.1) < 0.05;
}


// Returns the closest lower layer that is not clipped and is not a mask.
int find_clipping_base(int index) {
	for (int i = index - 1; i > 0; i--) {
		float clipping_mask = texelFetch(metadata, ivec2(i, 2), 0).r;
		if (clipping_mask < 0.15 && !is_mask(i) && !is_hidden_mask(i)) {
			return i;
		}
	}
	return 0;
}


// Returns how visible a layer is because of all of the masks that are directly above it.
float get_mask_alpha(int index, int layer_count, vec2 uv) {
	float visibility = 1.0;
	for (int i = index + 1; i < layer_count; i++) {
		if (is_blended_by_group(i) || is_hidden_mask(i)) {
			continue;
		}
		if (!is_mask(i)) {
			break;
		}
		float alpha = border_trim(texture(layers, vec3(uv, float(i))), uv);
		alpha *= texelFetch(metadata, ivec2(i, 1), 0).r;
		float mask_mode = texelFetch(metadata, ivec2(i, 3), 0).r;
		visibility *= mask_mode < 0.6 ? alpha : 1.0 - alpha;
	}
	return visibility;
}


// Returns where the layers of pass through groups start (1), end (2), or both (3).
int get_group_marks(int index, int level) {
	return int(round(texelFetch(metadata, ivec2(index, 5 + level * 2), 0).r * 4.0));
}


// Mixes the blended layers of a pass through group with everything that is behind the group.
vec4 fade_group(vec4 behind, vec4 color, float opacity) {
	float alpha = mix(behind.a, color.a, opacity);
	if (alpha <= 0.0) {
		return vec4(0.0);
	}
	return vec4(mix(behind.rgb * behind.a, color.rgb * color.a, opacity) / alpha, alpha);
}


void fragment() {
	ivec2 metadata_size = textureSize(metadata, 0);
	int group_levels = (metadata_size.y - 4) / 2;
	// What is behind the group of each level.
	vec4 behind_groups[MAX_GROUP_LEVELS];
	for (int level = 0; level < group_levels; level++) {
		behind_groups[level] = vec4(0.0);
	}
	float first_opacity = texelFetch(metadata, ivec2(0, 1), 0).r;
	vec4 result_color = texture(layers, vec3(UV, 0.0));
	result_color.a = border_trim(result_color, UV);
	result_color.a *= first_opacity;
	result_color.a *= get_mask_alpha(0, metadata_size.x, UV);
	if (hidden_layer == 0) {
		result_color = vec4(0.0);
	}
	for(int i = 1; i < metadata_size.x; i++) // Loops through every layer
	{
		for (int level = group_levels - 1; level >= 0; level--) {
			if (get_group_marks(i - 1, level) >= 2) {
				float group_opacity = texelFetch(metadata, ivec2(i - 1, 4 + level * 2), 0).r;
				result_color = fade_group(behind_groups[level], result_color, group_opacity);
			}
		}
		for (int level = 0; level < group_levels; level++) {
			if (get_group_marks(i, level) % 2 == 1) {
				behind_groups[level] = result_color;
			}
		}
		if (is_mask(i) || i == hidden_layer) {
			continue;
		}
		float current_opacity = texelFetch(metadata, ivec2(i, 1), 0).r;
		if (current_opacity <= 0.001) {
			// Hidden layers, and the ones that have already been blended by their group.
			continue;
		}
		float blend_mode_float = texelFetch(metadata, ivec2(i, 0), 0).r;
		// Blend modes are being stored as integers divided by 255, so convert them back to
		// their integer form
		int current_blend_mode = int(floor(blend_mode_float * 255.0));
		vec2 uv = UV;
		vec4 layer_color = texture(layers, vec3(uv, float(i)));
		if (texelFetch(metadata, ivec2(i, 2), 0).r > 0.5) {
			// get origin of previous layer (used for clipping masks to work correctly)
			int clipping_i = find_clipping_base(i);
			vec4 prev_layer_color = texture(layers, vec3(UV, float(clipping_i)));
			prev_layer_color.a *= get_mask_alpha(clipping_i, metadata_size.x, UV);
			layer_color.a *= prev_layer_color.a;
		}
		layer_color.a = border_trim(layer_color, uv);
		layer_color.a *= get_mask_alpha(i, metadata_size.x, UV);
		result_color = blend(current_blend_mode, layer_color, result_color, current_opacity);
	}
	for (int level = group_levels - 1; level >= 0; level--) {
		if (get_group_marks(metadata_size.x - 1, level) >= 2) {
			float group_opacity = texelFetch(
				metadata, ivec2(metadata_size.x - 1, 4 + level * 2), 0
			).r;
			result_color = fade_group(behind_groups[level], result_color, group_opacity);
		}
	}
	if (direct_layer >= 0 && direct_layer < metadata_size.x) {
		vec4 direct_color = texture(layers, vec3(UV, float(direct_layer)));
		direct_color.a = border_trim(direct_color, UV);
		result_color.a *= background_opacity;
		result_color = blend(0, direct_color, result_color, 1.0);
	}
	if (highlighted_layer >= 0 && highlighted_layer < metadata_size.x) {
		vec4 mask = texture(layers, vec3(UV, float(highlighted_layer)));
		vec4 layer_highlight = highlight_color;
		layer_highlight.a *= border_trim(mask, UV);
		result_color = blend(0, layer_highlight, result_color, 1.0);
	}
	COLOR = result_color;
}
