extends RefCounted

const CN=["经典","春天","夏天","秋天","冬天"]
const EN=["Classic","Spring","Summer","Autumn","Winter"]
const FLAKE=["1001001","0101010","0011100","1111111","0011100","0101010","1001001"]
const PETAL=["11011","11111","11111","01110","00100"]
const MAPLE=["0001000","0101010","0111110","1111111","0111110","0101010","0001000"]

# Deterministic particle paths never consume the game's random numbers.
static func paint(t):
	var season=t.cfg.season
	if season==0 or not t.cfg.motion or t.cfg.eco:return
	var clock=Time.get_ticks_msec()*0.001
	var area=t.surface.grow(18)
	var count=[38,76,126][t.cfg.quality]
	if season!=4:count=int(count*0.65)
	for i in count:
		var depth=fposmod(i*0.41421,1.0)
		var phase=clock*(0.55+depth)+i*9.15
		var speed=(32.0+depth*63.0)*(-0.35 if season==2 else 1.0)
		var x=area.position.x+fposmod(area.size.x*i*0.61803+sin(phase)*29+clock*(14+depth*10),area.size.x)
		var y=area.position.y+fposmod(i*183.1+clock*speed,area.size.y)
		if not t.menu and x>60 and x<1220 and y>14 and y<706:continue
		var k=1+int(depth*2.5)
		var at=Vector2(round(x),round(y))
		match season:
			1,3:
				var color=Color("ffb8d6") if season==1 else (Color("ffbb49") if i%2 else Color("fc6937"))
				color.a=0.55+depth*0.43
				t.draw_set_transform(at,phase,Vector2(maxf(0.28,absf(sin(phase))),1))
				t.pixels(PETAL if season==1 else MAPLE,-3*k,-3*k,k,color)
			2:
				var light=0.5+0.48*sin(phase*2)
				t.draw_set_transform(at)
				t.draw_circle(Vector2.ZERO,k*5,Color(0.77,1,0.23,light*0.14))
				t.draw_circle(Vector2.ZERO,k*2,Color(0.91,1,0.28,light*0.35))
				t.draw_rect(Rect2(-k,-k,k*2,k*2),Color(1,1,0.65,light))
			4:
				t.draw_set_transform(at)
				if i%3==0:t.pixels(FLAKE,-3*k,-3*k,k,Color(0.9,0.97,1,0.56+depth*0.39))
				else:t.draw_rect(Rect2(-k,-k,k*2,k*2),Color(1,1,1,0.4+depth*0.55))
	t.draw_set_transform(Vector2.ZERO)
