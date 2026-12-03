# Design review leve — 2026-12-03

> Revisão manual (sem rodar `/design-review`) dos 15 documentos de design: 14 GDDs em
> `design/gdd/` mais `design/ux/interface-e-componentes.md`. Ficaram fora
> `revisao-cruzada-rodada1.md` e `systems-index.md`.
> Critério: `.claude/rules/design-docs.md`. `modes.workflow` não está fixado em `project.yaml`;
> todos os documentos têm as 8 seções, então o nível de exigência não muda o resultado.
> Revisor: qa-lead. Edições autorizadas pelo dono do projeto.

## 1. Tabela por GDD

| GDD | Seções | Fórmulas | Deps | Knobs | Critérios | Nota |
|---|---|---|---|---|---|---|
| bestiario-e-ecologia | OK | OK | OK* | AJUSTAR | OK | A linha de clima nos knobs tem 5 valores padrão e só 3 faixas. |
| cenario-e-mapa | OK | AJUSTAR | OK* | AJUSTAR | OK | 4.1–4.3 e 4.5 não têm exemplo; `X1` e `GAMA` não têm faixa; a coluna "Onde" não diz o que afeta. |
| classes | OK | OK | OK* | OK | OK | Sólido; `calm_delay` e "cadência por arma" estão sem o "por quê". |
| construcoes | OK | OK | OK* | OK | OK | Os custos de 4.4 ainda esperam a adoção da tábua proposta por ofícios. |
| economia | OK | OK | OK | OK | OK | Referência do conjunto. |
| habilidades-e-efeitos | OK | AJUSTAR | OK* | AJUSTAR | AJUSTAR | `k_brasa` na chuva = 0,5 fica fora de [0,8; 1,2] (F6 e critério); neblina × lobo conflita com o bestiário. |
| historia-e-progressao | OK | AJUSTAR | OK* | AJUSTAR | OK | Fórmulas sem tabela de variáveis e faixas; knobs sem a coluna "afeta". |
| itens | OK | OK | OK | OK | OK | A regra de "grupo diverge na rendição" conflita com o bestiário (ver 3.2). |
| missoes | OK | OK | OK* | OK | OK | Rendição simultânea: "primeiro processado" conflita com o bestiário. |
| npcs | OK | AJUSTAR | OK* | AJUSTAR | OK | O exemplo dá desconto na Ilsa (economia: fixo por D22); a faixa do desconto, 0–20%, vai contra os 0–15% da economia. |
| oficios-e-producao | OK | OK | OK | OK | AJUSTAR | O critério 13 ("exatamente 3×") não fecha com o `floor` por lote numa venda unitária. |
| personagens-e-animacao | OK | OK | OK* | AJUSTAR | OK | Knobs sem a coluna "afeta"; `walk_speed_scale` e `flash` sem faixa. |
| pets | OK | OK | OK* | OK | OK | Reciprocidades pendentes resolvidas nesta passada. |
| som | OK | AJUSTAR | OK* | AJUSTAR | OK | Fórmulas provisórias sem faixa nem exemplo; os knobs de antes da rodada 2 não têm faixa segura. |
| ux/interface-e-componentes | OK | AJUSTAR | OK* | AJUSTAR | OK | F1–F9 sem exemplos e fora de ordem (F8 e F9 antes de F5); knobs em prosa, sem padrão nem faixa. |

\* OK depois das correções desta revisão (seção 2). Uma checagem por script de todas as citações
cruzadas na seção 6 não acha mais nenhuma dependência sem volta.

## 2. Corrigido nesta revisão

