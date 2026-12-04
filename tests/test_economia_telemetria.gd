extends TestCase
## Telemetria de ouro (story economia/005; economia §8 critério 9).

const DIR: String = "user://test_telemetria"


func before_each() -> void:
	Telemetry.clear()


func after_each() -> void:
	Telemetry.clear()
	DirAccess.remove_absolute(DIR.path_join(Telemetry.FILE))


func test_faixas() -> void:
	eq([Telemetry.band(1), Telemetry.band(5), Telemetry.band(6), Telemetry.band(10), Telemetry.band(15), Telemetry.band(18)],
		["A", "A", "B", "B", "C", "D"])


func test_stats_avisa_cada_movimento_de_ouro() -> void:
	var st := CharacterStats.new()
	var seen: Array = []
	st.gold_moved.connect(func(a: int, r: String) -> void: seen.append([a, r]))
	st.add_gold(30, "venda")
	st.spend_gold(12, "conserto")
	st.spend_gold(999, "loja")  # recusado: não registra
	eq(seen, [[30, "venda"], [-12, "conserto"]])


func test_agrega_por_conta_e_faixa_e_grava() -> void:
	Telemetry.gold("ana", 3, "abate", 2)
	Telemetry.gold("ana", 4, "abate", 1)
	Telemetry.gold("ana", 7, "venda", 40)
	Telemetry.gold("ana", 7, "conserto", -12)
	Telemetry.over_quota("ana", 7, 5)
	Telemetry.balance_at_15("ana", 1265)
	var snap: Dictionary = Telemetry.snapshot()
	eq(snap["ana|A"]["ganho"], {"abate": 3})
	eq(snap["ana|B"]["ganho"], {"venda": 40})
	eq(snap["ana|B"]["gasto"], {"conserto": 12})
	eq(snap["ana|B"]["acima_cota"], 5)
	eq(Telemetry.flush(DIR), 3, "2 agregados + o saldo no 15")
	var lines: PackedStringArray = FileAccess.get_file_as_string(DIR.path_join(Telemetry.FILE)).strip_edges().split("\n")
	eq(lines.size(), 3)
	check(lines[2].contains("saldo_15") and lines[2].contains("1265"))
	eq(Telemetry.snapshot(), {}, "zera depois de gravar")
