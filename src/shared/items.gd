class_name Items
extends RefCounted
## Definições de item (dados estáticos, iguais no cliente e no servidor).
##
## Uma *instância* de item é um Dictionary {uid, def, qty, data}: `uid` é gerado pelo
## servidor (id da linha no banco, 0 enquanto não gravado), `def` é a chave em DEFS,
## `data` guarda o que for rolado por instância (durabilidade, bônus, artesão...).

enum Kind { CONSUMIVEL, MATERIAL, EQUIPAMENTO, MOEDA, LIVRO, FERRAMENTA, CIRCUITO }

## Moedas no chão: ao pegar viram ouro do personagem, não item do inventário.
const GOLD: String = "ouro"
## Drops por criatura (bestiário §3.11 é o dono; ADR-0006): data/fauna/drops.json.
const DROPS_DATA: String = "res://data/fauna/drops.json"
## Ouro que cada criatura solta: [mínimo, máximo].
static var GOLD_DROP: Dictionary = Catalog.load_json(DROPS_DATA).get("ouro", {})
## Conserto no ferreiro (D16): ouro por ponto de durabilidade, multiplicado pelo tier.
const REPAIR_GOLD_PER_POINT: float = 0.2

## Slots de equipamento (índices no contêiner "equip").
enum Slot { ARMA, CABECA, CORPO }
const SLOT_NAMES: Array[String] = ["Arma", "Cabeça", "Corpo"]

## Durabilidade máxima por slot (D16). Arma gasta 1 por golpe que acerta; cabeça e corpo,
## 1 por golpe recebido; morrer tira DEATH_WEAR da máxima de tudo que está equipado.
const MAX_DURABILITY: Dictionary = {Slot.ARMA: 200, Slot.CABECA: 150, Slot.CORPO: 150}
const DEATH_WEAR: float = 0.1

## Equipamento: id -> {name, slot, tier, weapon (tipo, só armas), look (camada visual),
## attack, defense, weight}. Vira entrada em DEFS (kind EQUIPAMENTO, pilha 1).
## Tipos de arma = camada personagens/arma/<tipo>_<m|f>.png; cabeça = cabeca/<look>_<m|f>.png.
const GEAR: Dictionary = {
	"porrete": {"name": "Porrete", "slot": Slot.ARMA, "tier": 1, "weapon": "porrete", "attack": 2, "weight": 2.0},
	"porrete_cravejado": {"name": "Porrete cravejado", "slot": Slot.ARMA, "tier": 2, "weapon": "porrete", "attack": 5, "weight": 2.5},
	"espada_ferro": {"name": "Espada e escudo de ferro", "slot": Slot.ARMA, "tier": 1, "weapon": "espada_escudo", "attack": 4, "defense": 2, "weight": 5.0},
	"espada_aco": {"name": "Espada e escudo de aço", "slot": Slot.ARMA, "tier": 2, "weapon": "espada_escudo", "attack": 8, "defense": 3, "weight": 5.5},
	"cajado_carvalho": {"name": "Cajado de carvalho", "slot": Slot.ARMA, "tier": 1, "weapon": "cajado", "attack": 4, "weight": 2.0},
	"cajado_teixo": {"name": "Cajado de teixo", "slot": Slot.ARMA, "tier": 2, "weapon": "cajado", "attack": 8, "weight": 2.0},
	"arco_curto": {"name": "Arco curto", "slot": Slot.ARMA, "tier": 1, "weapon": "arco", "attack": 3, "weight": 1.5},
	"arco_longo": {"name": "Arco longo", "slot": Slot.ARMA, "tier": 2, "weapon": "arco", "attack": 6, "weight": 2.0},
	"cajado_folha": {"name": "Cajado de folha", "slot": Slot.ARMA, "tier": 1, "weapon": "cajado_folha", "attack": 2, "weight": 2.0},
	"cajado_folha_antigo": {"name": "Cajado de folha antiga", "slot": Slot.ARMA, "tier": 2, "weapon": "cajado_folha", "attack": 5, "weight": 2.0},
	"grimorio": {"name": "Grimório simples", "slot": Slot.ARMA, "tier": 1, "weapon": "livro", "attack": 3, "weight": 1.5},
	"grimorio_antigo": {"name": "Grimório antigo", "slot": Slot.ARMA, "tier": 2, "weapon": "livro", "attack": 7, "weight": 1.5},
	"machado_ferro": {"name": "Machado de ferro", "slot": Slot.ARMA, "tier": 1, "weapon": "machado", "attack": 6, "weight": 6.0},
	"machado_aco": {"name": "Machado de aço", "slot": Slot.ARMA, "tier": 2, "weapon": "machado", "attack": 10, "weight": 6.5},
	"lanca_ferro": {"name": "Lança de ferro", "slot": Slot.ARMA, "tier": 1, "weapon": "lanca", "attack": 5, "weight": 4.0},
	"lanca_aco": {"name": "Lança de aço", "slot": Slot.ARMA, "tier": 2, "weapon": "lanca", "attack": 9, "weight": 4.5},
	"besta_leve": {"name": "Besta leve", "slot": Slot.ARMA, "tier": 1, "weapon": "besta", "attack": 5, "weight": 3.5},
	"besta_pesada": {"name": "Besta pesada", "slot": Slot.ARMA, "tier": 2, "weapon": "besta", "attack": 8, "weight": 5.0},
	"adagas_ferro": {"name": "Adagas de ferro", "slot": Slot.ARMA, "tier": 1, "weapon": "adagas", "attack": 3, "weight": 1.0},
	"adagas_aco": {"name": "Adagas de aço", "slot": Slot.ARMA, "tier": 2, "weapon": "adagas", "attack": 6, "weight": 1.2},
	"orbe_cristal": {"name": "Orbe de cristal", "slot": Slot.ARMA, "tier": 1, "weapon": "orbe", "attack": 4, "weight": 1.0},
	"orbe_arcano": {"name": "Orbe arcano", "slot": Slot.ARMA, "tier": 2, "weapon": "orbe", "attack": 8, "weight": 1.0},
	"elmo_ferro": {"name": "Elmo de ferro", "slot": Slot.CABECA, "tier": 1, "look": "elmo", "defense": 3, "weight": 3.0},
	"chapeu_mago": {"name": "Chapéu de mago", "slot": Slot.CABECA, "tier": 1, "look": "chapeu_mago", "defense": 1, "weight": 0.5},
	"capuz_cacador": {"name": "Capuz de caçador", "slot": Slot.CABECA, "tier": 1, "look": "capuz_verde", "defense": 1, "weight": 0.5},
	"capuz_sombrio": {"name": "Capuz sombrio", "slot": Slot.CABECA, "tier": 1, "look": "capuz_roxo", "defense": 1, "weight": 0.5},
	"gibao_couro": {"name": "Gibão de couro", "slot": Slot.CORPO, "tier": 1, "defense": 2, "weight": 4.0},
	"cota_malha": {"name": "Cota de malha", "slot": Slot.CORPO, "tier": 2, "defense": 5, "weight": 9.0},
}

