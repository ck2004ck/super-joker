extends "res://poker.gd"

const House=preload("res://house.gd")
const NL=0
const POT=1
const FIXED=2
const MIXED=3
const SHORT=4
const SHOVE=5
const SHOW=6
const DOUBLE=7
const BOMB=8
const TWICE=9
const FLOP=10
const STREETS=11
const CHOICE=12
const CN=["无限注","底池限注","固定限注","混合限注","短牌 6+","全下或弃牌","全员亮牌","双公共牌","双板炸弹底池","全下发两次","对庄 · 翻牌决胜","对庄 · 分街下注","对庄 · 择时加注"]
const EN=["No limit","Pot limit","Fixed limit","Mixed limit","Short deck","All-in or fold","Show hands","Two boards","Double bomb","Run it twice","House · Flop","House · Streets","House · One bet"]
var style=NL
var house_cards=[]
var actions_left=[]
var raises=0

func min_players():
	return 1 if style>=FLOP else 2

static func capacity(id):
	if id==SHORT:return 14
	if id in [DOUBLE,BOMB,TWICE]:return 18
	return 21 if id>=FLOP else 22

func deal_street(all_in):
	var twice=style in [DOUBLE,BOMB] or (style==TWICE and all_in)
	if twice and board_b.is_empty():board_b=board.duplicate()
	super.deal_street(all_in)
	if twice:
		deck.pop_back()
		for k in (3 if phase==2 else 1):board_b.append(deck.pop_back())

func short_pack():
	return style==SHORT

func fixed():
	return style==FIXED or (style==MIXED and int(maxi(0,hand-1)/8)%2==0)

func unit():
	return stakes*(2 if phase>=3 else 1)

func minimum():
	if fixed():return target+unit() if target*2>=unit() else unit()
	return super.minimum()

func ceiling_for(i):
	var p=seats[i]
	var stack=p.chips+p.bet
	if fixed():return mini(stack,minimum())
	if style==POT:
		var pool=seats.reduce(func(sum,s):return sum+s.total,0)
		return mini(stack,target+pool+target-p.bet)
	return stack

func can_raise(i):
	if style>=FLOP:return false
	if not fixed():return super.can_raise(i)
	var p=seats[i]
	return raises<4 and (p.last<0 or (target-p.last)*2>=unit()) and live().any(func(j):return j!=i and seats[j].chips>0)

func act(i,op,n=0):
	if i<0 or i!=turn:return false
	if style>=FLOP:return House.act(self,i,op)
	if style==SHOVE and op=="call" and can_raise(i) and seats[i].chips+seats[i].bet>target:return false
	if op=="raise":
		if n>ceiling_for(i) or (style==SHOVE and n!=ceiling_for(i)):return false
	var street=phase
	var full=op=="raise" and (n-target)*2>=unit()
	if not super.act(i,op,n):return false
	if street!=phase:raises=0
	elif full:raises+=1
	return true

func post_blinds(ids):
	raises=1
	if style>=FLOP:
		House.begin(self,ids)
	elif style==BOMB:
		small=-1
		big=-1
		for i in ids:
			put(i,stakes*2)
			seats[i].bet=0
		note("第 %d 手 · 炸弹底池 前注 %d"%[hand,stakes*2],"Hand %d · Bomb ante %d"%[hand,stakes*2])
		phase=2
		target=0
		deal_street(false)
		advance(dealer)
	elif short_pack():
		small=-1
		big=dealer
		for i in ids:
			put(i,stakes/2)
			seats[i].bet=0
		put(dealer,stakes)
		note("第 %d 手 · 前注 %d · 庄盲 %d"%[hand,stakes/2,stakes],"Hand %d · Ante %d · Button %d"%[hand,stakes/2,stakes])
		advance(dealer)
	else:super.post_blinds(ids)

# Single-table event. All state is serializable for the existing solo checkpoint.
var freezeout=true # Tournament flag retained for existing saves.
var event_limit=0
var limit=-1 # -1 = unlimited
var level_ms=300000
var elapsed_ms=0
var level_index=0
var base_bb=0
var champion=-1
var field_size=0
const FACTORS=[1,2,3,4,6,8,10,12,16,20,30,40,60,80,100,150,200,300,400,600,800,1000,1500,2000,3000,4000,6000,8000,10000,15000,20000,30000,40000,60000]

func configure(settings):
	style=clampi(settings.get("style",NL),NL,CHOICE)
	freezeout=settings.get("freezeout",true) and style<FLOP
	limit=settings.get("limit",-1)
	event_limit=clampi(settings.get("event_limit",0),0,3)
	level_ms=settings.get("minutes",5)*60000

func locked():
	return freezeout and hand>0

func sit(n,key):
	if locked() and not seats.any(func(p):return p.key==key):return -1
	var i=super.sit(n,key)
	if i>=0 and not seats[i].has("invested"):
		seats[i].merge({"invested":buy,"place":0,"out_hand":0,"played":0,"won":0,"cashed":0,"retired":false})
	return i

