extends TestCase
## Número flutuante por tipo (story interface/001; ux §3.3, F2, F3, §5, §8.1).


func before_each() -> void:
	FloatingText.reset_stacks()


func test_f2_tamanho() -> void:
	check(absf(FloatingText.size_for(30, 120) - 32.2) < 0.01, "30 em 120 → 32,2")
	check(absf(FloatingText.size_for(30, 120, true) - 41.86) < 0.01, "com Brecha 41,9")
	eq(FloatingText.size_for(500, 120), 28.0 * 1.6, "teto: dano ≥ vida")
	eq(FloatingText.size_for(0, 0), 28.0, "vida desconhecida: base")


func test_f3_empilhamento() -> void:
	eq(FloatingText.stack_offset(3).y, 0.75, "3º → 0,75 m acima")
	check(FloatingText.stack_offset(1).x > 0 and FloatingText.stack_offset(2).x < 0, "alterna ±0,15")
	check(is_equal_approx(absf(FloatingText.stack_offset(2).x), 0.15))
	var r: Dictionary = {}
	for i: int in 4:
		r = FloatingText.stack_push(7, 10, 1.0 + i * 0.05)
	eq(r["n"], 4)
	eq(r["merge"], false, "até 4 empilha")
	r = FloatingText.stack_push(7, 10, 1.25)
	eq(r["merge"], true, "o 5º funde")
	eq(r["sum"], 50, "num único −N")
	r = FloatingText.stack_push(7, 3, 2.0)
	eq(r["n"], 1, "fora da janela de 0,4 s recomeça")


func test_tipos_e_cores_de_token() -> void:
	eq(FloatingText.color_of(FloatingText.Kind.RECEBIDO), UiKit.VIDA)
	eq(FloatingText.color_of(FloatingText.Kind.CURA), UiKit.ESTAMINA)
	eq(FloatingText.color_of(FloatingText.Kind.ERROU), UiKit.TEXTO_MUDO)
	eq(FloatingText.color_of(FloatingText.Kind.DANO), UiKit.LATAO_300)
	eq(FloatingText.text_of(FloatingText.Kind.FORTE, 12), "-12!")
	eq(FloatingText.text_of(FloatingText.Kind.CURA, 5), "+5")
	eq(FloatingText.text_of(FloatingText.Kind.ERROU, 0), "errou")


func test_limite_de_vivos() -> void:
	var parent := Node3D.new()
	tree.root.add_child(parent)
	var owner := Node3D.new()
	parent.add_child(owner)
	for i: int in 30:
		FloatingText.pop(FloatingText.Kind.ERROU, 0, 0.0, owner)
	eq(FloatingText.alive_count(), 24, "no máximo 24 vivos")
	parent.queue_free()
	await frames(1)


func test_sem_literais_no_arquivo() -> void:
	var src: String = FileAccess.get_file_as_string("res://src/client/floating_text.gd")
	check(not src.contains("Color("), "sem Color(...) literal")
	for bad: String in ["font_size = 3", "pixel_size = 0", "0.7)", "36"]:
		check(not src.contains(bad), "sem literal '%s'" % bad)
