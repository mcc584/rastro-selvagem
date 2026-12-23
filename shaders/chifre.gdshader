shader_type spatial;
// Galhadas, chifres e presas: cor por vértice com sulcos ao longo do comprimento.
uniform float liso = 0.0;
varying vec3 lp;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { lp = VERTEX; }
void fragment() {
	float g = n3(lp * vec3(260.0, 38.0, 260.0)) * 0.6 + n3(lp * 420.0) * 0.4;
	vec3 c = COLOR.rgb; c = c * c;
	ALBEDO = c * mix(mix(0.55, 1.25, g), 1.0, liso);
	float e = g - 0.5;
	NORMAL = normalize(NORMAL - (dFdx(VERTEX) * dFdx(e) + dFdy(VERTEX) * dFdy(e)) * 0.0 );
	ROUGHNESS = mix(mix(0.75, 0.45, g), 0.28, liso);
	SPECULAR = 0.4;
}
