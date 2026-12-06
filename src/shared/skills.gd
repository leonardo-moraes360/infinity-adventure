class_name Skills
extends RefCounted
## Skills (D5, D6, D8): definições estáticas, iguais no cliente e no servidor.
##
## Árvore por classe: cada nível do personagem dá 1 ponto; cada ponto sobe uma skill liberada
## um rank (1 a MAX_RANK). As básicas (classe VAGANTE) valem para todos; as magias básicas
## (classe VAGANTE_GRACA) valem para quem nasceu com Graça. As duas continuam depois da
## evolução (D6). As da classe liberam a partir do nível de evolução (15, 18, 22 e 26).
## O efeito é aplicado no servidor (Player.server_cast); aqui só ficam números e textos.

const MAX_RANK: int = 5
## Slots da barra: Q, E, R, F e, com Shift, mais 4 (D8).
const BAR_SIZE: int = 8
const BAR_KEYS: Array[String] = ["Q", "E", "R", "F", "⇧Q", "⇧E", "⇧R", "⇧F"]
## Refazer os pontos com o Mestre de Classes (D5).
const RESPEC_PRICE: int = 100

## id -> {name, class (GameClasses.Id; VAGANTE = básica de todos, com ou sem Graça), level (liberação),
## cost (recurso), cooldown (s, rank 1), cooldown_per_rank (s a menos por rank),
## effect, desc, e os números do efeito}
const DEFS: Dictionary = {
	"golpe_firme": {
		"name": "Golpe firme", "class": GameClasses.Id.VAGANTE, "level": 1,
		"windup": 0.12, "recover": 0.2, "cancel": "any", "hitstop": &"medio", "knockback": 1.0, "telegraph": "self",
		"cost": 14, "cooldown": 4.0, "cooldown_per_rank": 0.3,
		"effect": "golpe", "mult": 1.5, "mult_per_rank": 0.1,
		"variantes": {
			"a": {"nome": "Quebra-guarda", "desc": "Aplica Desequilibrado por 1,5 s.", "set": {"unbalance": 1.5}},
			"b": {"nome": "Arremesso", "desc": "Empurra 2,5 m.", "set": {"knockback": 2.5}},
		},
		"desc": "Golpe com a arma na direção da mira: 150% do dano (+10% por rank).",
	},
	"rolamento": {
		"name": "Rolamento", "class": GameClasses.Id.VAGANTE, "level": 3,
		"active": 0.18, "recover": 0.08, "recover_locked": true,
		"cost": 18, "cooldown": 6.0, "cooldown_per_rank": 0.5,
		"effect": "esquiva", "distance": 3.0, "distance_per_rank": 0.2,
		"variantes": {
			"a": {"nome": "Longo", "desc": "Rola 1 m mais longe.", "add": {"distance": 1.0}},
			"b": {"nome": "Contra-passo", "desc": "O próximo básico em 1 s sai como fecho da cadeia.", "set": {"contra_passo": 1.0}},
		},
		"desc": "Rola para a direção da mira e não leva dano durante o rolamento.",
	},
	"folego": {
		"name": "Fôlego", "class": GameClasses.Id.VAGANTE, "level": 6,
		"cost": 0, "cooldown": 20.0, "cooldown_per_rank": 1.0,
		"effect": "recupera", "amount": 20, "amount_per_rank": 10,
		"variantes": {
			"a": {"nome": "Fundo", "desc": "Recupera 50% a mais.", "mul": {"amount": 1.5}},
			"b": {"nome": "Rápido", "desc": "Recarga 40% menor; recupera 30% a menos.", "mul": {"cooldown": 0.6, "amount": 0.7}},
		},
		"desc": "Recupera estamina ou mana na hora (20, +10 por rank).",
	},
	# --- Magias básicas: só de quem nasceu com Graça (Vagante de mana e suas evoluções) ---
	"centelha": {
		"name": "Centelha", "class": GameClasses.Id.VAGANTE_GRACA, "level": 1,
		"windup": 0.18, "move": true, "cancel": "any", "hitstop": &"leve", "telegraph": "self",
		"cost": 11, "cooldown": 3.0, "cooldown_per_rank": 0.2,
		"effect": "projetil", "speed": 14.0, "range": 6.0, "mult": 1.3, "mult_per_rank": 0.1,
		"variantes": {
			"a": {"nome": "Fagulha", "desc": "Atravessa 1 alvo.", "set": {"pierce_count": 1}},
			"b": {"nome": "Faísca densa", "desc": "Atordoa por 0,4 s.", "set": {"stun": 0.4}},
		},
		"desc": "Faísca de Graça na direção da mira: 130% do dano (+10% por rank).",
	},
	"alento": {
		"name": "Alento", "class": GameClasses.Id.VAGANTE_GRACA, "level": 4,
		"windup": 0.3, "move": true, "cancel": "windup", "telegraph": "self",
		"cost": 16, "cooldown": 12.0, "cooldown_per_rank": 0.8,
		"effect": "cura", "amount": 20, "amount_per_rank": 8, "radius": 0.0,
		"variantes": {
			"a": {"nome": "Firme", "desc": "Cura 30% a mais.", "mul": {"amount": 1.3}},
			"b": {"nome": "Brando", "desc": "Vira Regenera por 6 s, com 20% a mais no total.", "set": {"regen_s": 6.0}, "mul": {"amount": 1.2}},
		},
		"desc": "Fecha as próprias feridas (20 de vida, +8 por rank).",
	},
	# --- Guerreiro ---
	"investida": {
		"name": "Investida", "class": GameClasses.Id.GUERREIRO, "level": 15,
		"active": 0.2, "hitstop": &"medio",
		"cost": 20, "cooldown": 8.0, "cooldown_per_rank": 0.5,
		"effect": "investida", "distance": 4.0, "mult": 1.2, "mult_per_rank": 0.1, "stun": 1.0, "stun_per_rank": 0.2,
		"desc": "Avança até 4 m na direção da mira e atordoa o primeiro alvo.",
	},
	"giro": {
		"name": "Giro", "class": GameClasses.Id.GUERREIRO, "level": 18,
		"windup": 0.2, "cancel": "windup", "hitstop": &"medio", "knockback": 1.2, "telegraph": "self",
		"cost": 26, "cooldown": 7.0, "cooldown_per_rank": 0.4,
		"effect": "golpe", "angle": 360.0, "reach": 2.0, "mult": 1.2, "mult_per_rank": 0.1,
		"desc": "Gira a arma e acerta todos em volta (120% do dano, +10% por rank).",
	},
	"grito_de_guerra": {
		"name": "Grito de guerra", "class": GameClasses.Id.GUERREIRO, "level": 22,
		"cost": 25, "cooldown": 25.0, "cooldown_per_rank": 1.0,
		"effect": "buff", "buff": "defesa", "power": 5, "power_per_rank": 2, "duration": 10.0,
		"radius": 4.0, "push_resist": true,
		"desc": "Você e aliados a 4 m ganham defesa (+5, +2 por rank) e não são empurrados por 10 s.",
	},
	"golpe_esmagador": {
		"name": "Golpe esmagador", "class": GameClasses.Id.GUERREIRO, "level": 26,
		"windup": 0.35, "cancel": "windup", "hitstop": &"pesado", "knockback": 2.0, "telegraph": "ground",
		"cost": 36, "cooldown": 12.0, "cooldown_per_rank": 0.6,
		"effect": "golpe", "mult": 2.5, "mult_per_rank": 0.25, "stun": 0.5,
		"desc": "Golpe pesado: 250% do dano (+25% por rank) e atordoa um instante.",
	},
	# --- Arqueiro ---
	"tiro_perfurante": {
		"name": "Tiro perfurante", "class": GameClasses.Id.ARQUEIRO, "level": 15,
		"windup": 0.25, "cancel": "windup", "hitstop": &"leve", "telegraph": "self",
		"cost": 20, "cooldown": 6.0, "cooldown_per_rank": 0.4,
		"effect": "projetil", "speed": 20.0, "range": 9.0, "mult": 1.3, "mult_per_rank": 0.1, "pierce": true,
		"desc": "Flecha que atravessa todos os alvos na linha.",
	},
	"chuva_de_flechas": {
		"name": "Chuva de flechas", "class": GameClasses.Id.ARQUEIRO, "level": 18,
		"cost": 32, "cooldown": 12.0, "cooldown_per_rank": 0.6,
		"effect": "area", "range": 8.0, "radius": 2.0, "delay": 0.6, "mult": 1.0, "mult_per_rank": 0.15,
		"area_fx": {"slow": [0.3, 2.0]},
		"desc": "Flechas caem numa área no ponto do cursor (até 8 m).",
	},
	"armadilha": {
		"name": "Armadilha", "class": GameClasses.Id.ARQUEIRO, "level": 22,
		"cost": 18, "cooldown": 15.0, "cooldown_per_rank": 0.8,
		"effect": "armadilha", "range": 5.0, "mult": 0.8, "root": 2.5, "root_per_rank": 0.3, "duration": 30.0,
		"unbalance": 1.0,
		"desc": "Arma uma armadilha no chão que prende e desequilibra o primeiro bicho que pisar.",
	},
	"recuo": {
		"name": "Recuo", "class": GameClasses.Id.ARQUEIRO, "level": 26,
		"active": 0.18,
		"cost": 20, "cooldown": 9.0, "cooldown_per_rank": 0.5,
		"effect": "recuo", "distance": 3.0, "mult": 1.0, "mult_per_rank": 0.1, "arma_pe_firme": true,
		"desc": "Salta para trás e dispara na direção da mira; pousa com o Pé firme armado.",
	},
	# --- Mago ---
	"bola_de_fogo": {
		"name": "Bola de fogo", "class": GameClasses.Id.MAGO, "level": 15,
		"windup": 0.2, "move": true, "cancel": "windup", "hitstop": &"medio", "knockback": 0.6, "telegraph": "self",
		"cost": 20, "cooldown": 5.0, "cooldown_per_rank": 0.3,
		"effect": "projetil", "speed": 12.0, "range": 7.0, "mult": 1.4, "mult_per_rank": 0.15, "splash": 1.6,
		"desc": "Explode no primeiro alvo e queima tudo em volta.",
	},
	"raio_gelido": {
		"name": "Raio gélido", "class": GameClasses.Id.MAGO, "level": 18,
		"windup": 0.18, "move": true, "cancel": "windup", "hitstop": &"leve", "telegraph": "self",
		"cost": 16, "cooldown": 6.0, "cooldown_per_rank": 0.3,
		"effect": "projetil", "speed": 16.0, "range": 7.0, "mult": 1.0, "mult_per_rank": 0.1,
		"slow": 0.5, "slow_time": 3.0, "slow_time_per_rank": 0.4,
		"desc": "Deixa o alvo 50% mais lento por 3 s.",
	},
	"teleporte": {
		"name": "Teleporte curto", "class": GameClasses.Id.MAGO, "level": 22,
		"active": 0.18,
		"cost": 26, "cooldown": 12.0, "cooldown_per_rank": 1.0,
		"effect": "teleporte", "distance": 5.0, "distance_per_rank": 0.5,
		"trail": {"slow": [0.2, 2.0], "width": 0.8},
		"desc": "Some e aparece até 5 m à frente; o rastro deixa lento quem estava no caminho.",
	},
	"escudo_arcano": {
		"name": "Escudo arcano", "class": GameClasses.Id.MAGO, "level": 26,
		"cost": 32, "cooldown": 25.0, "cooldown_per_rank": 1.0,
		"effect": "buff", "buff": "escudo", "power": 40, "power_per_rank": 15, "duration": 12.0,
		"break_push": 1.5, "break_radius": 2.0,
		"desc": "Um escudo absorve dano (40, +15 por rank) por 12 s; ao quebrar, empurra quem está em volta.",
	},
	# --- Curador ---
	"cura": {
		"name": "Cura", "class": GameClasses.Id.CURADOR, "level": 15,
		"windup": 0.25, "move": true, "cancel": "windup", "telegraph": "self",
		"cost": 20, "cooldown": 5.0, "cooldown_per_rank": 0.3,
		"effect": "cura", "amount": 40, "amount_per_rank": 12, "radius": 4.0,
		"desc": "Cura você e quem estiver até 4 m (40, +12 por rank).",
	},
	"luz_sagrada": {
		"name": "Luz sagrada", "class": GameClasses.Id.CURADOR, "level": 18,
		"cost": 20, "cooldown": 6.0, "cooldown_per_rank": 0.3,
		"effect": "area", "range": 6.0, "radius": 1.5, "delay": 0.35, "mult": 1.3, "mult_per_rank": 0.15,
		"area_fx": {"stun": 0.5},
		"desc": "Uma coluna de luz fere numa área pequena no ponto do cursor.",
	},
	"bencao": {
		"name": "Bênção", "class": GameClasses.Id.CURADOR, "level": 22,
		"cost": 26, "cooldown": 20.0, "cooldown_per_rank": 1.0,
		"effect": "buff", "buff": "regenera", "power": 4, "power_per_rank": 1.5, "duration": 10.0, "radius": 4.0,
		"desc": "Você e quem estiver perto regeneram vida por 10 s.",
	},
	"purificar": {
		"name": "Purificar", "class": GameClasses.Id.CURADOR, "level": 26,
		"cost": 20, "cooldown": 15.0, "cooldown_per_rank": 1.0,
		"effect": "purificar", "amount": 20, "amount_per_rank": 8, "radius": 4.0,
		"desc": "Tira efeitos ruins (lento, preso, atordoado) e cura um pouco.",
	},
	# --- Invocador ---
	"espirito_lobo": {
		"name": "Espírito lobo", "class": GameClasses.Id.INVOCADOR, "level": 15,
		"cost": 32, "cooldown": 20.0, "cooldown_per_rank": 1.0,
		"effect": "invocar", "duration": 15.0, "duration_per_rank": 2.0, "mult": 0.35, "mult_per_rank": 0.1,
		"knockback": 0.3,
		"desc": "Chama um lobo espiritual que luta ao seu lado por 15 s.",
	},
	"correntes_sombrias": {
		"name": "Correntes sombrias", "class": GameClasses.Id.INVOCADOR, "level": 18,
		"cost": 20, "cooldown": 9.0, "cooldown_per_rank": 0.5,
		"effect": "projetil", "speed": 12.0, "range": 7.0, "mult": 0.8, "mult_per_rank": 0.1,
		"root": 2.0, "root_per_rank": 0.3,
		"desc": "Prende o alvo no lugar por 2 s.",
	},
	"drenar_vida": {
		"name": "Drenar vida", "class": GameClasses.Id.INVOCADOR, "level": 22,
		"cost": 20, "cooldown": 6.0, "cooldown_per_rank": 0.3,
		"effect": "projetil", "speed": 12.0, "range": 6.0, "mult": 1.2, "mult_per_rank": 0.1, "lifesteal": 0.5,
		"lifesteal_presa": 0.7,
		"desc": "Fere e devolve metade do dano como vida (70% na Presa).",
	},
	"pacto": {
		"name": "Pacto", "class": GameClasses.Id.INVOCADOR, "level": 26,
		"cost": 0, "cooldown": 15.0, "cooldown_per_rank": 1.0,
		"effect": "pacto", "hp_cost": 0.15, "mana_gain": 2.0, "mana_gain_per_rank": 0.25,
		"desc": "Troca 15% da vida por mana (2× o que perdeu, +25% por rank).",
	},
	# --- Circuitos (D24): só sem Graça; aprendidos ao encaixar o item; gastam Carga ---
	"circuito_lamina": {
		"name": "Lâmina carregada", "class": -1, "level": 1, "special": true, "circuit": true,
		"windup": 0.1, "hitstop": &"pesado", "knockback": 1.5, "telegraph": "self",
		"book": "circuito_lamina", "cost": 0, "carga": 20, "cooldown": 6.0, "cooldown_per_rank": 0.4,
		"effect": "golpe", "mult": 2.0, "mult_per_rank": 0.15, "unbalance": 1.0,
		"desc": "Descarrega a Corrente pela arma: 200% do dano (+15% por rank). 20 de Carga.",
	},
	"circuito_descarga": {
		"name": "Descarga", "class": -1, "level": 1, "special": true, "circuit": true,
		"book": "circuito_descarga", "cost": 0, "carga": 35, "cooldown": 12.0, "cooldown_per_rank": 0.8,
		"effect": "area", "range": 0.0, "radius": 2.5, "delay": 0.1, "mult": 1.5, "mult_per_rank": 0.15,
		"area_fx": {"stun": 0.6, "knockback": 1.0},
		"desc": "Solta a Carga em volta: 150% do dano até 2,5 m (+15% por rank). 35 de Carga.",
	},
	"circuito_vaso": {
		"name": "Vaso", "class": -1, "level": 1, "special": true, "circuit": true,
		"book": "circuito_vaso", "cost": 0, "carga": 25, "cooldown": 15.0, "cooldown_per_rank": 1.0,
		"effect": "recupera", "amount": 30, "amount_per_rank": 8, "zera_atraso": true,
		"desc": "Transborda a Carga para o corpo: recupera 30 de estamina (+8 por rank). 25 de Carga.",
	},
	# --- Especiais (D5): fora da árvore, aprendidas com livro, treinador ou missão ---
	"furia_do_urso": {
		"name": "Fúria do Urso", "class": -1, "level": 1, "special": true, "book": "livro_furia_do_urso",
		"cost": 26, "cooldown": 40.0, "cooldown_per_rank": 2.0,
		"effect": "buff", "buff": "ataque", "power": 0.3, "power_per_rank": 0.05, "duration": 10.0,
		"hitstop_min": &"medio",
		"desc": "Por 10 s, +30% de ataque (+5% por rank). Aprendida com um livro raro do urso.",
	},
}


