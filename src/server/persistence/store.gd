class_name Store
extends RefCounted
## Única porta de acesso ao banco do servidor (SQLite via addon godot-sqlite).
##
## Nenhum outro código fala SQL. Ver docs/adr/0002-persistencia.md.

const DEFAULT_DIR: String = "user://server"
const DB_FILE: String = "world.db"

## Migrações em ordem. Nunca edite uma já publicada: acrescente outra no fim.
const MIGRATIONS: Array = [
	# 1: contas e personagens
	[
		"""CREATE TABLE account (
			id INTEGER PRIMARY KEY,
			name TEXT NOT NULL UNIQUE COLLATE NOCASE,
			pass_hash BLOB NOT NULL,
			pass_salt BLOB NOT NULL,
			pass_iter INTEGER NOT NULL,
			created_at INTEGER NOT NULL
		)""",
		"""CREATE TABLE character (
			id INTEGER PRIMARY KEY,
			account_id INTEGER NOT NULL REFERENCES account(id),
			name TEXT NOT NULL UNIQUE COLLATE NOCASE,
			class_id INTEGER NOT NULL,
			level INTEGER NOT NULL,
			xp INTEGER NOT NULL,
			hp REAL NOT NULL,
			mana REAL NOT NULL,
			stamina REAL NOT NULL,
			pos_x REAL NOT NULL,
			pos_z REAL NOT NULL,
			potions_json TEXT NOT NULL,
			updated_at INTEGER NOT NULL
		)""",
		"CREATE INDEX character_account ON character(account_id)",
	],
	# 2: itens com id único; as poções do potions_json viram itens nos slots 0..2
	[
		"""CREATE TABLE item (
			id INTEGER PRIMARY KEY,
			character_id INTEGER NOT NULL REFERENCES character(id),
			container TEXT NOT NULL,
			slot INTEGER NOT NULL,
			def TEXT NOT NULL,
			qty INTEGER NOT NULL CHECK (qty > 0),
			data_json TEXT NOT NULL DEFAULT '{}',
			created_at INTEGER NOT NULL
		)""",
		"CREATE INDEX item_owner ON item(character_id, container, slot)",
		"""INSERT INTO item (character_id, container, slot, def, qty, created_at)
			SELECT c.id, 'inv', CAST(j.key AS INTEGER),
				CASE j.key WHEN '0' THEN 'pocao_vida' WHEN '1' THEN 'pocao_mana' ELSE 'pocao_estamina' END,
				j.value, c.updated_at
			FROM character c, json_each(c.potions_json) j
			WHERE j.key IN ('0', '1', '2') AND CAST(j.value AS INTEGER) > 0""",
		"ALTER TABLE character DROP COLUMN potions_json",
	],
	# 3: kit da classe equipado (D15) para quem já existia; slot 0 arma, 1 cabeça
	[
		"""INSERT INTO item (character_id, container, slot, def, qty, data_json, created_at)
			SELECT id, 'equip', 0,
				CASE class_id WHEN 1 THEN 'espada_ferro' WHEN 2 THEN 'cajado_carvalho'
					WHEN 3 THEN 'arco_curto' WHEN 4 THEN 'cajado_folha' WHEN 5 THEN 'grimorio'
					ELSE 'porrete' END,
				1, '{"dur":200}', updated_at
			FROM character""",
		"""INSERT INTO item (character_id, container, slot, def, qty, data_json, created_at)
			SELECT id, 'equip', 1,
				CASE class_id WHEN 1 THEN 'elmo_ferro' WHEN 2 THEN 'chapeu_mago'
					WHEN 3 THEN 'capuz_cacador' ELSE 'capuz_sombrio' END,
				1, '{"dur":150}', updated_at
			FROM character WHERE class_id IN (1, 2, 3, 5)""",
	],
	# 4: ouro
	[
		"ALTER TABLE character ADD COLUMN gold INTEGER NOT NULL DEFAULT 0",
	],
	# 5: aparência (D2, D18); quem já existia passa pela criação na próxima entrada
	[
		"ALTER TABLE character ADD COLUMN appearance_json TEXT NOT NULL DEFAULT '{}'",
		"ALTER TABLE character ADD COLUMN customized INTEGER NOT NULL DEFAULT 0",
	],
	# 6: skills (D5) e barra de atalhos (D8)
	[
		"ALTER TABLE character ADD COLUMN skills_json TEXT NOT NULL DEFAULT '{}'",
		"ALTER TABLE character ADD COLUMN skill_bar_json TEXT NOT NULL DEFAULT '[]'",
	],
	# 7: região 600 × 480 (ADR 0003): as posições do mapa antigo não valem mais; posição fora
	# do mapa faz o personagem nascer na praça (Session.attach)
	[
		"UPDATE character SET pos_x = -1, pos_z = -1",
	],
	# 8: Exposição (a Queima) de quem nasceu sem Graça (design/game-brief.md)
	[
		"ALTER TABLE character ADD COLUMN exposure REAL NOT NULL DEFAULT 0",
		"ALTER TABLE character ADD COLUMN burned INTEGER NOT NULL DEFAULT 0",
	],
	# 9: ofícios de coleta e pesca (D10, D23)
	[
		"ALTER TABLE character ADD COLUMN crafts_json TEXT NOT NULL DEFAULT '{}'",
	],
	# 10: Carga de Corrente dos sem Graça (circuitos, D24)
	[
		"ALTER TABLE character ADD COLUMN charge REAL NOT NULL DEFAULT 0",
	],
	# 11: pet domado (D17, D25)
	[
		"ALTER TABLE character ADD COLUMN pet_json TEXT NOT NULL DEFAULT '{}'",
	],
	# 12: missões (D26)
	[
		"ALTER TABLE character ADD COLUMN quests_json TEXT NOT NULL DEFAULT '{}'",
	],
	# 13: prazo por item (guarda-volumes do carpinteiro; construcoes §3.6). 0 = sem prazo.
	[
		"ALTER TABLE item ADD COLUMN expires_at INTEGER NOT NULL DEFAULT 0",
	],
	# 14: região compacta 320 × 240: posições salvas do mapa 600 × 480 voltam à praça
	[
		"UPDATE character SET pos_x = -1, pos_z = -1",
	],
]

