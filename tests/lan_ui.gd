extends SceneTree
const Catalog=preload("res://catalog.gd")
# Use two independent GUIs and a real loopback connection. Direct room
# commands would miss a guest whose Ready button was never created.
class LocalDiscovery extends "res://discovery.gd":
	func start(_is_host):pass

func _initialize():
	run.call_deferred()

func game():
	var vp=SubViewport.new()
	vp.size=Vector2i(1280,720)
	root.add_child(vp)
	var t=load("res://table.tscn").instantiate()
	t.net.discovery=LocalDiscovery.new()
	t.net.rooms=t.net.discovery.rooms
	t.net.lan_port=0
	vp.add_child(t)
	t.en=false
	t.go("main")
	return t

func mouse(t,pos):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.position=pos
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		t.get_viewport().push_input(e,true)
		await process_frame

func click(t,label,below=0):
	await process_frame
	var all=[]
	var buttons=t.chat.holder if t.chat.visible else t.dialog.holder if t.dialog.visible else t.recap.holder if t.recap.visible else t.panel
	for b in buttons.get_children():
		if not b is Button:continue
		all.append(b.text)
		if b.text.begins_with(label) and not b.disabled and (t.chat.visible or t.dialog.visible or b.position.y>=below):
			await mouse(t,b.get_global_rect().get_center())
			return
	quit(1)
	assert(false,str([label,all,t.msg]))

func wait_until(fn):
	var limit=Time.get_ticks_msec()+4500
	while Time.get_ticks_msec()<limit:
		if fn.call():return true
		await process_frame
	quit(1)
	return false

func move(t):
	var m=int(t.current.moves[0])
	for k in [m%100,int(m/100)%100]:
		await mouse(t,t.to_global(t.chess_ui.center(t.current,k)))

func run():
	seed(107)
	var h=game()
	var c=game()
	Engine.max_fps=0
	await click(h,"开始游戏")
	await click(h,"单机游戏")
	await click(h,"麻将")
	assert(h.panel.get_children().all(func(b):return not (b is Button and b.text=="搜索附近麻将桌")))
	await click(h,"返回")
	await click(h,"中国象棋")
	assert(h.page=="solo")
	for dest in ["games","type","main"]:
		await click(h,"返回")
		assert(h.page==dest)
	await click(h,"开始游戏")
	await click(h,"联机游戏")
	await click(h,"麻将")
	await click(h,"搜索附近麻将桌")
	for dest in ["regions","games","type","main"]:
		h.back_out()
		assert(h.page==dest)
	for id in Catalog.OPEN:
		for region in (Catalog.REGIONS.size() if id==9 else 1):
			for t in [h,c]:
				t.journal.prefix="user://lan-history-%s-%d-"%[t.get_instance_id(),Time.get_ticks_usec()]
			await play(h,c,id,region)
			for t in [h,c]:
				if id!=0:
					var records=t.journal.read_rows(id)
					assert(records.size()==1 and records[0].mode=="LAN")
					assert(records[0].get("region",0)==region)
					if id==9:assert(records[0].known)
					if id>=10:assert(records[0].line.size()==2 and records[0].outcome==0)
					DirAccess.remove_absolute(t.journal.path(id))
				t.net.close_room()
				t.go("main")
	print("PASS all LAN menus and matches")
	quit()

func play(h,c,id,region):
	var title=Catalog.REGIONS[region] if id==9 else Catalog.CN[id]
	for t in [h,c]:
		await click(t,"开始游戏")
		await click(t,"联机游戏")
		await click(t,Catalog.CN[id])
		if id==9:
			assert(t.page=="regions")
			# Avoid writing the user's recent-region preferences.
			t.net.region=region
			t.open_game()
		assert(t.page=="lobby")
	await click(h,"创建并入座")
	assert(h.net.host,h.msg)
	c.net.lan_port=h.net.server.get_local_port()
	await click(c,"加入牌桌")
	c.fields.addr.text="127.0.0.1"
	await click(c,"加入牌桌",500)
	assert(await wait_until(func():return c.net.active),str([h.msg,c.msg,h.net.host,c.net.joining,h.net.keys.size(),c.address]))
	assert(h.current.seats.size()==2)
	assert(c.game_id==id and c.net.region==region)
	for k in maxi(0,Catalog.MIN[id]-2):await click(h,"添加人机")
	assert(await wait_until(func():return c.current.seats.size()==h.current.seats.size()))
	await click(c,"准备")
	assert(await wait_until(func():return c.current.seats[1].ready))
	await click(c,"取消准备")
	assert(await wait_until(func():return not c.current.seats[1].ready))
	await click(c,"准备")
	assert(await wait_until(func():return h.current.seats[1].ready))
	await click(h,"开始对弈" if id>=10 else "开始发牌")
	assert(await wait_until(func():return c.current.phase!=0),str([title,h.msg,c.msg]))
	if id==9:check_throw(h,c)
	if id<10:
		await cards(h,c,title)
		return
	await move(h)
	assert(await wait_until(func():return c.current.turn==1))
	await move(c)
	assert(await wait_until(func():return h.current.turn==0))
	assert(c.current.board==h.current.board)
	await click(h,"提和")
	assert(await wait_until(func():return c.current.offer=="draw"))
	await click(c,"同意")
	assert(await wait_until(func():return c.current.phase==5))
	await check_logs(h,c)
	await click(c,"准备")
	assert(await wait_until(func():return h.current.seats[1].ready))
	await click(h,"交换执色再战")
	assert(await wait_until(func():return c.current.phase==1 and c.current.turn==1))
	await move(c)
	assert(await wait_until(func():return h.current.turn==0))
	print("PASS ",title," LAN GUI: ready, unready, start, both moves, draw, rematch")

