shader_type spatial;
// Corpo dos animais: pelagem pintada, relevo e umidade.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float couro = 0.0;
global uniform float wetness;
instance uniform vec4 tom : instance_index(0) = vec4(1.0);
// tom.a: 1 comum; perto de 0 albino; perto de 0.5 malhado
float ruido_(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
vec3 raro(vec3 c, float a, vec2 uv) { float l = dot(c, vec3(.3, .55, .15)); vec3 b = mix(vec3(.80, .74, .66), vec3(l * 2.4), .35); if (a < .25) return b; if (a < .75) return mix(c, b, smoothstep(.50, .56, ruido_(uv * 9.) * .65 + ruido_(uv * 23.) * .35)); return c; }

void fragment() {
	vec4 c = texture(cor, UV);
	vec3 o = texture(orm, UV).rgb;
	float w = wetness * 0.7;
	ALBEDO = raro(c.rgb, tom.a, UV) * tom.rgb * mix(1.0, 0.68, w);
	NORMAL_MAP = texture(nor, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 1.25, couro);
	ROUGHNESS = clamp(o.g * mix(1.0, 0.62, w), 0.12, 1.0);
	SPECULAR = mix(0.22, 0.45, max(couro, w));
	AO = o.r;
	AO_LIGHT_AFFECT = 0.45;
	// brilho rasante dos pelos contra a luz
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	BACKLIGHT = c.rgb * f * 0.35 * o.b * (1.0 - couro);
}
