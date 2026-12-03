# Story 000: Spike de rede no Godot 4.7.2 (etapa 0 do ADR-0004) + captura "antes"

> **Epic**: Combate em fases e impacto
> **Status**: Ready
> **Layer**: Core
> **Type**: Integration
> **Estimate**: S
> **Slice**: 1 — "o golpe que pesa", passo S1-00
> **Manifest Version**: N/A (não existe `docs/architecture/control-manifest.md`)
> **Last Updated**: —

## Context

**GDD**: `design/gdd/habilidades-e-efeitos.md` (§3.3, §5 Latência)
**Requirement**: `TR-combate-???` (TR registry vazio; requisito = verificação exigida pelo ADR-0004, "Compatibilidade com o motor")

**ADR Governing Implementation**: ADR-0004: Ação em fases e confirmação de acerto (Proposto) — esta story é a **pré-condição para aceitá-lo**, por isso não fica bloqueada por ele.
**ADR Decision Summary**: fases em ticks do servidor, ação corrente num campo replicado `action`, acerto entregue por RPC confirmado (`CombatFeed`, canal 1) só a quem vê atacante ou alvo.
**ADR Version**: 2026-12-03

**Engine**: Godot 4.7 (CI 4.7.2) | **Risk**: HIGH
**Engine Notes**: nenhuma API pós-corte; o risco é comportamento de rede 4.5–4.7 que o modelo não conhece. Ver `docs/engine-reference/godot/modules/networking.md`.

---

## Acceptance Criteria

- [ ] (1) Um RPC servidor → cliente para um nó que o peer não tem (fora do `Interest`) só gera erro de log; a conexão ENet continua de pé e o RPC seguinte chega.
- [ ] (2) `@rpc("authority", "call_remote", "reliable", 1)` usa o canal 1 num `ENetMultiplayerPeer` criado com os mesmos parâmetros de `src/autoload/network.gd` (canais suficientes); se não, registrar o fallback do ADR (canal padrão confiável).
- [ ] (3) No servidor, `ENetMultiplayerPeer.get_peer(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)` devolve RTT em ms coerente com a latência simulada.
- [ ] (4) Ordem entre mudança `ON_CHANGE` de `MultiplayerSynchronizer` e RPC enviados no mesmo tick medida e registrada (esperado: sem garantia; o ADR não depende dela).
- [ ] O spike roda headless em 4.7.2, em `prototypes/`, fora do code root; nada de `src/` muda.
- [ ] Resultado das 4 verificações registrado em `production/qa/evidence/spike-adr0004-rede-472.md` e resumido para o dono decidir aceitar o ADR-0004.
- [ ] **Captura "antes"** do Vagante contra o lobo (vídeo/GIF + 1 screenshot) retida em `production/qa/evidence/slice1-antes-vagante-lobo.*`, feita antes de qualquer story do slice mudar código (base da comparação de habilidades §8 experiencial 1).

---

## Implementation Notes

- Projeto descartável: um servidor e dois clientes headless no mesmo processo ou em processos; latência por `tools/net_smoke.sh` ou atraso simulado.
- Não promover nada do spike para `src/`; o código real nasce na story-001.

## Out of Scope

- Toda implementação do ADR (stories 001–006).

## Files

- `prototypes/spike-adr0004-rede/` (novo, descartável)
- `production/qa/evidence/spike-adr0004-rede-472.md`
- `production/qa/evidence/slice1-antes-vagante-lobo.*`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

## Test Evidence

**Story Type**: Integration
**Required evidence**: registro do spike (documento acima) com saída dos 4 testes; captura "antes" retida.
**Status**: [ ] Not yet created

## Dependencies

- Depends on: None
- Unlocks: aceitação do ADR-0004 → `production/epics/combate-fases-e-impacto/story-001-base-pura-ticks-runner-formulas.md`
