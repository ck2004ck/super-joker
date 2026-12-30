extends SceneTree
func _initialize():
	test.call_deferred()

func test():
	var args=OS.get_cmdline_user_args()
	var base="http://127.0.0.1:"+args[0]
	var target="user://test-downloader-%s.bin"%Time.get_ticks_usec()
	var size=int(args[1])
	var t=preload("res://transfer.gd").new()
	root.add_child(t)
	var urls=[base+"/direct",base+"/other"]
	assert(t.start(urls,target,size))
	while not t.saved:await process_frame
	assert(t.active and t.active.size()<=3)
	t.pause()
	assert(t.paused and not t.active)
	var n=t.bytes_done()
	await create_timer(0.25).timeout
	assert(n==t.bytes_done() and n==t.PROBE)
	t.resume()
	t.stop()
	assert(t.start(urls,target,size) and t.saved==n)
	var ok=await t.finished
	assert(ok and FileAccess.get_sha256(target)==args[2])
	DirAccess.remove_absolute(target)
	assert(t.start([base+"/reject"],target,100))
	ok=await t.finished
	assert(not ok and not FileAccess.file_exists(target))
	assert(t.start([base+"/whole"],target,size))
	ok=await t.finished
	assert(ok and FileAccess.get_sha256(target)==args[2])
	DirAccess.remove_absolute(target)
	print("PASS parallel download, pause, cancel, resume, invalid ranges, bounded retries and full response")
	quit()
