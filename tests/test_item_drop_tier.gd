extends TestCase
## Viés de classe e origem de cada tier (story itens/002; itens §3.4, §3.6, §4.2).


func _usable(def: String, class_id: int) -> bool:
	var g: Dictionary = Items.gear(def)
	return int(g["slot"]) != Items.Slot.ARMA or GameClasses.can_use_weapon(class_id, String(g.get("weapon", "")))


func test_vagante_sem_graca_usa_75_por_cento() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var ok: int = 0
	var n: int = 4000
	for i: int in n:
		var it: Dictionary = Items.roll_rare_gear(rng, "lobo", 1, GameClasses.Id.VAGANTE)
		ok += int(_usable(it["def"], GameClasses.Id.VAGANTE))
	check(ok / float(n) >= 0.75, "≥ 75%% servem (%.3f)" % (ok / float(n)))


func test_sem_classe_nao_tem_vies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ok: int = 0
	for i: int in 4000:
		ok += int(_usable(Items.roll_rare_gear(rng, "lobo", 1)["def"], GameClasses.Id.VAGANTE))
	check(ok / 4000.0 < 0.6, "sem viés fica perto de n_própria/n_pool (%.3f)" % (ok / 4000.0))


func test_chances_por_criatura_e_zona() -> void:
	eq(Items.gear_drop_chance("lobo", 3), 0.03)
	eq(Items.gear_drop_chance("lobo", 4), 0.04)
	eq(Items.gear_drop_chance("javali", 3), 0.04)
	eq(Items.gear_drop_chance("javali", 4), 0.05)
	eq(Items.gear_drop_chance("urso", 6), 0.12)
	eq(Items.gear_drop_chance("coelho", 2), 0.0, "bicho pequeno não solta")


func test_tier2_so_de_urso_e_zona_4() -> void:
	for sp: String in ["lobo", "javali", "lobo_jovem", "coelho", "veado", "cobra", "raposa"]:
		for z: int in [2, 3, 5, 6]:
			eq(Items.tier2_chance(sp, z), 0.0, "%s na zona %d não solta tier 2" % [sp, z])
	eq(Items.tier2_chance("urso", 6), 0.4, "urso 40%")
	eq(Items.tier2_chance("lobo", 4), 0.2, "zona 4 20%")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var t2: int = 0
	for i: int in 4000:
		var it: Dictionary = Items.roll_gear_drop("lobo", 3, GameClasses.Id.GUERREIRO, rng)
		if not it.is_empty():
			t2 += int(int(Items.gear(it["def"])["tier"]) == 2)
	eq(t2, 0, "lobo da zona 3 nunca solta tier 2")
