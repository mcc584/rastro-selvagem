shader_type spatial;
render_mode diffuse_burley;
// Tábuas repetidas de dentro das cabanas: a cor do vértice guarda a sombra dos cantos e dos móveis.
uniform sampler2D t_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tinta : source_color = vec3(1.); uniform float relevo = 1.;
void fragment() {
	vec3 o = texture(t_o, UV).rgb; float s = COLOR.r;
	ALBEDO = texture(t_c, UV).rgb * tinta * mix(.62, 1., s); NORMAL_MAP = texture(t_n, UV).rgb; NORMAL_MAP_DEPTH = relevo; ROUGHNESS = o.g; SPECULAR = .42; AO = o.r * s; AO_LIGHT_AFFECT = .30;
}
