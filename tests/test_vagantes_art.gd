extends TestCase
## Verifica a arte definitiva Síntese 5 dos 4 Vagantes (M/F × Sem Graça/Com Graça):
## 10 animações (51 quadros), camadas modulares substituíveis, ausência de `bones` em runtime
## e seleção correta em `Player.layers_for` / `Player.vagante_anim_action`.

const EXPECTED_ANIMS: Dictionary = {
	"idle_1": {"frames": 4, "loop": true},
	"idle_2": {"frames": 5, "loop": true},
	"idle_3": {"frames": 6, "loop": true},
	"caminhada": {"frames": 6, "loop": true},
	"corrida": {"frames": 6, "loop": true},
	"ataque": {"frames": 5, "loop": false},
	"interacao_npc": {"frames": 5, "loop": true},
	"interacao_coleta": {"frames": 5, "loop": false},
	"defesa": {"frames": 4, "loop": false},
	"esquiva": {"frames": 5, "loop": false},
}


func test_quatro_vagantes_carregam_com_10_animacoes_e_51_quadros() -> void:
	for base: String in ["vagante_m", "vagante_f", "vagante_graca_m", "vagante_graca_f"]:
		var png: String = Player.LAYER_DIR + "corpo/%s.png" % base
		check(SpriteSheet.exists(png), "%s existe" % png)
		eq(SpriteSheet.frame_size(png), Vector2(88, 128), "%s frameSize 88x128" % base)
		var meta: Dictionary = SpriteSheet.read_meta(png)
		eq(int(meta.get("pixelsPerUnit", 0)), 72, "%s ppu=72" % base)
		var frames: SpriteFrames = SpriteSheet.load_frames(png)
		var total: int = 0
		for anim_name: String in EXPECTED_ANIMS:
			var sn := StringName(anim_name)
			check(frames.has_animation(sn), "%s tem %s" % [base, anim_name])
			var spec: Dictionary = EXPECTED_ANIMS[anim_name]
			eq(frames.get_frame_count(sn), int(spec["frames"]), "%s:%s quadros" % [base, anim_name])
			eq(frames.get_animation_loop(sn), bool(spec["loop"]), "%s:%s loop" % [base, anim_name])
			total += frames.get_frame_count(sn)
		eq(total, 51, "%s soma 51 quadros" % base)


func test_camadas_modulares_compoem_armadura_substituivel_nos_dois_sexos() -> void:
	for sex: String in ["m", "f"]:
		# Mix-and-match: torso Academia + braços Trincheira + calças base + botas Academia + cajado
		var paths: Array = Player.vagante_modular_layers(
			GameClasses.Id.VAGANTE, sex, "cajado",
			{"cabeca": "trincheira", "torso": "academia", "bracos": "trincheira", "calcas": "base", "sapatos": "academia"},
		)
		check(paths.size() >= 6, "mix %s retorna slots separados" % sex)
		for p: String in paths:
			check(SpriteSheet.exists(p), "slot modular existe: %s" % p)
		var comp: Dictionary = SpriteSheet.compose_layers(paths)
		var frames: SpriteFrames = comp["frames"]
		check(frames.has_animation(&"idle_1"), "composição %s tem idle_1" % sex)
		check(frames.has_animation(&"ataque"), "composição %s tem ataque" % sex)
		check(frames.has_animation(&"esquiva"), "composição %s tem esquiva" % sex)
		check(comp["normal"] != null, "mix %s tem normal map composto" % sex)
		check(paths.any(func(p: String) -> bool: return p.ends_with("arma_cajado_baixo.png")),
			"mix %s com bracos_trincheira + cajado usa empunhadura baixa" % sex)
		# Inverso: bracos_academia + porrete usa empunhadura alta
		var high_club: Array = Player.vagante_modular_layers(
			GameClasses.Id.VAGANTE_GRACA, sex, "porrete",
			{"cabeca": "academia", "torso": "academia", "bracos": "academia", "calcas": "academia", "sapatos": "academia"},
		)
		check(high_club.any(func(p: String) -> bool: return p.ends_with("arma_porrete_alto.png")),
			"mix %s com bracos_academia + porrete usa empunhadura alta" % sex)
		for p: String in high_club:
			check(SpriteSheet.exists(p), "slot empunhadura alta existe: %s" % p)
		# Sem arma (desarmado): não inclui arma_* nem fx_* da arma, e mantém normal map compatível
		var unarmed: Array = Player.vagante_modular_layers(GameClasses.Id.VAGANTE, sex, "", {})
		for p: String in unarmed:
			check(not p.contains("arma_"), "desarmado %s sem camada de arma: %s" % [sex, p])
			check(not p.contains("fx_"), "desarmado %s sem fx de arma: %s" % [sex, p])
		var comp_u: Dictionary = SpriteSheet.compose_layers(unarmed)
		check(comp_u["normal"] != null, "desarmado %s tem normal map composto" % sex)
		eq((comp_u["normal"] as Texture2D).get_size(), (comp_u["texture"] as Texture2D).get_size(), "desarmado %s normal == albedo" % sex)


