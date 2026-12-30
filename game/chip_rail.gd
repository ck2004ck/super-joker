extends RefCounted

# Measure travel in fractions of the rail, not chips or input events. The
# density rises linearly from 9 to 25 clicks per full travel. Reversing the
# slider retraces the same curve. Never queue catch-up sounds on a fast flick.
const MIN_GAP_MS=60
var dragging=false
var previous=0.0
var distance=0.0
var last_ms=-1000
var moved_ms=-1000

func begin(ratio):
	dragging=true
	previous=ratio
	distance=0.0

func finish(_changed):
	dragging=false

func tick(ratio,now):
	if not dragging or ratio==previous:return false
	if now-moved_ms>240:distance=1.0
	moved_ms=now
	distance+=absf(ratio-previous)*(9.0+8.0*(previous+ratio))
	previous=ratio
	if distance<1.0 or now-last_ms<MIN_GAP_MS:return false
	distance=fmod(distance,1.0)
	last_ms=now
	return true

static var chips=[]

static func chip_texture(highlight):
	var image=Image.create(28,28,false,Image.FORMAT_RGBA8)
	var rim=Color("fff8e9") if highlight else Color("ffb934")
	for y in 14:
		for x in 14:
			var dx=absf(x-6.5)
			var dy=absf(y-6.5)
			var r=Vector2(dx,dy).length()
			if r>7:continue
			var color=Color("19282b")
			if r<6:color=Color("fff8e9") if minf(dx,dy)<1 or absf(dx-dy)<1 else Color("fa4b42")
			if r<4.2:color=Color("19282b")
			if r<3.3:color=rim
			image.fill_rect(Rect2i(x*2,y*2,2,2),color)
	return ImageTexture.create_from_image(image)

static func track(color):
	var box=StyleBoxFlat.new()
	box.bg_color=color
	box.set_border_width_all(2)
	box.border_color=Color("19282b")
	box.set_corner_radius_all(3)
	box.content_margin_top=5
	box.content_margin_bottom=5
	return box

func attach(slider,sfx):
	if not chips:chips=[chip_texture(false),chip_texture(true)]
	slider.add_theme_icon_override("grabber",chips[0])
	slider.add_theme_icon_override("grabber_highlight",chips[1])
	slider.add_theme_stylebox_override("slider",track(Color("526567")))
	slider.add_theme_stylebox_override("grabber_area",track(Color("ffb934")))
	slider.add_theme_stylebox_override("grabber_area_highlight",track(Color("ffcd65")))
	slider.drag_started.connect(func():begin(slider.ratio))
	slider.drag_ended.connect(finish)
	slider.value_changed.connect(func(_value):
		if tick(slider.ratio,Time.get_ticks_msec()):sfx.chip_tick(slider.ratio))