## Contêineres de item do personagem.
const INVENTORY: String = "inv"
const EQUIPMENT: String = "equip"
## Baú do acampamento (do dono, no mundo) e guarda-volumes da vila (construcoes §3.6).
const CHEST: String = "bau"
const STASH: String = "guarda_volumes"
## Dias para retirar do guarda-volumes antes de sumir (construcoes §3.6).
const STASH_DAYS: int = 7

const CHARACTER_FIELDS: PackedStringArray = [
	"class_id", "level", "xp", "hp", "mana", "stamina", "pos_x", "pos_z", "gold",
	"appearance_json", "customized", "skills_json", "skill_bar_json", "exposure", "burned",
	"crafts_json", "charge", "pet_json", "quests_json",
]

var _db: SQLite
var _in_tx: bool = false


## Pasta de dados: --data-dir=<caminho> ou user://server.
static func data_dir() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--data-dir="):
			return arg.substr("--data-dir=".length())
	return DEFAULT_DIR


static func default_path() -> String:
	return data_dir().path_join(DB_FILE)


func is_open() -> bool:
	return _db != null


func open(path: String) -> Error:
	var dir: String = path.get_base_dir()
	if not dir.is_empty() and not DirAccess.dir_exists_absolute(dir):
		var err: Error = DirAccess.make_dir_recursive_absolute(dir)
		if err != OK:
			push_error("[store] não foi possível criar %s: %s" % [dir, error_string(err)])
			return err
	_db = SQLite.new()
	_db.verbosity_level = SQLite.QUIET
	# O addon aceita caminhos res:// e user://; converte para caminho do SO por garantia.
	_db.path = ProjectSettings.globalize_path(path)
	_db.foreign_keys = true
	if not _db.open_db():
		push_error("[store] falha ao abrir %s: %s" % [path, _db.error_message])
		_db = null
		return ERR_CANT_OPEN
	_exec("PRAGMA journal_mode=WAL")
	_exec("PRAGMA synchronous=NORMAL")
	return _migrate()


func close() -> void:
	if _db:
		_db.close_db()
		_db = null


func schema_version() -> int:
	var rows: Array = _select("SELECT version FROM schema_version", [])
	return int(rows[0]["version"]) if not rows.is_empty() else 0


# --- Transações ---------------------------------------------------------------


## Roda `body` dentro de BEGIN IMMEDIATE. Se `body` retornar false (ou algo falhar),
## faz ROLLBACK e retorna false. Transações não se aninham.
func transaction(body: Callable) -> bool:
	assert(not _in_tx, "transação aninhada")
	if not _exec("BEGIN IMMEDIATE"):
		return false
	_in_tx = true
	var ok: bool = body.call() == true
	_in_tx = false
	if ok and _exec("COMMIT"):
		return true
	_exec("ROLLBACK")
	return false


# --- Contas -------------------------------------------------------------------


## Cria a conta. Retorna o id, ou -1 se o nome já existe.
func create_account(name: String, pass_hash: PackedByteArray, salt: PackedByteArray, iterations: int) -> int:
	if not find_account(name).is_empty():
		return -1
	var ok: bool = _db.query_with_bindings(
		"INSERT INTO account (name, pass_hash, pass_salt, pass_iter, created_at) VALUES (?, ?, ?, ?, ?)",
		[name, pass_hash, salt, iterations, int(Time.get_unix_time_from_system())])
	return _db.last_insert_rowid if ok else -1


