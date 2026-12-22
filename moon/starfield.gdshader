shader_type sky;

// Each sky cell can contain one star. Use angular coordinates so distant
// stars keep their positions when the view changes.
vec3 random_in_cell(vec2 cell) {
    vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yzz) * p.zyx);
}

void sky() {
    vec2 uv = SKY_COORDS * vec2(640.0, 320.0);
    vec3 star = random_in_cell(floor(uv));
    vec2 d = abs(fract(uv) - (0.14 + 0.72 * star.xy));
    float radius = 0.045 + 0.074 * pow(star.z, 12.0);
    float glow = 1.0 - smoothstep(radius * 0.3, radius, length(d));
    if (star.z > 0.991) {
        glow += 0.85 * max(0.0, 1.0 - 2.7 * max(d.x, d.y) - 32.0 * min(d.x, d.y));
    }
    vec3 tint = mix(vec3(0.57, 0.70, 1.0), vec3(1.0, 0.91, 0.75), star.x);
    COLOR = tint * glow * pow(star.z, 5.0);
}
