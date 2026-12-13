shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color;
uniform sampler2D normal_tex : hint_normal;
uniform sampler2D mr_tex;
uniform sampler2D emissive_tex : source_color;

uniform bool has_emissive = false;
uniform bool is_attachment = false;
uniform bool printstream_mode = true;

void fragment() {
	vec4 base = texture(albedo_tex, UV);
	vec4 mr = texture(mr_tex, UV);
	NORMAL_MAP = texture(normal_tex, UV).rgb;

	if (printstream_mode) {
		float luma = dot(base.rgb, vec3(0.299, 0.587, 0.114));
		// Pearlescent Printstream iridescent sheen (subtle pink <-> cyan shift at grazing angles!)
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
		vec3 irid = mix(vec3(0.98, 0.84, 0.96), vec3(0.80, 0.98, 0.98), clamp(UV.x * 1.3 + UV.y * 0.5, 0.0, 1.0));
		vec3 pearl_white = mix(vec3(0.95, 0.96, 0.98), irid, fresnel * 0.55);
		vec3 jet_black = vec3(0.032, 0.035, 0.042);

		float white_mask = 0.0;
		if (!is_attachment) {
			// Makarov_main_Base_Color.png exact UV layout:
			// Bottom-center island (UV.x: 0.36..0.75, UV.y: 0.64..1.0) is the textured black grip!
			// Left-upper dark rectangle (UV.x: 0.07..0.18, UV.y: 0.20..0.50) is dark grip/mag part.
			bool in_grip_uv = (UV.x > 0.36 && UV.x < 0.76 && UV.y > 0.64);
			// In linear space, original grey slide is ~0.10..0.28 while black grip/sights are < 0.035!
			white_mask = in_grip_uv ? 0.0 : smoothstep(0.032, 0.075, luma);

			// Add subtle crisp black Printstream graphic accents along slide side UV
			float micro_stripe = step(0.96, sin(UV.y * 140.0)) * step(0.18, UV.x) * step(UV.x, 0.24);
			pearl_white = mix(pearl_white, jet_black, micro_stripe * 0.85);
		} else {
			// makarov_attachments_Base_Color.png exact UV layout:
			// Left side (UV.x < 0.68 && UV.y > 0.14) is the ENTIRE cylindrical Suppressor!
			// Top-right & bottom-right are rail mount, red-dot housing & suppressor muzzle cap (keep matte black!)
			float in_suppressor_tube = (1.0 - smoothstep(0.57, 0.62, UV.x)) * smoothstep(0.12, 0.16, UV.y);
			// Preserve crisp black engraved text/seam lines on the white suppressor!
			float text_contrast = smoothstep(0.02, 0.12, luma);
			white_mask = in_suppressor_tube;
			pearl_white = mix(pearl_white, jet_black, text_contrast * 0.75);
		}

		ALBEDO = mix(jet_black, pearl_white, white_mask);
		METALLIC = mix(0.18, 0.24, white_mask);
		ROUGHNESS = mix(0.56, 0.18, white_mask);
		CLEARCOAT = white_mask * 0.92;
		CLEARCOAT_ROUGHNESS = 0.12;
	} else {
		ALBEDO = base.rgb;
		METALLIC = clamp(mr.r, 0.15, 0.92);
		ROUGHNESS = clamp(mr.g, 0.22, 0.88);
	}

	if (has_emissive) {
		EMISSION = texture(emissive_tex, UV).rgb * 2.4;
	}
}
