class_name Pets
extends RefCounted
## Pets (D17): obtidos só por doma, um ativo por vez, seguem e lutam junto, sobem de nível
## e sentem fome. Dados e regras puras; a entidade é Pet (src/entities/pet.gd).
##
## Estado por personagem: {species, level, xp, hunger} (vazio = sem pet), gravado em JSON.
## Números provisórios (docs/design/sistemas-de-personagem.md D25).

enum Diet { CARNIVORO, HERBIVORO, ONIVORO }
const DIET_NAMES: Dictionary = {Diet.CARNIVORO: "carnívoro", Diet.HERBIVORO: "herbívoro", Diet.ONIVORO: "onívoro"}
## Comida -> fome recuperada, por grupo. Onívoro come dos dois.
const MEAT: Dictionary = {"carne": 40.0, "peixe_truta": 35.0, "peixe_lambari": 25.0}
const PLANTS: Dictionary = {"maca": 30.0, "fruta_silvestre": 20.0, "erva": 10.0}

## Espécies domáveis: dieta, dano base e por nível, velocidade, alcance e recarga do ataque.
const DEFS: Dictionary = {
	"lobo": {"name": "Lobo", "art": "res://assets/art/monstros/lobo.png", "diet": Diet.CARNIVORO,
		"hp": 40, "hp_k": 1.0, "damage": 5, "damage_per_level": 1, "speed": 4.4, "range": 1.2, "cooldown": 1.2},
	"javali": {"name": "Javali", "art": "res://assets/art/animais/javali.png", "diet": Diet.ONIVORO,
		"hp": 40, "hp_k": 1.4, "damage": 6, "damage_per_level": 1, "speed": 4.0, "range": 1.1, "cooldown": 1.5,
		"dmg_taken": 0.8},
	"veado": {"name": "Veado", "art": "res://assets/art/animais/veado.png", "diet": Diet.HERBIVORO,
		"hp": 30, "hp_k": 1.0, "damage": 4, "damage_per_level": 1, "speed": 4.8, "range": 1.2, "cooldown": 1.1},
}
## Só se doma com a vida do animal até esta fração do máximo.
const TAME_HP_RATIO: float = 0.3
const TAME_CHANCE: float = 0.6
const TAME_RANGE: float = 2.5
const MAX_LEVEL: int = 20
const HUNGER_MAX: float = 100.0
## Cai de cheio a vazio em 30 min de jogo.
const HUNGER_PER_SECOND: float = HUNGER_MAX / 1800.0
## Abaixo disto, o pet bate com metade do dano.
const HUNGRY_BELOW: float = 30.0
## Toda comida conhecida (carne, peixe e plantas).
static var FOOD: Dictionary = MEAT.merged(PLANTS)
## Só o onívoro come (bestiário §3.10): bolota +15, isca de javali.
const NUTS: Dictionary = {"bolota": 15.0}
## Peso máximo a mais com um pet (D17: utilidade).
const CARRY_BONUS: float = 5.0


## Se a espécie come o item. A mesma comida serve de isca para domar.
static func eats(species: String, item: String) -> bool:
	if not DEFS.has(species):
		return false
	match int(DEFS[species]["diet"]):
		Diet.CARNIVORO:
			return MEAT.has(item)
		Diet.HERBIVORO:
			return PLANTS.has(item)
	return FOOD.has(item) or NUTS.has(item)


static func diet_name(species: String) -> String:
	return DIET_NAMES[int(DEFS[species]["diet"])]


static func xp_to_next(level: int) -> int:
	return 60 * level


