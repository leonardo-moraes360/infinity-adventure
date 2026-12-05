class_name LootFx
extends Node3D
## Animações e VFX pixel art de item no chão (Drop · Idle · Coleta).
##
## Segue personagens-e-animacao.md §3.1 (cartum de trincheira): squash máx 15%,
## stretch máx 10%, 1 rebote único, sem rotação de pixel art, deslocamento em px
## inteiro de arte, tempos assimétricos, sombra viva, alfa binário.
## 100% cliente-side: o servidor nunca espera nenhuma animação.

const FX_POEIRA: String = "res://assets/art/fx/loot_poeira.png"
const FX_BRILHO: String = "res://assets/art/fx/loot_brilho.png"
const FX_BRILHO_NOTAVEL: String = "res://assets/art/fx/loot_brilho_notavel.png"
const FX_BRILHO_RARO: String = "res://assets/art/fx/loot_brilho_raro.png"
const FX_COLETA: String = "res://assets/art/fx/loot_coleta.png"
const FX_COLETA_OURO: String = "res://assets/art/fx/loot_coleta_ouro.png"
const FX_MARCADOR: String = "res://assets/art/fx/loot_marcador_raridade.png"

## Drop (520 ms): arco parabólico -> pouso pesado (squash 15%) -> 1 rebote curto.
const DROP_ARC_S: float = 0.31
const DROP_LAND_S: float = 0.08
const DROP_REBOUND_S: float = 0.13
const DROP_TOTAL_S: float = DROP_ARC_S + DROP_LAND_S + DROP_REBOUND_S
const DROP_PEAK_PX: float = 22.0
const DROP_START_LIFT_PX: float = 8.0
const DROP_REBOUND_PX: float = 4.5
const DROP_SQUASH_MAX: float = 0.15
const DROP_STRETCH_MAX: float = 0.09

## Idle no chão (~2,4 s, ±8% por item): flutuação ±2 px + respiração ≤ 3% + brilho.
const IDLE_PERIOD_S: float = 2.4
const IDLE_LIFT_BASE_PX: float = 5.0
const IDLE_LIFT_AMP_PX: float = 2.0
const IDLE_BREATH_MAX: float = 0.025
const IDLE_JITTER: float = 0.08
const EXPIRY_WARN_S: float = 10.0

## Coleta parcial: recuo rápido no que sobrou no chão (140 ms).
const PARTIAL_RECOIL_S: float = 0.14
const PARTIAL_SQUASH_MAX: float = 0.10
const PARTIAL_REBOUND_PX: float = 3.0

## Coleta (355 ms): antecipação 8% (45 ms) -> arco magnético (220 ms) -> absorção + FX.
const PICKUP_ANTIC_S: float = 0.045
const PICKUP_FLY_S: float = 0.220
const PICKUP_TOTAL_S: float = PICKUP_ANTIC_S + PICKUP_FLY_S
const PICKUP_SQUASH_MAX: float = 0.08
const PICKUP_STRETCH_MAX: float = 0.09
const PICKUP_ARC_HEIGHT_M: float = 0.85
const PICKUP_TARGET_Y_M: float = 0.85

## Durações assimétricas padrão (ms) caso o JSON não esteja presente.
const POEIRA_DUR_MS: Array[int] = [50, 75, 85, 65]
const BRILHO_DUR_MS: Array[int] = [65, 55, 95, 70, 50]
const COLETA_DUR_MS: Array[int] = [40, 55, 70, 60, 45]

## Cor do flash quente no pouso de Raro/Relíquia (marfim da paleta mestre).
const WARM_FLASH := Color(1.45, 1.38, 1.24, 1.0)

static var _meta_cache: Dictionary = {}
static var _marker_cache: Dictionary = {}


## Arredonda distância (m) para pixel inteiro de arte.
static func snap_px(value_m: float, pixel_size: float) -> float:
	if pixel_size <= 0.0:
		return value_m
	return roundf(value_m / pixel_size) * pixel_size


