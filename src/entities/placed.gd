class_name Placed
extends Node3D
## Estrutura de acampamento montada por um jogador (construcoes §3.6; ADR 0007): fogueira,
## lona, bancada, baú. O servidor é dono da duração e da remoção; servidor e cliente aplicam a
## camada de bloqueio (`WorldLayout.block`) enquanto o nó existe. Tipos em
## `data/construcao/estruturas.json`.

## Replicados.
@export var kind: String = "fogueira"
@export var owner_name: String = ""
@export var origin: Vector2i = Vector2i.ZERO
## Segundos restantes de duração.
@export var left_s: float = 0.0
## Com 25% ou menos: desgaste visível (fogo baixo, lona caída).
@export var worn: bool = false
## 0 = pilha de material (montando), 1 = pronta.
@export var stage: int = 1

## Servidor: id estável do dono (nome da conta; personagem único por conta).
var owner_key: String = ""
## Servidor, só baú: o conteúdo (12 slots), o personagem dono no banco e desde quando o dono
## está offline (-1 = online).
var chest: Inventory
var owner_char_id: int = -1
var offline_since: float = -1.0
var _blocked: Array[Vector2i] = []
var _sheltered: Array[Vector2i] = []
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("placed")
	_blocked = PlacedRules.blocked_tiles(kind, origin)
	for t: Vector2i in _blocked:
		WorldLayout.block(t)
	if kind in PlacedRules.cfg().get("abrigo", {}).get("tipos", []):  # lona: abrigo da chuva (V12)
		_sheltered = PlacedRules.footprint(kind, origin)
		for t: Vector2i in _sheltered:
			Weather.shelter(t)
	if World.visuals_enabled():
		_build_visuals()


func _exit_tree() -> void:
	for t: Vector2i in _blocked:
		WorldLayout.unblock(t)
	_blocked.clear()
	for t: Vector2i in _sheltered:
		Weather.unshelter(t)
	_sheltered.clear()


## Começa com a duração cheia do tipo.
func setup(k: String, at: Vector2i, owner_label: String, key: String) -> void:
	kind = k
	origin = at
	owner_name = owner_label
	owner_key = key
	left_s = float(PlacedRules.def_of(k).get("duracao_s", 600))
	if k == "bau":
		chest = Inventory.new(int(PlacedRules.cfg().get("bau", {}).get("slots", 12)))
	var size: Array = PlacedRules.def_of(k).get("pegada", [1, 1])
	var c := Vector3(at.x + float(size[0]) / 2.0, 0.0, at.y + float(size[1]) / 2.0)
	position = Vector3(c.x, WorldLayout.height_at(c), c.z)


## Gasta `seconds` × `k` de duração. Devolve true se acabou (o servidor tira o nó).
func wear(seconds: float, k: float = 1.0) -> bool:
	left_s = maxf(0.0, left_s - seconds * k)
	worn = left_s <= float(PlacedRules.def_of(kind).get("duracao_s", 600)) * 0.25
	return left_s <= 0.0


## Multiplicador de desgaste do clima agora (construcoes §4.2): garoa 1,5 e chuva 2 para
## fogueira e lona; 1 debaixo de lona, no braseiro, na bancada e no baú.
func climate_k(now: float) -> float:
	if not kind in PlacedRules.cfg().get("sofre_clima", []):
		return 1.0
	var center := Vector3(origin.x + 0.5, 0, origin.y + 0.5)
	if kind == "fogueira" and Weather.sheltered(center):
		return 1.0
	return float(PlacedRules.cfg().get("k_clima", {}).get(String(Weather.state_at_pos(center, now)), 1.0))


## Baú com algo dentro?
func has_items() -> bool:
	return chest != null and chest.slots.any(func(it: Variant) -> bool: return it != null)


## Para as regras: {kind, origin, owner}.
func as_rule() -> Dictionary:
	return {"kind": kind, "origin": origin, "owner": owner_key}


func display_name() -> String:
	return String(PlacedRules.def_of(kind).get("nome", kind))


# --- Visual (placeholder até a arte; story acampamento/005 refina) ----------------------

const COLORS: Dictionary = {"fogueira": Color("#d9822b"), "lona": Color("#8a7b5a"), "bancada": Color("#7a5532"),
	"bau": Color("#6b4a2a"), "braseiro": Color("#c4502a"), "lona_grupo": Color("#8a7b5a")}


var _light: OmniLight3D
var _born_at: float = -1.0


func _build_visuals() -> void:
	_born_at = Time.get_ticks_msec() / 1000.0
	if kind in ["fogueira", "braseiro"]:  # fogo acesa ilumina (raio 6, braseiro 8)
		_light = OmniLight3D.new()
		_light.light_color = Color("#ffb066")
		_light.omni_range = 8.0 if kind == "braseiro" else 6.0
		_light.light_energy = 1.6
		_light.position.y = 0.8
		add_child(_light)
	_mesh = MeshInstance3D.new()
	var size: Array = PlacedRules.def_of(kind).get("pegada", [1, 1])
	var box := BoxMesh.new()
	var tall: float = 1.2 if kind.begins_with("lona") else 0.45
	box.size = Vector3(float(size[0]) * 0.85, tall, float(size[1]) * 0.85)
	_mesh.mesh = box
	_mesh.position.y = tall / 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS.get(kind, Color.GRAY)
	_mesh.material_override = mat
	add_child(_mesh)


func _process(_delta: float) -> void:
	if _mesh:
		var age: float = Time.get_ticks_msec() / 1000.0 - _born_at
		var pile: bool = stage == 0 or age < 0.6  # primeiro a pilha de material, depois pronta
		_mesh.scale = Vector3(0.6, 0.35, 0.6) if pile else Vector3(1, 0.55 if worn else 1.0, 1)
	if _light:
		_light.light_energy = 0.6 if worn else 1.6 + sin(Time.get_ticks_msec() / 120.0) * 0.15
