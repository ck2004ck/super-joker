extends "res://art.gd"

var holder=Control.new()
var shade=ColorRect.new()
var heading=""
var detail=""
var cancel=Callable()
var progress=-1.0
var tween:Tween
var grid=false

func setup(t):
	bg.free()
	face=t.face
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