func cards(h,c,title):
	var count=0
	var tapped=false
	while c.current.phase!=5:
		var rev=c.net.rev
		var seat=h.current.turn
		assert(seat==c.current.turn and h.net.rev==rev)
		for j in c.current.seats.size():
			if j!=1:assert(c.current.seats[j].cards.is_empty())
		if seat==1 and not tapped and c.current.phase==1:
			var n=c.current.seats[1].cards.size()
			if c.game_id in [1,2,3,5,6,7]:
				await mouse(c,c.to_global(Vector2(640-(n-1)*c.spacing(n)/2,535)))
				assert(c.masks==1)
				tapped=true
			elif c.game_id==9:
				await mouse(c,c.to_global(Vector2(640-(n-1)*40,535)))
				assert(c.selected==0)
				tapped=true
		if seat>=2:h.net.play_bot()
		else:await action(h if seat==0 else c)
		assert(await wait_until(func():return c.net.rev>rev),str([title,seat,count,h.msg,c.msg]))
		count+=1
		assert(count<700)
	assert(h.current.result==c.current.result)
	await check_logs(h,c)
	if c.game_id in [1,2,3,5,6,7,9]:assert(tapped)
	for i in h.current.winners:assert(i in c.current.winners,"Guest winner highlight missing")
	for card in h.current.best:assert(card in c.current.best,"Guest best hand highlight missing")
	if c.game_id==0:await click(c,"等待下一手")
	else:
		await click(c,"准备")
		assert(await wait_until(func():return h.current.seats[1].ready))
	await click(h,"下一手")
	assert(await wait_until(func():return c.current.hand==2))
	if c.game_id==9:check_throw(h,c)
	print("PASS ",title," LAN GUI: ready, start, ",count," actions, private hands, result and rematch")

func check_throw(h,c):
	assert(h.dice.pair.size()==2 and h.dice.pair==c.dice.pair)
	for t in [h,c]:
		assert(t.dice.elapsed<t.dice.LENGTH)
		assert(t.dice.pair.all(func(value):return value in range(1,7)))
		assert(t.current.dice.map(func(value):return int(value))==h.dice.pair)

func check_logs(h,c):
	var v=h.current
	if h.game_id==0:
		for t in [h,c]:
			assert(not t.recap.visible)
			await click(t,"结算")
	assert(h.recap.visible and c.recap.visible)
	assert(h.recap.stats.size()==3 and c.recap.stats.size()==3)
	await click(h,"查看终局")
	assert(not h.recap.visible)
	await click(h,"结算")
	assert(h.recap.visible)
	assert(v.log.size()>0 and v.log.size()<=40 and v.log.size()==v.log_en.size())
	assert(v.log==c.current.log and v.log_en==c.current.log_en)
	await click(h,"记录")
	c.en=true
	c.table_ui()
	await click(c,"Log")
	var cn=h.panel.get_node("GameLog").text
	var en=c.panel.get_node("GameLog").text
	assert(cn=="\n".join(v.log) and en=="\n".join(v.log_en))
	var letters=RegEx.create_from_string("[a-zA-Z]")
	assert(not letters.search(cn),str(cn))
	var han=RegEx.create_from_string("[一-龥]")
	assert(not han.search(en.replace("小丑","").replace("号","")),str(en))
	await click(h,"收起记录")
	await click(c,"Close log")
	c.en=false
	c.table_ui()

func action(t):
	var v=t.current
	var p=v.seats[int(v.me)]
	match t.game_id:
		0:await click(t,"跟注" if p.bet<v.target else "过牌")
		1,2,3,5,6:
			if v.phase==2:await click(t,"黑桃" if t.game_id==6 else "3 分")
			elif v.hint==0:await click(t,"不出")
			else:
				await click(t,"提示")
				await click(t,"扣底" if v.phase==3 else "出牌")
		4:
			if not p.seen:await click(t,"看牌")
			else:
				await click(t,"比牌")
				await click(t,v.seats[1-int(v.me)].name)
		7:
			await click(t,"自动摆牌")
			await click(t,"确认摆牌")
		8:await click(t,"停牌")
		9:
			match v.advice[0]:
				"exchange":
					await click(t,"提示")
					await click(t,"选三张")
				"lack":await click(t,"缺"+"万筒条"[int(v.advice[1])])
				"discard":
					await click(t,"提示")
					await click(t,"出牌")
				_:await click(t,{"hu":"胡","kong":"杠","pong":"碰","pass":"过"}[v.advice[0]])
