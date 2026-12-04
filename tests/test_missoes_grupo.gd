extends TestCase
## Escoltar, defender, guiar e crédito em grupo (story missoes/003; missoes §3.3, §5).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var live: QuestLive
var _fakes: Array[String] = []


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0
	live = QuestLive.new(player)
	for m: Node in world.monsters.get_children():  # bichos do mapa fora do caminho
		m.set_physics_process(false)


func after_each() -> void:
	live.clear()
	for id: String in _fakes:
		Quests.DEFS.erase(id)
	_fakes.clear()
	world.queue_free()
	await frames(1)
	Session.stop_server()


## Missão de teste só em memória (o mesmo formato de data/missoes/*.json); último passo
## "falar" para o passo ao vivo avançar sem encerrar a missão.
func _fake(id: String, step: Dictionary, who: Player = null) -> void:
	Quests.DEFS[id] = Quests.parse_def({"id": id, "nome": "Teste", "doador": "ferreiro", "nivel": 1,
		"passos": [step, {"objetivo": "falar", "alvo": "ferreiro"}], "textos": {"oferta": "o", "entrega": "e"}})
	if not id in _fakes:
		_fakes.append(id)
	(who if who else player).stats.quests[id] = {"state": Quests.ACTIVE, "passo": 0, "count": 0, "escolhas": {}}


func _tile(dx: int = 0, dz: int = 0) -> Array:
	return [floori(player.position.x) + dx, floori(player.position.z) + dz]


func _passo(id: String, who: Player = null) -> int:
	return int((who if who else player).stats.quests[id]["passo"])


func _escorted() -> Villager:
	for v: Node in world.villagers.get_children():
		if v is Villager and (v as Villager).escort_owner == player:
			v.set_physics_process(false)
			return v
	return null


# --- Escoltar ---------------------------------------------------------------------------

func test_escolta_anda_a_rota_e_cumpre_ao_chegar() -> void:
	_fake("t_escolta", {"objetivo": "escoltar", "alvo": "camponesa", "pontos": [_tile(1), _tile(4)]})
	live.tick(0.5, 0.0)
	var v: Villager = _escorted()
	check(v != null, "o escoltado aparece no início da rota")
	for i: int in 80:
		v._server_tick(0.1)
	check(v.escort_done, "chegou ao fim da rota")
	live.tick(0.5, 1.0)
	eq(_passo("t_escolta"), 1, "passo cumprido")
	await frames(1)
	check(_escorted() == null, "o escoltado sai do mundo")


func test_escolta_espera_quem_ficou_para_tras() -> void:
	_fake("t_espera", {"objetivo": "escoltar", "alvo": "camponesa", "pontos": [_tile(1), _tile(5)]})
	live.tick(0.5, 0.0)
	var v: Villager = _escorted()
	player.position += Vector3(12, 0, 0)
	var start: Vector3 = v.position
	for i: int in 30:
		v._server_tick(0.1)
	check(v.position.distance_to(start) < 0.01, "não sai sem o jogador por perto")


func test_escolta_falha_longe_por_20_s_e_volta_em_30_s() -> void:
	_fake("t_longe", {"objetivo": "escoltar", "alvo": "camponesa", "pontos": [_tile(1), _tile(5)]})
	live.tick(0.5, 0.0)
	check(_escorted() != null)
	player.position += Vector3(30, 0, 0)
	var t: float = 0.0
	for i: int in 39:  # 19,5 s longe: ainda não
		t += 0.5
		live.tick(0.5, t)
	check(_escorted() != null, "antes de 20 s não falha")
	t += 0.5
	live.tick(0.5, t)
	await frames(1)
	check(_escorted() == null, "20 s longe: falhou e o escoltado voltou")
	live.tick(0.5, t + 10.0)
	await frames(1)
	check(_escorted() == null, "ainda não voltou ao ponto de partida")
	live.tick(0.5, t + 31.0)
	check(_escorted() != null, "volta ao início depois de 30 s")
	eq(_passo("t_longe"), 0, "refaz do início do passo")


func test_escolta_falha_se_o_escoltado_cai() -> void:
	_fake("t_cai", {"objetivo": "escoltar", "alvo": "camponesa", "pontos": [_tile(1), _tile(5)]})
	live.tick(0.5, 0.0)
	_escorted().server_take_damage(999)
	live.tick(0.5, 0.5)
	await frames(1)
	check(_escorted() == null, "caiu: a escolta falha")
	eq(_passo("t_cai"), 0)


# --- Defender ---------------------------------------------------------------------------

func test_defender_segundos_no_raio() -> void:
	_fake("t_def", {"objetivo": "defender", "pontos": [_tile()], "segundos": 5, "raio": 4})
	for i: int in 9:
		live.tick(0.5, i * 0.5)
	eq(int(player.stats.quests["t_def"]["count"]), 4, "4 s contados")
	live.tick(0.5, 5.0)
	eq(_passo("t_def"), 1, "5 s no raio: cumprido")


func test_defender_sair_do_raio_por_10_s_recomeca() -> void:
	_fake("t_sai", {"objetivo": "defender", "pontos": [_tile()], "segundos": 60, "raio": 4})
	for i: int in 6:
		live.tick(0.5, i * 0.5)
	eq(int(player.stats.quests["t_sai"]["count"]), 3)
	player.position += Vector3(10, 0, 0)
	for i: int in 19:  # 9,5 s fora
		live.tick(0.5, 3.0 + i * 0.5)
	eq(int(player.stats.quests["t_sai"]["count"]), 3, "antes de 10 s, mantém")
	live.tick(0.5, 13.0)
	eq(int(player.stats.quests["t_sai"]["count"]), 0, "10 s fora: recomeça")


