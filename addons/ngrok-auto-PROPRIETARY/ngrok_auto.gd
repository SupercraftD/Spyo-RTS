@tool
extends EditorPlugin

var ngrok_pid: int = -1
var copy_button: Button

func _enter_tree():
	# 1. Start the Ngrok tunnel in the background
	var args = ["http", "8060"]
	ngrok_pid = OS.create_process("ngrok", args)
	
	# 2. Create the custom UI button
	copy_button = Button.new()
	copy_button.text = "📋 Copy Ngrok Link"
	copy_button.flat = true # Makes it blend in with the other toolbar buttons
	copy_button.pressed.connect(_on_copy_button_pressed)
	
	# 3. Inject it into the editor's top toolbar
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, copy_button)

func _exit_tree():
	# Clean up the tunnel when Godot closes
	if ngrok_pid != -1:
		OS.kill(ngrok_pid)
		
	# Clean up the custom button so it doesn't duplicate on reload
	if copy_button:
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, copy_button)
		copy_button.queue_free()

func _on_copy_button_pressed():
	var url = "https://backwater-datebook-unreeling.ngrok-free.dev/tmp_js_export.html"
	
	# Copy to clipboard instantly
	DisplayServer.clipboard_set(url)
	
	# Print a green, clickable hyperlink to the Godot console
	print_rich("[color=green][b]Copied to clipboard:[/b][/color] [url=" + url + "]" + url + "[/url]")
