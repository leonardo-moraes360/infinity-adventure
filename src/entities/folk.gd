class_name Folk
extends Node3D
## Humanoide de um povo (bestiário §3.8, V5): não é besta nem entra em SpawnTables; vive num
## acampamento ligado a missões. Luta corpo a corpo e, a 0 de vida, SE RENDE: ajoelha, sai de
## "targets" e fica imune. Quem o feriu decide Poupar ou Executar (caixa da rendição, Surrender).
## Sem escolha em 20 s, ou com quem o feriu a mais de 12 tiles, conta como poupar.
## Poupar: tributo, foge para o acampamento e o próximo encontro ali começa em alerta.
## Executar: drop do corpo + 1 objeto pessoal. Depois de 3 execuções no mesmo acampamento, os
## membros param de se render. O servidor simula; o cliente desenha.

signal died

const DATA_DIR: String = "res://data/povos/"

## Acampamentos: id -> {executions, alert}. Um por servidor (estado em memória).
static var camps: Dictionary = {}

## Replicados.
@export var povo: String = "goblins"
@export var hp: int = 50
@export var kneeling: bool = false
@export var facing: int = Dir8.S
@export var moving: bool = false

var camp: String = "acampamento"
var species: String = "goblin"
var max_hp: int = 50
var damage: int = 8
var xp_reward: int = 30
var potion_drop_chance: float = 0.0
var hit_material: int = HitEvent.Mat.CARNE
var status: StatusEffects = StatusEffects.new()
var motion: Motion = Motion.new()
var home: Vector3 = Vector3.ZERO
var respawns: bool = false
var surrender: Surrender
var hitters: PackedInt32Array = []
var _target: Node3D
var _cd: float = 0.0
var _windup: float = 0.0
var _fleeing: bool = false
var _visual: MeshInstance3D


static func def_of(people: String) -> Dictionary:
	return Catalog.load_json(DATA_DIR + people + ".json")


