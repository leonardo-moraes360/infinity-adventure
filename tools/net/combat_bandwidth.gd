extends SceneTree
## Lançador da medição de banda de combate (o corpo carrega depois dos autoloads):
##   godot --headless --path . -s tools/net/combat_bandwidth.gd


func _initialize() -> void:
	_go.call_deferred()


var _runner: RefCounted  # segura a corrotina viva


func _go() -> void:
	_runner = load("res://tools/net/combat_bandwidth_run.gd").new()
	_runner.call("run", self)
