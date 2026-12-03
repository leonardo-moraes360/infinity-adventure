# Evidência — animação cartum no motor (animacao/001, 002, 003)

- `01-golpe-quadros-ampliados.png`: 6 quadros seguidos (30 fps, a cada 2), recorte ampliado 2×: avanço do golpe do Vagante e stretch, recuo/flash do lobo, número confirmado.
- `../slice1-depois-vagante-lobo.gif` e `../slice1-antes-depois-lado-a-lado.gif`: combate Vagante × lobo com a Camada A ligada.
- Testes: `tests/test_sprite_motion.gd` (respiração viva e fora de fase; ritmo do passo ±10%; golpe com um rebote visível e deslocamento em px inteiro; preparo segurado cresce até o golpe e o cancelamento corta; hit-stop congela, vibra, clareia e recua; Rolamento encerra o hit-stop; morte ≥ 1 s sem rotação; headless sem SpriteMotion) e `tests/test_anim_rule_time.gd` (mordida no mesmo tick com e sem a animação).

## Pendências (registradas, não feitas)
- **Cabeça rígida acima de `pescoco_y`** e **dissolução Bayer**: precisam do shader da Camada A (technical-artist). Hoje a escala é do nó inteiro, ancorada nos pés (a cabeça acompanha o squash, dentro dos limites de 15%/10%), e a dissolução é alfa em 4 degraus.
- **Inclinação/mola de partida, follow-through de pano e smear de arco por família**: dependem do shader e da máscara `_m.png` (Camada B / PR #59). O golpe usa avanço + stretch.
- **Flash**: clareia por `modulate` acima de 1 (aproxima "mistura para branco quente"); a mistura exata é no shader.
