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
## Ouro que cada criatura solta: [mínimo, máximo] antes do k_ouro_abate (economia §4.1).
static var GOLD_DROP: Dictionary = Catalog.load_json(DROPS_DATA).get("ouro", {})
const ECONOMY_DATA: String = "res://data/economia/economia.json"


## Moedas de um abate (economia F4.1): round(U(min, max) · k_ouro_abate), meio para cima.
static func gold_for_kill(species: String, rng: RandomNumberGenerator) -> int:
	if not GOLD_DROP.has(species):
		return 0
	var r: Array = GOLD_DROP[species]
	var u: int = rng.randi_range(int(r[0]), int(r[1]))
	return floori(u * float(Catalog.load_json(ECONOMY_DATA).get("k_ouro_abate", 1.0)) + 0.5)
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
	# Proteção de clima (itens §3.14): trocam defesa por proteção (−30% da peça de referência).
	"capa_encerada": {"name": "Capa encerada", "slot": Slot.CORPO, "tier": 1, "defense": 1, "weight": 2.5},
	"capuz_pele_lobo": {"name": "Capuz de pele de lobo", "slot": Slot.CABECA, "tier": 1, "defense": 2, "weight": 1.0},
	"cota_malha": {"name": "Cota de malha", "slot": Slot.CORPO, "tier": 2, "defense": 5, "weight": 9.0},
}

