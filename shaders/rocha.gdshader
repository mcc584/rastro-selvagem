shader_type spatial;
#include "planta.gdshaderinc"
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.); uniform vec3 topo : source_color = vec3(.1, .12, .04); uniform float cobre = .5; uniform float escala = .35; uniform float forca = 1.;
varying float ff; varying float fg; varying float ao; varying vec3 wn; varying vec3 wp; varying vec3 lp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float a0_, a1_; janela(o, MAIN_CAM_INV_VIEW_MATRIX[3].xyz, a0_, a1_); ff = a0_; fg = a1_; ao = COLOR.g; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; lp = VERTEX * length(MODEL_MATRIX[1].xyz) + hash12(o.xz) * 7.;
	if (fg <= 0. || ff >= 1.) VERTEX = vec3(0.);
}
void fragment() {
	float d = ign(FRAGCOORD.xy); if (d > fg || d <= ff) discard;
	vec3 n = normalize(wn); vec3 b = pow(abs(n), vec3(5.)); b /= b.x + b.y + b.z; vec3 q = wp * escala;
	vec4 a = texture(alb, q.zy) * b.x + texture(alb, q.xz) * b.y + texture(alb, q.xy) * b.z; vec4 m = texture(nrm, q.zy) * b.x + texture(nrm, q.xz) * b.y + texture(nrm, q.xy) * b.z;
	vec2 t = (m.rg * 2. - 1.) * forca; vec3 w = normalize(n + vec3(b.y * t.x + b.z * t.x, b.x * t.y + b.z * t.y, b.x * t.x + b.y * t.y));
	float mac = fbm2(wp.xz * .9 + wp.y * .6); vec3 c = a.rgb * tint * mix(.72, 1.22, mac); float s = smoothstep(.45, .85, n.y + (mac - .5) * .9 + (a.a - .5) * .3) * cobre; c = mix(c, topo * (.6 + a.a * .9), s);
	ALBEDO = c * mix(.40, 1., ao) * mix(1., .55, wetness); NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.)).xyz); ROUGHNESS = mix(m.b, .35, wetness * .8); SPECULAR = .35; AO = ao; AO_LIGHT_AFFECT = .2;
}
