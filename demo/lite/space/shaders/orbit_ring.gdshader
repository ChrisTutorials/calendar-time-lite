shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Orbit line: an additive ring with a slow energy pulse travelling around it,
// so the system reads as live without geometry.
uniform vec3 tint : source_color = vec3(0.45, 0.65, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.25;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float angle = atan(local_pos.z, local_pos.x);
	float pulse = 0.5 + 0.5 * sin(angle * 2.0 - TIME * 0.8);
	ALBEDO = tint;
	ALPHA = opacity * (0.30 + 0.70 * pulse);
}
