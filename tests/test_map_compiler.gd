extends TestCase
## Compilador de mapa (ADR 0003): mapas pequenos montados no teste, válidos e inválidos.

const DIR: String = "user://test_mapa"

const GRAMA := Color("74a84a")
const FLORESTA := Color("3e6630")
const PEDRA := Color("b8b4a8")
const AGUA := Color("4a86c8")
const CASA := Color("b04a36")
const CARVALHO := Color("2e5a2a")

var chao: Image
var objetos: Image
var altura: Image
var ent: Dictionary
var map: MapData  ## resultado da última _compile() (null se houve erro)
var marcas: Image  ## marcas.png opcional (adendo A do ADR-0003)


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	# 8 × 6, tudo grama no nível 0, nascimento em calçamento em (1, 1)
	chao = Image.create(8, 6, false, Image.FORMAT_RGBA8)
	chao.fill(GRAMA)
	chao.set_pixel(1, 1, PEDRA)
	chao.set_pixel(2, 1, PEDRA)
	objetos = Image.create(8, 6, false, Image.FORMAT_RGBA8)
	altura = Image.create(8, 6, false, Image.FORMAT_RGBA8)
	altura.fill(Color.BLACK)
	ent = {"nascimento": [1, 1], "mestre": [2, 1], "escadas": [], "casas": [], "aldeoes": [], "ninhos_lobo": []}
	marcas = null


func after_each() -> void:
	for f: String in DirAccess.get_files_at(ProjectSettings.globalize_path(DIR)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR).path_join(f))


