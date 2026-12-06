class_name TestCase
extends RefCounted
## Base dos testes: asserts que acumulam falhas em vez de abortar.

var tree: SceneTree
var failures: Array[String] = []


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func check(cond: bool, msg: String = "condição falsa") -> void:
	if not cond:
		failures.append(msg)


func eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s esperado %s, obtido %s" % [msg, var_to_str(expected), var_to_str(actual)])


func frames(n: int = 1) -> void:
	for i: int in n:
		await tree.physics_frame


## Avança o relógio de ações do jogador (ADR-0004): termina preparo, recuperação e buffer
## sem esperar tempo real. Um salto maior que CHAIN_WINDOW_S também fecha a cadeia do básico.
func act(p: Object, seconds: float = 1.5) -> void:
	var a: Object = p.get("actions")
	a.set("tick", int(a.get("tick")) + roundi(seconds * 60.0))
	a.call("step")
