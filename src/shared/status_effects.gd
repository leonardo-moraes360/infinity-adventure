class_name StatusEffects
extends RefCounted
## Efeitos temporários (skills das classes): controle em monstros e buffs em jogadores.
##
## Cada efeito tem tempo restante e uma força; aplicar de novo renova o tempo e fica com
## a força maior. Só o servidor decide; `mask()` vai para o cliente desenhar a cor.

enum Kind { ATORDOADO, PRESO, LENTO, DEFESA, ATAQUE, ESCUDO, REGENERA, DESEQUILIBRADO, EM_BRASA }

## Bits de mask() (para tingir o sprite no cliente).
const BIT: Dictionary = {
	Kind.ATORDOADO: 1, Kind.PRESO: 2, Kind.LENTO: 4, Kind.DEFESA: 8,
	Kind.ATAQUE: 16, Kind.ESCUDO: 32, Kind.REGENERA: 64, Kind.DESEQUILIBRADO: 128, Kind.EM_BRASA: 256,
}
const NEGATIVE: Array[Kind] = [Kind.ATORDOADO, Kind.PRESO, Kind.LENTO, Kind.DESEQUILIBRADO, Kind.EM_BRASA]

## kind -> {left: s, power: float}
var _fx: Dictionary = {}


func apply(kind: Kind, duration: float, power: float = 1.0) -> void:
	var cur: Dictionary = _fx.get(kind, {"left": 0.0, "power": 0.0})
	_fx[kind] = {"left": maxf(cur["left"], duration), "power": maxf(cur["power"], power)}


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


func tick(delta: float) -> void:
	for k: Variant in _fx.keys():
		_fx[k]["left"] -= delta
		if _fx[k]["left"] <= 0.0:
			_fx.erase(k)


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


func mask() -> int:
	var m: int = 0
	for k: Variant in _fx:
		m |= int(BIT[k])
	return m
