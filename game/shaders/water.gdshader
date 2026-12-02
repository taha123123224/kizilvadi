shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_always;
// Akan nehir suyu: derinliğe göre renk, kırılma, köpük, akış yönünde kayan normaller.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.28, 0.33, 0.24);
uniform vec3 deep_color : source_color = vec3(0.06, 0.12, 0.13);
uniform float flow_speed = 0.55;
uniform float rain = 0.0;

void fragment() {
	vec2 uv = UV;           // UV.y akış yönünde metre
	vec2 f1 = vec2(uv.x * 0.25, uv.y * 0.12 - TIME * flow_speed * 0.12);
	vec2 f2 = vec2(uv.x * 0.31 + 0.4, uv.y * 0.2 - TIME * flow_speed * 0.2);
	vec3 n = mix(texture(normal_a, f1).rgb, texture(normal_b, f2).rgb, 0.5);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.6 + rain * 0.6;

	float depth_raw = texture(depth_tex, SCREEN_UV).r;
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	vec4 view = INV_PROJECTION_MATRIX * ndc;
	view.xyz /= view.w;
	float water_depth = clamp(-view.z + VERTEX.z, 0.0, 10.0);

	vec2 refr = SCREEN_UV + (n.xy - 0.5) * 0.025 * clamp(water_depth, 0.0, 1.0);
	vec3 bg = textureLod(screen_tex, refr, 0.0).rgb;
	float t = 1.0 - exp(-water_depth * 0.9);
	vec3 col = mix(bg * shallow_color * 2.2, deep_color, t);
	float foam = smoothstep(0.35, 0.0, water_depth) * 0.35;
	ALBEDO = col + foam;
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = 1.0;
}
