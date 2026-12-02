extends Node
## Ponto de entrada: decide entre servidor dedicado e cliente.
##
## O World fica sempre em /root/Main/World, nos dois lados, porque RPCs e
## MultiplayerSpawners dependem do mesmo caminho de nó.

const ServerMain: PackedScene = preload("res://scenes/server/server_main.tscn")
const ClientMain: PackedScene = preload("res://scenes/client/client_main.tscn")
const WorldScene: PackedScene = preload("res://scenes/world/world.tscn")


func _ready() -> void:
	var scene: PackedScene = ServerMain if Network.is_server_requested() else ClientMain
	add_child(scene.instantiate())


## Cria o mundo. Chame depois de configurar o multiplayer_peer.
func add_world(host_has_player: bool) -> World:
	var world: World = WorldScene.instantiate()
	world.name = "World"
	world.host_has_player = host_has_player
	add_child(world)
	return world
