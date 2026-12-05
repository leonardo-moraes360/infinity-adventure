class_name Dreams
extends RefCounted
## Sonhos vazados pela Exposição (historia-e-progressao §3.6, §4): só para quem nasceu sem
## Graça, à noite, numa zona do arco, com o capítulo do fragmento iniciado e Exposição atual ≥
## o limiar. Cada fragmento toca uma vez (`story.dreams`). Regra pura; o servidor chama.

const DATA: String = "res://data/historia/sonhos.json"


static func data() -> Dictionary:
	return Catalog.load_json(DATA)


## Exposição mínima do fragmento de índice `i` (1..6): L1 + passo × (i − 1).
static func threshold(i: int) -> int:
	var d: Dictionary = data()
	return int(d.get("L1", 25)) + int(d.get("passo", 10)) * (i - 1)


## Próximo fragmento a tocar (o de menor índice que cabe), ou {} se nenhum.
## {id, texto, indice}. `zone` é o id de zona do tile (MapPalette.ZONAS).
static func next_dream(story: Dictionary, exposure: float, zone: int, night: bool, has_grace: bool) -> Dictionary:
	if has_grace or not night:
		return {}
	var seen: Array = story.get("dreams", [])
	var chapter: int = int(story.get("chapter", 0))
	var frags: Array = data().get("fragmentos", [])
	for i: int in frags.size():
		var f: Dictionary = frags[i]
		if String(f["id"]) in seen:
			continue
		if exposure < threshold(i + 1) or chapter < int(f.get("capitulo", 0)):
			continue
		if not zone in (f.get("zonas", []) as Array).map(func(z: Variant) -> int: return int(z)):
			continue
		return {"id": String(f["id"]), "texto": String(f["texto"]), "indice": i + 1}
	return {}


## Grava o fragmento visto e o nome do sonho no códex.
static func mark_seen(story: Dictionary, id: String) -> void:
	var seen: Array = story.get("dreams", [])
	if not id in seen:
		seen.append(id)
	story["dreams"] = seen
	Story.hear(story, "sonho")
