extends RefCounted
const DEFAULTS={"tips":true,"peek":false,"guard":false,"awake":true,"delay":3,"four_color":true,"bb_mode":false,"buzz":false,"pre_sizes":[20,25,30,40],"post_sizes":[25,33,50,75,100]}
const DELAYS=[0,1,3,5,10]
const PRE=[20,22,25,28,30,35,40,50,60,80]
const POST=[20,25,33,40,50,60,66,75,80,100,125,150,200]
var peeking=false
var hint=""
var queue=""
var target=0
var source=-1
var flight=0
var paid=0
var hand=-1
var street=-1

func options(t,tab=""):
	var rows=[]
	if tab=="safety":
		var keys=["peek","guard","tips","awake"]
		var labels=t.tr2(["按住看底牌","超过一半筹码需确认","牌型与补牌提示","对局屏幕常亮"],["Hold to peek","Confirm over 50%","Hand & draw hints","Keep awake in play"])
		for j in keys.size():
			var k=keys[j]
			rows.append([labels[j]+" · "+(t.tr2("开","On") if t.cfg[k] else t.tr2("关","Off")),change.bind(t,k),t.JADE if t.cfg[k] else t.PANE])
	elif tab=="":
		var delay=t.cfg.delay
		rows.append([t.tr2("下一手 · ","Next hand · ")+(str(delay)+" s" if delay else t.tr2("手动","Manual")),change.bind(t,"delay"),t.SKY])
		rows.append([t.tr2("四色牌","Four colors") if t.cfg.four_color else t.tr2("经典双色","Classic suits"),change.bind(t,"four_color"),t.JADE])
		rows.append([t.tr2("显示单位 · ","Display · ")+(t.tr2("大盲注","BB") if t.cfg.bb_mode else t.tr2("筹码","Chips")),change.bind(t,"bb_mode"),t.SKY])
		if t.sfx.touch.supported():rows.append([t.sfx.touch.label(t),vibration.bind(t),t.JADE if t.cfg.buzz else t.PANE])
		rows.append([t.tr2("翻牌前快捷下注","Preflop sizes"),options.bind(t,"pre_sizes"),t.PANE])
		rows.append([t.tr2("翻牌后快捷下注","Postflop sizes"),options.bind(t,"post_sizes"),t.PANE])
		rows.append([t.tr2("隐私、提示与防误触","Privacy & safety"),options.bind(t,"safety"),t.GOLD])
	else:
		for i in t.cfg[tab].size():
			rows.append(["#%d   ·   "%(i+1)+size_text(t,tab,t.cfg[tab][i]),change.bind(t,tab,i),t.SKY])
		rows.append([t.tr2("恢复默认","Reset"),change.bind(t,tab,-1),t.JADE])
	var note=t.tr2("轻触切换 · 自动发牌由房主控制 · 手输金额始终为筹码","Tap to cycle · Host controls next deal · Enter amounts in chips")
	if tab=="pre_sizes":note=t.tr2("大盲为 10 时，2.5 倍表示加注到 25，已投入的筹码算在内","At a big blind of 10, 2.5BB means raise to 25, including chips already bet")
	t.dialog.present_grid(t,t.tr2("牌桌偏好","Table preferences"),note,rows,2,t.dialog.dismiss if tab=="" else options.bind(t))

func vibration(t):
	t.sfx.touch.cycle(t)
	options(t)

func change(t,k,i=-1):
	var tab="safety" if k in ["peek","guard","tips","awake"] else ""
	if k=="delay":t.cfg.delay=DELAYS[(DELAYS.find(t.cfg.delay)+1)%DELAYS.size()]
	elif k in ["pre_sizes","post_sizes"]:
		tab=k
		var vals=PRE if k=="pre_sizes" else POST
		if i<0:t.cfg[k]=DEFAULTS[k].duplicate()
		else:t.cfg[k][i]=vals[(vals.find(t.cfg[k][i])+1)%vals.size()]
	else:t.cfg[k]=not t.cfg[k]
	t.prefs.set_value("options",k,t.cfg[k])
	t.prefs.save(t.prefs_path)
	t.four_color=t.cfg.four_color
	peeking=false
	t.wake()
	if not t.menu:t.table_ui()
	options(t,tab)

