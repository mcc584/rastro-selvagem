shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Árvore distante: 8 vistas pré-desenhadas com normais. INSTANCE_CUSTOM.x = linha do atlas (espécie).
#include "planta.gdshaderinc"
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D cor_s : filter_linear_mipmap;      // cor_s: a mesma imagem, lida sem filtro caro na sombra
 uniform sampler2D nor : filter_linear_mipmap;
uniform float linhas = 8.; uniform float largura[8]; uniform vec3 var_a[8]; uniform vec3 var_b[8]; uniform float corte[8]; uniform float fim = 99999.;
varying float fg; varying float hue; varying flat vec4 cel; varying flat float mv; varying flat vec3 va; varying flat vec3 vb; varying mat3 rot; varying flat float ct; varying flat float smb; varying flat float raio; varying vec3 pouso;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[1].xyz); vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float d = distance(o.xz, cam.xz); fg = 1. - smoothstep(tree_near * .86, tree_near, d);
	hue = hash12(floor(o.xz * 3.)); int k = int(INSTANCE_CUSTOM.x + .5);
	vec3 f = normalize(vec3(cam.x - o.x, 0., cam.z - o.z)); float tilt = clamp((cam.y - o.y - s * .5) / max(d, 1.), -.7, .7);
	float deita = 0.; smb = IN_SHADOW_PASS ? 1. : 0.; raio = largura[k] * s * .5; vec3 recua = vec3(0.); pouso = vec3(0.);
	if (IN_SHADOW_PASS) { vec3 l = normalize(INV_VIEW_MATRIX[2].xyz); f = normalize(vec3(l.x, 0., l.z) + vec3(.0001)); tilt = 0.; recua = l * raio * .45 * smoothstep(tree_near * .8, tree_near, d); deita = largura[k] * .8 * max(l.y, 0.); fg = d > alcance_sombra(PROJECTION_MATRIX, INV_VIEW_MATRIX, s) ? 1. : 1. - smoothstep(sombra_perto - 5., sombra_perto, d); }      // com sol alto a vista se inclina, para a copa não virar um risco
	vec3 r = vec3(f.z, 0., -f.x); mat3 m = mat3(MODEL_MATRIX) / s; vec3 fl = transpose(m) * f; float a = atan(fl.x, fl.z) / 6.2831853 * 8.; float a0 = floor(a); mv = a - a0;
	cel = vec4(mod(a0 + 8., 8.), mod(a0 + 9., 8.), float(k), 0.); vec2 q = vec2(VERTEX.x * largura[k], VERTEX.y * largura[k] - .02);
	vec3 up = normalize(vec3(0, 1, 0) + f * -tilt * .35); vec3 w = o + (r * q.x + up * q.y - f * (VERTEX.y - .5) * deita) * s + vento(o, clamp(q.y, 0., 1.), 0., 0., s, TIME) - recua;
	if (!IN_SHADOW_PASS && d > relevo_base * .7) w.y += chao_visto(o.xz, cam) - chao_em(o.xz);
	if (IN_SHADOW_PASS && abs(PROJECTION_MATRIX[3][3]) > .5) pouso = vec3(pouso_sol(w, o.y, normalize(INV_VIEW_MATRIX[2].xyz)), 1.);
	VERTEX = para_local(w - o, MODEL_MATRIX); rot = m; va = var_a[k]; vb = var_b[k]; ct = corte[k]; if (fg >= 1. || d > fim) VERTEX = vec3(0.);
}
void fragment() {
	float d = ign(FRAGCOORD.xy); if (d <= fg) discard;
	if (smb > .5) { if (pouso.z > .5 && UV.y < .8 && furo(pouso.xy, TIME)) discard; ALPHA = texture(cor_s, (vec2(cel.x, cel.z) + clamp(UV, .004, .996)) / vec2(8., linhas)).a; ALPHA_SCISSOR_THRESHOLD = .40; } else {
	float c0 = ign(FRAGCOORD.yx + 31.) < smoothstep(.25, .75, mv) ? cel.y : cel.x; vec2 u = (vec2(c0, cel.z) + clamp(UV, .004, .996)) / vec2(8., linhas);
	vec2 gx = dFdx(UV) / vec2(8., linhas), gy = dFdy(UV) / vec2(8., linhas); vec4 t = textureGrad(cor, u, gx, gy); vec4 n = textureGrad(nor, u, gx, gy); vec2 ts = vec2(textureSize(cor, 0)); vec2 dx = dFdx(UV) * ts.x / 8., dy = dFdy(UV) * ts.x / 8.; float mip = max(0., .5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float folha = step(.5, n.a); float oc = fract(min(n.a, .998) * 2.); vec3 v = mix(va, vb, ct > 0. ? smoothstep(ct - .12, ct + .12, hue) : hue); vec3 c = t.rgb * mix(vec3(1.), v * mix(.62, 1.04, oc) / mix(.42, 1., oc), folha);      // o atlas guarda a copa mais fechada do que a árvore de perto mostra
	vec3 nn = normalize(rot * (n.rgb * 2. - 1.)); NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.)).xyz);
	ALBEDO = c * mix(1., .78, wetness); ROUGHNESS = mix(.75, .45, wetness); SPECULAR = .15; AO = mix(mix(.35, .52, folha), 1., oc); AO_LIGHT_AFFECT = .25; BACKLIGHT = c * .42 * folha;
	// a sombra cai numa copa redonda, não no plano da imagem; senão um plano corta o outro em linha reta
	float lx = UV.x * 2. - 1.; LIGHT_VERTEX = VERTEX + (normalize(-VERTEX) * sqrt(max(0., 1. - lx * lx)) * .85 + NORMAL * .40) * raio * step(.5, n.a);
	ALPHA = t.a * (1. + min(mip, 4.) * .20); ALPHA_SCISSOR_THRESHOLD = .42;
	}
}
