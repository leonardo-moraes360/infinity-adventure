extends TestCase
## Acerto por material só na confirmação (story som/003; som §3.5, §4, §8.7).


func test_material_escolhe_o_id() -> void:
	eq(HitSound.id_for(HitEvent.Mat.PELO), &"acerto_pelo", "lobo, urso, javali")
	eq(HitSound.id_for(HitEvent.Mat.CARNE), &"acerto_carne", "coelho, veado")
	eq(Wolf.MATERIAL, HitEvent.Mat.PELO)
	eq(Fauna.SPECIES["javali"]["material"], HitEvent.Mat.PELO)


func test_peso_do_golpe() -> void:
	var sh: Dictionary = HitSound.shape(30, 120, false)
	check(is_equal_approx(sh["vol_db"], -4.5), "-4,5 dB")
	check(is_equal_approx(sh["pitch"], -0.02), "-0,02")
	eq(sh["grave"], true, "peso 0,25: camada grave")
	eq(HitSound.shape(10, 120, false)["grave"], false)
	eq(HitSound.shape(10, 120, true)["grave"], true, "Brecha/Trinca: grave")


func test_plano_por_evento() -> void:
	var me := Node.new()
	var other := Node.new()
	var evt: Dictionary = {"kind": HitEvent.Kind.BASICO, "damage": 10, "material": HitEvent.Mat.PELO,
		"flags": HitEvent.FLAG_ABATE, "attacker_node": me, "pos": Vector3.ZERO}
	var p: Array = HitSound.plan(evt, 30, me)
	eq(p[0][0], &"acerto_pelo")
	eq(p[0][3], 1, "seu acerto: prioridade 1")
	check(p.any(func(x: Array) -> bool: return x[0] == &"abate_confirma"), "abate para quem deu o golpe final")
	evt["attacker_node"] = other
	p = HitSound.plan(evt, 30, me)
	check(not p.any(func(x: Array) -> bool: return x[0] == &"abate_confirma"), "outro matou: sem abate_confirma")
	eq(p[0][3], 3, "combate de outros: prioridade 3")
	eq(p[0][4], true, "vai para SFX_Outros")
	evt["kind"] = HitEvent.Kind.INIMIGO
	eq(HitSound.plan(evt, 30, me), [], "mordida no jogador não toca contato")
	me.free()
	other.free()


func test_golpe_no_vazio_so_toca_o_swing() -> void:
	# O personagem não toca som de contato por conta própria: só o CombatFeed confirma.
	var src: String = FileAccess.get_file_as_string("res://src/entities/player.gd")
	check(not src.contains("&\"ataque_acerto\"") and not src.contains("acerto_pelo"), "player.gd não toca contato")
	var world_src: String = FileAccess.get_file_as_string("res://src/world/world.gd")
	check(world_src.contains("HitSound.play"), "contato sai do hit_confirmed")
