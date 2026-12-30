extends SceneTree
# Original pixel landscapes, drawn once at build-art time. No gameplay RNG.
const W=480
const H=270
const WATER=171
const SCENES=["moon","harbor","aurora"]
const PALETTES=[
	["10162e","265881","69b7ad","ccf4ce","386179","244963","14354a","092535","81d9ca"],
	["38204f","b44b64","ff9e59","ffe498","9d455c","663055","341f41","1e1833","ffce80"],
	["0b1233","153655","347e91","c6ffeb","33587e","242d5b","151f46","0b1230","83ffda"]
]
var rng=RandomNumberGenerator.new()
var img:Image
var c=[]
func span(x,y,w,h,tint):
	if w<=0 or h<=0:return
	var area=Rect2i(x,y,w,h).intersection(Rect2i(0,0,W,H))
	if area.has_area():img.fill_rect(area,tint)

func disk(x,y,r,tint):
	for k in range(-r,r+1):
		var dx=roundi(sqrt(r*r-k*k))
		span(x-dx,y+k,dx*2+1,1,tint)

func pine(x,y,height,col):
	span(x-1,y-height,2,height,col)
	for i in range(2,height-3):
		var half=int(i*0.17)+i%5-2
		span(x-half,y-height+i,2*half+1,1,col)

func light(x,y):
	span(x-1,y-1,3,3,c[8].darkened(0.35))
	span(x-2,y,5,1,c[8])
	span(x,y-2,1,5,c[8])
	span(x,y,1,1,Color.WHITE)

func tower(x,y,levels):
	span(x,y-9,1,14,c[7])
	for k in levels:
		var w=7+2*k
		span(x-w+3,y+1,w*2-5,10,c[7])
		for j in range(-w,w+1):
			var eave=floori(4.0*abs(j)/w)-(2 if abs(j)>=w-1 else 0)
			span(x+j,y+eave,1,3,c[7])
			span(x+j,y+eave,1,1,c[5])
		for j in range(-w+4,w-2,4):span(x+j,y+7,2,2,c[8])
		y+=10
	span(x-4,y,9,25,c[7])

func render(scene):
	rng.seed=341+scene
	img=Image.create(W,H,false,Image.FORMAT_RGB8)
	c=PALETTES[scene].map(func(s):return Color(s))
	for y in WATER:
		var u=floorf(y/3.0)*3/WATER
		span(0,y,W,1,c[0].lerp(c[1],u*2) if u<0.5 else c[1].lerp(c[2],u*2-1))
	if scene==2:
		for x in W:
			var crest=roundi(39+19*sin(x*0.025)+8*sin(x*0.05)+0.04*x)
			for k in range(-37,6):
				if crest+k<0:continue
				var s=0.2+0.07*sin(2*x)+0.3*sin(x*0.013)+0.09*sin(0.3*x)
				var tint=Color("69ffd7").lerp(Color("ac7cfd"),0.5+0.5*sin(0.014*x))
				img.set_pixel(x,crest+k,img.get_pixel(x,crest+k).lerp(tint,clampf(s+0.32,0,1)*minf((k+37)/38.0,1-k/6.0)))
	for j in (20 if scene==1 else 140):
		var x=rng.randi_range(0,W-1)
		var y=rng.randi_range(0,110)
		if j%14==0:light(x,y)
		else:img.set_pixel(x,y,c[3].lerp(img.get_pixel(x,y),rng.randf_range(0.15,0.65)))
	var sun=[94,379,365][scene]
	var cy=[68,115,74][scene]
	var radius=[23,35,16][scene]
	for r in range(radius+14,radius,-2):
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				if x*x+y*y<=r*r:img.set_pixel(sun+x,cy+y,img.get_pixel(sun+x,cy+y).lerp(c[3],0.034))
	disk(sun,cy,radius,c[3])
	if scene==1:
		for y in range(112,148,6):span(sun-36,y,72,1+int((y-112)/14),c[2])
	if scene!=2:
		for i in 33:
			var x=rng.randi_range(0,W-1)
			var y=rng.randi_range(45,133)
			span(x,y,rng.randi_range(10,78),2,img.get_pixel(x,y).lerp(c[3],0.19))
			span(x+8,y-2,rng.randi_range(4,27),2,img.get_pixel(x,y))
	for layer in 3:
		for x in W:
			var u=x+layer*177
			var h=int(123+layer*19+15*sin(u*0.041)+6*sin(0.13*u)+2*sin(0.33*u)+19*sin(0.012*u))
			if scene==2:
				h-=maxi(0,49-abs(x-87)-layer*24)
			h=mini(h,WATER)
			span(x,h,1,WATER-h,c[4+layer])
			if scene==2 and layer==0 and h<101:span(x,h,1,int((101-h)*0.37)+x%3,c[3].darkened(0.21))
			if layer==2 and x%3==0 and h<WATER:pine(x,h+3,rng.randi_range(4,11),c[6])
	if scene==1:
		for x in range(0,W,7):
			var h=rng.randi_range(3,27)+int(15*sin(x*0.02))
			span(x,WATER-h,7,h,c[6])
			for j in range(3,h-2,5):
				if rng.randf()<0.45:span(x+2,WATER-j,2,2,c[8])
		tower(76,84,7)
		tower(142,128,3)
	if scene==0:
		tower(397,102,5)
		for j in 3:
			var x=119+j*12
			var y=95-abs(1-j)*5
			for dx in range(-4,5):span(x+dx,y-int(abs(dx)/2),1,1,c[6])
	for y in range(WATER,H):
		var amt=float(y-WATER)/(H-WATER)
		var shift=rng.randi_range(-6,6)
		for x in W:
			var ref=img.get_pixel(clampi(x+shift,0,W-1),2*WATER-y-1)
			img.set_pixel(x,y,ref.lerp(c[1],0.32).lerp(c[7],0.3+amt*0.54))
		for j in 8:
			var x=rng.randi_range(0,W-1)
			span(x,y,rng.randi_range(1,17),1,img.get_pixel(x,y).lerp(c[8],0.14))
		var dx=int(22+25*amt)
		span(sun+rng.randi_range(-dx,dx),y,rng.randi_range(1,17),1,c[8].lerp(c[7],amt*0.82))
	for side in [0,1]:
		for i in 160:
			var x=i if side==0 else W-i-1
			var y=roundi(213+i*0.41+4*sin(0.1*i+side))
			span(x,y,1,H-y,c[7])
			if i%6==0:pine(x,y+5,int((1-i/160.0)*rng.randi_range(16,87)),c[7])
			if rng.randf()<0.09:light(x,rng.randi_range(194,259))
	return img

func _initialize():
	DirAccess.make_dir_recursive_absolute("res://landscapes")
	for i in SCENES.size():
		if render(i).save_png("res://landscapes/"+SCENES[i]+".png")!=OK:
			quit(1)
			return
	quit()

