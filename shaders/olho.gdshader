shader_type spatial;
// Olho: íris, pupila e córnea molhada. UV no plano da pupila, centro em 0,5.
uniform vec3 iris : source_color = vec3(0.16, 0.08, 0.03);
uniform vec2 pupila = vec2(0.30, 0.14);
uniform float raio_iris = 0.43;
uniform float reflexo = 0.0;
instance uniform float morto : instance_index(1) = 0.0;
instance uniform float farol : instance_index(2) = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p);
	float an = atan(p.y, p.x);
	float fi = 0.75 + 0.35 * sin(an * 37.0 + sin(an * 11.0) * 2.0) * smoothstep(0.12, 0.4, r);
	float k = length(p / pupila) * 0.5;
	float pu = 1.0 - smoothstep(0.46, 0.54, k);
	vec3 c = iris * fi * mix(1.25, 0.45, smoothstep(0.2, raio_iris, r));
	c = mix(c, vec3(0.004), pu);
	c = mix(c, vec3(0.02, 0.014, 0.012), smoothstep(raio_iris - 0.03, raio_iris + 0.02, r));
	ALBEDO = mix(c, c * 0.5 + vec3(0.05, 0.055, 0.06), morto);
	ROUGHNESS = mix(0.05, 0.35, morto);
	SPECULAR = 0.6;
	CLEARCOAT = 1.0 - morto;
	CLEARCOAT_ROUGHNESS = 0.03;
	EMISSION = vec3(0.55, 0.85, 0.45) * farol * reflexo * (1.0 - morto) * pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 6.0);
}
