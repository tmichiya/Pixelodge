func _ready():
	await start(); var a = await fresh(); var b = await fresh(); a.fps = 23.976; a.change_project(); Global.tabs.current_tab = Global.projects.find(a); await w(8); print("LABEL fps after switching ", a.fps); ok("kept", is_equal_approx(a.fps, 23.976)); done()
