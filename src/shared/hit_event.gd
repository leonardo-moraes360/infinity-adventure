class_name HitEvent
extends RefCounted
## Evento de acerto confirmado pelo servidor (ADR-0004 decisão 4). Um por dano aplicado;
## empacotado em bytes para o lote do CombatFeed (canal 1).
##
## Campos do Dictionary:
##   tick (int), attacker / target ({name: String, root: int}), action_seq (int),
##   damage (int), kind (Kind), material (Mat), pos (Vector3, m),
##   knockback (Vector2, m no chão), hitstop_ms (int 0–255), flags (bits Flag).

enum Kind { BASICO, FECHO, SKILL, PROJETIL, AREA, INIMIGO, DANO_NO_TEMPO }
enum Mat { PELO, CARNE, PLACA, ESPIRITO }

const FLAG_BRECHA: int = 1
const FLAG_TRINCA: int = 2
const FLAG_ABATE: int = 4
const FLAG_RESISTE: int = 8
const FLAG_PAREDE: int = 16
const FLAG_ESQUIVOU: int = 32


## Bytes de um evento. `pos` vai em int32 cm (int16 só cobre ±327 m e o mapa é maior);
## `knockback` em int16 cm.
static func pack(evt: Dictionary) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_32(int(evt.get("tick", 0)))
	_put_id(b, evt.get("attacker", {}))
	_put_id(b, evt.get("target", {}))
	b.put_32(int(evt.get("action_seq", 0)))
	b.put_32(int(evt.get("damage", 0)))
	b.put_u8(int(evt.get("kind", Kind.BASICO)))
	b.put_u8(int(evt.get("material", Mat.CARNE)))
	var pos: Vector3 = evt.get("pos", Vector3.ZERO)
	b.put_32(roundi(pos.x * 100.0))
	b.put_32(roundi(pos.y * 100.0))
	b.put_32(roundi(pos.z * 100.0))
	var kb: Vector2 = evt.get("knockback", Vector2.ZERO)
	b.put_16(clampi(roundi(kb.x * 100.0), -32768, 32767))
	b.put_16(clampi(roundi(kb.y * 100.0), -32768, 32767))
	b.put_u8(clampi(int(evt.get("hitstop_ms", 0)), 0, 255))
	b.put_u16(int(evt.get("flags", 0)))
	return b.data_array


static func unpack(bytes: PackedByteArray) -> Dictionary:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var evt: Dictionary = {}
	evt["tick"] = b.get_32()
	evt["attacker"] = _get_id(b)
	evt["target"] = _get_id(b)
	evt["action_seq"] = b.get_32()
	evt["damage"] = b.get_32()
	evt["kind"] = b.get_u8()
	evt["material"] = b.get_u8()
	evt["pos"] = Vector3(b.get_32() / 100.0, b.get_32() / 100.0, b.get_32() / 100.0)
	evt["knockback"] = Vector2(b.get_16() / 100.0, b.get_16() / 100.0)
	evt["hitstop_ms"] = b.get_u8()
	evt["flags"] = b.get_u16()
	return evt


## Vários eventos num só bloco: [n (u16), (tamanho u16, bytes)...].
static func pack_batch(evts: Array) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u16(evts.size())
	for e: Dictionary in evts:
		var one: PackedByteArray = pack(e)
		b.put_u16(one.size())
		b.put_data(one)
	return b.data_array


static func unpack_batch(bytes: PackedByteArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var n: int = b.get_u16()
	for i: int in n:
		var size: int = b.get_u16()
		out.append(unpack(b.get_data(size)[1]))
	return out


static func _put_id(b: StreamPeerBuffer, id: Dictionary) -> void:
	b.put_u8(int(id.get("root", 0)))
	var name: PackedByteArray = String(id.get("name", "")).to_utf8_buffer()
	b.put_u8(mini(name.size(), 255))
	b.put_data(name.slice(0, 255))


static func _get_id(b: StreamPeerBuffer) -> Dictionary:
	var root: int = b.get_u8()
	var size: int = b.get_u8()
	return {"root": root, "name": (b.get_data(size)[1] as PackedByteArray).get_string_from_utf8()}