**Dependências bidirecionais (linhas acrescentadas na seção 6):**
- `missoes.md` ← bestiário, cenário, economia, itens, ofícios, pets.
- `npcs.md` ← bestiário, classes, economia, itens, ofícios, personagens.
- `classes.md` ← economia, itens, personagens.
- `bestiario-e-ecologia.md` ← classes, economia, história, itens, ofícios, pets ("o pet conta como sem Graça para os autômatos").
- `construcoes.md` ← economia, itens, ofícios.
- `historia-e-progressao.md` ← cenário, economia.
- `habilidades-e-efeitos.md` ← construções, itens, pets.
- `cenario-e-mapa.md` ← itens, ofícios, pets.
- `personagens-e-animacao.md` ← itens, pets, som; e uma linha **Pet** em §3.4.
- `som.md` ← ofícios, pets (§6, e §3.5 cita `pets.md` §3.2 para os ids).
- `ux/interface-e-componentes.md` ← classes, economia, habilidades, história, ofícios, pets.
- `pets.md`: linha `economia.md` na tabela; a coluna "Reciprocidade pendente" foi atualizada para bestiário, personagens e som.

**Pequenas correções de texto:**
- `som.md` §4 e critério 17: o aviso de clima passa de 30 s para `T_AVISO` de `cenario-e-mapa.md` (60 s), que é o dono do valor e que o próprio knob de som já citava.
- `missoes.md` §7: τ aponta para `economia.md` §7 (antes, `itens.md` §7).
- `oficios-e-producao.md`: tirado o "(em escrita)" de economia; o critério 13 aponta para a venda por lote de `economia.md` §4.2.
- `itens.md` §3.8: "futuro `oficios.md`" passa a `oficios-e-producao.md` §4.8.
- `bestiario-e-ecologia.md` §3.10: "GDD de alquimia" passa a `oficios-e-producao.md` §3.4–3.5.
- `construcoes.md` §4.4: "quando houver o GDD de ofícios" passa a citar `oficios-e-producao.md` §3.4, com a adoção marcada como pendente.

## 3. Ficou para depois (precisa de decisão do dono do sistema)

### 3.1 Conflitos de valor entre GDDs
1. **Neblina × lobo.** `habilidades-e-efeitos.md` (exemplo de F6 e critério: percepção do lobo ×0,75) conflita com `bestiario-e-ecologia.md` §4 e critério 13 (visual ×0,7; faro ×1,0, então o lobo fica em 100%) e com `pets.md` critério 15 (pet lobo 100%). Dono: bestiário (percepção de mob); habilidades deve citar e não repetir.
2. **Em brasa sob chuva.** `habilidades-e-efeitos.md` F5 usa `k_brasa` = 0,5 (1,5 s), mas F6 e o critério dizem que todo multiplicador de clima fica em [0,8; 1,2]. Falta escolher: abrir exceção explícita para `k_brasa` ou subir o valor para 0,8.
3. **Desconto de reputação.** O exemplo de `npcs.md` §4 dá 10% sobre o tratamento da Ilsa, mas `economia.md` diz que a Ilsa é fixa por D22 e que o desconto vale só na compra. A faixa do knob de npcs (0–20%) também diverge da de economia (0–15% no topo). Dono: economia.
4. **Escolha simultânea na rendição.** O bestiário diz que vale quem deu o último golpe (e que cair ou desconectar conta como poupar); `missoes.md` diz que vale o primeiro processado; `itens.md` fala na primeira escolha registrada. Dono: bestiário; missões e itens devem citá-lo.

### 3.2 Lacunas de forma (regra de design-docs)
5. **Fórmulas sem exemplo ou faixa:** `cenario-e-mapa.md` 4.1–4.3 e 4.5; `som.md` §4 (quase todas); `ux` F1–F9 (sem nenhum exemplo; reordenar F5–F9); `historia-e-progressao.md` (sem tabela de variáveis).
6. **Knobs sem faixa segura ou sem "o que afeta":** cenário (`X1`, `GAMA`, coluna "Onde"); som (a lista em prosa de antes da rodada 2); ux (tudo em prosa); personagens (`walk_speed_scale`, `flash`, sem coluna de efeito); habilidades e história (sem coluna de efeito); bestiário (linha de clima, 5 padrões × 3 faixas); itens (pesos de raridade, só a faixa da Relíquia).
7. **Critério não verificável como escrito:** o critério 13 de `oficios-e-producao.md` ("3× exatamente") depende dos V da barra e da sucata e do `floor` por lote; reescrever com um lote cujo total seja múltiplo exato (ex.: N barras contra 3N sucatas) depois de confirmar os V.