func _ready() -> void:
	add_to_group("targets")
	add_to_group("folk")
	var d: Dictionary = def_of(povo)
	species = String(d.get("especie", povo))
	max_hp = int(d.get("hp", 50))
	hp = max_hp
	damage = int(d.get("damage", 8))
	xp_reward = int(d.get("xp", 30))
	if home == Vector3.ZERO:
		home = position
	camps.get_or_add(camp, {"executions": 0, "alert": false})
	if World.visuals_enabled():
		_visual = MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.25
		cap.height = 1.0
		_visual.mesh = cap
		_visual.position = Vector3(0, 0.5, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#6f8a4a")
		_visual.material_override = mat
		add_child(_visual)


func display_name() -> String:
	return String(def_of(povo).get("nome", "Goblin"))


## Rendido ou morto não é alvo.
func is_dead() -> bool:
	return hp <= 0


## Vale "Executar" agora e daqui para frente se rende? (3 execuções no acampamento: luta até a morte.)
func surrenders() -> bool:
	return int(camps.get(camp, {}).get("executions", 0)) < int(def_of(povo).get("execucoes_para_lutar", 3))


## Há NPC da vila a até 15 tiles? (só então a vila fica sabendo da execução; V23)
func village_witness() -> bool:
	var world: World = World.find(self)
	return world != null and world.nearest_villager(position, float(def_of(povo).get("testemunha_vila_tiles", 15.0))) != null


## Dano. Rendido é imune (golpe comum ou pesado não executa). A 0 de vida, se rende: dá a XP a
## quem derrubou e abre a escolha; ou, depois de 3 execuções no acampamento, morre lutando.
func server_take_damage(amount: int, attacker: Node3D) -> bool:
	if kneeling or hp <= 0:
		return false
	if attacker is Player and not (attacker as Player).peer_id in hitters:
		hitters.append((attacker as Player).peer_id)
	if attacker != null:
		_target = attacker
	hp = maxi(0, hp - amount)
	if hp > 0:
		return false
	if not surrenders():
		died.emit()
		return true  # luta até a morte: abate normal, sem objeto pessoal
	hp = 1  # vivo, rendido
	kneeling = true
	moving = false
	_windup = 0.0
	remove_from_group("targets")
	surrender = Surrender.new(povo, hitters)
	if attacker is Player:
		(attacker as Player).server_grant_xp(xp_reward)  # a XP é a mesma nos dois fins (§3.8)
	return false


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		server_tick(delta)
	if _visual:
		_visual.scale = Vector3(1, 0.6, 1) if kneeling else Vector3.ONE
		_visual.position.y = 0.3 if kneeling else 0.5


## Um passo do servidor.
func server_tick(delta: float) -> void:
	if _fleeing:
		_tick_flee(delta)
		return
	if kneeling:
		_tick_surrender(delta)
		return
	if hp <= 0:
		return
	_cd = maxf(0.0, _cd - delta)
	var d: Dictionary = def_of(povo)
	if _windup > 0.0:
		_windup -= delta
		if _windup <= 0.0 and _target is Player and is_instance_valid(_target):
			(_target as Player).server_incoming_bite(self, float(damage), float(d.get("alcance", 1.2)))
		return
	if _target == null or not is_instance_valid(_target):
		_target = _nearest_player(float(d.get("aggro", 6.0)) * (float(d.get("alerta_k", 1.3)) if bool(camps[camp]["alert"]) else 1.0))
	if _target == null:
		moving = false
		return
	var to: Vector3 = _target.position - position
	to.y = 0
	facing = Dir8.from_world(to)
	if to.length() > float(d.get("alcance", 1.2)):
		moving = true
		position = WorldLayout.slide(position, to.normalized() * float(d.get("velocidade", 2.2)) * delta, 0.25)
	elif _cd <= 0.0:
		moving = false
		_windup = float(d.get("preparo", 0.5))
		_cd = float(d.get("recarga", 1.6)) + _windup


func _nearest_player(r: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = r
	for p: Node in get_tree().get_nodes_in_group("players"):
		var pl: Player = p as Player
		if pl != null and pl.stats != null and not pl.stats.is_dead() and pl.position.distance_to(position) <= best_d:
			best_d = pl.position.distance_to(position)
			best = pl
	return best


## Janela da rendição: sem escolha em 20 s, ou com todos que feriram longe (> 12 tiles), caídos ou
## fora do jogo, conta como poupar.
func _tick_surrender(delta: float) -> void:
	if surrender.outcome != "":
		return
	var world: World = World.find(self)
	var anyone: bool = false
	for peer: int in surrender.hitters:
		var p: Player = world.get_player(peer) if world else null
		if p != null and not p.stats.is_dead() and p.position.distance_to(position) <= float(def_of(povo).get("fuga_m", 12.0)):
			anyone = true
	if surrender.tick(delta) or not anyone:
		if surrender.outcome == "":
			surrender.outcome = Surrender.OMIT
		_finish()


## Fecha a rendição: objetivos de quem feriu (por um deles, se houver) e a reação do povo.
func _finish() -> void:
	var world: World = World.find(self)
	for peer: int in surrender.hitters:
		var p: Player = world.get_player(peer) if world else null
		if p != null:
			p.server_finish_surrender(self)  # chama on_surrender_done
			return
	on_surrender_done(surrender.outcome)


## Depois da escolha (Player.server_finish_surrender chama): poupar dá tributo e foge;
## executar solta o corpo e o objeto pessoal e conta no acampamento.
func on_surrender_done(outcome: String) -> void:
	var world: World = World.find(self)
	var d: Dictionary = def_of(povo)
	var owners := PackedInt32Array([surrender.decided_by]) if surrender.decided_by != 0 else surrender.hitters
	if outcome == Surrender.EXECUTE:
		camps[camp]["executions"] = int(camps[camp]["executions"]) + 1
		hp = 0
		kneeling = false
		if world:
			for m: Array in d.get("corpo", {}).get("materiais", []):
				if randf() < float(m[2]):
					world.drop_item(Items.new_instance(String(m[0]), int(m[1])), position, owners)
			world.drop_item(Items.new_instance(String(d.get("objeto_pessoal", "presa_rendido")), 1), position, owners)
		died.emit()
		queue_free()
		return
	camps[camp]["alert"] = true  # o poupado avisa o acampamento
	if world:  # tributo (economia §4.6): 1 material do povo + ouro, nunca equipamento
		var ev: float = _corpse_ev(d)
		var mat: String = String(d.get("tributo_material", "couro"))
		for pair: Array in Tribute.roll(ev, mat, Economy.value(mat)):
			if int(pair[1]) > 0:
				world.drop_item(Items.new_instance(String(pair[0]), int(pair[1])), position, owners)
	_fleeing = true
	kneeling = false


func _corpse_ev(d: Dictionary) -> float:
	var g: Array = d.get("corpo", {}).get("ouro", [0, 0])
	var mats: Array = []
	for m: Array in d.get("corpo", {}).get("materiais", []):
		mats.append([float(m[2]), Economy.value(String(m[0])) * int(m[1])])
	return Tribute.ev_body((float(g[0]) + float(g[1])) / 2.0, 0.0, 0.0, mats)


## Poupado: corre de volta ao acampamento e some.
func _tick_flee(delta: float) -> void:
	var to: Vector3 = home - position
	to.y = 0
	if to.length() < 0.5:
		queue_free()
		return
	moving = true
	position = WorldLayout.slide(position, to.normalized() * 3.0 * delta, 0.25)
