shader_type spatial;
render_mode specular_disabled;

void fragment() {
	// Vertex paint in sRGB. The first UV channel carries the lamp intensity.
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	EMISSION = ALBEDO * UV.x;
	ROUGHNESS = 0.92;
}
