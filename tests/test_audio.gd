extends TestCase
## Catálogo de som (assets/audio/sfx_manifest.json) e ligação no jogo.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")
## Ids que o código toca; todos precisam existir no catálogo.
const USED_IDS: Array[StringName] = [
	&"passo_grama", &"passo_trilha", &"golpe_espada", &"disparo_flecha", &"magia_fogo",
	&"magia_luz", &"magia_sombra", &"ataque_acerto", &"ataque_erro", &"dano_jogador",
	&"morte_jogador", &"retorno_vila", &"lobo_uivo", &"lobo_rosnado", &"lobo_mordida",
	&"lobo_dano", &"lobo_morte", &"pocao_beber", &"pocao_vazia", &"item_drop", &"xp_ganho",
	&"level_up", &"classe_escolhida", &"ui_clique", &"ui_abrir", &"ui_fechar", &"ui_erro",
	&"ui_notificacao", &"amb_vila", &"amb_floresta", &"lanterna_crepitar", &"poco_agua",
]


class WarningCounter extends Logger:
	var count: int = 0
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if "amb_inexistente" in code + rationale:
			count += 1


func before_each() -> void:
	World.force_visuals = true


func after_each() -> void:
	World.force_visuals = false
	await frames(1)


func test_todos_os_ids_usados_existem() -> void:
	for id: StringName in USED_IDS:
		check(Sfx.has_sound(id), "som '%s' no catálogo" % id)


func test_ataques_de_todas_as_classes_tem_som() -> void:
	for class_id: int in GameClasses.Id.values():
		check(Player.ATTACK_SOUNDS.has(class_id), "som de ataque da classe %d" % class_id)


func test_toca_efeitos_posicionais_e_de_interface() -> void:
	check(Sfx.play(&"lobo_mordida", Vector3(30, 0, 5)) is AudioStreamPlayer3D, "posicional")
	check(Sfx.play(&"level_up") is AudioStreamPlayer, "interface")
	check(Sfx.play(&"nao_existe") == null, "id desconhecido não toca")


func test_ambiente_troca_e_loops_do_cenario() -> void:
	var world: World = WorldScene.instantiate()
	world.name = "World"
	tree.root.add_child(world)
	await frames(2)
	var loops: int = 0
	for node: Node in world.find_children("*", "AudioStreamPlayer3D", true, false):
		var p := node as AudioStreamPlayer3D
		check(p.playing, "loop do cenário tocando")
		check((p.stream as AudioStreamOggVorbis).loop, "stream em loop")
		loops += 1
	check(loops >= 7, "lanternas e poço com som (%d)" % loops)
	Sfx.set_ambience(&"amb_floresta")
	eq(Sfx.current_ambience(), &"amb_floresta")
	Sfx.set_ambience(&"amb_vila")
	eq(Sfx.current_ambience(), &"amb_vila")
	world.queue_free()


func test_ambiente_desconhecido_avisa_uma_vez_so() -> void:
	var counter := WarningCounter.new()
	OS.add_logger(counter)
	for i: int in 5:
		Sfx.set_ambience(&"amb_inexistente")
	OS.remove_logger(counter)
	eq(counter.count, 1)