## Estado gravado (pets.md §3.1): modos válidos, vínculo e nome.
const MODES: Array[String] = ["segue", "ataca", "fica", "recolhe"]
const BOND_MAX: int = 100
## Nome do pet: mesmo filtro do nome de personagem, até 14 caracteres.
const NAME_MIN: int = 3
const NAME_MAX: int = 14
## Vida por nível (F2): hp0 × k_esp × (1 + HP_PER_LEVEL·(L − 1)).
const HP_PER_LEVEL: float = 0.10
## Nomes sugeridos por espécie (pets §3.1).
const NAMES_DATA: String = "res://data/pets/nomes.json"
## Vida, dano e desmaio (pets §3.5, F3, F4, F6).
## Um inimigo mira o pet se o pet o mordeu há até AGGRO_S e está mais perto que o dono.
const AGGRO_S: float = 4.0
## Regenera REGEN_FRAC da vida máxima por segundo depois de REGEN_AFTER_S sem dano.
const REGEN_FRAC: float = 0.02
const REGEN_AFTER_S: float = 8.0
## Desmaio: fome gasta, tempo caído, vida ao levantar, convalescença e velocidade mancando.
const FAINT_HUNGER: float = 10.0
const FAINT_S: float = 6.0
const FAINT_RISE_HP: float = 0.25
const CONVALESCENCE_S: float = 45.0
const LIMP_SPEED: float = 0.7
## Socorro: segurar E perto, com comida da dieta; levanta com 50% (75% Companheiro).
const RESCUE_S: float = 1.5
const RESCUE_RANGE: float = 1.5
const RESCUE_HP: float = 0.5
const RESCUE_HP_COMPANION: float = 0.75
const COMPANION_BOND: int = 75
## Dono caído: com vínculo de Companheiro, defende o corpo por tanto tempo antes do luto.
const GUARD_BODY_S: float = 10.0


## Dano que o pet recebe (F3): max(1, round(dano · r)); r = 0,8 no javali (Couro grosso).
static func damage_taken(species: String, amount: float) -> int:
	return maxi(1, roundi(amount * float(DEFS.get(species, {}).get("dmg_taken", 1.0))))


## Habilidades por espécie (pets §3.4, F8) em data/pets/especies.json.
const ABILITIES: String = "res://data/pets/especies.json"


static func ability(species: String) -> Dictionary:
	return Catalog.load_json(ABILITIES).get(species, {})


## A ativa está liberada? (nível 8)
static func active_unlocked(level: int) -> bool:
	return level >= int(Catalog.load_json(ABILITIES).get("ativa_nivel", 8))


## Carga a mais que o pet dá: +5 de D25 e, no veado, Lombo de carga (+5).
static func carry_bonus(pet: Dictionary) -> float:
	if pet.is_empty():
		return 0.0
	return CARRY_BONUS + float(ability(String(pet["species"])).get("passiva", {}).get("carga_extra", 0.0))


## Recolher loot (pets §3.7, F7): item reservado ao dono a até LOOT_RADIUS m dele, fora de
## combate há LOOT_CALM_S s; entrega a até LOOT_DELIVER m; mordida a LOOT_BITE m; ×0,5 com fome.
const LOOT_RADIUS: float = 6.0
const LOOT_CALM_S: float = 3.0
const LOOT_DELIVER: float = 1.5
const LOOT_BITE: float = 0.6
const LOOT_HUNGRY_SPEED: float = 0.5


## Humor (pets §3.2): raios, tempos e limites de saudação e de deitar.
const FEAR_RADIUS: float = 6.0
const SAD_RADIUS: float = 8.0
const GREET_CD: float = 60.0
const HAPPY_S: float = 3.0
const HUNGRY_FOLLOW_EXTRA: float = 2.0
const SNIFF_EVERY_S: float = 20.0
const REST_AFTER_S: float = 20.0
const REST_AFTER_NIGHT_S: float = 10.0
const CHARGE_KEEP_AWAY: float = 0.5
const CHARGE_UNEASY: float = 50.0
const SNEEZE_EVERY_S: float = 30.0


## Humor pela prioridade de §3.2 (o primeiro que vale): caido, luto, medo, triste, faminto,
## com_fome, alegre, contente (""). `ctx` = {down, owner_dead, fear, sad, happy}.
static func mood_of(pet: Dictionary, ctx: Dictionary) -> String:
	if ctx.get("down", false):
		return "caido"
	if ctx.get("owner_dead", false):
		return "luto"
	if ctx.get("fear", false):
		return "medo"
	if ctx.get("sad", false):
		return "triste"
	var h: float = float(pet.get("hunger", HUNGER_MAX))
	if h <= 0.0:
		return "faminto"
	if h < HUNGRY_BELOW:
		return "com_fome"
	if ctx.get("happy", false):
		return "alegre"
	return ""


