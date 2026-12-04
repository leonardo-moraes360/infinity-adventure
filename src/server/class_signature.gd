class_name ClassSignature
extends RefCounted
## Mecânicas-assinatura por classe (classes §3.3, §4 F4–F7), no servidor. Um por jogador;
## o Player chama os ganchos no acerto, no disparo, na cura e a cada tick. Números aqui
## são os knobs de classes §7 (provisórios).

## Guerreiro — Ímpeto
const IMPETO_MAX: int = 3
const IMPETO_DAMAGE: float = 0.06
const IMPETO_DECAY_S: float = 2.5
const IMPETO_STUN_S: float = 0.25
## Arqueiro — Pé firme
const PE_FIRME_ARM_S: float = 0.5
const PE_FIRME_DAMAGE: float = 1.3
const PE_FIRME_SPEED: float = 1.4
## Mago — Afinidade / Trinca (habilidades F1 T; F6) e Em brasa (duração base, F5)
const TRINCA_DAMAGE: float = 1.4
## Curador — Graça guardada
const GRACA_MAX: int = 5
const GRACA_PER_CHARGE: float = 0.15
## Invocador — Presa
const PRESA_S: float = 4.0
const PRESA_SPIRIT_DAMAGE: float = 1.35
const PRESA_ROOT_FACTOR: float = 1.5
## Linha de aviso ao evoluir (classes §3.5).
const HINTS: Dictionary = {
	GameClasses.Id.GUERREIRO: "Ímpeto: acerte em sequência para bater mais forte.",
	GameClasses.Id.ARQUEIRO: "Pé firme: pare por meio segundo e o próximo disparo sai mais forte.",
	GameClasses.Id.MAGO: "Afinidade: fogo em alvo lento, ou gelo em alvo em brasa, causa Trinca.",
	GameClasses.Id.CURADOR: "Graça guardada: seus golpes guardam Graça; a Cura gasta e cura mais.",
	GameClasses.Id.INVOCADOR: "Presa: seu golpe marca o alvo; o espírito lobo morde mais forte nele.",
}

var class_id: int = GameClasses.Id.VAGANTE
var impeto: int = 0
var impeto_left: float = 0.0
var _impeto_seq: int = -1
var still: float = 0.0
var pe_firme: bool = false
var graca: int = 0
var presa: Node3D = null
var presa_left: float = 0.0


func tick(delta: float, walking: bool) -> void:
	impeto_left = maxf(0.0, impeto_left - delta)
	if impeto_left <= 0.0:
		impeto = 0
	presa_left = maxf(0.0, presa_left - delta)
	if presa_left <= 0.0 or (presa != null and not is_instance_valid(presa)):
		presa = null
	if class_id == GameClasses.Id.ARQUEIRO:
		if walking:  # andar quebra; Rolamento/Recuo (deslocamento) não contam como andar
			still = 0.0
			pe_firme = false
		else:
			still += delta
			if still >= PE_FIRME_ARM_S:
				pe_firme = true


## Multiplicador de dano e flags de um acerto do jogador (antes de aplicar).
## `info`: {kind, skill, melee, summon, action_seq}. `target_status`: StatusEffects do alvo.
func on_hit(target: Node3D, info: Dictionary, st: StatusEffects) -> Dictionary:
	var mult: float = 1.0
	var flags: int = 0
	match class_id:
		GameClasses.Id.GUERREIRO:
			mult *= 1.0 + IMPETO_DAMAGE * impeto
			if info.get("melee", false) and int(info.get("action_seq", -1)) != _impeto_seq:
				_impeto_seq = int(info.get("action_seq", -1))  # um Ímpeto por ação (Giro em 4 = +1)
				impeto = mini(IMPETO_MAX, impeto + 1)
				impeto_left = IMPETO_DECAY_S
			elif info.get("melee", false):
				impeto_left = IMPETO_DECAY_S
		GameClasses.Id.MAGO:
			var skill: String = String(info.get("skill", ""))
			if st != null:
				var fire: bool = skill == "bola_de_fogo"
				var ice: bool = skill == "raio_gelido"
				if (fire and st.has(StatusEffects.Kind.LENTO)) or (ice and st.has(StatusEffects.Kind.EM_BRASA)):
					mult *= TRINCA_DAMAGE
					flags |= HitEvent.FLAG_TRINCA
					st.remove(StatusEffects.Kind.LENTO)
					st.remove(StatusEffects.Kind.EM_BRASA)
					info["trinca"] = true
		GameClasses.Id.CURADOR:
			if info.get("kind", -1) == HitEvent.Kind.BASICO:
				graca = mini(GRACA_MAX, graca + 1)
		GameClasses.Id.INVOCADOR:
			if info.get("kind", -1) == HitEvent.Kind.BASICO:
				presa = target
				presa_left = PRESA_S
				if st != null:
					st.apply(StatusEffects.Kind.PRESA, PRESA_S)  # marcador visível (§3.5)
			elif info.get("summon", false) and target == presa and presa_left > 0.0:
				mult *= PRESA_SPIRIT_DAMAGE
	return {"mult": mult, "flags": flags}


## Depois do acerto: efeitos que dependem de ter acertado (Em brasa da Bola de fogo).
## `author`/`attack`: quem acende o Em brasa e o ataque dele agora (F5).
func after_hit(info: Dictionary, st: StatusEffects, author: Node = null, attack: float = 0.0) -> void:
	if class_id == GameClasses.Id.MAGO and st != null and String(info.get("skill", "")) == "bola_de_fogo" \
			and not info.get("trinca", false):
		var k_brasa: float = Weather.combat_factor((author as Node3D).position, "brasa") if author is Node3D else 1.0
		st.ignite(author, attack, k_brasa)  # garoa: Em brasa dura ×0,75 (§3.8, F5)


## Arqueiro: o disparo consome o Pé firme. Devolve {damage, speed} multiplicadores.
func on_fire() -> Dictionary:
	if class_id == GameClasses.Id.ARQUEIRO and pe_firme:
		pe_firme = false
		still = 0.0
		return {"damage": PE_FIRME_DAMAGE, "speed": PE_FIRME_SPEED}
	return {"damage": 1.0, "speed": 1.0}


## Guerreiro: Golpe esmagador consome o Ímpeto; devolve o atordoar extra (s).
func consume_impeto() -> float:
	var extra: float = IMPETO_STUN_S * impeto
	impeto = 0
	return extra


## Curador: Cura/Bênção consomem as cargas; devolve o multiplicador de efeito.
func consume_graca() -> float:
	var m: float = 1.0 + GRACA_PER_CHARGE * graca
	graca = 0
	return m


## Invocador: o alvo tem Presa?
func is_presa(target: Node) -> bool:
	return presa != null and target == presa and presa_left > 0.0


## Para o HUD: [nome, valor].
func view() -> Array:
	match class_id:
		GameClasses.Id.GUERREIRO:
			return ["Ímpeto", impeto]
		GameClasses.Id.ARQUEIRO:
			return ["Pé firme", 1 if pe_firme else 0]
		GameClasses.Id.CURADOR:
			return ["Graça guardada", graca]
		GameClasses.Id.INVOCADOR:
			return ["Presa", 1 if presa != null else 0]
		GameClasses.Id.MAGO:
			return ["Afinidade", 0]
	return []
