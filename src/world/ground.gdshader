shader_type spatial;
// Tile de chão 2.5D — Síntese 5 (72 ppu) · docs/arte/CONTRATO_TRANSICOES_CHAO_25D.md
//
// Combina:
// 1) Recuo de profundidade (push) para nunca enterrar os pés dos sprites verticais.
// 2) Camadas físicas reais (AGUA 0 < FLORESTA 1 < TRILHA 2 < GRAMA 3 < PEDRA 4) com
//    8 vizinhos codificados em INSTANCE_CUSTOM (W, E, N, S) e COLOR (NW, NE, SW, SE):
//      0.00 = mesma prioridade
//      0.25 = vizinho SUPERIOR mesmo nível (projeta sombra direcional baixo-direita + atenua brilhos)
//      0.35 = paredão ELEVADO (sombra longa 2.5D de pé de paredão NW + oclusão de contato 360°)
//      0.50 = vizinho de TERRA inferior (eu avanço sobre ele c/ máscara guiada pelo material)
//      1.00 = vizinho de ÁGUA (eu avanço c/ barranco úmido 2.5D + parede vertical Sul em 3/4)
// 3) Perspectiva 3/4 (Slynyrd Pixelblog #20): extensão arredondada por distância euclidiana +
//    face frontal Sul mais espessa em barrancos/meios-fios + catch-light alto-esquerda.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D trans_albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D trans_normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D shore_albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D shore_normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float push = 0.8;      // unidades para longe da câmera
uniform float extend = 0.28;   // avanço máximo sobre vizinhos inferiores
uniform int material_kind = 2; // 0=agua, 1=floresta, 2=trilha, 3=grama, 4=pedra
uniform bool has_trans = false;
uniform bool has_shore = false;

varying vec3 wpos;
varying vec2 center;
varying vec4 sides;    // W, E, N, S
varying vec4 corners;  // NW, NE, SW, SE

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center = MODEL_MATRIX[3].xz;
	sides = INSTANCE_CUSTOM;
	corners = COLOR;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz += normalize(v.xyz) * push;
	POSITION = PROJECTION_MATRIX * v;
}

float contour_noise(vec2 p) {
	vec2 q = floor(p * 72.0) / 72.0;
	float w1 = sin(q.x * 5.2 + q.y * 2.1) * 0.5 + 0.5;
	float w2 = cos(q.y * 5.8 - q.x * 2.7) * 0.5 + 0.5;
	float w3 = sin((q.x + q.y) * 9.5) * 0.5 + 0.5;
	return w1 * 0.45 + w2 * 0.35 + w3 * 0.20;
}

vec2 inner_edge_info(vec2 local, vec4 s, vec4 c, float thresh) {
	float d = 9.0;
	float kind = 0.0;
	if (s.x > thresh) {
		float dw = local.x + 0.5;
		if (dw < d) { d = dw; kind = s.x; }
	}
	if (s.y > thresh) {
		float de = 0.5 - local.x;
		if (de < d) { d = de; kind = s.y; }
	}
	if (s.z > thresh) {
		float dn = local.y + 0.5;
		if (dn < d) { d = dn; kind = s.z; }
	}
	if (s.w > thresh) {
		float ds = 0.5 - local.y;
		if (ds < d) { d = ds; kind = s.w; }
	}
	if (c.x > thresh) {
		float dnw = length(local - vec2(-0.5, -0.5));
		if (dnw < d) { d = dnw; kind = c.x; }
	}
	if (c.y > thresh) {
		float dne = length(local - vec2(0.5, -0.5));
		if (dne < d) { d = dne; kind = c.y; }
	}
	if (c.z > thresh) {
		float dsw = length(local - vec2(-0.5, 0.5));
		if (dsw < d) { d = dsw; kind = c.z; }
	}
	if (c.w > thresh) {
		float dse = length(local - vec2(0.5, 0.5));
		if (dse < d) { d = dse; kind = c.w; }
	}
	return vec2(d, kind);
}

float cast_shadow_band(vec2 local, vec4 s, vec4 c, float cn, float lo, float hi, float reach) {
	float d = 9.0;
	bool w_hi = s.x > lo && s.x < hi;
	bool n_hi = s.z > lo && s.z < hi;
	bool nw_hi = c.x > lo && c.x < hi;
	if (w_hi) {
		d = min(d, local.x + 0.5);
	}
	if (n_hi) {
		d = min(d, (local.y + 0.5) * 0.82);
	}
	if (nw_hi) {
		d = min(d, length(local - vec2(-0.5, -0.5)));
	}
	float lim = reach * (0.60 + 0.40 * cn);
	return d < lim ? 1.0 : 0.0;
}

