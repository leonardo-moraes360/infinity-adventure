class_name Catalog
extends RefCounted
## Carregador único dos dados de conteúdo (ADR-0006): JSON em data/<domínio>/, lido uma vez,
## igual no servidor e no cliente. Números inteiros vindos do JSON (que chegam como float)
## voltam a int. Erro de esquema = push_error e o item fica de fora (test_catalog pega no CI).

static var _cache: Dictionary = {}
## Erros da última validação, por arquivo (para os testes).
static var errors: Dictionary = {}


## Conteúdo do arquivo (Dictionary), com inteiros restaurados. Vazio se não leu.
static func load_json(path: String) -> Dictionary:
	if _cache.has(path):
		return _cache[path]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var out: Dictionary = _ints(parsed) if parsed is Dictionary else {}
	if out.is_empty():
		push_error("Catalog: não consegui ler %s" % path)
	_cache[path] = out
	return out


## Valida `items` (id -> registro) contra `required` (campo -> tipo do Variant). Devolve só
## os válidos; os inválidos vão para `errors[path]`.
static func validated(path: String, items: Dictionary, required: Dictionary) -> Dictionary:
	var ok: Dictionary = {}
	var errs: Array[String] = []
	for id: Variant in items:
		var rec: Variant = items[id]
		if not rec is Dictionary:
			errs.append("%s: não é objeto" % id)
			continue
		var bad: String = ""
		for field: String in required:
			if not (rec as Dictionary).has(field):
				bad = "falta %s" % field
				break
			var want: int = int(required[field])
			var got: int = typeof(rec[field])
			if not (got == want or (want == TYPE_FLOAT and got == TYPE_INT)):
				bad = "%s com tipo errado" % field
				break
		if bad != "":
			errs.append("%s: %s" % [id, bad])
			push_error("Catalog: %s em %s" % [errs[-1], path])
		else:
			ok[id] = rec
	errors[path] = errs
	return ok


static func _ints(v: Variant) -> Variant:
	if v is Dictionary:
		var d: Dictionary = {}
		for k: Variant in v:
			d[k] = _ints(v[k])
		return d
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _ints(x))
	if v is float and is_finite(v) and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	return v
