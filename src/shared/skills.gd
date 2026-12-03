class_name Skills
extends RefCounted
## Skills (D5, D6, D8): definições estáticas, iguais no cliente e no servidor.
##
## Árvore por classe: cada nível do personagem dá 1 ponto; cada ponto sobe uma skill liberada
## um rank (1 a MAX_RANK). As básicas do Vagante continuam depois da evolução (D6).
## O efeito é aplicado no servidor (Player.server_cast); aqui só ficam números e textos.

const MAX_RANK: int = 5
## Slots da barra: Q, E, R, F e, com Shift, mais 4 (D8).
const BAR_SIZE: int = 8
const BAR_KEYS: Array[String] = ["Q", "E", "R", "F", "⇧Q", "⇧E", "⇧R", "⇧F"]
## Refazer os pontos com o Mestre de Classes (D5).
const RESPEC_PRICE: int = 100

## id -> {name, class (GameClasses.Id; VAGANTE = básica de todos), level (liberação),
## cost (recurso), cooldown (s, rank 1), cooldown_per_rank (s a menos por rank),
## effect, desc, e os números do efeito}
const DEFS: Dictionary = {
	"golpe_firme": {
		"name": "Golpe firme", "class": GameClasses.Id.VAGANTE, "level": 1,
		"cost": 10, "cooldown": 4.0, "cooldown_per_rank": 0.3,
		"effect": "golpe", "mult": 1.5, "mult_per_rank": 0.1,
		"desc": "Golpe com a arma na direção da mira: 150% do dano (+10% por rank).",
	},
	"rolamento": {
		"name": "Rolamento", "class": GameClasses.Id.VAGANTE, "level": 3,
		"cost": 15, "cooldown": 6.0, "cooldown_per_rank": 0.5,
		"effect": "esquiva", "distance": 3.0, "distance_per_rank": 0.2, "invuln": 0.4,
		"desc": "Rola para a direção da mira e não leva dano durante o rolamento.",
	},
	"folego": {
		"name": "Fôlego", "class": GameClasses.Id.VAGANTE, "level": 6,
		"cost": 0, "cooldown": 20.0, "cooldown_per_rank": 1.0,
		"effect": "recupera", "amount": 20, "amount_per_rank": 10,
		"desc": "Recupera estamina ou mana na hora (20, +10 por rank).",
	},
}


static func exists(id: String) -> bool:
	return DEFS.has(id)


static func display_name(id: String) -> String:
	return DEFS[id]["name"] if DEFS.has(id) else id


## Skills que a classe pode aprender: as básicas do Vagante + as da própria classe.
static func for_class(class_id: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in DEFS:
		var c: int = int(DEFS[id]["class"])
		if c == GameClasses.Id.VAGANTE or c == class_id:
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		return [int(DEFS[a]["class"]), int(DEFS[a]["level"])] < [int(DEFS[b]["class"]), int(DEFS[b]["level"])])
	return out


## Pontos que o nível dá (1 por nível).
static func points_for_level(level: int) -> int:
	return level


static func spent(ranks: Dictionary) -> int:
	var n: int = 0
	for id: String in ranks:
		n += int(ranks[id])
	return n


## Motivo para não poder subir a skill um rank, ou "".
static func rank_up_block(id: String, class_id: int, level: int, ranks: Dictionary) -> String:
	if not DEFS.has(id):
		return "Skill desconhecida."
	if not id in for_class(class_id):
		return "Sua classe não aprende %s." % display_name(id)
	if level < int(DEFS[id]["level"]):
		return "%s libera no nível %d." % [display_name(id), int(DEFS[id]["level"])]
	if int(ranks.get(id, 0)) >= MAX_RANK:
		return "%s já está no rank máximo." % display_name(id)
	if spent(ranks) >= points_for_level(level):
		return "Sem pontos de skill. Ganhe um nível."
	return ""


static func cooldown(id: String, rank: int) -> float:
	var d: Dictionary = DEFS[id]
	return maxf(0.5, float(d["cooldown"]) - float(d.get("cooldown_per_rank", 0.0)) * (rank - 1))


## Valor do efeito no rank: base + por_rank × (rank - 1).
static func value(id: String, key: String, rank: int) -> float:
	var d: Dictionary = DEFS[id]
	return float(d.get(key, 0.0)) + float(d.get(key + "_per_rank", 0.0)) * (rank - 1)


static func icon(id: String) -> Texture2D:
	var path: String = "res://assets/art/skills/%s.png" % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Barra vazia.
static func empty_bar() -> Array:
	var out: Array = []
	out.resize(BAR_SIZE)
	out.fill("")
	return out