float cast_shadow_from_nw(vec2 local, vec4 s, vec4 c, float cn, float reach) {
	if (material_kind == 0) {
		return cast_shadow_band(local, s, c, cn, 0.5, 1.5, reach);
	}
	return cast_shadow_band(local, s, c, cn, 0.12, 0.30, reach);
}

float cliff_contact_ao(vec2 local, vec4 s, vec4 c, float cn, float reach) {
	float d = 9.0;
	if (s.x > 0.30 && s.x < 0.38) { d = min(d, local.x + 0.5); }
	if (s.y > 0.30 && s.y < 0.38) { d = min(d, 0.5 - local.x); }
	if (s.z > 0.30 && s.z < 0.38) { d = min(d, local.y + 0.5); }
	if (s.w > 0.30 && s.w < 0.38) { d = min(d, 0.5 - local.y); }
	if (c.x > 0.30 && c.x < 0.38) { d = min(d, length(local - vec2(-0.5, -0.5))); }
	if (c.y > 0.30 && c.y < 0.38) { d = min(d, length(local - vec2(0.5, -0.5))); }
	if (c.z > 0.30 && c.z < 0.38) { d = min(d, length(local - vec2(-0.5, 0.5))); }
	if (c.w > 0.30 && c.w < 0.38) { d = min(d, length(local - vec2(0.5, 0.5))); }
	float lim = reach * (0.65 + 0.35 * cn);
	return d < lim ? 1.0 : 0.0;
}

vec3 apply_cast_shadow(vec3 col, float strength) {
	float avg = (col.r + col.g + col.b) / 3.0;
	vec3 muted = mix(col, vec3(avg), 0.16);
	return muted * vec3(strength, strength * 0.98, strength * 1.05);
}

