class_name Weather
extends RefCounted
## Clima determinístico por zona (ADR-0005 decisão 2; cenario-e-mapa §3.7, §4.4): o
## estado sai de hash(janela, zona, SEMENTE), igual no servidor e em todo cliente, sem
## rede. Pesos, semente e efeitos em data/clima.json. O servidor aplica a regra por
## entidade (zona do tile dela); o cliente usa o mesmo cálculo só para desenhar e avisar.

const DATA: String = "res://data/clima.json"
const FNV_OFFSET: int = 2166136261
const FNV_PRIME: int = 16777619

static var _data: Dictionary = {}
## Clima fixo por --clima= (testes, capturas). "" = sorteado.
static var forced: StringName = &""
static var _forced_read: bool = false


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		_data = parsed if parsed is Dictionary else {}
	return _data


## FNV-1a de 32 bits sobre os inteiros (4 bytes cada, little-endian). Próprio, para não
## depender do hash() do motor entre versões.
static func fnv1a(values: Array) -> int:
	var h: int = FNV_OFFSET
	for v: Variant in values:
		var n: int = int(v)
		for b: int in 4:
			h = h ^ ((n >> (8 * b)) & 0xFF)
			h = (h * FNV_PRIME) & 0xFFFFFFFF
	return h


static func window_of(now: float) -> int:
	return floori(now / float(data()["janela_s"]))


## Próxima virada de janela (s) depois de `now`.
static func next_change(now: float) -> float:
	return float(window_of(now) + 1) * float(data()["janela_s"])


## Sorteio bruto da janela (sem teto).
static func raw_state(zone: int, window: int) -> StringName:
	var w: Array = data()["pesos"].get(str(zone), [])
	var states: Array = data()["estados"]
	if w.is_empty():
		return &"limpo"
	var r: float = float(fnv1a([window, zone, int(data()["semente"])]) % 1000) / 1000.0
	var acc: float = 0.0
	for i: int in states.size():
		acc += float(w[i])
		if acc > r:
			return StringName(states[i])
	return StringName(states[states.size() - 1])


## Estado da zona na janela, com o teto de repetição pelo sorteio bruto.
static func state_in_window(zone: int, window: int) -> StringName:
	var s: StringName = raw_state(zone, window)
	if String(s) in data()["com_teto"]:
		var n: int = int(data()["max_janelas_seguidas"])
		var all_same: bool = true
		for k: int in range(1, n + 1):
			if raw_state(zone, window - k) != s:
				all_same = false
				break
		if all_same:
			return &"nublado"
	return s


## Estado agora numa zona (respeita --clima=).
static func state_at(zone: int, now: float) -> StringName:
	if not _forced_read:
		_forced_read = true
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--clima="):
				forced = StringName(arg.get_slice("=", 1))
	if forced != &"":
		return forced
	return state_in_window(zone, window_of(now))


## Estado no tile de uma posição de mundo.
static func state_at_pos(pos: Vector3, now: float) -> StringName:
	return state_at(WorldLayout.zone(floori(pos.x), floori(pos.z)), now)


## Tiles debaixo de lona de acampamento (construcoes §3.6, V12): abrigo da garoa e da chuva.
## Tile -> quantas lonas o cobrem. Servidor e cliente registram quando a lona nasce e some.
static var _shelters: Dictionary = {}


static func shelter(t: Vector2i) -> void:
	_shelters[t] = int(_shelters.get(t, 0)) + 1


static func unshelter(t: Vector2i) -> void:
	var n: int = int(_shelters.get(t, 0)) - 1
	if n <= 0:
		_shelters.erase(t)
	else:
		_shelters[t] = n


## Quem está em `pos` está debaixo de lona?
static func sheltered(pos: Vector3) -> bool:
	return _shelters.has(Vector2i(floori(pos.x), floori(pos.z)))


## Estado do clima como quem está em `pos` sente: debaixo de lona, garoa e chuva não pegam.
static func felt_state(pos: Vector3, now: float) -> StringName:
	var s: StringName = state_at_pos(pos, now)
	if (s == &"garoa" or s == &"chuva") and sheltered(pos):
		return &"limpo"
	return s


