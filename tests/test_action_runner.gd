extends TestCase
## ActionRunner (ADR-0004 decisão 2; habilidades §3.1, §3.2, §5): fases em ticks, buffer
## que substitui, cancelamento por Rolamento e morte sem pagar.

const FECHO: Dictionary = {"id": "fecho", "windup": 0.12, "active": 0.0, "recover": 0.22, "cancel": "any"}
const ELO: Dictionary = {"id": "elo1", "windup": 0.0, "active": 0.0, "recover": 0.10, "cancel": "recover"}
const PESADO: Dictionary = {"id": "golpe_esmagador", "windup": 0.4, "active": 0.0, "recover": 0.3, "cancel": "windup"}
const TRAVADO: Dictionary = {"id": "pose", "windup": 0.1, "active": 0.0, "recover": 0.1, "cancel": "none"}


func test_fases_nos_ticks_certos() -> void:
	var r := ActionRunner.new()
	check(r.request(FECHO, 100), "livre: entra na hora")
	eq(r.step(100), [], "preparo")
	eq(r.phase(106), ActionRunner.Phase.WINDUP)
	eq(r.step(106), [])
	eq(r.step(107), [ActionRunner.WINDUP_END, ActionRunner.ACTIVE_START], "fim do preparo: 7 ticks")
	eq(r.windup_until(), 107)
	eq(r.phase(108), ActionRunner.Phase.RECOVER)
	eq(r.step(120), [])
	eq(r.step(121), [ActionRunner.DONE], "107 + 1 ativo + 13 recover")
	check(not r.is_busy())


func test_windup_zero_dispara_no_tick_do_comando() -> void:
	var r := ActionRunner.new()
	r.request(ELO, 50)
	eq(r.step(50), [ActionRunner.WINDUP_END, ActionRunner.ACTIVE_START], "1º elo sem preparo")


func test_buffer_substitui_e_expira() -> void:
	var r := ActionRunner.new()
	r.request(FECHO, 0)
	r.step(0)
	check(not r.request(ELO, 14), "ocupado: vai para o buffer")
	check(not r.request(PESADO, 15), "segundo comando (janela até 27)")
	check(r.has_buffered())
	r.step(7)
	var out: Array[int] = r.step(21)
	eq(out, [ActionRunner.DONE], "fecho termina")
	eq(r.id, "golpe_esmagador", "o último substituiu o primeiro: nunca dois na fila")
	check(not r.has_buffered())
	# Expira: comando a mais de 12 ticks do fim não sai.
	var r2 := ActionRunner.new()
	r2.request(PESADO, 0)
	r2.request(ELO, 1)  # janela até 13
	r2.step(24)
	eq(r2.step(43), [ActionRunner.DONE], "pesado termina em 43")
	eq(r2.id, "", "buffer expirou")


func test_rolamento_no_preparo_nao_paga() -> void:
	var r := ActionRunner.new()
	r.request(PESADO, 0)
	eq(r.step(10), [])
	check(r.cancel_by_roll(10), "cancel = windup: cancela no preparo")
	check(not r.paid, "não pagou custo nem iniciou recarga")
	check(r.to_packed()[9] & ActionRunner.FLAG_CANCELLED != 0, "campo action marca cancelado")
	eq(r.step(60), [], "nada mais acontece")


func test_rolamento_corta_recuperacao_mas_nao_ativo_nem_travado() -> void:
	var r := ActionRunner.new()
	r.request(TRAVADO, 0)
	check(not r.cancel_by_roll(2), "cancel none: preparo não cancela")
	r.step(6)
	check(r.cancel_by_roll(8), "recuperação de qualquer ação cancela")
	var roll := ActionRunner.new()
	roll.request({"id": "rolamento", "windup": 0.0, "active": 0.18, "recover": 0.08, "recover_locked": true}, 0)
	roll.step(0)
	check(not roll.cancel_by_roll(5), "ativo não cancela")
	check(not roll.cancel_by_roll(12), "recover do próprio Rolamento é travado")


func test_morte_cancela_sem_pagar_e_limpa_buffer() -> void:
	var r := ActionRunner.new()
	r.request(PESADO, 0)
	r.request(ELO, 3)
	check(r.abort(), "tinha ação")
	check(not r.paid)
	check(not r.has_buffered(), "buffer limpo")
	eq(r.step(100), [])


func test_campo_action_empacotado() -> void:
	var r := ActionRunner.new()
	var cmd: Dictionary = FECHO.duplicate()
	cmd["code"] = 7
	cmd["aim"] = Vector2(0.6, -0.8)
	cmd["client_seq"] = 42
	cmd["flags"] = ActionRunner.FLAG_CLOSER
	r.request(cmd, 300)
	eq(r.to_packed(), PackedInt32Array([1, 7, 300, 7, 1, 13, 60, -80, 42, ActionRunner.FLAG_CLOSER]))


func test_pode_andar_so_no_preparo_com_move() -> void:
	var r := ActionRunner.new()
	check(r.can_move(0), "livre")
	r.request({"id": "magia", "windup": 0.3, "move": true}, 0)
	check(r.can_move(5), "preparo com move")
	r.abort()
	r.request(PESADO, 0)
	check(not r.can_move(5), "golpe pesado trava")
