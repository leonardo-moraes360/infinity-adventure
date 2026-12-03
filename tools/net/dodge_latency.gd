extends SceneTree
## Validação a do ADR-0004 (story combate/007): com 100 ms de ida simulada, quantas
## mordidas de lobo o Rolamento anula, usando o código real do servidor (preparo do lobo,
## view_tick, w, histórico). Reação ~ Normal(0,24; 0,05) s (relatório de balanceamento);
## "com trava": o jogador está num trecho não cancelável de até 0,15 s ao ver o aviso.
##   godot --headless --path . -s tools/net/dodge_latency.gd

var _runner: RefCounted


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	_runner = load("res://tools/net/dodge_latency_run.gd").new()
	_runner.call("run", self)