## Chance de equipamento por criatura e zona, tier 2 por fonte e viés de classe (itens §3.4,
## §3.6, §4.2): data/itens/drops_equipamento.json.
const GEAR_DROPS_DATA: String = "res://data/itens/drops_equipamento.json"
## Feitios e raridade (itens §3.2, §3.3; ADR-0006): data/itens/feitios.json.
const FEITIOS_DATA: String = "res://data/itens/feitios.json"
## Armas e cabeças da Academia (com Graça); o resto é da Trincheira (itens §3.1). A story
## de procedência leva isto para os dados.
const ACADEMIA: Array[String] = ["cajado", "cajado_folha", "livro", "orbe", "chapeu_mago"]
## Peças de nome feminino (concordância do feitio no nome).
const FEMININE: Array[String] = ["espada_ferro", "espada_aco", "lanca_ferro", "lanca_aco", "besta_leve",
	"besta_pesada", "adagas_ferro", "adagas_aco", "cota_malha"]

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
	# Objeto pessoal do rendido executado (bestiário §3.8; itens §3.13): material de missão ou troca.
	"presa_rendido": {"name": "Presa de goblin", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 20,
		"icon": "res://assets/art/itens/presa_rendido.png"},
	# Secundário e achado da coleta (oficios §3.2; itens §3.8: V 8 e 4).
	# Itens de missão do arco do Cinzento (historia §3.4, §3.5): sem valor de venda.
	"pelo_chamuscado": {"name": "Pelo chamuscado", "kind": Kind.MATERIAL, "weight": 0.05, "stack": 1,
		"icon": "res://assets/art/itens/pelo_chamuscado.png"},
	"amuleto_seiva": {"name": "Amuleto de seiva", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 1,
		"icon": "res://assets/art/itens/amuleto_seiva.png"},
	"coracao_cinza": {"name": "Coração de Cinza", "kind": Kind.MATERIAL, "weight": 0.5, "stack": 1,
		"icon": "res://assets/art/itens/coracao_cinza.png"},
	"coracao_apagado": {"name": "Coração apagado", "kind": Kind.MATERIAL, "weight": 0.5, "stack": 1,
		"icon": "res://assets/art/itens/coracao_cinza.png"},
	"amuleto_bruxa": {"name": "Amuleto da bruxa", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 1,
		"icon": "res://assets/art/itens/amuleto_bruxa.png"},
	"raiz_de_bruxa": {"name": "Raiz-de-bruxa", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/raiz_de_bruxa.png"},
	"flor_da_lua": {"name": "Flor-da-lua", "kind": Kind.MATERIAL, "weight": 0.05, "stack": 50,
		"icon": "res://assets/art/itens/flor_da_lua.png"},
	"musgo_de_veio": {"name": "Musgo-de-veio", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/musgo_de_veio.png"},
	"resina_pinheiro": {"name": "Resina de pinheiro", "kind": Kind.MATERIAL, "weight": 0.2, "stack": 30,
		"icon": "res://assets/art/itens/resina_pinheiro.png"},
	"sucata_trincheira": {"name": "Sucata de trincheira", "kind": Kind.MATERIAL, "weight": 0.5, "stack": 30,
		"icon": "res://assets/art/itens/sucata_trincheira.png"},
	# Intermediários da produção (oficios §3.4; V = soma dos insumos, §3.8).
	"barra_ferro": {"name": "Barra de ferro", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 20,
		"icon": "res://assets/art/itens/barra_ferro.png"},
	"tabua": {"name": "Tábua", "kind": Kind.MATERIAL, "weight": 1.5, "stack": 20,
		"icon": "res://assets/art/itens/tabua.png"},
	# Coleta e pesca (D23): materiais e ferramentas (basta carregar a ferramenta).
	"madeira": {"name": "Madeira", "kind": Kind.MATERIAL, "weight": 1.0, "stack": 20,
		"icon": "res://assets/art/itens/madeira.png"},
	"erva": {"name": "Erva", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/erva.png"},
	"fruta_silvestre": {"name": "Fruta silvestre", "kind": Kind.MATERIAL, "weight": 0.1, "stack": 50,
		"icon": "res://assets/art/itens/fruta_silvestre.png"},
	"trigo": {"name": "Trigo", "kind": Kind.MATERIAL, "weight": 0.2, "stack": 50,
		"icon": "res://assets/art/itens/trigo.png"},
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
	var names: Dictionary = Catalog.load_json(NAMES_DATA).get("itens", {})
	for id: String in GEAR:
		var g: Dictionary = GEAR[id]
		out[id] = {"name": String(names.get(id, {}).get("nome", g["name"])), "kind": Kind.EQUIPAMENTO,
			"weight": g["weight"], "stack": 1, "icon": "res://assets/art/itens/%s.png" % id}
	return out


## Nomes sóbrios pela procedência, gênero e descrição do mundo (itens §3.1; V16).
const NAMES_DATA: String = "res://data/itens/nomes.json"
## Relíquias escritas à mão (itens §3.7).
const RELICS_DATA: String = "res://data/itens/reliquias.json"


## Descrição do mundo da peça (vai no tooltip, não no nome).
static func description(def: String) -> String:
	return String(Catalog.load_json(NAMES_DATA).get("itens", {}).get(def, {}).get("desc", ""))


static func relic_def(id: String) -> Dictionary:
	return Catalog.load_json(RELICS_DATA).get("reliquias", {}).get(id, {})


## Instância de uma Relíquia: base tier 2, feitios fixos, `data.reliquia` = id.
static func new_relic(id: String) -> Dictionary:
	var r: Dictionary = relic_def(id)
	var it: Dictionary = new_gear(String(r["base"]), {}, r["feitios"], "reliquia")
	it["data"]["reliquia"] = id
	it["data"]["dur"] = max_durability_of(it)
	return it


## Traço de Relíquia vestido (`traco` de reliquias.json): o valor, ou 0 sem a peça.
static func relic_trait(slots: Array, traco: String) -> float:
	for it: Variant in slots:
		if it == null or int(it.get("data", {}).get("dur", 1)) <= 0:
			continue
		var r: Dictionary = relic_def(String(it.get("data", {}).get("reliquia", "")))
		if String(r.get("traco", "")) == traco:
			return float(r["valor"])
	return 0.0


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


## Ícone genérico de fallback para item no chão (trouxinha 40×40).
const GROUND_FALLBACK_ICON: String = "res://assets/art/itens/item_chao.png"


## Caminho do ícone de uma instância (Relíquias usam ícone próprio antes do item base).
static func icon_path(def: String, data: Dictionary = {}) -> String:
	var relic_id: String = String(data.get("reliquia", ""))
	if relic_id != "":
		var rpath: String = "res://assets/art/itens/%s.png" % relic_id
		if ResourceLoader.exists(rpath):
			return rpath
	return String(DEFS[def].get("icon", "")) if DEFS.has(def) else ""


## Ícone do item (40×40), ou null se a arte ainda não existe (a UI desenha um substituto).
static func icon(def: String, data: Dictionary = {}) -> Texture2D:
	var path: String = icon_path(def, data)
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


## Instância nova de equipamento com durabilidade cheia e, opcionalmente, bônus antigo
## (vira feitio, itens §5) ou feitios [{id, v}] e raridade.
static func new_gear(def: String, bonus: Dictionary = {}, feitios: Array = [], rarity: String = "") -> Dictionary:
	var data: Dictionary = {}
	if not bonus.is_empty():
		data["bonus"] = bonus.duplicate()
	if not feitios.is_empty():
		data["feitios"] = feitios.duplicate(true)
	if rarity != "":
		data["rar"] = rarity
	data = sanitize_data(data)
	data["dur"] = max_durability_of({"def": def, "data": data})
	return new_instance(def, 1, data)


static func max_durability(def: String) -> int:
	return int(MAX_DURABILITY.get(int(gear(def).get("slot", Slot.ARMA)), 100))


## Atributo efetivo (attack/defense) de uma instância: base + feitio (Afiada, Reforçada) e
## bônus antigo, ou 0 se quebrada (D16).
static func stat(instance: Variant, attr: String) -> int:
	if instance == null or not is_gear(instance["def"]):
		return 0
	var data: Dictionary = instance.get("data", {})
	if int(data.get("dur", 1)) <= 0:
		return 0
	return roundi(int(gear(instance["def"]).get(attr, 0)) * quality_mult(data)) + int(data.get("bonus", {}).get(attr, 0)) \
		+ int(feitio_values(data).get(attr, 0))  # grau de artesão multiplica o atributo base (§3.5)


## Nome com os feitios, ex.: "Machado de ferro, afiado e isolado" (itens §3.3).
static func instance_name(def: String, data: Dictionary) -> String:
	var adjs: Array[String] = []
	var fem: int = 1 if String(Catalog.load_json(NAMES_DATA).get("itens", {}).get(def, {}).get("g", "f" if def in FEMININE else "m")) == "f" else 0
	for f: Variant in data.get("feitios", []):
		var fd: Dictionary = feitio_def(str(f.get("id", "")) if f is Dictionary else str(f))
		if not fd.is_empty():
			adjs.append(String(fd["adj"][fem]))
	var total: int = 0
	for v: Variant in data.get("bonus", {}).values():
		total += int(v)
	var base_name: String = String(relic_def(String(data.get("reliquia", ""))).get("nome", display_name(def)))
	if data.has("reliquia"):
		return base_name  # Relíquia: nome próprio, sem lista de feitios
	var name: String = base_name + (" +%d" % total if total > 0 else "")
	if adjs.is_empty():
		return name
	if adjs.size() == 1:
		return "%s, %s" % [name, adjs[0]]
	return "%s, %s e %s" % [name, ", ".join(adjs.slice(0, adjs.size() - 1)), adjs[-1]]


# --- Feitios e raridade (itens §3.2, §3.3, §4.1) -------------------------------------

static func feitios_data() -> Dictionary:
	return Catalog.load_json(FEITIOS_DATA)


static func feitio_def(id: String) -> Dictionary:
	return feitios_data().get("feitios", {}).get(id, {})


## Procedência da peça: "academia" ou "trincheira" (itens §3.1).
static func procedencia(def: String) -> String:
	var named: Dictionary = Catalog.load_json(NAMES_DATA).get("itens", {}).get(def, {})
	if named.has("proc"):
		return String(named["proc"])
	var g: Dictionary = gear(def)
	return "academia" if String(g.get("weapon", g.get("look", ""))) in ACADEMIA or def in ACADEMIA else "trincheira"


## Nascimento que o feitio serve ("graca", "sem_graca" ou "" = todos).
static func feitio_active(id: String, has_grace: bool) -> bool:
	match String(feitio_def(id).get("nascimento", "")):
		"graca":
			return has_grace
		"sem_graca":
			return not has_grace
	return true


## Soma por atributo dos feitios do item (todos, ativos ou não).
static func feitio_values(data: Dictionary, has_grace: Variant = null) -> Dictionary:
	var out: Dictionary = {}
	for f: Variant in data.get("feitios", []):
		if not f is Dictionary:
			continue
		var id: String = str(f.get("id", ""))
		if has_grace != null and not feitio_active(id, bool(has_grace)):
			continue  # inerte para este nascimento (§3.3)
		var attr: String = String(feitio_def(id).get("atributo", ""))
		if attr != "":
			out[attr] = int(out.get(attr, 0)) + int(f.get("v", 0))
	return out


## Bônus do equipamento vestido (só itens inteiros, só feitios ativos para o nascimento):
## {max_hp, max_stamina, max_mana, basic_cd_pct, exposure_pct, charge_per_kill, spell_pct, clima_p, velada}.
static func gear_bonus(slots: Array, has_grace: bool) -> Dictionary:
	var out: Dictionary = {}
	for it: Variant in slots:
		if it == null or not is_gear(it["def"]) or int(it.get("data", {}).get("dur", 1)) <= 0:
			continue
		var vals: Dictionary = feitio_values(it.get("data", {}), has_grace)
		for k: String in vals:
			if k in ["attack", "defense"]:
				continue  # já entram por stat()
			out[k] = int(out.get(k, 0)) + int(vals[k])
	return out


## Durabilidade máxima da instância (Durável soma %; itens §5: conserto usa esta).
static func max_durability_of(instance: Variant) -> int:
	var base: int = max_durability(instance["def"])
	var pct: int = int(feitio_values(instance.get("data", {})).get("dur_pct", 0))
	return roundi(base * (1.0 + pct / 100.0) * quality_mult(instance.get("data", {})))


## Peso da instância (Leve tira %).
static func instance_weight(instance: Variant) -> float:
	var w: float = weight(instance["def"])
	if is_gear(instance["def"]):
		w *= 1.0 - int(feitio_values(instance.get("data", {})).get("weight_pct", 0)) / 100.0
	return w


## Raridade sorteada (F4.1): pesos base × k da criatura.
static func roll_rarity(species: String, rng: RandomNumberGenerator) -> String:
	var r: Dictionary = feitios_data()["raridade"]
	var k: Dictionary = r.get("k", {}).get(species, {})
	var total: float = 0.0
	var w: Dictionary = {}
	for id: String in r["ordem"]:
		w[id] = float(r["pesos"][id]) * float(k.get(id, 1.0))
		total += w[id]
	var x: float = rng.randf() * total
	for id: String in r["ordem"]:
		x -= w[id]
		if x < 0.0:
			return id
	return r["ordem"][0]


## Slots de feitio da peça: "arma" (+ "arma_escudo" se tem defesa), "cabeca" ou "corpo".
static func _feitio_slots(def: String) -> Array:
	var g: Dictionary = gear(def)
	match int(g.get("slot", Slot.ARMA)):
		Slot.CABECA:
			return ["cabeca", "todos"]
		Slot.CORPO:
			return ["corpo", "todos"]
	return ["arma", "todos", "arma_escudo"] if int(g.get("defense", 0)) > 0 else ["arma", "todos"]


## Sorteia `n` feitios sem repetir, pelo peso da procedência e só os que cabem no slot.
static func roll_feitios(def: String, n: int, rng: RandomNumberGenerator) -> Array:
	var col: int = 1 if procedencia(def) == "academia" else 0
	var tier: int = int(gear(def).get("tier", 1))
	var slots: Array = _feitio_slots(def)
	var out: Array = []
	var all: Dictionary = feitios_data()["feitios"]
	for i: int in n:
		var pool: Dictionary = {}
		var total: float = 0.0
		for id: String in all:
			var fd: Dictionary = all[id]
			var fits: bool = false
			for s: Variant in fd["slots"]:
				if String(s) in slots:
					fits = true
			var w: float = float(fd["peso"][col])
			if fits and w > 0.0 and not out.any(func(f: Dictionary) -> bool: return f["id"] == id):
				pool[id] = w
				total += w
		if pool.is_empty():
			break
		var x: float = rng.randf() * total
		var pick: String = pool.keys()[-1]
		for id: String in pool:
			x -= pool[id]
			if x < 0.0:
				pick = id
				break
		var fd: Dictionary = all[pick]
		var v: int = rng.randi_range(int(fd["faixa"][0]), int(fd["faixa"][1]))
		if fd.get("por_tier", false):
			v *= tier
		out.append({"id": pick, "v": v})
	return out


# --- Item v2 (itens §3.3, §3.5; estado-persistente-v2/004): feitios, qualidade, artesão ---

## Feitios conhecidos (ids do catálogo em data/itens/feitios.json).
static var FEITIOS: Dictionary = Catalog.load_json(FEITIOS_DATA).get("feitios", {})
## Graus de qualidade por Q mínimo (itens §3.5): Comum, Bom, Fino, Obra-prima.
const GRADES: Array = [[98, "Obra-prima"], [85, "Fino"], [60, "Bom"], [0, "Comum"]]
const GRADE_MASTERWORK: String = "Obra-prima"
## Texto inscrito na Obra-prima e nome do artesão: tamanhos máximos.
const INSCRIPTION_MAX: int = 24
const CRAFTER_MAX: int = 16


const QUALITY_DATA: String = "res://data/itens/qualidade.json"


## Qualidade de artesão (F4.3): Q = clamp(50 + 2·min(L_of − L_rec, 10) + B_mat + U, 0, 100).
## `u` é o sorteio uniforme em [−15, 15], feito por quem chama no servidor.
static func quality_q(l_of: int, l_rec: int, b_mat: int, u: int) -> int:
	var c: Dictionary = Catalog.load_json(QUALITY_DATA)["q"]
	var lvl: int = clampi(l_of - l_rec, 0, int(c["corte_nivel"]))
	var spread: int = int(c["sorteio"])
	return clampi(int(c["base"]) + int(c["por_nivel"]) * lvl + b_mat + clampi(u, -spread, spread), 0, 100)


## Multiplicador de atributo e durabilidade pelo grau (§3.5); 1 sem `q` (item que caiu).
static func quality_mult(data: Dictionary) -> float:
	if not data.has("q"):
		return 1.0
	return float(Catalog.load_json(QUALITY_DATA)["grau_mult"].get(grade_of(int(data["q"])), 1.0))


## Estado de desgaste pela durabilidade (§3.11): Novo, Gasto, Avariado ou Quebrado.
static func wear_state(instance: Variant) -> String:
	if instance == null or not is_gear(instance["def"]):
		return ""
	var ratio: float = float(instance.get("data", {}).get("dur", 0)) / maxf(1.0, float(max_durability_of(instance)))
	for row: Array in Catalog.load_json(QUALITY_DATA)["desgaste"]:
		if ratio >= float(row[0]):
			return String(row[1])
	return "Quebrado"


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
	if out.get("bonus") is Dictionary and not out.has("feitios"):  # bônus antigo vira feitio (§5)
		var old: Dictionary = out["bonus"]
		var conv: Array = []
		if int(old.get("attack", 0)) > 0:
			conv.append({"id": "afiada", "v": int(old["attack"])})
		if int(old.get("defense", 0)) > 0:
			conv.append({"id": "reforcada", "v": int(old["defense"])})
		out["feitios"] = conv
		out.erase("bonus")
	if out.has("rar") and not str(out["rar"]) in feitios_data().get("raridade", {}).get("ordem", []):
		out.erase("rar")
	if out.has("reliquia") and relic_def(str(out["reliquia"])).is_empty():
		out.erase("reliquia")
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
	var missing: int = max_durability_of(instance) - int(instance["data"].get("dur", 0))
	if missing <= 0:
		return 0
	return ceili(missing * int(gear(instance["def"])["tier"]) * REPAIR_GOLD_PER_POINT)


## Chance de um abate soltar equipamento (§3.6): por espécie e zona ("*" = qualquer).
static func gear_drop_chance(species: String, zone: int) -> float:
	var c: Dictionary = Catalog.load_json(GEAR_DROPS_DATA).get("chance", {}).get(species, {})
	return float(c.get(str(zone), c.get("*", 0.0)))


## Chance de o equipamento que caiu ser tier 2 (§3.6): urso 40%, zona 4 20%, resto 0.
static func tier2_chance(species: String, zone: int) -> float:
	var t: Dictionary = Catalog.load_json(GEAR_DROPS_DATA).get("tier2", {})
	return maxf(float(t.get("especie", {}).get(species, 0.0)), float(t.get("zona", {}).get(str(zone), 0.0)))


## Peças do tier que a classe usa: armas da classe + toda cabeça e corpo (§3.4).
static func class_pool(tier: int, class_id: int) -> Array:
	var out: Array = []
	for id: String in GEAR:
		var g: Dictionary = GEAR[id]
		if int(g["tier"]) != tier:
			continue
		if int(g["slot"]) != Slot.ARMA or GameClasses.can_use_weapon(class_id, String(g.get("weapon", ""))):
			out.append(id)
	return out


## Drop de equipamento de um abate (§3.4, §3.6): {} se não caiu. Viés β para a classe de quem
## abateu; tier 2 só de urso e da zona 4.
static func roll_gear_drop(species: String, zone: int, class_id: int, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() >= gear_drop_chance(species, zone):
		return {}
	var tier: int = 2 if rng.randf() < tier2_chance(species, zone) else 1
	return roll_rare_gear(rng, species, tier, class_id)


## Equipamento aleatório do tier com raridade (F4.1) e feitios (§3.3). `species` dá o k da
## raridade; com `class_id` ≥ 0, o item sai com probabilidade β do conjunto da classe (F4.2).
## Relíquia só de quem está na lista (urso, §3.7): sai uma das escritas à mão; nos outros vira Raro.
static func roll_rare_gear(rng: RandomNumberGenerator = null, species: String = "", tier: int = 1, class_id: int = -1) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool: Array = []
	for id: String in GEAR:
		if int(GEAR[id]["tier"]) == tier:
			pool.append(id)
	if class_id >= 0 and rng.randf() < float(Catalog.load_json(GEAR_DROPS_DATA).get("beta", 0.6)):
		var own: Array = class_pool(tier, class_id)
		if not own.is_empty():
			pool = own
	var def: String = pool[rng.randi_range(0, pool.size() - 1)]
	var rarity: String = roll_rarity(species, rng)
	if rarity == "reliquia":
		var rel: Dictionary = Catalog.load_json(RELICS_DATA)
		if species in rel.get("especies", []):
			var ids: Array = rel["reliquias"].keys()
			return new_relic(ids[rng.randi_range(0, ids.size() - 1)])
		rarity = "raro"
	var n: int = int(feitios_data()["raridade"]["feitios"][rarity])
	return new_gear(def, {}, roll_feitios(def, n, rng), rarity)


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


# --- Proteção de clima e Velada (itens §3.14, §4.6, §4.7) ----------------------------

const WEATHER_PROTECTION_DATA: String = "res://data/itens/protecao_clima.json"


## Proteção somada do equipamento contra o estado `state` (F4.6), com teto 0,75. Peças
## quebradas não protegem; o feitio Encerada vale +0,25 contra garoa e chuva.
static func weather_protection(slots: Array, state: String) -> float:
	var d: Dictionary = Catalog.load_json(WEATHER_PROTECTION_DATA)
	var total: float = 0.0
	for it: Variant in slots:
		if it == null or not is_gear(it["def"]) or int(it.get("data", {}).get("dur", 1)) <= 0:
			continue
		total += float(d.get("pecas", {}).get(it["def"], {}).get(state, 0.0))
		if state in d.get("feitio_encerada", []):
			total += int(feitio_values(it.get("data", {})).get("clima_p", 0)) / 100.0
	return minf(float(d.get("teto", 0.75)), total)


## Penalidade efetiva (F4.6) de um multiplicador de clima: o quanto ele tira (1 − k) cai por
## (1 − proteção). Ex.: estamina ×0,9 com p = 0,65 → ×0,965.
static func protected_factor(k: float, protection: float) -> float:
	return 1.0 - (1.0 - k) * (1.0 - protection)


## Peso de alvo dos autômatos (F4.7): W_base · (1 + b_G · v); v = 1 com Graça, 0,5 com Graça
## e Velada (não empilha), 0 sem Graça.
static func automaton_weight(w_base: float, b_g: float, has_grace: bool, has_velada: bool) -> float:
	var v: float = 0.0
	if has_grace:
		v = float(Catalog.load_json(WEATHER_PROTECTION_DATA).get("velada_v", 0.5)) if has_velada else 1.0
	return w_base * (1.0 + b_g * v)

