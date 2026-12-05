extends TestCase
## Diário do arco (story arco/008; historia-e-progressao §3.3, §3.6): só o que já foi visto.


func test_nao_ouvidos_ficam_como_interrogacao() -> void:
	var st: Dictionary = Quests.fresh_story()
	Story.enter_chapter(st, 2)
	Story.hear(st, "vila")
	var d: Dictionary = Story.journal(st)
	eq(int(d["capitulo"]), 2)
	eq(d["capitulo_nome"], "As raízes")
	eq((d["nomes"] as Array).size(), 5)
	eq(d["nomes"][0], ["Povo de Pedravale", "o Cinzento"])
	for pair: Array in (d["nomes"] as Array).slice(1):
		eq(pair, ["???", "???"], "sem spoiler")
	eq(d["sonhos"], [])


func test_sonhos_vistos_e_titulos() -> void:
	var st: Dictionary = Quests.fresh_story()
	Dreams.mark_seen(st, "1")
	Story.resolve_ending(st, "cinzento_acalmado")
	var d: Dictionary = Story.journal(st)
	eq((d["sonhos"] as Array).size(), 1)
	check(String(d["sonhos"][0]).begins_with("Onde estou?"))
	check("Quem fez o Cinzento dormir" in d["titulos"])
