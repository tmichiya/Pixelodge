# Discord shows that the app is in use; the test plays the part of Discord with a pipe of its own
var server; var got = []; var data = PackedByteArray()
func listen(): server = FileAccess.open("pipe://..\\zz-discord-test-0", FileAccess.READ_WRITE); data.clear(); got.clear()
func reply(op, d): var b = JSON.stringify(d).to_utf8_buffer(); var h = PackedByteArray(); h.resize(8); h.encode_u32(0, op); h.encode_u32(4, b.size()); return server.store_buffer(h + b)
func read():
	var n = server.get_length()
	if n > 0: data.append_array(server.get_buffer(n))
	while data.size() >= 8 and data.size() >= 8 + data.decode_u32(4): var size = data.decode_u32(4); got.append([data.decode_u32(0), JSON.parse_string(data.slice(8, 8 + size).get_string_from_utf8())]); data = data.slice(8 + size)
func until(c):
	for i in 400:
		if c.call(): return true
		await w(1)
	return false
func _ready():
	await start(); ok("the tests do not connect to Discord", not DiscordPresence.is_allowed() and get_tree().get_nodes_in_group(DiscordPresence.GROUP).is_empty())
	ok("on by default", Global.show_on_discord); var d = DiscordPresence.new(); d.pipe_name = "zz-discord-test-"; d.first_delay = 0.05; d.retry_delay = 0.05; d.greeting_delay = 0.05; d.check_delay = 0.05; add_child(d)
	await get_tree().create_timer(0.3).timeout; ok("nothing happens without Discord", d.state == d.State.CLOSED and d._find_pipe() == "" and not d._timer.is_stopped())
	listen(); ok("connects to a Discord that starts later", await until(func(): return d.state == d.State.GREETED)); read(); ok("greeting %s" % [got], got == [[0, {"v": 1.0, "client_id": "1588072140354101260"}]])
	reply(1, {"cmd": "DISPATCH", "evt": "READY", "data": {"user": {"username": "う"}}}); ok("ready", await until(func(): return d.state == d.State.SHOWN)); await w(2); read()
	var a = got[1][1]; ok("only the process and the time are sent %s" % [a], got[1][0] == 1 and a.keys() == ["args", "cmd", "nonce"] and a.cmd == "SET_ACTIVITY" and a.args.keys() == ["activity", "pid"] and a.args.activity.keys() == ["timestamps"] and a.args.activity.timestamps.keys() == ["start"] and int(a.args.pid) == OS.get_process_id())
	var opened = Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0; ok("time of the start", absf(a.args.activity.timestamps.start / 1000.0 - opened) < 0.5)
	ok("ping", await until(func(): read(); return got.size() > 2) and got[2][0] == 3); await get_tree().create_timer(0.2).timeout; read(); ok("only one until the answer", got.size() == 3)
	reply(4, {}); reply(3, {}); ok("answers", await until(func(): read(); return got.any(func(m): return m[0] == 4)) and d.state == d.State.SHOWN)
	got.clear(); Global.show_on_discord = false; ok("off at once", d.state == d.State.CLOSED and d._timer.is_stopped()); read(); var last = got.filter(func(m): return m[0] == 1); ok("the display is taken back %s" % [last], last.size() == 1 and last[0][1].args.keys() == ["pid"]); server.close(); server = null
	listen(); await get_tree().create_timer(0.2).timeout; ok("stays off", d.state == d.State.CLOSED and got.is_empty()); Global.show_on_discord = true; ok("on at once", d.state == d.State.GREETED)
	reply(1, {"evt": "READY"}); await until(func(): return d.state == d.State.SHOWN); ok("shown again", d.state == d.State.SHOWN); server.close(); server = null; ok("Discord closes", await until(func(): return d.state == d.State.CLOSED))
	listen(); ok("and comes back", await until(func(): return d.state == d.State.GREETED)); server.close(); server = null; d.max_greeting_checks = 5; ok("Discord closes before it answers", await until(func(): return d.state == d.State.CLOSED)); d.max_greeting_checks = 40
	listen(); await until(func(): return d.state == d.State.GREETED); reply(2, {"code": 4000}); ok("refused", await until(func(): return d.state == d.State.CLOSED)); server.close(); server = null
	listen(); await until(func(): return d.state == d.State.GREETED); var h = PackedByteArray(); h.resize(8); h.encode_u32(4, 1 << 30); server.store_buffer(h); ok("nonsense", await until(func(): return d.state == d.State.CLOSED)); server.close(); server = null
	d.queue_free(); await w(2)
	# the setting
	var dialog = Global.top_menu_container.preferences_dialog; dialog.popup(); await w(5); var box = dialog.node.right_side.get_node("Interface/InterfaceOptions/ShowOnDiscord"); ok("check box", box.button_pressed); box.button_pressed = false; ok("changes the setting", not Global.show_on_discord and Global.config_cache.get_value("preferences", "show_on_discord") == false); box.button_pressed = true; ok("and back", Global.show_on_discord)
	dialog.node.hide(); done()
