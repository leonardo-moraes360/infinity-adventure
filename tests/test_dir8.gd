extends TestCase


func test_direcoes_de_tela() -> void:
	eq(Dir8.from_screen(Vector2(0, 1)), Dir8.S)
	eq(Dir8.from_screen(Vector2(1, 0)), Dir8.L)
	eq(Dir8.from_screen(Vector2(0, -1)), Dir8.N)
	eq(Dir8.from_screen(Vector2(-1, 0)), Dir8.O)
	eq(Dir8.from_screen(Vector2(1, 1)), Dir8.SL)
	eq(Dir8.from_screen(Vector2(-1, 1)), Dir8.SO)
	eq(Dir8.from_screen(Vector2(1, -1)), Dir8.NL)
	eq(Dir8.from_screen(Vector2(-1, -1)), Dir8.NO)
	eq(Dir8.name_of(Dir8.SL), "sl")


func test_mundo_para_tela() -> void:
	eq(Dir8.from_world(Iso.SCREEN_RIGHT), Dir8.L)
	eq(Dir8.from_world(Iso.SCREEN_UP), Dir8.N)
	eq(Dir8.from_world(Vector3(1, 0, 0)), Dir8.L, "+X aparece à direita")
	eq(Dir8.from_world(Vector3(0, 0, 1)), Dir8.S, "+Z aparece para baixo")


func _frames(names: Array) -> SpriteFrames:
	var f := SpriteFrames.new()
	for n: String in names:
		f.add_animation(StringName(n))
		f.add_frame(StringName(n), PlaceholderTexture2D.new())
	return f


func test_prefere_tags_de_8_direcoes() -> void:
	var names: Array = []
	for d: String in Dir8.NAMES:
		names.append("andar_" + d)
		names.append("atacar_" + d)
	var f := _frames(names)
	eq(DirAnim.resolve(f, "andar", Dir8.NO, Player.LEGACY_ANIMS), [&"andar_no", false])
	eq(DirAnim.resolve(f, "atacar", Dir8.L, Player.LEGACY_ANIMS), [&"atacar_l", false])
	check(DirAnim.has_eight_directions(f))


func test_parado_quando_a_sheet_tem_a_pose() -> void:
	var names: Array = []
	for d: String in ["s", "sl", "l", "nl", "n", "no", "o", "so"]:
		names.append("parado_" + d)
		names.append("andar_" + d)
		names.append("atacar_" + d)
	var f := _frames(names)
	eq(Player.anim_action(f, false, false), "parado")
	eq(Player.anim_action(f, true, false), "andar")
	eq(Player.anim_action(f, false, true), "atacar")
	eq(DirAnim.resolve(f, Player.anim_action(f, false, false), Dir8.SL, Player.LEGACY_ANIMS), [&"parado_sl", false])
	var antiga := _frames(["andar_s", "andar_n", "atacar_s"])
	eq(Player.anim_action(antiga, false, false), "andar", "sheet sem parado fica no quadro 0 de andar")


func test_cai_no_placeholder_legado() -> void:
	var f := _frames(["walk_down", "walk_up", "walk_side"])
	eq(DirAnim.resolve(f, "andar", Dir8.O, Player.LEGACY_ANIMS), [&"walk_side", true], "esquerda espelha")
	eq(DirAnim.resolve(f, "andar", Dir8.L, Player.LEGACY_ANIMS), [&"walk_side", false])
	eq(DirAnim.resolve(f, "atacar", Dir8.N, Player.LEGACY_ANIMS), [&"walk_up", false], "sem ataque usa andar")
	var wolf := _frames(["walk", "attack"])
	eq(DirAnim.resolve(wolf, "atacar", Dir8.SO, Wolf.LEGACY_ANIMS), [&"attack", true])
	eq(DirAnim.resolve(wolf, "andar", Dir8.SL, Wolf.LEGACY_ANIMS), [&"walk", false])
