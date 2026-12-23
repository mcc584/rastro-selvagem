// Cor da relva num ponto do mapa: igual no chão e nas folhas, para não haver emenda.
vec3 cor_relva(vec2 p, float mac, float mid) {
	vec3 c = mix(c_relva_a, c_relva_b, smoothstep(.30, .68, mac * .75 + mid * .25)); return c * mix(.80, 1.16, fbm2(p * .055 + 3.));
}
