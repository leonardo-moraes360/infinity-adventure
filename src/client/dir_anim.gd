class_name DirAnim
extends RefCounted
## Escolhe a animação de 8 direções de uma SpriteFrames.
##
## Contrato novo: tags "<ação>_<direção>" (ex.: andar_sl, atacar_n), sem espelhamento.
## Enquanto a arte nova não chega, cai nas tags legadas dos placeholders, espelhando
## o lado esquerdo.


## Retorna [animação, flip_h]. `legacy` mapeia ação → nome de tag legada (String,
## espelhada quando olha para a esquerda) ou → Dictionary {direção: tag}.
static func resolve(frames: SpriteFrames, action: String, dir: int, legacy: Dictionary) -> Array:
	var wanted := StringName("%s_%s" % [action, Dir8.name_of(dir)])
	if frames.has_animation(wanted):
		return [wanted, false]
	var fallback: Variant = legacy.get(action, legacy.get("andar", ""))
	if fallback is Dictionary:
		var by_dir: Dictionary = fallback
		var anim: StringName = StringName(by_dir.get(Dir8.name_of(dir), by_dir.get("*", "")))
		return [anim, Dir8.faces_left(dir) and by_dir.get("flip_left", false)]
	var tag := StringName(str(fallback))
	if frames.has_animation(tag):
		return [tag, Dir8.faces_left(dir)]
	return [frames.get_animation_names()[0], false]


## Indica se a sheet já segue o contrato de 8 direções.
static func has_eight_directions(frames: SpriteFrames, action: String = "andar") -> bool:
	return frames.has_animation(StringName("%s_s" % action))


## Troca a animação do sprite. Se só mudou a direção (mesma ação), continua do mesmo
## quadro: o bicho que vira enquanto anda não volta ao quadro 0 a cada curva.
static func switch(sprite: AnimatedSprite3D, anim: StringName) -> void:
	if sprite.animation == anim:
		return
	var same_action: bool = String(sprite.animation).get_slice("_", 0) == String(anim).get_slice("_", 0)
	var frame: int = sprite.frame
	var progress: float = sprite.frame_progress
	sprite.play(anim)
	if same_action and frame < sprite.sprite_frames.get_frame_count(anim):
		sprite.set_frame_and_progress(frame, progress)
