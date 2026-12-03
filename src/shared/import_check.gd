extends RefCounted
## Acha recursos que o Godot ainda não importou (comum logo após um git pull).
##
## `godot --path .` não importa nada: sem isso o jogo abre com chão branco e sem som.
## Sem class_name de propósito: após um pull, o cache de classes também está velho.

const COMMAND: String = "godot --headless --import --path ."


## Arquivos em `dir` (recursivo) cujo resultado da importação não existe em disco.
static func missing(dir: String = "res://assets") -> PackedStringArray:
	var out: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".import"):
			continue
		var path: String = dir.path_join(file)
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK:
			continue
		var imported: String = cfg.get_value("remap", "path", "")
		if imported != "" and not FileAccess.file_exists(imported):
			out.append(path.trim_suffix(".import"))
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(missing(dir.path_join(sub)))
	return out
