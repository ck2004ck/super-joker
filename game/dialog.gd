extends "res://art.gd"

var holder=Control.new()
var shade=ColorRect.new()
var heading=""
var detail=""
var cancel=Callable()
var progress=-1.0
var tween:Tween
var grid=false
var local_options=false
var curve=[]
var replay={}
var seat_start=0
var shield=false
var selected_mask=0
var cover_page=0
var card_positions=[]
var cover_clock=0
var cover_title=""
const P=preload("res://protection.gd")

func offer(t,reset=true):
	var o=t.current.offer
	if reset:
		selected_mask=P.mask(o)|(3<<52)
		cover_page=0
	var rev=t.net.rev
	var send=func(yes):
		if rev!=t.net.rev or not shield:return
		dismiss()
		t.cmd("protect" if yes else "pass_cover",selected_mask if o.mode==P.COVER else 0)
	var name=t.tr2("主池","Main pot") if not o.pool else t.tr2("边池 %d","Side pot %d")%o.pool
	cover_title=(t.tr2("全下保险","All-in insurance") if o.mode==P.COVER else t.tr2("EV 提前结算","EV cashout"))+" · "+name
	present(t,cover_title,t.tr2("底池 %d · 权益 %.2f%%","Pot %d · Equity %.2f%%")%[o.amount,o.equity*100],[],send.bind(false))
	grid=true
	shield=true
	four_color=t.four_color
	cover_clock=t.net.until
	holder.get_child(0).position=Vector2(404,-239)
	button(t,t.tr2("拒绝","Decline"),-448,166,250,send.bind(false),PANE,20)
	var accept=button(t,t.tr2("接受","Accept"),-184,166,632,send.bind(true),JADE,20)
	if o.mode==P.EV:
		detail+=t.tr2(" · 费率 %d%% · 费用 %d"," · Fee %d%% · Cost %d")%[o.fee,o.cost]
		button(t,t.tr2("锁定到账  %d","Lock in  %d")%o.credit,-420,-80,840,send.bind(true),t.GOLD,26)
		button(t,t.tr2("接受后本池最终派奖转给系统 · 超时自动拒绝","System receives this pot's final payout · Timeout declines"),-420,28,840,func():pass,t.INK,18).disabled=true
		return
	var cards=o.loss+o.tie
	var pages=ceili(cards.size()/10.0)
	for i in mini(10,cards.size()-10*cover_page):
		var c=int(cards[cover_page*10+i])
		var x=-386+i*78
		var on=bool(selected_mask&(1<<c))
		card_positions.append([c,x,on])
		var b=Button.new()
		b.flat=true
		b.position=Vector2(x-35,-144)
		b.size=Vector2(70,90)
		holder.add_child(b)
		b.pressed.connect(toggle_card.bind(t,c))
		button(t,t.tr2("反超","Loss") if c in o.loss else t.tr2("平分","Tie"),x-35,-50,70,toggle_card.bind(t,c),t.JADE if on else t.PANE,15)
	if pages>1:button(t,"›",-386+10*78-25,-97,70,more.bind(t,pages),t.SKY,27)
	for j in 4:
		button(t,"%d%%"%((j+1)*25),-438+j*220,24,210,fraction.bind(t,j),t.GOLD if selected_mask>>52==j else t.PANE,19)
	var q=P.quote(o,selected_mask)
	accept.disabled=q.is_empty()
	accept.text=t.tr2("选择补牌","Select outs") if q.is_empty() else t.tr2("投保 %d · 平分赔 %d · 保费 %d","Cover %d · Tie pays %d · Premium %d")%[q.cover,int(q.cover/2),q.cost]
	detail+=t.tr2(" · 下张牌生效 · 上限 %d · 独立虚拟账本"," · Next card only · Cap %d · Separate play balance")%o.cap

func more(t,pages):
	cover_page=(cover_page+1)%pages
	offer(t,false)

func toggle_card(t,c):
	selected_mask^=1<<c
	offer(t,false)

func fraction(t,j):
	selected_mask=(selected_mask&((1<<52)-1))|(j<<52)
	offer(t,false)

func _process(_dt):
	if shield:queue_redraw()


func setup(t):
	bg.free()
	face=t.face
	skins=t.skins
	visible=false
	shade.color=Color("071417af")
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.position=Vector2(-5000,-5000)
	shade.size=Vector2(10000,10000)
	shade.show_behind_parent=true
	holder.theme=t.ui
	add_child(holder)
	position=Vector2(640,360)