## Soltar (pets §3.9): segurar o botão; o pet anda RELEASE_WALK m, olha para trás e some; a mesma
## espécie só se doma de novo depois de SAME_SPECIES_WAIT_S.
const RELEASE_HOLD_S: float = 1.5
const RELEASE_WALK: float = 6.0
const RELEASE_LOOK_S: float = 1.0
const SAME_SPECIES_WAIT_S: float = 300.0


## Pode domar `species` agora? `released` = {species, at} gravado ao soltar. "" ou o motivo.
static func tame_wait(species: String, released: Dictionary, now_unix: float) -> String:
	if String(released.get("species", "")) != species:
		return ""
	var left: float = float(released.get("at", 0.0)) + SAME_SPECIES_WAIT_S - now_unix
	if left <= 0.0:
		return ""
	return "Você soltou um %s há pouco. Outro só daqui a %d min." % [String(DEFS[species]["name"]).to_lower(), ceili(left / 60.0)]


## Comandos (pets §3.3): um por COMMAND_CD s; Arisco hesita HESITATE_S; Ataca até ATTACK_RANGE
## m do dono; Fica não teleporta até STAY_MAX m; contra autômato, Ataca pede vínculo ≥ 50.
const COMMANDS: Array[String] = ["segue", "ataca", "fica", "recolhe"]
const COMMAND_CD: float = 0.5
const HESITATE_S: float = 1.0
const SHY_BOND: int = 25
const ATTACK_RANGE: float = 12.0
const STAY_MAX: float = 30.0
const LOYAL_BOND: int = 50


## Pode mandar Atacar este alvo? "" ou o motivo. `dist` do alvo ao dono.
static func attack_check(target: Node, dist: float, bond: int) -> String:
	if target == null or not is_instance_valid(target) or not target.has_method("is_dead") or target.is_dead():
		return "Sem alvo."
	if target.get("surrender") != null:
		return "Rendido não é alvo."
	if dist > ATTACK_RANGE:
		return "Longe demais (até %d m)." % roundi(ATTACK_RANGE)
	if target.get("automato") == true and bond < LOYAL_BOND:
		return "com medo"
	return ""


## Faixas do vínculo (pets §3.8): [mínimo, nome]. Só comportamento, nunca dano nem vida.
const BOND_BANDS: Array = [[0, "Arisco"], [25, "Manso"], [50, "Leal"], [75, "Companheiro"]]
## Vínculo (F5): a cada BOND_TICK_S online, +1 com fome ≥ 30 ou −1 com fome 0; +2 por comida
## dada com fome < 50; +1 por socorro.
const BOND_TICK_S: float = 600.0
const BOND_FOOD: int = 2
const BOND_FOOD_BELOW: float = 50.0
const BOND_RESCUE: int = 1


## Nome sugerido ao domar (sorteado da lista da espécie).
static func pick_name(species: String, rng: RandomNumberGenerator) -> String:
	var list: Array = Catalog.load_json(NAMES_DATA).get(species, [])
	return String(list[rng.randi() % list.size()]) if not list.is_empty() else String(DEFS.get(species, {}).get("name", "Pet"))


## Faixa do vínculo: Arisco, Manso, Leal ou Companheiro.
static func bond_band(bond: int) -> String:
	var out: String = String(BOND_BANDS[0][1])
	for row: Array in BOND_BANDS:
		if bond >= int(row[0]):
			out = String(row[1])
	return out


## Soma (ou tira) vínculo, limitado a [0, 100]. Devolve o novo valor.
static func add_bond(pet: Dictionary, delta: int) -> int:
	pet["bond"] = clampi(int(pet.get("bond", 0)) + delta, 0, BOND_MAX)
	return int(pet["bond"])


