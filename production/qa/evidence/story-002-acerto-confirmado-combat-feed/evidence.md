# Evidência — combate/002 acerto confirmado

- Testes: `tests/test_combat_feed.gd` (destinatários, lote por tick, entidade ausente), `tests/test_combat_resolver.gd` (um evento por dano em jogo; invulnerável não gera), `tests/test_interest.gd::test_indice_reverso_quem_ve`. Suíte: 255 passaram, 0 falharam (4.7.2 headless).
- Regressão: nenhum valor de teste de skill/classe mudou.
- Em jogo: `01-numero-confirmado.png` — Vagante contra lobo (listen server, banco descartável). Os números (amarelo no lobo, vermelho no jogador) agora vêm do `hit_confirmed`, não da diferença de vida.
