class_name QuestLive
extends RefCounted
## Passos ao vivo de um jogador (missoes §3.3, §5), no servidor: escoltar (aldeão anda uma
## rota com o jogador), defender (segundos ou ondas num raio, com crédito para quem estava no
## raio) e guiar (bicho atraído com isca da dieta até um marco, sem domar; D25).
## O estado salvo é só a contagem do passo; o resto vive aqui e some ao sair (o passo volta
## ao início ao entrar, Quests.reset_live_steps). Limites em data/missoes/_regras.json.

var player: Player
## id -> {node: Villager, far: float, back_at: float}
var _escort: Dictionary = {}
## id -> {out: float, acc: float, inside_once: bool}
var _defend: Dictionary = {}
## id -> Animal atraído
var _lure: Dictionary = {}


func _init(p: Player) -> void:
	player = p


## Avança os passos ao vivo (`dt` s desde a última vez, `now` relógio em s). Devolve as
## missões cujo progresso mudou.
func tick(dt: float, now: float) -> Array[String]:
	var out: Array[String] = []
	var steps: Dictionary = Quests.live_steps(player.stats.quests)
	for id: String in _escort.keys():
		if not steps.has(id) or steps[id]["type"] != "escoltar":
			_drop_escort(id)
	for id: String in _lure.keys():
		if not steps.has(id) or steps[id]["type"] != "guiar":
			_release(id)
	for id: String in steps:
		var goal: Dictionary = steps[id]
		var moved: bool = false
		match String(goal["type"]):
			"escoltar":
				moved = _tick_escort(id, goal, dt, now)
			"defender":
				moved = _tick_defend(id, goal, dt)
			"guiar":
				moved = _tick_guide(id, goal)
		if moved:
			out.append(id)
	return out


## Saiu do jogo: tira o escoltado e solta os bichos atraídos.
func clear() -> void:
	for id: String in _escort.keys():
		_drop_escort(id)
	for id: String in _lure.keys():
		_release(id)


# --- Escoltar ---------------------------------------------------------------------------

func _tick_escort(id: String, goal: Dictionary, dt: float, now: float) -> bool:
	var r: Dictionary = Quests.live_rules("escolta")
	var e: Dictionary = _escort.get(id, {"node": null, "far": 0.0, "back_at": 0.0})
	_escort[id] = e
	var v: Villager = e["node"] if is_instance_valid(e["node"]) else null
	if v == null:
		if now < float(e["back_at"]):
			return false
		v = _spawn_escort(id, goal)
		e["node"] = v
		e["far"] = 0.0
		return v != null
	if v.escort_dead:
		_fail_escort(id, "%s caiu. A escolta recomeça do ponto de partida." % v.display_name(), now)
		return true
	if v.escort_done:
		_drop_escort(id)
		Quests.add_progress(player.stats.quests, id, 1)
		player.notify("%s chegou em segurança." % Villager.KINDS.get(String(goal["what"]), ["", "A escolta"])[1])
		return true
	if v.position.distance_to(player.position) > float(r.get("falha_tiles", 25)):
		e["far"] = float(e["far"]) + dt
		if float(e["far"]) >= float(r.get("falha_s", 20)):
			_fail_escort(id, "Você deixou %s para trás. Volta ao ponto de partida." % v.display_name(), now)
			return true
	else:
		e["far"] = 0.0
	return false


func _spawn_escort(id: String, goal: Dictionary) -> Villager:
	var pts: Array = Quests.step_points(goal)
	var world: World = World.find(player)
	if pts.size() < 2 or world == null:
		return null
	var v: Villager = World.VillagerScene.instantiate()
	v.name = "Escolta_%d_%s" % [player.peer_id, id]
	v.kind = String(goal["what"])
	v.escort_owner = player
	v.escort_line = String(goal.get("fala", ""))
	v.position = WorldLayout.cell_center(floori(pts[0].x), floori(pts[0].y))
	v.home = v.position
	for i: int in range(1, pts.size()):
		v.escort_route.append(WorldLayout.cell_center(floori(pts[i].x), floori(pts[i].y)))
	world.villagers.add_child(v, true)
	return v


func _fail_escort(id: String, text: String, now: float) -> void:
	_drop_escort(id)
	_escort[id] = {"node": null, "far": 0.0, "back_at": now + float(Quests.live_rules("escolta").get("volta_s", 30))}
	Quests.fail_step(player.stats.quests, id)
	player.notify(text)
	player.cue(&"ui_erro")


func _drop_escort(id: String) -> void:
	var e: Dictionary = _escort.get(id, {})
	if is_instance_valid(e.get("node")):
		(e["node"] as Node).queue_free()
	_escort.erase(id)


# --- Defender ---------------------------------------------------------------------------

func _tick_defend(id: String, goal: Dictionary, dt: float) -> bool:
	var r: Dictionary = Quests.live_rules("defender")
	var pts: Array = Quests.step_points(goal)
	if pts.is_empty():
		return false
	var center: Vector2 = pts[0]
	var rad: float = float(goal["raio"]) if float(goal["raio"]) > 0.0 else float(r.get("raio_tiles", 6))
	var d: Dictionary = _defend.get(id, {"out": 0.0, "acc": 0.0, "inside_once": false})
	_defend[id] = d
	var inside: bool = _inside(player, center, rad)
	var quests: Dictionary = player.stats.quests
	if not inside:
		if d["inside_once"]:
			d["out"] = float(d["out"]) + dt
			if float(d["out"]) >= float(r.get("fora_s", 10)) and int(quests[id].get("count", 0)) > 0:
				Quests.fail_step(quests, id)
				d["out"] = 0.0
				d["acc"] = 0.0
				d["inside_once"] = false
				player.notify("Você saiu do posto. A defesa recomeça.")
				player.cue(&"ui_erro")
				return true
		return false
	d["out"] = 0.0
	d["inside_once"] = true
	if int(goal["ondas"]) <= 0:  # T segundos no raio
		d["acc"] = float(d["acc"]) + dt
		var whole: int = floori(float(d["acc"]))
		if whole <= 0:
			return false
		d["acc"] = float(d["acc"]) - whole
		var done: bool = Quests.add_progress(quests, id, whole)
		if done:
			_defend.erase(id)
		return done  # os segundos aparecem no rastreador; só grava ao cumprir
	return _tick_waves(id, goal, center, rad)