func _compile() -> MapCompiler:
	var g: String = ProjectSettings.globalize_path(DIR)
	chao.save_png(g.path_join("chao.png"))
	objetos.save_png(g.path_join("objetos.png"))
	altura.save_png(g.path_join("altura.png"))
	if marcas != null:
		marcas.save_png(g.path_join("marcas.png"))
	elif FileAccess.file_exists(g.path_join("marcas.png")):
		DirAccess.remove_absolute(g.path_join("marcas.png"))
	var f := FileAccess.open(g.path_join("entidades.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(ent))
	f.close()
	var c := MapCompiler.new()
	map = c.compile(DIR)
	return c


func _has_error(c: MapCompiler, part: String) -> bool:
	return Array(c.errors).any(func(e: String) -> bool: return e.contains(part))


func test_mapa_valido() -> void:
	objetos.set_pixel(5, 3, CASA)
	objetos.set_pixel(6, 3, CASA)
	objetos.set_pixel(5, 4, CASA)
	objetos.set_pixel(6, 4, CASA)
	objetos.set_pixel(0, 5, CARVALHO)
	ent["casas"] = [{"tile": [5, 3], "fachada": "o"}]
	var c := _compile()
	eq(c.errors, PackedStringArray(), "erros")
	var m: MapData = map
	check(m != null, "gerou mapa")
	if m == null:
		return
	eq(m.size, Vector2i(8, 6))
	eq(String.chr(m.cells[m.index(1, 1)]), "@", "nascimento")
	eq(String.chr(m.cells[m.index(2, 1)]), "M", "mestre")
	eq(String.chr(m.cells[m.index(5, 3)]) + String.chr(m.cells[m.index(6, 4)]), "Hh", "casa")
	eq(String.chr(m.cells[m.index(0, 5)]), "O", "carvalho")
	eq(m.house_facing.get(Vector2i(5, 3)), "o", "fachada")


func test_cor_fora_da_paleta() -> void:
	chao.set_pixel(3, 2, Color("ff00ff"))
	var c := _compile()
	check(_has_error(c, "chao.png (3, 2)"), "erro no chão: %s" % c.errors)
	check(map == null, "não gera mapa")


func test_casa_incompleta() -> void:
	objetos.set_pixel(5, 3, CASA)
	objetos.set_pixel(6, 3, CASA)
	objetos.set_pixel(5, 4, CASA)
	var c := _compile()
	check(_has_error(c, "casa precisa ser um bloco 2×2"), "erro de casa: %s" % c.errors)


func test_objeto_sobre_agua() -> void:
	chao.set_pixel(4, 4, AGUA)
	objetos.set_pixel(4, 4, CARVALHO)
	var c := _compile()
	check(_has_error(c, "objeto sobre a água"), "erro de água: %s" % c.errors)


func test_escada_sem_desnivel() -> void:
	ent["escadas"] = [{"tile": [4, 3], "sobe": "n"}]
	var c := _compile()
	check(_has_error(c, "escada (4, 3)"), "erro de escada: %s" % c.errors)


func test_escada_valida() -> void:
	# metade norte no nível 1; escada em (4, 3) subindo para (4, 2)
	for z: int in 3:
		for x: int in 8:
			altura.set_pixel(x, z, Color8(32, 32, 32))
	ent["nascimento"] = [1, 4]
	ent["mestre"] = [2, 4]
	chao.set_pixel(1, 4, PEDRA)
	chao.set_pixel(2, 4, PEDRA)
	ent["escadas"] = [{"tile": [4, 3], "sobe": "n"}]
	ent["ninhos_lobo"] = [[6, 0]]
	chao.set_pixel(6, 0, FLORESTA)
	var c := _compile()
	eq(c.errors, PackedStringArray(), "erros")
	eq(c.warnings, PackedStringArray(), "avisos (tudo alcançável pela escada)")


func test_altura_invalida() -> void:
	altura.set_pixel(3, 3, Color8(40, 40, 40))
	var c := _compile()
	check(_has_error(c, "altura.png (3, 3)"), "erro de altura: %s" % c.errors)


func test_entidade_em_chao_errado() -> void:
	ent["nascimento"] = [4, 4]  # grama, não calçamento
	var c := _compile()
	check(_has_error(c, "nascimento (4, 4)"), "erro de nascimento: %s" % c.errors)


func test_ninho_inalcancavel() -> void:
	# ninho cercado de carvalhos
	chao.set_pixel(6, 4, FLORESTA)
	for d: Vector2i in [Vector2i(5, 4), Vector2i(7, 4), Vector2i(6, 3), Vector2i(6, 5)]:
		objetos.set_pixel(d.x, d.y, CARVALHO)
	ent["ninhos_lobo"] = [[6, 4]]
	var c := _compile()
	check(_has_error(c, "ninho de lobo (6, 4) inalcançável"), "erro de alcance: %s" % c.errors)


func test_bolsao_isolado_so_avisa() -> void:
	for d: Vector2i in [Vector2i(5, 4), Vector2i(7, 4), Vector2i(6, 3), Vector2i(6, 5)]:
		objetos.set_pixel(d.x, d.y, CARVALHO)
	var c := _compile()
	eq(c.errors, PackedStringArray(), "erros")
	eq(c.warnings.size(), 1, "aviso do bolsão")


func test_versionado_atualizado() -> void:
	var c := MapCompiler.new()
	var fresh: MapData = c.compile("res://assets/mapa/pedravale")
	check(fresh != null, "compila: %s" % c.errors)
	var saved: MapData = load(WorldLayout.DEFAULT_MAP)
	check(fresh != null and saved.same_as(fresh), "data/mapa/pedravale.res desatualizado")


func test_chunks() -> void:
	var c := _compile()
	var m: MapData = map
	WorldLayout.use(m)
	eq(WorldLayout.chunk_count(), Vector2i(1, 1), "8 × 6 cabe em um chunk")
	eq(WorldLayout.chunk_rect(Vector2i(0, 0)), Rect2i(0, 0, 8, 6), "recortado no mapa")
	WorldLayout.use(null)
	eq(WorldLayout.chunk_of(Vector3(31.9, 0, 0)), Vector2i(0, 0))
	eq(WorldLayout.chunk_of(Vector3(32.0, 0, 64.5)), Vector2i(1, 2))
	eq(WorldLayout.chunk_of(Vector3(-0.5, 0, 0)), Vector2i(-1, 0))
	eq(WorldLayout.chunk_count(), Vector2i(2, 1), "pedravale 40 × 18")
	eq(WorldLayout.chunk_rect(Vector2i(1, 0)), Rect2i(32, 0, 8, 18), "último chunk menor")



# --- Adendo A do ADR-0003 (story mapa-dados/004) ----------------------------------

const L1 := Color8(32, 32, 32)


func _wide(w: int, h: int) -> void:
	chao = Image.create(w, h, false, Image.FORMAT_RGBA8)
	chao.fill(FLORESTA)
	chao.set_pixel(1, 1, PEDRA)
	chao.set_pixel(2, 1, PEDRA)
	objetos = Image.create(w, h, false, Image.FORMAT_RGBA8)
	altura = Image.create(w, h, false, Image.FORMAT_RGBA8)
	altura.fill(L1)
	marcas = Image.create(w, h, false, Image.FORMAT_RGBA8)


func test_marcas_bloqueiam_e_forcam_cicatriz() -> void:
	marcas = Image.create(8, 6, false, Image.FORMAT_RGBA8)
	marcas.set_pixel(4, 3, Color("8a6a40"))  # carroça: bloqueia
	marcas.set_pixel(5, 3, Color("a08a60"))  # estaca: não
	marcas.set_pixel(6, 4, Color8(255, 0, 102))  # cicatriz forçada 0,4
	var c := _compile()
	eq(c.errors, PackedStringArray())
	if map == null:
		return
	eq(map.mark_at(4, 3), "carroca")
	check(not WorldLayout.BLOCKING.contains(String.chr(map.cells[map.index(5, 3)])), "estaca não bloqueia")
	eq(String.chr(map.cells[map.index(4, 3)]), "X", "carroça bloqueia")
	check(absf(map.scar_at(6, 4) - 0.4) < 0.01, "cicatriz forçada")
	marcas.set_pixel(1, 4, Color("123456"))
	check(_has_error(_compile(), "marcas.png (1, 4)"), "cor fora da paleta")


func test_trincheira_precisa_de_rampa_a_cada_20() -> void:
	_wide(30, 6)
	for x: int in range(2, 28):
		altura.set_pixel(x, 3, Color.BLACK)  # cavada: nível 0
		marcas.set_pixel(x, 3, Color("5a4a3a"))
	ent["rampas"] = [{"tile": [2, 3], "sobe": "o"}]
	check(_has_error(_compile(), "a mais de 20 tiles de uma rampa"), "só uma rampa: beco de 25")
	ent["rampas"] = [{"tile": [2, 3], "sobe": "o"}, {"tile": [27, 3], "sobe": "l"}]
	var c := _compile()
	eq(c.errors, PackedStringArray(), "rampas nas duas pontas")
	if map:
		check(map.ramps.has(Vector2i(27, 3)), "rampa gravada")
		check(WorldLayout.STAIR_DIRS.has(map.stairs.get(Vector2i(27, 3), "")), "e conta como escada na altura")


func test_paredao_alto_virado_para_o_sul_falha() -> void:
	for x: int in 8:
		altura.set_pixel(x, 4, Color8(64, 64, 64))  # nível 2 ao norte de um nível 0
	ent["nascimento"] = [1, 1]
	check(_has_error(_compile(), "2+ níveis com a face para o sul"), "face sul de 2 níveis")


func test_marcos_e_circulo_do_rito() -> void:
	_wide(40, 6)
	var c := _compile()
	check(Array(c.warnings).any(func(w: String) -> bool: return w.contains("nenhum elemento alto")), "sem marco: aviso")
	marcas.set_pixel(20, 3, Color("7a6a5a"))  # torre de vigia
	c = _compile()
	check(not Array(c.warnings).any(func(w: String) -> bool: return w.contains("elemento alto")), "torre cobre tudo a ≤ 30")
	ent["pedra_uivo"] = {"arena": [5, 3], "raio": 7, "circulo": [20, 3]}
	check(_has_error(_compile(), "a menos de 20 tiles da borda da arena"), "círculo perto da arena")
	ent["pedra_uivo"] = {"arena": [5, 3], "raio": 2, "circulo": [32, 3]}
	marcas.set_pixel(30, 3, Color("5a4a3a"))
	check(_has_error(_compile(), "trincheira dentro dele"), "trincheira no círculo")
