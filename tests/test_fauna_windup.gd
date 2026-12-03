extends TestCase
## Preparo publicado do lobo e dos animais (story fauna/001; bestiário §3.3, §4, §8 itens
## 4 e 5): para, vira, publica `action`, morde no fim do preparo só a ≤ alcance × 1,15.

const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")

var world: World
var player: Player
var wolf: Wolf
var events: Array[Dictionary] = []


func before_each() -> void:
	Session.start_server(":memory:")
	world = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = true
	tree.root.add_child(world)
	await frames(2)
	player = world.get_player(1)
	player.set_physics_process(false)
	for w: Wolf in tree.get_nodes_in_group("wolves"):
		w.set_physics_process(false)
		w.position = Vector3(-100, 0, -100)
	for a: Node in tree.get_nodes_in_group("animals"):
		a.set_physics_process(false)
		a.position = Vector3(-120, 0, -120)
	wolf = tree.get_nodes_in_group("wolves")[0]
	wolf.position = player.position + Vector3(0.9, 0, 0)
	wolf.home = wolf.position
	events.clear()
	world.combat_feed.hit_confirmed.connect(func(e: Dictionary) -> void: events.append(e))


func after_each() -> void:
	world.queue_free()
	await frames(1)
	Session.stop_server()


## Avança lobo e jogador juntos (a mordida é resolvida no relógio do jogador, depois de w).
func _tick_wolf(n: int) -> void:
	for i: int in n:
		wolf._server_tick(1.0 / NetConfig.TICK_HZ)
		player._server_tick(1.0 / NetConfig.TICK_HZ)


func test_preparo_do_lobo_dura_0_45_s() -> void:
	var hp0: float = player.stats.hp
	_tick_wolf(1)
	check(wolf.attack.busy(), "começou a preparar")
	eq(wolf.action[ActionView.WINDUP], Ticks.from_s(0.45), "windup publicado = 0,45 s em ticks")
	eq(wolf.moving, false, "parado no preparo")
	var windup_until: int = wolf.action[ActionView.START] + wolf.action[ActionView.WINDUP]
	_tick_wolf(Ticks.from_s(0.45) - 1)
	eq(player.stats.hp, hp0, "um tick antes do fim: nada")
	_tick_wolf(1)
	eq(wolf.attack.tick, windup_until)
	check(player.stats.hp < hp0, "mordeu no fim do preparo + w (host, RTT 0: 1 tick)")
	await frames(1)
	eq(events.size(), 1, "exatamente um HitEvent")
	if not events.is_empty():
		eq(events[0]["kind"], HitEvent.Kind.INIMIGO)
		eq(events[0]["material"], Wolf.MATERIAL, "material da espécie")


func test_sair_do_alcance_no_preparo_escapa() -> void:
	var hp0: float = player.stats.hp
	_tick_wolf(1)
	player.position = wolf.position + Vector3(Wolf.ATTACK_RANGE * 1.15 + 0.1, 0, 0)
	_tick_wolf(Ticks.from_s(0.45))
	eq(player.stats.hp, hp0, "fora de ×1,15 no fim: sem dano")
	# Dentro de ×1,15 (mas além do alcance de começar) ainda pega.
	wolf._attack_cd = 0.0
	player.position = wolf.position + Vector3(0.9, 0, 0)
	_tick_wolf(1)
	player.position = wolf.position + Vector3(Wolf.ATTACK_RANGE * 1.1, 0, 0)
	_tick_wolf(Ticks.from_s(0.45) + 1)
	check(player.stats.hp < hp0, "a ×1,1 do alcance ainda morde")


func test_morte_no_preparo_cancela() -> void:
	var hp0: float = player.stats.hp
	_tick_wolf(1)
	wolf.server_take_damage(999, player)
	_tick_wolf(Ticks.from_s(0.45) + 2)
	eq(player.stats.hp, hp0, "morreu no preparo: não morde")
	check(wolf.action[ActionView.FLAGS] & ActionRunner.FLAG_CANCELLED != 0, "campo marca cancelado")


func test_animais_leem_o_preparo_da_especie() -> void:
	eq(float(Fauna.SPECIES["javali"]["windup"]), 0.8, "bruto")
	eq(float(Fauna.SPECIES["urso"]["windup"]), 1.0, "patada")
	eq(float(Fauna.SPECIES["cobra"].get("windup", Fauna.DEFAULT_WINDUP)), 0.5, "padrão")
	var boar: Animal = null
	for a: Node in tree.get_nodes_in_group("animals"):
		if a.species == "javali":
			boar = a
	if boar == null:
		return  # mapa de teste sem javali: o resto já valida os dados
	boar.position = player.position + Vector3(0.9, 0, 0)
	boar.home = boar.position
	boar._target = player
	var hp0: float = player.stats.hp
	for i: int in Ticks.from_s(0.8):
		boar._server_tick(1.0 / NetConfig.TICK_HZ)
	eq(player.stats.hp, hp0, "ainda no preparo de 0,8 s")
	for i: int in 2:
		boar._server_tick(1.0 / NetConfig.TICK_HZ)
		player._server_tick(1.0 / NetConfig.TICK_HZ)
	check(player.stats.hp < hp0, "javali atacou no fim do preparo")
