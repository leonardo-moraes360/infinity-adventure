class_name Surrender
extends RefCounted
## Rendição de um povo (missoes §3.9; regras no bestiário §3.8, reputação em npcs §4): o
## derrotado ajoelha por uma janela; quem o feriu escolhe "Vá embora." (poupar, um toque) ou
## "Não." (executar, segurando). Vale a primeira escolha que o servidor processa; sem
## resposta na janela, conta como poupar. A reputação muda só para quem decidiu (na omissão,
## ninguém decidiu: ninguém ganha). Para objetivos, qualquer fim (poupar, executar, omissão ou
## fuga) conta como derrota. Puro: o dono do nó (o povo, quando existir) chama e aplica.

const SPARE: String = "poupar"
const EXECUTE: String = "executar"
const OMIT: String = "omissao"
const FLED: String = "fuga"

## Povo do rendido: espinho, goblins, orcs (Reputation.HOSTILE).
var povo: String
## Quem o feriu (peer ids): só eles podem decidir e contam a derrota nos objetivos.
var hitters: PackedInt32Array
var left: float
## Fim: "" enquanto aberta; senão SPARE, EXECUTE, OMIT ou FLED.
var outcome: String = ""
var decided_by: int = 0


func _init(people: String, who: PackedInt32Array, window_s: float = -1.0) -> void:
	povo = people
	hitters = who
	left = window_s if window_s > 0.0 else float(cfg().get("janela_s", 20))


static func cfg() -> Dictionary:
	return Catalog.load_json(Quests.RULES).get("rendicao", {})


## Caixa da rendição (texto e opções no formato da NpcDialog: [id, texto, sem volta, segurar]).
static func view(people_name: String) -> Dictionary:
	return {"texto": "%s larga a arma e baixa a cabeça." % people_name,
		"opcoes": [[SPARE, "Vá embora.", false, false], [EXECUTE, "Não.", true, true]]}


## `peer` escolhe. Aplica a reputação em `story` (só de quem decidiu) e devolve "" ou o motivo.
func decide(peer: int, choice: String, story: Dictionary, day: String, witness: bool = true) -> String:
	if outcome != "":
		return "Já decidido."
	if not peer in hitters:
		return "Só quem lutou com ele decide."
	if choice == SPARE:
		Reputation.spare(story, povo, day)
	elif choice == EXECUTE:
		Reputation.execute(story, povo, day, witness)
	else:
		return "?"
	outcome = choice
	decided_by = peer
	return ""


## Passa o tempo da janela. Devolve true quando ela acabou agora (omissão = poupar).
func tick(dt: float) -> bool:
	if outcome != "":
		return false
	left -= dt
	if left > 0.0:
		return false
	outcome = OMIT
	return true


## O rendido fugiu (bestiário): fecha sem decisão.
func flee() -> void:
	if outcome == "":
		outcome = FLED


## Conta a derrota nos objetivos de todos que feriram: um `matar` contra o povo se cumpre com
## qualquer fim. `quests_of(peer)` devolve o dicionário de missões do jogador (ou {}).
## Devolve {peer: [missões que avançaram]}.
func count_defeat(species: String, quests_of: Callable) -> Dictionary:
	var out: Dictionary = {}
	if outcome == "":
		return out
	for peer: int in hitters:
		var q: Variant = quests_of.call(peer)
		if q is Dictionary and not (q as Dictionary).is_empty():
			out[peer] = Quests.on_kill(q, species)
	return out
