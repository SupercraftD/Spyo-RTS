extends Control

@onready var tube_client: Node = $TubeClient
@onready var status_label: Label = $Menu/Label
@onready var session_id_input: LineEdit = $Menu/Session
@onready var game_container: Node2D = $GameContainer

# The rollback netcode needs a serializer to pack input dictionaries into bytes.
# DummyMessageSerializer is slow but accepts any arbitrary dictionary for prototyping.
const DummyMessageSerializer = preload("res://addons/godot-rollback-netcode/MessageSerializer.gd")

func _ready():
	# 1. Initialize Rollback Serializer
	SyncManager.message_serializer = DummyMessageSerializer.new()
	
	# 2. Wire up UI signals
	$Menu/Create.pressed.connect(_on_create_pressed)
	$Menu/Join.pressed.connect(_on_join_pressed)
	
	# 3. Wire up Tube signals
	tube_client.session_created.connect(_on_session_created)
	tube_client.session_joined.connect(_on_session_joined)
	
	# 4. Wire up Godot's internal multiplayer signals
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func _on_create_pressed():
	status_label.text = "Creating session..."
	tube_client.create_session()

func _on_join_pressed():
	if session_id_input.text.is_empty():
		return
	status_label.text = "Joining %s..." % session_id_input.text
	tube_client.join_session(session_id_input.text)

func _on_session_created():
	session_id_input.text = tube_client.session_id # Auto-fill UI so it's easy to copy
	status_label.text = "Created! Share this ID: " + tube_client.session_id

func _on_session_joined():
	status_label.text = "Joined! Waiting for WebRTC peer connection..."

func _on_peer_connected(peer_id: int):
	# Pass the connected peer to the Rollback SyncManager
	SyncManager.add_peer(peer_id)
	
	# Only the host initiates the game logic phase
	if multiplayer.is_server():
		status_label.text = "Peer connected! Starting game..."
		rpc("start_game")

func _on_peer_disconnected(_peer_id: int):
	SyncManager.stop()
	status_label.text = "Peer disconnected. Synchronization stopped."

# This reliably fires on both instances at exactly the same time over the network
@rpc("call_local", "authority", "reliable")
func start_game():
	$Menu.hide() # Hide menu
	
	var game_scene = preload("res://Game/game.tscn").instantiate()
	game_container.add_child(game_scene)
	game_scene.cut_connections.connect(cutConnections)

func cutConnections():
	if multiplayer.is_server() and SyncManager.started:
		SyncManager.stop()
	SyncManager.clear_peers()
	tube_client.leave_session()