func test_normal_maps_dos_vagantes_batem_exatamente_com_albedo() -> void:
	for base: String in ["vagante_m", "vagante_f", "vagante_graca_m", "vagante_graca_f"]:
		var png: String = Player.LAYER_DIR + "corpo/%s.png" % base
		var nrm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(nrm), "%s_n.png existe" % base)
		var a_tex: Texture2D = load(png)
		var n_tex: Texture2D = load(nrm)
		eq(n_tex.get_size(), a_tex.get_size(), "%s normal tem mesmo tamanho que albedo" % base)
		var a_img: Image = a_tex.get_image()
		var n_img: Image = n_tex.get_image()
		var checked: int = 0
		for y: int in range(0, 128, 4):
			for x: int in range(0, 88, 4):
				if a_img.get_pixel(x, y).a > 0.5:
					var nc: Color = n_img.get_pixel(x, y)
					check(nc.a > 0.5 and nc.b > 0.6, "%s normal Z válido em (%d,%d): %s" % [base, x, y, str(nc)])
					checked += 1
		check(checked > 20, "%s verificou %d pixels de normal map" % [base, checked])
		# Verifica convenção OpenGL (+Y para cima): topo da cabeça tem G > 0.52 (normal aponta para cima)
		var top_found: bool = false
		for y: int in range(6, 20):
			for x: int in range(34, 52):
				if a_img.get_pixel(x, y).a > 0.5:
					var nc_top: Color = n_img.get_pixel(x, y)
					check(nc_top.g > 0.52, "%s normal topo cabeça OpenGL (+Y up) em (%d,%d): G=%.2f" % [base, x, y, nc_top.g])
					top_found = true
					break
			if top_found:
				break
		check(top_found, "%s encontrou topo da cabeça no quadro 0" % base)


