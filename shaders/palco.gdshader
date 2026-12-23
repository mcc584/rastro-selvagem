shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Chão do mostruário: some nas bordas.
uniform vec3 cor : source_color = vec3(.20, .17, .13);
void fragment() { float r = length(UV - .5) * 2.; ALBEDO = cor * mix(1., .55, r); ROUGHNESS = 1.; ALPHA = smoothstep(1., .30, r); }
