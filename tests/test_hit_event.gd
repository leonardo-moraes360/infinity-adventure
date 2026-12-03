extends TestCase
## HitEvent (ADR-0004 decisão 4): ida e volta de todos os campos, um e em lote.

func _evt() -> Dictionary:
	return {"tick": 123456, "attacker": {"name": "1", "root": 0}, "target": {"name": "LoboD7", "root": 3},
		"action_seq": 99, "damage": 156, "kind": HitEvent.Kind.FECHO, "material": HitEvent.Mat.PELO,
		"pos": Vector3(512.25, 1.5, -3.75), "knockback": Vector2(1.12, -0.4), "hitstop_ms": 70,
		"flags": HitEvent.FLAG_BRECHA | HitEvent.FLAG_ABATE | HitEvent.FLAG_PAREDE}


func test_ida_e_volta() -> void:
	var e: Dictionary = _evt()
	var back: Dictionary = HitEvent.unpack(HitEvent.pack(e))
	for k: String in e:
		eq(back[k], e[k], k)
	check(HitEvent.pack(e).size() <= 48, "evento cabe no orçamento (~40 B): %d" % HitEvent.pack(e).size())


func test_lote() -> void:
	var a: Dictionary = _evt()
	var b: Dictionary = _evt()
	b["damage"] = 3
	b["flags"] = HitEvent.FLAG_ESQUIVOU
	var back: Array[Dictionary] = HitEvent.unpack_batch(HitEvent.pack_batch([a, b]))
	eq(back.size(), 2)
	eq(back[1]["damage"], 3)
	eq(back[1]["flags"], HitEvent.FLAG_ESQUIVOU)
	eq(back[0]["target"], {"root": 3, "name": "LoboD7"})
