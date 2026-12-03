class_name PlayerActions
extends RefCounted
## Ações do jogador no servidor (ADR-0004 etapa 4; primeiro corte do ADR-P5): máquina de
## fases, buffer, cancelamento por Rolamento e cadeia do básico. O efeito de cada ação é
## do Player; aqui só o ritmo. O relógio é por jogador: avança um tick a cada
## Player._server_tick (em jogo = Engine.get_physics_frames(); nos testes, à mão).
##
## Um comando (ver ActionRunner) pode trazer:
##   on_pay: Callable (fim do preparo: paga custo e inicia recarga)
##   on_fire: Callable -> String (início do ativo: o efeito; devolve "" ou o motivo)
##   roll: bool (Rolamento: corta preparo/recuperação cancelável antes de entrar)
##   elo: int (elo da cadeia do básico, 0 fora dela)

var runner: ActionRunner = ActionRunner.new()
## Tick do servidor visto por este jogador.
var tick: int = 0
## Elo do último básico corpo a corpo (0 = cadeia zerada) e o tick em que foi comandado.
var chain_elo: int = 0
var chain_tick: int = -1000000
## Resultado do último efeito disparado (para quem comandou receber o motivo na hora).
var last_result: String = ""


func _init(start_tick: int = 0) -> void:
	tick = start_tick


## Próximo elo da cadeia (habilidades §3.2): avança se o básico anterior veio até a janela
## de 0,8 s antes; depois do fecho, volta ao 1º. Distância: 0 (sem cadeia).
func next_elo(melee: bool) -> int:
	if not melee:
		return 0
	if chain_elo in [1, 2] and tick - chain_tick <= Ticks.from_s(Combat.CHAIN_WINDOW_S):
		return chain_elo + 1
	return 1


## Pede uma ação. Entra na hora se livre (e, sem preparo, já dispara neste tick); senão
## vai para o buffer. Devolve o motivo de recusa do efeito quando ele saiu na hora, ou "".
func request(cmd: Dictionary) -> String:
	if bool(cmd.get("roll", false)):
		_roll_cancel()
	var elo: int = int(cmd.get("elo", 0))
	if elo > 0:
		chain_elo = 0 if elo >= 3 else elo
		chain_tick = tick
	last_result = ""
	var entered: bool = runner.request(cmd, tick)
	step()
	return last_result if entered else ""


## Avança o relógio um tick e processa as transições.
func advance() -> void:
	tick += 1
	step()


## Processa as transições do tick atual. Rolamento no buffer (comandado no tick ativo)
## corta a ação assim que ela entra numa fase cancelável.
func step() -> void:
	if bool(runner.buffered().get("roll", false)):
		_roll_cancel()
	for t: int in runner.step(tick):
		var cmd: Dictionary = runner.current
		match t:
			ActionRunner.WINDUP_END:
				var pay: Callable = cmd.get("on_pay", Callable())
				if pay.is_valid():
					pay.call()
			ActionRunner.ACTIVE_START:
				var fire: Callable = cmd.get("on_fire", Callable())
				if fire.is_valid():
					var r: Variant = fire.call()
					last_result = r if r is String else ""


## Pode andar agora (livre, ou preparo com `move`)? Devolve o fator de velocidade (0 = não).
func move_factor() -> float:
	match runner.phase(tick):
		ActionRunner.Phase.IDLE:
			return 1.0
		ActionRunner.Phase.WINDUP:
			return Combat.FOCUS_MOVE if runner.move else 0.0
	return 0.0


## Morte: cancela sem pagar e zera a cadeia.
func abort() -> void:
	runner.abort()
	chain_elo = 0


## Rolamento corta preparo cancelável ou recuperação; no preparo do fecho, zera a cadeia.
func _roll_cancel() -> void:
	if not runner.is_busy():
		return
	var was_fecho_windup: bool = runner.phase(tick) == ActionRunner.Phase.WINDUP \
		and int(runner.current.get("elo", 0)) >= 3
	if runner.cancel_by_roll(tick) and was_fecho_windup:
		chain_elo = 0  # §5: Rolamento no preparo do fecho zera a cadeia
