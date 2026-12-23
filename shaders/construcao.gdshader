shader_type spatial;
render_mode diffuse_burley;
// Construções e veículos: textura cozida + detalhe fino repetido + chuva.
#include "common.gdshaderinc"
global uniform float wetness;
uniform sampler2D t_cor : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D t_nor : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D t_orm : filter_linear_mipmap_anisotropic; uniform sampler2D t_det : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detalhe = .6; uniform float escala = 1.6; uniform vec3 tinta : source_color = vec3(1.); uniform float brilho = 0.;
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 c = texture(t_cor, UV).rgb; vec3 o = texture(t_orm, UV).rgb; vec3 n = texture(t_nor, UV).rgb; vec3 a = abs(ln); vec2 q = a.x > a.y && a.x > a.z ? lp.zy : (a.y > a.z ? lp.xz : lp.xy);
	vec2 d = (texture(t_det, q * escala).rg * 2. - 1.) * detalhe * (1. - o.b); float g = clamp(1. + (d.x + d.y) * .55, .55, 1.5); float cima = smoothstep(.35, .8, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.)).xyz).y);
	ALBEDO = c * g * tinta * mix(1., .66, wetness * (1. - o.b) * (.4 + .6 * cima)); vec2 nn = n.rg * 2. - 1. + d * .45; NORMAL_MAP = vec3(nn * .5 + .5, 1.); AO = o.r; AO_LIGHT_AFFECT = .35; ROUGHNESS = mix(o.g, o.g * mix(.55, .25, cima), wetness); METALLIC = o.b; SPECULAR = .45; EMISSION = c * brilho;
}