static func size_text(t,tab,n):
	if tab!="pre_sizes":return str(n)+"%"
	return String.num(n/10.0,1).trim_suffix(".0")+t.tr2("倍大盲","BB")

static func amount(v,bet,n):
	var after=v.pot+v.target-bet
	var total=roundi(v.bb*n/10.0) if v.phase==1 else int(v.target)+roundi(after*(1.0/3 if n==33 else 2.0/3 if n==66 else n/100.0))
	return clampi(total,mini(v.min,v.ceiling),v.ceiling)

func sizes(t,v,bet,slider):
	var tab="pre_sizes" if v.phase==1 else "post_sizes"
	var targets={}
	for n in t.cfg[tab]:
		var value=amount(v,bet,n)
		var label=size_text(t,tab,n)
		if v.style==t.H.SHORT:label=label.replace("大盲","庄盲")
		# A prior raise or a short stack can make a preset impossible.
		if v.phase==1 and value!=roundi(v.bb*n/10.0):
			if targets.has(value):continue
			label=t.tr2("到 ","To ")+str(value)
		targets[value]=label
	var w=375.0/maxi(1,targets.size())
	var j=0
	for value in targets:
		var label=targets[value]
		var size=16
		while size>12 and t.face.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w-27:size-=1
		t.btn(label,552+w*j,621,w-7,43,t.select_raise.bind(slider,value),t.JADE,size)
		j+=1

func preselect(t,op):
	queue="" if queue==op else op
	target=t.current.target
	hand=t.current.hand
	street=t.current.phase
	t.table_ui()

func actions(t,v,p):
	if not p.active or not p.chips or v.auto or v.style>=5 and v.style not in [6,7,8,9]:return
	var cost=int(v.target-p.bet)
	var labels=t.tr2(["过牌或弃牌","自动过牌","跟注 ","弃牌"],["Check / fold","Check","Call ","Fold"])
	for i in 4:
		var key=["safe","check","call","fold"][i]
		var on=queue==key
		t.btn(("✓ " if on else "")+labels[i]+(str(cost) if i==2 else ""),40+302*i,634,286,58,preselect.bind(t,key),t.JADE if on else t.PANE,19).disabled=(i==2 and (cost<=0 or cost>=p.chips or (t.cfg.guard and cost*2>p.chips))) or (i==1 and cost>0)

func observe(t,old,v):
	peeking=false
	hint=describe(t,v)
	var changed=old.get("turn")!=v.turn or old.get("hand")!=v.hand or old.get("phase")!=v.phase
	if changed:
		source=int(old.get("turn",-1)) if old.get("hand")==v.hand else -1
		paid=0
		if source>=0 and source<v.seats.size() and old.phase!=5:
			var p=v.seats[source]
			paid=p.get("last_paid",p.total)-old.seats[source].total if v.phase==5 else p.total-old.seats[source].total
		flight=Time.get_ticks_msec()
	if v.get("running_out",false) or v.hand!=hand or v.phase!=street or v.auto or v.get("paused",false) or not v.seats[int(v.me)].active or (queue in ["call","check"] and target!=v.target):queue=""

func execute(t,v):
	if queue=="" or v.turn!=v.me:return
	var op=queue
	queue=""
	var p=v.seats[int(v.me)]
	if op=="call" and (target!=v.target or v.target-p.bet>=p.chips or (t.cfg.guard and 2*(v.target-p.bet)>p.chips)):return
	if op=="check" and v.target!=p.bet:return
	t.cmd("fold" if op=="fold" or (op=="safe" and v.target>p.bet) else "call")

func hidden(t):
	return t.covered or (t.cfg.peek and not peeking and not t.current.get("observer",false))

