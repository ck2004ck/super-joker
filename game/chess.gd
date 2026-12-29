extends "res://poker.gd"
# Signed pieces: first side positive. A move packs from, to and promotion.
const KING=1
const QUEEN=2
const ROOK=3
const BISHOP=4
const KNIGHT=5
const PAWN=6
const CANNON=7
const PIECES=[" 将士车象马卒炮"," 帅仕车相马兵炮"]
const NUMBERS="〇一二三四五六七八九"
const STRAIGHT=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const DIAG=[Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]
const LEAPS=[Vector2i(1,2),Vector2i(2,1),Vector2i(-1,2),Vector2i(2,-1),Vector2i(-2,1),Vector2i(1,-2),Vector2i(-1,-2),Vector2i(-2,-1)]
var variant=10
var width=9
var height=10
var first_side=0
var preferred=0
var shared=false
var takebacks=false
var rights=0
var ep=-1
var quiet=0
var records=[]
var keys_seen=[]
var checks=[]
var threats=[]
var legal_moves=[]
var clock_mode=0
var clocks=[0,0]
var offer=""
var offered_by=-1
var checked=false
var claim=false
var end_reason=""
var end_reason_en=""

func start():
	if seats.size()!=2 or seats.any(func(p):return not p.ready or not p.online):return false
	var cn=variant==10
	width=9 if cn else 8
	height=10 if cn else 8
	board=[]
	board.resize(width*height)
	board.fill(0)
	var row=[3,5,4,2,1,2,4,5,3] if cn else [3,5,4,2,1,4,5,3]
	for x in width:
		board[x]=-row[x]
		board[board.size()-width+x]=row[x]
		if not cn or x%2==0:
			var y=3 if cn else 1
			board[y*width+x]=-6
			board[(height-1-y)*width+x]=6
	if cn:
		for x in [1,7]:
			board[18+x]=-7
			board[63+x]=7
	for p in seats:
		p.ready=false
		p.active=true
		p.cards=[]
	rights=0 if cn else 15
	ep=-1
	quiet=0
	first_side=1-first_side if hand else (randi()%2 if preferred==2 else preferred)
	turn=first_side
	hand+=1
	phase=1
	records=[]
	keys_seen=[]
	checks=[]
	threats=[]
	winners=[]
	logbook=[]
	logbook_en=[]
	end_reason=""
	end_reason_en=""
	result=""
	offer=""
	var ms=[0,300000,600000,600000][clock_mode]
	clocks=[ms,ms]
	refresh_moves()
	keys_seen.append(position_key())
	return true

func sign_for(i):
	return 1 if i==first_side else -1

func square(v):
	if v.x<0 or v.y<0 or v.x>=width or v.y>=height:return -1
	return v.y*width+v.x

func xy(n):
	return Vector2i(n%width,int(n/width))

func targets(src,attacks=false):
	var piece=absi(board[src])
	var side=signi(board[src])
	var cn=variant==10
	var p=xy(src)
	var out=[]
	if piece==PAWN:
		var ahead=square(p+Vector2i(0,-side))
		if cn:
			if ahead>=0:out.append(ahead)
			if (p.y<=4 if side==1 else p.y>=5):
				for dx in [-1,1]:
					var k=square(p+Vector2i(dx,0))
					if k>=0:out.append(k)
		else:
			if not attacks and ahead>=0 and board[ahead]==0:
				out.append(ahead)
				if p.y==(6 if side==1 else 1) and board[ahead-side*8]==0:out.append(ahead-side*8)
			for dx in [-1,1]:
				var k=square(p+Vector2i(dx,-side))
				if k>=0 and (attacks or board[k]*side<0 or k==ep):out.append(k)
	elif piece==KNIGHT:
		for d in LEAPS:
			var k=square(p+d)
			if k>=0 and (not cn or board[square(p+d/2)]==0):out.append(k)
	elif cn and piece in [KING,QUEEN,BISHOP]:
		for d in (STRAIGHT if piece==KING else DIAG):
			var q=p+d*(2 if piece==BISHOP else 1)
			var k=square(q)
			if k<0:continue
			if piece==BISHOP:
				if board[square(p+d)]==0 and (q.y>=5 if side>0 else q.y<=4):out.append(k)
			elif q.x in range(3,6) and (q.y>=7 if side>0 else q.y<=2):out.append(k)
		if attacks and piece==KING:
			var k=src-side*width
			while k>=0 and k<board.size() and not board[k]:k-=side*width
			if k>=0 and k<board.size() and board[k]==-side:out.append(k)
	else:
		var directions=STRAIGHT if piece in [ROOK,CANNON] else DIAG if piece==BISHOP else STRAIGHT+DIAG
		for d in directions:
			var q=p+d
			var screen=false
			while square(q)>=0:
				var k=square(q)
				if piece==CANNON:
					if board[k]:
						if screen:
							out.append(k)
							break
						screen=true
					elif not screen and not attacks:out.append(k)
				else:
					out.append(k)
					if board[k] or piece==KING:break
				q+=d
	return out

