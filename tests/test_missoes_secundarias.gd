extends TestCase
## As 8 secundárias da região (missoes §3.8; historia §4: secundárias ≈ 1.100 de XP até o 15).

const SECONDARY: Array[String] = ["carta_filho_marta", "pega_pega_lia", "enfermaria_ilsa", "manivela_portao",
	"ex_soldado", "trigo_da_viuva", "curral_javali", "colmeia"]


func test_as_oito_existem_com_alvos_validos() -> void:
	for id: String in SECONDARY:
		check(Quests.DEFS.has(id), id)
		eq(Quests.DEFS[id]["tipo"], "secundaria", id)
		for st: Dictionary in Quests.DEFS[id]["steps"]:
			if st["type"] in ["entregar", "oficio"]:
				check(Items.exists(String(st["what"])), "%s: item %s" % [id, st["what"]])
			if st["type"] == "guiar":
				check(Fauna.SPECIES.has(String(st["what"])), "%s: espécie" % id)
			if st["type"] in ["falar", "escolher"] or st["type"] == "escoltar":
				check(String(st["what"]) in Villager.KIND_IDS, "%s: NPC %s" % [id, st["what"]])


func test_xp_das_secundarias_perto_da_meta() -> void:
	var total: int = 0
	for id: String in SECONDARY:
		total += int(Quests.reward_for(id, int(Quests.DEFS[id]["level"]))["xp"])
	check(total >= 880 and total <= 1320, "secundárias ≈ 1.100 ± 20%% (tem %d)" % total)


func test_trigo_e_curral_existem_no_mundo() -> void:
	check(Items.exists("trigo"))
	check(Economy.sellable("trigo"), "material vendável")
	check(not Quests._place_points("curral").is_empty(), "lugar do curral")
	var nodes: Array = Catalog.load_json("res://data/oficios/nos.json")["nos"]
	check(nodes.any(func(n: Dictionary) -> bool: return n["item"] == "trigo"), "nó de trigo nos campos")
