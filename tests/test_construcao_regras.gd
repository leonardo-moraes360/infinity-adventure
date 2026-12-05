extends TestCase
## Regras de local e limites do acampamento (story acampamento/001; construcoes §3.6, §5, §8
## critérios 4 e 5).

const SIZE: int = 80


## 80 × 80: vila (zona 1) em x < 10, floresta (zona 3) no resto; trilha em z = 40; escada em
## (50, 50); ninho em (60, 20); pinheiro (coleta) em (30, 60).
func before_each() -> void:
	var m := MapData.new()
	m.size = Vector2i(SIZE, SIZE)
	for arr: PackedByteArray in [m.cells, m.heights, m.zones, m.density]:
		arr.resize(SIZE * SIZE)
	m.cells.fill(".".unicode_at(0))
	m.zones.fill(3)
	for z: int in SIZE:
		for x: int in 10:
			m.zones[z * SIZE + x] = 1
		m.cells[40 * SIZE + z] = "=".unicode_at(0)
	m.stairs = {Vector2i(50, 50): "n"}
	m.cells[20 * SIZE + 60] = "w".unicode_at(0)
	m.cells[60 * SIZE + 30] = "T".unicode_at(0)
	WorldLayout.use(m)


func after_each() -> void:
	WorldLayout.use(null)


func _c(at: Vector2i, placed: Array = [], level: int = 20, combat: bool = false, occupied: Array = []) -> Dictionary:
	return PlacedRules.ctx("ana", Vector3(at.x + 0.5, 0, at.y + 0.5), combat, level, placed, occupied)


func test_recusas_do_criterio_4() -> void:
	eq(PlacedRules.check("fogueira", Vector2i(5, 30), _c(Vector2i(5, 30))), "Longe da vila: acampamento não monta tão perto dela.", "zona 1")
	eq(PlacedRules.check("fogueira", Vector2i(15, 30), _c(Vector2i(15, 30))), "Longe da vila: acampamento não monta tão perto dela.", "a < 12 da vila")
	eq(PlacedRules.check("fogueira", Vector2i(35, 40), _c(Vector2i(35, 40))), "Deixe a trilha livre.")
	eq(PlacedRules.check("fogueira", Vector2i(50, 50), _c(Vector2i(50, 50))), "Precisa de chão plano, sem escada nem rampa.")
	eq(PlacedRules.check("fogueira", Vector2i(62, 23), _c(Vector2i(62, 23))), "Perto demais de um ninho.", "< 6 de ninho")
	eq(PlacedRules.check("fogueira", Vector2i(32, 61), _c(Vector2i(32, 61))), "Perto demais de um ponto de coleta.")
	eq(PlacedRules.check("fogueira", Vector2i(35, 30), _c(Vector2i(35, 30))), "", "lugar bom")


func test_jogador_longe_ou_em_combate_ou_sem_nivel() -> void:
	eq(PlacedRules.check("fogueira", Vector2i(35, 30), _c(Vector2i(40, 30))), "Chegue mais perto do lugar.")
	eq(PlacedRules.check("fogueira", Vector2i(35, 30), _c(Vector2i(35, 30), [], 20, true)), "Não dá para montar em combate.")
	eq(PlacedRules.check("bau", Vector2i(35, 30), _c(Vector2i(35, 30), [], 14)), "Precisa de Construção 15.")


func test_um_de_cada_tipo_e_distancia_entre_estruturas() -> void:
	var mine: Array = [{"kind": "fogueira", "origin": Vector2i(35, 30), "owner": "ana"}]
	eq(PlacedRules.check("fogueira", Vector2i(45, 30), _c(Vector2i(45, 30), mine)), "Você já tem uma dessas montada.")
	eq(PlacedRules.check("lona", Vector2i(36, 31), _c(Vector2i(36, 31), mine)), "Muito perto de outra estrutura.")
	eq(PlacedRules.check("lona", Vector2i(37, 32), _c(Vector2i(37, 32), mine)), "", "a 1 tile de folga")


func test_criterio_5_setima_estrutura_na_area_e_recusada() -> void:
	var others: Array = []
	for i: int in 6:  # 6 estruturas de outros donos no mesmo quadrado 16×16 (32..47)
		others.append({"kind": "fogueira", "origin": Vector2i(32 + (i % 3) * 3, 18 + (i / 3) * 3), "owner": "p%d" % i})
	eq(PlacedRules.check("fogueira", Vector2i(44, 28), _c(Vector2i(44, 28), others)), "Esta área já tem acampamento demais.")
	eq(PlacedRules.check("fogueira", Vector2i(52, 28), _c(Vector2i(52, 28), others)), "", "no quadrado vizinho, pode")


func test_ninguem_fica_preso() -> void:
	eq(PlacedRules.check("fogueira", Vector2i(35, 30), _c(Vector2i(35, 31), [], 20, false, [Vector2i(35, 30)])), "Tem alguém no lugar.")
	var ring: Array = [{"kind": "bau", "origin": Vector2i(35, 29), "owner": "b"}]  # trava o norte do pet em (35, 30)
	eq(PlacedRules._neighbours_free("fogueira", Vector2i(36, 30), PlacedRules.ctx("ana", Vector3.ZERO, false, 20, ring, [Vector2i(35, 30)])), "",
		"ainda há saída a oeste e ao sul")


func test_lona_bloqueia_so_os_postes_e_xp_da_formula() -> void:
	eq(PlacedRules.blocked_tiles("lona", Vector2i(10, 10)), [Vector2i(10, 10), Vector2i(11, 10), Vector2i(10, 11), Vector2i(11, 11)], "2×2: os 4 cantos")
	eq(PlacedRules.blocked_tiles("lona_grupo", Vector2i(10, 10)).size(), 4, "3×3: só os cantos, o centro livre")
	eq(PlacedRules.blocked_tiles("bancada", Vector2i(10, 10)), [], "2×1: postes não bloqueiam o caminho")
	eq(PlacedRules.blocked_tiles("fogueira", Vector2i(10, 10)), [Vector2i(10, 10)])
	eq(PlacedRules.xp("bau"), 33, "25 · (1 + 0,02 · 15) = 32,5 → 33")
