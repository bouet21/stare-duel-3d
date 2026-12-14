shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D roughness_tex;

uniform bool use_custom_skin = true;
uniform bool hide_old_gloves = true;
uniform int skin_id = 0;
uniform vec3 primary_color : source_color = vec3(0.88, 0.20, 0.56);
uniform vec3 secondary_color : source_color = vec3(0.10, 0.84, 0.94);
uniform vec3 palm_color : source_color = vec3(0.09, 0.10, 0.12);
uniform vec3 sleeve_tint : source_color = vec3(0.14, 0.16, 0.20);

void fragment() {
	vec4 base = texture(albedo_tex, UV);
	float rough = texture(roughness_tex, UV).r;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = clamp(rough, 0.46, 0.90);
	METALLIC = 0.05;

	// Exact UV islands measured from armCcolor.png:
	// - Back of glove + 5 fingers (dorsum): UV.x < 0.38 && UV.y < 0.52
	// - Inner palm + 5 fingers:             UV.x > 0.62 && UV.y < 0.49
	// - Glove wrist cuff:                   UV.y > 0.86
	float back_mask = (1.0 - smoothstep(0.35, 0.39, UV.x)) * (1.0 - smoothstep(0.49, 0.53, UV.y));
	float palm_mask = smoothstep(0.61, 0.65, UV.x) * (1.0 - smoothstep(0.46, 0.50, UV.y));
	float cuff_mask = smoothstep(0.85, 0.89, UV.y);

	float redness = base.r - max(base.g, base.b);
	float is_skin = smoothstep(0.05, 0.14, redness) * (1.0 - smoothstep(0.27, 0.31, UV.y));

	if (hide_old_gloves) {
		// Discard Makarov's ENTIRE original hand, thumb base & fingertips so ONLY the clean dark forearm sleeve remains behind the real 3D CS2 Sport Gloves!
		float old_glove = clamp(back_mask + palm_mask + cuff_mask, 0.0, 1.0);
		if (old_glove > 0.20 || UV.y < 0.54) {
			discard;
		}
		float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		float grain = clamp(0.68 + (luma - 0.04) * 4.8, 0.52, 1.16);
		ALBEDO = mix(base.rgb * 1.12, sleeve_tint * grain, 0.45);
	} else if (!use_custom_skin) {
		ALBEDO = base.rgb;
	} else {

		// Preserve crisp original leather grain, creases & stitch shading
		float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		float grain = clamp(0.68 + (luma - 0.04) * 4.8, 0.52, 1.16);

		// Normalized coordinates inside the back-of-glove UV island (0..1)
		float bx = clamp(UV.x / 0.37, 0.0, 1.0);
		float by = clamp(UV.y / 0.51, 0.0, 1.0);

		float fingertips = 1.0 - smoothstep(0.16, 0.22, by);
		float knuckle_line = smoothstep(0.46, 0.50, by) * (1.0 - smoothstep(0.54, 0.58, by));
		// Fine geometric triangle/mesh micro-pattern (authentic Sport Gloves fabric!)
		float tri_mesh = smoothstep(0.35, 0.65, abs(sin(bx * 52.0 + by * 52.0) * sin(bx * 52.0 - by * 52.0)));

		vec3 back_col = primary_color;
		vec3 p_col = palm_color;
		vec3 cuff_col = secondary_color;

		if (skin_id == 0) {
			// Authentic CS2 Sport Gloves | Vice (matching sport_right_12.png on Darryl!):
			// - Center fingers & central dorsum: Matte Charcoal Black with subtle dark mesh + razor-thin Cyan vertical accents
			// - Outer edges (index & pinky sides) + fingertips: Vibrant Hot Pink with fine triangular mesh + thin Cyan seam
			// - Wrist cuff: Crisp thin Cyan rim + Matte Black strap
			// - Inner palm: Matte Charcoal Black with subtle dark camo
			float dist_center = abs(bx - 0.48);
			float in_black_center = 1.0 - smoothstep(0.21, 0.23, dist_center);
			float cyan_border = smoothstep(0.21, 0.222, dist_center) * (1.0 - smoothstep(0.232, 0.244, dist_center));
			float cyan_finger_bars = (
				(1.0 - smoothstep(0.006, 0.014, abs(bx - 0.40))) +
				(1.0 - smoothstep(0.006, 0.014, abs(bx - 0.56)))
			) * smoothstep(0.22, 0.28, by) * (1.0 - smoothstep(0.72, 0.78, by));

			vec3 charcoal = vec3(0.075, 0.085, 0.105) * (0.88 + tri_mesh * 0.22);
			vec3 hot_pink = primary_color * (0.88 + tri_mesh * 0.20);
			vec3 cyan = secondary_color;

			back_col = mix(hot_pink, charcoal, in_black_center);
			back_col = mix(back_col, hot_pink, fingertips * 0.90);
			back_col = mix(back_col, cyan, clamp(cyan_border * 0.95 + cyan_finger_bars * 0.85 + knuckle_line * in_black_center * 0.40, 0.0, 1.0));
			back_col = mix(back_col, cyan, smoothstep(0.92, 0.96, by));

			float p_camo = smoothstep(0.4, 0.6, sin(UV.x * 34.0 + UV.y * 28.0) * cos(UV.x * 22.0 - UV.y * 36.0));
			p_col = mix(vec3(0.06, 0.068, 0.082), vec3(0.11, 0.125, 0.15), p_camo);
			cuff_col = mix(vec3(0.065, 0.075, 0.095), cyan, smoothstep(0.93, 0.97, UV.y));
		} else if (skin_id == 1) {
			// Sport Gloves | Pandora's Box: Royal Purple outer + Matte Black center + Violet weave
			float dist_center = abs(bx - 0.48);
			float in_black_center = 1.0 - smoothstep(0.22, 0.26, dist_center);
			vec3 purple = primary_color * (0.85 + tri_mesh * 0.25);
			vec3 black_c = vec3(0.06, 0.06, 0.08) * (0.88 + tri_mesh * 0.2);
			back_col = mix(purple, black_c, in_black_center * 0.72);
			back_col = mix(back_col, purple * 1.2, knuckle_line * 0.85);
			p_col = vec3(0.07, 0.07, 0.09);
			cuff_col = primary_color;
		} else if (skin_id == 2) {
			// Specialist | Crimson Kimono: Matte Black with bold Crimson diagonal camo & crimson palm
			float camo = smoothstep(0.35, 0.65, sin(bx * 18.0 + by * 14.0) * 0.5 + 0.5);
			back_col = mix(vec3(0.07, 0.07, 0.085), primary_color, clamp(camo * 0.8 + fingertips * 0.65, 0.0, 1.0));
			p_col = mix(vec3(0.10, 0.06, 0.07), primary_color * 0.85, 0.65);
			cuff_col = primary_color;
		} else if (skin_id == 3) {
			// Driver Gloves | King Snake: Crisp Pearlescent White snakeskin leather
			float scales = smoothstep(0.45, 0.75, sin(bx * 75.0) * cos(by * 75.0) * 0.5 + 0.5);
			back_col = mix(vec3(0.92, 0.93, 0.95), vec3(0.62, 0.64, 0.68), scales * 0.38);
			p_col = vec3(0.76, 0.77, 0.80);
			cuff_col = vec3(0.88, 0.89, 0.92);
		} else {
			// Moto Gloves | Spearmint: Mint Green & White panels with crisp Red racing stripe
			back_col = mix(primary_color, vec3(0.92, 0.95, 0.94), fingertips * 0.75);
			back_col = mix(back_col, secondary_color, knuckle_line * 0.95);
			p_col = vec3(0.11, 0.13, 0.14);
			cuff_col = mix(primary_color, secondary_color, smoothstep(0.90, 0.95, UV.y));
		}

		vec3 final_col = base.rgb;
		float sleeve_mask = clamp(1.0 - back_mask - palm_mask - cuff_mask - is_skin, 0.0, 1.0);
		final_col = mix(final_col, mix(base.rgb * 1.15, sleeve_tint * grain, 0.42), sleeve_mask);
		final_col = mix(final_col, back_col * grain, back_mask * (1.0 - is_skin));
		final_col = mix(final_col, p_col * grain, palm_mask * (1.0 - is_skin));
		final_col = mix(final_col, cuff_col * grain, cuff_mask * (1.0 - is_skin));

		ALBEDO = final_col;
	}
}
