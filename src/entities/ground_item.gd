class_name GroundItem
extends Node3D
## Item caído no chão (D3). Existe só na memória do servidor e é replicado aos clientes.
##
## Reservado para quem abateu (`owners`) por RESERVE_TIME s, depois livre para todos;
## some após LIFETIME s. Pegar é validado no servidor (Player.server_pick_up) e é atômico:
## o primeiro pedido marca `taken`, e os seguintes no mesmo frame são recusados.
##
## No cliente, roda as animações cosméticas de Drop (arco parabólico + pouso 15% + poeira +
## 1 rebote) e Idle no chão (flutuação em px inteiro + respiração ≤ 3% + sombra viva + brilho
## periódico + marcadores de raridade V17). A coleta roda em LootFx.PickupGhost.

const RESERVE_TIME: float = 30.0
const LIFETIME: float = 120.0
const PICKUP_RADIUS: float = 1.6
const COLOR_FREE: Color = Color("#e9dfc6")  ## papel_100 (UX V17: nunca rar_reliquia)
const COLOR_MINE: Color = Color(0.75, 1.0, 0.6)
const COLOR_RESERVED: Color = Color(0.65, 0.65, 0.65)

enum AnimState { DROP, IDLE }

## Replicados.
@export var def: String = ""
@export var qty: int = 1
@export var owners: PackedInt32Array = []  ## vazio = de ninguém
@export var reserved: bool = false
@export var relic_id: String = ""  ## id em reliquias.json (para ícone próprio no chão)
@export var drop_origin: Vector3 = Vector3.ZERO  ## origem do arco de queda (corpo/jogador)
@export var rarity: String = "simples"  ## simples | notavel | raro | reliquia (UX V17)
@export var partial_seq: int = 0  ## incrementado em coleta parcial (pulso de recuo)

## Só no servidor: instância completa (data rolada etc.) e relógio.
var item: Dictionary = {}
var taken: bool = false
var _age: float = 0.0

## Só no cliente: nós visuais e estado de animação.
var _icon: Sprite3D
var _shadow: MeshInstance3D
var _glint: Sprite3D
var _marker: Sprite3D
var _label: Label3D
var _pixel_size: float = Iso.PIXEL_SIZE * 24.0 / 40.0
var _anim_state: AnimState = AnimState.DROP
var _drop_t: float = 0.0
var _idle_t: float = 0.0
var _client_age: float = 0.0
var _landed: bool = false
var _phase: float = 0.0
var _speed_jitter: float = 1.0
var _seen_partial_seq: int = 0
var _recoil_t: float = -1.0
var _has_origin: bool = false
## Telemetria para testes: maior squash/stretch aplicados e se poeira disparou.
var max_squash_seen: float = 0.0
var max_stretch_seen: float = 0.0
var dust_spawned: bool = false


## Monta o item no servidor (antes de entrar na árvore).
func setup(instance: Dictionary, reserved_for: PackedInt32Array, origin: Vector3 = Vector3.ZERO) -> void:
	item = instance.duplicate(true)
	item["uid"] = 0  # no chão não está no banco; ao ser pego vira linha nova
	def = item["def"]
	qty = int(item["qty"])
	owners = reserved_for
	reserved = not reserved_for.is_empty()
	var data: Dictionary = item.get("data", {})
	relic_id = String(data.get("reliquia", ""))
	rarity = "reliquia" if relic_id != "" else String(data.get("rar", "simples"))
	drop_origin = origin


func _ready() -> void:
	add_to_group("ground_items")
	_phase = randf() * TAU
	_speed_jitter = 1.0 + randf_range(-LootFx.IDLE_JITTER, LootFx.IDLE_JITTER)
	_seen_partial_seq = partial_seq
	_has_origin = drop_origin.length_squared() > 0.0001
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
		step_visuals(delta)


func _build_visuals() -> void:
	_shadow = SpriteSheet.make_shadow(0.56)
	_shadow.position = Vector3(0.0, 0.01, 0.0)
	add_child(_shadow)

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
	_pixel_size = Iso.PIXEL_SIZE * 24.0 / float(tex_w)
	_icon.pixel_size = _pixel_size
	_icon.centered = false  # ancorado na base para squash & stretch nos pés
	_icon.offset = Vector2(-float(tex_w) * 0.5, 0.0)
	_icon.shaded = false
	add_child(_icon)

	var glint_path: String = LootFx.glint_path_for(rarity)
	if ResourceLoader.exists(glint_path):
		var gtex: Texture2D = load(glint_path) as Texture2D
		if gtex != null:
			_glint = Sprite3D.new()
			_glint.texture = gtex
			_glint.hframes = 5
			_glint.frame = 0
			_glint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_glint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			_glint.shaded = false
			_glint.pixel_size = _pixel_size
			_glint.visible = false
			add_child(_glint)

	var marker_tex: AtlasTexture = LootFx.rarity_marker_atlas(rarity)
	if marker_tex != null:
		_marker = Sprite3D.new()
		_marker.texture = marker_tex
		_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_marker.shaded = false
		_marker.no_depth_test = true
		_marker.pixel_size = _pixel_size * 1.1
		_marker.position = Vector3(-0.34, 0.88, 0.0)
		_marker.visible = false
		add_child(_marker)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.006
	_label.font_size = 26
	_label.outline_size = 8
	_label.no_depth_test = true
	_label.position = Vector3(0.0, 0.88, 0.0)
	_label.visible = false
	add_child(_label)

	_update_label()
	step_visuals(0.0)


