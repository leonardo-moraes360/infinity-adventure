# Evidência: fauna definitiva (corvo, coruja, raposa) em pseudo pixel art

Data: 2026-12-04. Godot 4.7.2 (oficial), `xvfb-run`, driver opengl3, 1600×900, build de debug.

```bash
xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
  --screenshot=jogo_1.png --fauna-demo=corvo,coruja,raposa,corvo --look-demo=m,cabelo_curto,castanho,clara,escuros
```

- `jogo_1.png`, `jogo_2.png`: praça da vila com um corvo voando, um no chão, a coruja e a raposa
  ao lado do jogador e dos NPCs (escala de mundo igual à da arte anterior).
- `jogo_1_zoom.png`: recorte ampliado 2× (nearest).
- Os bichos nascem 0,5 s antes da foto (fogem do jogador depois). O aviso "Opção inválida"
  no topo vem só dos valores do `--look-demo`, não da fauna.

Checks automáticos (`tools/art/checar_sprite.py`): 0 furos, 0 alfa parcial, 0 cores fora da
paleta mestre, normal map com o mesmo alfa, cantos em L ≤ 0,09 %.