func test_nenhum_quadro_dos_vagantes_corta_na_borda_88x128() -> void:
	var paths: Array[String] = []
	for base: String in ["vagante_m", "vagante_f", "vagante_graca_m", "vagante_graca_f"]:
		paths.append(Player.LAYER_DIR + "corpo/%s.png" % base)
	for sex: String in ["m", "f"]:
		var dir := DirAccess.open(Player.VAGANTE_MOD_DIR + sex)
		check(dir != null, "pasta modular %s existe" % sex)
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while fname != "":
			if fname.ends_with(".png") and not fname.ends_with("_n.png"):
				paths.append(Player.VAGANTE_MOD_DIR + "%s/%s" % [sex, fname])
			fname = dir.get_next()
		dir.list_dir_end()
	check(paths.size() >= 46, "valida 4 sheets compostas + 42 camadas modulares (%d)" % paths.size())
	for png: String in paths:
		var img: Image = (load(png) as Texture2D).get_image()
		var meta: Dictionary = SpriteSheet.read_meta(png)
		var f_list: Array = meta.get("frames", [])
		check(f_list.size() >= 51, "%s declara pelo menos 51 quadros no JSON (%dq)" % [png.get_file(), f_list.size()])
		var clipped: int = 0
		for fd: Dictionary in f_list:
			var x0: int = int(fd["x"])
			var y0: int = int(fd["y"])
			var fw: int = int(fd["w"])
			var fh: int = int(fd["h"])
			var touches: bool = false
			for y: int in fh:
				if img.get_pixel(x0, y0 + y).a > 0.5 or img.get_pixel(x0 + fw - 1, y0 + y).a > 0.5:
					touches = true
					break
			if not touches:
				for x: int in fw:
					if img.get_pixel(x0 + x, y0).a > 0.5 or img.get_pixel(x0 + x, y0 + fh - 1).a > 0.5:
						touches = true
						break
			if touches:
				clipped += 1
		eq(clipped, 0, "%s nenhum dos %d quadros encosta na borda 88x128" % [png.get_file(), f_list.size()])


func test_layers_for_usa_sheet_composta_no_kit_inicial() -> void:
	eq(Player.layers_for(GameClasses.Id.VAGANTE, "m", "porrete"), [Player.LAYER_DIR + "corpo/vagante_m.png"])
	eq(Player.layers_for(GameClasses.Id.VAGANTE, "f", "porrete"), [Player.LAYER_DIR + "corpo/vagante_f.png"])
	eq(Player.layers_for(GameClasses.Id.VAGANTE_GRACA, "m", "cajado"), [Player.LAYER_DIR + "corpo/vagante_graca_m.png"])
	eq(Player.layers_for(GameClasses.Id.VAGANTE_GRACA, "f", "cajado_carvalho"), [Player.LAYER_DIR + "corpo/vagante_graca_f.png"])


func test_nenhuma_camada_bones_exportada_para_assets() -> void:
	for sex: String in ["m", "f"]:
		var dir := DirAccess.open(Player.VAGANTE_MOD_DIR + sex)
		check(dir != null, "pasta modular %s existe" % sex)
		dir.list_dir_begin()
		var fname: String = dir.get_next()
		while fname != "":
			check(not fname.contains("bones"), "bones não deve existir em assets: %s" % fname)
			fname = dir.get_next()
		dir.list_dir_end()


func test_selecao_das_10_animacoes_do_vagante() -> void:
	var frames: SpriteFrames = SpriteSheet.load_frames(Player.SHEET)
	# Os 4 Vagantes possuem 6 ações completas em 8 direções (`idle_1`, `andar`, `corrida`, `ataque`, `defesa`, `esquiva`)
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_1", Dir8.S), &"idle_1_s")
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_2", Dir8.SL), &"idle_2")
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_3", Dir8.SL), &"idle_3")
	# Ao parar olhando para N, mantém `idle_1_n` (não vira de frente no ciclo idle_2/idle_3!)
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_2", Dir8.N), &"idle_1_n")
	eq(Player.vagante_anim_action(frames, true, false, &"", &"idle_1", Dir8.S), &"andar_s")
	eq(Player.vagante_anim_action(frames, true, true, &"", &"idle_1", Dir8.S), &"corrida_s")
	eq(Player.vagante_anim_action(frames, false, false, &"ataque", &"idle_1", Dir8.S), &"ataque_s")
	eq(Player.vagante_anim_action(frames, false, false, &"interacao_npc", &"idle_1", Dir8.S), &"interacao_npc")
	eq(Player.vagante_anim_action(frames, false, false, &"interacao_coleta", &"idle_1", Dir8.S), &"interacao_coleta")
	eq(Player.vagante_anim_action(frames, false, false, &"defesa", &"idle_1", Dir8.S), &"defesa_s")
	eq(Player.vagante_anim_action(frames, true, true, &"esquiva", &"idle_1", Dir8.S), &"esquiva_s")
	# Fallback para sheet sem tags direcionais (composição modular de 51q) segue usando tags 1-dir
	var mod_paths: Array = Player.vagante_modular_layers(GameClasses.Id.VAGANTE, "f", "", {})
	var mod_frames: SpriteFrames = SpriteSheet.compose_layers(mod_paths)["frames"]
	eq(Player.vagante_anim_action(mod_frames, true, false, &"", &"idle_1", Dir8.S), &"caminhada")
	eq(Player.vagante_anim_action(mod_frames, true, true, &"", &"idle_1", Dir8.S), &"corrida")


