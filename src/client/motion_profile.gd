class_name MotionProfile
extends Resource
## Knobs da animação no motor por classe/espécie (personagens-e-animacao.md §7). Padrões
## do GDD; perfis por tipo em for_kind(). Faixas seguras no GDD.

@export var breath_px: float = 2.0
@export var breath_period: float = 3.4
@export var idle_speed_jitter: float = 0.08
## Faixas de squash/stretch (sustentada, ação, pico).
@export var squash_max: Vector3 = Vector3(0.03, 0.08, 0.15)
@export var stretch_max: Vector3 = Vector3(0.03, 0.08, 0.10)
@export var volume_comp_min: float = 0.93
@export var volume_comp_max: float = 1.08
@export var env_omega: float = 22.0
@export var env_zeta: float = 0.4
@export var step_squash: float = 0.03
@export var hit_recoil_px: Vector3 = Vector3(3, 4, 6)
@export var hit_shake_px: Vector2 = Vector2(1, 2)
@export var hit_shake_hz: float = 30.0
@export var flash_ms: float = 90.0
@export var flash_color: Color = Color("#fff1d6")
@export var death_toss_px: float = 6.0
@export var death_hold_ms: float = 400.0
@export var death_dissolve_ms: float = 500.0
@export var walk_speed_scale_min: float = 0.6
@export var walk_speed_scale_max: float = 1.6
## Avanço do golpe (m) e antecipação dos elos sem preparo (s, ≤ 0,04).
@export var lunge_m: float = 0.2
@export var quick_anticipation_s: float = 0.03
@export var strike_in_s: float = 0.04
## Corpo abaixo do pescoço em px de arte (para converter px em fração de escala).
@export var body_px: float = 60.0


## Perfil padrão de um tipo de entidade ("jogador", "lobo", "animal", "aldeao").
static func for_kind(kind: String) -> MotionProfile:
	var p := MotionProfile.new()
	match kind:
		"lobo":
			p.breath_period = 2.2
			p.body_px = 28.0
		"animal":
			p.breath_period = 2.6
			p.body_px = 24.0
	return p
