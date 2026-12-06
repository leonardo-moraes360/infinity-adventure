extends TestCase
## Persistência (ADR 0002): Store, hash de senha e Session sem rede.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
const DIR: String = "user://test_persistencia"
const DB: String = DIR + "/world.db"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	Session.stop_server()
	Session.hash_iterations = Password.DEFAULT_ITERATIONS
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", "-wal", "-shm"]:
		if FileAccess.file_exists(DB + suffix):
			DirAccess.remove_absolute(DB + suffix)


func _open() -> Store:
	var s := Store.new()
	eq(s.open(DB), OK, "abre o banco")
	return s


func _sample(level: int = 3) -> Dictionary:
	return {
		"class_id": GameClasses.Id.VAGANTE, "level": level, "xp": 42,
		"hp": 80.0, "mana": 0.0, "stamina": 30.0, "pos_x": 12.5, "pos_z": 7.25,
	}


func test_pbkdf2_bate_com_vetor_de_referencia() -> void:
	# hashlib.pbkdf2_hmac('sha256', b'password', b'salt', 4096)
	var got: PackedByteArray = Password.pbkdf2("password", "salt".to_utf8_buffer(), 4096)
	eq(got.hex_encode(), "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")
	check(Password.constant_time_equal(got, got.duplicate()), "igual a si mesmo")
	var other := got.duplicate()
	other[31] ^= 1
	check(not Password.constant_time_equal(got, other), "um bit diferente")


func test_migracao_aplica_uma_vez_e_banco_sobrevive_reabrir() -> void:
	var s: Store = _open()
	eq(s.schema_version(), Store.MIGRATIONS.size(), "versão após migrar")
	var acc: int = s.create_account("Ana", PackedByteArray([1]), PackedByteArray([2]), 10)
	check(acc > 0, "cria conta")
	check(s.create_character(acc, "Ana", _sample()) > 0, "cria personagem")
	s.close()
	s = _open()
	eq(s.schema_version(), Store.MIGRATIONS.size(), "versão após reabrir")
	eq(int(s.find_account("ana")["id"]), acc, "nome sem diferenciar maiúsculas")
	eq(int(s.load_character(acc)["level"]), 3, "personagem continua lá")
	s.close()


func test_migracao_7_manda_personagens_do_mapa_antigo_para_a_praca() -> void:
	var s: Store = _open()
	var acc: int = s.create_account("Dora", PackedByteArray([1]), PackedByteArray([2]), 10)
	s.create_character(acc, "Dora", _sample())
	for col: String in ["exposure", "burned", "crafts_json", "charge", "pet_json", "quests_json"]:  # volta ao formato da versão 6
		s._db.query("ALTER TABLE character DROP COLUMN %s" % col)
	s._db.query("ALTER TABLE item DROP COLUMN expires_at")  # migração 13
	s.transaction(func() -> bool: return s._db.query("UPDATE schema_version SET version = 6"))
	s.close()
	s = _open()
	var got: Dictionary = s.load_character(acc)
	eq([float(got["pos_x"]), float(got["pos_z"])], [-1.0, -1.0], "posição invalidada")
	check(not WorldLayout.is_walkable(Vector3(-1, 0, -1)), "fora do mapa: Session usa o nascimento")
	eq(int(got["level"]), 3, "o resto fica")
	s.close()


func test_nome_de_conta_unico() -> void:
	var s: Store = _open()
	check(s.create_account("Bruno", PackedByteArray([1]), PackedByteArray([2]), 10) > 0, "primeira")
	eq(s.create_account("BRUNO", PackedByteArray([1]), PackedByteArray([2]), 10), -1, "repetida")
	s.close()


func test_salva_e_carrega_personagem() -> void:
	var s: Store = _open()
	var acc: int = s.create_account("Cora", PackedByteArray([1]), PackedByteArray([2]), 10)
	var id: int = s.create_character(acc, "Cora", _sample())
	var data: Dictionary = _sample(7)
	data["pos_x"] = 30.0
	check(s.save_character(id, data), "grava")
	var got: Dictionary = s.load_character(acc)
	eq(int(got["level"]), 7, "nível")
	eq(float(got["pos_x"]), 30.0, "posição x")
	s.close()


