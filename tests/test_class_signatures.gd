extends TestCase
## Mecânicas-assinatura (story classes/003; classes §3.3, §4 F4–F7, §8).


func _sig(class_id: int) -> ClassSignature:
	var s := ClassSignature.new()
	s.class_id = class_id
	return s


func test_impeto_do_guerreiro() -> void:
	var s: ClassSignature = _sig(GameClasses.Id.GUERREIRO)
	var dummy := Node3D.new()
	for seq: int in [1, 2, 3, 4]:
		s.on_hit(dummy, {"melee": true, "action_seq": seq}, null)
	eq(s.impeto, 3, "máximo 3")
	check(is_equal_approx(float(s.on_hit(dummy, {"melee": false}, null)["mult"]), 1.18), "3 Ímpetos = 118%")
	s.tick(2.49, false)
	eq(s.impeto, 3)
	s.tick(0.02, false)
	eq(s.impeto, 0, "zera 2,5 s depois do último acerto")
	for i: int in 4:  # Giro com 4 acertos na mesma ação
		s.on_hit(dummy, {"melee": true, "action_seq": 9}, null)
	eq(s.impeto, 1, "Giro em 4 dá +1")
	s.impeto = 3
	check(is_equal_approx(s.consume_impeto(), 0.75), "Golpe esmagador: +0,25 s por Ímpeto")
	eq(s.impeto, 0, "consome")
	dummy.free()


func test_pe_firme_do_arqueiro() -> void:
	var s: ClassSignature = _sig(GameClasses.Id.ARQUEIRO)
	s.tick(0.49, false)
	eq(s.on_fire()["damage"], 1.0, "ainda não armou")
	s.tick(0.5, false)
	check(s.pe_firme, "0,5 s parado arma")
	s.tick(0.1, false)  # Rolamento/Recuo: deslocamento não é andar
	check(s.pe_firme, "Rolamento não quebra")
	var f: Dictionary = s.on_fire()
	eq(f["damage"], 1.3)
	eq(f["speed"], 1.4)
	check(not s.pe_firme, "consumiu")
	s.tick(0.6, false)
	s.tick(0.05, true)
	check(not s.pe_firme, "andar cancela")


func test_trinca_do_mago() -> void:
	var s: ClassSignature = _sig(GameClasses.Id.MAGO)
	var st := StatusEffects.new()
	var dummy := Node3D.new()
	s.after_hit({"skill": "bola_de_fogo"}, st)
	check(st.has(StatusEffects.Kind.EM_BRASA), "Bola de fogo deixa Em brasa")
	st = StatusEffects.new()
	st.apply(StatusEffects.Kind.LENTO, 3.0, 0.5)  # Raio gélido antes
	var r: Dictionary = s.on_hit(dummy, {"skill": "bola_de_fogo"}, st)
	check(is_equal_approx(float(r["mult"]), 1.4), "Trinca ×1,4")
	check(int(r["flags"]) & HitEvent.FLAG_TRINCA != 0)
	check(not st.has(StatusEffects.Kind.LENTO) and not st.has(StatusEffects.Kind.EM_BRASA), "remove os dois")
	dummy.free()


func test_graca_guardada_do_curador() -> void:
	var s: ClassSignature = _sig(GameClasses.Id.CURADOR)
	var dummy := Node3D.new()
	for i: int in 7:
		s.on_hit(dummy, {"kind": HitEvent.Kind.BASICO}, null)
	eq(s.graca, 5, "máximo 5")
	check(is_equal_approx(s.consume_graca(), 1.75), "5 cargas = ×1,75")
	eq(s.graca, 0)
	dummy.free()


func test_presa_do_invocador() -> void:
	var s: ClassSignature = _sig(GameClasses.Id.INVOCADOR)
	var a := Node3D.new()
	var b := Node3D.new()
	s.on_hit(a, {"kind": HitEvent.Kind.BASICO}, null)
	check(s.is_presa(a), "básico marca")
	check(is_equal_approx(float(s.on_hit(a, {"summon": true}, null)["mult"]), 1.35), "espírito +35% na Presa")
	eq(float(s.on_hit(b, {"summon": true}, null)["mult"]), 1.0, "fora da Presa, normal")
	s.on_hit(b, {"kind": HitEvent.Kind.BASICO}, null)
	check(s.is_presa(b) and not s.is_presa(a), "um alvo por vez")
	s.tick(4.01, false)
	check(not s.is_presa(b), "dura 4 s")
	a.free()
	b.free()


## Evolução no 15 custa ouro (story classes/004; classes §3.5, economia §4.8).
func test_evolucao_custa_ouro() -> void:
	var s := CharacterStats.new()
	s.class_id = GameClasses.Id.VAGANTE
	s.level = Progression.EVOLUTION_LEVEL
	s.add_gold(Progression.EVOLUTION_PRICE - 120)
	eq(s.evolve(GameClasses.Id.GUERREIRO), "Faltam 120 de ouro.")
	eq(s.class_id, GameClasses.Id.VAGANTE, "segue Vagante")
	s.add_gold(120)
	eq(s.evolve(GameClasses.Id.GUERREIRO), "")
	eq(s.gold, 0, "pagou 500")
	eq(s.class_id, GameClasses.Id.GUERREIRO)
	eq(Skills.RESPEC_PRICE, 100, "respec continua à parte")
