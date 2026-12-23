shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "planta.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D tex_s : filter_linear_mipmap;      // tex_s: a mesma imagem, lida sem filtro caro na sombra
uniform vec3 tint : source_color = vec3(1.); uniform vec3 var_a = vec3(.78, .88, .74); uniform vec3 var_b = vec3(1.16, 1.06, .82); uniform float var_corte = 0.;
uniform float sway = 1.; uniform float luz_atras = .5; uniform float empurra = 0.; uniform float brilho = .28;
varying float ff; varying float fg; varying vec3 vc; varying float hue; varying flat float smb; varying vec3 pouso;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float alt = length(MODEL_MATRIX[1].xyz); float a0_, a1_; janela(o, cam, a0_, a1_);
	if (IN_SHADOW_PASS && ate_impostor) { float d = distance(o.xz, cam.xz); a0_ = -1.; a1_ = d > alcance_sombra(PROJECTION_MATRIX, INV_VIEW_MATRIX, alt) || fract(COLOR.b * 57.31) > .64 ? 0. : 1. - smoothstep(sombra_perto - 5., sombra_perto, d); }      // a copa tem folha sobrando: um terço a menos não muda a sombra
	pouso = vec3(0.); smb = IN_SHADOW_PASS ? 1. : 0.; ff = a0_; fg = a1_; hue = hash12(floor(o.xz * 3.));
	vec3 w = vento(o, VERTEX.y, COLOR.r, COLOR.b, alt, TIME) * sway;
	if (empurra > 0.) { vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; vec2 q = p.xz - player_pos.xz; float k = smoothstep(empurra, .1, length(q)) * smoothstep(2.4, .2, abs(p.y - player_pos.y)); w += vec3(normalize(q + .001).x, -.45, normalize(q + .001).y) * k * VERTEX.y * alt * .45; }
	VERTEX += para_local(w, MODEL_MATRIX); if (IN_SHADOW_PASS && ate_impostor && abs(PROJECTION_MATRIX[3][3]) > .5) pouso = vec3(pouso_sol((MODEL_MATRIX * vec4(VERTEX, 1.)).xyz, o.y, normalize(INV_VIEW_MATRIX[2].xyz)), 1.);
	vc = COLOR.rgb; if (fg <= 0. || ff >= 1.) VERTEX = vec3(0.);
}
void fragment() {
	float d = ign(FRAGCOORD.xy); if (d > fg || d <= ff || (smb < .5 && length(VERTEX) < .30 + .55 * d)) discard;      // folha colada no rosto some, para não tapar a visão
	if (smb > .5) { if (pouso.z > .5 && furo(pouso.xy, TIME)) discard; ALPHA = texture(tex_s, UV).a; ALPHA_SCISSOR_THRESHOLD = .38; } else {
	vec4 t = texture(tex, UV); vec2 ts = vec2(textureSize(tex, 0)); vec2 dx = dFdx(UV) * ts, dy = dFdy(UV) * ts; float mip = max(0., .5 * log2(max(dot(dx, dx), dot(dy, dy))));
	vec3 c = t.rgb * tint * mix(var_a, var_b, var_corte > 0. ? smoothstep(var_corte - .12, var_corte + .12, hue) : hue) * mix(.82, 1.16, vc.b);
	ALBEDO = c * mix(.62, 1.04, vc.g) * mix(1., .78, wetness); ROUGHNESS = mix(.62, .32, wetness); SPECULAR = brilho * vc.g;
	BACKLIGHT = c * vec3(1.05, 1.1, .7) * luz_atras * vc.g; AO = mix(.52, 1., vc.g); AO_LIGHT_AFFECT = .25;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float pf = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(VERTEX)));      // cartão quase de perfil vira um risco comprido: some antes disso
	ALPHA = t.a * (1. + mip * .24) * smoothstep(.10, .38, pf); ALPHA_SCISSOR_THRESHOLD = .42;
	}
}
