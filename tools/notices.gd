extends SceneTree
## Write engine attribution alongside the game, not into its resource pack.


func _initialize() -> void:
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if not output:
		quit(1)
		return
	output.store_line("Godot Engine 4.8\n\n" + Engine.get_license_text())
	for component in Engine.get_copyright_info():
		output.store_line("\n" + component.name)
		for part in component.parts:
			output.store_line("\n".join(part.copyright))
			output.store_line(part.license)
	var licenses := Engine.get_license_info()
	var ids := licenses.keys()
	ids.sort()
	for id in ids:
		output.store_line("\n" + id + "\n\n" + licenses[id])
	output.close()
	quit()
