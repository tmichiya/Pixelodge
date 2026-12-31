class_name DiscordPresence
extends Node
## Lets the Discord app on the same computer show that Pixelodge is in use, and for how long.
##
## Only the application ID, the time at which the app has started, and the process ID are sent,
## to a named pipe of the Discord app. Nothing about the projects is sent.
## Nothing here waits for Discord, and it is no error if Discord is missing or closes.

enum Opcode { HANDSHAKE, FRAME, CLOSE, PING, PONG }
enum State { CLOSED, GREETED, SHOWN }

const APPLICATION_ID := "1588072140354101260"
## Set to "off" to never connect. The tests and measurements do this.
const ENVIRONMENT_VARIABLE := "PIXELODGE_DISCORD"
const GROUP := &"DiscordPresence"
const HEADER_SIZE := 8
const MAX_MESSAGE_SIZE := 65536
const PIPE_COUNT := 10

## Seconds until the first attempt, so that it is not a part of the start of the app.
var first_delay := 3.0
## Seconds between two attempts, while Discord is not running.
var retry_delay := 15.0
## Seconds between two looks at the answers, right after connecting and later.
var greeting_delay := 0.25
var check_delay := 5.0
## How often the answers are looked at before the connection to a Discord that does not reply is
## given up.
var max_greeting_checks := 40
var max_unanswered_checks := 12
var pipe_name := "discord-ipc-"
var state := State.CLOSED

var _pipe: FileAccess
var _received := PackedByteArray()
var _greeting_checks := 0
var _unanswered_checks := 0
var _message_count := 0
var _timer := Timer.new()


## Godot can open named pipes, which Discord uses on Windows, without a library.
static func is_supported() -> bool:
	return OS.get_name() == "Windows"


static func is_allowed() -> bool:
	return (
		is_supported()
		and DisplayServer.get_name() != "headless"
		and OS.get_environment(ENVIRONMENT_VARIABLE) != "off"
	)


func _ready() -> void:
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	_timer.timeout.connect(_on_timeout)
	add_child(_timer)
	if Global.show_on_discord:
		_timer.start(first_delay)


func _exit_tree() -> void:
	_close()


## Called when the setting changes.
func update() -> void:
	if not Global.show_on_discord:
		_timer.stop()
		if state == State.SHOWN:
			_send_activity(false)
		_close()
	elif state == State.CLOSED:
		_on_timeout()


func _on_timeout() -> void:
	match state:
		State.CLOSED:
			_connect_to_discord()
		State.GREETED:
			_receive()
			_greeting_checks += 1
			if state == State.GREETED and _greeting_checks >= max_greeting_checks:
				_close()
		State.SHOWN:
			_check_connection()
	var delay := retry_delay
	if state == State.GREETED:
		delay = greeting_delay
	elif state == State.SHOWN:
		delay = check_delay
	_timer.start(delay)


func _connect_to_discord() -> void:
	var found := _find_pipe()
	if found.is_empty():
		return
	# Godot adds "\\.\pipe\LOCAL\" in front of the name.
	_pipe = FileAccess.open("pipe://..\\" + found, FileAccess.READ_WRITE)
	if not is_instance_valid(_pipe):
		return
	state = State.GREETED
	_greeting_checks = 0
	_send(Opcode.HANDSHAKE, {"v": 1, "client_id": APPLICATION_ID})


## Returns the name of the first pipe of Discord, or an empty string. The pipe has to exist before
## it is opened, because Godot would create it otherwise. The folder is listed, instead of asking
## for the file, because the latter would already connect to it.
func _find_pipe() -> String:
	var folder := DirAccess.open("//?/pipe/")
	if not is_instance_valid(folder):
		return ""
	var pipes := folder.get_files()
	for i in PIPE_COUNT:
		if pipes.has(pipe_name + str(i)):
			return pipe_name + str(i)
	return ""


## Writing is the only way to find out that the other side is gone, so a small message is sent.
## No more of them are sent until it is answered, as they could fill up the pipe.
func _check_connection() -> void:
	if _unanswered_checks >= max_unanswered_checks:
		_close()
		return
	if _unanswered_checks == 0 and not _send(Opcode.PING, {}):
		return
	_unanswered_checks += 1
	_receive()


func _send_activity(is_shown: bool) -> void:
	var arguments := {"pid": OS.get_process_id()}
	if is_shown:
		var start := int(Time.get_unix_time_from_system() * 1000.0) - Time.get_ticks_msec()
		arguments["activity"] = {"timestamps": {"start": start}}
	_message_count += 1
	var message := {"cmd": "SET_ACTIVITY", "args": arguments, "nonce": str(_message_count)}
	_send(Opcode.FRAME, message)


func _send(opcode: Opcode, data: Dictionary) -> bool:
	var body := JSON.stringify(data).to_utf8_buffer()
	var message := PackedByteArray()
	message.resize(HEADER_SIZE)
	message.encode_u32(0, opcode)
	message.encode_u32(4, body.size())
	message.append_array(body)
	if not _pipe.store_buffer(message):
		_close()
		return false
	return true


func _receive() -> void:
	# It is no error if Discord has been closed.
	var prints_errors := Engine.print_error_messages
	Engine.print_error_messages = false
	var length := _pipe.get_length()
	Engine.print_error_messages = prints_errors
	if length > 0:
		_received.append_array(_pipe.get_buffer(length))
	while _received.size() >= HEADER_SIZE:
		var size := _received.decode_u32(4)
		if size > MAX_MESSAGE_SIZE:
			_close()
			return
		if _received.size() < HEADER_SIZE + size:
			return
		var opcode := _received.decode_u32(0)
		var body := _received.slice(HEADER_SIZE, HEADER_SIZE + size).get_string_from_utf8()
		_received = _received.slice(HEADER_SIZE + size)
		_handle_message(opcode, body)
		if state == State.CLOSED:
			return


func _handle_message(opcode: int, body: String) -> void:
	match opcode:
		Opcode.FRAME:
			var json := JSON.new()
			if state != State.GREETED or json.parse(body) != OK or not json.data is Dictionary:
				return
			if json.data.get("evt") == "READY":
				state = State.SHOWN
				_unanswered_checks = 0
				_send_activity(true)
		Opcode.PING:
			_send(Opcode.PONG, {})
		Opcode.PONG:
			_unanswered_checks = 0
		Opcode.CLOSE:
			_close()


## Discord also stops showing the app when the connection ends.
func _close() -> void:
	if is_instance_valid(_pipe):
		_pipe.close()
	_pipe = null
	_received.clear()
	state = State.CLOSED
