extends TestCase
## Detecção de recursos ainda não importados.

const ImportCheck := preload("res://src/shared/import_check.gd")
const DIR: String = "user://test_import_check"


func after_each() -> void:
	for file: String in ["sub/novo.png.import", "ok.png.import", "ok.ctex"]:
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR.path_join("sub"))
	DirAccess.remove_absolute(DIR)


func test_acha_so_o_que_falta_importar() -> void:
	DirAccess.make_dir_recursive_absolute(DIR.path_join("sub"))
	_write("ok.ctex", "x")
	_write("ok.png.import", "[remap]\npath=\"%s/ok.ctex\"\n" % DIR)
	_write("sub/novo.png.import", "[remap]\npath=\"%s/nao_existe.ctex\"\n" % DIR)
	eq(ImportCheck.missing(DIR), PackedStringArray([DIR + "/sub/novo.png"]))


func test_projeto_importado_nao_acusa_nada() -> void:
	eq(ImportCheck.missing(), PackedStringArray())


func _write(file: String, text: String) -> void:
	var f := FileAccess.open(DIR.path_join(file), FileAccess.WRITE)
	f.store_string(text)
	f.close()