## Fator de percepção do clima (habilidades §3.8) para quem está em `pos`; zona segura e
## estados sem efeito = 1.
static func perception_factor(pos: Vector3, now: float = -1.0) -> float:
	var zone: int = WorldLayout.zone(floori(pos.x), floori(pos.z))
	for safe: Variant in data()["zonas_sem_efeito"]:  # JSON traz número como float
		if int(safe) == zone:
			return 1.0
	var s: StringName = felt_state(pos, now if now >= 0.0 else WorldClock.now())
	return float(data()["percepcao"].get(String(s), 1.0))


## Efeito do clima no recurso de quem está em `pos` (habilidades §3.8; classes F1b/F3b):
## {estamina, mana_calma, calm_delay}. Vila e estados sem efeito: vazio.
static func resource_factors(pos: Vector3, now: float = -1.0) -> Dictionary:
	var zone: int = WorldLayout.zone(floori(pos.x), floori(pos.z))
	for safe: Variant in data()["zonas_sem_efeito"]:
		if int(safe) == zone:
			return {}
	var s: StringName = felt_state(pos, now if now >= 0.0 else WorldClock.now())
	return data().get("recurso", {}).get(String(s), {})


## Efeito do clima no combate (habilidades §3.8, F6) num eixo (`alcance_projetil`,
## `velocidade_projetil`, `brasa`, `circuito_efeito`) para quem está em `pos`; 1 sem efeito.
## Vale igual para jogador e inimigo (regra 1). Quem chama lê no início da ação (regra 5).
static func combat_factor(pos: Vector3, axis: String, now: float = -1.0) -> float:
	var zone: int = WorldLayout.zone(floori(pos.x), floori(pos.z))
	for safe: Variant in data()["zonas_sem_efeito"]:
		if int(safe) == zone:
			return 1.0
	var s: StringName = felt_state(pos, now if now >= 0.0 else WorldClock.now())
	return float(data().get("combate", {}).get(String(s), {}).get(axis, 1.0))


## Cliente: nome e barra de vida de quem está em `target` aparecem para quem está em
## `viewer`? Sob neblina, só até 8 m (§3.8).
static func names_visible(viewer: Vector3, target: Vector3, now: float = -1.0) -> bool:
	var zone: int = WorldLayout.zone(floori(viewer.x), floori(viewer.z))
	for safe: Variant in data()["zonas_sem_efeito"]:
		if int(safe) == zone:
			return true
	var s: StringName = state_at(zone, now if now >= 0.0 else WorldClock.now())
	var r: float = float(data().get("nomes_raio_m", {}).get(String(s), -1.0))
	return r < 0.0 or Vector2(target.x - viewer.x, target.z - viewer.z).length() <= r


## Cliente (HUD, §3.8 regra 4): clima de quem está em `pos`, a linha de efeito e o aviso de
## troca (cenário: 60 s antes). {estado, texto, proximo, em_s} (proximo "" sem aviso).
static func hud_line(pos: Vector3, now: float = -1.0) -> Dictionary:
	var t: float = now if now >= 0.0 else WorldClock.now()
	var zone: int = WorldLayout.zone(floori(pos.x), floori(pos.z))
	var s: StringName = state_at(zone, t)
	var out: Dictionary = {"estado": String(s), "texto": String(data().get("textos", {}).get(String(s), "")),
		"proximo": "", "em_s": 0}
	var left: float = next_change(t) - t
	if forced == &"" and left <= float(data().get("aviso_s", 60)):
		var nxt: StringName = state_in_window(zone, window_of(t) + 1)
		if nxt != s:
			out["proximo"] = String(nxt)
			out["em_s"] = ceili(left)
	return out


## Fatores de recurso com a proteção de item `p` (itens F4.6): o que é multiplicador perde
## (1 − p) da penalidade; o aditivo (calm_delay) é multiplicado por (1 − p).
static func protected_resource(factors: Dictionary, p: float) -> Dictionary:
	if p <= 0.0 or factors.is_empty():
		return factors
	var out: Dictionary = {}
	for k: String in factors:
		out[k] = float(factors[k]) * (1.0 - p) if k == "calm_delay" else Items.protected_factor(float(factors[k]), p)
	return out