static func exists(id: String) -> bool:
	return DEFS.has(id)


static func display_name(id: String) -> String:
	return DEFS[id]["name"] if DEFS.has(id) else id


## Skills que a classe pode aprender: as básicas de todos, as magias básicas (se a classe
## tem Graça) e as da própria classe.
static func for_class(class_id: int) -> Array[String]:
	var out: Array[String] = []
	var grace: bool = GameClasses.has_grace(class_id)
	for id: String in DEFS:
		var c: int = int(DEFS[id]["class"])
		if is_special(id):
			continue
		if c == GameClasses.Id.VAGANTE or c == class_id or (grace and c == GameClasses.Id.VAGANTE_GRACA):
			out.append(id)
	out.sort_custom(func(a: String, b: String) -> bool:
		return [0 if is_basic(a) else 1, int(DEFS[a]["level"]), a] < [0 if is_basic(b) else 1, int(DEFS[b]["level"]), b])
	return out


## Básica (de todos ou magia básica de quem tem Graça): continua depois da evolução.
static func is_basic(id: String) -> bool:
	return DEFS.has(id) and int(DEFS[id]["class"]) in [GameClasses.Id.VAGANTE, GameClasses.Id.VAGANTE_GRACA]


## Pontos que o nível dá (1 por nível).
static func points_for_level(level: int) -> int:
	return level


