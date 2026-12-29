extends "lan_ui.gd"

func run():
	var h=game()
	var c=game()
	for t in [h,c]:
		t.cfg.motion=false
		t.enter_lobby()
	h.net.create("甲","","LAN","聊天测试",1000,10,30,2,10)
	c.net.lan_port=h.net.server.get_local_port()
	c.net.join("乙","","LAN","127.0.0.1")
	assert(await wait_until(func():return c.net.active))
	await click(c,"准备")
	assert(await wait_until(func():return h.current.seats[1].ready))
	await click(h,"开始对弈")
	assert(await wait_until(func():return c.current.phase==1))
	var rev=h.net.rev
	var until=h.net.until
	await click(c,"聊天")
	c.chat.entry.text="  你好 [b]朋友[/b]  "
	await click(c,"发送")
	assert(await wait_until(func():return h.net.messages.size()==1 and c.net.messages.size()==1))
	assert(h.net.messages[0]=={"sender":"乙","chat":"你好 [b]朋友[/b]","icon":-1})
	assert(not c.net.send_chat("刷屏"))
	assert(not h.net.send_chat("a".repeat(61)) and not h.net.send_chat("   "))
	assert(not h.net.send_chat("",6))
	await click(h,"聊天")
	assert("[b]朋友[/b]" in h.chat.history.get_parsed_text())
	await click(h,"比心")
	assert(await wait_until(func():return c.net.messages.size()==2))
	assert(c.net.messages[1].icon==5 and c.net.messages[1].sender=="甲")
	assert(h.net.rev==rev and h.net.until==until and h.current.turn==0)
	h.net.command("return_room")
	h.net.command("change",11)
	assert(await wait_until(func():return c.game_id==11))
	await click(c,"聊天")
	assert(c.net.messages.size()==2)
	c.back_out()
	assert(not c.chat.visible)
	for i in 45:
		h.net.chat_time.clear()
		assert(h.net.send_chat(str(i)))
	assert(await wait_until(func():return c.net.messages.back().chat=="44"))
	assert(c.net.messages.size()==40 and c.net.messages[0].chat=="5")
	for t in [h,c]:
		t.leave()
		assert(t.net.messages.is_empty())
	print("PASS LAN chat, emoji, privacy, rate limit, revision, room switch and clearing")
	quit()