func test_quatro_vagantes_acoes_8_direcoes_completas() -> void:
	var dir_actions: Dictionary = {
		"idle_1": {"frames": 4, "loop": true},
		"andar": {"frames": 6, "loop": true},
		"corrida": {"frames": 6, "loop": true},
		"ataque": {"frames": 5, "loop": false},
		"defesa": {"frames": 4, "loop": false},
		"esquiva": {"frames": 5, "loop": false},
	}
	for base: String in ["vagante_m", "vagante_f", "vagante_graca_m", "vagante_graca_f"]:
		var png: String = Player.LAYER_DIR + "corpo/%s.png" % base
		var nrm: String = SpriteSheet.normal_map_path(png)
		var meta: Dictionary = SpriteSheet.read_meta(png)
		var f_list: Array = meta.get("frames", [])
		eq(f_list.size(), 291, "%s tem 51 + 240 = 291 quadros (atlas 2D)" % base)
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(a_img.get_size(), Vector2i(int(meta["size"]["w"]), int(meta["size"]["h"])), "%s tamanho bate com JSON" % base)
		eq(n_img.get_size(), a_img.get_size(), "%s_n tem exatamente o mesmo tamanho que %s" % [base, base])
		var frames: SpriteFrames = SpriteSheet.load_frames(png)
		for act_name: String in dir_actions:
			check(DirAnim.has_eight_directions(frames, act_name), "%s cumpre DirAnim.has_eight_directions('%s')" % [base, act_name])
			var spec: Dictionary = dir_actions[act_name]
			for dir_id: int in range(Dir8.NAMES.size()):
				var tag := StringName("%s_%s" % [act_name, Dir8.name_of(dir_id)])
				check(frames.has_animation(tag), "%s tem %s" % [base, tag])
				eq(frames.get_frame_count(tag), int(spec["frames"]), "%s:%s quadros" % [base, tag])
				eq(frames.get_animation_loop(tag), bool(spec["loop"]), "%s:%s loop" % [base, tag])
		# Confirma seleção em `Player.vagante_anim_action` nas 8 direções para todas as 6 ações
		for dir_id: int in range(Dir8.NAMES.size()):
			var dn: String = Dir8.name_of(dir_id)
			eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_1", dir_id), StringName("idle_1_" + dn))
			eq(Player.vagante_anim_action(frames, true, false, &"", &"idle_1", dir_id), StringName("andar_" + dn))
			eq(Player.vagante_anim_action(frames, true, true, &"", &"idle_1", dir_id), StringName("corrida_" + dn))
			eq(Player.vagante_anim_action(frames, false, false, &"ataque", &"idle_1", dir_id), StringName("ataque_" + dn))
			eq(Player.vagante_anim_action(frames, false, false, &"defesa", &"idle_1", dir_id), StringName("defesa_" + dn))
			eq(Player.vagante_anim_action(frames, true, true, &"esquiva", &"idle_1", dir_id), StringName("esquiva_" + dn))
		# Confirma normal map volumétrico válido em amostras espalhadas pelo atlas 2D (quadros 51, 100, 150, 200, 250)
		for fi: int in [51, 100, 150, 200, 250]:
			var fd: Dictionary = f_list[fi]
			var x0: int = int(fd["x"])
			var y0: int = int(fd["y"])
			var checked: int = 0
			for y: int in range(8, 120, 6):
				for x: int in range(16, 72, 6):
					if a_img.get_pixel(x0 + x, y0 + y).a > 0.5:
						var nc: Color = n_img.get_pixel(x0 + x, y0 + y)
						check(nc.a > 0.5 and nc.b > 0.6, "%s_n q%d normal Z válido" % [base, fi])
						checked += 1
			check(checked > 10, "%s_n q%d validou %d amostras" % [base, fi, checked])