static func is_special(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].get("special", false)


## Especial que um livro ensina, ou "".
static func taught_by(book_def: String) -> String:
	for id: String in DEFS:
		if DEFS[id].get("book", "") == book_def:
			return id
	return ""


static func spent(ranks: Dictionary) -> int:
	var n: int = 0
	for id: String in ranks:
		n += int(ranks[id])
	return n


## Motivo para não poder subir a skill um rank, ou "".
static func rank_up_block(id: String, class_id: int, level: int, ranks: Dictionary) -> String:
	if not DEFS.has(id):
		return "Skill desconhecida."
	if is_special(id):
		if int(ranks.get(id, 0)) <= 0:
			return "%s se aprende com um livro, treinador ou missão." % display_name(id)
	elif not id in for_class(class_id):
		return "Sua classe não aprende %s." % display_name(id)
	if level < int(DEFS[id]["level"]):
		return "%s libera no nível %d." % [display_name(id), int(DEFS[id]["level"])]
	if int(ranks.get(id, 0)) >= MAX_RANK:
		return "%s já está no rank máximo." % display_name(id)
	if spent(ranks) >= points_for_level(level):
		return "Sem pontos de skill. Ganhe um nível."
	return ""


static func cooldown(id: String, rank: int, variant: String = "") -> float:
	var d: Dictionary = DEFS[id]
	rank = effective_rank(id, rank, variant)
	var cd: float = float(d["cooldown"]) - float(d.get("cooldown_per_rank", 0.0)) * (rank - 1)
	return maxf(0.5, cd * float(variant_def(id, variant).get("mul", {}).get("cooldown", 1.0)))


