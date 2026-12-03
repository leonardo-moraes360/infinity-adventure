extends SceneTree
## Executor de testes mínimo, sem dependências externas.
##
##   godot --headless --path . -s tests/run_tests.gd
##
## Cada arquivo tests/test_*.gd estende TestCase; cada método test_* é um caso.
## Métodos podem ser corrotinas (await). Sai com código 1 se algum caso falhar.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Mapa pequeno e estável para os testes de jogo; quem testa a região de verdade carrega
	# WorldLayout.DEFAULT_MAP explicitamente.
	WorldLayout.default_path = "res://tests/fixtures/mapas/antigo.res"
	# Hora fixa (tarde) para os testes não dependerem do relógio: bichos diurnos acordados.
	WorldClock._fixed = 0.3
	WorldLayout.use(null)
	var files: PackedStringArray = []
	for file: String in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(file)
	files.sort()
	var passed: int = 0
	var failed: int = 0
	for file: String in files:
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failed += 1  # erro de parse: sem isto o arquivo inteiro sumia em silêncio
			print("  FAIL %s (não compilou)" % file)
			continue
		for method: Dictionary in script.get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			case.tree = self
			await case.before_each()
			await case.call(test_name)
			await case.after_each()
			if case.failures.is_empty():
				passed += 1
				print("  ok   %s::%s" % [file, test_name])
			else:
				failed += 1
				print("  FAIL %s::%s" % [file, test_name])
				for f: String in case.failures:
					print("         %s" % f)
	print("\n%d passaram, %d falharam" % [passed, failed])
	# Deixa o AudioServer soltar os sons parados antes de sair (senão viram vazamento).
	root.get_node(^"Sfx").stop_all()
	await create_timer(0.3).timeout
	quit(1 if failed > 0 else 0)
