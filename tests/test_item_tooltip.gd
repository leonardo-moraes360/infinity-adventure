extends TestCase
## Tooltip de item (story itens/006; itens §3.1–3.5, §3.11, §3.14; ux interface-e-componentes).


func _texts(lines: Array) -> String:
	return "\n".join(lines.map(func(l: Array) -> String: return String(l[0])))


func test_tooltip_mostra_tudo() -> void:
	var it: Dictionary = Items.new_gear("gibao_couro", {}, [{"id": "robusta", "v": 8}, {"id": "bento", "v": 7}], "raro")
	it["data"]["q"] = 99
	it["data"]["crafter"] = "Lia"
	it["data"]["inscricao"] = "Para a Marta"
	it["data"]["dur"] = Items.max_durability_of(it) / 2
	var lines: Array = InventoryWindow.describe_lines([it["def"], 1, it["data"]], false)
	var t: String = _texts(lines)
	check(t.contains("Raro · Trincheira"), "raridade e procedência")
	check(t.contains("Robusta: +8"), "feitio")
	check(t.contains("Bento: +7") and t.contains("sem efeito para quem nasceu sem Graça"), "feitio inerte avisa")
	check(t.contains("Obra-prima — feito por Lia"), "grau e artesão")
	check(t.contains("Para a Marta"), "inscrição")
	check(t.contains("Gasto"), "estado de desgaste")
	check(t.contains("Proteção: garoa 0,25"), "proteção de clima")
	eq(lines[0][1], UiKit.RAR_RARO, "nome na cor do Raro")
	for l: Array in lines:
		if String(l[0]).begins_with("Bento"):
			eq(l[1], UiKit.TEXTO_MUDO, "inerte em cinza")


func test_teto_de_protecao_no_tooltip() -> void:
	var it: Dictionary = Items.new_gear("capa_encerada", {}, [{"id": "encerada", "v": 25}, {"id": "leve", "v": 40}])
	check(_texts(InventoryWindow.describe_lines([it["def"], 1, it["data"]], false)).contains("garoa 0,75"), "0,75 bruto")
	var cap: Dictionary = Items.new_gear("capuz_pele_lobo", {}, [{"id": "encerada", "v": 25}])
	check(not _texts(InventoryWindow.describe_lines([cap["def"], 1, cap["data"]], false)).contains("(teto)"), "abaixo do teto sem aviso")


func test_so_a_reliquia_e_vermelha() -> void:
	for r: String in UiKit.RARITY:
		var c: Color = UiKit.RARITY[r]
		var red: bool = c.r > c.g + 0.25 and c.r > c.b + 0.25
		eq(red, r == "reliquia", "%s vermelho? %s" % [r, red])
	var rel: Dictionary = Items.new_relic("baioneta_3o_batalhao")
	var lines: Array = InventoryWindow.describe_lines([rel["def"], 1, rel["data"]], false)
	eq(lines[0][1], UiKit.RAR_RELIQUIA)
	var tip: Control = InventoryWindow.make_tooltip([rel["def"], 1, rel["data"]], false)
	check(tip != null and InventoryWindow.seal() != null, "selo junto do nome")
	tip.free()
