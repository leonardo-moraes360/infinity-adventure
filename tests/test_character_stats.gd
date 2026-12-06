extends TestCase


func test_vagante_usa_estamina_e_nao_mana() -> void:
	var s := CharacterStats.new()
	eq(s.class_id, GameClasses.Id.VAGANTE)
	eq(s.max_mana(), 0, "mana máxima")
	check(s.max_stamina() > 0, "vagante deveria ter estamina")
	eq(s.hp, float(s.max_hp()), "começa com vida cheia")


func test_recursos_por_classe() -> void:
	for id: int in [GameClasses.Id.GUERREIRO, GameClasses.Id.ARQUEIRO]:
		check(GameClasses.uses_stamina(id) and not GameClasses.uses_mana(id), "%s usa só estamina" % GameClasses.display_name(id))
	for id: int in [GameClasses.Id.VAGANTE_GRACA, GameClasses.Id.MAGO, GameClasses.Id.CURADOR, GameClasses.Id.INVOCADOR]:
		check(GameClasses.uses_mana(id) and not GameClasses.uses_stamina(id), "%s usa só mana" % GameClasses.display_name(id))


func test_xp_sobe_de_nivel_e_enche_recursos() -> void:
	var s := CharacterStats.new()
	s.take_damage(50)
	eq(s.add_xp(99), 0, "níveis com 99 xp")
	eq(s.add_xp(1), 1, "níveis com +1 xp")
	eq(s.level, 2)
	eq(s.xp, 0)
	eq(s.hp, float(s.max_hp()), "vida cheia após subir")
	eq(s.add_xp(Progression.xp_to_next(2) + Progression.xp_to_next(3) + 10), 2, "sobe dois níveis de uma vez")
	eq(s.level, 4)
	eq(s.xp, 10)


func test_total_xp_bate_com_a_curva() -> void:
	var total: int = 0
	for lvl: int in range(1, Progression.EVOLUTION_LEVEL):
		total += Progression.xp_to_next(lvl)
	eq(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL), total)


func test_pocao_de_vida_cura() -> void:
	var s := CharacterStats.new()
	eq(s.drink_potion(Items.Potion.VIDA), "Vida já está cheia.")
	s.take_damage(80)
	eq(s.drink_potion(Items.Potion.VIDA), "")
	eq(s.hp, float(s.max_hp() - 80 + 50))
	eq(s.drink_potion(Items.Potion.VIDA), "Aguarde a recarga.", "recarga compartilhada")
	s.tick(Items.POTION_COOLDOWN)
	eq(s.drink_potion(Items.Potion.VIDA), "")


func test_pocao_de_mana_nao_serve_para_vagante() -> void:
	var s := CharacterStats.new()
	eq(s.drink_potion(Items.Potion.MANA), "Vagante não usa mana.")


func test_pocao_de_estamina() -> void:
	var s := CharacterStats.new()
	s.stamina = 0
	eq(s.drink_potion(Items.Potion.ESTAMINA), "")
	eq(s.stamina, 40.0)


func test_estamina_nao_regenera_com_carga_pesada() -> void:
	var s := CharacterStats.new()
	s.stamina = 0
	s.tick(1.0, false)
	eq(s.stamina, 0.0, "sem regenerar")
	s.tick(1.0)
	check(s.stamina > 0.0, "regenera com carga normal")


func test_ataque_gasta_recurso_da_classe() -> void:
	var s := CharacterStats.new()
	var before: float = s.stamina
	eq(s.attack_block_reason(), "")
	s.spend_attack()
	eq(s.stamina, before - GameClasses.get_def(GameClasses.Id.VAGANTE)["cost"])
	eq(s.attack_block_reason(), "cooldown")
	s.tick(1.0)
	s.stamina = 0
	eq(s.attack_block_reason(), "Estamina insuficiente.")


func test_evolucao_exige_nivel_15_e_segue_o_nascimento() -> void:
	var s := CharacterStats.new()
	eq(s.evolve(GameClasses.Id.GUERREIRO), "Volte quando chegar ao nível 15.")
	s.add_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	eq(s.level, Progression.EVOLUTION_LEVEL)
	check(s.can_evolve())
	eq(s.evolve(GameClasses.Id.VAGANTE), "Classe inválida.")
	eq(s.evolve(GameClasses.Id.MAGO), "Quem nasceu sem Graça não segue o caminho do Mago.")
	s.add_gold(Progression.EVOLUTION_PRICE)  # a evolução custa ouro (classes §3.5)
	eq(s.evolve(GameClasses.Id.GUERREIRO), "")
	eq(s.class_id, GameClasses.Id.GUERREIRO)
	eq(s.max_mana(), 0, "guerreiro sem mana")
	eq(s.stamina, float(s.max_stamina()), "estamina cheia ao evoluir")
	eq(s.evolve(GameClasses.Id.ARQUEIRO), "Você já escolheu sua classe.", "escolha definitiva")


func test_vagante_com_graca_usa_mana_e_evolui_para_classe_magica() -> void:
	var s := CharacterStats.new()
	eq(s.choose_birth(true), "")
	eq(s.class_id, GameClasses.Id.VAGANTE_GRACA)
	check(s.has_grace())
	eq(s.max_stamina(), 0, "vagante com Graça sem estamina")
	eq(s.mana, float(s.max_mana()), "mana cheia ao nascer")
	s.add_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	eq(s.evolve(GameClasses.Id.ARQUEIRO), "Quem nasceu com Graça não segue o caminho do Arqueiro.")
	eq(s.choose_birth(false), "O nascimento só se escolhe na criação.", "graça não muda depois")
	s.add_gold(Progression.EVOLUTION_PRICE)  # a evolução custa ouro (classes §3.5)
	eq(s.evolve(GameClasses.Id.CURADOR), "")
	check(s.has_grace(), "curador tem Graça")


func test_caminhos_de_nascimento() -> void:
	eq(GameClasses.start_class(false), GameClasses.Id.VAGANTE)
	eq(GameClasses.start_class(true), GameClasses.Id.VAGANTE_GRACA)
	eq(GameClasses.evolutions_of(GameClasses.Id.VAGANTE), [GameClasses.Id.GUERREIRO, GameClasses.Id.ARQUEIRO])
	eq(GameClasses.evolutions_of(GameClasses.Id.VAGANTE_GRACA), [GameClasses.Id.MAGO, GameClasses.Id.CURADOR, GameClasses.Id.INVOCADOR])
	for id: int in GameClasses.DEFS:
		eq(GameClasses.has_grace(id), GameClasses.uses_mana(id), "%s: Graça usa mana, sem Graça usa estamina" % GameClasses.display_name(id))
	var s := CharacterStats.new()
	s.add_xp(Progression.xp_to_next(1))
	eq(s.choose_birth(true), "O nascimento só se escolhe na criação.", "só no nível 1")


func test_morte_e_regeneracao() -> void:
	var s := CharacterStats.new()
	s.take_damage(9999)
	check(s.is_dead())
	s.tick(5.0)
	eq(s.hp, 0.0, "morto não regenera")
