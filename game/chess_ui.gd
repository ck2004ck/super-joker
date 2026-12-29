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
const TRAIL=Color("6ff5eb")
const TRAIL_INK=Color("103a43")

func reset(previous,v):
	chosen=-1
	pressed=-1
	choices=[]
	frame=-1
	replay=[]
	sliding=false
	if v.game_id==10 and previous.get("game_id")==10 and previous.hand==v.hand and previous.phase==1:
		begin_slide(previous.board,v.board,int(v.last))

# Use the confirmed position only. A refresh, reconnect, undo or new game
# must not move the previous piece again.
func begin_slide(before,after,last):
	sliding=false
	if last<0 or before.size()!=90 or after.size()!=90:return
	var src=last%100
	var dst=int(last/100)
	if src>=90 or dst>=90 or not before[src] or after[src] or before[src]!=after[dst]:return
	captured=before[dst]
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
	if v.game_id==10 and frame==previous+1:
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

func draw_piece(t,p,token,dark):
	var ink=Color("bc3129") if token>0 else t.NIGHT
	t.draw_circle(p+Vector2(0,3),26,dark)
	t.draw_circle(p,26,t.CREAM)
	t.draw_arc(p,22,0,TAU,48,ink,2)
	t.mid(EngineGame.PIECES[int(token>0)][absi(token)],p.x-25,p.y+10,50,29,ink)

func move_path(v,src,dst,token):
	var a=center(v,src)
	var b=center(v,dst)
	var path=PackedVector2Array([a])
	if absi(token)==EngineGame.KNIGHT:
		# The first leg is the square that must be clear for a horse to move.
		var d=b-a
		path.append(a+Vector2(d.x/2,0) if absf(d.x)>absf(d.y) else a+Vector2(0,d.y/2))
	path.append(b)
	return path

func trace_move(t,path,screen_near_target):
	var end=path[-1]
	var direction=path[-2].direction_to(end)
	var tip=end-direction*(90 if screen_near_target else 31)
	var wing=direction.orthogonal()*7
	var base=tip-direction*10
	var head=PackedVector2Array([base+wing,tip,base-wing])
	var line=path.duplicate()
	line[0]=path[0].move_toward(path[1],10)
	line[-1]=end-direction*28
	for outline in [true,false]:
		var color=TRAIL_INK if outline else TRAIL
		var width=7 if outline else 3
		t.draw_polyline(line,color,width,true)
		t.draw_polyline(head,color,width,true)
		t.draw_arc(path[0],10,0,TAU,32,color,width,true)
		t.draw_arc(end,28,0,TAU,64,color,width,true)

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
	var wood=Color("f0c18c")
	var dark=Color("59372a")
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
		if last>=0:
			var src=last%100
			dst=int(last/100)
			path=move_path(v,src,dst,a[dst])
			var step=signi(dst-src)*(1 if int(dst/9)==int(src/9) else 9)
			# Keep the arrowhead visible even when a cannon jumps a screen
			# immediately adjacent to the captured piece.
			trace_move(t,path,absi(a[dst])==EngineGame.CANNON and a[dst-step]!=0)
			if sliding and t.cfg.motion and not t.cfg.eco and chosen<0:
				var duration=clampf(0.15+path[0].distance_to(path[-1])*0.00045,0.18,0.34)
				progress=smoothstep(0.0,duration,t.anim)
	for k in a.size():
		var p=center(v,k)
		if not cn:
			var lit=last>=0 and k in [last%100,int(last/100)%100]
			var base=Color("498876") if (k%8+int(k/8))%2 else Color("f3e7cc")
			t.draw_rect(Rect2(p-Vector2(37,37),Vector2(74,74)),t.GOLD if lit else base)
		var token=captured if k==dst and progress<1.0 else int(a[k])
		if token:
			if cn:
				draw_piece(t,p,token,dark)
			else:
				var pattern=ICONS[absi(token)]
				for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
					t.pixels(pattern,p.x-24+d.x*2,p.y-24+d.y*2,6,t.NIGHT if token>0 else t.CREAM)
				t.pixels(pattern,p.x-24,p.y-24,6,t.CREAM if token>0 else t.NIGHT)
		if chosen==k:t.draw_arc(p,29,0,TAU,48,t.SKY,4)
		if cn and chosen>=0 and chosen!=k and absi(a[chosen])==EngineGame.CANNON and token and between(a,chosen,k)==0:
			t.draw_arc(p,28,0,TAU,48,t.GOLD,4)
		if chosen>=0 and v.moves.any(func(m):return int(m)%10000==chosen+k*100):
			if token:t.draw_arc(p,28,0,TAU,48,t.RED,5)
			else:t.draw_circle(p,9,Color("125c50"))
	if progress<1.0:draw_piece(t,slide_position(path,progress),a[dst],dark)
	for i in 2:
		var y=169+i*161
		t.box(37,y,267,130,t.GOLD if v.turn==i else t.NIGHT,9)
		t.box(42,y+5,257,120,t.INK,7)
		var side=t.tr2("红" if cn else "白","Red" if cn else "White") if i==v.first_side else t.tr2("黑","Black")
		t.mid(side+" · "+v.seats[i].name,43,y+43,255,21,t.CREAM)
		var ms=int(v.clocks[i])
		if i==v.turn and not t.net.solo_paused:ms=maxi(0,ms-Time.get_ticks_msec()+t.net.synced_at)
		t.mid("%02d:%02d"%[int(ms/60000),int(ms/1000)%60] if v.clock_mode else t.tr2("不限时","Untimed"),42,y+96,257,29,t.GOLD)
	var status=v.result if v.phase==5 else t.tr2("将军！","Check!") if v.checked else t.tr2("轮到你","Your turn") if v.turn==v.me or v.shared else t.tr2("对方思考中","Thinking…")
	t.mid(status,963,215,295,22,t.GOLD)
	if v.phase==5:t.mid("%d / %d"%[v.replay.size() if frame<0 else frame,v.replay.size()],976,280,260,24)
	elif v.offer!="":t.mid(t.tr2("请求悔棋","Undo request") if v.offer=="undo" else t.tr2("请求和棋","Draw offer"),976,280,260,21)
	elif choices:t.mid(t.tr2("选择升变","Promotion"),976,280,260,21)
	elif cn and chosen>=0 and absi(a[chosen])==EngineGame.CANNON:
		t.mid(t.tr2("绿点可走 · 红圈可吃","Green: move · Red: take"),965,277,286,19)
		t.mid(t.tr2("金圈是炮架，不可越子走空位","Gold: screen · No empty jumps"),960,310,296,17,t.GOLD)
