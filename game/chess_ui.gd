extends RefCounted
const EngineGame=preload("res://chess.gd")
var settings={"clock":0,"side":0,"undo":false,"shared":false}
var chosen=-1
var pressed=-1
var choices=[]
var frame=-1
var replay=[]
var flip=false
var sliding=false
var captured=0
var mover=0
var victim=-1
var rook_from=-1
var rook_to=-1
var landing={}

func duration(v):
	var src=int(v.last)%100
	var dst=int(v.last/100)%100
	return clampf(0.22+center(v,src).distance_to(center(v,dst))*0.00048,0.25,0.46)

func feedback(t,previous,v):
	landing={}
	if not sliding or not t.cfg.motion or t.cfg.eco:
		t.sfx.transition(previous,v,sliding)
		return
	landing={"old":previous,"view":v,"at":duration(v)}

func tick(t):
	if landing.is_empty():return
	if t.menu or t.covered or frame>=0 or not t.sfx.focused or t.sfx.paused:
		landing={}
		return
	if t.anim>=landing.at or chosen>=0:
		t.sfx.transition(landing.old,landing.view)
		landing={}

func reset(previous,v):
	landing={}
	chosen=-1
	pressed=-1
	choices=[]
	frame=-1
	replay=[]
	sliding=false
	if v.game_id in [10,11] and previous.get("game_id")==v.game_id and previous.hand==v.hand and previous.phase==1:
		begin_slide(previous.board,v.board,int(v.last))

# Use the confirmed position only. A refresh, reconnect, undo or new game
# must not move the previous piece again.
func begin_slide(before,after,last):
	sliding=false
	if last<0 or before.size() not in [64,90] or before.size()!=after.size():return
	var src=last%100
	var dst=int(last/100)%100
	if src>=before.size() or dst>=before.size() or not before[src] or after[src]:return
	mover=int(before[src])
	var side=signi(mover)
	if (side*int(last/10000) if last>=10000 else mover)!=after[dst]:return
	captured=int(before[dst])
	victim=dst
	rook_from=-1
	if before.size()==64:
		if absi(mover)==EngineGame.PAWN and not captured and src%8!=dst%8:
			victim=dst+8*side
			captured=int(before[victim])
		if absi(mover)==EngineGame.KING and absi(dst-src)==2:
			rook_from=src+(-4 if dst<src else 3)
			rook_to=src+signi(dst-src)
	sliding=true

func cycle(t,key):
	match key:
		"clock":settings.clock=(settings.clock+1)%4
		"side":settings.side=(settings.side+1)%3
		_:settings[key]=not settings[key]
	if t.page=="lobby":
		t.save()
		t.home()
	else:t.go("solo")

func settings_buttons(t,x,y,online):
	var clock_name=t.tr2(["不限时","5 分钟","10 分钟","10 分 + 5 秒"],["Untimed","5 min","10 min","10 + 5"])[settings.clock]
	var color_name=t.tr2(["先手","后手","随机"],["First","Second","Random"])[settings.side]
	if online:
		t.btn(clock_name,x,y,184,52,cycle.bind(t,"clock"),t.JADE)
		t.btn(color_name,x+194,y,184,52,cycle.bind(t,"side"))
		t.btn(t.tr2("悔棋 ","Undo ")+t.tr2("开" if settings.undo else "关","ON" if settings.undo else "OFF"),x+388,y,188,52,cycle.bind(t,"undo"))
	else:
		t.btn(t.tr2("同屏双人","Pass & play") if settings.shared else t.tr2("挑战人机","Play AI"),x,y,258,56,cycle.bind(t,"shared"),t.JADE)
		t.btn(clock_name,624,246,258,50,cycle.bind(t,"clock"),t.PANE,18)
		t.btn(color_name,896,246,258,50,cycle.bind(t,"side"),t.PANE,18)

func orient(v):
	if v.shared:return flip and v.phase==1 and v.turn!=v.first_side
	return flip!=(v.me!=v.first_side)

func center(v,k):
	var cn=v.game_id==10
	var w=9 if cn else 8
	if orient(v):k=v.board.size()-1-k
	var unit=59 if cn else 74
	return Vector2(640+(k%w-(w-1)*0.5)*unit,392+(int(k/w)-(4.5 if cn else 3.5))*unit)