## Curva de Drop em `t` s (0..DROP_TOTAL_S).
## Retorna {arc_u, lift_px, sx, sy, shadow_scale, flash, landed, done}.
static func sample_drop(t: float) -> Dictionary:
	if t < DROP_ARC_S:
		var u: float = clampf(t / DROP_ARC_S, 0.0, 1.0)
		var lift: float = DROP_START_LIFT_PX * (1.0 - u) + DROP_PEAK_PX * (4.0 * u * (1.0 - u))
		var vel_mag: float = absf(1.0 - 2.0 * u)
		var stretch: float = DROP_STRETCH_MAX * vel_mag
		var sy: float = 1.0 + stretch
		var sx: float = 1.0 - stretch * 0.72
		var sh: float = maxf(0.52, 1.0 - lift / 46.0)
		return {"arc_u": u, "lift_px": lift, "sx": sx, "sy": sy, "shadow_scale": sh,
			"flash": 0.0, "landed": false, "done": false}
	if t < DROP_ARC_S + DROP_LAND_S:
		var u: float = clampf((t - DROP_ARC_S) / DROP_LAND_S, 0.0, 1.0)
		var k: float = sin(minf(1.0, u * 1.4) * PI * 0.5)
		var sy: float = 1.0 - DROP_SQUASH_MAX * k
		var sx: float = 1.0 + (DROP_SQUASH_MAX * 0.87) * k
		var fl: float = 1.0 if (t - DROP_ARC_S) < 0.045 else 0.0
		return {"arc_u": 1.0, "lift_px": 0.0, "sx": sx, "sy": sy, "shadow_scale": 1.18,
			"flash": fl, "landed": true, "done": false}
	if t < DROP_TOTAL_S:
		var u: float = clampf((t - DROP_ARC_S - DROP_LAND_S) / DROP_REBOUND_S, 0.0, 1.0)
		var lift: float = DROP_REBOUND_PX * sin(u * PI)
		var sx: float = 1.0
		var sy: float = 1.0
		if u < 0.72:
			var st: float = 0.04 * sin((u / 0.72) * PI)
			sy = 1.0 + st
			sx = 1.0 - st * 0.7
		else:
			var sq: float = 0.04 * sin(((u - 0.72) / 0.28) * PI)
			sy = 1.0 - sq
			sx = 1.0 + sq * 0.8
		var sh: float = 1.0 - lift / 28.0
		return {"arc_u": 1.0, "lift_px": lift, "sx": sx, "sy": sy, "shadow_scale": sh,
			"flash": 0.0, "landed": true, "done": false}
	return {"arc_u": 1.0, "lift_px": 0.0, "sx": 1.0, "sy": 1.0, "shadow_scale": 1.0,
		"flash": 0.0, "landed": true, "done": true}


## Curva de Idle no chão em `t` s, com `phase` (rad) e `speed_jitter` (~0,92..1,08).
## Retorna {lift_px, sx, sy, shadow_scale, glint_frame (-1 = desligado)}.
static func sample_idle(t: float, phase: float = 0.0, speed_jitter: float = 1.0) -> Dictionary:
	var period: float = IDLE_PERIOD_S / maxf(speed_jitter, 0.5)
	var ang: float = (t / period) * TAU + phase
	var s: float = sin(ang)
	var lift: float = IDLE_LIFT_BASE_PX + IDLE_LIFT_AMP_PX * s
	var breath: float = IDLE_BREATH_MAX * cos(ang)
	var sy: float = 1.0 + breath
	var sx: float = 1.0 - breath * 0.8
	var sh: float = 0.96 - 0.08 * s
	var tl: float = fposmod(t + phase * 0.35, period)
	var glint: int = frame_for_elapsed(tl - 0.55, BRILHO_DUR_MS) if tl >= 0.55 else -1
	return {"lift_px": lift, "sx": sx, "sy": sy, "shadow_scale": sh, "glint_frame": glint}


## Curva de recuo de coleta parcial (0..PARTIAL_RECOIL_S).
static func sample_partial_recoil(t: float) -> Dictionary:
	if t < 0.0 or t >= PARTIAL_RECOIL_S:
		return {"lift_px": 0.0, "sx": 1.0, "sy": 1.0, "active": false}
	var u: float = t / PARTIAL_RECOIL_S
	if u < 0.4:
		var k: float = sin((u / 0.4) * PI * 0.5)
		return {"lift_px": 0.0, "sx": 1.0 + PARTIAL_SQUASH_MAX * 0.8 * k,
			"sy": 1.0 - PARTIAL_SQUASH_MAX * k, "active": true}
	var u2: float = (u - 0.4) / 0.6
	var lift: float = PARTIAL_REBOUND_PX * sin(u2 * PI)
	var st: float = 0.04 * sin(u2 * PI)
	return {"lift_px": lift, "sx": 1.0 - st * 0.7, "sy": 1.0 + st, "active": true}