func test_cinco_classes_evoluidas_sintese_5_completas() -> void:
	var cls_map: Dictionary = {
		"guerreiro": GameClasses.Id.GUERREIRO,
		"arqueiro": GameClasses.Id.ARQUEIRO,
		"mago": GameClasses.Id.MAGO,
		"curador": GameClasses.Id.CURADOR,
		"invocador": GameClasses.Id.INVOCADOR,
	}
	for cls_name: String in cls_map:
		var cid: int = int(cls_map[cls_name])
		for sex: String in ["m", "f"]:
			var base: String = "%s_%s" % [cls_name, sex]
			var png: String = Player.LAYER_DIR + "corpo/%s.png" % base
			var nrm: String = SpriteSheet.normal_map_path(png)
			check(SpriteSheet.exists(png) and SpriteSheet.exists(nrm), "%s tem PNG e _n.png" % base)
			eq(SpriteSheet.frame_size(png), Vector2(88, 128), "%s frameSize 88x128" % base)
			var meta: Dictionary = SpriteSheet.read_meta(png)
			eq(int(meta.get("pixelsPerUnit", 0)), 72, "%s ppu=72" % base)
			var f_list: Array = meta.get("frames", [])
			eq(f_list.size(), 291, "%s tem 291 quadros (51 + 240)" % base)
			var a_img: Image = (load(png) as Texture2D).get_image()
			var n_img: Image = (load(nrm) as Texture2D).get_image()
			eq(n_img.get_size(), a_img.get_size(), "%s_n == %s tamanho" % [base, base])
			# Verifica 0 cortes de borda em amostras de todas as 6 ações e direções + normal Z válido
			for fi: int in [0, 51, 99, 150, 200, 250]:
				var fd: Dictionary = f_list[fi]
				var x0: int = int(fd["x"])
				var y0: int = int(fd["y"])
				var clipped: bool = false
				for y: int in 128:
					if a_img.get_pixel(x0, y0 + y).a > 0.5 or a_img.get_pixel(x0 + 87, y0 + y).a > 0.5:
						clipped = true
						break
				if not clipped:
					for x: int in 88:
						if a_img.get_pixel(x0 + x, y0).a > 0.5 or a_img.get_pixel(x0 + x, y0 + 127).a > 0.5:
							clipped = true
							break
				check(not clipped, "%s q%d sem corte de borda 88x128" % [base, fi])
				var valid_n: int = 0
				for y: int in range(8, 120, 8):
					for x: int in range(16, 72, 8):
						if a_img.get_pixel(x0 + x, y0 + y).a > 0.5:
							var nc: Color = n_img.get_pixel(x0 + x, y0 + y)
							check(nc.a > 0.5 and nc.b > 0.6, "%s_n q%d Z válido" % [base, fi])
							valid_n += 1
				check(valid_n > 5, "%s_n q%d validou %d amostras" % [base, fi, valid_n])
			var frames: SpriteFrames = SpriteSheet.load_frames(png)
			for act_name: String in ["idle_1", "andar", "corrida", "ataque", "defesa", "esquiva"]:
				check(DirAnim.has_eight_directions(frames, act_name), "%s cumpre Dir8 em '%s'" % [base, act_name])
			eq(Player.layers_for(cid, sex, "espada_ferro"), [png], "Player.layers_for(%s) usa sheet Síntese 5 direta" % base)