void fragment() {
	vec2 local = wpos.xz - center;
	float cn = contour_noise(wpos.xz);

	if (material_kind == 0) {
		if (max(abs(local.x), abs(local.y)) > 0.5) {
			discard;
		}
		vec2 drift = vec2(floor(TIME * 2.5) / 72.0, 0.0);
		vec2 uv = wpos.xz + drift;
		vec3 col = texture(albedo_tex, uv).rgb;
		vec3 nrm = texture(normal_tex, uv).rgb;

		vec2 shore = inner_edge_info(local, sides, corners, 0.5);
		float d_eff = shore.x + (cn - 0.5) * 0.14;
		if (shore.y > 0.5 && d_eff < 0.36) {
			float shallow = clamp(1.0 - d_eff / 0.36, 0.0, 1.0);
			col = mix(col, vec3(0.435, 0.541, 0.651), shallow * 0.44);
			float foam_wave = sin(TIME * 2.4 + (wpos.x + wpos.z) * 4.0) * 0.024;
			float fd = d_eff + foam_wave;
			if (fd > 0.15 && fd < 0.22 && cn > 0.38) {
				col = vec3(0.659, 0.706, 0.737);
			}
		}
		if (cast_shadow_from_nw(local, sides, corners, cn, 0.24) > 0.5) {
			col = apply_cast_shadow(col, 0.68);
		}
		ALBEDO = col;
		NORMAL_MAP = nrm;
		ROUGHNESS = 0.38;
		SPECULAR = 0.45;
	} else {
		bool west = local.x < -0.5;
		bool east = local.x > 0.5;
		bool north = local.y < -0.5;
		bool south = local.y > 0.5;
		bool outside = west || east || north || south;

		vec2 uv = wpos.xz;
		vec3 base_col = texture(albedo_tex, uv).rgb;
		vec3 base_nrm = texture(normal_tex, uv).rgb;

		bool w_low = sides.x > 0.38;
		bool e_low = sides.y > 0.38;
		bool n_low = sides.z > 0.38;
		bool s_low = sides.w > 0.38;

		float edge_kind = 0.0;
		float edge_ratio = 0.0;
		bool use_trans = false;
		bool is_south_face = false;

		if (outside) {
			if (extend <= 0.0) {
				discard;
			}
			float allowed = 0.0;
			if (west && north) {
				allowed = (corners.x > 0.38 && w_low && n_low) ? corners.x : 0.0;
			} else if (east && north) {
				allowed = (corners.y > 0.38 && e_low && n_low) ? corners.y : 0.0;
			} else if (west && south) {
				allowed = (corners.z > 0.38 && w_low && s_low) ? corners.z : 0.0;
			} else if (east && south) {
				allowed = (corners.w > 0.38 && e_low && s_low) ? corners.w : 0.0;
			} else if (west) {
				allowed = w_low ? sides.x : 0.0;
			} else if (east) {
				allowed = e_low ? sides.y : 0.0;
			} else if (north) {
				allowed = n_low ? sides.z : 0.0;
			} else if (south) {
				allowed = s_low ? sides.w : 0.0;
			}
			if (allowed < 0.38) {
				discard;
			}
			bool is_shore = allowed > 0.75;
			vec2 out_v = max(abs(local) - vec2(0.5), vec2(0.0));
			float d_out = length(out_v);
			float dir_boost = (south && !north) ? (is_shore ? 1.18 : 1.08) : (north ? 0.78 : 0.94);
			float mat_h = dot(base_col, vec3(0.299, 0.587, 0.114));
			float limit = extend * dir_boost;
			if (material_kind == 4 && !is_shore) {
				float stone_mask = clamp((mat_h - 0.25) / 0.38, 0.0, 1.0);
				limit *= (0.28 + 0.36 * cn + 0.52 * stone_mask);
			} else if (material_kind == 3 && !is_shore) {
				vec2 q = floor(wpos.xz * 72.0) / 72.0;
				float tuft = sin(q.x * 26.0 + q.y * 7.0) * 0.5 + 0.5;
				limit *= (0.34 + 0.40 * cn + 0.28 * tuft * (0.4 + mat_h));
			} else {
				limit *= (0.40 + 0.44 * cn + 0.20 * mat_h);
			}
			if (d_out > limit) {
				discard;
			}
			use_trans = true;
			edge_kind = allowed;
			edge_ratio = d_out / max(0.001, limit);
			is_south_face = south && !north;
		} else {
			vec2 info = inner_edge_info(local, sides, corners, 0.38);
			float inner_band = 0.16 + (cn - 0.5) * 0.14;
			if (info.y > 0.38 && info.x < inner_band) {
				use_trans = true;
				edge_kind = info.y;
			}
		}

		vec3 col = base_col;
		vec3 nrm = base_nrm;
		float rough = 0.94;

		if (use_trans) {
			bool is_shore = edge_kind > 0.75;
			if (is_shore && has_shore) {
				col = texture(shore_albedo_tex, uv).rgb;
				nrm = texture(shore_normal_tex, uv).rgb;
				rough = 0.68;
			} else if (material_kind == 4) {
				if (!outside && has_trans) {
					col = texture(trans_albedo_tex, uv).rgb;
					nrm = texture(trans_normal_tex, uv).rgb;
				}
			} else if (material_kind == 3) {
				if (!outside && has_trans) {
					col = mix(base_col, texture(trans_albedo_tex, uv).rgb, 0.45);
				}
			} else if (has_trans) {
				col = texture(trans_albedo_tex, uv).rgb;
				nrm = texture(trans_normal_tex, uv).rgb;
			}

			if (outside) {
				vec2 out_dir = normalize(local + vec2(0.0001));
				float facing_sun = dot(out_dir, vec2(-0.707, -0.707));
				if (edge_ratio > 0.74 && facing_sun > 0.15) {
					col *= 1.15;
				} else if (edge_ratio > 0.58 && (is_south_face || facing_sun < -0.10)) {
					float bevel_dark = is_shore ? 0.74 : 0.82;
					col *= mix(1.0, bevel_dark, clamp((edge_ratio - 0.58) / 0.42, 0.0, 1.0));
					nrm.rg = clamp(nrm.rg + out_dir * 0.18, vec2(0.0), vec2(1.0));
				} else if (edge_ratio > 0.35 && edge_ratio <= 0.58 && is_south_face) {
					col *= 1.08;
				}
			}
		}

		if (!outside) {
			if (cast_shadow_band(local, sides, corners, cn, 0.30, 0.38, 0.40) > 0.5) {
				col = apply_cast_shadow(col, 0.58);
			} else if (cliff_contact_ao(local, sides, corners, cn, 0.15) > 0.5) {
				col = apply_cast_shadow(col, 0.72);
			} else if (cast_shadow_from_nw(local, sides, corners, cn, 0.22) > 0.5) {
				col = apply_cast_shadow(col, 0.74);
			}
		}

		ALBEDO = col;
		NORMAL_MAP = nrm;
		ROUGHNESS = rough;
	}
}
