extends SceneTree
## Captura do slice 1 (descartável): abre o jogo como listen server, põe o Vagante a
## 2,5 m do lobo mais perto e ataca sempre que o recarga deixa. Mantém a vida cheia
## para a troca de golpes durar o clipe. Nada de src/ muda.
##   godot --path . --windowed --resolution 1280x720 --write-movie out.avi \
##     --fixed-fps 30 --quit-after 330 -s prototypes/captura-slice1/captura.gd
## Com -- --shot=arquivo.png salva também um quadro aos 6 s.

var _t: float = 0.0
var _placed: bool = false
var _shot_done: bool = false
var _went_den: bool = false
var _t_placed: float = 0.0
var _t_respawn: float = 0.0


func _initialize() -> void:
	change_scene_to_file.call_deferred("res://scenes/main.tscn")


func _process(delta: float) -> bool:
	_t += delta
	var client: Node = root.find_child("ClientMain", true, false)
	if client and client.get("creation_window"):
		client.set("_creation_offered", true)
		client.get("creation_window").visible = false
	var player: Node3D = null
	for p: Node in get_nodes_in_group("players"):
		player = p
	if player == null:
		return false
	var shot: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	if not shot.is_empty() and not _shot_done and _placed and _t > _t_placed + 5.0:
		_shot_done = true
		root.get_viewport().get_texture().get_image().save_png(shot)
	var wolf: Node3D = null
	var best: float = INF
	for w: Node in get_nodes_in_group("wolves"):
		if w.is_dead():
			continue
		var d: float = (w as Node3D).position.distance_to(player.position)
		if d < best:
			best = d
			wolf = w
	if wolf == null:
		if not _went_den and _t > 1.0:  # mundo novo: leva o jogador à floresta e põe um lobo
			_went_den = true
			var spot: Vector3 = player.position
			for f: Vector3 in WorldLayout.find_all(","):
				if f.distance_to(player.position) > 25.0 and WorldLayout.is_walkable(f + Vector3(3, 0, 0)):
					spot = f
					break
			player.position = spot + Vector3(3, 0, 0)
			var world: Node = root.find_child("World", true, false)
			world.spawn_director._spawn_default("lobo", spot, spot)
		elif _went_den and _t > _t_respawn:  # o anterior caiu: outro lobo, para a troca continuar
			_t_respawn = _t + 2.0
			var world2: Node = root.find_child("World", true, false)
			var at: Vector3 = player.position + Vector3(-2.5, 0, -1.0)
			world2.spawn_director._spawn_default("lobo", at, at)
		return false
	if not _placed and _t > 1.0:
		_placed = true
		_t_placed = _t
		player.position = wolf.position + Vector3(2.5, 0, 1.0)
		if client and client.get("camera"):
			client.get("camera").position = player.position + Iso.camera_offset()
	if _placed:
		player.stats.hp = player.stats.max_hp()
		player.stats.stamina = player.stats.max_stamina()
		if best < 1.6:
			player.server_attack()
	return false