func test_todas_skills_jogaveis_tem_icone() -> void:
	for id: String in Skills.DEFS:
		check(Skills.icon(id) != null, "ícone de skill existe via Skills.icon(): %s" % id)


func test_normal_maps_de_cenario_e_marcas_sao_volumetricos() -> void:
	for rel: String in [
		"cenario/capim.png", "cenario/flores.png",
		"props/marca_carroca.png", "props/marca_cerca_espinho.png",
		"props/marca_cratera.png", "props/marca_estaca.png",
		"props/marca_estandarte.png", "props/marca_pinheiro_gigante.png",
		"props/marca_torre_vigia.png",
	]:
		var png: String = "res://assets/art/" + rel
		var nrm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(nrm), "normal map existe: %s" % nrm)
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(n_img.get_size(), a_img.get_size(), "%s normal tem mesmo tamanho que albedo" % rel)
		var non_flat: int = 0
		for y: int in range(0, a_img.get_height(), 2):
			for x: int in range(0, a_img.get_width(), 2):
				if a_img.get_pixel(x, y).a > 0.5:
					var c: Color = n_img.get_pixel(x, y)
					if absf(c.r - 0.5) > 0.03 or absf(c.g - 0.5) > 0.03:
						non_flat += 1
		check(non_flat > 5, "%s normal map tem volume (%d amostras não-chapadas)" % [rel, non_flat])


func test_vagante_ordem_de_camadas_por_direcao_e_tags_direcionais() -> void:
	var mix: Dictionary = {"cabeca": "trincheira", "torso": "academia", "bracos": "trincheira", "calcas": "base", "sapatos": "academia"}
	var layers_s: Array = Player.vagante_modular_layers(GameClasses.Id.VAGANTE, "m", "cajado", mix, Dir8.S)
	var layers_l: Array = Player.vagante_modular_layers(GameClasses.Id.VAGANTE, "m", "cajado", mix, Dir8.L)
	var layers_n: Array = Player.vagante_modular_layers(GameClasses.Id.VAGANTE, "m", "cajado", mix, Dir8.N)
	var idx_s_arma: int = layers_s.find_custom(func(p: String) -> bool: return p.contains("arma_"))
	var idx_s_torso: int = layers_s.find_custom(func(p: String) -> bool: return p.contains("torso_"))
	var idx_l_arma: int = layers_l.find_custom(func(p: String) -> bool: return p.contains("arma_"))
	var idx_l_cab: int = layers_l.find_custom(func(p: String) -> bool: return p.contains("cabeca_"))
	var idx_n_arma: int = layers_n.find_custom(func(p: String) -> bool: return p.contains("arma_"))
	var idx_n_calca: int = layers_n.find_custom(func(p: String) -> bool: return p.contains("calcas_"))
	check(idx_s_arma >= 0 and idx_s_arma < idx_s_torso, "Dir8.S: arma atrás do torso")
	check(idx_l_arma > idx_l_cab, "Dir8.L: arma na frente de torso/cabeça")
	eq(idx_n_arma, 0, "Dir8.N: arma é a primeira camada (atrás do corpo)")
	check(idx_n_arma < idx_n_calca, "Dir8.N: arma atrás das calças")
	# Tags direcionais têm precedência sobre 1-dir quando presentes na SpriteFrames
	var sf := SpriteFrames.new()
	sf.add_animation(&"idle_1")
	sf.add_animation(&"caminhada")
	sf.add_animation(&"caminhada_l")
	sf.add_animation(&"andar_n")
	eq(Player.vagante_anim_action(sf, true, false, &"", &"idle_1", Dir8.L), &"caminhada_l")
	eq(Player.vagante_anim_action(sf, true, false, &"", &"idle_1", Dir8.N), &"andar_n")
	eq(Player.vagante_anim_action(sf, true, false, &"", &"idle_1", Dir8.S), &"caminhada")