func attacked(dst,side):
	for src in board.size():
		if board[src]*side>0 and dst in targets(src,true):return true
	return false

func in_check(side):
	var k=board.find(side)
	return k<0 or attacked(k,-side)

func castle(src,side):
	var a=[]
	if variant!=11 or src!=(60 if side==1 else 4) or not rights or in_check(side):return a
	for d in [-1,1]:
		var mask=(1 if d<0 else 2)*(1 if side>0 else 4)
		if not (rights&mask) or board[src+(-4 if d<0 else 3)]!=side*ROOK:continue
		if board[src+d] or board[src+d*2] or (d<0 and board[src-3]):continue
		board[src]=0
		var safe=not attacked(src+d,-side)
		board[src]=side
		if safe:a.append(src+2*d)
	return a

func push_move(m):
	var src=m%100
	var dst=int(m/100)%100
	var piece=board[src]
	var side=signi(piece)
	var victim=board[dst]
	board[dst]=piece
	board[src]=0
	if variant==11:
		if absi(piece)==KING:
			rights&=12 if side>0 else 3
			if absi(dst-src)==2:
				var d=signi(dst-src)
				board[src+(-4 if d<0 else 3)]=0
				board[src+d]=ROOK*side
		for k in [src,dst]:
			rights&=~{56:1,63:2,0:4,7:8}.get(k,0)
		if absi(piece)==PAWN:
			if dst==ep:board[dst+side*8]=0
			if m>=10000:board[dst]=side*int(m/10000)
	ep=int((src+dst)/2) if variant==11 and absi(piece)==PAWN and absi(src-dst)==16 else -1
	quiet=0 if victim or (variant==11 and absi(piece)==PAWN) else quiet+1

func state():
	return [board.duplicate(),rights,ep,quiet]

func restore(s):
	board=s[0].duplicate()
	rights=s[1]
	ep=s[2]
	quiet=s[3]

func moves_for(side):
	var a=[]
	var saved=state()
	for src in board.size():
		if board[src]*side<=0:continue
		var options=targets(src)
		if board[src]==side:options+=castle(src,side)
		for dst in options:
			if board[dst]*side>0 or board[dst]==-side:continue
			var m=src+100*dst
			var promote=variant==11 and absi(board[src])==PAWN and (dst<8 or dst>=56)
			push_move(m)
			var safe=not in_check(side)
			restore(saved)
			if not safe:continue
			if promote:
				for k in [2,3,4,5]:a.append(m+10000*k)
			else:a.append(m)
	return a

func position_key():
	var relevant=ep>=0 and legal_moves.any(func(m):return int(m/100)%100==ep and absi(board[m%100])==PAWN)
	return str([board,turn,rights,ep if relevant else -1])

func refresh_moves():
	var side=sign_for(turn)
	checked=in_check(side)
	legal_moves=moves_for(side)
	claim=false

func dead():
	var minor=[]
	for j in board.size():
		var k=absi(board[j])
		if variant==10:
			if k in [3,5,6,7]:return false
		elif k in [2,3,6]:return false
		elif k in [4,5]:minor.append(j)
	if minor.size()<=1:return true
	var parity=(xy(minor[0]).x+xy(minor[0]).y)%2
	return minor.all(func(j):return absi(board[j])==4 and (xy(j).x+xy(j).y)%2==parity)

