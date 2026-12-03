extends SceneTree
## Compila cada região de assets/mapa/<regiao>/ para data/mapa/<regiao>.res (ADR 0003).
##
##   godot --headless --path . -s tools/mapa/compilar.gd            # compila e grava
##   godot --headless --path . -s tools/mapa/compilar.gd -- --check # só confere (CI)
##
## --check falha se alguma região tiver erro ou se o .res versionado estiver desatualizado.

const SRC: String = "res://assets/mapa/"
const OUT: String = "res://data/mapa/"


func _initialize() -> void:
	var check: bool = "--check" in OS.get_cmdline_user_args()
	var failed: bool = false
	for region: String in DirAccess.get_directories_at(SRC):
		var compiler := MapCompiler.new()
		var map: MapData = compiler.compile(SRC + region)
		for w: String in compiler.warnings:
			print("[mapa] %s: aviso: %s" % [region, w])
		if map == null:
			failed = true
			printerr("[mapa] %s: %d erro(s)" % [region, compiler.errors.size()])
			for e: String in compiler.errors:
				printerr("  - " + e)
			continue
		var out: String = OUT + region + ".res"
		if check:
			var saved: MapData = load(out) as MapData if ResourceLoader.exists(out) else null
			if saved == null or not saved.same_as(map):
				failed = true
				printerr("[mapa] %s: %s desatualizado; rode tools/mapa/compilar.gd e versione o resultado" % [region, out])
			else:
				print("[mapa] %s: ok (%d × %d)" % [region, map.size.x, map.size.y])
		else:
			var err: Error = ResourceSaver.save(map, out, ResourceSaver.FLAG_COMPRESS)
			if err != OK:
				failed = true
				printerr("[mapa] %s: erro %d ao gravar %s" % [region, err, out])
			else:
				print("[mapa] %s: %d × %d → %s" % [region, map.size.x, map.size.y, out])
	quit(1 if failed else 0)