## Rank em que a escolha de variante é pedida (§3.6).
const VARIANT_RANK: int = 3


## A skill pede escolha no rank 3? (as básicas de §3.6)
static func has_variants(id: String) -> bool:
	return DEFS.has(id) and DEFS[id].has("variantes")


## Definição da variante "a" ou "b" (vazio se não houver ou não escolhida).
static func variant_def(id: String, variant: String) -> Dictionary:
	if variant == "" or not has_variants(id):
		return {}
	return DEFS[id]["variantes"].get(variant, {})


## Sem escolha, a skill fica no rank 2 de efeito (§3.6).
static func effective_rank(id: String, rank: int, variant: String) -> int:
	if has_variants(id) and variant == "" and rank >= VARIANT_RANK:
		return VARIANT_RANK - 1
	return rank


## Código do básico no campo `action`; skills usam code(id) (≥ 2).
const CODE_BASIC: int = 1


## Código compacto da skill no campo `action` (ordem de DEFS; igual nos dois lados).
static func code(id: String) -> int:
	return DEFS.keys().find(id) + 2


## Id da skill de um código, ou "" (básico/desconhecido).
static func id_of(action_code: int) -> String:
	var i: int = action_code - 2
	return DEFS.keys()[i] if i >= 0 and i < DEFS.size() else ""