func describe(t,v):
	if v.get("observer",false) or v.phase not in [2,3,4] or v.board.size()<3 or v.board_b:return ""
	var me=v.seats[int(v.me)]
	if not me.active or me.cards.size()!=2:return ""
	var cards=(v.board+me.cards).map(func(c):return int(c))
	var short_deck=v.style==t.H.SHORT
	var eval7=t.H.Protection
	var kind=eval7.score(cards,short_deck)>>20
	var title=t.tr2(t.Poker.TYPES,["High card","Pair","Two pair","Trips","Straight","Flush","Full house","Quads","Straight flush"])[11-kind if short_deck and kind in [5,6] else kind]
	if cards.size()==7:return title
	# Count distinct next cards that make a stronger straight or flush.
	# Not winning outs: opponents' private cards are deliberately unknown.
	var draws=0
	var flush=6 if short_deck else 5
	for c in 52:
		if c in cards or (short_deck and c%13<4):continue
		var next=eval7.score(cards+[c],short_deck)>>20
		if next>kind and next in [4,flush,8]:draws+=1
	if draws:title+=t.tr2(" · 顺/花补牌 %d"," · Straight/flush draws %d")%draws
	return title

static func units(t,v,n):
	return String.num(n/float(v.bb),2)+t.tr2(" 大盲"," BB") if t.cfg.bb_mode and v.phase else str(int(n))

static func role(t,v,i):
	if not v.phase:return ""
	if v.dealer==i:
		if v.style==t.H.SHORT:return t.tr2("庄盲 ","BTN ")
		if v.small==i:return t.tr2("庄/小盲 ","D/SB ")
		if v.big==i:return t.tr2("庄/大盲 ","D/BB ")
		return t.tr2("庄家 ","D ")
	if v.small==i:return t.tr2("小盲 ","SB ")
	if v.big==i:return t.tr2("大盲 ","BB ")
	return ""

static func stack(t,x,y,n):
	var col=t.GOLD if n>=1000 else t.SKY if n>=100 else t.JADE if n>=25 else t.RED if n>=5 else t.CREAM
	for j in mini(4,1+int(log(maxi(1,n))/2.0)):t.chip(x,y-3*j,col)

static func seat_text(t,text,x,y,width,size,color):
	while size>12 and t.face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>width:
		size-=1
	t.mid(text,x-width/2.0,y,width,size,color)

static func status(t,v,p,index):
	if not p.online:return t.offline(p)
	if p.get("away",false):return t.tr2("离座","Away")
	if p.managed and v.phase not in [0,5]:return t.tr2("托管","Auto")
	if v.phase==0:return t.tr2("已准备","Ready") if p.ready else t.tr2("等待","Waiting")
	if v.phase!=5 and p.active and p.chips and index==v.turn and not (v.offer or v.running_out or v.get("paused",false)):
		return t.tr2("你的回合","Your turn") if index==v.me and not v.observer else t.tr2("行动中","Acting")
	if p.status=="等待行动":return t.tr2("等待中","Waiting")
	if v.phase==5 and p.active:
		if p.ready:return t.tr2("已准备","Ready")
		if p.kind:
			if not t.en:return p.kind
			var parts=p.kind.split("/")
			for i in parts.size():
				var k=t.Poker.TYPES.find(parts[i])
				if k>=0:parts[i]=t.Guide.HANDS[k]
			return "/".join(parts)
	if p.status in ["小盲","大盲"]:return t.tr2("已下盲注","Posted")
	if t.en and p.status.begins_with("追加"):return p.status.replace("追加","Bet")
	return t.translate_ui(p.status)