### 3.2a Fechado em 2026-12-03

Status de todos os GDDs: `aprovado em visão (2026-12-03), números provisórios`.

**Decisões do dono (lote 3):**
- **V32** troca direta entre dois jogadores, sem leilão: regras em `economia.md` §3.8 (só na área segura da Vila, ≤ 5 m, confirmação dupla, atômica, alerta de troca desigual > 300); `itens.md`: sem item vinculado, livros de skill negociáveis (D14), só itens de missão ficam de fora; `game-brief.md` Out of scope agora corta só o leilão; `systems-index.md` sistema 33.
- **V33** evolução custa **300** de ouro no Mestre de Classes (faixa 200–500; `economia.md` §4.8: B_15 ≈ 1 050 → 750 de reserva); `classes.md` §3.5 cita.
- **V34/V35** (`pets.md`): pet se esconde atrás do dono diante de autômatos; pet solto some na mata.
- **V36/V37** (`oficios-e-producao.md`): fisgada opcional, errar não perde o peixe; ramo do 50 definitivo.

**Itens do §3 fechados (decisão técnica do systems-designer):**
1. Neblina × lobo: percepção ×0,75 para todo mob e pet, sem exceção de faro ou autômato; dono `habilidades-e-efeitos.md` §3.8/F6; bestiário (tabela, §4, knob, critério 13) e pets (Faro, §3, critério 15) citam. Piso do teto de clima baixado para ×0,75; multiplicadores ecológicos do bestiário (alarme, abrigo) ficam fora do teto de combate.
2. Em brasa: a chuva não mexe mais no Em brasa (`k_brasa` = 1,0; só garoa 0,75, dentro da faixa); F5 e critério refeitos.
3. Desconto de reputação: só na compra da loja do Otávio; conserto (D16) e Ilsa (D22) fixos; faixa 0–15% (`economia.md` dono); `npcs.md` §3/§4/§7 alinhado.
4. Rendição simultânea: dono bestiário; a caixa aparece para quem causou dano e vale a primeira confirmação processada; missões e itens citam.
7. Critério 13 de ofícios reescrito com lotes N barras × 3N sucatas (3, 12, 30 de ouro).

5. Fórmulas com exemplo e faixa: `cenario-e-mapa.md` 4.1–4.3 e 4.5; `som.md` §4 (todas); `ux` F1–F9 (exemplos; F5–F9 reordenados); `historia-e-progressao.md` §4 (tabela de variáveis e exemplos).
6. Knobs com faixa segura e coluna "Afeta": cenário (`X1`, `GAMA`, coluna nova); som (lista em prosa virou tabela); ux (tabela); personagens (`walk_speed_scale`, `flash`, coluna nova); história (coluna nova). Números e regras existentes não mudaram; as faixas novas são provisórias.

**Ainda aberto do item 6:** habilidades (coluna de efeito), bestiário (linha de clima) e itens (pesos de raridade), que estão fora desta passada.

### 3.3 Propostas pendentes de adoção
8. **Proposta de ofícios para construções:** `construcoes.md` 4.3 adotar `f_dif` e a curva de ofícios, e 4.4 adotar os custos com tábua (ofícios §3.4).
9. **Ids de som do pet:** os ids `pet_<espécie>_*` ainda precisam ser criados no manifesto (`som.md` §3.4, pedido de `pets.md`).
10. **Reciprocidades de decisões D (`pets.md` §6):** anotar o coletor delegado em D3 e o ponteiro em D25. Isso fica em `docs/design/sistemas-de-personagem.md`, fora do escopo desta revisão.