func tap(t,v,pos,down):
	if (v.turn!=v.me and not v.shared) or choices or pos.x<330 or pos.x>950:return
	var k=-1
	for i in v.board.size():
		var delta=pos-center(v,i)
		var half=29.5 if v.game_id==10 else 37.0
		if delta.x>=-half and delta.x<half and delta.y>=-half and delta.y<half:
			k=i
			break
	if k<0:return
	if down:pressed=k
	elif pressed==k or pressed<0:return
	if v.moves.any(func(m):return int(m)%100==k) or (v.game_id==10 and v.board[k]==(7 if v.turn==v.first_side else -7)):
		if chosen!=k:t.pick_feedback(true)
		chosen=k
		return
	if chosen<0:return
	for move in v.moves:
		if int(move)%10000==chosen+k*100:choices.append(int(move))
	if choices.size()==1:t.cmd("move",choices[0])
	elif choices:t.table_ui()
	elif v.game_id==10 and absi(v.board[chosen])==EngineGame.CANNON:
		var count=between(v.board,chosen,k)
		if count<0:t.notify(t.tr2("炮只能沿横线或竖线移动","Cannons move in straight lines"))
		elif not v.board[k] and count:t.notify(t.tr2("炮不能越子落在空位","Cannot jump to an empty point"))
		elif v.board[k] and count!=1:t.notify(t.tr2("吃子必须恰好隔一个炮架","Capture over exactly one screen"))
		else:t.notify(t.tr2("这步会让己方将帅受攻或照面","This move leaves your general in check"))
	else:chosen=-1

func between(board,src,dst):
	if src%9!=dst%9 and src/9!=dst/9:return -1
	var step=signi(dst-src)*(9 if src%9==dst%9 else 1)
	var count=0
	if step:
		for k in range(src+step,dst,step):
			if board[k]:count+=1
	return count

func rotate(t):
	flip=not flip
	t.table_ui()

func resign(t):
	var revision=t.net.rev
	var send=func():
		t.dialog.dismiss()
		if revision==t.net.rev:t.cmd("resign")
	t.dialog.present(t,t.tr2("确认认输？","Resign?"),t.tr2("本局将立即结束","The game will end."),[[t.tr2("取消","Cancel"),t.dialog.dismiss,t.PANE],[t.tr2("认输","Resign"),send,t.RED]],t.dialog.dismiss)

func seek(t,index):
	var v=t.current
	var previous=frame if frame>=0 else v.replay.size()
	var before=replay if frame>=0 else v.board
	var model=EngineGame.new()
	model.variant=int(v.game_id)
	for i in 2:
		model.sit(str(i),str(i))
		model.seats[i].ready=true
	model.start()
	frame=clampi(index,0,v.replay.size())
	for j in frame:model.push_move(int(v.replay[j]))
	replay=model.board
	sliding=false
	if frame==previous+1:
		begin_slide(before,replay,int(v.replay[frame-1]))
		t.anim=0.0
	t.table_ui()

func controls(t,v):
	if v.phase==5:
		var step=frame if frame>=0 else v.replay.size()
		for i in 3:t.btn(t.tr2(["开局","上一步","下一步"],["Start","Previous","Next"])[i],990,354+74*i,218,54,seek.bind(t,[0,step-1,step+1][i]),t.JADE)
		return
	t.btn(t.tr2("自动翻面","Auto flip") if v.shared else t.tr2("翻转棋盘","Flip board"),58,537,219,50,rotate.bind(t),t.JADE if flip else t.PANE)
	if choices:
		for m in choices:
			var j=int(m/10000)-2
			t.btn(t.tr2(["升后","升车","升象","升马"],["Queen","Rook","Bishop","Knight"])[j],990,328+69*j,218,53,t.cmd.bind("move",m),t.GOLD)
		return
	if v.offer!="" and v.offered_by!=v.me:
		t.btn(t.tr2("同意","Accept"),990,370,218,57,t.cmd.bind("accept"),t.JADE)
		t.btn(t.tr2("拒绝","Decline"),990,445,218,57,t.cmd.bind("decline"),t.RED)
		return
	t.btn(t.tr2("悔棋","Undo"),990,361,218,53,t.cmd.bind("undo"),t.PANE).disabled=not v.takebacks or v.last<0 or v.offer!=""
	t.btn(t.tr2("申请和棋","Claim draw") if v.claim and (v.turn==v.me or v.shared) else t.tr2("提和","Offer draw"),990,428,218,53,t.cmd.bind("claim" if v.claim and (v.turn==v.me or v.shared) else "draw"),t.SKY).disabled=v.offer!=""
	t.btn(t.tr2("认输","Resign"),990,495,218,53,resign.bind(t),t.RED)

