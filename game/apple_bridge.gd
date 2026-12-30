extends RefCounted

# A separate inbox per service so a photo selection never stops hosting.
static func send(channel,data):
	var dir=OS.get_cache_dir().path_join("sj-input")
	if DirAccess.make_dir_recursive_absolute(dir)!=OK:return false
	var path=dir.path_join(channel)
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_string(JSON.stringify(data))
	f.close()
	return DirAccess.rename_absolute(path+".tmp",path)==OK

static func read(channel,id):
	var file=FileAccess.open(OS.get_cache_dir().path_join("sj-"+channel+".json"),FileAccess.READ)
	if not file or file.get_length()>65536:return {}
	var result=JSON.parse_string(file.get_as_text())
	return result if result is Dictionary and result.get("id")==id else {}