func test_transacao_desfaz_se_falhar() -> void:
	var s: Store = _open()
	var acc: int = s.create_account("Davi", PackedByteArray([1]), PackedByteArray([2]), 10)
	var id: int = s.create_character(acc, "Davi", _sample(3))
	var ok: bool = s.transaction(func() -> bool:
		s.save_character(id, _sample(9))
		return false)
	check(not ok, "transação recusada")
	eq(int(s.load_character(acc)["level"]), 3, "nível não mudou")
	s.close()


func test_recusa_banco_mais_novo_que_o_servidor() -> void:
	var s: Store = _open()
	s.transaction(func() -> bool: return s._db.query("UPDATE schema_version SET version = 999"))
	s.close()
	var s2 := Store.new()
	eq(s2.open(DB), ERR_INVALID_DATA, "não abre versão futura")
	s2.close()


func test_apply_save_corrige_valores_fora_da_faixa() -> void:
	var st := CharacterStats.new()
	st.apply_save({"class_id": 999, "level": 0, "xp": -5, "hp": 1e9, "mana": 5.0, "stamina": -1.0})
	eq(st.class_id, GameClasses.Id.VAGANTE, "classe inválida vira Vagante")
	eq(st.level, 1, "nível mínimo")
	eq(st.xp, 0, "xp mínimo")
	eq(st.hp, float(st.max_hp()), "vida limitada")


func test_validacao_de_credenciais() -> void:
	eq(Session.validate_credentials("ana_01", "segredo"), "")
	check(Session.validate_credentials("a", "segredo") != "", "nome curto")
	check(Session.validate_credentials("ana maria", "segredo") != "", "espaço no nome")
	check(Session.validate_credentials("ana", "123") != "", "senha curta")


## Fluxo do jogo sem rede: entrar, ganhar XP (grava na hora), sair e voltar.
func test_progresso_volta_apos_reiniciar_o_servidor() -> void:
	Session.start_server(DB)
	var world: World = _new_world()
	await frames(2)
	var player: Player = world.get_player(1)
	check(player != null, "jogador local entrou")
	player.server_grant_xp(Progression.xp_to_next(1) + 5)  # sobe para o nível 2
	await frames(1)  # gravação imediata é adiada para o fim do frame
	player.position = WorldLayout.spawn_point() + Vector3(2, 0, 0)
	eq(Session.save_all(), 1, "autosave grava o jogador")
	world.queue_free()
	await frames(1)
	Session.stop_server()

	Session.start_server(DB)
	world = _new_world()
	await frames(2)
	player = world.get_player(1)
	check(player != null, "jogador voltou")
	if player:
		eq(player.stats.level, 2, "nível gravado")
		eq(player.stats.xp, 5, "xp gravado")
		check(player.position.distance_to(WorldLayout.spawn_point() + Vector3(2, 0, 0)) < 0.01, "posição gravada")
	world.queue_free()
	await frames(1)


func test_xp_grava_sem_esperar_o_autosave() -> void:
	Session.start_server(DB)
	var world: World = _new_world()
	await frames(2)
	world.get_player(1).server_grant_xp(Progression.xp_to_next(1))
	await frames(1)
	var s := Store.new()  # segunda conexão, como outro processo leria
	s.open(DB)
	eq(int(s.load_character(int(s.find_account("solo")["id"]))["level"]), 2, "nível já está no disco")
	s.close()
	world.queue_free()
	await frames(1)


func test_login_com_senha_cria_conta_e_recusa_senha_errada() -> void:
	Session.hash_iterations = 1000
	Session.start_server(DB)
	var results: Array = []
	var on_result := func(ok: bool, msg: String) -> void: results.append([ok, msg])
	var entered: Array = []
	var on_auth := func(peer: int) -> void: entered.append(peer)
	Session.login_result.connect(on_result)
	Session.authenticated.connect(on_auth)

	Session.begin_login(1, "Elisa", "segredo1")
	await _wait_until(func() -> bool: return not entered.is_empty())
	eq(entered, [1], "entrou com conta nova")
	eq(Session.account_name(1), "Elisa")
	Session._on_peer_disconnected(1)  # sai

	Session.begin_login(1, "elisa", "errada99")
	await _wait_until(func() -> bool: return not results.is_empty())
	eq(results, [[false, "Nome ou senha incorretos."]], "senha errada")
	eq(entered.size(), 1, "não entrou de novo")

	results.clear()
	Session.begin_login(1, "ELISA", "segredo1")
	await _wait_until(func() -> bool: return entered.size() == 2)
	check(Session.is_authenticated(1), "entrou com a senha certa")
	Session.login_result.disconnect(on_result)
	Session.authenticated.disconnect(on_auth)


