class_name Story
extends RefCounted
## Estado narrativo do arco do Cinzento por personagem (historia-e-progressao §3.3, §3.4, §3.9):
## capítulo alcançado, nomes do Cinzento ouvidos (códex), títulos e desfechos exclusivos. Tudo
## opera no dicionário `story` de `Quests.fresh_story()`; o servidor chama, o cliente só lê.

const DATA: String = "res://data/historia/codex.json"
## Prefixo das flags que são títulos ganhos.
const TITLE_PREFIX: String = "titulo:"


static func data() -> Dictionary:
	return Catalog.load_json(DATA)


## Chaves do códex (os nomes de §3.3), na ordem dos dados.
static func codex_keys() -> Array:
	return data().get("nomes", {}).keys()


## Entra no capítulo `n` (aceitar uma missão dele). O capítulo nunca volta. Devolve se mudou.
static func enter_chapter(story: Dictionary, n: int) -> bool:
	var c: int = clampi(n, 0, Quests.CHAPTER_MAX)
	if c <= int(story.get("chapter", 0)):
		return false
	story["chapter"] = c
	return true


## Ouve o nome `key` do Cinzento: grava no códex uma vez. Ao completar todos, ganha o título.
## Devolve se foi um nome novo.
static func hear(story: Dictionary, key: String) -> bool:
	if not key in codex_keys():
		return false
	var codex: Array = story.get("codex", [])
	if key in codex:
		return false
	codex.append(key)
	story["codex"] = codex
	if codex_keys().all(func(k: Variant) -> bool: return k in codex):
		add_flag(story, TITLE_PREFIX + String(data().get("titulo_todos", "")))
	return true


## Grava a flag `f`. Os desfechos do Cinzento (`Quests.EXCLUSIVE_FLAGS`) são exclusivos: se já
## há outro, recusa. Devolve se a flag ficou gravada (já estar lá conta como gravada).
static func add_flag(story: Dictionary, f: String) -> bool:
	var flags: Array = story.get("flags", [])
	if f in flags:
		return true
	if f in Quests.EXCLUSIVE_FLAGS and not ending(story).is_empty():
		return false
	flags.append(f)
	story["flags"] = flags
	return true


## Desfecho do personagem (uma das `Quests.EXCLUSIVE_FLAGS`) ou "".
static func ending(story: Dictionary) -> String:
	for f: Variant in story.get("flags", []):
		if String(f) in Quests.EXCLUSIVE_FLAGS:
			return String(f)
	return ""


## Títulos ganhos (sem o prefixo).
static func titles(story: Dictionary) -> Array:
	var out: Array = []
	for f: Variant in story.get("flags", []):
		if String(f).begins_with(TITLE_PREFIX):
			out.append(String(f).substr(TITLE_PREFIX.length()))
	return out


## Personagem anterior aos capítulos (historia §5): quem já fez "Rastros do Cinzento" entra no
## cap. 2 com o "Pelo chamuscado" dado como entregue. Idempotente.
static func migrate(quests: Dictionary, story: Dictionary) -> void:
	var m: Dictionary = data().get("migracao", {})
	var id: String = String(m.get("missao", ""))
	if id == "" or String(quests.get(id, {}).get("state", "")) != Quests.DONE:
		return
	enter_chapter(story, int(m.get("capitulo", 0)))
	for f: Variant in m.get("flags", []):
		add_flag(story, String(f))


## Sonhos que garantem a camada 4 por conta própria (historia §3.5 rota B, requisito 2).
const DREAMS_FOR_LAYER_4: int = 3


## A bruxa lê um sonho por quem não ouviu os seus (historia §3.6): com Graça, ou sem Graça com
## menos de 3 fragmentos. Grava `sonho_emprestado` e o nome do sonho no códex. Devolve se emprestou.
static func lend_dream(story: Dictionary) -> bool:
	if (story.get("dreams", []) as Array).size() >= DREAMS_FOR_LAYER_4:
		return false
	add_flag(story, "sonho_emprestado")
	hear(story, "sonho")
	return true


## Recebeu a camada 4 (3+ sonhos ou o emprestado).
static func has_layer_4(story: Dictionary) -> bool:
	return (story.get("dreams", []) as Array).size() >= DREAMS_FOR_LAYER_4 or "sonho_emprestado" in story.get("flags", [])


const ENDINGS: String = "res://data/historia/desfechos.json"


static func endings() -> Dictionary:
	return Catalog.load_json(ENDINGS)


## Fecha o arco com o desfecho `flag` (historia §3.5): grava a flag (exclusiva), o título e a
## reputação. Devolve o bloco de dados do desfecho (itens, fala, sonho) ou {} se recusou
## (já havia outro desfecho).
static func resolve_ending(story: Dictionary, flag: String) -> Dictionary:
	var d: Dictionary = endings().get(flag, {})
	if d.is_empty() or not ending(story).is_empty() or not add_flag(story, flag):
		return {}
	add_flag(story, TITLE_PREFIX + String(d.get("titulo", "")))
	var rep: Dictionary = story.get("rep", {})
	for povo: String in d.get("rep", {}):
		rep[povo] = clampi(int(rep.get(povo, 0)) + int(d["rep"][povo]), 0, 1000)
	story["rep"] = rep
	return d


## Nomes dos capítulos (historia §3.4), para o diário.
const CHAPTER_NAMES: Array[String] = ["", "Os que voltam", "As raízes", "Cinza nos pinheiros", "A Pedra do Uivo"]


## Vista do diário do arco (só o que o personagem já tem; nada de spoiler): capítulo, os nomes
## do Cinzento (os não ouvidos como "???"), os sonhos vistos e os títulos.
static func journal(story: Dictionary) -> Dictionary:
	var heard: Array = story.get("codex", [])
	var names: Array = []
	var all: Dictionary = data().get("nomes", {})
	for k: String in all:
		names.append([String(all[k]["quem"]), String(all[k]["nome"])] if k in heard else ["???", "???"])
	var dreams: Array = []
	var frags: Array = Dreams.data().get("fragmentos", [])
	for f: Dictionary in frags:
		if String(f["id"]) in story.get("dreams", []):
			dreams.append(String(f["texto"]))
	var c: int = int(story.get("chapter", 0))
	return {"capitulo": c, "capitulo_nome": CHAPTER_NAMES[clampi(c, 0, CHAPTER_NAMES.size() - 1)],
		"nomes": names, "sonhos": dreams, "titulos": titles(story),
		"emprestado": "sonho_emprestado" in story.get("flags", [])}
