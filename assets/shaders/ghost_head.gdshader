shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, depth_draw_always;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;

uniform vec4 body_tint : source_color = vec4(0.92, 0.94, 0.96, 1.0);
uniform vec3 base_emission : source_color = vec3(0.08, 0.11, 0.16);
uniform float base_emission_energy = 0.14;
uniform float roughness_val = 0.78;
uniform float metallic_val = 0.0;

uniform bool glow_eyes = false;
uniform vec3 eye_color : source_color = vec3(1.0, 0.08, 0.12);
uniform float eye_glow_energy = 4.2;

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;

	vec3 col = tex.rgb * body_tint.rgb;
	vec3 em = base_emission * base_emission_energy;

	// Exact eyeball UV islands in ghost_head_d1.png:
	// Left eyeball center ~(0.115, 0.878), Right eyeball center ~(0.885, 0.878)
	if (glow_eyes) {
		float d_left = distance(UV, vec2(0.115, 0.878));
		float d_right = distance(UV, vec2(0.885, 0.878));
		float d = min(d_left, d_right);

		// Bright inner iris + pupil core, soft eerie bleed into the sclera
		float iris_mask = 1.0 - smoothstep(0.036, 0.062, d);
		float pupil_hot = 1.0 - smoothstep(0.012, 0.034, d);
		float sclera_halo = (1.0 - smoothstep(0.055, 0.092, d)) * 0.28;

		vec3 hot_eye = mix(eye_color, vec3(1.0, 0.88, 0.85), pupil_hot * 0.45);
		col = mix(col, hot_eye, iris_mask);
		em += hot_eye * (iris_mask * eye_glow_energy + sclera_halo * eye_glow_energy * 0.45);
	}

	// Subtle ghostly fresnel rim
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 3.0) * 0.35;
	em += base_emission * rim;

	ALBEDO = col;
	EMISSION = em;
	ALPHA = body_tint.a;
}
