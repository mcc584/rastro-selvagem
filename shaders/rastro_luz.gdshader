shader_type spatial;
render_mode blend_add, depth_draw_never, depth_test_disabled, unshaded, shadows_disabled, cull_back, fog_disabled;
// Realce das marcas do animal seguido, visível através do capim.
uniform sampler2D cor : source_color, filter_linear_mipmap;
varying flat vec4 d;
void vertex() { d = INSTANCE_CUSTOM; float i = floor(d.x + .5); UV2 = UV * 2. - 1.; UV = (vec2(mod(i, 4.), floor(i / 4.)) + mix(vec2(.012), vec2(.988), UV)) * .25; }
void fragment() {
	float dist = length(VERTEX); float a = texture(cor, UV).a; float borda = smoothstep(.05, .5, a); vec3 c = d.w > .5 ? vec3(1., .22, .12) : vec3(.38, .72, 1.);
	ALBEDO = c * (borda * .30 + exp(-dot(UV2, UV2) * 3.) * .07) * d.z * smoothstep(.6, 1.6, dist) * smoothstep(d.y * 60. + 14., 8., dist); ALPHA = 1.;
}
