class_name Exposure
extends RefCounted
## Exposição (a Queima) de quem nasceu sem Graça (design/game-brief.md, passo 2 da ordem de
## construção). Escala de 0 a MAX. Cada morte soma DEATH_GAIN; viver tira DECAY_PER_SECOND.
## A partir de WEAKENED_AT, a estamina máxima cai; ao chegar em MAX o personagem fica
## Queimado (vida máxima menor) até a Exposição baixar de RECOVER_BELOW. A curandeira da
## vila trata a Exposição por ouro. Quem nasceu com Graça não acumula.
##
## Números provisórios (aguardam confirmação do Leonardo); só a lógica pura fica aqui.

const MAX: float = 100.0
## Quanto cada morte soma.
const DEATH_GAIN: float = 10.0
## Quanto cai por segundo vivo (1 ponto por minuto).
const DECAY_PER_SECOND: float = 1.0 / 60.0
## A partir daqui, a estamina máxima é multiplicada por WEAKENED_STAMINA.
const WEAKENED_AT: float = 50.0
const WEAKENED_STAMINA: float = 0.9
## Queimado: vida máxima multiplicada por BURNED_HP até a Exposição ficar abaixo de RECOVER_BELOW.
const BURNED_HP: float = 0.75
const RECOVER_BELOW: float = 75.0
## Ouro por ponto tratado na curandeira.
const TREAT_PRICE_PER_POINT: int = 5


## Exposição depois de uma morte.
static func after_death(value: float) -> float:
	return minf(MAX, value + DEATH_GAIN)


## Exposição depois de `seconds` vivo.
static func after_decay(value: float, seconds: float) -> float:
	return maxf(0.0, value - DECAY_PER_SECOND * seconds)


## Se fica Queimado: entra ao chegar no máximo e só sai abaixo de RECOVER_BELOW.
static func burned_after(value: float, was_burned: bool) -> bool:
	if value >= MAX:
		return true
	return was_burned and value >= RECOVER_BELOW


## Multiplicador da estamina máxima.
static func stamina_factor(value: float) -> float:
	return WEAKENED_STAMINA if value >= WEAKENED_AT else 1.0


## Multiplicador da vida máxima.
static func hp_factor(burned: bool) -> float:
	return BURNED_HP if burned else 1.0


## Pontos inteiros a tratar (arredonda para cima) e o preço deles.
static func treat_points(value: float) -> int:
	return ceili(value - 0.0001) if value > 0.0 else 0


static func treat_price(value: float) -> int:
	return treat_points(value) * TREAT_PRICE_PER_POINT


## Faixa para mostrar ao jogador.
static func label(value: float, burned: bool) -> String:
	if burned:
		return "Queimado"
	if value >= WEAKENED_AT:
		return "Exposto"
	return "Estável"
