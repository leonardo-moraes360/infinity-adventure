class_name Inventory
extends RefCounted
## Inventário de slots com pilhas e peso (D4, D9). Lógica pura, sem nós nem banco.
##
## Cada operação devolve os slots que mudaram, para o servidor gravar só eles
## (Session.commit_inventory) e desfazer com restore() se a gravação falhar.

const SIZE: int = 30

## Carga máxima: base + por nível (kg). Pets e bolsas somam depois.
const CARRY_BASE: float = 30.0
const CARRY_PER_LEVEL: float = 1.0
## D9: até 100% normal; até 120% lento e sem regenerar estamina; acima disso, travado.
const LOAD_HEAVY: float = 1.0
const LOAD_STUCK: float = 1.2
const HEAVY_SPEED: float = 0.6

## Instância de item (ver Items) ou null.
var slots: Array = []


func _init(size: int = SIZE) -> void:
	slots.resize(size)


static func max_weight(level: int) -> float:
	return CARRY_BASE + CARRY_PER_LEVEL * level


func size() -> int:
	return slots.size()


func weight() -> float:
	var total: float = 0.0
	for it: Variant in slots:
		if it != null:
			total += Items.instance_weight(it) * int(it["qty"])  # Leve tira peso (itens §3.3)
	return total


func count(def: String) -> int:
	var n: int = 0
	for it: Variant in slots:
		if it != null and it["def"] == def:
			n += int(it["qty"])
	return n


func is_valid_slot(i: int) -> bool:
	return i >= 0 and i < slots.size()


## Quantas unidades de `def` cabem nos slots (peso não limita: D9 deixa passar de 120%).
func room_for(def: String) -> int:
	var cap: int = Items.max_stack(def)
	var n: int = 0
	for it: Variant in slots:
		if it == null:
			n += cap
		elif it["def"] == def and it["data"].is_empty():
			n += cap - int(it["qty"])
	return n


## Adiciona completando pilhas e depois slots vazios. Itens com `data` (rolados) não
## empilham. Retorna {added, changed}.
func add(def: String, qty: int, data: Dictionary = {}) -> Dictionary:
	var changed: PackedInt32Array = []
	var left: int = qty
	if not Items.exists(def) or qty <= 0:
		return {"added": 0, "changed": changed}
	var cap: int = Items.max_stack(def)
	if data.is_empty():
		for i: int in slots.size():
			var it: Variant = slots[i]
			if left > 0 and it != null and it["def"] == def and it["data"].is_empty() and int(it["qty"]) < cap:
				var n: int = mini(left, cap - int(it["qty"]))
				it["qty"] = int(it["qty"]) + n
				left -= n
				changed.append(i)
	for i: int in slots.size():
		if left <= 0:
			break
		if slots[i] == null:
			var n: int = mini(left, cap)
			slots[i] = Items.new_instance(def, n, data)
			left -= n
			changed.append(i)
	return {"added": qty - left, "changed": changed}


## Remove `qty` unidades de `def`, das últimas pilhas para as primeiras.
## Não remove nada se não houver o suficiente. Retorna os slots mudados.
func remove(def: String, qty: int) -> PackedInt32Array:
	var changed: PackedInt32Array = []
	if qty <= 0 or count(def) < qty:
		return changed
	var left: int = qty
	for i: int in range(slots.size() - 1, -1, -1):
		var it: Variant = slots[i]
		if left <= 0:
			break
		if it != null and it["def"] == def:
			var n: int = mini(left, int(it["qty"]))
			it["qty"] = int(it["qty"]) - n
			left -= n
			if int(it["qty"]) <= 0:
				slots[i] = null
			changed.append(i)
	return changed


## Remove `qty` (ou tudo, se -1) do slot.
func remove_at(slot: int, qty: int = -1) -> PackedInt32Array:
	if not is_valid_slot(slot) or slots[slot] == null:
		return PackedInt32Array()
	var it: Dictionary = slots[slot]
	if qty < 0 or qty >= int(it["qty"]):
		slots[slot] = null
	elif qty == 0:
		return PackedInt32Array()
	else:
		it["qty"] = int(it["qty"]) - qty
	return PackedInt32Array([slot])


## Move `qty` (ou a pilha toda, se -1) de `from` para `to`: junta se for o mesmo item
## empilhável, troca se for diferente, divide se `to` estiver vazio e qty < pilha.
func move(from: int, to: int, qty: int = -1) -> PackedInt32Array:
	if not is_valid_slot(from) or not is_valid_slot(to) or from == to or slots[from] == null:
		return PackedInt32Array()
	var src: Dictionary = slots[from]
	var total: int = int(src["qty"])
	var n: int = total if qty < 0 or qty > total else qty
	if n <= 0:
		return PackedInt32Array()
	var dst: Variant = slots[to]
	if dst == null:
		if n == total:
			slots[to] = src
			slots[from] = null
		else:
			slots[to] = Items.new_instance(src["def"], n, src["data"])
			src["qty"] = total - n
		return PackedInt32Array([from, to])
	var stackable: bool = dst["def"] == src["def"] and dst["data"].is_empty() and src["data"].is_empty()
	if stackable:
		var room: int = Items.max_stack(dst["def"]) - int(dst["qty"])
		var m: int = mini(n, room)
		if m <= 0:
			return PackedInt32Array()
		dst["qty"] = int(dst["qty"]) + m
		src["qty"] = total - m
		if int(src["qty"]) <= 0:
			slots[from] = null
		return PackedInt32Array([from, to])
	if n != total:
		return PackedInt32Array()  # não divide em cima de outro item
	slots[from] = dst
	slots[to] = src
	return PackedInt32Array([from, to])


## Cópia profunda, para desfazer uma operação.
func snapshot() -> Array:
	return slots.duplicate(true)


func restore(snap: Array) -> void:
	slots = snap.duplicate(true)


## Carrega linhas do banco: [{uid, slot, def, qty, data}]. Ignora slot inválido,
## item desconhecido e slot repetido (avisa no log).
func load_rows(rows: Array) -> void:
	var n: int = slots.size()
	slots.clear()
	slots.resize(n)
	for r: Dictionary in rows:
		var i: int = int(r["slot"])
		if not is_valid_slot(i) or slots[i] != null or not Items.exists(str(r["def"])):
			push_warning("[inventory] item %s ignorado (slot %d, %s)" % [r.get("uid"), i, r.get("def")])
			continue
		slots[i] = {"uid": int(r["uid"]), "def": str(r["def"]), "qty": int(r["qty"]), "data": r.get("data", {})}


## O que o dono vê: por slot, [def, qty] (+ data, se houver) ou null. Sem uid.
func to_view() -> Array:
	var out: Array = []
	for it: Variant in slots:
		if it == null:
			out.append(null)
		elif it["data"].is_empty():
			out.append([it["def"], int(it["qty"])])
		else:
			out.append([it["def"], int(it["qty"]), it["data"].duplicate(true)])
	return out


## Primeiro slot vazio, ou -1.
func first_empty() -> int:
	return slots.find(null)
