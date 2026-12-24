extends SceneTree
## WebP to PNG and back, for the art tools. Arguments: a folder of .webp files and a folder for the
## .png files, or one .png file and one .webp file.


func _init() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths[1].ends_with(".webp"):
		Image.load_from_file(paths[0]).save_webp(paths[1], true, 0.92)
	else:
		for file: String in DirAccess.get_files_at(paths[0]):
			if file.ends_with(".webp"):
				var image := Image.new()
				image.load_webp_from_buffer(FileAccess.get_file_as_bytes(paths[0].path_join(file)))
				image.convert(Image.FORMAT_RGBA8)
				image.save_png(paths[1].path_join(file.get_basename() + ".png"))
	quit()
