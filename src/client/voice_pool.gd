class_name VoicePool
extends RefCounted
## Escolha de voz com prioridade (som.md §3.8). Puro: guarda só o que cada voz toca
## {prioridade, id, início}; quem chama diz se ela ainda está tocando. Prioridade 0 é a
## mais importante e nunca é roubada; a voz nova rouba a de menor prioridade (número
## maior) que não seja mais importante que ela; empate: a mais avançada (mais velha).

## Teto de instâncias do mesmo id nas prioridades 3–4.
const LOW_PRIORITY_CAP: int = 3

var size: int
var _slots: Array[Dictionary] = []


func _init(voices: int) -> void:
	size = voices


## Índice da voz a usar para tocar `id` com `priority` agora, ou -1 (recusa).
## `busy(i)` diz se a voz i ainda toca. `max_instances`: teto do id (manifesto).
func pick(id: StringName, priority: int, now: float, busy: Callable, max_instances: int = 4) -> int:
	var playing: Array[int] = []
	var same: Array[int] = []
	for i: int in _slots.size():
		if busy.call(i):
			playing.append(i)
			if _slots[i]["id"] == id:
				same.append(i)
	var cap: int = mini(max_instances, LOW_PRIORITY_CAP) if priority >= 3 else max_instances
	if same.size() >= cap:  # teto do id: troca a instância mais velha dele (se não for prioridade 0)
		var oldest: int = _oldest(same)
		if int(_slots[oldest]["priority"]) == 0 and priority != 0:
			return -1
		return _take(oldest, id, priority, now)
	for i: int in _slots.size():
		if not busy.call(i):
			return _take(i, id, priority, now)
	if _slots.size() < size:
		_slots.append({})
		return _take(_slots.size() - 1, id, priority, now)
	var victim: int = -1
	for i: int in playing:
		var p: int = int(_slots[i]["priority"])
		if p == 0 or p < priority:
			continue  # nunca rouba prioridade 0 nem quem é mais importante
		if victim < 0 or p > int(_slots[victim]["priority"]) \
				or (p == int(_slots[victim]["priority"]) and float(_slots[i]["start"]) < float(_slots[victim]["start"])):
			victim = i
	return -1 if victim < 0 else _take(victim, id, priority, now)


func slot(i: int) -> Dictionary:
	return _slots[i]


func count() -> int:
	return _slots.size()


func _oldest(idx: Array[int]) -> int:
	var best: int = idx[0]
	for i: int in idx:
		if float(_slots[i]["start"]) < float(_slots[best]["start"]):
			best = i
	return best


func _take(i: int, id: StringName, priority: int, now: float) -> int:
	_slots[i] = {"id": id, "priority": priority, "start": now}
	return i