func finish(winner,reason):
	phase=5
	winners=[] if winner<0 else [winner]
	result=reason+(" · 和棋" if winner<0 else " · "+seats[winner].name+"胜")
	var end={"认输":"Resignation","超时":"Time out","申请和棋":"Draw claimed","双方同意":"Agreement","将死":"Checkmate","困毙":"No legal move","逼和":"Stalemate","无杀局面":"Dead position","自动和棋":"Automatic draw","重复局面":"Repetition","长将":"Perpetual check","长捉":"Perpetual chase","连续 60 回合未吃子":"60 moves without capture"}
	end_reason=reason
	end_reason_en=end.get(reason,reason)
	note(result,end_reason_en+(" · Draw" if winner<0 else " · "+seats[winner].name+" wins"))
	turn=-1
	offer=""
	return true

func count_time(ms):
	if phase!=1 or not clock_mode:return false
	clocks[turn]=maxi(0,clocks[turn]-ms)
	if clocks[turn]>0:return false
	var other=sign_for(1-turn)
	var can_win=board.any(func(k):return k*other>1 and (variant==11 or absi(k) in [3,5,6,7]))
	return finish(1-turn if can_win else -1,"超时")

func repeated():
	# Friendly-table rule: sole perpetual checker loses; otherwise test repeated chase.
	var start=keys_seen.rfind(keys_seen[-1],keys_seen.size()-2)
	var span=keys_seen.size()-1-start
	if start<span:return false
	var fault=[0,0]
	for k in 2:
		var all_check=true
		var chase=[]
		var init=true
		for j in range(start-span+k,records.size(),2):
			all_check=all_check and checks[j]
			if init:chase=threats[j].duplicate()
			else:chase=chase.filter(func(c):return c in threats[j])
			init=false
		fault[k]=2 if all_check else int(not chase.is_empty())
	if fault[0]==fault[1]:return finish(-1,"重复局面")
	return finish(1-turn if fault[0]>fault[1] else turn,"长将" if fault.max()==2 else "长捉")

func rewind():
	var steps=2 if seats.any(func(p):return p.bot) and records.size()>=2 and not seats[turn].bot else 1
	for k in steps:
		var rec=records.pop_back()
		restore(rec[0])
		clocks=rec[1].duplicate()
		keys_seen.pop_back()
		checks.pop_back()
		threats.pop_back()
		turn=1-turn
	refresh_moves()
	claim=variant==11 and (keys_seen.count(position_key())>=3 or quiet>=100)
	note("悔棋","Takeback")
	return true

func act(i,op,n=0):
	if i<0 or phase!=1:return false
	if op=="resign":return finish(1-i,"认输")
	if op=="claim" and claim and i==turn:return finish(-1,"申请和棋")
	if op in ["draw","undo"] and offer=="":
		if op=="undo" and (records.is_empty() or not takebacks):return false
		if shared or seats[1-i].bot:
			if op=="undo":
				if seats[1-i].bot and records.size()==1 and first_side!=i:return false
				return rewind()
			if shared or quiet>=40:return finish(-1,"双方同意")
			note("对方拒绝和棋","Draw declined")
			return true
		offer=op
		offered_by=i
		return true
	if op in ["accept","decline"] and offer!="" and i!=offered_by:
		var request=offer
		offer=""
		if op=="decline":return true
		if request=="undo":return rewind()
		return finish(-1,"双方同意")
	if op!="move" or i!=turn or n not in legal_moves:return false
	offer=""
	var dst=int(n/100)%100
	records.append([state(),clocks.duplicate(),n])
	var entry=move_text(board,n,seats[i].name,ep)
	note(entry[0],entry[1])
	push_move(n)
	if clock_mode==3:clocks[i]+=5000
	turn=1-turn
	refresh_moves()
	keys_seen.append(position_key())
	checks.append(checked)
	var chased=[]
	if variant==10 and absi(board[dst])!=KING:
		for k in targets(dst,true):
			if board[k]*sign_for(i)<-1 and not attacked(k,sign_for(turn)):chased.append(board[k])
	threats.append(chased)
	if legal_moves.is_empty():
		if checked:return finish(i,"将死")
		if variant==10:return finish(i,"困毙")
		return finish(-1,"逼和")
	if dead():return finish(-1,"无杀局面")
	var repeats=keys_seen.count(keys_seen[-1])
	if variant==10:
		if repeats>=3:return repeated()
		if quiet>=120:return finish(-1,"连续 60 回合未吃子")
	else:
		if repeats>=5 or quiet>=150:return finish(-1,"自动和棋")
		claim=repeats>=3 or quiet>=100
	return true

