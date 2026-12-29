shader_type canvas_item;
// The alpha of the window is also multiplied, since its background is transparent.
render_mode blend_mul, unshaded;

uniform float radius;
uniform vec2 area;
uniform float display_scale = 1.0;

varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec2 center = clamp(point, vec2(radius), area - vec2(radius));
	COLOR = vec4(clamp((radius - distance(point, center)) * display_scale + 0.5, 0.0, 1.0));
}
