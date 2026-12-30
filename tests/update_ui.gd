extends "lan_ui.gd"

func run():
	var t=game()
	t.cfg.motion=false
	var u=t.updates
	var file="user://test-updater-%d.dat"%Time.get_ticks_usec()
	var item={"name":"SuperJoker-1.1.0-"+u.SUFFIX[u.platform],"size":10485760,"sha256":"a".repeat(64)}
	u.available={"version":"1.1.0","files":{u.SUFFIX[u.platform]:item}}
	assert(u.routes().size()==1)
	item.github_id="https://example.invalid/"
	assert(u.routes().size()==1)
	item.github_id="1234"
	assert(u.routes().size()==2 and u.routes()[1].ends_with("/assets/1234"))
	u.transfer.set_process(false)
	assert(u.transfer.start(u.routes(),file,item.size))
	u.downloading=true
	u.download_dialog()
	u.transfer.speed=524288.0
	u.progress()
	assert("512 KB/s" in t.dialog.detail and "00:20" in t.dialog.detail)
	await click(t,"暂停")
	assert(u.transfer.paused and t.dialog.heading=="已暂停")
	await click(t,"继续下载")
	assert(not u.transfer.paused and u.transfer.running)
	await click(t,"取消下载")
	assert(not t.dialog.visible and not u.downloading and not u.transfer.running)
	u.tmp=file
	var f=FileAccess.open(file,FileAccess.WRITE)
	f.store_8(1)
	f.close()
	item.size=1
	u.downloading=true
	await u.downloaded(true)
	assert(not FileAccess.file_exists(file) and "校验失败" in t.dialog.detail and not u.waiting)
	print("PASS allowlisted routes, ETA, pause/resume, cancel and corrupt update rejection")
	quit()