func _new_world() -> World:
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	return world


func _wait_until(cond: Callable, max_frames: int = 300) -> void:
	for i: int in max_frames:
		if cond.call():
			return
		await frames(1)
	failures.append("tempo esgotado esperando condição")


## Item v2 (story estado-persistente-v2/004; itens §3.3, §3.5).
func test_item_v2_feitios_qualidade_e_artesao() -> void:
	var s: Store = _open()
	var acc: int = s.create_account("Bruna", PackedByteArray([1]), PackedByteArray([2]), 10)
	var id: int = s.create_character(acc, "Bruna", _sample())
	var made: Dictionary = Items.new_gear("porrete")
	made["data"]["feitios"] = [{"id": "afiada", "v": 4}, {"id": "afiada", "v": 9}, {"id": "dragao", "v": 1}, {"id": "leve", "v": 40}]
	made["data"]["q"] = 140
	made["data"]["crafter"] = "Bruno"
	made["data"]["inscricao"] = "Para a Marta"
	var old: Dictionary = Items.new_gear("porrete", {"attack": 2})
	old["uid"] = 0
	made["uid"] = 0
	check(s.transaction(func() -> bool: return s.write_slots(id, Store.INVENTORY, {0: made, 1: old})), "grava")
	var back: Array = s.load_items(id)
	var got: Dictionary = back[0]["data"]
	eq(got["feitios"], [{"id": "afiada", "v": 4}, {"id": "leve", "v": 40}], "sem repetir e sem feitio desconhecido")
	eq(got["q"], 100, "q cortado em 100")
	eq(Items.grade_of(got["q"]), "Obra-prima")
	eq(got["crafter"], "Bruno")
	eq(got["inscricao"], "Para a Marta", "inscrição fica na Obra-prima")
	eq(back[1]["data"]["feitios"], [{"id": "afiada", "v": 2}], "item antigo com bonus vira Afiada (itens §5)")
	eq(Items.stat(back[1], "attack"), Items.gear("porrete")["attack"] + 2, "e continua somando")
	eq(Items.sanitize_data({"q": 70, "inscricao": "x"}).has("inscricao"), false, "inscrição só em Obra-prima")
	eq([Items.grade_of(0), Items.grade_of(60), Items.grade_of(85), Items.grade_of(98)], ["Comum", "Bom", "Fino", "Obra-prima"])
	s.close()


## Baú e guarda-volumes (story estado-persistente-v2/005; construcoes §3.6).
func test_bau_vai_para_o_guarda_volumes_e_vence() -> void:
	var s: Store = _open()
	eq(s.schema_version(), Store.MIGRATIONS.size(), "migração mais recente")
	var acc: int = s.create_account("Tito", PackedByteArray([1]), PackedByteArray([2]), 10)
	var id: int = s.create_character(acc, "Tito", _sample())
	var a: Dictionary = Items.new_instance("madeira", 5)
	var b: Dictionary = Items.new_gear("porrete")
	a["uid"] = 0
	b["uid"] = 0
	check(s.transaction(func() -> bool: return s.write_slots(id, Store.CHEST, {0: a, 1: b})), "baú gravado")
	var inv_before: int = s.load_items(id).size()
	eq(s.move_chest_to_stash(id, 1000), 2, "moveu os dois")
	eq(s.load_items(id, Store.CHEST).size(), 0, "baú vazio")
	var stash: Array = s.load_items(id, Store.STASH)
	eq(stash.size(), 2)
	eq(stash[0]["def"], "madeira")
	eq(s.load_items(id).size(), inv_before, "inventário intocado")
	eq(s.purge_expired_stash(1000 + Store.STASH_DAYS * 86400 - 1), 0, "dentro do prazo fica")
	eq(s.purge_expired_stash(1000 + Store.STASH_DAYS * 86400), 2, "no prazo some")
	eq(s.load_items(id, Store.STASH).size(), 0)
	s.close()