## {id, name, pass_hash, pass_salt, pass_iter} ou {} se não existe.
func find_account(name: String) -> Dictionary:
	var rows: Array = _select("SELECT id, name, pass_hash, pass_salt, pass_iter FROM account WHERE name = ?", [name])
	return rows[0] if not rows.is_empty() else {}


# --- Personagens --------------------------------------------------------------


## Primeiro personagem da conta (por enquanto, um por conta), ou {}.
func load_character(account_id: int) -> Dictionary:
	var rows: Array = _select(
		"SELECT id, name, %s FROM character WHERE account_id = ? ORDER BY id LIMIT 1"
		% ", ".join(CHARACTER_FIELDS), [account_id])
	if rows.is_empty():
		return {}
	var row: Dictionary = rows[0]
	var out: Dictionary = {"id": int(row["id"]), "name": str(row["name"])}
	for f: String in CHARACTER_FIELDS:
		out[f] = row[f]
	return out


## Cria o personagem. Retorna o id, ou -1 se o nome já existe.
func create_character(account_id: int, name: String, data: Dictionary) -> int:
	var values: Array = [account_id, name]
	for f: String in CHARACTER_FIELDS:
		values.append(data.get(f, 0))
	values.append(int(Time.get_unix_time_from_system()))
	var ok: bool = _db.query_with_bindings(
		"INSERT INTO character (account_id, name, %s, updated_at) VALUES (?, ?, %s, ?)"
		% [", ".join(CHARACTER_FIELDS), ", ".join(_placeholders(CHARACTER_FIELDS.size()))],
		values)
	return _db.last_insert_rowid if ok else -1


func save_character(id: int, data: Dictionary) -> bool:
	var sets: PackedStringArray = []
	var values: Array = []
	for f: String in CHARACTER_FIELDS:
		sets.append("%s = ?" % f)
		values.append(data.get(f, 0))
	sets.append("updated_at = ?")
	values.append(int(Time.get_unix_time_from_system()))
	values.append(id)
	return _db.query_with_bindings("UPDATE character SET %s WHERE id = ?" % ", ".join(sets), values)


# --- Itens --------------------------------------------------------------------


## Itens de um contêiner do personagem: [{uid, slot, def, qty, data}].
func load_items(character_id: int, container: String = INVENTORY) -> Array:
	var out: Array = []
	for r: Dictionary in _select(
			"SELECT id, slot, def, qty, data_json FROM item WHERE character_id = ? AND container = ? ORDER BY slot, id",
			[character_id, container]):
		var data: Variant = _ints(JSON.parse_string(str(r["data_json"])))
		out.append({"uid": int(r["id"]), "slot": int(r["slot"]), "def": str(r["def"]),
			"qty": int(r["qty"]), "data": Items.sanitize_data(data) if data is Dictionary else {}})
	return out


## Grava o estado final dos slots mudados: `changes` = {slot: instância ou null}.
## Instâncias com uid 0 são inseridas e recebem o uid (o Dictionary é alterado).
## `also_keep`: uids que estão mudando para outro contêiner na mesma transação (não apagar).
## Chame dentro de transaction(). Retorna false se algo falhou.
func write_slots(character_id: int, container: String, changes: Dictionary, also_keep: PackedInt64Array = []) -> bool:
	var keep: PackedStringArray = []
	for uid: int in also_keep:
		keep.append(str(uid))
	for slot: int in changes:
		var it: Variant = changes[slot]
		if it != null and int(it["uid"]) > 0:
			keep.append(str(int(it["uid"])))
	# 1) Some o que estava nesses slots e não continua em nenhum deles.
	var slots_sql: PackedStringArray = []
	for slot: int in changes:
		slots_sql.append(str(int(slot)))
	if not slots_sql.is_empty():
		var sql: String = "DELETE FROM item WHERE character_id = ? AND container = ? AND slot IN (%s)" % ",".join(slots_sql)
		if not keep.is_empty():
			sql += " AND id NOT IN (%s)" % ",".join(keep)
		if not _db.query_with_bindings(sql, [character_id, container]):
			return _fail(sql)
	# 2) Atualiza os que já existem e insere os novos.
	var now: int = int(Time.get_unix_time_from_system())
	for slot: int in changes:
		var it: Variant = changes[slot]
		if it == null:
			continue
		var data_json: String = JSON.stringify(it["data"])
		if int(it["uid"]) > 0:
			var ok: bool = _db.query_with_bindings(
				"UPDATE item SET character_id = ?, container = ?, slot = ?, def = ?, qty = ?, data_json = ? WHERE id = ?",
				[character_id, container, slot, it["def"], int(it["qty"]), data_json, int(it["uid"])])
			if not ok:
				return _fail("UPDATE item")
		else:
			var ok2: bool = _db.query_with_bindings(
				"INSERT INTO item (character_id, container, slot, def, qty, data_json, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
				[character_id, container, slot, it["def"], int(it["qty"]), data_json, now])
			if not ok2:
				return _fail("INSERT item")
			it["uid"] = _db.last_insert_rowid
	return true


