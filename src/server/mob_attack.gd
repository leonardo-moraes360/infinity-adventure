class_name MobAttack
extends RefCounted
## Golpe de lobo e animal com preparo publicado (bestiário §3.3, §4; ADR-0004 decisões 2
## e 3). Usa o mesmo ActionRunner do jogador; o relógio avança um tick por _server_tick do
## bicho. O dono passa os callbacks: on_pay (fim do preparo: inicia a recarga) e on_fire
## (o golpe: confere alcance ×1,15 e morde).

var runner: ActionRunner = ActionRunner.new()
var tick: int = 0


func _init(start_tick: int = 0) -> void:
	tick = start_tick


## Avança um tick e roda as transições.
func advance() -> void:
	tick += 1
	for t: int in runner.step(tick):
		var cb: Callable = runner.current.get("on_pay" if t == ActionRunner.WINDUP_END else "on_fire", Callable()) \
			if t != ActionRunner.DONE else Callable()
		if cb.is_valid():
			cb.call()


## Começa um golpe com `windup_s` de preparo mirando `aim`. Ocupado: não começa.
func start(windup_s: float, aim: Vector2, on_pay: Callable, on_fire: Callable) -> bool:
	if runner.is_busy():
		return false
	runner.request({"id": "golpe", "code": Skills.CODE_BASIC, "windup": windup_s, "active": 0.0,
		"recover": 0.0, "cancel": "none", "move": false, "aim": aim,
		"on_pay": on_pay, "on_fire": on_fire}, tick)
	return true


## No preparo ou no tick do golpe?
func busy() -> bool:
	return runner.is_busy()


## Morte ou controle: cancela sem morder.
func abort() -> bool:
	return runner.abort()


func packed() -> PackedInt32Array:
	return runner.to_packed()


## O golpe acerta no fim do preparo? (bestiário §4: dist ≤ attack_range × 1,15)
static func in_reach(dist: float, attack_range: float) -> bool:
	return dist <= attack_range * Fauna.HIT_RANGE_FACTOR
