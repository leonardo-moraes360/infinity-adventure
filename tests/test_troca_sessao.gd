extends TestCase
## Sessão de troca (story troca/001; economia §3.8, itens §5).

const VILA: int = 1
const ORLA: int = 2


func _c(zone: int = VILA, pos: Vector3 = Vector3.ZERO, combat: bool = false, dead: bool = false) -> Dictionary:
	return Trade.ctx(zone, pos, combat, dead)


func _ok(_def: String, _qty: int, _slot: int) -> String:
	return ""


func _open() -> Trade:
	var t := Trade.new(1, 2, 0.0)
	check(t.accept(2))
	return t


func test_pedir_so_na_vila_perto_e_fora_de_combate() -> void:
	eq(Trade.can_request(_c(), _c(VILA, Vector3(3, 0, 0))), "")
	eq(Trade.can_request(_c(ORLA), _c()), "Troca só dentro da Vila.", "fora da Vila a opção não aparece")
	eq(Trade.can_request(_c(), _c(VILA, Vector3(6, 0, 0))), "Chegue mais perto para trocar.")
	eq(Trade.can_request(_c(VILA, Vector3.ZERO, true), _c()), "Não dá para trocar em combate.")
	eq(Trade.can_request(_c(), _c(VILA, Vector3.ZERO, false, true)), "Ninguém troca caído.")


func test_pedido_expira_em_30_s_e_so_o_convidado_aceita() -> void:
	var t := Trade.new(1, 2, 100.0)
	check(not t.expired(129.0))
	check(t.expired(131.0))
	check(not t.accept(1), "quem pediu não aceita")
	check(t.accept(2))
	check(not t.expired(500.0), "aberta não expira")


func test_item_de_missao_e_reservado_nao_entram() -> void:
	eq(Trade.item_reason("pelo_chamuscado", 1, 1, 0), "Item de missão não se troca.")
	eq(Trade.item_reason("madeira", 5, 5, 3), "Parte disso está reservada para uma missão.")
	eq(Trade.item_reason("madeira", 2, 5, 3), "")
	eq(Trade.item_reason("madeira", 6, 5, 0), "Você não tem tudo isso.")


func test_ofertas_limite_de_6_pilhas_e_ouro() -> void:
	var t := _open()
	var seven: Array = []
	for i: int in 7:
		seven.append([i, "madeira", 1])
	eq(t.set_offer(1, seven, 0, 0, _ok), "No máximo 6 pilhas.")
	eq(t.set_offer(1, [], 50, 10, _ok), "Você não tem esse ouro.")
	eq(t.set_offer(1, [[0, "madeira", 1], [0, "madeira", 1]], 0, 0, _ok), "A mesma pilha duas vezes.")
	eq(t.set_offer(1, [[0, "madeira", 2]], 5, 10, _ok), "")
	eq(t.offers[1], {"itens": [[0, "madeira", 2]], "ouro": 5})


func test_confirmacao_dupla_e_mudanca_destrava_tudo() -> void:
	var t := _open()
	t.set_offer(1, [[0, "madeira", 2]], 0, 0, _ok)
	t.set_offer(2, [], 10, 10, _ok)
	check(not t.confirm(1), "confirmar pede os dois travados")
	t.lock(1)
	t.lock(2)
	check(t.confirm(1))
	check(not t.ready(), "falta o outro")
	eq(t.set_offer(2, [], 9, 10, _ok), "", "mudou depois de travar")
	check(not t.locked[1] and not t.locked[2], "destravou as duas")
	check(not t.confirmed[1], "zerou as confirmações (critério 13)")
	t.lock(1)
	t.lock(2)
	t.confirm(1)
	t.confirm(2)
	check(t.ready())


func test_mesma_oferta_nao_destrava() -> void:
	var t := _open()
	t.set_offer(1, [], 3, 10, _ok)
	t.lock(1)
	t.set_offer(1, [], 3, 10, _ok)
	check(t.locked[1], "reenviar igual não muda nada")


func test_cancelamentos() -> void:
	eq(Trade.break_reason(_c(), _c(VILA, Vector3(7, 0, 0))), "")
	eq(Trade.break_reason(_c(), _c(VILA, Vector3(9, 0, 0))), "Longe demais: troca cancelada.")
	eq(Trade.break_reason(_c(VILA, Vector3.ZERO, true), _c()), "Combate: troca cancelada.")
	eq(Trade.break_reason(_c(), _c(VILA, Vector3.ZERO, false, true)), "Alguém caiu: troca cancelada.")


func test_vigia_de_ouro_num_sentido() -> void:
	var t := _open()
	t.set_offer(1, [], 301, 1000, _ok)
	check(t.flagged(), "301 de ouro e nada de volta")
	t.set_offer(2, [[0, "madeira", 1]], 0, 0, _ok)
	check(not t.flagged(), "com algo de volta, não marca")
