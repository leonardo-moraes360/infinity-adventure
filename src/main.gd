extends Node
## Ponto de entrada: decide entre servidor dedicado e cliente.

const ServerMain: PackedScene = preload("res://scenes/server/server_main.tscn")
const ClientMain: PackedScene = preload("res://scenes/client/client_main.tscn")


func _ready() -> void:
	var scene: PackedScene = ServerMain if Network.is_server_requested() else ClientMain
	add_child(scene.instantiate())
