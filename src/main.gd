extends Node
## Ponto de entrada: decide entre servidor dedicado e cliente.
##
## O World fica sempre em /root/Main/World, nos dois lados, porque RPCs e
## MultiplayerSpawners dependem do mesmo caminho de nó.

const ImportCheck := preload("res://src/shared/import_check.gd")
const ServerMain: PackedScene = preload("res://scenes/server/server_main.tscn")
const ClientMain: PackedScene = preload("res://scenes/client/client_main.tscn")
const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func _ready() -> void:
	# Só no projeto-fonte e com janela: o jogo exportado já vem importado.
	if OS.has_feature("editor") and World.visuals_enabled() and not Network.is_server_requested():
		var missing: PackedStringArray = ImportCheck.missing()
		if not missing.is_empty():
			_show_import_notice(missing)
			return
	var scene: PackedScene = ServerMain if Network.is_server_requested() else ClientMain
	add_child(scene.instantiate())


## Cria o mundo. Chame depois de configurar o multiplayer_peer.
func add_world(host_has_player: bool) -> World:
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = host_has_player
	add_child(world)
	return world


## Em vez de abrir o jogo quebrado, diz como importar o que falta.
func _show_import_notice(missing: PackedStringArray) -> void:
	push_error("%d arquivos sem importar (ex.: %s). Feche o jogo e rode: %s"
		% [missing.size(), missing[0], ImportCheck.COMMAND])
	var label := Label.new()
	label.text = "Há %d arquivos novos para importar.\n\nFeche o jogo, rode no terminal:\n%s\ne abra de novo." \
		% [missing.size(), ImportCheck.COMMAND]
	label.add_theme_font_size_override("font_size", 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(label)