const ICONS=[
	[],
	["00011000","00111100","00011000","01111110","01111110","00111100","01111110","11111111"],
	["10011001","11011011","11111111","01111110","00111100","00111100","01111110","11111111"],
	["11011011","11111111","01111110","00111100","00111100","00111100","01111110","11111111"],
	["00011000","00110100","01101110","01111110","00111100","00011000","01111110","11111111"],
	["00100100","00111110","01101110","11111110","11001110","00011110","00111110","11111111"],
	["00000000","00011000","00111100","00111100","00011000","00111100","01111110","11111111"]]

func draw_piece(t,p,token,lit=false):
	var skin=t.skins.xiangqi
	var ink=skin.red if token>0 else skin.black
	var disc=skin.paper if token>0 else skin.disc
	t.draw_circle(p+Vector2(0,3),26,skin.grid.darkened(0.35))
	t.draw_circle(p,26,disc)
	t.draw_arc(p,25,PI,TAU,32,disc.lightened(0.45),2)
	t.draw_arc(p,22,0,TAU,48,ink,2)
	t.mid(EngineGame.PIECES[int(token>0)][absi(token)],p.x-25,p.y+10,50,29,ink)
	piece_glint(t,p,token,lit,skin.foil)

func piece_glint(t,p,token,lit,foil):
	var slot=token+roundi(p.x/35.0)+roundi(p.y/19.0)*7
	t.skins.shimmer(t,p+Vector2(17,-18),foil,slot,lit,0.86)

func move_path(v,src,dst,token):
	var a=center(v,src)
	var b=center(v,dst)
	var path=PackedVector2Array([a])
	if absi(token)==EngineGame.KNIGHT and v.game_id==10:
		# The first leg is the square that must be clear for a horse to move.
		var d=b-a
		path.append(a+Vector2(d.x/2,0) if absf(d.x)>absf(d.y) else a+Vector2(0,d.y/2))
	path.append(b)
	return path

func trace_move(t,path,screen_near_target):
	var end=path[-1]
	var direction=path[-2].direction_to(end)
	var tip=end-direction*(91 if screen_near_target else 34)
	for i in range(1,path.size()):
		var a=path[i-1]
		var b=path[i]
		var count=maxi(1,roundi(a.distance_to(b)/12))
		for j in count:
			var dot=a.lerp(b,float(j)/count)
			if dot.distance_to(end)>34:t.spark(dot,2)
	for k in 3:
		for side in [-1,1]:
			t.spark(tip-direction*4*k+direction.orthogonal()*side*4*k,2,t.CREAM)
	t.brackets(path[0],13,t.SKY)
	t.brackets(end,28)

func western_piece(t,p,token,lit=false):
	var skin=t.skins.chess
	var pattern=ICONS[absi(token)]
	for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		t.pixels(pattern,p.x-24+d.x*2,p.y-24+d.y*2,6,skin.dark if token>0 else skin.white)
	t.pixels(pattern,p.x-24,p.y-24,6,skin.white if token>0 else skin.dark)
	t.draw_rect(Rect2(p.x-21,p.y+19,42,3),skin.dark.lightened(0.29) if token<0 else skin.white.darkened(0.21))
	piece_glint(t,p,token,lit,skin.foil)

func slide_position(path,progress):
	var length=path[0].distance_to(path[1])
	if path.size()==2:return path[0].lerp(path[1],progress)
	var distance=progress*(length+path[1].distance_to(path[2]))
	if distance<length:return path[0].move_toward(path[1],distance)
	return path[1].move_toward(path[2],distance-length)

