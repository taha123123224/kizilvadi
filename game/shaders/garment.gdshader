shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Kıyafet: orijinal kumaş dokusunu griye çevirip western renk tonuyla boyar (deseni korur)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool has_tex = true;
uniform vec3 tint : source_color = vec3(0.55, 0.4, 0.28);
uniform float roughness_v = 0.85;
uniform float contrast = 1.25;
void fragment() {
	float g = 0.5;
	if (has_tex) {
		vec3 c = texture(albedo_tex, UV).rgb;
		g = dot(c, vec3(0.299, 0.587, 0.114));
	}
	g = clamp((g - 0.5) * contrast + 0.5, 0.0, 1.0);
	ALBEDO = tint * (0.45 + g * 1.1);
	ROUGHNESS = roughness_v;
	SPECULAR = 0.25;
}
