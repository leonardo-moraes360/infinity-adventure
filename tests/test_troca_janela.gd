extends TestCase
## Janela de troca (story troca/003; economia §3.8): estados e alerta de troca desigual.


func _window() -> TradeWindow:
	var w := TradeWindow.new()
	tree.root.add_child(w)
	return w


func test_alerta_de_troca_desigual() -> void:
	eq(TradeWindow.uneven_warning({"itens": [], "ouro": 10}, {"itens": [], "ouro": 12}), "", "parecido: sem alerta")
	check(TradeWindow.uneven_warning({"itens": [], "ouro": 200}, {"itens": [], "ouro": 5}).begins_with("Atenção"), "dá muito mais")
	check(TradeWindow.uneven_warning({"itens": [], "ouro": 0}, {"itens": [[0, "pele_lobo", 10]], "ouro": 0}).begins_with("Troca desigual"), "recebe muito mais (V)")


func test_pedido_mostra_aceitar_so_para_o_convidado() -> void:
	var w := _window()
	await frames(1)
	w.show_view({"estado": Trade.PEDIDO, "com": "Bia", "pedi": false})
	check(w.visible and w._accept_row.visible and not w._main.visible, "convidado: aceitar/recusar")
	w.show_view({"estado": Trade.PEDIDO, "com": "Bia", "pedi": true})
	check(not w._accept_row.visible, "quem pediu só espera")
	w.show_view({})
	check(not w.visible, "fechou")
	w.queue_free()


func test_confirmar_so_com_os_dois_travados_e_item_de_missao_cinza() -> void:
	var w := _window()
	await frames(1)
	w.set_inventory([["madeira", 5], ["pelo_chamuscado", 1]], 100)
	var base: Dictionary = {"estado": Trade.ABERTA, "com": "Bia", "minha": {"itens": [], "ouro": 0},
		"dele": {"itens": [], "ouro": 0}, "travei": true, "travou": false, "confirmei": false, "confirmou": false}
	w.show_view(base)
	check(w._confirm.disabled and w._lock.disabled, "travei, o outro não: confirmar desligado")
	base["travou"] = true
	w.show_view(base)
	check(not w._confirm.disabled, "os dois travados: confirma")
	await frames(1)
	var grey: Array = w._inv.get_children().filter(func(b: Node) -> bool: return (b as Button).disabled)
	eq(grey.size(), 1, "item de missão aparece em cinza")
	eq((grey[0] as Button).tooltip_text, "Item de missão não se troca.")
	w.queue_free()
