shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform float band_count = 3.0;
uniform float rim_strength = 0.35;
uniform float saturation = 1.15;

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 base = tex.rgb * albedo_color.rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(luma), base, saturation);
	ROUGHNESS = 0.85;
	METALLIC = 0.0;
	RIM = rim_strength;
	RIM_TINT = 0.6;
}

void light() {
	// Wrapped half-Lambert keeps grazing dusk light off the black floor,
	// then quantizes into cel bands with a shadow floor for readability.
	float wrapped = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	float bands = max(band_count, 1.0);
	float cel = floor(wrapped * bands) / bands;
	cel = mix(cel, wrapped, 0.3);
	cel = max(cel, 0.35);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * cel;
	float spec = pow(clamp(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0, 1.0), 24.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec * 0.15;
}