## Ondas: a primeira pessoa no raio chama a onda; ao cair o último bicho, cada jogador com
## o mesmo passo dentro do raio ganha a onda (crédito em grupo).
func _tick_waves(id: String, goal: Dictionary, center: Vector2, rad: float) -> bool:
	var world: World = World.find(player)
	var key: String = Quests.defense_key(id, player.stats.quests)
	var w: Dictionary = world.quest_defenses.get(key, {"mobs": [], "spawned": false})
	world.quest_defenses[key] = w
	if not w["spawned"]:
		_spawn_wave(world, w, goal, center)
		return false
	for m: Variant in w["mobs"]:
		if is_instance_valid(m) and not (m as Node3D).is_dead():
			return false
	w["mobs"] = []
	w["spawned"] = false
	var moved: bool = false
	for p: Player in player.get_tree().get_nodes_in_group("players"):
		var q: Dictionary = p.stats.quests
		if Quests.state_of(q, id) != Quests.ACTIVE or Quests.defense_key(id, q) != key or not _inside(p, center, rad):
			continue
		Quests.add_progress(q, id, 1)
		p.stats.progressed.emit()
		p.notify(Quests.tracker_line(q, id, p.inventory.count))
		moved = moved or p == player
	if Quests.goal_of(player.stats.quests, id)["type"] != "defender":
		world.quest_defenses.erase(key)
	return moved


func _spawn_wave(world: World, w: Dictionary, goal: Dictionary, center: Vector2) -> void:
	var spread: float = float(Quests.live_rules("defender").get("onda_raio_tiles", 4))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in _wave_size(goal):
		var a: Animal = World.AnimalScene.instantiate()
		a.name = "Onda_%s_%d_%d" % [String(goal["what"]), Time.get_ticks_msec(), i]
		a.species = String(goal["what"])
		var ang: float = rng.randf() * TAU
		var p := Vector3(center.x + cos(ang) * spread, 0.0, center.y + sin(ang) * spread)
		a.position = p if WorldLayout.is_walkable(p) else Vector3(center.x, 0.0, center.y)
		a.home = a.position
		a.respawns = false
		world.monsters.add_child(a, true)
		a._target = player  # vem para cima de quem defende
		w["mobs"].append(a)
	w["spawned"] = true


func _wave_size(goal: Dictionary) -> int:
	return maxi(1, int(goal.get("por_onda", 2)))


static func _inside(p: Node3D, center: Vector2, rad: float) -> bool:
	return Vector2(p.position.x, p.position.z).distance_to(center) <= rad


# --- Guiar ------------------------------------------------------------------------------

func _tick_guide(id: String, goal: Dictionary) -> bool:
	var r: Dictionary = Quests.live_rules("guiar")
	var species: String = String(goal["what"])
	var bait: String = _bait(species)
	var a: Animal = _lure.get(id) if is_instance_valid(_lure.get(id)) else null
	if a == null:
		_lure.erase(id)
		if bait == "":
			return false
		a = _find_animal(species, float(r.get("isca_tiles", 4)))
		if a == null:
			return false
		a.lured_by = player
		_lure[id] = a
		player.notify("%s sente o cheiro de %s e vem atrás de você." % [a.display_name(), Items.display_name(bait).to_lower()])
		return false
	if a.is_dead() or bait == "" or a.position.distance_to(player.position) > float(r.get("solta_tiles", 10)):
		_release(id)
		player.notify("%s perdeu o interesse." % a.display_name())
		return false
	var pts: Array = Quests.step_points(goal)
	var mark: float = float(goal["raio"]) if float(goal["raio"]) > 0.0 else float(r.get("marco_tiles", 3))
	if not pts.is_empty() and Vector2(a.position.x, a.position.z).distance_to(pts[0]) <= mark:
		var snap: Array = player.inventory.snapshot()
		if Session.commit_inventory(player, player.inventory.remove(bait, 1), snap):
			player.send_inventory()
		_release(id)
		Quests.add_progress(player.stats.quests, id, 1)
		player.notify("%s comeu a isca e ficou no lugar." % a.display_name())
		return true
	return false


## Item do inventário que serve de isca para a espécie (a mesma comida que doma, Pets.eats).
func _bait(species: String) -> String:
	for it: Variant in player.inventory.slots:
		if it != null and Pets.eats(species, String(it["def"])):
			return String(it["def"])
	return ""


func _find_animal(species: String, radius: float) -> Animal:
	var best: Animal = null
	var best_d: float = radius
	for n: Node in World.find(player).monsters.get_children():
		if n is Animal and (n as Animal).species == species and not (n as Animal).is_dead() and (n as Animal).lured_by == null:
			var d: float = (n as Animal).position.distance_to(player.position)
			if d <= best_d:
				best_d = d
				best = n
	return best


func _release(id: String) -> void:
	var a: Variant = _lure.get(id)
	if is_instance_valid(a):
		(a as Animal).lured_by = null
		(a as Animal).home = (a as Animal).position
	_lure.erase(id)
