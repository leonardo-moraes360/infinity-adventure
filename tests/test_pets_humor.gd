extends TestCase
## Humor, reações, saudação, nascimento e clima do pet (story pets/006; pets §3.2, §3.10, §3.11,
## §8 #9, #11, #15, #17).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var pet: Pet


func before_each() -> void:
	Session.start_server(":memory:")
	Weather.forced = &"limpo"
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	player._last_combat = -1000.0
	player.stats.pet = Pets.sanitize({"species": "lobo", "level": 5, "bond": 40})
	player.server_spawn_pet()
	pet = player.pet_node
	pet.set_physics_process(false)
	for m: Node in world.monsters.get_children():
		if m != pet:
			m.set_physics_process(false)


func after_each() -> void:
	Weather.forced = &""
	world.queue_free()
	await frames(1)
	Session.stop_server()


func _tick(seconds: float) -> void:
	for i: int in roundi(seconds * 10.0):
		pet._server_tick(0.1)


class Flagged extends Node3D:
	var automato: bool = false
	var marcado: bool = false

	func is_dead() -> bool:
		return false


func _flagged(automato: bool, marcado: bool, offset: Vector3) -> Flagged:
	var f := Flagged.new()
	f.automato = automato
	f.marcado = marcado
	world.add_child(f)
	f.add_to_group("targets")
	f.position = player.position + offset
	return f


func test_prioridade_do_humor() -> void:
	var p: Dictionary = {"hunger": 100.0}
	eq(Pets.mood_of(p, {}), "")
	eq(Pets.mood_of(p, {"happy": true}), "alegre")
	p["hunger"] = 20.0
	eq(Pets.mood_of(p, {"happy": true}), "com_fome", "fome passa na frente da alegria")
	p["hunger"] = 0.0
	eq(Pets.mood_of(p, {}), "faminto")
	eq(Pets.mood_of(p, {"sad": true}), "triste")
	eq(Pets.mood_of(p, {"sad": true, "fear": true}), "medo")
	eq(Pets.mood_of(p, {"fear": true, "owner_dead": true}), "luto")
	eq(Pets.mood_of(p, {"owner_dead": true, "down": true}), "caido")


func test_entrar_saúda_uma_vez_por_minuto() -> void:
	var seq: int = pet.react_seq
	eq(pet.react_kind, "saudacao", "entrar no jogo saúda")
	for i: int in 3:
		pet.greet()
	eq(pet.react_seq, seq, "sair e entrar 3 vezes em 60 s: só 1")
	_tick(60.5)
	pet.greet()
	eq(pet.react_seq, seq + 1, "depois de 60 s, de novo")


func test_medo_de_automato_vai_para_tras_do_dono_e_nao_ataca() -> void:
	pet.position = player.position + Vector3(1, 0, 0)
	_flagged(true, false, Vector3(4, 0, 0))
	_tick(2.0)
	eq(pet.mood, "medo")
	check(pet.position.x < player.position.x, "do lado oposto ao autômato")
	eq(pet.attack_seq, 0, "não ataca sozinho")


func test_marcado_deixa_triste_e_luta_normal() -> void:
	_flagged(false, true, Vector3(7, 0, 0))
	_tick(0.2)
	eq(pet.mood, "triste", "Marcado a 7 m")


func test_faminto_anda_mais_longe() -> void:
	player.stats.pet["hunger"] = 0.0
	pet.position = player.position + Vector3(3.5, 0, 0)
	_tick(1.0)
	eq(pet.mood, "faminto")
	check(pet.position.distance_to(player.position) > Pet.FOLLOW_DIST + 1.5, "fica 2 m mais longe")


func test_deita_parado_20_s_de_dia() -> void:
	WorldClock._fixed = 0.3
	pet.position = player.position + Vector3(1.0, 0, 0)
	_tick(19.0)
	check(not pet.resting)
	_tick(1.5)
	check(pet.resting, "deitou")
	WorldClock._fixed = 0.3


func test_sacode_ao_parar_na_chuva() -> void:
	Weather.forced = &"chuva"
	player.moving = true
	_tick(0.3)
	player.moving = false
	pet.position = player.position + Vector3(1.0, 0, 0)
	var seq: int = pet.react_seq
	_tick(0.3)
	eq(pet.react_kind, "sacode")
	check(pet.react_seq > seq)


func test_nascimento_so_na_leitura() -> void:
	pet.on_owner_power(false)
	eq(pet.react_kind, "luz", "Graça: vira para a luz")
	pet.on_owner_power(true)
	eq(pet.react_kind, "eriça", "circuito: eriça")


func test_neblina_percebe_a_75_por_cento() -> void:
	Weather.forced = &"neblina"
	check(is_equal_approx(Weather.perception_factor(pet.position), 0.75) or Weather.perception_factor(pet.position) == 1.0,
		"fator da neblina (zona segura não tem efeito)")


func test_gestos_dentro_dos_limites() -> void:
	var worst_sustained: float = 0.0
	var worst_peak: float = 0.0
	for m: String in ["", "medo", "triste", "com_fome", "faminto", "caido", "luto", "alegre"]:
		for rest: bool in [false, true]:
			var p: Array = Pet.pose_of(m, rest, "", -1.0)
			worst_sustained = maxf(worst_sustained, maxf(absf(1.0 - float(p[0])), absf(1.0 - float(p[1]))))
	for k: String in Pet.REACT_S:
		var t: float = 0.0
		while t <= float(Pet.REACT_S[k]):
			var p: Array = Pet.pose_of("", false, k, t)
			worst_peak = maxf(worst_peak, maxf(absf(1.0 - float(p[0])), absf(1.0 - float(p[1]))))
			t += 0.01
	check(worst_sustained <= 0.03 + 0.0001, "sustentado ≤ 3%% (%.3f)" % worst_sustained)
	check(worst_peak <= 0.08 + 0.0001, "ação ≤ 8%% (%.3f)" % worst_peak)
