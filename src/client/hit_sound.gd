class_name HitSound
extends RefCounted
## Som do acerto confirmado (som.md §3.5, §4; story som/003): id pelo material do alvo,
## volume e altura pelo peso do golpe, camada grave em golpe pesado ou Brecha/Trinca e
## `abate_confirma` só para quem deu o golpe final. Só toca com hit_confirmed.

## Peso a partir do qual entra a camada grave (som §4).
const GRAVE_WEIGHT: float = 0.25
const VOL_MIN_DB: float = -6.0
const VOL_GAIN_DB: float = 6.0
const PITCH_DROP: float = 0.08


## Id de contato por material.
static func id_for(material: int) -> StringName:
	match material:
		HitEvent.Mat.PELO:
			return &"acerto_pelo"
		HitEvent.Mat.CARNE:
			return &"acerto_carne"
	return &"ataque_acerto"


## Peso do golpe: dano / vida máxima do alvo, em [0, 1].
static func weight(damage: float, max_hp: float) -> float:
	return clampf(damage / maxf(max_hp, 1.0), 0.0, 1.0) if max_hp > 0.0 else 0.0


## {vol_db, pitch, grave} do contato (som §4). Ex.: 30 em 120 → -4,5 dB, grave, -0,02.
static func shape(damage: float, max_hp: float, strong: bool) -> Dictionary:
	var w: float = weight(damage, max_hp)
	return {"vol_db": VOL_MIN_DB + VOL_GAIN_DB * w, "pitch": -PITCH_DROP * w,
		"grave": w >= GRAVE_WEIGHT or strong}


## Plano do que tocar para um evento: lista de [id, vol_db, pitch, prioridade, outros].
## `local_player`: o personagem deste cliente (ou null).
static func plan(evt: Dictionary, max_hp: float, local_player: Node) -> Array:
	var out: Array = []
	var flags: int = int(evt.get("flags", 0))
	if int(evt.get("kind", 0)) == HitEvent.Kind.INIMIGO or flags & HitEvent.FLAG_ESQUIVOU:
		return out  # mordida no jogador: o dano dele toca pelo próprio personagem
	var attacker: Node = evt.get("attacker_node")
	var mine: bool = local_player != null and attacker == local_player
	var prio: int = 1 if mine else 3
	var strong: bool = flags & (HitEvent.FLAG_BRECHA | HitEvent.FLAG_TRINCA) != 0
	var sh: Dictionary = shape(float(evt.get("damage", 0)), max_hp, strong)
	out.append([id_for(int(evt.get("material", HitEvent.Mat.CARNE))), sh["vol_db"], sh["pitch"], prio, not mine])
	if sh["grave"]:
		out.append([&"acerto_grave", sh["vol_db"], sh["pitch"], prio, not mine])
	if flags & HitEvent.FLAG_ABATE and mine:
		out.append([&"abate_confirma", 0.0, 0.0, 1, false])
	return out


## Toca o plano na posição do evento.
static func play(evt: Dictionary, max_hp: float, local_player: Node) -> void:
	for p: Array in plan(evt, max_hp, local_player):
		Sfx.play(p[0], evt["pos"], p[1], {"pitch": p[2], "priority": p[3], "others": p[4]})