func test_loot_fx_jsons_seguem_contrato_paprika() -> void:
	for png: String in [
		LootFx.FX_POEIRA, LootFx.FX_BRILHO, LootFx.FX_BRILHO_NOTAVEL,
		LootFx.FX_BRILHO_RARO, LootFx.FX_COLETA, LootFx.FX_COLETA_OURO,
		LootFx.FX_MARCADOR,
	]:
		var meta: Dictionary = SpriteSheet.read_meta(png)
		check(meta.get("frameSize") is Dictionary and int((meta["frameSize"] as Dictionary).get("w", 0)) > 0, "%s frameSize é objeto {w,h}" % png.get_file())
		check(meta.get("pivot") is Dictionary, "%s tem pivot {x,y}" % png.get_file())
		check(meta.get("frames") is Array and (meta["frames"] as Array).size() >= 1, "%s tem frames[]" % png.get_file())
		check(meta.get("tags") is Array and (meta["tags"] as Array).size() >= 1, "%s tem tags[]" % png.get_file())
		var sf: SpriteFrames = SpriteSheet.load_frames(png)
		check(sf.get_animation_names().size() >= 1, "%s carrega via SpriteSheet.load_frames()" % png.get_file())
		var durs: Array[int] = LootFx.sheet_durations(png, [100])
		eq(durs.size(), (meta["frames"] as Array).size(), "%s LootFx.sheet_durations bate com frames[]" % png.get_file())


func test_lobo_e_cobra_sem_corte_de_borda_e_com_normal_map() -> void:
	for png: String in [
		"res://assets/art/monstros/lobo.png",
		"res://assets/art/animais/cobra.png",
	]:
		check(SpriteSheet.exists(png), "%s existe" % png)
		var nrm: String = SpriteSheet.normal_map_path(png)
		check(SpriteSheet.exists(nrm), "%s_n.png existe" % png.get_file())
		var a_img: Image = (load(png) as Texture2D).get_image()
		var n_img: Image = (load(nrm) as Texture2D).get_image()
		eq(n_img.get_size(), a_img.get_size(), "%s normal == albedo" % png.get_file())
		var meta: Dictionary = SpriteSheet.read_meta(png)
		var clipped: int = 0
		for fd: Dictionary in meta.get("frames", []):
			var x0: int = int(fd["x"])
			var y0: int = int(fd["y"])
			var fw: int = int(fd["w"])
			var fh: int = int(fd["h"])
			var touches: bool = false
			for y: int in fh:
				if a_img.get_pixel(x0, y0 + y).a > 0.5 or a_img.get_pixel(x0 + fw - 1, y0 + y).a > 0.5:
					touches = true
					break
			if not touches:
				for x: int in fw:
					if a_img.get_pixel(x0 + x, y0).a > 0.5 or a_img.get_pixel(x0 + x, y0 + fh - 1).a > 0.5:
						touches = true
						break
			if touches:
				clipped += 1
		eq(clipped, 0, "%s nenhum quadro encosta nas bordas" % png.get_file())