## Curva de Coleta (0..PICKUP_TOTAL_S): antecipação 8% -> voo magnético em arco.
## Retorna {fly_u, arc_lift_m, sx, sy, visible, done}.
static func sample_pickup(t: float) -> Dictionary:
	if t < PICKUP_ANTIC_S:
		var u: float = clampf(t / PICKUP_ANTIC_S, 0.0, 1.0)
		var sq: float = PICKUP_SQUASH_MAX * sin(u * PI * 0.5)
		return {"fly_u": 0.0, "arc_lift_m": 0.0, "sx": 1.0 + sq * 0.8, "sy": 1.0 - sq,
			"visible": true, "done": false}
	if t < PICKUP_TOTAL_S:
		var u: float = clampf((t - PICKUP_ANTIC_S) / PICKUP_FLY_S, 0.0, 1.0)
		var ue: float = u * u * (2.2 - 1.2 * u)
		var arc_lift: float = 4.0 * ue * (1.0 - ue) * PICKUP_ARC_HEIGHT_M
		var sx: float = 1.0
		var sy: float = 1.0
		if u < 0.45:
			var st: float = PICKUP_STRETCH_MAX * sin((u / 0.45) * PI)
			sx = 1.0 - st * 0.65
			sy = 1.0 + st
		else:
			var u2: float = (u - 0.45) / 0.55
			var sc: float = 1.0 - 0.58 * (u2 * u2)
			sx = sc * 0.96
			sy = sc * 1.04
		return {"fly_u": ue, "arc_lift_m": arc_lift, "sx": sx, "sy": sy,
			"visible": true, "done": false}
	return {"fly_u": 1.0, "arc_lift_m": 0.0, "sx": 0.0, "sy": 0.0,
		"visible": false, "done": true}


## Índice de quadro numa sequência de durações assimétricas (ms), ou -1 se terminou.
static func frame_for_elapsed(elapsed_s: float, durations_ms: Array[int]) -> int:
	if elapsed_s < 0.0:
		return -1
	var ms: float = elapsed_s * 1000.0
	var acc: float = 0.0
	for i: int in durations_ms.size():
		acc += float(durations_ms[i])
		if ms < acc:
			return i
	return -1


## Caminho do spritesheet de brilho para a raridade (UX V17: Relíquia usa latão/marfim, nunca vermelho).
static func glint_path_for(rarity: String) -> String:
	match rarity:
		"notavel":
			return FX_BRILHO_NOTAVEL
		"raro":
			return FX_BRILHO_RARO
	return FX_BRILHO


## AtlasTexture 16×16 do marcador de raridade V17 (notavel=0, raro=1, reliquia=2), ou null para simples.
static func rarity_marker_atlas(rarity: String) -> AtlasTexture:
	var idx: int = -1
	match rarity:
		"notavel":
			idx = 0
		"raro":
			idx = 1
		"reliquia":
			idx = 2
	if idx < 0:
		return null
	if _marker_cache.has(rarity):
		return _marker_cache[rarity] as AtlasTexture
	if not ResourceLoader.exists(FX_MARCADOR):
		return null
	var sheet: Texture2D = load(FX_MARCADOR) as Texture2D
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(idx * 16, 0, 16, 16)
	_marker_cache[rarity] = atlas
	return atlas


## Lê durações (ms) do JSON irmão de um spritesheet (formato paprika `frames[].duration` ou legado `durations_ms`).
static func sheet_durations(png_path: String, fallback: Array[int]) -> Array[int]:
	if _meta_cache.has(png_path):
		return _meta_cache[png_path] as Array[int]
	var jpath: String = png_path.trim_suffix(".png") + ".json"
	var out: Array[int] = fallback.duplicate()
	if FileAccess.file_exists(jpath):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(jpath))
		if parsed is Dictionary:
			var arr: Array[int] = []
			if parsed.get("frames") is Array:
				for f: Variant in parsed["frames"]:
					if f is Dictionary and f.has("duration"):
						arr.append(int(f["duration"]))
			elif parsed.get("durations_ms") is Array:
				for v: Variant in parsed["durations_ms"]:
					arr.append(int(v))
			if not arr.is_empty():
				out = arr
	_meta_cache[png_path] = out
	return out


## Dispara um efeito único de spritesheet horizontal (poeira de pouso ou estalo de coleta).
static func spawn_sheet_burst(
	parent: Node,
	png_path: String,
	at: Vector3,
	pixel_size: float,
	fallback_ms: Array[int],
	anchor_bottom: bool = false,
) -> Node3D:
	if parent == null or not ResourceLoader.exists(png_path):
		return null
	var tex: Texture2D = load(png_path) as Texture2D
	if tex == null:
		return null
	var durs: Array[int] = sheet_durations(png_path, fallback_ms)
	var burst := SheetBurst.new()
	burst.setup(tex, durs, pixel_size, anchor_bottom)
	burst.position = at
	parent.add_child(burst)
	return burst


## Dispara o voo magnético de coleta (fora de world.loot para não interferir na lógica).
static func spawn_pickup(
	world: Node,
	from_pos: Vector3,
	def: String,
	relic_id: String,
	collector_peer_id: int,
) -> PickupGhost:
	if world == null:
		return null
	var ghost := PickupGhost.new()
	ghost.setup(world, from_pos, def, relic_id, collector_peer_id)
	world.add_child(ghost)
	return ghost


