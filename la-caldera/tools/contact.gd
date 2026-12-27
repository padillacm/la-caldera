extends SceneTree
## Une capturas en hojas de contacto. Uso: -- carpeta
func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	var fs := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".png") and not f.begins_with("sheet"):
			fs.append(f)
	fs.sort()
	for p in range(0, fs.size(), 6):
		var out := Image.create(1280, 1080, false, Image.FORMAT_RGBA8)
		for i in 6:
			if p + i < fs.size():
				var im := Image.load_from_file(dir + "/" + fs[p + i])
				im.convert(Image.FORMAT_RGBA8)
				if im.get_width() != 640:
					im.resize(640, 360, Image.INTERPOLATE_NEAREST)
				out.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i % 2 * 640, i / 2 * 360))
		out.save_png(dir + "/sheet%d.png" % (p / 6))
	quit()
