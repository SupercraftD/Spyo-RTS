@tool
extends EditorPlugin

var tunnel_pid: int = -1
var tunnel_stdout: FileAccess
var tunnel_stderr: FileAccess
var tunnel_output := ""
var tunnel_url := ""
var url_regex := RegEx.new()
var copy_button: Button

func _enter_tree():
	copy_button = Button.new()
	copy_button.text = "Starting Cloudflare..."
	copy_button.flat = true
	copy_button.pressed.connect(_on_copy_button_pressed)
	add_control_to_container(EditorPlugin.CONTAINER_TOOLBAR, copy_button)

	url_regex.compile("https://[a-zA-Z0-9-]+\\.trycloudflare\\.com")

	var tunnel = OS.execute_with_pipe("cloudflared", ["tunnel", "--url", "http://localhost:8060"], false)
	if tunnel.is_empty():
		copy_button.text = "Cloudflare failed"
		push_error("Couldn't start cloudflared. Check that it is installed and on PATH.")
		return

	tunnel_pid = tunnel.pid
	tunnel_stdout = tunnel.stdio
	tunnel_stderr = tunnel.stderr
	set_process(true)

func _process(_delta: float):
	for pipe in [tunnel_stdout, tunnel_stderr]:
		if pipe == null:
			continue
		var bytes = pipe.get_buffer(4096)
		if not bytes.is_empty():
			tunnel_output += bytes.get_string_from_utf8()

	if tunnel_url.is_empty():
		var result := url_regex.search(tunnel_output)
		if result:
			tunnel_url = result.get_string()
			copy_button.text = "📋 Copy Cloudflare Link"
			print("Cloudflare URL: " + tunnel_url + "/tmp_js_export.html")

	if tunnel_pid != -1 and not OS.is_process_running(tunnel_pid):
		copy_button.text = "Cloudflare stopped"
		tunnel_url = ""
		set_process(false)

func _exit_tree():
	if tunnel_pid != -1 and OS.is_process_running(tunnel_pid):
		OS.kill(tunnel_pid)
	if tunnel_stdout:
		tunnel_stdout.close()
	if tunnel_stderr:
		tunnel_stderr.close()
	if copy_button:
		remove_control_from_container(EditorPlugin.CONTAINER_TOOLBAR, copy_button)
		copy_button.queue_free()

func _on_copy_button_pressed():
	if tunnel_url.is_empty():
		return
	var url := tunnel_url + "/tmp_js_export.html"
	DisplayServer.clipboard_set(url)
	print_rich("[color=green][b]Copied to clipboard:[/b][/color] [url=" + url + "]" + url + "[/url]")
