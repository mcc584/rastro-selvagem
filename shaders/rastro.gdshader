shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Pegadas, sangue e camas sobre o chão. CUSTOM: célula do atlas, frescor, destaque.
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
global uniform float wetness;
varying flat vec4 d;
void vertex() {
	d = INSTANCE_CUSTOM; float i = floor(d.x + .5); UV = (vec2(mod(i, 4.), floor(i / 4.)) + mix(vec2(.012), vec2(.988), UV)) * .25;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.); v.xyz += normalize(-v.xyz) * (.025 + .006 * length(v.xyz)); POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec4 c = texture(cor, UV); float far = smoothstep(46., 30., length(VERTEX)); bool sg = d.x > 3.5 && d.x < 7.5;
	ALBEDO = c.rgb * mix(1., .72, wetness) * (sg ? mix(.45, 1., d.y) : 1.); NORMAL_MAP = texture(nor, UV).rgb; NORMAL_MAP_DEPTH = 1.1; ROUGHNESS = sg ? mix(.75, .22, d.y) : mix(.92, .45, wetness); SPECULAR = .4;
	ALPHA = c.a * far * mix(.35, 1., d.y); EMISSION = vec3(.30, .55, .75) * d.z * c.a * .10;
}