func coord(k):
	return "abcdefghi"[k%width]+str(height-int(k/width))

func move_text(position,move,player,en_passant):
	var src=move%100
	var dst=int(move/100)%100
	var code=player+" · "+coord(src)+" → "+coord(dst)
	var piece=absi(position[src])
	var victim=absi(position[dst])
	var positive=position[src]>0
	var text=""
	if variant==10:
		text=("红方" if positive else "黑方")+" · "+notation(position,src,dst)
		if victim:text+=" · 吃"+PIECES[int(not positive)][victim]
	else:
		var names=" 王后车象马兵"
		text="白" if positive else "黑"
		if piece==KING and absi(src-dst)==2:
			text+="方 · 王车短易位" if dst>src else "方 · 王车长易位"
			code+=" · O-O" if dst>src else " · O-O-O"
		else:
			text+=names[piece]+" · "+square_name(src)+"至"+square_name(dst)
			if piece==PAWN and dst==en_passant:
				text+=" · 吃过路兵"
				code+=" e.p."
			elif victim:text+=" · 吃"+names[victim]
			if move>=10000:
				var promotion=int(move/10000)
				text+=" · 升"+names[promotion]
				code+="="+"  QRBN"[promotion]
	return [text+" · "+player,code]

static func square_name(k):
	return NUMBERS[k%8+1]+"列"+NUMBERS[8-int(k/8)]+"行"

# Read the position before moving. Files count from the player's right;
# rotating the local board must never change a move's name.
static func notation(position,src,dst):
	var token=int(position[src])
	var red=token>0
	var name=PIECES[int(red)][absi(token)]
	var start_file=9-src%9 if red else src%9+1
	var end_file=9-dst%9 if red else dst%9+1
	var advance=(int(src/9)-int(dst/9))*signi(token)
	var action="平" if not advance else "进" if advance>0 else "退"
	var number=absi(advance) if start_file==end_file else end_file
	var prefix=name+NUMBERS[start_file]
	if absi(token) in [ROOK,CANNON,KNIGHT,PAWN]:
		var stacked=[]
		for file in 9:
			var column=[]
			for row in 10:
				var square=row*9+8-file if red else (9-row)*9+file
				if position[square]==token:column.append(square)
			if column.size()>1:stacked.append_array(column)
		var index=stacked.find(src)
		if index>=0:
			var order="前后"[index] if stacked.size()==2 else "前中后"[index] if stacked.size()==3 else NUMBERS[index+1]
			prefix=order+name
	return prefix+action+NUMBERS[number]

func auto_move(skill):
	var picked=legal_moves.pick_random()
	if skill==0:return ["move",picked]
	var saved=state()
	var costs=[0,10000,2 if variant==10 else 9,9 if variant==10 else 5,2 if variant==10 else 3,4 if variant==10 else 3,1,5]
	var top=-1e8
	var side=sign_for(turn)
	for m in legal_moves:
		var dst=int(m/100)%100
		var score=costs[absi(board[dst])]+randf()*0.5
		if m>=10000:score+=costs[int(m/10000)]-1
		push_move(m)
		if in_check(-side):
			score+=0.6
			if skill>=2 and moves_for(-side).is_empty():score+=10000
		if skill>=2 and attacked(dst,-side):score-=costs[absi(board[dst])]
		if skill>=3:
			for k in targets(dst):
				if board[k]*side<0 and absi(board[k])>1:score+=costs[absi(board[k])]*0.1
		restore(saved)
		if score>top:
			top=score
			picked=m
	return ["move",picked]

func view(i):
	var v=super.view(i)
	if phase==5 and end_reason:
		v.reason=end_reason
		v.reason_en=end_reason_en
	v.merge({"first_side":first_side,"shared":shared,"takebacks":takebacks,"checked":checked,"claim":claim,"offer":offer,"offered_by":offered_by,"clock_mode":clock_mode,"clocks":clocks.duplicate(),"moves":legal_moves if phase==1 else [],"last":records[-1][2] if not records.is_empty() else -1,"replay":records.map(func(r):return r[2]) if phase==5 else []})
	return v