## Chance de um abate soltar um equipamento aleatório de tier 1 com bônus rolado (D16).
const RARE_GEAR_CHANCE: Dictionary = {"lobo": 0.04, "javali": 0.05, "urso": 0.15}
## Bônus rolados: atributo -> [mínimo, máximo].
const BONUS_ROLLS: Dictionary = {"attack": [1, 3], "defense": [1, 2]}

## id -> {name, kind, weight (kg), stack (máximo por slot), icon (opcional)}
static var DEFS: Dictionary = _build_defs()

const BASE_DEFS: Dictionary = {
	"livro_furia_do_urso": {"name": "Livro: Fúria do Urso", "kind": Kind.LIVRO, "weight": 1.0, "stack": 1,
		"icon": "res://assets/art/itens/livro_furia_do_urso.png"},
	"ouro": {"name": "Moedas de ouro", "kind": Kind.MOEDA, "weight": 0.0, "stack": 999_999,
		"icon": "res://assets/art/itens/ouro.png"},
	# Consumíveis novos (itens §3.9); efeito em data/itens/consumiveis.json.
	"unguento_resina": {"name": "Unguento de resina", "kind": Kind.CONSUMIVEL, "weight": 0.2, "stack": 10,
		"icon": "res://assets/art/itens/unguento_resina.png"},
	"carne_assada": {"name": "Carne assada", "kind": Kind.CONSUMIVEL, "weight": 0.8, "stack": 10,
		"icon": "res://assets/art/itens/carne_assada.png"},
	"peixe_brasa": {"name": "Peixe na brasa", "kind": Kind.CONSUMIVEL, "weight": 0.5, "stack": 10,
		"icon": "res://assets/art/itens/peixe_brasa.png"},
	"atadura_couro": {"name": "Atadura de couro", "kind": Kind.CONSUMIVEL, "weight": 0.2, "stack": 20,
		"icon": "res://assets/art/itens/atadura_couro.png"},
	"pocao_vida": {"name": "Poção de vida", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_vida.png"},
	"pocao_mana": {"name": "Poção de mana", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_mana.png"},
	"pocao_estamina": {"name": "Poção de estamina", "kind": Kind.CONSUMIVEL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/pocao_estamina.png"},
	"carne": {"name": "Carne crua", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 10,
		"icon": "res://assets/art/itens/carne.png"},
	"couro": {"name": "Couro", "kind": Kind.MATERIAL, "weight": 1.5, "stack": 10,
		"icon": "res://assets/art/itens/couro.png"},
	"pele_lobo": {"name": "Pele de lobo", "kind": Kind.MATERIAL, "weight": 2.5, "stack": 10,
		"icon": "res://assets/art/itens/pele_lobo.png"},
	"pele_urso": {"name": "Pele de urso", "kind": Kind.MATERIAL, "weight": 6.0, "stack": 5,
		"icon": "res://assets/art/itens/pele_urso.png"},
	"pena": {"name": "Pena", "kind": Kind.MATERIAL, "weight": 0.05, "stack": 50,
		"icon": "res://assets/art/itens/pena.png"},
	# Materiais novos do bestiário §3.5 (catálogo de itens §3.8).
	"pele_raposa": {"name": "Pele de raposa", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 10,
		"icon": "res://assets/art/itens/pele_raposa.png"},
	"presa_javali": {"name": "Presa de javali", "kind": Kind.MATERIAL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/presa_javali.png"},
	"bolota": {"name": "Bolota", "kind": Kind.MATERIAL, "weight": 0.05, "stack": 50,
		"icon": "res://assets/art/itens/bolota.png"},
	# Coleta e pesca (D23): materiais e ferramentas (basta carregar a ferramenta).
	"madeira": {"name": "Madeira", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 20,
		"icon": "res://assets/art/itens/madeira.png"},
	"erva": {"name": "Erva", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/erva.png"},
	"fruta_silvestre": {"name": "Fruta silvestre", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/fruta_silvestre.png"},
	"maca": {"name": "Maçã", "kind": Kind.MATERIAL, "weight": 0.2, "stack": 30,
		"icon": "res://assets/art/itens/maca.png"},
	"peixe_lambari": {"name": "Lambari", "kind": Kind.MATERIAL, "weight": 0.3, "stack": 20,
		"icon": "res://assets/art/itens/peixe_lambari.png"},
	"peixe_truta": {"name": "Truta", "kind": Kind.MATERIAL, "weight": 0.6, "stack": 20,
		"icon": "res://assets/art/itens/peixe_truta.png"},
	"machado_lenhador": {"name": "Machado de lenhador", "kind": Kind.FERRAMENTA, "weight": 2.0, "stack": 1,
		"icon": "res://assets/art/itens/machado_lenhador.png"},
	"foice": {"name": "Foice", "kind": Kind.FERRAMENTA, "weight": 1.0, "stack": 1,
		"icon": "res://assets/art/itens/foice.png"},
	"vara_pesca": {"name": "Vara de pesca", "kind": Kind.FERRAMENTA, "weight": 1.0, "stack": 1,
		"icon": "res://assets/art/itens/vara_pesca.png"},
	# Circuitos e Carga (D24): cristal recarrega; circuitos se encaixam ao usar (só sem Graça).
	"cristal_corrente": {"name": "Cristal de Corrente", "kind": Kind.CONSUMIVEL, "weight": 0.2, "stack": 20,
		"icon": "res://assets/art/itens/cristal_corrente.png"},
	"circuito_lamina": {"name": "Circuito: Lâmina carregada", "kind": Kind.CIRCUITO, "weight": 0.3, "stack": 1,
		"icon": "res://assets/art/itens/circuito_lamina.png"},
	"circuito_descarga": {"name": "Circuito: Descarga", "kind": Kind.CIRCUITO, "weight": 0.3, "stack": 1,
		"icon": "res://assets/art/itens/circuito_descarga.png"},
	"circuito_vaso": {"name": "Circuito: Vaso", "kind": Kind.CIRCUITO, "weight": 0.3, "stack": 1,
		"icon": "res://assets/art/itens/circuito_vaso.png"},
}

static func _build_defs() -> Dictionary:
	var out: Dictionary = BASE_DEFS.duplicate(true)
	for id: String in GEAR:
		var g: Dictionary = GEAR[id]
		out[id] = {"name": g["name"], "kind": Kind.EQUIPAMENTO, "weight": g["weight"], "stack": 1,
			"icon": "res://assets/art/itens/%s.png" % id}
	return out


## O que cada criatura pode soltar: [item, quantidade, chance]. Cai no chão (D3).
static var DROPS: Dictionary = Catalog.load_json(DROPS_DATA).get("drops", {})


## Chance de soltar poção ao morrer (bestiário §3.11: fauna 0; o lobo 10% até a alquimia).
static func potion_chance(species: String) -> float:
	var t: Dictionary = Catalog.load_json(DROPS_DATA).get("pocao", {})
	return float(t.get(species, t.get("padrao", 0.0)))

enum Potion { VIDA, MANA, ESTAMINA }

## Efeito das poções, por tipo (as teclas 1/2/3 usam o tipo).
const POTIONS: Dictionary = {
	Potion.VIDA: {"def": "pocao_vida", "restore": 50},
	Potion.MANA: {"def": "pocao_mana", "restore": 40},
	Potion.ESTAMINA: {"def": "pocao_estamina", "restore": 40},
}

## Recarga compartilhada entre as poções, em segundos.
const POTION_COOLDOWN: float = 1.0
## Quantidade de cada poção com que um personagem novo começa.
const STARTING_POTIONS: int = 3


const CONSUMABLES_DATA: String = "res://data/itens/consumiveis.json"


## Efeito de um consumível novo (itens §3.9), ou vazio.
static func consumable(def: String) -> Dictionary:
	return Catalog.load_json(CONSUMABLES_DATA).get("itens", {}).get(def, {})


## Multiplicador do efeito pelo grau de quem fez (itens §3.5): poção Boa cura 55.
static func grade_mult(data: Dictionary) -> float:
	if not data.has("q"):
		return 1.0
	return float(Catalog.load_json(CONSUMABLES_DATA).get("grau_mult", {}).get(grade_of(int(data["q"])), 1.0))


static func exists(def: String) -> bool:
	return DEFS.has(def)


static func display_name(def: String) -> String:
	return DEFS[def]["name"] if DEFS.has(def) else def


static func weight(def: String) -> float:
	return float(DEFS[def]["weight"]) if DEFS.has(def) else 0.0


static func max_stack(def: String) -> int:
	return int(DEFS[def]["stack"]) if DEFS.has(def) else 1


## Ícone do item, ou null se a arte ainda não existe (a UI desenha um substituto).
static func icon(def: String) -> Texture2D:
	var path: String = DEFS[def].get("icon", "") if DEFS.has(def) else ""
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null


static func potion_def(kind: int) -> String:
	return POTIONS[kind]["def"]


static func potion_name(kind: int) -> String:
	return display_name(potion_def(kind))


## Tipo de poção de um item, ou -1 se não for poção.
static func potion_kind(def: String) -> int:
	for kind: int in POTIONS:
		if POTIONS[kind]["def"] == def:
			return kind
	return -1


static func new_instance(def: String, qty: int, data: Dictionary = {}) -> Dictionary:
	return {"uid": 0, "def": def, "qty": qty, "data": data.duplicate(true)}


## Inventário inicial de um personagem novo: [def, qty].
static func starting_items() -> Array:
	var out: Array = []
	for kind: int in POTIONS:
		out.append([potion_def(kind), STARTING_POTIONS])
	return out


# --- Equipamento --------------------------------------------------------------


static func is_gear(def: String) -> bool:
	return GEAR.has(def)


static func gear(def: String) -> Dictionary:
	return GEAR.get(def, {})


## Instância nova de equipamento com durabilidade cheia e, opcionalmente, bônus.
static func new_gear(def: String, bonus: Dictionary = {}) -> Dictionary:
	var data: Dictionary = {"dur": max_durability(def)}
	if not bonus.is_empty():
		data["bonus"] = bonus.duplicate()
	return new_instance(def, 1, data)


static func max_durability(def: String) -> int:
	return int(MAX_DURABILITY.get(int(gear(def).get("slot", Slot.ARMA)), 100))


## Atributo efetivo (attack/defense) de uma instância: base + bônus, ou 0 se quebrada (D16).
static func stat(instance: Variant, attr: String) -> int:
	if instance == null or not is_gear(instance["def"]):
		return 0
	var data: Dictionary = instance.get("data", {})
	if int(data.get("dur", 1)) <= 0:
		return 0
	return int(gear(instance["def"]).get(attr, 0)) + int(data.get("bonus", {}).get(attr, 0))


## Nome com bônus, ex.: "Arco curto +2".
static func instance_name(def: String, data: Dictionary) -> String:
	var total: int = 0
	for v: Variant in data.get("bonus", {}).values():
		total += int(v)
	return display_name(def) + (" +%d" % total if total > 0 else "")


# --- Item v2 (itens §3.3, §3.5; estado-persistente-v2/004): feitios, qualidade, artesão ---

## Feitios conhecidos -> slots onde cabem ("todos" = qualquer). Efeito e pesos: épico itens.
const FEITIOS: Dictionary = {
	"afiada": ["arma"], "reforcada": ["cabeca", "corpo", "arma_escudo"], "robusta": ["corpo", "cabeca"],
	"incansavel": ["todos"], "bento": ["todos"], "ligeira": ["arma"], "leve": ["todos"],
	"duravel": ["todos"], "isolada": ["cabeca", "corpo"], "absorvente": ["arma"], "runica": ["arma"],
	"encerada": ["cabeca", "corpo"], "velada": ["cabeca", "corpo"],
}
## Graus de qualidade por Q mínimo (itens §3.5): Comum, Bom, Fino, Obra-prima.
const GRADES: Array = [[98, "Obra-prima"], [85, "Fino"], [60, "Bom"], [0, "Comum"]]
const GRADE_MASTERWORK: String = "Obra-prima"
## Texto inscrito na Obra-prima e nome do artesão: tamanhos máximos.
const INSCRIPTION_MAX: int = 24
const CRAFTER_MAX: int = 16


## Grau pela qualidade Q (0–100).
static func grade_of(q: int) -> String:
	for g: Array in GRADES:
		if q >= int(g[0]):
			return g[1]
	return "Comum"


## Corrige o `data` de um item vindo do banco: feitios conhecidos e sem repetir
## ([{id, v}]), q em [0, 100], crafter e inscrição (só em Obra-prima) filtrados.
## Campos antigos (dur, bonus...) ficam como estão.
static func sanitize_data(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if out.has("feitios"):
		var seen: Dictionary = {}
		var clean: Array = []
		var raw: Variant = out["feitios"]
		if raw is Array:
			for f: Variant in raw:
				var id: String = str(f.get("id", "")) if f is Dictionary else str(f)
				if FEITIOS.has(id) and not seen.has(id):
					seen[id] = true
					clean.append({"id": id, "v": int(f.get("v", 0)) if f is Dictionary else 0})
		out["feitios"] = clean
	if out.has("q"):
		out["q"] = clampi(int(out["q"]), 0, 100)
	if out.has("crafter"):
		var c: String = _clean_text(str(out["crafter"]), CRAFTER_MAX)
		if c == "":
			out.erase("crafter")
		else:
			out["crafter"] = c
	if out.has("inscricao"):
		var t: String = _clean_text(str(out["inscricao"]), INSCRIPTION_MAX)
		if t == "" or grade_of(int(out.get("q", 0))) != GRADE_MASTERWORK:
			out.erase("inscricao")
		else:
			out["inscricao"] = t
	return out


## Texto curto e seguro: sem quebra de linha nem caracteres de controle, cortado.
static func _clean_text(s: String, max_len: int) -> String:
	var out: String = ""
	for ch: String in s.strip_edges():
		if ch.unicode_at(0) >= 32:
			out += ch
	return out.substr(0, max_len)


## Quanto custa consertar a instância (0 se não precisa ou não é equipamento).
static func repair_cost(instance: Variant) -> int:
	if instance == null or not is_gear(instance["def"]):
		return 0
	var missing: int = max_durability(instance["def"]) - int(instance["data"].get("dur", 0))
	if missing <= 0:
		return 0
	return ceili(missing * int(gear(instance["def"])["tier"]) * REPAIR_GOLD_PER_POINT)


## Equipamento aleatório de tier 1 com um bônus rolado.
static func roll_rare_gear(rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool: Array = []
	for id: String in GEAR:
		if int(GEAR[id]["tier"]) == 1:
			pool.append(id)
	var def: String = pool[rng.randi_range(0, pool.size() - 1)]
	var attr: String = "attack" if int(gear(def)["slot"]) == Slot.ARMA else "defense"
	var r: Array = BONUS_ROLLS[attr]
	return new_gear(def, {attr: rng.randi_range(r[0], r[1])})


## Kit de uma classe: [arma, cabeça ou ""] (D15).
const CLASS_KIT: Dictionary = {
	GameClasses.Id.VAGANTE: ["porrete", ""],
	GameClasses.Id.GUERREIRO: ["espada_ferro", "elmo_ferro"],
	GameClasses.Id.MAGO: ["cajado_carvalho", "chapeu_mago"],
	GameClasses.Id.ARQUEIRO: ["arco_curto", "capuz_cacador"],
	GameClasses.Id.CURADOR: ["cajado_folha", ""],
	GameClasses.Id.INVOCADOR: ["grimorio", "capuz_sombrio"],
	GameClasses.Id.VAGANTE_GRACA: ["cajado_carvalho", ""],
}
