extends RefCounted

# Local art only. Nothing in these palettes is sent to the table or stored in a deal.
const KEYS=["poker_skin","mahjong_skin","xiangqi_skin","chess_skin"]
const CN=["经典","翡翠","星夜","琥珀","冰晶"]
const EN=["Classic","Jade","Starlight","Amber","Frost"]
const DEFAULTS={"poker_skin":0,"mahjong_skin":0,"xiangqi_skin":0,"chess_skin":0,"sparkle":1}
# Suit order: spade, heart, club, diamond. Red/black mode uses only the first two.
const PACKS=[
	{
		"paper":Color("fff8e9"),"rim":Color("c4bdb1"),"foil":Color("ffd15b"),
		"suits":[Color("17232e"),Color("cf2b39"),Color("00734d"),Color("145db4")],
		"back":Color("b92932"),"thread":Color("ff8874"),"seal":Color("273c47"),
		"tile_base":Color("1a6555"),"wood":Color("f0c18c"),"grid":Color("59372a"),
		"red":Color("b32a24"),"black":Color("19282b"),"disc":Color("fff8e9"),
		"light":Color("f3e7cc"),"shade":Color("498876"),"white":Color("fff8e9"),"dark":Color("19282b")
	},
	{
		"paper":Color("e6fff0"),"rim":Color("75baaa"),"foil":Color("9effce"),
		"suits":[Color("0b303a"),Color("c22048"),Color("006747"),Color("1358a2")],
		"back":Color("006251"),"thread":Color("32b391"),"seal":Color("103d42"),
		"tile_base":Color("006054"),"wood":Color("b1dac2"),"grid":Color("175444"),
		"red":Color("b91b3a"),"black":Color("cbffe3"),"disc":Color("0b4b44"),
		"light":Color("c0e5d8"),"shade":Color("257464"),"white":Color("f2fff2"),"dark":Color("092e33")
	},
	{
		"paper":Color("20203d"),"rim":Color("62619b"),"foil":Color("ffcf74"),
		"suits":[Color("fbf0d9"),Color("ff7897"),Color("59ecb5"),Color("77c7ff")],
		"back":Color("282056"),"thread":Color("7665c6"),"seal":Color("140f32"),
		"tile_base":Color("6551a6"),"wood":Color("49436a"),"grid":Color("e0d4fd"),
		"red":Color("ff8294"),"black":Color("242047"),"disc":Color("efe4ff"),
		"light":Color("afa4d6"),"shade":Color("4a426f"),"white":Color("fff2cc"),"dark":Color("17162f")
	},
	{
		"paper":Color("ffedbd"),"rim":Color("bd8546"),"foil":Color("ffce5c"),
		"suits":[Color("41262d"),Color("b42127"),Color("06633f"),Color("304b9d")],
		"back":Color("81312a"),"thread":Color("de7e3c"),"seal":Color("4c2023"),
		"tile_base":Color("ac5727"),"wood":Color("d99153"),"grid":Color("54221f"),
		"red":Color("a11e24"),"black":Color("ffe3a2"),"disc":Color("47232b"),
		"light":Color("f6d294"),"shade":Color("ac5b3a"),"white":Color("fff2ce"),"dark":Color("391d25")
	},
	{
		"paper":Color("e7f4ff"),"rim":Color("88acdc"),"foil":Color("97efff"),
		"suits":[Color("242950"),Color("be2351"),Color("006651"),Color("2648bd")],
		"back":Color("28468a"),"thread":Color("609ee1"),"seal":Color("182958"),
		"tile_base":Color("446cb2"),"wood":Color("acceeb"),"grid":Color("314a74"),
		"red":Color("b01b4f"),"black":Color("d3f6ff"),"disc":Color("233869"),
		"light":Color("daefff"),"shade":Color("5a86b5"),"white":Color("f6fdff"),"dark":Color("182358")
	}
]

const MARKS=[
	["0001000","0011100","0111110","1111111","0011100","0011100","0111110"],
	["0001000","0010100","1011101","1111111","0111110","0011100","1100011"],
	["0001000","1001001","0011100","1111111","0011100","1001001","0001000"],
	["0001000","1001001","1101011","1111111","0111110","0000000","0111110"],
	["1001001","0101010","0011100","1111111","0011100","0101010","1001001"]
]
var poker=PACKS[0]
var mahjong=PACKS[0]
var xiangqi=PACKS[0]
var chess=PACKS[0]
var deck_id=0
var strength=1
var clock=0.0

