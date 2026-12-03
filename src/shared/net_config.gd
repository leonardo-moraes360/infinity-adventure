class_name NetConfig
extends RefCounted
## Constantes de rede compartilhadas entre cliente e servidor.

const DEFAULT_PORT: int = 7777
const DEFAULT_ADDRESS: String = "127.0.0.1"
const MAX_CLIENTS: int = 64
## Taxa da simulação do servidor (ADR-0004 decisão 1). Igual a
## physics/common/physics_ticks_per_second no project.godot: mudar um exige mudar o outro.
const TICK_HZ: int = 60
