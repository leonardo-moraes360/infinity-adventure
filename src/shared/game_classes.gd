class_name GameClasses
extends RefCounted
## Definição das classes jogáveis: recursos usados, atributos e evolução.
##
## Universo Magicless (design/game-brief.md): a Graça é de nascimento e não muda.
## Todo personagem começa como Vagante. Sem Graça: Vagante de estamina, evolui para
## Guerreiro ou Arqueiro. Com Graça: Vagante de mana com magias básicas (VAGANTE_GRACA,
## mostrado também como "Vagante"), evolui para Mago, Curador ou Invocador.
## Nenhuma classe usa os dois recursos.

## Os valores são gravados no banco: só acrescente no fim.
enum Id { VAGANTE, GUERREIRO, MAGO, ARQUEIRO, CURADOR, INVOCADOR, VAGANTE_GRACA }
enum ResourceKind { STAMINA, MANA }

## Classe de partida de cada nascimento: false = sem Graça, true = com Graça.
const START_CLASS: Dictionary = {false: Id.VAGANTE, true: Id.VAGANTE_GRACA}

## Para quais classes cada classe de partida evolui, na ordem mostrada ao jogador.
const EVOLUTIONS: Dictionary = {
	Id.VAGANTE: [Id.GUERREIRO, Id.ARQUEIRO],
	Id.VAGANTE_GRACA: [Id.MAGO, Id.CURADOR, Id.INVOCADOR],
}

## Atributos por classe. Valores de nível 1; *_per_level soma a cada nível acima do 1.
const DEFS: Dictionary = {
	Id.VAGANTE: {
		"grace": false,
		"name": "Vagante",
		"description": "Nasceu sem Graça. Andarilho sem ofício, luta com o que tem e usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 100, "hp_per_level": 10,
		"max_resource": 60, "resource_per_level": 4,
		"attack": 8, "attack_per_level": 1,
		"range": 1.6, "cooldown": 0.6, "cost": 6,
		"speed": 4.0,
	},
	Id.GUERREIRO: {
		"grace": false,
		"name": "Guerreiro",
		"description": "Corpo a corpo, muita vida e golpes fortes. Usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 150, "hp_per_level": 15,
		"max_resource": 80, "resource_per_level": 5,
		"attack": 12, "attack_per_level": 1.5,
		"range": 1.8, "cooldown": 0.7, "cost": 8,
		"speed": 4.0,
	},
	Id.MAGO: {
		"grace": true,
		"name": "Mago",
		"description": "Ataca de longe com magia de alto dano. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 90, "hp_per_level": 8,
		"max_resource": 100, "resource_per_level": 8,
		"attack": 16, "attack_per_level": 2,
		"range": 6.0, "cooldown": 1.0, "cost": 10,
		"speed": 3.8,
	},
	Id.ARQUEIRO: {
		"grace": false,
		"name": "Arqueiro",
		"description": "Flechas de longa distância e boa mobilidade. Usa estamina.",
		"resource": ResourceKind.STAMINA,
		"max_hp": 110, "hp_per_level": 10,
		"max_resource": 90, "resource_per_level": 5,
		"attack": 11, "attack_per_level": 1.25,
		"range": 7.0, "cooldown": 0.8, "cost": 7,
		"speed": 4.4,
	},
	Id.CURADOR: {
		"grace": true,
		"name": "Curador",
		"description": "Dano baixo, mas cada ataque cura a si mesmo. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 100, "hp_per_level": 9,
		"max_resource": 110, "resource_per_level": 9,
		"attack": 16, "attack_per_level": 1.5,
		"range": 5.0, "cooldown": 0.8, "cost": 8,
		"speed": 3.8,
		"heal_on_attack": 6,
	},
	Id.INVOCADOR: {
		"grace": true,
		"name": "Invocador",
		"description": "Conjura espíritos para ferir à distância. Usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 95, "hp_per_level": 8,
		"max_resource": 100, "resource_per_level": 8,
		"attack": 12, "attack_per_level": 2,
		"range": 6.0, "cooldown": 0.9, "cost": 9,
		"speed": 3.8,
	},
	Id.VAGANTE_GRACA: {
		"grace": true,
		"name": "Vagante",
		"description": "Nasceu com Graça. Andarilho que conhece magias básicas e simples; usa mana.",
		"resource": ResourceKind.MANA,
		"max_hp": 90, "hp_per_level": 9,
		"max_resource": 80, "resource_per_level": 6,
		"attack": 8, "attack_per_level": 1,
		"range": 5.0, "cooldown": 0.75, "cost": 6,
		"speed": 3.9,
	},
}

