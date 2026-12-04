class_name GroundItem
extends Node3D
## Item caído no chão (D3). Existe só na memória do servidor e é replicado aos clientes.
##
## Reservado para quem abateu (`owners`) por RESERVE_TIME s, depois livre para todos;
## some após LIFETIME s. Pegar é validado no servidor (Player.server_pick_up) e é atômico:
## o primeiro pedido marca `taken`, e os seguintes no mesmo frame são recusados.

const RESERVE_TIME: float = 30.0
const LIFETIME: float = 120.0
const PICKUP_RADIUS: float = 1.6
const COLOR_FREE: Color = Color(1.0, 0.95, 0.75)
const COLOR_MINE: Color = Color(0.75, 1.0, 0.6)
const COLOR_RESERVED: Color = Color(0.65, 0.65, 0.65)

## Replicados.
@export var def: String = ""
@export var qty: int = 1
@export var owners: PackedInt32Array = []  ## vazio = de ninguém
@export var reserved: bool = false
@export var relic_id: String = ""  ## id em reliquias.json (para ícone próprio no chão)

## Só no servidor: instância completa (data rolada etc.) e relógio.
var item: Dictionary = {}
var taken: bool = false
var _age: float = 0.0

var _icon: Sprite3D
var _label: Label3D
var _bob: float = randf() * TAU


## Monta o item no servidor (antes de entrar na árvore).
func setup(instance: Dictionary, reserved_for: PackedInt32Array) -> void:
	item = instance.duplicate(true)
	item["uid"] = 0  # no chão não está no banco; ao ser pego vira linha nova
	def = item["def"]
	qty = int(item["qty"])
	owners = reserved_for
	reserved = not reserved_for.is_empty()
	relic_id = String(item.get("data", {}).get("reliquia", ""))


func _ready() -> void:
	add_to_group("ground_items")
	if World.visuals_enabled():
		_build_visuals()


## Pode ser pego por este peer agora?
func can_take(peer_id: int) -> bool:
	return not taken and (not reserved or peer_id in owners)


func _process(delta: float) -> void:
	if multiplayer.is_server():
		_age += delta
		if reserved and _age >= RESERVE_TIME:
			reserved = false
		if _age >= LIFETIME and not taken:
			taken = true
			queue_free()
	if _icon:
		_bob += delta * 2.0
		_icon.position.y = 0.25 + sin(_bob) * 0.04
		_update_label()


func _build_visuals() -> void:
	_icon = Sprite3D.new()
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var icon_data: Dictionary = {"reliquia": relic_id} if relic_id != "" else {}
	_icon.texture = Items.icon(def, icon_data)
	if _icon.texture == null and ResourceLoader.exists(Items.GROUND_FALLBACK_ICON):
		_icon.texture = load(Items.GROUND_FALLBACK_ICON) as Texture2D
	if _icon.texture == null:
		_icon.texture = _placeholder()  # fallback extremo se faltar item_chao.png
	# Mantém a mesma altura de mundo (~0,75 m = 24 px base) independente de o ícone ser 16×16 ou 40×40.
	var tex_w: int = maxi(16, _icon.texture.get_width()) if _icon.texture else 16
	_icon.pixel_size = Iso.PIXEL_SIZE * 24.0 / float(tex_w)
	_icon.shaded = false
	_icon.position = Vector3(0, 0.25, 0)
	add_child(_icon)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.font_size = 26
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.position = Vector3(0, 0.62, 0)
	add_child(_label)
	_update_label()


func _update_label() -> void:
	var name_txt: String = Items.instance_name(def, {"reliquia": relic_id}) if relic_id != "" else Items.display_name(def)
	var text: String = name_txt + (" ×%d" % qty if qty > 1 else "")
	if _label.text != text:
		_label.text = text
	var me: int = multiplayer.get_unique_id()
	if reserved and not (me in owners):
		_label.modulate = COLOR_RESERVED
	elif reserved:
		_label.modulate = COLOR_MINE
	else:
		_label.modulate = COLOR_FREE


static var _placeholder_tex: Texture2D


static func _placeholder() -> Texture2D:
	if _placeholder_tex == null:
		var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		for y: int in 12:
			for x: int in 12:
				var d: float = Vector2(x - 5.5, (y - 6.5) * 1.2).length()
				if d < 5.0:
					img.set_pixel(x, y, Color("#8a5a32") if d < 4.0 else Color("#3c2414"))
		img.set_pixel(5, 1, Color("#3c2414"))
		img.set_pixel(6, 1, Color("#3c2414"))
		_placeholder_tex = ImageTexture.create_from_image(img)
	return _placeholder_tex
