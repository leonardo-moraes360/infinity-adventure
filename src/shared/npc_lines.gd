class_name NpcLines
extends RefCounted
## Seleção de fala de NPC (npcs §3.4): cada fala tem texto, condições, peso e prioridade.
## Filtra as que batem com o contexto do jogador, fica com a maior prioridade presente e sorteia
## pelo peso, excluindo as 3 últimas que esse jogador ouviu desse NPC. Puro (testável).

const RECENT: int = 3
## Intervalos de bark (§4): por NPC rand(25, 40) s; por jogador 15 s.
const CD_NPC: Vector2 = Vector2(25.0, 40.0)
const CD_PLAYER: float = 15.0
const BARK_RADIUS: float = 5.0
const BARK_SEEN: float = 10.0
const BARK_MAX: int = 70
const BARK_S: float = 3.5
const TICK_HZ: float = 2.0


## A fala bate com o contexto? Condições ausentes não filtram.
static func matches(cond: Dictionary, ctx: Dictionary) -> bool:
	for key: String in cond:
		var want: Variant = cond[key]
		match key:
			"nascimento", "exposicao", "periodo", "classe":
				if String(want) != String(ctx.get(key, "")):
					return false
			"nivel_min":
				if int(ctx.get("nivel", 1)) < int(want):
					return false
			"nivel_max":
				if int(ctx.get("nivel", 1)) > int(want):
					return false
			"capitulo":
				if int(ctx.get("capitulo", 0)) != int(want):
					return false
			"flags":
				for f: Variant in want:
					if not String(f) in ctx.get("flags", []):
						return false
			"sem_flags":
				for f: Variant in want:
					if String(f) in ctx.get("flags", []):
						return false
			"rep_faixa":
				for povo: String in want:
					if String(want[povo]) != String(ctx.get("rep_faixa", {}).get(povo, "")):
						return false
			"morte_recente", "usou_circuito_perto", "evento_ativo":
				if bool(want) != bool(ctx.get(key, false)):
					return false
	return true


## Escolhe uma fala de `lines` ([{texto, cond, peso, prio}]) para o contexto; `recent` = textos
## que esse jogador ouviu desse NPC (os 3 últimos ficam de fora); `fallback` quando nada bate.
static func pick(lines: Array, ctx: Dictionary, recent: Array, rng: RandomNumberGenerator, fallback: String = "") -> String:
	var best: int = -1
	var pool: Array = []
	for l: Variant in lines:
		if not l is Dictionary or not matches(l.get("cond", {}), ctx):
			continue
		var prio: int = int(l.get("prio", 0))
		if prio > best:
			best = prio
			pool = []
		if prio == best:
			pool.append(l)
	var last: Array = recent.slice(maxi(0, recent.size() - RECENT))
	var fresh: Array = pool.filter(func(l: Dictionary) -> bool: return not String(l["texto"]) in last)
	if fresh.is_empty():
		fresh = pool
	if fresh.is_empty():
		return fallback
	var total: float = 0.0
	for l: Dictionary in fresh:
		total += float(l.get("peso", 1.0))
	var x: float = rng.randf() * total
	for l: Dictionary in fresh:
		x -= float(l.get("peso", 1.0))
		if x < 0.0:
			return String(l["texto"])
	return String(fresh[-1]["texto"])


## Faixa de reputação (npcs §4) para Vila e Raízes.
static func rep_band(value: int) -> String:
	if value >= 600:
		return "um_dos_nossos"
	if value >= 300:
		return "de_casa"
	if value >= 100:
		return "conhecido"
	return "estranho"
