func _ready():
	await start(); var b = Global.top_menu_container.status_bar
	ok("own " + b._get_action_text("Draw Shape"), b._get_action_text("Draw Shape") == "図形の描画"); ok("with undo " + b._get_action_text("Draw"), b._get_action_text("Draw") != "Draw"); ok("unknown", b._get_action_text("Zzz") == "Zzz"); ok("empty", b._get_action_text("") == "")
	done()