func paint(t,v):
	var cn=v.game_id==10
	var a=replay if frame>=0 else v.board
	var last=int(v.last if frame<0 else v.replay[frame-1] if frame else -1)
	var wood=t.skins.xiangqi.wood
	var dark=t.skins.xiangqi.grid
	var dst=-1
	var progress=1.0
	var path=PackedVector2Array()
	t.box(326,80,628,624,t.NIGHT,14)
	if cn:
		t.box(337,91,606,601,wood,9)
		for y in 10:t.draw_line(center(v,y*9),center(v,y*9+8),dark,2)
		for x in 9:
			t.draw_line(center(v,x),center(v,36+x),dark,2)
			t.draw_line(center(v,45+x),center(v,81+x),dark,2)
			if x in [0,8]:t.draw_line(center(v,x),center(v,81+x),dark,2)
		for k in [3,66]:
			t.draw_line(center(v,k),center(v,k+20),dark,2)
			t.draw_line(center(v,k+2),center(v,k+18),dark,2)
		t.mid("楚 河                汉 界",355,402,570,26,dark)
	else:
		for k in a.size():
			var p=center(v,k)
			var base=t.skins.chess.shade if (k%8+int(k/8))%2 else t.skins.chess.light
			t.draw_rect(Rect2(p-Vector2(37,37),Vector2(74,74)),base)
	if last>=0:
		var src=last%100
		dst=int(last/100)%100
		path=move_path(v,src,dst,a[dst])
		var step=signi(dst-src)*(1 if int(dst/9)==int(src/9) else 9)
		trace_move(t,path,cn and absi(a[dst])==EngineGame.CANNON and a[dst-step]!=0)
		if sliding and t.cfg.motion and not t.cfg.eco and chosen<0:
			var travel=duration(v) if frame<0 else clampf(0.22+path[0].distance_to(path[-1])*0.00048,0.25,0.46)
			progress=smoothstep(0.0,travel,t.anim)
	for k in a.size():
		var p=center(v,k)
		var token=int(a[k])
		if progress<1.0:
			if k==dst:token=0
			if k==victim:token=captured
			if rook_from>=0 and k==rook_to:token=0
		if token:
			if cn:draw_piece(t,p,token,k==chosen or k==dst)
			else:western_piece(t,p,token,k==chosen or k==dst)
		if chosen==k:t.draw_arc(p,29,0,TAU,48,t.SKY,4)
		if cn and chosen>=0 and chosen!=k and absi(a[chosen])==EngineGame.CANNON and token and between(a,chosen,k)==0:
			t.draw_arc(p,28,0,TAU,48,t.GOLD,4)
		if chosen>=0 and v.moves.any(func(m):return int(m)%10000==chosen+k*100):
			if token:t.draw_arc(p,28,0,TAU,48,t.RED,5)
			else:t.draw_circle(p,9,Color("125c50"))
	if progress<1.0:
		var pos=slide_position(path,progress)
		if absi(mover) in [EngineGame.CANNON,EngineGame.KNIGHT]:pos.y-=16*sin(PI*progress)
		if cn:draw_piece(t,pos,mover,true)
		else:
			if rook_from>=0:western_piece(t,center(v,rook_from).lerp(center(v,rook_to),progress),a[rook_to])
			western_piece(t,pos,mover)
	if frame<0 and sliding and dst>=0 and progress>=1.0 and chosen<0 and (captured or v.checked):
		var foil=t.skins.xiangqi.foil if cn else t.skins.chess.foil
		t.skins.burst(t,center(v,dst),t.anim-duration(v),Vector2(24,24),foil,v.checked)
	for i in 2:
		var y=169+i*161
		t.box(37,y,267,130,t.RED if not v.seats[i].online else t.GOLD if v.turn==i else t.NIGHT,9)
		t.box(42,y+5,257,120,t.INK,7)
		var side=t.tr2("红" if cn else "白","Red" if cn else "White") if i==v.first_side else t.tr2("黑","Black")
		t.mid(side+" · "+v.seats[i].name,43,y+43,255,21,t.CREAM)
		if not v.seats[i].online:
			t.mid(t.offline(v.seats[i]),43,y+67,255,17,Color("ff8470"))
		if v.get("history",false):
			var label=t.tr2("先手","First") if i==v.first_side else t.tr2("后手","Second")
			t.mid(label,42,y+96,257,23,t.GOLD)
			continue
		var ms=int(v.clocks[i])
		if i==v.turn and not t.net.solo_paused:ms=maxi(0,ms-Time.get_ticks_msec()+t.net.synced_at)
		t.mid("%02d:%02d"%[int(ms/60000),int(ms/1000)%60] if v.clock_mode else t.tr2("不限时","Untimed"),42,y+96,257,29,t.GOLD)
	var status=v.result if v.phase==5 else t.tr2("将军！","Check!") if v.checked else t.tr2("轮到你","Your turn") if v.turn==v.me or v.shared else t.tr2("对方思考中","Thinking…")
	if v.turn>=0 and not v.seats[int(v.turn)].online:status=t.action_label(v,int(v.turn))
	t.mid(status,963,215,295,22,t.GOLD)
	if v.phase==5:t.mid("%d / %d"%[v.replay.size() if frame<0 else frame,v.replay.size()],976,280,260,24)
	elif v.offer!="":t.mid(t.tr2("请求悔棋","Undo request") if v.offer=="undo" else t.tr2("请求和棋","Draw offer"),976,280,260,21)
	elif choices:t.mid(t.tr2("选择升变","Promotion"),976,280,260,21)
	elif cn and chosen>=0 and absi(a[chosen])==EngineGame.CANNON:
		t.mid(t.tr2("绿点可走 · 红圈可吃","Green: move · Red: take"),965,277,286,19)
		t.mid(t.tr2("金圈是炮架，不可越子走空位","Gold: screen · No empty jumps"),960,310,296,17,t.GOLD)