## Tipos de arma que cada classe pode usar (D15). Cada tipo tem a camada
## personagens/arma/<tipo>_<m|f>.png.
const WEAPONS: Dictionary = {
	Id.VAGANTE: ["porrete", "adagas"],
	Id.GUERREIRO: ["espada_escudo", "machado", "lanca", "porrete"],
	Id.MAGO: ["cajado", "orbe"],
	Id.ARQUEIRO: ["arco", "besta", "adagas"],
	Id.CURADOR: ["cajado_folha", "cajado", "livro"],
	Id.INVOCADOR: ["livro", "orbe"],
	Id.VAGANTE_GRACA: ["cajado", "orbe"],
}


static func can_use_weapon(id: int, weapon_type: String) -> bool:
	return weapon_type in WEAPONS.get(id, [])


## Regeneração por segundo (classes §3.1, F1, F3; provisórios).
const HP_REGEN: float = 1.0
## Mana: 3/s; em Calma (CALM_DELAY s sem gastar), 9/s.
const MANA_REGEN: float = 3.0
const MANA_REGEN_CALM: float = 9.0
const CALM_DELAY: float = 1.5
## Estamina: 14/s depois de STAMINA_REGEN_DELAY s sem gastar.
const STAMINA_REGEN: float = 14.0
const STAMINA_REGEN_DELAY: float = 0.6
## Exausto (estamina a 0): dura isto, movimento ×EXHAUSTED_SPEED, próximo básico sem custo.
const EXHAUSTED_TIME: float = 1.2
const EXHAUSTED_SPEED: float = 0.7
## Básico com Graça custa a metade com a mana abaixo desta fração.
const GRACE_LOW_MANA: float = 0.2
## Circuito usado com a Carga cheia: efeito ×(1 + isto) ("transbordar").
const OVERFLOW_BONUS: float = 0.25
## Piso do multiplicador de clima no recurso (F1b/F3b).
const CLIMATE_RESOURCE_MIN: float = 0.8


static func get_def(id: int) -> Dictionary:
	return DEFS[id]


static func display_name(id: int) -> String:
	return DEFS[id]["name"]


static func uses_mana(id: int) -> bool:
	return DEFS[id]["resource"] == ResourceKind.MANA


static func uses_stamina(id: int) -> bool:
	return DEFS[id]["resource"] == ResourceKind.STAMINA


static func max_hp(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return d["max_hp"] + d["hp_per_level"] * (level - 1)


static func max_resource(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return d["max_resource"] + d["resource_per_level"] * (level - 1)


## Ataque no nível (classes F9): round(ataque_1 + por_nível × (L − 1)); por_nível pode ser fracionário.
static func attack(id: int, level: int) -> int:
	var d: Dictionary = DEFS[id]
	return roundi(float(d["attack"]) + float(d["attack_per_level"]) * (level - 1))


## Se a classe é de quem nasceu com Graça.
static func has_grace(id: int) -> bool:
	return bool(DEFS[id]["grace"])


## Classe de partida para quem nasce com ou sem Graça.
static func start_class(grace: bool) -> int:
	return START_CLASS[grace]


## Se é uma classe de partida (Vagante, com ou sem Graça), que ainda pode evoluir.
static func is_start_class(id: int) -> bool:
	return EVOLUTIONS.has(id)


## Classes para as quais `from` pode evoluir (vazio se já evoluiu).
static func evolutions_of(from: int) -> Array:
	return EVOLUTIONS.get(from, [])


## Se `id` é a evolução de alguma classe de partida.
static func is_evolution(id: int) -> bool:
	for from: int in EVOLUTIONS:
		if id in EVOLUTIONS[from]:
			return true
	return false
