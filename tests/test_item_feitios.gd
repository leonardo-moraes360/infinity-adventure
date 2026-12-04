extends TestCase
## Feitios com efeito e raridade no drop (story itens/001; itens §3.2, §3.3, §4.1, §5).


func test_raridade_de_lobo_em_10000_drops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var n: Dictionary = {"simples": 0, "notavel": 0, "raro": 0, "reliquia": 0}
	for i: int in 10000:
		n[Items.roll_rarity("lobo", rng)] += 1
	var want: Dictionary = {"simples": 55.0, "notavel": 35.0, "raro": 9.0, "reliquia": 1.0}
	for r: String in want:
		var pct: float = n[r] / 100.0
		check(absf(pct - want[r]) <= 1.0, "%s %.1f%% a ±1 de %.0f%%" % [r, pct, want[r]])


func test_urso_tem_mais_raro_e_reliquia() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var reliq: int = 0
	var raro: int = 0
	for i: int in 20000:
		var r: String = Items.roll_rarity("urso", rng)
		reliq += int(r == "reliquia")
		raro += int(r == "raro")
	check(absf(reliq / 200.0 - 2.7) < 0.5, "Relíquia ≈ 2,7% (%.2f)" % (reliq / 200.0))
	check(absf(raro / 200.0 - 16.2) < 1.0, "Raro ≈ 16,2% (%.2f)" % (raro / 200.0))


func test_feitios_cabem_no_slot_e_nao_repetem() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for def: String in Items.GEAR:
		var fs: Array = Items.roll_feitios(def, 2, rng)
		var ids: Array = fs.map(func(f: Dictionary) -> String: return f["id"])
		check(ids.size() == 2 and ids[0] != ids[1], "%s: 2 feitios diferentes" % def)
		for id: String in ids:
			var slots: Array = Items.feitio_def(id)["slots"]
			var slot: int = int(Items.gear(def)["slot"])
			var ok: bool = "todos" in slots or (slot == Items.Slot.ARMA and ("arma" in slots or "arma_escudo" in slots)) \
				or (slot == Items.Slot.CABECA and "cabeca" in slots) or (slot == Items.Slot.CORPO and "corpo" in slots)
			check(ok, "%s cabe em %s" % [id, def])


func test_academia_nao_sorteia_feitio_so_de_trincheira() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i: int in 300:
		for f: Dictionary in Items.roll_feitios("cajado_carvalho", 2, rng):
			check(not f["id"] in ["incansavel", "isolada", "absorvente"], "peso 0 na Academia: %s" % f["id"])


func test_afiada_e_reforcada_somam_no_atributo() -> void:
	var it: Dictionary = Items.new_gear("espada_ferro", {}, [{"id": "afiada", "v": 3}, {"id": "reforcada", "v": 2}])
	eq(Items.stat(it, "attack"), int(Items.gear("espada_ferro")["attack"]) + 3)
	eq(Items.stat(it, "defense"), int(Items.gear("espada_ferro")["defense"]) + 2)
	eq(Items.instance_name("espada_ferro", it["data"]), "Baioneta e escudo de chapa, afiada e reforçada")


func test_bonus_dos_feitios_no_personagem() -> void:
	var head: Dictionary = Items.new_gear("elmo_ferro", {}, [{"id": "robusta", "v": 8}, {"id": "isolada", "v": 20}])
	var weapon: Dictionary = Items.new_gear("porrete", {}, [{"id": "ligeira", "v": 10}, {"id": "bento", "v": 7}])
	var sem: Dictionary = Items.gear_bonus([weapon, head, null], false)
	eq(sem.get("max_hp"), 8, "Robusta")
	eq(sem.get("exposure_pct"), 20, "Isolada serve a quem não tem Graça")
	eq(sem.get("basic_cd_pct"), 10, "Ligeira")
	check(not sem.has("max_mana"), "Bento inerte sem Graça")
	var com: Dictionary = Items.gear_bonus([weapon, head, null], true)
	eq(com.get("max_mana"), 7, "Bento com Graça")
	check(not com.has("exposure_pct"), "Isolada inerte com Graça")
	var st := CharacterStats.new()
	var before: int = st.max_hp()
	st.gear_bonus = sem
	eq(st.max_hp(), before + 8, "vida máx sobe")


func test_leve_e_duravel() -> void:
	var it: Dictionary = Items.new_gear("gibao_couro", {}, [{"id": "leve", "v": 40}, {"id": "duravel", "v": 50}])
	check(is_equal_approx(Items.instance_weight(it), Items.weight("gibao_couro") * 0.6), "−40% de peso")
	eq(Items.max_durability_of(it), roundi(Items.max_durability("gibao_couro") * 1.5), "+50% de durabilidade")
	eq(int(it["data"]["dur"]), Items.max_durability_of(it), "nasce cheio na máxima da instância")


func test_item_antigo_com_bonus_vira_feitio() -> void:
	var data: Dictionary = Items.sanitize_data({"dur": 100, "bonus": {"attack": 2, "defense": 1}})
	eq(data["feitios"], [{"id": "afiada", "v": 2}, {"id": "reforcada", "v": 1}])
	check(not data.has("bonus"))
	var it: Dictionary = {"def": "espada_ferro", "data": data}
	eq(Items.stat(it, "attack"), int(Items.gear("espada_ferro")["attack"]) + 2, "sem perder valor")


func test_quebrado_nao_soma_feitio() -> void:
	var head: Dictionary = Items.new_gear("elmo_ferro", {}, [{"id": "robusta", "v": 8}])
	head["data"]["dur"] = 0
	eq(Items.gear_bonus([head], false), {}, "quebrado, sem atributos (D16)")
