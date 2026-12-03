# Adoption Plan

> **Generated**: 2026-12-03
> **Project phase**: Production (inferida: 133 arquivos em `src/`; sem `project.stage`)
> **Engine**: Godot 4.7 (GDScript, Forward+, Jolt)
> **Template version**: v1.0+ (framework 1.3.0)
> **Workflow tier**: `minimal` · **Review mode**: `solo` (via `modes.rigor`)

Work through these steps in order. Check off each item as you complete it.
Re-run `/adopt` anytime to check remaining gaps.

## Escopo da auditoria

No tier `minimal` o registro de design é `design/game-brief.md`; GDDs, ADRs e
UX specs não são esperados. Por isso estas categorias **não foram auditadas**
(NOT ASSESSED, não "aprovadas"):

- Formato de GDDs, ADRs, `systems-index.md` e stories (0 nos caminhos padrão).
- Infraestrutura: `tr-registry.yaml`, control manifest, `sprint-status.yaml`,
  stage file e matriz de rastreabilidade.
- Os 3 ADRs em `docs/adr/0001-*.md`..`0003-*.md` estão fora do caminho padrão
  `docs/architecture/adr-NNNN-*.md`; nenhuma skill do pipeline os lê.

Auditado em todos os tiers: referência da engine (presente), config do projeto
e migração v1.0 (não se aplica: `project.yaml` existe).

---

## Step 1: Fix Blocking Gaps

Nenhum gap BLOCKING.

---

## Step 2: Fix High-Priority Gaps

### 2.1 `design/game-brief.md` não existe

**Problema**: no tier mínimo o brief é o documento de design inteiro, e
`/prototype`, `/cut` e `/create-stories` leem dele. O design real do projeto
está em documentos que o pipeline não lê:
`docs/design/sistemas-de-personagem.md` (decisões D1–D20),
`docs/design/regiao-inicial.md` e `docs/arte/GUIA_DE_ESTILO.md`.

**Correção**: `/reverse-document` para gerar o brief a partir do código e desses
documentos, seguindo `.claude/docs/templates/game-brief.md` (seis campos
obrigatórios: Pitch, Core loop, Goal & fail state, Features, Out of scope,
Build order). Os documentos existentes não são reescritos; o brief aponta para eles.

**Tempo**: 30 min

- [ ] `design/game-brief.md` criado com os seis campos obrigatórios preenchidos

---

## Step 3: Bootstrap Infrastructure

Not on the minimal path — the brief's build order is the plan.
Next: `/create-stories` (or `/dev-story` once stories exist).

---

## Step 4: Medium-Priority Gaps

### 4.1 Orçamento de performance incompleto

**Problema**: não há bloco `performance.*` no `project.yaml`, e no fallback
`.claude/docs/technical-preferences.md` só Target Framerate (60 fps) e Frame
Budget (16.6 ms) estão definidos; Draw Calls e Memory Ceiling estão
`[TO BE CONFIGURED]`. `/perf-profile` não tem contra o que medir esses dois.

**Correção**: `/project-settings performance.draw_calls=<N>` e
`/project-settings performance.memory_ceiling=<valor>` (valores a decidir).

**Tempo**: 5 min

- [ ] Draw Calls definido
- [ ] Memory Ceiling definido

---

## Step 5: Optional Improvements

- [ ] Registrar a versão do Godot instalada no editor local em
  `docs/engine-reference/godot/VERSION.md` (campo "Installed at pin time" está
  NOT DETERMINED; o CI fixa 4.7.2). 5 min.

---

## What to Expect from Existing Stories

Não há stories em `production/epics/`. Quando forem criadas por
`/create-stories`, já sairão no formato do template.

---

## Re-run

Run `/adopt` again after completing Step 2 to verify all blocking and high gaps
are resolved. The new run will reflect the current state of the project.
