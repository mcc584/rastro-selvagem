shader_type spatial;
#include "planta.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.); uniform vec2 uvs = vec2(1.); uniform float musgo = 0.; uniform float sway = 1.;
varying float ff; varying float fg; varying vec3 vc; varying vec3 wn; varying vec3 wp;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float a0_, a1_; janela(o, cam, a0_, a1_);
	if (IN_SHADOW_PASS && ate_impostor) { float d = distance(o.xz, cam.xz); a0_ = -1.; a1_ = d > alcance_sombra(PROJECTION_MATRIX, INV_VIEW_MATRIX, length(MODEL_MATRIX[1].xyz)) ? 0. : 1. - smoothstep(sombra_perto - 5., sombra_perto, d); }
	ff = a0_; fg = a1_;
	VERTEX += para_local(vento(o, VERTEX.y, 0., 0., length(MODEL_MATRIX[1].xyz), TIME) * sway, MODEL_MATRIX); vc = COLOR.rgb; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); wp = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	if (fg <= 0. || ff >= 1.) VERTEX = vec3(0.);
}
void fragment() {
	float d = ign(FRAGCOORD.xy); if (d > fg || d <= ff) discard;
	vec3 c = texture(tex, UV * uvs).rgb * tint; float l = luma(c);
	if (musgo > 0.) { float m = smoothstep(.35, .75, vnoise(wp.xz * 2.3 + wp.y * 1.7) * .7 + max(wn.y, 0.) * .5 + max(-wn.z, 0.) * .25) * musgo; c = mix(c, vec3(.115, .140, .040) * (.55 + l * 3.4), m); }
	ALBEDO = c * mix(.45, 1., vc.g) * mix(1., .55, wetness); NORMAL_MAP = texture(nrm, UV * uvs).rgb; NORMAL_MAP_DEPTH = 1.2; ROUGHNESS = mix(.92, .5, wetness); SPECULAR = .3; AO = vc.g; AO_LIGHT_AFFECT = .2;
}