## Reprodutor de uma tira horizontal de VFX com durações assimétricas por quadro.
class SheetBurst extends Sprite3D:
	var durations_ms: Array[int] = []
	var elapsed: float = 0.0

	func setup(tex: Texture2D, durs: Array[int], ps: float, anchor_bottom: bool) -> void:
		texture = tex
		durations_ms = durs.duplicate()
		hframes = maxi(1, durations_ms.size())
		frame = 0
		billboard = BaseMaterial3D.BILLBOARD_ENABLED
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		shaded = false
		pixel_size = ps
		if anchor_bottom:
			centered = false
			var fw: float = float(tex.get_width()) / float(hframes)
			offset = Vector2(-fw * 0.5, -4.0)

	func _process(delta: float) -> void:
		step(delta)

	func step(delta: float) -> void:
		elapsed += delta
		var idx: int = LootFx.frame_for_elapsed(elapsed, durations_ms)
		if idx < 0:
			queue_free()
			return
		frame = clampi(idx, 0, hframes - 1)


## Fantasma visual cliente-side de coleta: antecipa -> arco magnético -> estalo no coletor.
class PickupGhost extends Node3D:
	var _world: Node
	var _from: Vector3 = Vector3.ZERO
	var _last_target: Vector3 = Vector3.ZERO
	var _def: String = ""
	var _relic_id: String = ""
	var _collector_peer_id: int = 0
	var _icon: Sprite3D
	var _pixel_size: float = Iso.PIXEL_SIZE * 24.0 / 40.0
	var _t: float = 0.0
	var _burst_fired: bool = false
	var finished: bool = false

	func setup(world: Node, from_pos: Vector3, def: String, relic_id: String, collector_peer_id: int) -> void:
		_world = world
		_from = from_pos
		_last_target = from_pos + Vector3(0.0, LootFx.PICKUP_TARGET_Y_M, 0.0)
		_def = def
		_relic_id = relic_id
		_collector_peer_id = collector_peer_id
		position = from_pos

	func _ready() -> void:
		_build_icon()
		_update_target()
		step(0.0)

	func _build_icon() -> void:
		_icon = Sprite3D.new()
		_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_icon.shaded = false
		var icon_data: Dictionary = {"reliquia": _relic_id} if _relic_id != "" else {}
		_icon.texture = Items.icon(_def, icon_data)
		if _icon.texture == null and ResourceLoader.exists(Items.GROUND_FALLBACK_ICON):
			_icon.texture = load(Items.GROUND_FALLBACK_ICON) as Texture2D
		var tex_w: int = maxi(16, _icon.texture.get_width()) if _icon.texture else 40
		_pixel_size = Iso.PIXEL_SIZE * 24.0 / float(tex_w)
		_icon.pixel_size = _pixel_size
		_icon.centered = false
		_icon.offset = Vector2(-float(tex_w) * 0.5, 0.0)
		add_child(_icon)

	func _collector_node() -> Node3D:
		if _world and is_instance_valid(_world) and _world.has_method("get_player"):
			return _world.call("get_player", _collector_peer_id) as Node3D
		return null

	func _update_target() -> void:
		var collector: Node3D = _collector_node()
		if collector and is_instance_valid(collector):
			_last_target = collector.position + Vector3(0.0, LootFx.PICKUP_TARGET_Y_M, 0.0)

	func _process(delta: float) -> void:
		step(delta)

	func step(delta: float) -> void:
		if finished:
			return
		_t += delta
		_update_target()
		var st: Dictionary = LootFx.sample_pickup(_t)
		var u: float = float(st["fly_u"])
		var lift_m: float = float(st["arc_lift_m"])
		var cur: Vector3 = _from.lerp(_last_target, u)
		cur.y += lift_m
		position = Vector3(
			LootFx.snap_px(cur.x, _pixel_size),
			LootFx.snap_px(cur.y, _pixel_size),
			LootFx.snap_px(cur.z, _pixel_size),
		)
		if _icon:
			_icon.visible = bool(st["visible"])
			_icon.scale = Vector3(float(st["sx"]), float(st["sy"]), 1.0)
			_icon.rotation = Vector3.ZERO
		if bool(st["done"]) and not _burst_fired:
			_burst_fired = true
			var fx_path: String = LootFx.FX_COLETA_OURO if _def == Items.GOLD else LootFx.FX_COLETA
			if _world and is_instance_valid(_world):
				LootFx.spawn_sheet_burst(_world, fx_path, _last_target, _pixel_size, LootFx.COLETA_DUR_MS, false)
			var collector: Node3D = _collector_node()
			if collector and collector.get("anim") is SpriteMotion:
				(collector.get("anim") as SpriteMotion).pickup_pulse()
			if collector and collector.has_method("play_pickup_anim"):
				collector.call("play_pickup_anim")
			finished = true
			queue_free()
