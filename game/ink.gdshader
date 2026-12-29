shader_type canvas_item;
render_mode unshaded;
uniform bool lobby=true;
uniform bool title_screen=false;
uniform bool motion=true;
uniform float density=240.;
void fragment(){
	vec2 uv=floor(UV*vec2(density*1.778,density))/vec2(density*1.778,density);
	vec2 p=(uv-(title_screen ? vec2(.49,.455) : vec2(.255,.52)))*vec2(1.7778,1.);
	float r=length(p);
	float t=motion ? TIME*.095 : 0.;
	float a=atan(p.y,p.x)+r*5.9+.31*sin(8.*r-t)+t;
	vec2 q=vec2(cos(a),sin(a))*r;
	float f=sin(a*3.+sin(11.*q.y+t)*.85+sin(8.*q.x)*.8+.3*sin(31.*q.y+t));
	float w=sin(23.*q.x+14.*q.y+3.*f+t)+.56*sin(57.*q.x-21.*q.y+f*4.);
	float band=f+.15*w;
	vec3 c;
	if(lobby){
		c=vec3(.116,.191,.211);
		if(band>-.65)c=vec3(.075,.367,.46);
		if(band>-.48)c=vec3(.014,.514,.675);
		if(band>-.12)c=vec3(.118,.231,.258);
		if(band>.14)c=vec3(.668,.18,.19);
		if(band>.33)c=vec3(.918,.222,.19);
		if(band>.95)c=vec3(.995,.365,.25);
		c+=.034*floor(w*1.7);
	}else{
		c=vec3(.146,.431,.339)+vec3(.006,.016,.011)*floor(1.8*band+.8*w);
	}
	c*=1.-.33*dot(UV-.5,UV-.5)*1.9;
	COLOR=vec4(c,1.);
}