## Passa `seconds` com o dono online (F5). `acc` guarda o tempo entre chamadas: {t}.
## Devolve a mudança de vínculo aplicada.
static func tick_bond(pet: Dictionary, acc: Dictionary, seconds: float) -> int:
	acc["t"] = float(acc.get("t", 0.0)) + seconds
	var change: int = 0
	while float(acc["t"]) >= BOND_TICK_S:
		acc["t"] = float(acc["t"]) - BOND_TICK_S
		var h: float = float(pet.get("hunger", HUNGER_MAX))
		if h >= HUNGRY_BELOW:
			change += 1
		elif h <= 0.0:
			change -= 1
	if change != 0:
		add_bond(pet, change)
	return change


## Rótulo sobre o pet: "Nome · Nv N".
static func label(pet_name: String, level: int) -> String:
	return "%s · Nv %d" % [pet_name, level]


static func new_pet(species: String) -> Dictionary:
	return sanitize({"species": species, "level": 1, "xp": 0, "hunger": HUNGER_MAX})


## Vida máxima no nível (pets F2). Ex.: lobo nível 10 = 76.
static func max_hp(species: String, level: int) -> int:
	var d: Dictionary = DEFS[species]
	return roundi(float(d["hp"]) * float(d["hp_k"]) * (1.0 + HP_PER_LEVEL * (level - 1)))


## Nome válido? (letras, números e _, de NAME_MIN a NAME_MAX)
static func valid_name(name: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9_]{%d,%d}$" % [NAME_MIN, NAME_MAX]).search(name) != null


static func display_name(pet: Dictionary) -> String:
	if String(pet.get("name", "")) != "":
		return String(pet["name"])
	return DEFS[pet["species"]]["name"] if DEFS.has(pet.get("species", "")) else ""


## Dano do pet no nível, pela metade se está com fome.
static func damage(pet: Dictionary) -> int:
	var d: Dictionary = DEFS[pet["species"]]
	var dmg: float = d["damage"] + d["damage_per_level"] * (int(pet["level"]) - 1)
	if float(pet["hunger"]) < HUNGRY_BELOW:
		dmg *= 0.5
	return maxi(1, roundi(dmg))


## Soma XP ao pet. Retorna quantos níveis subiu.
static func add_xp(pet: Dictionary, amount: int) -> int:
	var level: int = int(pet["level"])
	var xp: int = int(pet["xp"]) + maxi(0, amount)
	var gained: int = 0
	while level < MAX_LEVEL and xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		gained += 1
	pet["level"] = level
	pet["xp"] = 0 if level >= MAX_LEVEL else xp
	return gained


## Espécie domável de um alvo (lobo ou Animal), ou "".
static func species_of(target: Node) -> String:
	if target != null and target.get("marcado") == true:
		return ""  # Marcados não se domam nesta versão (bestiário §3.4)
	var sp: String = "lobo" if target is Wolf else str(target.get("species"))
	return sp if DEFS.has(sp) else ""


## Corrige o que veio do banco (vazio se inválido).
static func sanitize(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not DEFS.has(str(raw.get("species", ""))):
		return {}
	var species: String = str(raw["species"])
	var level: int = clampi(int(raw.get("level", 1)), 1, MAX_LEVEL)
	var hp_max: int = max_hp(species, level)
	var name: String = str(raw.get("name", ""))
	var mode: String = str(raw.get("mode", "segue"))
	return {"species": species, "level": level,
		"xp": 0 if level >= MAX_LEVEL else clampi(int(raw.get("xp", 0)), 0, xp_to_next(level) - 1),
		"hunger": clampf(float(raw.get("hunger", HUNGER_MAX)), 0.0, HUNGER_MAX),
		"name": name if valid_name(name) else str(DEFS[species]["name"]),
		"hp": clampi(int(raw.get("hp", hp_max)), 0, hp_max),
		"bond": clampi(int(raw.get("bond", 0)), 0, BOND_MAX),
		"mode": mode if mode in MODES else "segue",
		"loot_on": bool(raw.get("loot_on", true))}