func dismiss():
	local_options=false
	shield=false
	curve=[]
	replay={}
	card_positions.clear()
	grid=false
	visible=false
	cancel=Callable()
	if tween:tween.kill()
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()

func button(t,text,x,y,w,action,col,size):
	var b=t.btn(text,0,0,w,56,action,col,size)
	b.reparent(holder,false)
	b.position=Vector2(x,y)
	return b

func present(t,title,body,buttons,on_cancel=Callable(),bar=-1.0):
	var animate=not visible and t.cfg.motion and not t.cfg.eco
	dismiss()
	cancel=on_cancel
	heading=title
	detail=body
	progress=bar
	visible=true
	scale=Vector2.ONE
	if animate:
		scale=Vector2.ONE*0.89
		tween=create_tween()
		tween.tween_property(self,"scale",Vector2.ONE,0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if cancel.is_valid():
		button(t,"×",292,-125,50,cancel,RED,27)
	if buttons.size()>0:
		var step=672.0/buttons.size()
		for i in buttons.size():
			var spec=buttons[i]
			button(t,spec[0],-328+i*step,68,step-16,spec[1],spec[2],20)
	queue_redraw()

func present_grid(t,title,body,items,columns,on_cancel,confirm=Callable()):
	present(t,title,body,[],on_cancel)
	grid=true
	for child in holder.get_children():child.position=Vector2(404,-239)
	var step=936.0/columns
	for i in items.size():
		var item=items[i]
		var b=button(t,item[0],-461+(i%columns)*step,-142+int(i/columns)*68,step-14,item[1],item[2],19)
		b.disabled=item.size()>3 and item[3]
		b.clip_text=true
	button(t,t.tr2("返回","Back"),-461,175,240 if confirm.is_valid() else 922,on_cancel,PANE,20)
	if confirm.is_valid():button(t,t.tr2("应用并同步","Apply to room"),-203,175,664,confirm,JADE,21)

func _draw():
	if grid:
		box(-492,-256,984,532,Color("0b161ac9"),16)
		box(-492,-266,984,532,PANE,16)
		box(-485,-259,970,518,NIGHT,14)
		box(-478,-252,956,504,INK,11)
		mid(heading,-450,-202,900,30,GOLD)
		if curve:
			box(-452,-132,904,126,NIGHT)
			var pts=preload("res://history.gd").curve_points(curve,864,95)
			for j in pts.size():pts[j]+=Vector2(-432,-117)
			draw_line(Vector2(-432,pts[0].y),Vector2(432,pts[0].y),PANE,2)
			draw_polyline(pts,Color("72e8a4"),4)
		if replay:
			for j in replay.mine.size():card(int(replay.mine[j]),-376+73*j,-61,0.71)
			for row in 2:
				var cards=replay.board if row==0 else replay.board_b
				for j in cards.size():card(int(cards[j]),-176+59*j,-109+68*row,0.50)
			for j in mini(6,replay.seats.size()-seat_start):
				var i=seat_start+j
				var p=replay.seats[i]
				var x=-447+450*(j%2)
				var y=-4+36*int(j/2)
				label(p.name+"   %d / %d"%[p.stack,p.bet],x,y,17,GOLD if i==replay.turn else CREAM if p.active else DIM,302)
				for k in p.cards.size():card(int(p.cards[k]),x+325+29*k,y-7,0.26)
		if shield:
			pixels(["111111111","100010001","100111001","100010001","010000010","001000100","000111000"],-423,-235,5,GOLD)
			mid("%d s"%maxi(0,ceili((cover_clock-Time.get_ticks_msec())/1000.0)),250,-202,139,23,GOLD)
			for row in card_positions:card(row[0],row[1],-101,0.66,0,row[2],1,not row[2])
		mid(detail,-454,-164,908,17,CREAM)
		return
	box(-364,-146,728,314,Color("0b161ac9"),16)
	box(-364,-155,728,310,PANE,16)
	box(-358,-149,716,298,NIGHT,13)
	box(-350,-141,700,282,INK,10)
	mid(heading,-284,-81,568,31,GOLD)
	var lines=detail.split("\n")
	for i in lines.size():
		mid(lines[i],-334,(-32 if progress>=0 else -5)-(lines.size()-1)*14+i*28,668,19,CREAM)
	if progress>=0:
		box(-292,14,584,26,NIGHT)
		var filled=int(36*clampf(progress,0,1))
		for j in filled:draw_rect(Rect2(-287+16*j,19,14,16),JADE.lightened(0.24))
