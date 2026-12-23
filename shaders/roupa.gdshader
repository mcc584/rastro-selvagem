shader_type spatial;
render_mode diffuse_burley;
// Roupa e pele do caçador; a tinta muda só o tecido claro/camuflado.
global uniform float wetness;
uniform sampler2D t_cor : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D t_nor : hint_normal, filter_linear_mipmap_anisotropic; uniform sampler2D t_orm : filter_linear_mipmap_anisotropic; uniform vec3 tinta : source_color = vec3(1.);
uniform float perto = 0.0;
void fragment() {
	if (perto > 0. && length(VERTEX) < perto * (1. + .22 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715)))))) discard;
	vec3 c = texture(t_cor, UV).rgb; vec3 o = texture(t_orm, UV).rgb; float m = smoothstep(.70, .80, o.g) * step(o.b, .2); ALBEDO = c * mix(vec3(1.), tinta, m) * mix(1., .72, wetness * m); NORMAL_MAP = texture(t_nor, UV).rgb; AO = o.r; AO_LIGHT_AFFECT = .3; ROUGHNESS = mix(o.g, o.g * .62, wetness); METALLIC = o.b; SPECULAR = .4;
}
