class_name Villager
extends Node3D
## Aldeão de Pedravale. Anda pela vila no servidor (posição replicada) e conversa
## com o jogador que aperta E por perto (falas no cliente).

## kind -> [arquivo da sheet, nome mostrado, falas]
const KINDS: Dictionary = {
	"ferreiro": ["aldeao_ferreiro", "Ferreiro Bruno", [
		"Ferreiro: Lâmina boa é a que volta inteira da mata.",
		"Ferreiro: Ouvi uivos ontem à noite, lá pelos pinheiros.",
		"Ferreiro: Um dia ainda forjo uma espada digna do Mestre."]],
	"camponesa": ["aldeao_camponesa", "Marta", [
		"Marta: As maçãs deste ano estão doces que só!",
		"Marta: Cuidado com os lobos. Levaram duas galinhas minhas.",
		"Marta: O poço da praça nunca secou, nem no verão."]],
	"mercador": ["aldeao_mercador", "Mercador Otávio", [
		"Otávio: Poções? Os lobos às vezes deixam cair algumas, sabia?",
		"Otávio: Venho de longe. Pedravale é a vila mais calma da estrada.",
		"Otávio: Um dia abro uma loja aqui na praça."]],
	"barbeira": ["aldeao_barbeira", "Barbeira Rosa", [
		"Rosa: Cabelo novo, vida nova! Fale comigo para mudar o visual.",
		"Rosa: Tenho tinturas de todas as cores, até o ruivo das montanhas.",
		"Rosa: O espelho não mente, mas eu ajudo um pouco."]],
	"guarda": ["aldeao_guarda", "Guarda", [
		"Guarda: A trilha a leste leva à Mata dos Lobos. Vá preparado.",
		"Guarda: Fique na vila se estiver ferido. Aqui os lobos não entram.",
		"Guarda: Fale com o Mestre de Classes quando ficar mais forte."]],
	"curandeira": ["aldeao_curandeira", "Curandeira Ilsa", [
		"Ilsa: Quem nasce sem Graça e cai muitas vezes acaba marcado pela Queima.",
		"Ilsa: Traga ouro e eu tiro a Exposição do seu corpo, ponto a ponto.",
		"Ilsa: Do campo de batalha ainda chegam feridos. Nem todos voltam inteiros."]],
	"crianca": ["aldeao_crianca", "Lia", [
		"Lia: Você é um aventureiro de verdade?",
		"Lia: Quando crescer vou ser maga!",
		"Lia: Aposto que você não me pega!"]],
}
const ART: String = "res://assets/art/personagens/%s.png"
const SPEED: float = 0.9
const RADIUS: float = 2.5
const STOP_NEAR_PLAYER: float = 1.4

## Replicados.
@export var kind: String = "camponesa"
@export var facing: int = Dir8.S
@export var moving: bool = false

var home: Vector3 = Vector3.ZERO
## Patrulha (guarda): pontos visitados em ordem; vazio = passeio aleatório perto de home.
var route: Array[Vector3] = []

var _target: Vector3 = Vector3.ZERO
var _wait: float = 0.0
var _route_i: int = 0
var _line: int = 0
var _sprite: AnimatedSprite3D


func _ready() -> void:
	add_to_group("villagers")
	if multiplayer.is_server():
		if home == Vector3.ZERO:
			home = position
		_target = position
		_wait = randf_range(0.5, 3.0)
	if World.visuals_enabled():
		_build_visuals()


func display_name() -> String:
	return KINDS.get(kind, KINDS["camponesa"])[1]


## Próxima fala (cicla pelas falas do tipo).
func next_line() -> String:
	var lines: Array = KINDS.get(kind, KINDS["camponesa"])[2]
	var text: String = lines[_line % lines.size()]
	_line += 1
	return text


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_server_tick(delta)
	if _sprite:
		_update_visuals()


func _server_tick(delta: float) -> void:
	# para e olha para quem chegar perto (para conversar)
	for p: Node3D in get_tree().get_nodes_in_group("players"):
		var to_p: Vector3 = p.position - position
		to_p.y = 0
		if to_p.length() < STOP_NEAR_PLAYER:
			moving = false
			facing = Dir8.from_world(to_p)
			return
	var to: Vector3 = _target - position
	to.y = 0
	if to.length() < 0.1:
		moving = false
		_wait -= delta
		if _wait <= 0.0:
			_pick_target()
		return
	var before: Vector3 = position
	var motion: Vector3 = to.normalized() * minf(SPEED * delta, to.length())
	position = WorldLayout.slide(position, motion, 0.25)
	moving = true
	facing = Dir8.from_world(motion)
	if position.is_equal_approx(before):
		_target = position  # bloqueado: espera e escolhe outro destino


func _pick_target() -> void:
	if route.is_empty():
		_wait = randf_range(2.0, 6.0)
		for _i: int in 8:
			var p: Vector3 = home + Vector3(randf_range(-RADIUS, RADIUS), 0, randf_range(-RADIUS, RADIUS))
			if WorldLayout.is_walkable(p):
				_target = p
				return
	else:
		_wait = randf_range(1.0, 2.5)
		_route_i = (_route_i + 1) % route.size()
		_target = route[_route_i]


# --- Visual (cliente) ---------------------------------------------------------

func _build_visuals() -> void:
	var png: String = ART % KINDS.get(kind, KINDS["camponesa"])[0]
	if not SpriteSheet.exists(png):  # sem arte própria ainda: usa a da camponesa
		png = ART % KINDS["camponesa"][0]
	if not SpriteSheet.exists(png):
		png = Player.SHEET
	_sprite = SpriteSheet.make_animated(png)
	add_child(_sprite)
	add_child(SpriteSheet.make_shadow(0.7 if kind != "crianca" else 0.5))


func _update_visuals() -> void:
	var pick: Array = DirAnim.resolve(_sprite.sprite_frames, "andar", facing, Player.LEGACY_ANIMS)
	var anim: StringName = pick[0]
	_sprite.flip_h = pick[1]
	if _sprite.animation != anim:
		_sprite.play(anim)
	if moving:
		if not _sprite.is_playing():
			_sprite.play(anim)
	else:
		_sprite.pause()
		_sprite.frame = 0
