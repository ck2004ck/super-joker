extends RefCounted

const Rules=preload("res://mahjong_rules.gd")
const LIMIT=400
var prefix="user://rounds-v1-"
var pending=[]
var rows=[]
var page=0
var previous_page=""
var review={}
var board_ui=preload("res://chess_ui.gd").new()
var notation=""
var last_key=""

func path(id):
	return prefix+str(id)+".dat"

func read_rows(id):
	if not FileAccess.file_exists(path(id)):return []
	var f=FileAccess.open(path(id),FileAccess.READ)
	var data=f.get_var(false) if f else null
	if not data is Array or not data.all(func(r):return r is Dictionary and r.has_all(["key","date","score","outcome","mode","game"]) and r.game==id):return null
	return data

func write_rows(id,data):
	var file=path(id)
	var f=FileAccess.open(file+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_var(data)
	f.flush()
	var ok=f.get_error()==OK
	f.close()
	return ok and DirAccess.rename_absolute(file+".tmp",file)==OK

func observe(t,v):
	if v.phase!=5 or v.get("observer",false) or v.me<0:return
	if DisplayServer.get_name()=="headless" and prefix=="user://rounds-v1-":return
	# A completed save is a snapshot, not a new finish. In particular, don't
	# restore a history record that the player deliberately removed.
	if t.net.mode=="SOLO" and t.current.is_empty():
		last_key=str(v.get("round_uid",""))
		return
	var me=int(v.me)
	var seat=v.seats[me]
	if not seat.has("delta"):return
	var id=int(v.game_id)
	var key=str(v.get("round_uid","")).left(64)
	if not key:
		# Older hosts do not send round IDs. Only count a finish we witnessed.
		if t.current.get("phase",0) in [0,5]:return
		key="%s:%s:%s"%[v.get("room_id",t.net.slot_path),id,v.hand]
	if key==last_key or pending.any(func(r):return r.key==key):return
	last_key=key
	var outcome=0 if not v.winners else (1 if me in v.winners else -1)
	if id==7 and v.winners.size()==v.seats.size():outcome=0
	if id==8:outcome=signi(int(seat.delta))
	var r={"game":id,"key":key,"date":Time.get_datetime_string_from_system(false,true),
		"mode":"shared" if v.get("shared",false) else t.net.mode,"outcome":outcome,
		"score":int(seat.delta),"count":v.seats.size()}
	if id in [1,6]:
		r.levels=[int(v.levels[me%2]),int(v.levels[1-me%2])]
		if id==6:r.points=int(v.points)
	if id==9:
		r.region=int(v.region)
		r.hu=[]
		for h in v.get("personal",[]):
			if h is Array and h.size()==4:r.hu.append([bool(h[0]),int(h[1]),str(h[2]).left(150),str(h[3]).left(150)])
		r.known=v.has("personal")
	if id>=10:
		r.line=v.replay.duplicate()
		r.first=int(v.first_side)
		r.me=me
		r.names=v.seats.map(func(p):return str(p.name).left(8))
		r.reason=[str(v.get("reason","")).left(32),str(v.get("reason_en","")).left(32)]
		if r.mode=="shared" and r.first!=me:r.outcome=-outcome
	pending.append(r)
	if t.net.mode=="LAN":commit(t,true)

func commit(t,keep):
	if keep and pending:
		var id=pending[0].game
		var data=read_rows(id)
		if data!=null:
			var seen={}
			for r in data:seen[r.key]=true
			for r in pending:
				if seen.has(r.key):continue
				seen[r.key]=true
				data.push_front(r)
			if data.size()>LIMIT:data.resize(LIMIT)
		if data==null or not write_rows(id,data):t.notify(t.tr2("战绩保存失败","Could not save history"))
	pending=[]
	if t.net.mode!="LAN":last_key=""

static func stats(data):
	var s={"w":0,"l":0,"d":0,"net":0,"shared":0,"hu":0,"draws":0,"unknown":0}
	for r in data:
		if r.mode=="shared":
			s.shared+=1
			continue
		s["w" if r.outcome>0 else "l" if r.outcome<0 else "d"]+=1
		s.net+=r.score
		if not r.get("known",true):s.unknown+=1
		for h in r.get("hu",[]):
			s.hu+=1
			if h[0]:s.draws+=1
	return s

func open(t):
	rows=read_rows(t.game_id)
	if rows==null:
		t.notify(t.tr2("战绩读取失败，已保留原文件","Could not read history; original file kept"))
		return
	list(t,0)

func result_text(t,r):
	if r.mode=="shared" and r.outcome:
		var first=t.tr2("红胜" if r.game==10 else "白胜","Red wins" if r.game==10 else "White wins")
		return first if r.outcome>0 else t.tr2("黑胜","Black wins")
	return t.tr2(["平","胜","负"],["Draw","Win","Loss"])[r.outcome]

func summary(t):
	var s=stats(rows)
	var n=s.w+s.l+s.d
	if not rows:return t.tr2("还没有战绩 · 完成对局后可在这里查看","No results yet · Finish a game to see it here")
	var a=t.tr2("%d 局 · %d 胜 %d 负 %d 平 · 胜率 %.1f%%","%d games · W %d  L %d  D %d · %.1f%% wins")%[n,s.w,s.l,s.d,100.0*s.w/maxi(1,n)]
	if s.shared:a+=t.tr2(" · 同屏 %d 局另计"," · %d shared excluded")%s.shared
	if t.game_id in t.net.SCORED:a+=t.tr2(" · 净分 %+d"," · Net %+d")%s.net
	if t.game_id==9:
		a+=t.tr2(" · 胡 %d 次 · 自摸率 %.1f%%"," · %d wins · %.1f%% self-draw")%[s.hu,100.0*s.draws/maxi(1,s.hu)]
		if s.unknown:a+=" *"
	return a

func describe(t,r):
	if r.game in [1,6]:
		var line=t.tr2("等级 %d : %d","Levels %d : %d")%r.levels
		if r.game==6:line+=t.tr2(" · 闲家 %d 分"," · Attack %d")%r.points
		return line
	if r.game>=10:return t.tr2("%d 步 · 复盘","%d moves · Replay")%r.line.size()
	var name=t.tr2(Rules.CN,Rules.EN)[r.region] if r.game==9 else t.tr2("%d 人","%d players")%r.count
	return name+t.tr2(" · %+d 分"," · %+d pts")%r.score

func list(t,index):
	var pages=maxi(1,ceili(rows.size()/6.0))
	page=clampi(index,0,pages-1)
	var items=[]
	for r in rows.slice(page*6,page*6+6):
		var mode=t.tr2("联机","LAN") if r.mode=="LAN" else t.tr2("同屏","Shared") if r.mode=="shared" else t.tr2("单机","Solo")
		var caption=r.date.left(16)+"  ·  "+mode+"  ·  "+result_text(t,r)+"\n"+describe(t,r)
		items.append([caption,detail.bind(t,r,0),t.JADE if r.outcome>0 else t.PANE if r.outcome<0 else t.SKY])
	if pages>1:
		items.append([t.tr2("上一页","Previous"),list.bind(t,page-1),t.PANE,page==0])
		items.append([t.tr2("下一页","Next"),list.bind(t,page+1),t.PANE,page==pages-1])
	var heading=t.title_of(t.game_id)+t.tr2(" · 历史战绩"," · History")
	if pages>1:heading+="  %d / %d"%[page+1,pages]
	t.dialog.present_grid(t,heading,summary(t),items,2,t.dialog.dismiss)

func detail(t,r,index):
	var back=list.bind(t,page)
	var buttons=[[t.tr2("返回","Back"),back,t.PANE],[t.tr2("删除此局","Delete"),confirm.bind(t,r),t.RED]]
	var body=r.date+" · "+result_text(t,r)+" · "+describe(t,r)
	if r.game>=10:
		body+="\n"+r.names[0]+"  vs  "+r.names[1]+" · "+r.reason[int(t.en)]
		buttons.append([t.tr2("逐步复盘","Replay"),start_review.bind(t,r),t.JADE])
	elif r.game==9:
		if not r.known:body+=t.tr2("\n旧版房主未记录胡牌明细","\nOlder host: win details unavailable")
		elif not r.hu:body+=t.tr2("\n本局未胡牌","\nNo winning hand")
		else:
			var h=r.hu[index]
			var unit=t.tr2("番","fan") if r.region==Rules.MCR else t.tr2("底分","base pts")
			body+="\n%d / %d · %s · %d %s"%[index+1,r.hu.size(),t.tr2("自摸","Self-draw") if h[0] else t.tr2("接炮","Discard win"),h[1],unit]
			body+="\n"+h[2+int(t.en)]
			if r.hu.size()>1:buttons.append([t.tr2("下次胡牌","Next win"),detail.bind(t,r,(index+1)%r.hu.size()),t.JADE])
	t.dialog.present(t,t.title_of(r.game),body,buttons,back)

func confirm(t,r):
	var back=detail.bind(t,r,0)
	var remove=func():
		var next=rows.duplicate()
		next.erase(r)
		if write_rows(r.game,next):rows=next
		else:t.notify(t.tr2("删除失败，已保留战绩","Delete failed; history kept"))
		list(t,page)
	t.dialog.present(t,t.tr2("删除此局战绩？","Delete this result?"),r.date+t.tr2(" · 无法撤销"," · Cannot be undone"),[[t.tr2("取消","Cancel"),back,t.PANE],[t.tr2("确认删除","Delete"),remove,t.RED]],back)

func start_review(t,r):
	var model=preload("res://chess.gd").new()
	model.variant=r.game
	model.preferred=r.first
	for i in 2:
		model.sit(r.names[i],str(i))
		model.seats[i].ready=true
	model.start()
	var frames=[model.board.duplicate()]
	var lines=[t.tr2("开局","Start")]
	for j in r.line.size():
		var m=int(r.line[j])
		var src=m%100
		var dst=int(m/100)%100
		var side=(r.first+j)%2
		if m<0 or m>=60000 or src>=model.board.size() or dst>=model.board.size() or src==dst or signi(model.board[src])!=model.sign_for(side):
			t.notify(t.tr2("棋谱不完整","Invalid replay"))
			return
		lines.append(model.move_text(model.board,m,r.names[side],model.ep)[int(t.en)])
		model.push_move(m)
		frames.append(model.board.duplicate())
	review=model.view(r.me)
	review.game_id=r.game
	review.phase=5
	review.history=true
	review.turn=-1
	review.frames=frames
	review.lines=lines
	review.replay=r.line
	review.result=result_text(t,r)
	review.entry=r
	previous_page=t.page
	t.dialog.dismiss()
	t.save()
	t.page="review"
	board_ui.flip=false
	seek(t,0)

func seek(t,index):
	var i=clampi(index,0,review.replay.size())
	board_ui.sliding=false
	if i and i==board_ui.frame+1:
		board_ui.begin_slide(review.frames[i-1],review.frames[i],review.replay[i-1])
		t.anim=0.0
	board_ui.frame=i
	board_ui.replay=review.frames[i]
	notation=review.lines[i]
	t.clear_ui()
	t.btn(t.tr2("返回战绩","History"),36,24,238,52,close_review.bind(t),t.PANE)
	var labels=t.tr2(["开局","上一步","下一步","终局"],["Start","Previous","Next","End"])
	for k in 4:
		var target=[0,i-1,i+1,review.replay.size()][k]
		t.btn(labels[k],990,337+k*74,218,54,seek.bind(t,target),t.JADE if k==2 else t.PANE).disabled=target==i or target<0 or target>review.replay.size()

func paint(t):
	t.box(304,14,672,53,t.NIGHT,9)
	t.box(973,155,255,465,t.NIGHT,12)
	t.box(37,506,267,64,t.NIGHT,9)
	board_ui.paint(t,review)
	t.mid(review.entry.reason[int(t.en)],980,247,241,17,t.CREAM)
	t.mid(notation,304,52,672,23,t.GOLD)
	t.mid(review.entry.date,25,550,290,18,t.CREAM)

func close_review(t):
	var entry=review.entry
	review={}
	t.go(previous_page)
	detail(t,entry,0)
