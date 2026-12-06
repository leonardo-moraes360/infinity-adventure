class_name ChunkStreamer
extends Node3D
## Carrega e descarta o visual do mapa por chunk em volta de `focus` (ADR 0003, decisão 6).
##
## Mantém montados os chunks a até LOAD chunks do foco (5 × 5) e descarta os que passam de
## UNLOAD (fora de 7 × 7). Andando, cada chunk novo é montado numa thread do
## WorkerThreadPool (um por vez; os nós ficam fora da árvore até prontos) e entra na árvore
## no frame em que fica pronto, para não engasgar. O primeiro carregamento (ou um salto,
## como teleporte) monta tudo o que falta de uma vez, na thread principal.

const LOAD: int = 2
const UNLOAD: int = 3

## Quem a câmera segue (o personagem). Sem foco, usa o ponto de nascimento.
var focus: Node3D
## Tempo de montagem do último chunk, em ms (para medir engasgo).
var last_build_ms: float = 0.0

## Monta em thread ao andar (false = tudo na thread principal, um por frame; testes).
var threaded: bool = true

var _loaded: Dictionary = {}  ## Vector2i -> Node3D
var _center: Vector2i = Vector2i(1 << 30, 1 << 30)
var _task: int = -1
var _task_chunk: Vector2i
var _task_node: Node3D


func _init() -> void:
	name = "Mapa"


func _ready() -> void:
	update(true)


func _process(_delta: float) -> void:
	update(false)


## Ajusta os chunks ao foco atual. `all_now`: monta tudo o que falta neste frame.
func update(all_now: bool) -> void:
	var pos: Vector3 = focus.position if is_instance_valid(focus) else WorldLayout.spawn_point()
	var center: Vector2i = WorldLayout.chunk_of(pos)
	if center != _center:
		# salto de mais de um chunk (entrou no mundo, teleporte): sem esperar frames
		all_now = all_now or maxi(absi(center.x - _center.x), absi(center.y - _center.y)) > 1
		_center = center
		_unload_far()
	_collect_task(all_now)
	var missing: Array[Vector2i] = []
	for c: Vector2i in wanted(center):
		if not _loaded.has(c) and not (_task != -1 and _task_chunk == c):
			missing.append(c)
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _dist(a, center) < _dist(b, center))
	for c: Vector2i in missing:
		if all_now or not threaded:
			var t0: int = Time.get_ticks_usec()
			_attach(c, WorldVisuals.build_chunk(c))
			last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0
			if not all_now:
				break
		elif _task == -1:
			_task_chunk = c
			_task = WorkerThreadPool.add_task(_build_in_thread.bind(c), false, "chunk do mapa")
			break


## Terminou a montagem em thread? Põe na árvore (ou descarta, se já não é desejado).
func _collect_task(wait: bool) -> void:
	if _task == -1 or not (wait or WorkerThreadPool.is_task_completed(_task)):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _dist(_task_chunk, _center) <= LOAD and not _loaded.has(_task_chunk):
		_attach(_task_chunk, _task_node)
	else:
		_task_node.free()
	_task_node = null


func _build_in_thread(c: Vector2i) -> void:
	var t0: int = Time.get_ticks_usec()
	_task_node = WorldVisuals.build_chunk(c)
	last_build_ms = (Time.get_ticks_usec() - t0) / 1000.0


func _attach(c: Vector2i, node: Node3D) -> void:
	add_child(node)
	_loaded[c] = node


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_task_node.free()


## Chunks que devem estar montados com o foco no chunk `center`.
static func wanted(center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r: Rect2i = WorldVisuals.chunk_range()
	for dz: int in range(-LOAD, LOAD + 1):
		for dx: int in range(-LOAD, LOAD + 1):
			var c := center + Vector2i(dx, dz)
			if r.has_point(c):
				out.append(c)
	return out


func loaded_chunks() -> Array:
	return _loaded.keys()


## Atualiza o visual de um prop coletável (árvore/arbusto) quando esgota ou recarrega (COL-01).
func refresh_prop_tile(tile: Vector2i, depleted: bool) -> void:
	var c: Vector2i = WorldLayout.chunk_of(Vector3(tile.x + 0.5, 0.0, tile.y + 0.5))
	var chunk_node: Node3D = _loaded.get(c)
	if chunk_node == null or not is_instance_valid(chunk_node):
		return
	var props: Node = chunk_node.get_node_or_null("Props")
	if props == null:
		return
	var sp: Sprite3D = props.get_node_or_null(WorldVisuals.prop_node_name(tile.x, tile.y)) as Sprite3D
	if sp:
		WorldVisuals.apply_prop_state(sp, depleted)


func _unload_far() -> void:
	for c: Vector2i in _loaded.keys():
		if _dist(c, _center) > UNLOAD:
			(_loaded[c] as Node).queue_free()
			_loaded.erase(c)


static func _dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))