func test_todos_npcs_de_data_tem_spritesheet_normal_e_json() -> void:
	var dir := DirAccess.open("res://data/npcs")
	check(dir != null, "pasta data/npcs existe")
	var checked: int = 0
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if fname.ends_with(".json") and fname not in ["lugares.json", "reputacao.json"]:
			var raw: String = FileAccess.get_file_as_string("res://data/npcs/" + fname)
			var parsed: Variant = JSON.parse_string(raw)
			check(parsed is Dictionary, "data/npcs/%s é JSON válido" % fname)
			var sheet_id: String = str((parsed as Dictionary).get("sheet", ""))
			check(not sheet_id.is_empty(), "data/npcs/%s declara sheet" % fname)
			var png: String = "res://assets/art/personagens/%s.png" % sheet_id
			var nrm: String = SpriteSheet.normal_map_path(png)
			var js: String = png.trim_suffix(".png") + ".json"
			check(SpriteSheet.exists(png), "NPC %s tem PNG: %s" % [fname, png])
			check(SpriteSheet.exists(nrm), "NPC %s tem normal map: %s" % [fname, nrm])
			check(FileAccess.file_exists(js), "NPC %s tem JSON: %s" % [fname, js])
			eq(SpriteSheet.frame_size(png), Vector2(88, 128), "NPC %s Síntese 5 88x128" % sheet_id)
			var sf: SpriteFrames = SpriteSheet.load_frames(png)
			check(DirAnim.has_eight_directions(sf, "parado"), "NPC %s tem parado_* em 8 direções" % sheet_id)
			check(DirAnim.has_eight_directions(sf, "andar"), "NPC %s tem andar_* em 8 direções" % sheet_id)
			check(sf.has_animation(&"interacao_npc"), "NPC %s tem interacao_npc" % sheet_id)
			checked += 1
		fname = dir.get_next()
	dir.list_dir_end()
	check(checked >= 13, "validou todos os NPCs declarados em data/npcs (%d)" % checked)
	# Mestre de Classes é estático (1 quadro, 88×128, 72 ppu) com normal map volumétrico OpenGL (+Y up)
	var mestre_png: String = "res://assets/art/personagens/mestre_de_classes.png"
	var mestre_nrm: String = SpriteSheet.normal_map_path(mestre_png)
	check(SpriteSheet.exists(mestre_png) and SpriteSheet.exists(mestre_nrm), "mestre_de_classes tem PNG e _n.png")
	eq(SpriteSheet.frame_size(mestre_png), Vector2(88, 128), "mestre_de_classes 88x128")
	eq((SpriteSheet.read_meta(mestre_png).get("frames", []) as Array).size(), 1, "mestre_de_classes estático tem 1 quadro")
	# Verifica volumetria OpenGL (+Y up) e ligação real no SpriteSheet (`material_override` com `normal_tex`) nos 14 NPCs
	var npc_pngs: Array[String] = [mestre_png]
	for k: String in Villager.KINDS:
		var sheet_name: String = str(Villager.KINDS[k][0])
		var p: String = "res://assets/art/personagens/%s.png" % sheet_name
		if p not in npc_pngs:
			npc_pngs.append(p)
	check(npc_pngs.size() >= 14, "valida volumetria e shader de luz nos 14 NPCs (%d)" % npc_pngs.size())
	for np: String in npc_pngs:
		var nn: String = SpriteSheet.normal_map_path(np)
		var a_im: Image = (load(np) as Texture2D).get_image()
		var n_im: Image = (load(nn) as Texture2D).get_image()
		eq(n_im.get_size(), a_im.get_size(), "%s normal == albedo" % np.get_file())
		var non_flat: int = 0
		var valid_z: int = 0
		for y: int in range(6, 122, 4):
			for x: int in range(12, 76, 4):
				if a_im.get_pixel(x, y).a > 0.5:
					var nc: Color = n_im.get_pixel(x, y)
					check(nc.a > 0.5 and nc.b > 0.6, "%s normal Z válido em (%d,%d)" % [np.get_file(), x, y])
					if absf(nc.r - 0.5) > 0.04 or absf(nc.g - 0.5) > 0.04:
						non_flat += 1
					valid_z += 1
		check(valid_z > 15 and non_flat > 10, "%s normal map volumétrico (%d/%d amostras não-chapadas)" % [np.get_file(), non_flat, valid_z])
		var sp: SpriteBase3D = SpriteSheet.make_billboard(np) if np == mestre_png else SpriteSheet.make_animated(np)
		var mat: ShaderMaterial = sp.material_override as ShaderMaterial
		check(mat != null and mat.get_shader_parameter(&"normal_tex") != null, "%s ligado em runtime com sprite_lit.gdshader + normal_tex" % np.get_file())
		sp.free()