func configure(cfg):
	for key in DEFAULTS:
		var value=cfg.get(key)
		var count=3 if key=="sparkle" else PACKS.size()
		if typeof(value)!=TYPE_INT or value<0 or value>=count:cfg[key]=DEFAULTS[key]
	deck_id=cfg.poker_skin
	poker=PACKS[deck_id]
	mahjong=PACKS[cfg.mahjong_skin]
	xiangqi=PACKS[cfg.xiangqi_skin]
	chess=PACKS[cfg.chess_skin]
	strength=cfg.sparkle if cfg.motion and not cfg.eco else 0

# A stepped pixel glint with a warm rim and white core. Never use the game's RNG.
func star(t,p,tint,power,scale=1.0):
	if power<0.08:return
	p=p.round()
	var k=maxi(1,roundi(scale*2))
	var r=roundi((3+6*power)*scale)
	var glow=Color(tint,power*0.32)
	var edge=Color(tint,power)
	var hot=Color(1,1,0.97,power)
	t.draw_rect(Rect2(p-Vector2.ONE*(k*2),Vector2.ONE*(4*k)),glow)
	t.draw_rect(Rect2(p-Vector2(r,k),Vector2(2*r,2*k)),edge)
	t.draw_rect(Rect2(p-Vector2(k,r+k),Vector2(2*k,2*r+2*k)),edge)
	t.draw_rect(Rect2(p-Vector2(r-2,1),Vector2(2*r-4,2)),hot)
	t.draw_rect(Rect2(p-Vector2(1,r),Vector2(2,2*r)),hot)
	if strength==2 and power>0.52:
		for offset in [Vector2(-r,-r),Vector2(r-1,r-1)]:
			t.draw_rect(Rect2(p+offset,Vector2.ONE*(k+1)),edge)

func shimmer(t,p,tint,slot,lit=false,scale=1.0):
	if not strength:return
	var bright=strength==2
	var period=(1.76 if bright else 2.65) if lit else (6.1 if bright else 11.3)
	var age=fposmod(clock+slot*0.618034*period,period)
	var duration=0.95 if bright else 0.72
	if age>=duration:return
	var pulse=sin(PI*age/duration)
	star(t,p,tint,pulse,scale*(1.16 if bright else 1.0))

# Short outward arcs around the object, leaving its face and text clear.
# Derive every point from elapsed time, never from the shuffle RNG.
func burst(t,center,age,radius,tint,major=false):
	if not strength or age<0 or age>=0.58:return
	var count=(6 if strength==2 else 4)+(2 if major else 0)
	for j in count:
		var u=(age-0.025*(j%3))/0.5
		if u<=0 or u>=1:continue
		var direction=Vector2.from_angle(TAU*(j+0.5)/count)
		var reach=(1.0-pow(1.0-u,3))*(34 if major else 22)
		var pos=center+direction*(radius+Vector2.ONE*reach)
		pos.y-=sin(u*PI)*9
		var power=sin(PI*pow(u,0.7))
		star(t,pos,tint if j%2 else t.GOLD,power,1.14 if major else 0.88)

# The band is underneath the ink. Clamp each end to an inset face so the
# foil can't spill onto neighbouring cards, even in tightly fanned hands.
func sheen(t,w,h,tint,slot,lit):
	if not strength:return
	var period=(3.9 if lit else 7.8) if strength==2 else (6.5 if lit else 16.0)
	var u=fposmod(clock+slot*period*0.381966,period)/1.14
	if u>=1:return
	var x=lerpf(-w-44,w+40,u)
	var alpha=(0.27 if strength==2 else 0.14)*sin(u*PI)
	for i in 3:
		var left=x+[-12,6,12][i]
		var right=left+[18,5,3][i]
		var a=clampf(left+26,-w,w)
		var b=clampf(right+26,-w,w)
		var c=clampf(left-26,-w,w)
		var d=clampf(right-26,-w,w)
		if b<=a and d<=c:continue
		var polygon=PackedVector2Array([Vector2(a,-h),Vector2(b,-h),Vector2(d,h),Vector2(c,h)])
		if b<=a:polygon.remove_at(0)
		elif d<=c:polygon.remove_at(3)
		var color=[tint,Color.WHITE,Color("95caff")][i]
		t.draw_colored_polygon(polygon,Color(color,alpha if i==1 else alpha*0.49))
