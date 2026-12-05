class_name Telemetry
extends RefCounted
## Telemetria mínima de ouro (economia §8 critério 9): por personagem e por faixa (A 1–5,
## B 5–10, C 10–15), ouro ganho por fonte, gasto por sumidouro, saldo ao chegar ao 15 e
## vendas acima da cota. Só agrega em memória; `flush` grava uma linha JSON por agregado em
## <data-dir>/telemetria_ouro.jsonl (só o nome da conta, sem outro dado pessoal).

const FILE: String = "telemetria_ouro.jsonl"

## "conta|faixa" -> {conta, faixa, ganho: {fonte: n}, gasto: {sumidouro: n}, acima_cota: n}
static var _agg: Dictionary = {}
## Linhas avulsas (saldo no 15) esperando o flush.
static var _events: Array = []


## Faixa do nível (economia §3.4).
static func band(level: int) -> String:
	if level <= 5:
		return "A"
	if level <= 10:
		return "B"
	if level <= 15:
		return "C"
	return "D"


static func _slot(who: String, level: int) -> Dictionary:
	var key: String = "%s|%s" % [who, band(level)]
	if not _agg.has(key):
		_agg[key] = {"conta": who, "faixa": band(level), "ganho": {}, "gasto": {}, "acima_cota": 0}
	return _agg[key]


## Ouro que entrou (`amount` > 0) ou saiu (< 0), com o motivo (fonte ou sumidouro).
static func gold(who: String, level: int, reason: String, amount: int) -> void:
	if amount == 0 or who == "":
		return
	var s: Dictionary = _slot(who, level)
	var side: String = "ganho" if amount > 0 else "gasto"
	s[side][reason] = int(s[side].get(reason, 0)) + absi(amount)


static func over_quota(who: String, level: int, units: int) -> void:
	if units > 0 and who != "":
		_slot(who, level)["acima_cota"] += units


## Saldo ao chegar ao nível 15 (economia §4.7, B_15).
static func balance_at_15(who: String, gold_now: int) -> void:
	_events.append({"conta": who, "evento": "saldo_15", "ouro": gold_now})


## Troca entre jogadores (economia §3.8 item 6): uma linha por troca; `marcada` = ouro num
## sentido acima do alerta e nada de volta.
static func trade(a: String, b: String, gold_ab: int, gold_ba: int, items_ab: int, items_ba: int, flagged: bool) -> void:
	_events.append({"evento": "troca", "de": a, "para": b, "ouro_ab": gold_ab, "ouro_ba": gold_ba,
		"pilhas_ab": items_ab, "pilhas_ba": items_ba, "marcada": flagged})


## Eventos avulsos esperando o flush (testes).
static func events() -> Array:
	return _events.duplicate(true)


## Agregados atuais (testes).
static func snapshot() -> Dictionary:
	return _agg.duplicate(true)


static func clear() -> void:
	_agg.clear()
	_events.clear()


## Grava os agregados e eventos e zera a memória. Devolve quantas linhas gravou.
static func flush(dir: String = "") -> int:
	if _agg.is_empty() and _events.is_empty():
		return 0
	var path: String = (dir if dir != "" else Store.data_dir()).path_join(FILE)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return 0
	f.seek_end()
	var n: int = 0
	var stamp: String = Time.get_datetime_string_from_system(true)
	for key: String in _agg:
		var row: Dictionary = _agg[key].duplicate(true)
		row["t"] = stamp
		f.store_line(JSON.stringify(row))
		n += 1
	for e: Dictionary in _events:
		var row: Dictionary = e.duplicate()
		row["t"] = stamp
		f.store_line(JSON.stringify(row))
		n += 1
	f.close()
	clear()
	return n
