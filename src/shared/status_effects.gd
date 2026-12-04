class_name StatusEffects
extends RefCounted
## Efeitos temporários (skills das classes): controle em monstros e buffs em jogadores.
##
## Cada efeito tem tempo restante e uma força; aplicar de novo renova o tempo e fica com
## a força maior (habilidades §3.5 regra 2). Controle duro (Atordoado, Preso) tem
## rendimento decrescente (F4): ao acabar, o alvo fica em Resistência e o próximo dura
## menos ou nem pega. Em brasa queima (F5) a favor de quem aplicou. Só o servidor decide;
## `mask()` vai para o cliente desenhar a cor. Números em data/skills/estados.json.

enum Kind { ATORDOADO, PRESO, LENTO, DEFESA, ATAQUE, ESCUDO, REGENERA, DESEQUILIBRADO, EM_BRASA, PRESA }

const DATA: String = "res://data/skills/estados.json"
## Bits de mask() (para tingir o sprite no cliente).
const BIT: Dictionary = {
	Kind.ATORDOADO: 1, Kind.PRESO: 2, Kind.LENTO: 4, Kind.DEFESA: 8,
	Kind.ATAQUE: 16, Kind.ESCUDO: 32, Kind.REGENERA: 64, Kind.DESEQUILIBRADO: 128, Kind.EM_BRASA: 256,
	Kind.PRESA: 512,
}
const NEGATIVE: Array[Kind] = [Kind.ATORDOADO, Kind.PRESO, Kind.LENTO, Kind.DESEQUILIBRADO, Kind.EM_BRASA]
const HARD: Array[Kind] = [Kind.ATORDOADO, Kind.PRESO]
## Leitura no sprite (§3.5 regra 3): o primeiro presente ganha.
const PRIORITY: Array[Kind] = [Kind.ATORDOADO, Kind.PRESO, Kind.EM_BRASA, Kind.LENTO, Kind.DESEQUILIBRADO]

## kind -> {left: s, power: float}
var _fx: Dictionary = {}
## Resistência (F4): tempo restante e quantos controles duros pegaram durante ela.
var _resist_left: float = 0.0
var _resist_n: int = 0
## Imune a controle duro (Purificar).
var _immune_left: float = 0.0
## Em brasa: quem aplicou (recebe o crédito) e o acumulado até o próximo pulso.
var burn_author: Node = null
var _burn_acc: float = 0.0


static func cfg() -> Dictionary:
	return Catalog.load_json(DATA)


## Aplica o efeito. Devolve a duração que pegou: 0 quando o controle duro foi resistido
## (Resistência ou imunidade); quem chamou mostra "Resiste".
func apply(kind: Kind, duration: float, power: float = 1.0) -> float:
	if kind in HARD:
		if _immune_left > 0.0:
			return 0.0
		if _resist_left > 0.0:
			var f: Array = cfg().get("resistencia_fatores", [0.5, 0.0])
			duration *= float(f[mini(_resist_n, f.size() - 1)])
			_resist_n += 1
			if duration <= 0.0:
				return 0.0
	var cur: Dictionary = _fx.get(kind, {"left": 0.0, "power": 0.0})
	_fx[kind] = {"left": maxf(cur["left"], duration), "power": maxf(cur["power"], power)}
	return duration


## Em brasa (F5): `dps` = 15% do ataque do autor no momento; reaplicar só renova o tempo.
func ignite(author: Node, attack: float, k_brasa: float = 1.0) -> void:
	var c: Dictionary = cfg()
	var dur: float = float(c.get("brasa_s", 3.0)) * k_brasa
	if _fx.has(Kind.EM_BRASA):
		_fx[Kind.EM_BRASA]["left"] = maxf(float(_fx[Kind.EM_BRASA]["left"]), dur)
		return
	_fx[Kind.EM_BRASA] = {"left": dur, "power": float(c.get("brasa_dps", 0.15)) * attack}
	burn_author = author
	_burn_acc = 0.0


## Purificar: tira os ruins e dá imunidade a controle duro por um tempo.
func purify() -> int:
	_immune_left = float(cfg().get("purificar_imune_s", 2.0))
	return cleanse()


func resisting() -> bool:
	return _resist_left > 0.0

func has(kind: Kind) -> bool:
	return _fx.has(kind)


func power(kind: Kind) -> float:
	return float(_fx[kind]["power"]) if _fx.has(kind) else 0.0


func left(kind: Kind) -> float:
	return float(_fx[kind]["left"]) if _fx.has(kind) else 0.0


func remove(kind: Kind) -> void:
	_fx.erase(kind)


## Tira os efeitos ruins (Purificar). Retorna quantos tirou.
func cleanse() -> int:
	var n: int = 0
	for k: Kind in NEGATIVE:
		if _fx.erase(k):
			n += 1
	return n


## Avança o tempo. Devolve o dano de Em brasa que vence neste passo (inteiro; 0 quase
## sempre): sai em pulsos de `brasa_intervalo_s`, e o resto sai quando a queima acaba.
func tick(delta: float) -> int:
	_immune_left = maxf(0.0, _immune_left - delta)
	if _resist_left > 0.0:
		_resist_left -= delta
		if _resist_left <= 0.0:
			_resist_n = 0
	var burn: int = 0
	if _fx.has(Kind.EM_BRASA):
		var step: float = minf(delta, float(_fx[Kind.EM_BRASA]["left"]))
		_burn_acc += step
		var every: float = float(cfg().get("brasa_intervalo_s", 1.0))
		var ends: bool = float(_fx[Kind.EM_BRASA]["left"]) - delta <= 0.0
		if _burn_acc >= every - 0.0001 or (ends and _burn_acc > 0.0):
			burn = roundi(float(_fx[Kind.EM_BRASA]["power"]) * _burn_acc)
			_burn_acc = 0.0
	var hard_before: bool = has(Kind.ATORDOADO) or has(Kind.PRESO)
	for k: Variant in _fx.keys():
		_fx[k]["left"] -= delta
		if _fx[k]["left"] <= 0.0:
			_fx.erase(k)
	if hard_before and not (has(Kind.ATORDOADO) or has(Kind.PRESO)):
		_resist_left = float(cfg().get("resistencia_s", 4.0))  # F4: abre (ou renova) a Resistência
	if not _fx.has(Kind.EM_BRASA):
		burn_author = null
	return burn


## Multiplicador de movimento: 0 atordoado ou preso; lento reduz pela força (0..1).
func speed_factor() -> float:
	if has(Kind.ATORDOADO) or has(Kind.PRESO):
		return 0.0
	return 1.0 - clampf(power(Kind.LENTO), 0.0, 0.9)


## Escudo absorve dano até acabar. Retorna o dano que sobra.
func absorb(amount: float) -> float:
	if not has(Kind.ESCUDO):
		return amount
	var shield: float = power(Kind.ESCUDO)
	if shield >= amount:
		_fx[Kind.ESCUDO]["power"] = shield - amount
		return 0.0
	_fx.erase(Kind.ESCUDO)
	return amount - shield


## Estado que o sprite mostra (§3.5 regra 3), ou -1.
static func top_of_mask(m: int) -> int:
	for k: Kind in PRIORITY:
		if m & int(BIT[k]):
			return k
	return -1


func mask() -> int:
	var m: int = 0
	for k: Variant in _fx:
		m |= int(BIT[k])
	return m
