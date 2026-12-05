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
		var clipped: int = 0
		for fi: int in 51:
			var x0: int = fi * 88
			var touches: bool = false
			for y: int in 128:
				if img.get_pixel(x0, y).a > 0.5 or img.get_pixel(x0 + 87, y).a > 0.5:
					touches = true
					break
			if not touches:
				for x: int in 88:
					if img.get_pixel(x0 + x, 0).a > 0.5 or img.get_pixel(x0 + x, 127).a > 0.5:
						touches = true
						break
			if touches:
				clipped += 1
		eq(clipped, 0, "%s nenhum dos 51 quadros encosta na borda 88x128" % png.get_file())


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
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_1"), &"idle_1")
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_2"), &"idle_2")
	eq(Player.vagante_anim_action(frames, false, false, &"", &"idle_3"), &"idle_3")
	eq(Player.vagante_anim_action(frames, true, false), &"caminhada")
	eq(Player.vagante_anim_action(frames, true, true), &"corrida")
	eq(Player.vagante_anim_action(frames, false, false, &"ataque"), &"ataque")
	eq(Player.vagante_anim_action(frames, false, false, &"interacao_npc"), &"interacao_npc")
	eq(Player.vagante_anim_action(frames, false, false, &"interacao_coleta"), &"interacao_coleta")
	eq(Player.vagante_anim_action(frames, false, false, &"defesa"), &"defesa")
	eq(Player.vagante_anim_action(frames, true, true, &"esquiva"), &"esquiva")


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