func hero(t,v,p,state,border,secs):
	# One seat, with the original hand center retained for peek/touch input.
	t.box(372,454,536,151,t.NIGHT,12)
	t.box(372,450,536,150,border,12)
	t.box(376,454,528,142,t.INK,9)
	t.box(534,454,212,142,t.NIGHT,8)
	t.draw_rect(Rect2(388,456,137,3),border.lightened(0.13))
	t.draw_rect(Rect2(755,456,137,3),border.lightened(0.13))
	seat_text(t,role(t,v,v.me)+p.name,455,489,144,18,t.CREAM)
	t.box(386,502,138,39,t.NIGHT,5)
	seat_text(t,units(t,v,p.chips),455,529,131,23,t.GOLD)
	var acting=v.turn==v.me and v.phase!=5 and not v.offer and not v.running_out
	if acting and t.net.mode!="SOLO" and p.online:state+=" · %ds"%secs
	if p.active:seat_text(t,state,455,572,144,19,t.GOLD if acting else t.DIM)
	if acting and t.net.mode!="SOLO":
		t.draw_rect(Rect2(386,582,138*clampf(float(secs)/v.timer,0,1),4),t.SKY)
	if v.phase==5:
		t.mid(t.tr2("本手净额","Net"),749,503,152,17,t.DIM)
		seat_text(t,"%+d"%int(p.get("delta",0)),825,550,140,24,t.GOLD)
	else:
		t.mid(t.tr2("本轮已投","This round"),749,503,152,17,t.DIM)
		if p.bet:stack(t,774,544,p.bet)
		seat_text(t,units(t,v,p.bet),840 if p.bet else 825,550,101 if p.bet else 140,22,t.CREAM)
	if not p.active:
		seat_text(t,state,640,534,194,23,t.DIM)

func paint(t,v):
	var elapsed=(Time.get_ticks_msec()-flight)*0.001
	var motion=t.cfg.motion and not t.cfg.eco
	var center=Vector2(640,240 if v.board_b else 246)
	for i in v.seats.size():
		var p=v.seats[i]
		var pos=t.chairs[i]
		if p.active and not p.chips and v.phase in [1,2,3,4]:
			var dx=pos.x-34
			var y=pos.y-62
			t.box(dx,y,79,20,t.RED)
			t.mid(t.tr2("全下","ALL IN"),dx,y+15,79,15)
			for k in 5:
				var h=4+int(4+4*sin((elapsed*16 if motion else 0)+k*4))
				t.draw_rect(Rect2(dx-5+k*3,y-h+8,3,h),t.GOLD if k%2 else t.RED)
	if not motion:return
	if source>=0 and source<t.chairs.size() and paid>0 and elapsed<0.38:
		var u=elapsed/0.38
		var pt=t.chairs[source].lerp(center,u)
		stack(t,pt.x,pt.y-54*sin(PI*u)-6*absf(sin(PI*3*u)),paid)
	if paid>0 and source>=0 and source<v.seats.size():
		t.skins.burst(t,Vector2(504,center.y),elapsed-0.38,Vector2(13,10),t.skins.poker.foil,paid>=v.bb*4)
	if v.phase!=5:return
	if elapsed<1.2:
		for seat in v.winners:
			var origin=t.chairs[int(seat)]
			for j in 13:
				var u=elapsed-0.02*(j%4)
				if u<0 or u>1:continue
				var x=origin.x+(j-6)*17*u
				var y=origin.y-28-(75+(j*37)%65)*sin(PI*u)+55*u
				t.draw_rect(Rect2(x,y,5,5),[t.GOLD,t.JADE,t.CREAM][j%3])
	for a in v.get("payouts",[]):
		var u=(elapsed-0.16*a.pool-0.25*(maxi(1,a.run)-1)-0.24)/0.6
		if u<0 or u>=1 or a.seat>=t.chairs.size():continue
		var pt=center.lerp(t.chairs[int(a.seat)],u)
		var y=pt.y-38*sin(PI*u)
		stack(t,pt.x,y,a.amount)
		t.mid((t.tr2("主池","Main") if not a.pool else t.tr2("边池","Side")+str(int(a.pool)))+" +%d"%a.amount,pt.x-84,y-25,168,16,t.GOLD)
