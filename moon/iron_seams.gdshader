shader_type spatial;
render_mode specular_disabled;

// Keep the mineral bands fixed in the stone as the camera turns.
varying vec3 stone;
instance uniform bool depleted = false;
uniform bool lunar = false;

void vertex() {
	stone = VERTEX;
}

float ridge(float x) {
	return abs(fract(x) - 0.5);
}

void fragment() {
	// The two angled fractures fork across the facets and taper at the edges.
	vec3 p = stone;
	float edge = ridge(p.x * 1.8 + p.z * 1.3) - 0.25;
	float seam = p.y - 0.93 + 0.40 * p.x + 0.12 * p.z + 0.42 * edge;
	float fork = 0.82 * p.x + 0.56 * p.z - 0.27 * p.y + 0.13 + 0.34 * ridge(p.z * 2.6 - p.y);
	float width = 0.10 + 0.17 * ridge(2.5 * p.x - 1.6 * p.z);
	float band = min(abs(seam) / width, abs(fork) / (width * 0.65));
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	if (lunar && !depleted && band < 0.82) {
		color = band < 0.53 ? vec3(0.095, 0.415, 0.675) : vec3(0.028, 0.097, 0.147);
		if (band < 0.20 && edge > -0.18) {
			color = vec3(0.45, 0.79, 0.95);
		}
		color *= smoothstep(0.0, 0.52, p.y);
	} else if (!lunar && !depleted && band < 1.10) {
		color = vec3(0.104, 0.024, 0.016);
		if (band < 0.88) {
			color = vec3(0.50, 0.081, 0.035);
		}
		if (band < 0.52) {
			color = vec3(0.82, 0.17, 0.062);
		}
		if (band < 0.21 && edge > -0.1) {
			color = vec3(1.0, 0.38, 0.12);
		}
		color *= mix(0.5, 1.0, smoothstep(0.0, 0.75, p.y));
	}
	ALBEDO = color;
	ROUGHNESS = 0.85;
}