func can_rebuy(p):
	if freezeout:return phase==5 and p.get("pending",false) and p.chips==0 and p.invested<(event_limit+1)*buy
	return not freezeout and phase in [0,5] and not p.retired and p.chips<entry() and (limit<0 or p.invested<(limit+1)*buy)

func entry():
	return stakes*[3,5,6][style-FLOP] if style>=FLOP else 1

func cash_out(p):
	if freezeout or phase!=5 or p.retired:return false
	p.cashed=p.chips
	p.chips=0
	p.retired=true
	p.ready=false
	note_player(p,"离桌结算 %+d"%(p.cashed-p.invested),"Cashed out %+d"%(p.cashed-p.invested))
	return true

func rebuy(p):
	if not can_rebuy(p):return false
	p.invested+=buy
	p.chips+=buy
	p.ready=true
	note_player(p,"重新买入 %d · 累计 %d"%[buy,p.invested],"Rebuy %d · Invested %d"%[buy,p.invested])
	return true

func participants():
	if locked():return range(seats.size()).filter(func(i):return seats[i].chips>0)
	return super.participants().filter(func(i):return seats[i].chips>=entry())

func rotate_blinds(ids):
	if not freezeout or big<0 or short_pack():
		super.rotate_blinds(ids)
		return
	# The big blind always moves to the next surviving player. The previous
	# BB can leave a dead small blind, except heads-up, where the button pays.
	var previous=big
	big=nxt(big,ids)
	if ids.size()==2:
		dealer=nxt(big,ids)
		small=dealer
	else:
		dealer=small if small>=0 else previous
		small=previous if previous in ids else -1

func blind_index():
	return mini(int(elapsed_ms/level_ms),FACTORS.size()-1)

func start():
	if phase not in [0,5] or champion>=0 or waiting_rebuy():return false
	var ids=participants()
	if ids.size()<min_players() or (freezeout and hand==0 and ids.size()!=seats.size()):return false
	if ids.size()>capacity(style):return false
	if hand==0:
		base_bb=stakes
		field_size=ids.size()
	if freezeout:
		level_index=blind_index()
		var next_bb=base_bb*FACTORS[level_index]
		if stakes!=next_bb:
			stakes=next_bb
			note("升盲 %d / %d"%[stakes/2,stakes],"Blinds up %d / %d"%[stakes/2,stakes])
	for i in ids:
		seats[i].played+=1
		seats[i].start_stack=seats[i].chips
	if not super.start():return false
	for p in seats:
		if p.place>1:p.status="淘汰"
	return true

func settle():
	super.settle()
	for i in winners:seats[i].won+=1
	if not freezeout:return
	if event_limit>0 and level_index<3:
		for p in seats:
			if p.chips==0 and not p.place and p.invested<(event_limit+1)*buy:
				p.pending=true
				p.status="等待补码"
				if p.bot:
					rebuy(p)
					p.pending=false
	if not waiting_rebuy():rank_busted()

func waiting_rebuy():
	return freezeout and seats.any(func(p):return p.get("pending",false))

func resolve_rebuy(p,accept):
	if not freezeout or not can_rebuy(p):return false
	if accept and not rebuy(p):return false
	p.pending=false
	p.status="已补码" if accept else "已放弃"
	if not waiting_rebuy():rank_busted()
	return true

func rank_busted():
	var remaining=seats.filter(func(p):return p.chips>0).size()
	var busted=seats.filter(func(p):return p.chips==0 and not p.place)
	busted.sort_custom(func(a,b):return a.start_stack>b.start_stack)
	var place=remaining+1
	for i in busted.size():
		var p=busted[i]
		if i and p.start_stack!=busted[i-1].start_stack:place=remaining+i+1
		p.place=place
		p.out_hand=hand
		p.status="淘汰"
		note_player(p,"淘汰 · 第 %d 名"%place,"Out · #%d"%place)
	if remaining==1:
		champion=participants()[0]
		seats[champion].place=1
		note_player(seats[champion],"比赛冠军","Champion")

func view(i):
	var v=super.view(i)
	v.style=style
	v.event_limit=event_limit
	v.waiting_rebuy=waiting_rebuy()
	v.board_b=board_b.duplicate()
	v.entry=entry()
	v.fixed=fixed()
	v.ceiling=ceiling_for(i) if i==turn and i>=0 else 0
	if style==SHOW and phase==5:
		for j in seats.size():v.seats[j].cards=seats[j].cards.duplicate()
	if style>=FLOP:
		v.house_cards=house_cards.duplicate() if phase==5 else []
		v.house_actions=House.options(self,i) if i==turn and i>=0 else []
	v.merge({"freezeout":freezeout,"limit":limit,"level_ms":level_ms,"elapsed_ms":elapsed_ms,"level_index":level_index,
		"champion":champion,"small":small,"big":big,"locked":locked(),"field_size":field_size})
	for p in v.seats:p.can_rebuy=can_rebuy(p)
	return v
