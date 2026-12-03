class_name Password
extends RefCounted
## Hash de senha com PBKDF2-HMAC-SHA256 (RFC 8018), só no servidor.
##
## O custo é alto de propósito; chame fora da thread principal (ver Session).

## Recomendação OWASP (2023) para PBKDF2-HMAC-SHA256.
const DEFAULT_ITERATIONS: int = 600_000
const SALT_BYTES: int = 16
const HASH_BYTES: int = 32  ## um bloco do SHA-256


static func new_salt() -> PackedByteArray:
	return Crypto.new().generate_random_bytes(SALT_BYTES)


## PBKDF2 com um único bloco de saída (32 bytes).
static func pbkdf2(password: String, salt: PackedByteArray, iterations: int) -> PackedByteArray:
	var crypto := Crypto.new()
	var key: PackedByteArray = password.to_utf8_buffer()
	var block := salt.duplicate()
	block.append_array(PackedByteArray([0, 0, 0, 1]))
	var u: PackedByteArray = crypto.hmac_digest(HashingContext.HASH_SHA256, key, block)
	# Acumula o XOR em 4 inteiros de 64 bits: bem mais rápido que byte a byte.
	var acc: Array[int] = [u.decode_s64(0), u.decode_s64(8), u.decode_s64(16), u.decode_s64(24)]
	for i: int in iterations - 1:
		u = crypto.hmac_digest(HashingContext.HASH_SHA256, key, u)
		acc[0] ^= u.decode_s64(0)
		acc[1] ^= u.decode_s64(8)
		acc[2] ^= u.decode_s64(16)
		acc[3] ^= u.decode_s64(24)
	var out := PackedByteArray()
	out.resize(HASH_BYTES)
	for j: int in 4:
		out.encode_s64(j * 8, acc[j])
	return out


## Comparação em tempo constante (não vaza onde o hash difere).
static func constant_time_equal(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return false
	var diff: int = 0
	for i: int in a.size():
		diff |= a[i] ^ b[i]
	return diff == 0