## Fases da ação da skill (habilidades §3.1, §3.7; ADR-0004): windup/active/recover em s,
## cancel, move, recover_locked, hitstop (peso), knockback (m base), telegraph.
## Sem campo: sem preparo, golpe de 1 tick, sem recuperação, sem cancelamento no preparo.
static func action(id: String) -> Dictionary:
	var d: Dictionary = DEFS[id]
	return {
		"id": id, "code": code(id), "windup": float(d.get("windup", 0.0)), "active": float(d.get("active", 0.0)),
		"recover": float(d.get("recover", 0.0)), "cancel": String(d.get("cancel", "none")),
		"move": bool(d.get("move", false)), "recover_locked": bool(d.get("recover_locked", false)),
		"hitstop": d.get("hitstop", &"medio"), "knockback": float(d.get("knockback", 0.0)),
		"telegraph": String(d.get("telegraph", "none")),
	}


## Valor do efeito no rank: base + por_rank × (rank - 1), com a variante escolhida no rank 3
## por cima (`set` troca, `add` soma, `mul` multiplica; §3.6).
static func value(id: String, key: String, rank: int, variant: String = "") -> float:
	var d: Dictionary = DEFS[id]
	rank = effective_rank(id, rank, variant)
	var v: float = float(d.get(key, 0.0)) + float(d.get(key + "_per_rank", 0.0)) * (rank - 1)
	var vd: Dictionary = variant_def(id, variant)
	if vd.get("set", {}).has(key):
		v = float(vd["set"][key])
	v += float(vd.get("add", {}).get(key, 0.0))
	return v * float(vd.get("mul", {}).get(key, 1.0))


static func icon(id: String) -> Texture2D:
	var path: String = "res://assets/art/skills/%s.png" % id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var item_path: String = "res://assets/art/itens/%s.png" % id
	return load(item_path) as Texture2D if ResourceLoader.exists(item_path) else null


## Barra vazia.
static func empty_bar() -> Array:
	var out: Array = []
	out.resize(BAR_SIZE)
	out.fill("")
	return out
