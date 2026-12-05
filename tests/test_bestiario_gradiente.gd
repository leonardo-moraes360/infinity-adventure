extends TestCase
## Gradiente da guerra pela cicatriz do tile (story bestiario/007; bestiário §3.5 V2, §4, §8 #14).


## Quantos nascimentos de presa em `n` sorteios na zona 2 com cicatriz `c` (RNG semeado).
func _preys(c: float, n: int, seed: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var w: Dictionary = SpawnTables.weights(2, 0.3, c)
	var base: Dictionary = SpawnTables.weights(2, 0.3, 0.0)
	var total_base: float = 0.0
	for sp: String in base:
		total_base += float(base[sp])
	var count: int = 0
	for i: int in n:
		# sorteia contra o total do tile intacto: o que a cicatriz tira some do bolo
		var r: float = rng.randf() * total_base
		for sp: String in w:
			r -= float(w[sp])
			if r <= 0.0:
				count += int("presa" in Fauna.SPECIES.get(sp, {}).get("tracos", []))
				break
	return count


func test_presas_caem_com_a_cicatriz() -> void:
	var intact: int = _preys(0.0, 1000, 7)
	var scarred: int = _preys(0.5, 1000, 7)
	var ratio: float = float(scarred) / float(intact)
	check(absf(ratio - 0.7) <= 0.05, "cicatriz 0,5: ~70%% das presas (%.3f)" % ratio)


func test_necrofagos_sobem_com_a_cicatriz() -> void:
	var w0: Dictionary = SpawnTables.weights(4, 0.3, 0.0)
	var w5: Dictionary = SpawnTables.weights(4, 0.3, 0.5)
	check(is_equal_approx(float(w5["corvo"]) / float(w0["corvo"]), 1.5), "corvo ×1,5 com cicatriz 0,5")