## Avança as animações cosméticas do cliente (separado para testes determinísticos).
func step_visuals(delta: float) -> void:
	if _icon == null:
		return
	_client_age += delta
	if partial_seq > _seen_partial_seq:
		_seen_partial_seq = partial_seq
		_recoil_t = 0.0
	if _anim_state == AnimState.DROP:
		_step_drop(delta)
	else:
		_step_idle(delta)
	_update_label()


func _step_drop(delta: float) -> void:
	_drop_t += delta
	var st: Dictionary = LootFx.sample_drop(_drop_t)
	var u: float = float(st["arc_u"])
	var start_off: Vector3 = (drop_origin - position) if _has_origin else Vector3.ZERO
	start_off.y = 0.0
	var horiz: Vector3 = start_off * (1.0 - u)
	var lift_m: float = float(st["lift_px"]) * _pixel_size
	_icon.position = Vector3(
		LootFx.snap_px(horiz.x, _pixel_size),
		LootFx.snap_px(lift_m, _pixel_size),
		LootFx.snap_px(horiz.z, _pixel_size),
	)
	var sx: float = float(st["sx"])
	var sy: float = float(st["sy"])
	_apply_scale(sx, sy)
	_icon.rotation = Vector3.ZERO
	var flash: float = float(st["flash"])
	if flash > 0.0 and rarity in ["raro", "reliquia"]:
		_icon.modulate = LootFx.WARM_FLASH
	else:
		_icon.modulate = Color.WHITE
	if _shadow:
		var sh: float = float(st["shadow_scale"])
		_shadow.position = Vector3(horiz.x, 0.01, horiz.z)
		_shadow.scale = Vector3(sh, 1.0, sh)
	if bool(st["landed"]) and not _landed:
		_landed = true
		if _label:
			_label.visible = true
		if _marker:
			_marker.visible = true
		if not dust_spawned:
			var fx_parent: Node = World.find(self)
			if fx_parent == null:
				fx_parent = get_parent()
			if fx_parent != null:
				dust_spawned = true
				LootFx.spawn_sheet_burst(fx_parent, LootFx.FX_POEIRA, position + Vector3(0.0, 0.02, 0.0), _pixel_size, LootFx.POEIRA_DUR_MS, true)
	if bool(st["done"]):
		_anim_state = AnimState.IDLE
		_icon.modulate = Color.WHITE


func _step_idle(delta: float) -> void:
	_idle_t += delta
	var st: Dictionary = LootFx.sample_idle(_idle_t, _phase, _speed_jitter)
	var lift_px: float = float(st["lift_px"])
	var sx: float = float(st["sx"])
	var sy: float = float(st["sy"])
	var sh: float = float(st["shadow_scale"])
	if _recoil_t >= 0.0:
		_recoil_t += delta
		var rc: Dictionary = LootFx.sample_partial_recoil(_recoil_t)
		if bool(rc["active"]):
			lift_px = float(rc["lift_px"])
			sx = float(rc["sx"])
			sy = float(rc["sy"])
		else:
			_recoil_t = -1.0
	var lift_m: float = LootFx.snap_px(lift_px * _pixel_size, _pixel_size)
	_icon.position = Vector3(0.0, lift_m, 0.0)
	_apply_scale(sx, sy)
	_icon.rotation = Vector3.ZERO
	_icon.modulate = Color.WHITE
	# Aviso de pré-expiração (últimos 10 s): pisca em alfa binário (nunca semitransparente).
	var blink_on: bool = true
	var remaining: float = LIFETIME - maxf(_age, _client_age)
	if remaining <= LootFx.EXPIRY_WARN_S:
		blink_on = int(floorf(_idle_t * 12.0)) % 2 == 0
	_icon.visible = blink_on
	if _shadow:
		_shadow.position = Vector3(0.0, 0.01, 0.0)
		_shadow.scale = Vector3(sh, 1.0, sh)
		_shadow.visible = blink_on
	if _glint:
		var gf: int = int(st["glint_frame"])
		_glint.visible = blink_on and gf >= 0
		if _glint.visible:
			_glint.frame = clampi(gf, 0, _glint.hframes - 1)
			_glint.position = Vector3(
				LootFx.snap_px(8.0 * _pixel_size, _pixel_size),
				LootFx.snap_px(lift_m + 28.0 * _pixel_size, _pixel_size),
				0.02,
			)


func _apply_scale(sx: float, sy: float) -> void:
	_icon.scale = Vector3(sx, sy, 1.0)
	if sy < 1.0:
		max_squash_seen = maxf(max_squash_seen, 1.0 - sy)
	elif sy > 1.0:
		max_stretch_seen = maxf(max_stretch_seen, sy - 1.0)


func _update_label() -> void:
	if _label == null:
		return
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
