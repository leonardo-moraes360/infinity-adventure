extends TestCase
## Escolha no rank 3 das básicas (story estados/003; habilidades §3.6).

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.remove_from_group("targets")
	for w: Wolf in tree.get_nodes_in_group("wolves"):
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	world.shots.set_physics_process(false)
	player.position = WorldLayout.spawn_point()


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


## Sobe a básica até o rank 3.
func _rank3(id: String) -> void:
	player.stats.level = 20
	for i: int in 3:
		eq(player.stats.rank_up(id), "", "rank de %s" % id)


func test_as_cinco_basicas_tem_duas_variantes() -> void:
	for id: String in ["golpe_firme", "rolamento", "folego", "centelha", "alento"]:
		check(Skills.has_variants(id), "%s pede escolha" % id)
		for v: String in ["a", "b"]:
			check(String(Skills.variant_def(id, v).get("nome", "")) != "", "%s.%s tem nome" % [id, v])


func test_sem_escolha_fica_no_rank_2() -> void:
	eq(Skills.value("folego", "amount", 3), Skills.value("folego", "amount", 2), "sem escolha = rank 2")
	eq(Skills.value("folego", "amount", 3, "a"), (20.0 + 20.0) * 1.5, "Fundo: rank 3 × 1,5")
	check(is_equal_approx(Skills.cooldown("folego", 3, "b"), (20.0 - 2.0) * 0.6), "Rápido: recarga −40%")
	eq(Skills.value("folego", "amount", 3, "b"), 40.0 * 0.7, "Rápido: recupera −30%")


func test_variantes_mudam_os_numeros() -> void:
	eq(Skills.value("golpe_firme", "unbalance", 3, "a"), 1.5, "Quebra-guarda")
	eq(Skills.value("golpe_firme", "knockback", 3, "b"), 2.5, "Arremesso")
	eq(Skills.value("rolamento", "distance", 3, "a"), Skills.value("rolamento", "distance", 3, "b") + 1.0, "Longo +1 m")
	eq(Skills.value("centelha", "stun", 3, "b"), 0.4, "Faísca densa")
	eq(Skills.value("centelha", "pierce_count", 3, "a"), 1.0, "Fagulha")
	eq(Skills.value("alento", "regen_s", 3, "b"), 6.0, "Brando vira Regenera")


func test_escolha_valida_no_servidor() -> void:
	eq(player.stats.choose_variant("golpe_firme", "a"), "A escolha abre no rank 3.")
	_rank3("golpe_firme")
	eq(player.stats.choose_variant("golpe_firme", "c"), "Escolha inválida.")
	eq(player.server_choose_variant("golpe_firme", "a"), "")
	eq(player.stats.variant_of("golpe_firme"), "a")
	check(player.stats.choose_variant("golpe_firme", "b") != "", "não troca sem refazer os pontos")
	eq(player.state["variantes"], {"golpe_firme": "a"}, "vai para o cliente")


func test_refazer_pontos_reabre_a_escolha() -> void:
	_rank3("golpe_firme")
	player.stats.choose_variant("golpe_firme", "b")
	player.stats.reset_skills()
	eq(player.stats.variant_of("golpe_firme"), "", "escolha apagada")


func test_ida_e_volta_pelo_banco() -> void:
	_rank3("rolamento")
	player.stats.choose_variant("rolamento", "b")
	var saved: Dictionary = player.stats.to_save()
	var back := CharacterStats.new()
	back.apply_save(saved)
	eq(back.variant_of("rolamento"), "b", "escolha preservada")
	eq(int(back.skills["rolamento"]), 3, "rank preservado")
	check(not back.skills.has(CharacterStats.VARIANTS_KEY), "chave das escolhas não vira skill")


func test_quebra_guarda_desequilibra_no_golpe() -> void:
	_rank3("golpe_firme")
	player.stats.choose_variant("golpe_firme", "a")
	var fx: Dictionary = player._skill_hit_fx("golpe_firme", 3)
	eq(fx["unbalance"], 1.5)
	player.stats.reset_skills()
	_rank3("golpe_firme")
	player.stats.choose_variant("golpe_firme", "b")
	fx = player._skill_hit_fx("golpe_firme", 3)
	check(not fx.has("unbalance"), "Arremesso não desequilibra")
	check(float(fx["knockback"]) > 2.0, "Arremesso empurra mais")


func test_alento_brando_vira_regenera() -> void:
	player.stats.class_id = GameClasses.Id.VAGANTE_GRACA
	player.server_give_class_kit()
	_rank3("alento")
	player.stats.choose_variant("alento", "b")
	player.stats.refill()
	player.stats.hp = 10
	eq(player.server_cast(player.stats.skill_bar.find("alento"), Vector2.ZERO), "")
	act(player)
	check(player.status.has(StatusEffects.Kind.REGENERA), "Regenera em vez de cura na hora")
	eq(player.stats.hp, 10.0, "não curou de uma vez")
