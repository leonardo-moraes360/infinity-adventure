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
	for id: int in [GameClasses.Id.MAGO, GameClasses.Id.CURADOR, GameClasses.Id.INVOCADOR]:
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


func test_pocao_de_vida_cura_e_gasta() -> void:
	var s := CharacterStats.new()
	eq(s.use_potion(Items.Potion.VIDA), "Vida já está cheia.")
	s.take_damage(80)
	eq(s.use_potion(Items.Potion.VIDA), "")
	eq(s.hp, float(s.max_hp() - 80 + 50))
	eq(s.potions[Items.Potion.VIDA], Items.STARTING_POTIONS - 1)
	eq(s.use_potion(Items.Potion.VIDA), "Aguarde a recarga.", "recarga compartilhada")
	s.tick(Items.POTION_COOLDOWN)
	eq(s.use_potion(Items.Potion.VIDA), "")


func test_pocao_de_mana_nao_serve_para_vagante() -> void:
	var s := CharacterStats.new()
	eq(s.use_potion(Items.Potion.MANA), "Vagante não usa mana.")
	eq(s.potions[Items.Potion.MANA], Items.STARTING_POTIONS, "não gastou")


func test_pocao_de_estamina() -> void:
	var s := CharacterStats.new()
	s.stamina = 0
	eq(s.use_potion(Items.Potion.ESTAMINA), "")
	eq(s.stamina, 40.0)


func test_pocao_acaba() -> void:
	var s := CharacterStats.new()
	s.potions[Items.Potion.VIDA] = 0
	s.take_damage(10)
	eq(s.use_potion(Items.Potion.VIDA), "Sem poção de vida.")


func test_ataque_gasta_recurso_da_classe() -> void:
	var s := CharacterStats.new()
	var before: float = s.stamina
	eq(s.attack_block_reason(), "")
	s.spend_attack()
	eq(s.stamina, before - 6)
	eq(s.attack_block_reason(), "cooldown")
	s.tick(1.0)
	s.stamina = 0
	eq(s.attack_block_reason(), "Estamina insuficiente.")


func test_evolucao_exige_nivel_10() -> void:
	var s := CharacterStats.new()
	eq(s.evolve(GameClasses.Id.MAGO), "Volte quando chegar ao nível 10.")
	s.add_xp(Progression.total_xp_for_level(Progression.EVOLUTION_LEVEL))
	eq(s.level, Progression.EVOLUTION_LEVEL)
	check(s.can_evolve())
	eq(s.evolve(GameClasses.Id.VAGANTE), "Classe inválida.")
	eq(s.evolve(GameClasses.Id.MAGO), "")
	eq(s.class_id, GameClasses.Id.MAGO)
	eq(s.max_stamina(), 0, "mago sem estamina")
	eq(s.mana, float(s.max_mana()), "mana cheia ao evoluir")
	eq(s.evolve(GameClasses.Id.GUERREIRO), "Você já escolheu sua classe.", "escolha definitiva")


func test_morte_e_regeneracao() -> void:
	var s := CharacterStats.new()
	s.take_damage(9999)
	check(s.is_dead())
	s.tick(5.0)
	eq(s.hp, 0.0, "morto não regenera")