func test_ondas_contam_para_todos_no_raio() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	other.position = player.position + Vector3(1, 0, 0)
	var far: Player = world.spawn_player(3)
	far.set_physics_process(false)
	far.position = player.position + Vector3(20, 0, 0)
	var step: Dictionary = {"objetivo": "defender", "alvo": "coelho", "pontos": [_tile()], "ondas": 2, "por_onda": 2, "raio": 5}
	_fake("t_ondas", step)
	_fake("t_ondas", step, other)
	_fake("t_ondas", step, far)
	live.tick(0.5, 0.0)
	var w: Dictionary = world.quest_defenses[Quests.defense_key("t_ondas", player.stats.quests)]
	eq(w["mobs"].size(), 2, "primeira onda: 2 bichos")
	for a: Animal in w["mobs"]:
		a.set_physics_process(false)
		a.server_take_damage(9999, player)
	live.tick(0.5, 0.5)
	eq(int(player.stats.quests["t_ondas"]["count"]), 1)
	eq(int(other.stats.quests["t_ondas"]["count"]), 1, "quem estava no raio também vence a onda")
	eq(int(far.stats.quests["t_ondas"]["count"]), 0, "quem estava longe não")
	live.tick(0.5, 1.0)
	for a: Animal in w["mobs"]:
		a.set_physics_process(false)
		a.server_take_damage(9999, other)
	live.tick(0.5, 1.5)
	eq(_passo("t_ondas"), 1, "2 ondas: cumprido")
	eq(_passo("t_ondas", other), 1)


# --- Guiar ------------------------------------------------------------------------------

func _animal(species: String, at: Vector3) -> Animal:
	var a: Animal = World.AnimalScene.instantiate()
	a.species = species
	a.position = at
	a.home = at
	a.respawns = false
	world.monsters.add_child(a)
	a.set_physics_process(false)
	return a


func test_guiar_com_isca_ate_o_marco_sem_domar() -> void:
	var boar: Animal = _animal("javali", player.position + Vector3(2, 0, 0))
	_fake("t_guia", {"objetivo": "guiar", "alvo": "javali", "pontos": [_tile(8)], "raio": 2})
	live.tick(0.5, 0.0)
	check(boar.lured_by == null, "sem isca, não segue")
	player.inventory.add("maca", 2)
	live.tick(0.5, 0.5)
	check(boar.lured_by == player, "com isca da dieta, segue")
	player.position += Vector3(8, 0, 0)
	for i: int in 200:
		boar._server_tick(0.05)
	live.tick(0.5, 1.0)
	eq(_passo("t_guia"), 1, "levou o javali ao marco")
	check(boar.lured_by == null, "solto depois")
	eq(player.inventory.count("maca"), 1, "comeu uma isca")
	check(player.stats.pet.is_empty(), "não virou pet")


func test_guiar_isca_fora_da_dieta_nao_atrai() -> void:
	var deer: Animal = _animal("veado", player.position + Vector3(2, 0, 0))
	_fake("t_veado", {"objetivo": "guiar", "alvo": "veado", "pontos": [_tile(8)]})
	player.inventory.add("carne", 1)
	live.tick(0.5, 0.0)
	check(deer.lured_by == null, "veado não come carne")


# --- Crédito em grupo no abate ------------------------------------------------------------

func test_abate_conta_para_quem_feriu_com_o_passo() -> void:
	var other: Player = world.spawn_player(2)
	other.set_physics_process(false)
	var bystander: Player = world.spawn_player(3)
	bystander.set_physics_process(false)
	var step: Dictionary = {"objetivo": "matar", "alvo": "coelho", "quantidade": 3}
	for p: Player in [player, other, bystander]:
		_fake("t_caca", step, p)
	var a: Animal = _animal("coelho", player.position + Vector3(1, 0, 0))
	a.server_take_damage(1, other)  # o outro feriu primeiro
	check(a.server_take_damage(9999, player), "abatido")
	player.server_on_kill(a)
	eq(int(player.stats.quests["t_caca"]["count"]), 1)
	eq(int(other.stats.quests["t_caca"]["count"]), 1, "quem feriu também conta")
	eq(int(bystander.stats.quests["t_caca"]["count"]), 0, "quem só olhou, não")


func test_dano_do_pet_conta_para_o_dono() -> void:
	var a: Animal = _animal("coelho", player.position + Vector3(1, 0, 0))
	player.server_apply_hit(a, 1, {"summon": true})  # mordida do pet/espírito sai pelo dono
	check(player.peer_id in a.hitters, "o dono entra no crédito")


func test_desconectar_volta_o_passo_ao_vivo_ao_inicio() -> void:
	_fake("t_volta", {"objetivo": "defender", "pontos": [_tile()], "segundos": 60})
	player.stats.quests["t_volta"]["count"] = 30
	var saved: Dictionary = Quests.sanitize_state(JSON.parse_string(JSON.stringify(
		Quests.pack_state(player.stats.quests, player.stats.story))))
	eq(int(saved["quests"]["t_volta"]["count"]), 30, "o banco guarda a contagem")
	var st := CharacterStats.new()
	st.apply_save({"quests_json": JSON.stringify(Quests.pack_state(player.stats.quests, player.stats.story))})
	eq(int(st.quests["t_volta"]["count"]), 0, "ao entrar, volta ao início")
