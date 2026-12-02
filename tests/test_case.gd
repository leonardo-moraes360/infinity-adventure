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