## Manda tudo do baú do personagem para o guarda-volumes dele, com prazo de STASH_DAYS,
## numa transação só (tudo ou nada). Devolve quantos itens moveu, ou -1 se falhou.
func move_chest_to_stash(character_id: int, now: int = -1) -> int:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	var rows: Array = _select("SELECT id FROM item WHERE character_id = ? AND container = ? ORDER BY slot, id",
		[character_id, CHEST])
	if rows.is_empty():
		return 0
	var top: Array = _select("SELECT COALESCE(MAX(slot), -1) AS m FROM item WHERE character_id = ? AND container = ?",
		[character_id, STASH])
	var next_slot: int = int(top[0]["m"]) + 1 if not top.is_empty() else 0
	var expires: int = now + STASH_DAYS * 86400
	var ok: bool = transaction(func() -> bool:
		var slot: int = next_slot
		for r: Dictionary in rows:
			if not _db.query_with_bindings("UPDATE item SET container = ?, slot = ?, expires_at = ? WHERE id = ?",
					[STASH, slot, expires, int(r["id"])]):
				return _fail("UPDATE item (guarda-volumes)")
			slot += 1
		return true)
	return rows.size() if ok else -1


## Personagens com itens no baú de acampamento (no boot nenhum baú está vivo: ADR 0007 decisão 5).
func characters_with_chest() -> Array[int]:
	var out: Array[int] = []
	for r: Dictionary in _select("SELECT DISTINCT character_id FROM item WHERE container = ?", [CHEST]):
		out.append(int(r["character_id"]))
	return out


## Apaga do guarda-volumes o que passou do prazo. Devolve quantos apagou.
func purge_expired_stash(now: int = -1) -> int:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	var rows: Array = _select("SELECT COUNT(*) AS n FROM item WHERE container = ? AND expires_at > 0 AND expires_at <= ?",
		[STASH, now])
	var n: int = int(rows[0]["n"]) if not rows.is_empty() else 0
	if n > 0 and not _db.query_with_bindings("DELETE FROM item WHERE container = ? AND expires_at > 0 AND expires_at <= ?",
			[STASH, now]):
		return 0
	return n


func _fail(what: String) -> bool:
	push_error("[store] SQL falhou (%s): %s" % [what, _db.error_message])
	return false


# --- Interno ------------------------------------------------------------------


func _migrate() -> Error:
	_exec("CREATE TABLE IF NOT EXISTS schema_version (version INTEGER NOT NULL)")
	if _select("SELECT version FROM schema_version", []).is_empty():
		_exec("INSERT INTO schema_version (version) VALUES (0)")
	var current: int = schema_version()
	if current > MIGRATIONS.size():
		push_error("[store] banco na versão %d, mais nova que este servidor (%d)" % [current, MIGRATIONS.size()])
		return ERR_INVALID_DATA
	for v: int in range(current, MIGRATIONS.size()):
		var steps: Array = MIGRATIONS[v]
		var ok: bool = transaction(func() -> bool:
			for sql: String in steps:
				if not _exec(sql):
					return false
			return _db.query_with_bindings("UPDATE schema_version SET version = ?", [v + 1]))
		if not ok:
			push_error("[store] migração %d falhou: %s" % [v + 1, _db.error_message])
			return ERR_INVALID_DATA
		print("[store] migração %d aplicada" % (v + 1))
	return OK


func _exec(sql: String) -> bool:
	var ok: bool = _db.query(sql)
	if not ok:
		push_error("[store] SQL falhou (%s): %s" % [sql.get_slice("\n", 0), _db.error_message])
	return ok


func _select(sql: String, bindings: Array) -> Array:
	if not _db.query_with_bindings(sql, bindings):
		push_error("[store] SQL falhou (%s): %s" % [sql, _db.error_message])
		return []
	var rows: Array = []
	for r: Dictionary in _db.query_result:
		var row: Dictionary = {}
		for k: Variant in r:
			row[str(k)] = r[k]
		rows.append(row)
	return rows


## O JSON devolve todo número como float; volta os inteiros a int (durabilidade, bônus).
static func _ints(v: Variant) -> Variant:
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in v:
			out[k] = _ints(v[k])
		return out
	if v is Array:
		return v.map(_ints)
	if v is float and is_equal_approx(v, roundf(v)) and absf(v) < 9.0e15:
		return int(v)
	return v


static func _placeholders(n: int) -> PackedStringArray:
	var out: PackedStringArray = []
	for i: int in n:
		out.append("?")
	return out

