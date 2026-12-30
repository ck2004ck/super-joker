extends "lan_ui.gd"
func run():
	var t=game()
	t.cfg.motion=false
	var r=t.net
	r.save_prefix="user://delete-test-%d-"%Time.get_ticks_usec()
	t.choose_game(0)
	for j in 7:
		t.start_solo(false)
		t.confirm_leave()
		t.solo_exit(true)
		t.choose_game(0)
	var slots=r.save_list(0)
	assert(slots.size()==7)
	assert(not r.delete_slot(1,slots[0],FileAccess.get_sha256(slots[0].path)))
	assert(not r.delete_slot(0,slots[0],"stale"))
	await click(t,"继续存档")
	await click(t,"管理")
	for e in t.dialog.holder.get_children():
		if e is LineEdit:e.text="朋友局"
	await click(t,"置顶")
	assert(r.save_list(0)[0].label=="朋友局" and r.save_list(0)[0].pin)
	await click(t,"删除")
	await click(t,"确认删除")
	assert(not FileAccess.file_exists(slots[0].path))
	await click(t,"撤销删除")
	assert(r.save_list(0)[0].label=="朋友局" and r.save_list(0)[0].pin)
	await click(t,"下一页")
	await click(t,"删除")
	assert("#7" in t.dialog.detail)
	await click(t,"取消")
	assert(r.save_list(0).size()==7)
	for j in 7:
		await click(t,"删除")
		await click(t,"确认删除")
		assert(r.save_list(0).size()==6-j)
		if j==0:assert(not FileAccess.file_exists(slots[6].path) and FileAccess.file_exists(slots[0].path))
	assert(not t.dialog.visible and t.page=="solo")
	await click(t,"撤销删除")
	assert(r.save_list(0).size()==1)
	var last=r.save_list(0)[0]
	assert(r.delete_slot(0,last,FileAccess.get_sha256(last.path)))
	var f=FileAccess.open(last.path,FileAccess.WRITE)
	f.store_string("new")
	f.close()
	assert(not r.undo_delete() and FileAccess.get_file_as_string(last.path)=="new")
	DirAccess.remove_absolute(last.path)
	for row in r.trash:row.expires=0
	assert(not r.undo_delete())
	print("PASS rename, pin, undo, collision and expiry; delete: cancel, explicit confirmation, pagination, stale/wrong-game protection, empty list")
	quit()
